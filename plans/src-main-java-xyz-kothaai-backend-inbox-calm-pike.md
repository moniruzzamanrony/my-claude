# Replace Facebook message and comment polling with Meta Page webhooks

## Context
Two schedulers poll the Graph API for every active Facebook Page:
- `InboxMessageRetrieverJob.pollForNewMessages` runs every 5s and makes 1 + N Graph reads per Page (conversations, then each conversation's messages).
- `PostCommentJob.pollForNewComments` runs every 60s and makes one read per KothaAI post from the last 14 days.

This uses up Meta's per-Page call budget (#80001, hence `MetaPageCooldown`), adds up to 60s of delay before a comment gets a reply, and costs more with every Page connected. Meta's documented approach is the **Page webhook**: an app-level callback receives `messages` (Messenger) and `feed` (comments) events for every Page subscribed through `POST /{page-id}/subscribed_apps`. WhatsApp already works this way (`WhatsAppWebhookController` / `WhatsAppWebhookProcessor`), so this change copies that pattern for Facebook and deletes both pollers.

Decisions you made:
- **Existing Pages:** on startup, subscribe every active Facebook Page. If a Page's token is missing `pages_manage_metadata`, mark its profile `RECONNECT_REQUIRED`.
- **Comment scope:** AI-reply to comments on **every post on the Page**, not just KothaAI posts. The 14-day lookback goes away.
- **Comment mirror** (`PostCommentSyncService`, which re-reads comments on each page load): not changed.

## Design

### 1. Shared webhook entry point (new package `social/facebook/webhook/`)
- **Move** `inbox/whatsapp/WhatsAppWebhookSignature` to `social/meta/MetaWebhookSignature` and make it public. Both webhooks are signed with the same app secret. Point `WhatsAppWebhookController` at it and delete the old class.
- **`FacebookWebhookController`** at `ApiPaths.PUBLIC_BASE_API + "/webhooks/facebook"`. Same shape as `WhatsAppWebhookController`:
  - `GET` handles the `hub.challenge` handshake against `application.facebook.webhook-verify-token`.
  - `POST` checks `X-Hub-Signature-256`, returns 200 immediately and processes on a virtual thread.
- **`FacebookWebhookProcessor.process(byte[])`** only accepts `object == "page"`. For each `entry`:
  - It finds the connection with `PlatformConnectionRepository.findByPlatformAndExternalAccountId(FACEBOOK, entry.id)` and requires an **ACTIVE** profile (`PostingProfileRepository.findByPlatformConnectionIdAndStatus`), the same gate the pollers use.
  - `entry.messaging[]`: it keeps events that have `message`, skips `message.is_echo` (our own sends), and collects the distinct `sender.id` (PSID). For each PSID it calls `MessengerWebhookIngestor.onCustomerMessage(connection, profile, psid)`.
  - `entry.changes[]` where `field == "feed"`, `value.item == "comment"`, `value.verb == "add"` and `value.from.id != pageId`: it calls `PostCommentWebhookIngestor.onNewComment(connection, profile, value)`. It ignores edited, removed and hidden comments and reactions.
  - It catches and logs everything, like `WhatsAppWebhookProcessor.process`.

### 2. Messenger: a webhook triggers a fetch (replaces `InboxMessageRetrieverJob`)
A Messenger webhook carries only the PSID, `mid`, text and raw attachments. It has no sender name and no Graph conversation id, and `reply_to` holds only a mid. `InboxMessageLog.conversationId` must stay the Graph conversation id, because `InboxService`, `ReplyPromptBuilder.getMessagesRaw` and the read state all key on it. So the webhook is used as a **trigger**, and the existing fetch-and-ingest path does the work:
- **`MetaInboxClient.findConversationId(psid, accessToken)`** calls `GET /me/conversations?platform=messenger&user_id={psid}&fields=id` and returns `data[0].id`. It reuses `fetchData`, so token-invalid and rate-limit errors are mapped the same way.
- **New `inbox/job/MessengerWebhookIngestor`:**
  - Caches `pageId:psid → conversationId` in a bounded `ConcurrentHashMap`, using the same cap-and-prune idea as `PostCommentSyncService.lastSyncStartedAt`. After the first message from a customer, each new message costs **one** Graph read.
  - Runs at most one fetch per conversation at a time, using an in-flight set plus a "run again" flag. A burst of 3 messages produces 3 deliveries, and this collapses them into 1–2 fetches with no duplicate log rows. (There's no unique constraint on `inbox_message_logs`; `InboxMessageIngestor` dedups by lookup only.)
  - Fetches with `inboxChannelRegistry.forPlatform(FACEBOOK).getMessagesRaw(...)`, filters `!self` and calls `InboxMessageIngestor.ingest(...)`. That logging, SSE and auto-reply path doesn't change.
  - Moves the job's error handling over unchanged: `MetaTokenInvalidException` sets `RECONNECT_REQUIRED`, `MetaRateLimitedException` calls `metaPageCooldown.pause` and logs a warning, and other errors use `AppException.isClientError` to pick warn or error.
  - Recovers from failures on its own: if a fetch fails, the customer's next message fetches the latest 50 messages again, and the ingestor logs the one that was missed.
- **Delete:**
  - `InboxMessageRetrieverJob`
  - `InboxChannel.polled()` and its two implementations (`MetaMessengerChannel`, `WhatsAppInboxChannel`)
  - `InboxChannelRegistry.polledPlatforms()`
- **Update comments that mention the poller:**
  - `InboxMessageIngestor`, `InboxChannel`, `WhatsAppWebhookProcessor`, `MessageAutoReplyJob`
  - `PlatformConnection` (the `@Index` comment; the index itself stays)
  - `PlatformConnectionRepository.findByPlatformInAndProfileStatus` (still used by the backfill)
  - the `merge-window-seconds` comment in both yml files

### 3. Comments: the feed payload is complete (replaces `PostCommentJob.pollForNewComments`)
The `feed` value already includes `comment_id`, `post_id`, `parent_id`, `from{id,name}`, `message` and `created_time` (unix seconds), so no Graph read is needed.
- **New `post/comment/job/PostCommentWebhookIngestor.onNewComment`:**
  - Skips the comment if `!profile.isAutoCommentsReplyEnabled()` or if `postCommentReplyLogRepository.existsByExternalCommentId(id)` (Meta can deliver the same event again).
  - Otherwise saves a `PostCommentReplyLog` with status QUEUED. It fills the same fields as today's `pollPostComments`: `externalPostId = post_id`, and `createdTimeExternal` formatted with `MetaTimestamps.FORMAT`. Then it calls `postCommentJob.dispatchReply(saved)`, which becomes public.
  - Comments on non-KothaAI posts are fine: `PostCommentReplyService.reply` already handles `findByMetaPostId(...)` returning nothing (empty post text, no mirrored comment).
- **Cut `PostCommentJob` down to** `processQueuedReplies` and `dispatchReply`:
  - Delete `pollForNewComments`, `dispatchPoll`, `pollConnection`, `recentExternalPostIds`, `pollPostComments`, `connectionsInFlight`, `encryptionKey` and `postLookbackDays`.
  - Remove the dependencies nothing uses any more: `PlatformConnectionRepository`, `PostingProfileRepository`, `MetaCommentClient`, `PostRepository`, `MetaPageCooldown`.
  - Rewrite the class comment.
- **Delete what that orphans:**
  - `PostCommentReplyLogRepository.findExternalCommentIds`
  - `PostRepository.findByProfileIdAndStatusAndPostTimeAfter`
  - `application.comment-reply.post-lookback-days` in dev and prod yml
- **Add** `existsByExternalCommentId`. Update the `MetaCommentClient.getAllCommentsWithReplies` comment so it no longer names `PostCommentJob`.

### 4. Page subscription
- **`MetaGraphService.subscribePageWebhooks(pageId, pageToken)`** calls `POST /{page-id}/subscribed_apps?subscribed_fields=messages,feed`. **`unsubscribePageWebhooks`** calls `DELETE` on the same edge.
- **`FacebookOAuthClient.exchangeCodeForConnection`** subscribes each page before returning it, the way `WhatsAppOAuthClient` calls `subscribeApp`. If that fails, it throws a `BadRequestException` asking the merchant to reconnect and grant every permission, so the inbox never ends up silently dead.
- **`FacebookOAuthClient.revoke`** unsubscribes first (best-effort, in a try/catch), then calls `revokePermissions`.
- **Scope:** add `pages_manage_metadata` to `application.facebook.scope` in dev and prod.
- **New `social/facebook/webhook/FacebookWebhookSubscriptionBackfill`:**
  - On `ApplicationReadyEvent`, on a virtual thread, it runs `findByPlatformInAndProfileStatus(List.of(FACEBOOK), ACTIVE)` and subscribes each Page.
  - The call is idempotent and costs one Graph call per Page per boot.
  - If a token is invalid or a permission is missing (a Meta 4xx that isn't a rate limit), it sets the profile to `RECONNECT_REQUIRED`. On a rate limit or 5xx it logs, and the next boot tries again.

### 5. Config (dev and prod yml)
- Add `application.facebook.webhook-verify-token: ${FACEBOOK_WEBHOOK_VERIFY_TOKEN}`. Dev gets a random hex default, the same as WhatsApp's.
- Add a comment with the dashboard settings: callback `https://api.kothaai.xyz/api/v1/public/webhooks/facebook`, Page object, fields `messages` and `feed`.
- No DB migration is needed.

## Steps outside the code (Meta dashboard)
1. App → Webhooks → **Page**: set the callback URL and verify token, then subscribe the `messages` and `feed` fields.
2. App Review: get **advanced access** to `pages_manage_metadata`. `pages_messaging` and `pages_read_engagement` presumably already have it. Without advanced access, Meta sends webhooks only for users who have a role on the app.
3. Set `FACEBOOK_WEBHOOK_VERIFY_TOKEN` in prod.

## Known caveat
For **video and reel** posts, KothaAI stores the video id as `metaPostId`, but the feed webhook's `post_id` is the Page-post id (`{pageId}_{storyId}`). AI replies still work. For those posts, though, the reply prompt won't include the post text, the reply won't be mirrored into `Comment`, and the comment won't show in the per-post stats. Check this with a real reel comment. If it matters, a follow-up can resolve the id through `GET /{post_id}?fields=attachments{target{id}}` with a cache.

## Verification
- `./mvnw -q compile`. Don't boot the app locally, since that fires live Meta calls, and don't write tests (both from your saved preferences).
- On the dev/prod deploy:
  - `curl` a `GET .../webhooks/facebook?hub.mode=subscribe&hub.verify_token=…&hub.challenge=123` and expect `123` back.
  - A `POST` without a valid signature should return 401.
  - Use the Meta dashboard "Test" button for `messages` and `feed`.
- End to end:
  - Message the Page from a test user. An `InboxMessageLog` row and an SSE event should appear within about a second, and the auto-reply should follow.
  - Send 3 quick messages. You should get no duplicate log rows.
  - Comment on a Page post. A QUEUED `PostCommentReplyLog` should appear, then the AI reply.
  - The AI's own reply should not get queued.
- Logs after deploy: the backfill reports how many Pages it subscribed and which were marked `RECONNECT_REQUIRED`.
