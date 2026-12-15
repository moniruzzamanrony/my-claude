# Per-day usage limits on subscription packages (extending PlanFeature)

## Context
Admins set what a package unlocks with **`PlanFeature`**: one `package_plan_feature` row per feature, holding `enabled` + `usageLimit` (built in 1.3.0). The backend checks it live (`FeatureAuthorizationService`, `PlanLimitService`, `@featureGuard`). The merchant app reads it from `planFeatures` on the subscription summary (`usePlanFeature`, `PlanLimitNote`). Nothing caps usage per day yet.

This plan **extends that structure instead of adding a parallel one**. Each row gets a `daily_limit` (`-1` unlimited, `0` none, `N` per day; reset at midnight in the app zone `UTC+6`). It flows through the same request/response/entitlement types and the same merchant hook. The backend is the only gate.

Your decisions:
- Instagram DMs count as Facebook.
- When an auto-reply hits the limit, it is **Skipped** with "Daily reply limit reached" and the merchant gets **one notification per feature per day**.
- A failed AI generation gives the day's use back.
- Only **new** post plans and campaigns count. Edits, replans and plans made by campaigns don't.

### How your 8 features map onto PlanFeature
| Your feature | PlanFeature | Counted at | Given back when |
|---|---|---|---|
| Facebook Message Reply | `MESSAGE_HANDLE` (0) → relabel "Facebook message reply" (Messenger + Instagram) | reply sent | – |
| WhatsApp Message Reply | **new `WHATSAPP_MESSAGE_HANDLE` (9)** | reply sent | – |
| Post Comment Reply | `COMMENTS_HANDLE` (1) | reply sent | – |
| AI Poster Image Generate | `POSTER_GENERATE` (6) | Make a poster / Design with AI accepted | job fails or is cancelled |
| AI Video Generate | `VIDEO_GENERATE` (5) | gallery video accepted | job fails |
| Post Create By AI | `SINGLE_POST_GENERATE` (2) | `/posts/generate-content` accepted | caption job fails |
| Post Planner | `POST_PLANNER` (3) | `PostPlannerService.create` | rollback (same transaction) |
| Campaign Maker | `CAMPAIGN_MAKER` (4) | `CampaignOrchestrator.createCampaign` | rollback (e.g. credit-reserve 402) |

`PRODUCT_ADD` and `ORDER_HANDLE` get no daily limit. WhatsApp needs its own PlanFeature: today `MESSAGE_HANDLE` covers every inbox platform, so a row holding the limit can't tell WhatsApp from Facebook. The backfill copies `MESSAGE_HANDLE.enabled` onto the new row, so no existing package changes behaviour.

### Connected type: `AppFeatureType`
`AI_MESSAGE_REPLAY` links to one `PlanFeature`, and that link decides the AI employee seats and the usage page (`getAvailableFeatures`). With the split, it must count as available when **either** message feature is on. `AppFeatureType`'s single `planFeature` becomes `List<PlanFeature> planFeatures` (empty = every plan). `getAvailableFeatures` checks "empty or any on". No other `AppFeatureType` changes.

## Dead code to remove (found in the existing implementation)
- `FeatureAuthorizationService.isAvailable(merchantId, AppFeatureType)` has **no callers** and would also be wrong after the split. Delete it.
- `SubscriptionPackageService.setPlanFeature` returns a "changed" `boolean` that the only caller ignores. Make it `void` and drop the equality short-circuit; Hibernate's dirty checking already skips unchanged rows.
- **Left alone on purpose:** `AppFeatureType.AI_BOOSTING_POST` / `AI_REELS_CONTENT_GENERATE` are unused in the backend. Both frontends show them as "coming soon" (`comingSoon.ts`, `featureTypeMeta`), and their DB codes are frozen. Removing them is a product decision; ask if you want them gone.
- Anything that becomes unused while implementing gets swept with `rg` across all 3 repos (Phase 3).

## Backend (`kothaai-backend`, branch `marchent-user-management`)
1. **`PlanFeature`**:
   - Add a `boolean dailyLimited` constructor arg plus `isDailyLimited()`. It is true for the 8 features above.
   - Add `WHATSAPP_MESSAGE_HANDLE(9, "WhatsApp message reply", NONE, true)`.
   - Relabel code 0 to "Facebook message reply". The constant name and code stay; only the label shown changes.
2. **`PackagePlanFeature`**: add `@Column(name = "daily_limit") Integer dailyLimit`. It is null for features without a daily limit. Update the class comment.
3. **DTOs**:
   - `PlanFeatureRequest` gets `@Min(-1) @Max(1_000_000) Integer dailyLimit`.
   - `PlanFeatureResponse` and `PlanFeatureEntitlement` get `dailyLimit`. `PlanFeatureEntitlement` also gets `Integer usedToday`, which is null when there is no daily limit.
   - `PublicSubscriptionPackageResponse` is unchanged (no limits exposed publicly).
4. **`SubscriptionPackageService.applyPlanFeatures`** gets a `validDailyLimit(feature, value)`. A daily-limited feature requires a non-null value of -1 or more, otherwise 400 "Set X's daily limit (-1 for unlimited).". Any other feature stores null. The existing "every feature listed / no duplicates" rules then cover the new constant automatically.
5. **`FeatureAuthorizationService.ActivePlan`** gets `dailyLimit(feature)`, mirroring `usageLimit`. Also delete `isAvailable`, and update `getAvailableFeatures` for `planFeatures` as a list.
6. **Counter: `billing/entitlement/PlanFeatureDailyUsage` + repository** (new).
   - Table `plan_feature_daily_usage` (`merchant_id`, `plan_feature` int, `usage_date` DATE, `used` int, `limit_notified` bool), PK `(merchant_id, plan_feature, usage_date)`.
   - It is a plain counter, written only by native SQL, so it doesn't extend `AuditableEntity` (deliberate). It's a counter rather than counting source tables, because counting gallery/planner/campaign rows lets a merchant **delete and re-create** to get past the limit. Soft-deleted rows are invisible, and failed rows are discarded the same way.
   - Native queries:
     - `consume`: `INSERT … ON CONFLICT DO UPDATE SET used = used + 1 WHERE used < :limit`. It is atomic, and 0 rows means the limit is reached.
     - `record`: unconditional +1.
     - `release`: `GREATEST(used - 1, 0)` on the **original** date.
     - `markNotified`: first caller only.
     - `findByMerchantIdAndUsageDate`, `deleteByUsageDateBefore`.
7. **`billing/entitlement/DailyLimitService`** (new, next to `PlanLimitService`, reusing `featureAuthorizationService.activePlan`):
   - `consume(merchantId, feature) → LocalDate`, `@Transactional(REQUIRED)`, so it joins the caller's transaction and a rollback gives the count back. Null or -1 means no write. Reached or 0 throws `ForbiddenException` "You've used today's N <label> uses. It resets at midnight." (403, like `PlanLimitService`).
   - `hasRoom` is a read for the dispatchers.
   - `record` counts a sent reply.
   - `release(merchantId, feature, LocalDate)` never throws.
   - `notifyReachedOnce` raises new `NotificationType.DAILY_LIMIT_REACHED(5)`, best effort.
   - `usedToday(merchantId) → Map<PlanFeature,Integer>` costs one query.
   - `@Scheduled` daily purge of rows older than 60 days.
   - Today is always `DateTimeUtils.now().toLocalDate()`, never a client value.
8. **`PlanLimitService.entitlements`** fills `dailyLimit` and `usedToday` from `ActivePlan` + `usedToday`.
9. **Entry points.** Each is a few lines, placed after the existing plan, feature and credit gates so a refused request never counts.
   - `PostContentGenerateService.generateContentStream`: `consume`, refused through `emitterRegistry.reject` (SSE, never a thrown `AppException`). `release` if `submit` throws. `PostCaptionJobHandler.onFailed` releases on the job's `createdDate` date.
   - `GalleryService.generateImageStream`: `consume`. `PostImageGenerationRequestListener`'s fail and cancel paths release using the gallery row's `createdDate`.
   - `GalleryService.queueDesign`: POSTER_GENERATE or VIDEO_GENERATE by job type. `ProductPosterJobHandler` and `ProductVideoJobHandler` release in `onFailed`.
   - `PostPlannerService.create` and `CampaignOrchestrator.createCampaign`: `consume` right after `requireRoomFor`, in the same transaction.
   - `MessageAutoReplyJob.dispatchConversation`: resolve the feature from `PlatformConnection.platform` (WHATSAPP → `WHATSAPP_MESSAGE_HANDLE`, else `MESSAGE_HANDLE`) through one small inbox helper. `ReplyPromptBuilder:167` uses the same helper.
     - The plan check uses that feature.
     - If there's no room, rows become SKIPPED "Daily reply limit reached" and `notifyReachedOnce` fires.
     - `record` runs at the COMPLETED points.
   - `PostCommentJob.dispatchReply` and `PostCommentReplyService.reply`: the same pattern with `COMMENTS_HANDLE`.
   - Auto-replies count only successful sends, so retries and merged messages never double-count. The cost is that replies already running when the limit is hit can go over it by at most the number of AI employees working at that moment (1-6).
10. **Liquibase**, appended to `1.3.1-update-db.xml`:
    - `1.3.1-add-package-plan-feature-daily-limit` (column)
    - `1.3.1-add-whatsapp-message-handle`: one code-9 row per package copying code 0's `enabled`, ids per the 1.3.0 `lpad(random…)` precedent
    - `1.3.1-backfill-daily-limit`: -1 on codes 0-6 and 9
    - `1.3.1-create-plan-feature-daily-usage`

## Admin app (`kothaai-admin-app`)
- **`api/subscriptionPackageApi.ts`**:
  - Add `WHATSAPP_MESSAGE_HANDLE` to `PLAN_FEATURES`.
  - Add a `DAILY_LIMITED_PLAN_FEATURES` const and `DailyLimitedPlanFeature` type.
  - `PackagePlanFeature` and `PlanFeatureInput` get `dailyLimit: number | null`.
  - Add `UNLIMITED_DAILY = -1`.
- **`constants.ts`**:
  - Labels: "Facebook message reply", new "WhatsApp message reply".
  - `ON_OFF_PLAN_FEATURES` gets the WhatsApp entry. Hints: Facebook = "AI replies to Messenger and Instagram DMs", WhatsApp = "AI replies to WhatsApp chats".
- **`api/schemas.ts`**:
  - Add `WHATSAPP_MESSAGE_HANDLE` to `enabledFeatures`.
  - Add `dailyLimits: z.record(z.enum(DAILY_LIMITED_PLAN_FEATURES), z.coerce.number().int().min(-1, 'Use -1 for unlimited, or 0 or more').max(1_000_000))`. zod 4 requires every key of an enum record.
- **`components/SubscriptionPackageFormModal.tsx`** (the "App features" section, line 189):
  - Each on/off card that has a daily limit gets a compact "per day" number input (`min={-1}`), disabled while unchecked.
  - Post planner and Campaign maker get a "per day" input under their running-at-once input.
  - The section description notes "-1 = unlimited · 0 = none".
  - `planFeatureValues()` reads `dailyLimit ?? -1`. `planFeatureInputs()` sends `dailyLimit` for daily-limited features and null otherwise. These are the existing helpers extended; no new ones.
- **`components/PackageList.tsx`**: no change.

## Merchant app (`kothaai-merchant-app`)
- **`billing/api/merchantSubscriptionApi.ts`**: add `WHATSAPP_MESSAGE_HANDLE` to `PlanFeature`. `PlanFeatureEntitlement` gets `dailyLimit` and `usedToday`.
- **`billing/hooks/usePlanFeature.ts`**: the state gets `dailyLimit`, `usedToday` and `dailyReached`. This extends the existing hook; there is no new hook.
- **`billing/components/PlanLimitNote.tsx`**: also renders "{{used}} of {{limit}} used today" (amber when reached, hidden when unlimited). This extends the existing component.
- **Gates.** Existing `usePlanFeature` call sites add `|| dailyReached` and the note:
  - `AIGenerateContentModal`
  - `GeneratePosterModal`
  - `GenerateAIImageFormModal`
  - `GalleryBrowser`
  - `PostPlannerPage`
  - `CampaignMakerPage`
- **`InboxPage`**: the auto-reply switch checks the connection's platform feature (WhatsApp vs Facebook/Instagram) instead of `MESSAGE_HANDLE` alone.
- **Refresh**: after a generation starts or settles, call the existing `refreshPlanUsage(queryClient)`.
- **`billing/components/UsagesPage.tsx`**: a "Today's limits" list from `planFeatures` where `dailyLimit !== null`. Reply limits are visible here.
- **`notifications`**: add `DAILY_LIMIT_REACHED` to the `NotificationType` union and `TYPE_BADGES`.
- **i18n**: `billing.plan.usedToday`, `billing.dailyLimits.*`, and the notification label, in **en + bn**.

## Security
- Every limit is enforced on the server at each entry point. The UI only displays it.
- The atomic conditional upsert means no read-then-write race, so parallel requests can't go past N. Where the caller has a transaction, a rollback gives the count back automatically.
- `merchantId` only ever comes from the principal. Shop users count against the owner's shop.
- Today's date comes from the server clock. A release targets its original date and never goes below 0.
- Admin input is validated with an enum-typed feature, `-1…1,000,000`, and all features required with no duplicates. Writes stay ADMIN-only, and the public package response carries no limits.
- Notifications and releases never fail the caller.

## Not doing
- Changing the running-at-once or product limits, or credits.
- Counting campaign posters/reels, suggest-answers, or replans.
- Re-queuing skipped replies the next day.
- Removing the two "coming soon" `AppFeatureType`s (needs your call).
- Backend tests, since the suite boots the app.

## Verification
- **Backend**: `JAVA_HOME=$(/usr/libexec/java_home -v 25) ./mvnw -q -o compile -DskipTests` + `-o test-compile`. Run `rg` for `isAvailable(`, `planFeature()` and `MESSAGE_HANDLE` across the 3 repos.
- **Then you restart your IntelliJ instance**, which applies the 4 changesets. Check every package has a code-9 row matching code 0, with -1 on the daily features.
- **Manual**, with a package set to POSTER_GENERATE=1/day, POST_PLANNER=1/day, CAMPAIGN_MAKER=0/day, Facebook reply=1/day, WhatsApp unlimited:
  1. The second poster gets a 403 toast.
  2. A failed poster job puts `used` back.
  3. A campaign is refused.
  4. The second FB message is Skipped and exactly one notification is sent.
  5. WhatsApp keeps replying.
  6. Two parallel planner `curl` creates give exactly one 201.
- **Admin**: `npx tsc -b --noEmit` (0), `npm run lint` (baseline 2), `npm test`, `npx prettier --check` on touched files. Save -1 / 0 / 5 and reopen to confirm they persist. -2 shows the field error.
- **Merchant**: `npx tsc -b --noEmit`, `npm run lint` (baseline 4), `npm run test` (locale parity). Check the notes, the disabled actions, and the inbox switch per platform.
- All changes stay uncommitted in the 3 repos. Afterwards, update the 3 `~/ai/*/CLAUDE.md` files.
