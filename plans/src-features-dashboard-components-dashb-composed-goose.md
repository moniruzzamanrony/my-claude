# Free trial card on the admin dashboard

## Context
Admins can't see what free trials cost us. The dashboard needs a **Free trial** card showing:
- how many users are on a trial right now
- the total expense: the real Gemini cost, converted to BDT
- the total cost: what those trial users were charged in credits × price per credit, so it includes our profit %

Clicking into the card should list the trial users. Each user expands to their full package history, and every package shows the expense and cost from that package's own dates.

Today no endpoint returns a user's subscription history or any trial-only figures, so this change spans **kothaai-backend + kothaai-admin-app**.

The user also asked for meaningful names, best practices, and dead code removed. Dead code removal is limited to the files this change touches; anything else gets reported, not changed.

**Decisions (from the user):**
- Card totals follow the **dashboard period** (Today / This month / 90 days).
- The user count is "on a trial right now".
- The drill-down shows expense and cost **per package row**.
- Dead code: **touched area only**.

**Definitions (existing, reused):**
- Trial: any `MerchantSubscription` with price null or 0, the same rule as `MerchantSubscriptionService.isFreePlan`.
- Expense: `sum(UsageHistory.totalChange)` (USD) × `AiCredit.usdToBdtRate`. The dashboard already calls this `aiCost`.
- Cost: `sum(changeInAiCredit)` × `AiCredit.pricePerAiCredit`. The dashboard already calls this `creditValue`. It uses today's settings, the same limitation the dashboard already has.
- Trial usage in a period: usage rows inside the period that were made while the merchant had a free subscription running. The check is `exists`, so overlapping rows never double-count.

## Backend (`kothaai-backend`, package root `xyz.kothaai.backend`)

| # | File | Change |
|---|------|--------|
| 1 | `billing/usage/UsageHistoryRepository.java` | Add `sumFreeTrialUsageBetween(from, to)`, returning `UsageTotalsView` with the same aliases as `sumBetween`. Add `sumFreeTrialUsageByMerchantBetween(merchantIds, from, to)`, returning a new `MerchantUsageCostView {merchantId, runs, credits, costUsd}`. Both are JPQL with `exists (select 1 from MerchantSubscription ms where ms.merchantId = uh.merchantId and ms.startDate <= uh.createdDate and ms.endDate > uh.createdDate and (ms.price is null or ms.price = 0))`. |
| 2 | `billing/usage/dto/MerchantUsageCostView.java` | New projection interface. |
| 3 | `billing/usage/UsageHistoryService.java` | Add thin wrappers `getFreeTrialTotals(from, to)` and `getFreeTrialTotalsByMerchant(ids, from, to)`. |
| 4 | `billing/subscription/MerchantSubscriptionRepository.java` | Add `findByMerchantIdOrderByStartDateDesc(merchantId)`. Add `findFreeTrialMerchantsBetween(from, to, Pageable)`: free subscriptions overlapping `[from, to)`, grouped by merchant, returning `FreeTrialMerchantView {merchantId, trialStart, trialEnd}`, newest trial first, with a `countQuery`. |
| 5 | `billing/subscription/FreeTrialMerchantView.java` | New projection interface. |
| 6 | `billing/subscription/MerchantSubscriptionService.java` | Add `getHistory(merchantId)` and `getFreeTrialMerchants(from, to, pageable)`. |
| 7 | `merchant/MerchantAdminService.java` | Add `countFreeTrialCustomers()`, which reuses the existing `FREE_PLAN` register spec (same rule as the customer status pill). Add `listFreeTrialCustomers(range, pageable)`: one page of merchants, one grouped usage query, then `merchantService.getCompanyNames`. Add `getSubscriptionHistory(merchantId)`: a 404 for an unknown merchant, then each subscription with its usage from `getMerchantTotals(merchantId, start, min(end, now))`. That's one small query per package, and a user has only a handful of packages. |
| 8 | `merchant/MerchantAdminController.java` | Add `GET /admin/merchants/free-trials?range=&page=&size=` (literal path, so it wins over `/{merchantId}`) and `GET /admin/merchants/{merchantId}/subscriptions`. |
| 9 | `merchant/dto/UsageCostResponse.java` | New record `(runs, aiCost, aiCostUsd, creditValue)` with a static `of(UsageTotalsView-like values, rate, price)`. It is shared by the card, the list rows and the history rows, so the BDT math lives in one place. Uses `AdminDashboardResponse.money` scale rules (BDT 2, USD 4). |
| 10 | `merchant/dto/FreeTrialCustomerResponse.java` | New record `(merchantId, companyName, trialStart, trialEnd, onTrial, UsageCostResponse usage)`. |
| 11 | `merchant/dto/SubscriptionUsageResponse.java` | New record `(MerchantSubscriptionResponse subscription, boolean freeTrial, UsageCostResponse usage)`. It reuses the existing `MerchantSubscriptionResponse.from`. |
| 12 | `dashboard/admin/AdminDashboardResponse.java` + `AdminDashboardService.java` | Add `FreeTrial freeTrial` = `(long currentUsers, UsageCostResponse usage)` for the selected period. The current period only, no previous-period comparison. |

Conventions to follow (from `~/ai/kothaai-backend/CLAUDE.md`):
- Controller stays thin and wraps results in `ApiResponse`. The admin class-level `@PreAuthorize` already covers the new routes.
- Records for responses, matching `AdminDashboardResponse`.
- Throw `AppException.NotFoundException`.
- Sparse comments that explain *why*.
- No schema change, so no Liquibase changeset. `usage_histories` is already indexed on `(merchant_id, created_date)`.

## Admin app (`kothaai-admin-app`)

| # | File | Change |
|---|------|--------|
| 13 | `src/features/dashboard/api/dashboardApi.ts` | Add `DashboardFreeTrial {currentUsers; usage: UsageCost}` and `freeTrial` on `Dashboard`. |
| 14 | `src/features/customers/api/customerApi.ts` | Add `UsageCost`, `FreeTrialCustomer` and `SubscriptionUsage` types. Add `getFreeTrialCustomers({range, page, size})` and `getSubscriptionHistory(customerId)`. Reuse the existing `CustomerSubscription` type. |
| 15 | `src/features/customers/hooks/useFreeTrialCustomers.ts`, `useSubscriptionHistory.ts` | New hooks, one per file, mirroring `useCustomerDetail`. Keys: `['customers','free-trials',range,page]` with `keepPreviousData`, and `['customers',id,'subscriptions']`. |
| 16 | `src/features/dashboard/components/InsightPanels.tsx` | Give `Panel` an optional header `action` (a button styled like the existing "Details →" link) so a panel can open a modal. Add `FreeTrialPanel`: a big "users on trial now" number, then a `dl` with "Total expense" (BDT, USD caption) and "Total cost" (BDT) for the period, then a "View users →" button. |
| 17 | `src/features/dashboard/components/FreeTrialUsersModal.tsx` | New `Modal size="xl"`, rendered as `{open && …}` per the admin CLAUDE.md note on `Modal`. A paged table of trial users (company, trial dates, On trial / Ended `PILL`, expense, cost) using `TABLE_*` and `Pagination`. A row expands to `SubscriptionHistoryTable`. Includes a link to `/users/:id`, plus skeleton and `ErrorNotice` states. |
| 18 | `src/features/dashboard/components/SubscriptionHistoryTable.tsx` | New inner table (labelled, like `UsageRegisterTable`'s expanded rows). Columns: package, price/"Free trial" pill, start–end, status pill, expense, cost. |
| 19 | `src/features/dashboard/components/DashboardPage.tsx` | Add `<FreeTrialPanel dashboard={data} range={range} />` to the panel row, with the grid at `@2xl:grid-cols-2 @5xl:grid-cols-4`. Add a skeleton tile if needed. |

Patterns to mirror:
- `CreditLiabilityPanel`: the panel body.
- `CustomersPage` + `CustomerUsageModal`: page state holding a selection and opening a modal.
- `UsageRegisterTable`: expandable rows and the a11y label on the nested table cell.
- `formatTaka` / `formatUsd` from `shared/lib/currency.utils`.

UI copy is plain English. Labels are "Total expense" and "Total cost", each with a short hint ("AI API cost to us" / "charged incl. profit").

## Not doing
- No trial column or filter on the Customers page, since `?status=FREE_PLAN` already exists.
- No previous-period comparison badge on the card.
- No tests, matching the dashboard feature, which has none. I'll verify with a throwaway `*.tmp.test.tsx` and then delete it, per the admin Lessons.
- No cleanup outside the touched files. Anything spotted there gets reported, not removed.

## Risks
- Expense/cost are recomputed with **today's** rate and price per credit. History changes if an admin edits the settings, the same as the existing dashboard figures.
- The JPQL `exists` crosses into `MerchantSubscription` from the usage repository. That's acceptable because it is read-only and keyed by `merchantId`. The alternative was a Criteria helper in `MerchantSubscriptionQueries`, which needs an EntityManager query for sums.

## Verification
- Backend: `JAVA_HOME=$(/usr/libexec/java_home -v 25) ./mvnw -q -o compile -DskipTests`. Don't boot a second instance; ask the developer to restart theirs, then:
  - `GET /api/v1/admin/dashboard?range=THIS_MONTH` → check `freeTrial`.
  - `GET /api/v1/admin/merchants/free-trials?range=THIS_MONTH`.
  - `GET /api/v1/admin/merchants/{id}/subscriptions`.
  - Cross-check one user's trial row against `GET /usage-histories/admin?search=<id>`.
- Admin:
  - `npx tsc -b --noEmit` (baseline 0 errors).
  - `npm run lint` (baseline 2 pre-existing errors).
  - `npx prettier --write` on the new files.
  - `npm test`.
  - Throwaway modal test with mocked API and stubbed `showModal`.
  - Check what Vite on :4600 is serving (`curl localhost:4600/src/...`), then look at the dashboard in the browser.
- Self-review `git diff` in both repos. Leave everything uncommitted.
- After approval and implementation: record the new endpoints and the trial definition in both `~/ai/*/CLAUDE.md` files.
