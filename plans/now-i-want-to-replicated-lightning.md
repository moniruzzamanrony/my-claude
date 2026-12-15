# Business-type-aware dashboard (service-based layout)

## Context
The dashboard is built around orders and products: revenue, orders, sales trend, order status, top products, order sources and top customers. Service-based shops never have orders:
- The AI never places orders for them (`ReplyPromptBuilder` sets `takesOrders=false`).
- An order requires a product.
- Services have no price.

So a service shop (like the Techvius workspace) sees a page of zeros. The goal is to show each shop type the data that helps it.

**Decided with the user:**
- **Product-based:** keep today's dashboard as it is.
- **No business type yet:** show the product dashboard. This matches the backend, which applies the product rules to the AI when no type is set.
- **Service-based:** replace the order/product cards with:
  - Conversations and new customers
  - Conversation trend
  - Your services, plus marketing
  - Channels, plus most engaged customers
  - An AI employee performance card
- **Shared by both:** header, range tabs, the credit card with AI employees, "What your AI team did" (without the "Orders placed" row for service shops) and Needs your attention (with items per type).

What the data allows: services have no price or bookings and there is no lead entity. The useful signals are:
- inbox conversations (`InboxMessageLog`: conversationId, senderName, postingProfileId, status, escalationReason, createdDate, modifiedDate)
- comment replies (`PostCommentReplyLog`)
- posts (`Post`: merchantId, status, postTime), campaigns, the gallery and generated content
- service profile status

## Backend (`kothaai-backend`, package `xyz.kothaai.backend.dashboard`)
New endpoints on `DashboardController`, all `@PreAuthorize(ShopAccess.DASHBOARD)`. They follow the existing patterns: `DashboardRange.window()`/`previous()`, `DashboardTimeline`, `DashboardMath.percentChange`/`percentOf`, interface projections, and statuses bound as parameters.

1. **`GET /dashboard/conversations?range`** in a new `DashboardConversationService`. Returns `DashboardConversationsResponse`:
   - `conversations` (distinct conversationId in the window), `changePercent` against the previous window
   - `newCustomers` (conversations whose first-ever message falls in the window)
   - `messages`, `averageDailyMessages`
   - `trend: [{date, hour, messages, aiReplies}]`, built from the existing `findAiReplyTimesBetween` plus new message timestamps
   - `busiestHour`, the hour customers message most
   - `channels: [{postingProfileId, name, platform, conversations}]`, with names from `postingProfileService.getForMerchant`, the same as `pageOrders` in `DashboardSalesService`
2. **`GET /dashboard/comment-replies?range`** returns `{replies, changePercent, trend}`. It needs a window query on `PostCommentReplyLogRepository`: COMPLETED rows created between from and to.
3. **`GET /dashboard/ai-performance?range`** returns `DashboardAiPerformanceResponse`:
   - `averageReplySeconds` and the previous window's value. These are computed in Java from a `(createdDate, modifiedDate)` projection of AI replies (COMPLETED with no escalationReason).
   - `handledByAiPercent`
   - `passedToYou`: escalations, meaning a non-null escalationReason with status ESCALATED or COMPLETED
   - `answeredByYou`: COMPLETED rows that have an escalationReason
   - `waitingNow`: ESCALATED rows
   - `failedReplies`: FAILED rows
   - **Bug fix:** `getAiChats` currently counts SKIPPED and INSUFFICIENT_CREDIT rows as escalations, because it counts every row with a non-null reason. Move it to the same escalation count used here, so both endpoints agree.
4. **`GET /dashboard/marketing?range`** returns:
   - `postsPublished`: POSTED with postTime in the window
   - `postsScheduled`: NOT_POSTED with postTime from now on
   - `postsFailed`: PUBLISH_FAILED in the window
   - `campaignsRunning`: the existing `countRunning`
   - `designsMade`: the existing gallery count query
   - `contentGenerated`: the existing `GeneratedPostContent` count
   - Needs new `PostRepository` counts by merchantId, status and postTime.
5. **`GET /dashboard/top-contacts`**: the 5 customers who messaged most this month (the same month window as `getTopCustomers`). Each entry has `name`, `conversationId`, `postingProfileId`, `platform`, `messages`, `lastMessageDate` and `waitingOnYou` (any ESCALATED row). It groups `InboxMessageLog` by senderExternalId and conversationId.
6. **`/dashboard/attention` becomes type-aware** (`DashboardService.getAttention`). It gets the merchant's `businessType` and runs only the queries that type needs:
   - **Product:** today's order and stock items.
   - **Service:** new `incompleteServices` (profiles whose `ServiceProfileService.status` is not ACTIVE) and `failedPosts` (PUBLISH_FAILED).
   - Questions and reconnect pages apply to both.
   - The fields of the other type come back as 0.
7. **Liquibase:** probably none, since everything is read-only queries on existing columns. If the top-contacts group-by is slow, add an index on `inbox_message_logs (merchant_id, created_date)`, but only if `EXPLAIN` shows the need.

## Merchant app (`kothaai-merchant-app/src/features/dashboard`)
- **`DashboardPage.tsx`:**
  - Keeps the header, range state, credit and credit usage.
  - Picks the layout with `useBusinessType() === 'SERVICE_BASED'` (`features/auth/hooks/useBusinessType.ts`).
  - The current rows move unchanged into `ProductSections.tsx`, which owns `useSales`, so a service shop never fetches `/sales`.
  - A new `ServiceSections.tsx` lays out:
    - **Row 1:** left column with KPI tiles (Conversations as the dark hero tile, Customer chats by AI as the existing `AiChatsTile`, and Comments replied), then `ConversationTrendCard`. `CreditBalanceCard` sits on the right.
    - **Row 2:** `AttentionCard`, `AiPerformanceCard`, `ServicesCard`.
    - **Row 3:** `AiImpactCard`, `MarketingCard`, `ChannelsCard`.
    - **Row 4:** `EngagedCustomersCard` at full width.
- **Shared building blocks, so nothing is written twice:**
  - Export `KpiTile`/`Sparkline` from `KpiTiles.tsx`. The new tiles are `ConversationsTile` and `CommentRepliesTile`.
  - Extract the chart body of `SalesTrendCard` into `TrendChart.tsx` (a line series over a bar series, axes, x labels and the wipe-in animation). `SalesTrendCard` and the new `ConversationTrendCard` (messages as bars, AI replies as the line, with Busiest day, Daily average and Busiest hour stats) both use it.
  - Extract the stacked bar, legend and insight of `OrderSourcesCard` into `SourceBreakdown.tsx`, with `sourceColors`. `OrderSourcesCard` and `ChannelsCard` both use it.
  - Move `CustomerAvatar`, `CustomerName` and `StatusPill` out of `TopCustomersCard.tsx` into `CustomerIdentity.tsx`. `TopCustomersCard` and `EngagedCustomersCard` both use them. EngagedCustomers rows link to `/pages/accounts/{postingProfileId}/inbox` and show a "Waiting on you" pill. Phones get the same stacked-list version.
  - **`AiPerformanceCard`:**
    - A large "Avg. reply time" figure with a change badge (via `ChangeBadge`)
    - An "Answered without you" ring (the donut styling from `OrderStatusCard`)
    - `StatBox`es for passed to you, answered by you, waiting now and failed replies
  - **`ServicesCard`:**
    - Uses the existing `useServiceProfiles()` (`features/services`). There is no new endpoint.
    - Shows a count by status (Active / Waiting / Incomplete) and lists up to 5 services with a status pill and the number of missing items.
    - Links to `/services`, with an empty state linking to add a service.
  - **`MarketingCard`:** six figures, published, scheduled, failed, running campaigns, designs and AI content, in the `StatBox` grid. It links to My Posts.
  - **`AttentionCard`:** builds its items by business type.
    - **Service:** questions, services needing setup (`/services`), failed posts (`/promotions/posts`), reconnect.
    - **Product:** unchanged.
  - **`AiImpactCard`:** drops `ORDERS_PLACED` from `TASK_KEYS` for service shops.
- **`api/dashboardApi.ts` and `hooks/useDashboardCards.ts`:** add the new types and the `getConversations`, `getCommentReplies`, `getAiPerformance`, `getMarketing` and `getTopContacts` functions, each with a hook (the `keepPreviousData` pattern). The attention type gets `incompleteServices` and `failedPosts`.
- **`format.ts`:** add `formatDuration(seconds)` ("45s", "3m 20s", "1h 5m"), with a test in `format.test.ts` (or `charts.test.ts`, following the existing style).
- **Text:** new `dashboard.*` keys in `en.json` and `bn.json` (conversations, commentReplies, conversationTrend, aiPerformance, services, marketing, channels, engagedCustomers, and the new attention items). Keep en and bn in parity, with plural `_one`/`_other` where counts appear.
- **Existing style rules:** `CARD_SURFACE` and `DashboardCard`, the `reveal`/`reveal-group` animations, flex-wrap rows (`*:flex-[1_1_300px]`), and "N/A" for blank values. Every card has loading, error and empty states.

## Dead code / standing rules
- Removing nothing that is still used. Product cards stay and only move into `ProductSections`.
- Any helper made obsolete by the extractions is deleted, for example the duplicated chart code in `SalesTrendCard` once `TrendChart` exists.

## Verification
- **Backend:** `JAVA_HOME=$(/usr/libexec/java_home -v 25) ./mvnw -q -o test-compile`. Don't run the context-load tests against the local DB (the pending Liquibase drop). Add unit tests for the reply-time average and the new-customer and escalation counting where they're pure Java.
- **Merchant app:** `npx tsc -b --noEmit`, `npx oxlint src`, `npx prettier --check`, `npx vitest run`.
- **In the browser:**
  - The user restarts the backend.
  - Then open `localhost:4500/dashboard` in an iframe at the screen size, without resizing the window. Techvius is SERVICE_BASED, so check that:
    - No order or product cards appear
    - Every new card loads (empty states with no data)
    - Range tabs refetch the data
    - Attention links work
    - Phone (390px) and tablet (820px) layouts work
  - Check the product layout is unchanged by temporarily simulating `PRODUCT_BASED`, or with a product account if one is available.
