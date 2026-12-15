# Plan limits on buttons — one generic "(used/limit)" pattern across the whole app

## Context
Admins set per-package limits for each `PlanFeature` (admin app `SubscriptionPackageFormModal`;
backend `billing/entitlement/PlanFeature.java`): a total/running limit (`usageLimit`) and/or a
daily cap (`dailyLimit`). The merchant app surfaces these inconsistently — some screens show a
separate `PlanLimitNote` text and swap the button for an upgrade link, others (Designer Gallery,
"Create with AI") show nothing until a modal refuses. Goal: **one generic pattern used for every
limited action** — the button label carries its count, `Make a poster (0/2)`; full → button
disabled; unlimited → no postfix. Frontend only: the backend already enforces every cap
(PlanLimitService, DailyLimitService) and reports `usageLimit/used/dailyLimit/usedToday` in the
subscription summary that `usePlanFeature` reads.

## Every admin-configurable limit and where the merchant uses it
| PlanFeature (admin limit) | Consumed by (backend) | Merchant action(s) to update |
|---|---|---|
| PRODUCT_ADD (total / unlimited) | PlanLimitService | Products page: **Add product**, **Import products** (`ProductsPage.tsx`) |
| POST_PLANNER (running + daily) | PostPlannerService | Post Planner **Create** (`PostPlannerPage.tsx`) |
| CAMPAIGN_MAKER (running + daily) | CampaignOrchestrator | Campaign Maker **Create** (`CampaignMakerPage.tsx`) |
| SINGLE_POST_GENERATE (daily) | PostContentGenerateService | My Posts **Create with AI** (`PostListPage.tsx`), post form **AI generate** badge (`FacebookPostForm.tsx` → `AiGenerationStatusBadge`), **Generate** submit (`AIGenerateContentModal.tsx`) |
| POSTER_GENERATE (daily) | GalleryService (image stream, product poster) | Gallery **Make a poster**, **New Design** tile, empty-state button, card **Reuse** (`GalleryBrowser.tsx`, `GalleryImageCard.tsx`); submits in `GeneratePosterModal.tsx` (poster mode), `GenerateAIImageFormModal.tsx` |
| VIDEO_GENERATE (daily) | GalleryService (product video) | Gallery **Generate video**; submit in `GeneratePosterModal.tsx` (video mode) |
| MESSAGE_HANDLE / WHATSAPP_MESSAGE_HANDLE (daily, background) | MessageAutoReplyJob | Inbox **Auto reply** label (`InboxPage.tsx`) — count only, not disabled |
| COMMENTS_HANDLE (daily, background) | PostCommentJob | My Posts **Automation** label (`PostListPage.tsx`) — count only, not disabled |
| ORDER_HANDLE | on/off | nothing to count (unchanged) |

Background caps (replies) only get the count: the merchant isn't "doing" anything to disable;
the backend simply stops replying at the cap. Package AI credits and AI-employee seats are not
`PlanFeature` limits and are out of scope.

## Generic piece — `src/features/billing/hooks/usePlanFeature.ts`
After this change no caller reads the raw numbers any more, so `PlanFeatureState` **shrinks** to
exactly what screens need (everything else deleted — `limit`, `used`, `unlimited`, `atLimit`,
`dailyLimit`, `usedToday`, `dailyReached`):
```ts
export interface PlanFeatureState {
  known: boolean            // summary loaded - nothing gated flashes before then
  enabled: boolean          // the plan has the feature
  blocked: boolean          // a cap is full - the action would be refused
  count: string | null      // "used/limit" of the cap closest to full; null = no cap shown
}
```
`planFeatureState` treats both caps the same way (no special cases):
```ts
const caps = [toCap(entry.usageLimit, entry.used), toCap(entry.dailyLimit, entry.usedToday)]
  .filter((cap): cap is Cap => cap !== null)          // toCap: null for absent / UNLIMITED
const closest = minBy(caps, (cap) => cap.limit - cap.used)   // a full cap is always the closest
return {
  known: true,
  enabled: entry.enabled,
  blocked: entry.enabled && caps.some((cap) => cap.used >= cap.limit),
  count: entry.enabled && closest ? `${closest.used}/${closest.limit}` : null,
}
```
Helper beside it:
```ts
// "Make a poster (0/2)" - the label unchanged when the plan doesn't cap the feature.
export function withPlanCount(label: string, plan: PlanFeatureState): string
```
A string helper (not a wrapper component) so it fits every button shape: raw `<button>`s,
`FormActions submitLabel`, `AiGenerationStatusBadge label`, switch labels. Each call site is
`withPlanCount(t(...), plan)` + `disabled={plan.blocked}` + `title` = one tooltip key
`billing.plan.limitReached` ("Plan limit reached - upgrade for more"; replaces
`billing.plan.dailyLimitReached`). Open handlers check the same flag, so no path opens a modal
past the limit.

`UNLIMITED = -1` is defined twice today (`usePlanFeature.ts`, `DailyLimitsSection.tsx`) —
export it once from `billing/api/merchantSubscriptionApi.ts`, next to the type it describes.

## Per-site notes
- **Gallery**: keep full `posterPlan` / `videoPlan` (today only `.enabled`, lines ~121-122);
  `NewDesignTile` gets a `disabled` prop; Reuse gets `onReuse = posterPlan.blocked ? null : …`
  (disabled, no per-card postfix) plus optional `reuseUnavailableTitle` on `GalleryImageCard`;
  add `disabled:` styles to `PRIMARY_BUTTON`.
- **Post Planner / Campaign Maker / Products**: drop the "limit reached → upgrade link" swap; the
  create button stays, with postfix, disabled when `blocked`. The upgrade `BillingLink` remains
  only for "feature not in plan".
- **Modals**: drop `<PlanLimitNote>`; `submitDisabled` uses `plan.blocked` (was `dailyReached`).
  `GenerateAIImageFormModal` only on its final submit step (Next steps unchanged).

## Dead code removed (project rule — nothing left "for later")
- `src/features/billing/components/PlanLimitNote.tsx` and its `running` concept.
- `PlanFeatureState` fields listed above, and the per-site `atLimit / dailyReached` ternaries
  (Post Planner, Campaign Maker, Products, three modals).
- Duplicate `UNLIMITED` constant.
- i18n (`en.json` + `bn.json`): `billing.plan.runningOfLimit`, `usedOfLimit`, `usedToday`,
  `dailyLimitReached` (→ `limitReached`), `promotions.planner.limitReached`,
  `promotions.campaignMaker.limitReached`, `products.page.limitReached`.
- Comments describing the old "Create becomes an upgrade link" behaviour rewritten.
- Final sweep: grep every removed symbol/key across `src` and run `tsc` with
  `noUnusedLocals` to confirm zero leftovers (imports of `PlanLimitNote`, `BillingLink` where no
  longer used, etc.).

## Code style
Follow the repo's existing conventions (short "why" comments above non-obvious logic, `clsx`,
`useT`, named exports). One concept per name: `blocked`, `count`, `withPlanCount` — no
synonyms. Call sites stay one line per concern (label / disabled / title), no nested ternaries.

## Verification
- `npx tsc -b --noEmit`, `npx vitest run`; new unit tests for `planFeatureState` / `withPlanCount`
  (unlimited → no postfix; `2/2` → blocked; both caps → binding one shown; off → null).
- `npm run dev`, with a test package where the admin set small limits (e.g. products 2, posters
  2/day, videos 1/day, post planner 1 running, campaigns 1 running, single post 2/day):
  every listed button reads `(n/N)`, counts tick after each action (existing `refreshPlanUsage`),
  at the cap it disables with the tooltip and its modal can't open/submit; Inbox and My Posts
  automation labels show the reply counts. Then set everything unlimited → no postfix anywhere.
