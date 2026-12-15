# Dashboard redesign — step 1: visual mockup

## Context
The admin home (`src/features/dashboard/components/DashboardPage.tsx`) is a dense mix of signals, KPIs, a revenue-vs-cost chart and eight insight panels. The user wants it rebuilt around three clear business questions, with one central period filter, and wants to **see the UI first** before any code changes. Everything else on the current page is removed.

This step only produces a clickable HTML mockup (sample data, no app code touched) for the user to approve. The React/backend work is planned after the design is signed off.

## What the mockup shows

**Sticky header** — "Business overview", date span, and one central filter used by every section:
`Today · 7 days · 15 days · 1 month · 3 months` (switching it swaps the sample data so the user can feel it).

**Business summary (hero strip, top)** — the answer at a glance, built from the three sections:
- Net profit (credits + subscriptions) with change vs previous period
- Credit profit after free-credit cost · Subscription profit (50% share) · Active merchant rate
- One-line health verdict (e.g. "Profitable — free credits ate 18% of credit profit")

**S1 · AI Credits**
- **Free credits given** card (trial + bonus credits gifted on large purchases, bonus shown as a sub-line): credits used by merchants, System AI cost in BDT and USD, profit in BDT (shown negative — it's a giveaway cost)
- **Credits sold** card: credits used by merchants, System AI cost BDT/USD, profit in BDT
- **Summary** card: sold profit − free cost = net credit profit, with a stacked bar (sold profit vs free cost) and margin %
- Chart: free vs sold credit usage over the period (stacked bars)

**S2 · Subscriptions**
- **Free trials** card: trial count (new in period + currently on trial)
- **Paid subscriptions** card: count, total collected, −50% system run, =50% profit
- **Pre-subscriptions** card: count, total collected, −50% system run, =50% profit
- **Summary** card: total subscription revenue, total system share, total profit; donut of paid vs pre-subscribe revenue
- Trial → paid conversion shown as a small badge

**S3 · Merchants**
- **New**, **Active**, **Inactive** merchant cards with change vs previous period and a share bar (active/inactive of total)
- **Top 3 merchants** podium-style list (name, revenue, credits used)

Each section gets its own accent, a section heading with one-line explanation, and responsive layout (phone → 4-column desktop). Light/dark both supported. Currency via `৳` / `$` formatting matching `formatTaka` / `formatUsd` in `src/shared/lib/currency.utils.ts`; palette consistent with `TREND_COLORS` (`src/shared/lib/chartColors.ts`) and the `CARD` surface (`src/shared/ui/surface.ts`).

## Steps (after approval of this plan)
1. Run Artifact quickstart, then write a single self-contained HTML mockup at
   `/private/tmp/claude-501/-Volumes-Workspaces-TechVius-kothaAI-Codes-kothaai-admin-app/362560f0-e2de-4ab5-8140-28f62b7cc138/scratchpad/dashboard-mockup.html`
   with realistic sample data for all five ranges and inline SVG charts.
2. Publish it as a private Artifact and share the link. No files in the repo are changed.
3. Iterate on the mockup from feedback.

## Data gaps to resolve in the build phase (not part of this step)
Found while reading `src/features/dashboard/api/dashboardApi.ts` and the backend (`kothaai-backend/.../shared/util/AnalyticsRange.java`, `dashboard/admin/AdminDashboardService.java`):
- Backend `AnalyticsRange` only has `TODAY | THIS_MONTH | LAST_90_DAYS` → needs `LAST_7_DAYS`, `LAST_15_DAYS`, `LAST_30_DAYS`, `LAST_90_DAYS` (plus bucket sizes).
- Dashboard response has no split of credit usage into free/bonus vs purchased, no bonus-credit totals, no pre-subscription (`PRE_SUBSCRIBED`) revenue, no top-3 merchants by revenue+usage in one list. These need new fields in `AdminDashboardResponse`.
- Then: replace `DashboardPage.tsx` sections, delete now-unused `DashboardKpis`, `InsightPanels`, `SignalsPanel`, `signals.ts`(+test) and related components.

## Verification
- Open the published artifact; switch every range; check phone width (no horizontal scroll) and dark mode.
- User confirms layout/content before any repo code is written.
