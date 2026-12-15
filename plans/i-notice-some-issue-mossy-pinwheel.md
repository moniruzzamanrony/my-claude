# Fix inconsistent font sizes, spacing and oversized cards (mobile first), no redesign

## Context
The site looks large and messy on phones: text sizes vary, spacing is uneven, and cards are bulky. The audit found these root causes:

1. **Dead heading selectors (the biggest cause).** The markup uses `<h1>` (hero), `<h2>` (all 9 home section headings) and `<h3>` (process cards). `templatemo-chain-app-dev.css` still targets `.left-content h2`, `.section-heading h4` and `.process-step h5`. So these headings fall back to Bootstrap defaults: 40, 32 and 28px at weight 500, with the `<em>` shown italic and uncoloured. The process cards get 28px titles inside 210px-wide cards.
2. **No shared type scale.** There are no font-size variables. Card titles use 9 sizes (15.5–26px), body text 7 sizes (13–16px) and badges 10–13px. The global `p` line-height is 30px (2.0), which makes text look loose.
3. **Desktop spacing that never shrinks.** Examples:
   - hero top padding 226px on phones
   - `.svc-hero` top padding 120px
   - footer padding-top 260px, and the footer `h4` margin gets bigger on mobile
   - `margin: 0 18%` on the Services and Contact intro paragraphs squeezes them on phones
   - `.contact-channels` bottom margin 60px
   - showcase sections pad top and bottom, so the gaps between them double
4. **Cards with no mobile rules.** Examples: `.review-card` padding 35/30, `.project-slider` fixed height 210px, `.offer-features` stays 2 columns at 360px, `.offer-actions` does not wrap, and showcase.css has no 767px breakpoint at all.
5. **Header logo** is set inline to `height:100px` on all 9 pages. The mobile header is also 100px tall.

**Approach:** fix only sizes and spacing. Colours, layout and components stay as they are. Most work is CSS. The only HTML change is the logo's inline style.

## Changes

### 1. Add a type scale to the existing `:root` (`frontend/assets/css/templatemo-chain-app-dev.css:131-150`)
Add these next to the existing `--section-*` variables:

| Variable | Desktop | ≤991 | ≤767 |
|---|---|---|---|
| `--fs-h1` | 44 | 36 | 30 |
| `--fs-h2` | 32 | 28 | 24 |
| `--fs-card-title` | 18 | | 17 |
| `--fs-body` (line-height 1.7) | 15 | | |
| `--fs-card-body` | 14 | | |
| `--fs-lead` | 17 | | 15 |
| `--fs-small` | 13 | | |
| `--fs-badge` | 11 | | |
| `--fs-btn` | 15 | | 14 |

Also change the global `p` line-height from `30px` to `1.7`.

### 2. Point the dead heading rules at the real tags (templatemo css)
- `.main-banner .left-content h2` → `h1`, at lines 825, 1351, 1372. Use `var(--fs-h1)`, weight 700, line-height 1.25, and drop the fixed 70px line-height.
- `.section-heading h4` / `h4 em` (157, 165) → `h2` / `h2 em`, using `var(--fs-h2)`, weight 700, line-height 1.3. The `em` gets the brand colour, not italic. Keep the footer `h4` rule untouched.
- `.process-step h5` (2551) → `h3`, using `var(--fs-card-title)`.

### 3. Map existing rules onto the scale (values only, no structure changes)
- **Section titles → `var(--fs-h2)`:** `.svc-section h2`, `.svc-demo h2`, `.svc-more h2` (services.css), `.ws-head h2` (showcase.css, 42px today). Remove the now-redundant per-breakpoint overrides.
- **Page h1 → `var(--fs-h1)`:** `.svc-hero h1` (services.css:454/812/830).
- **Card titles → `var(--fs-card-title)`:**
  - `.svc-body h3`, `.svc-steps h3` (services.css)
  - `.offer-body h3` (packages.css)
  - `.ws-other h3`, `.ws-pkg-title strong` (showcase.css)
  - `.project-card-body h4`, `.about-us .why-tile h3` (templatemo css)
  - The featured `.svc-card--featured h3` stays larger at 22px on desktop and drops to 20px on mobile.
- **Card body text → `var(--fs-card-body)`, line-height 1.6:** `.svc-body p`, `.svc-points li`, `.offer-tagline`, `.offer-features li`, `.ws-other p`, `.ws-pkg-inner li`, `.ws-caption p`, `.svc-steps p`, `.project-card-body p`, `.process-step p`, `.review-card p`, `.svc-demo-item`.
- **Lead text → `var(--fs-lead)`:** `.svc-lead`, `.ws-head p`, `.svc-section-intro`.
- **Badges and labels → `var(--fs-badge)`:** replaces the 10, 10.5 and 11.5px sizes on `.offer-kind`, `.offer-badge`, `.ws-pkg-badge`, `.cc-badge`, `.offer-save`, `.slide-label`, `.project-type-badge`, `.ws-scroll-hint`.
- **Add a line-height** to the three paragraphs that still inherit 30px: `.ws-pkg-empty p`, `.svc-demo-success p`, `.package-modal-success p`.

### 4. Mobile spacing fixes
**templatemo css:**
- `.main-banner` top padding: 226px → about 150px at ≤767. Hero `p` margin-bottom 45 → 28. `.hero-trust-bar` margin-top 32 → 22.
- Reset `margin: 0 18%` to 0 at ≤991 for `.services .section-heading p` (874) and `.pricing-tables .section-heading p` (1171). Add them to the existing reset at line 2276.
- `.card-carousel-controls` margin-top 44 → 28 at ≤767.
- Footer at ≤767:
  - padding-top 260 → about 200, but check visually so the background artwork still clears
  - `.footer-widget h4` margin-top 45 → 24
  - copyright margin-top 50 → 30
- Mobile header 100px → 80px, with nav margin-tops adjusted to match.

**services.css:**
- `.svc-hero` top padding 120 → 100 at ≤767.
- `.svc-section-intro` margin-bottom 36 → 28.
- `.svc-hero-price strong` 32 → 26.

**contact.css:** `.contact-channels` margin-bottom 60 → `var(--section-heading-space)` at ≤767.

**showcase.css:**
- Add `.ws-section + .ws-section { padding-top: 0 }` to stop the doubled gaps.
- `.ws-demos-col` margin-bottom 44 → 32.

**Policy pages** (inline `<style>` in `cr-pricing.html`, `service-pricing.html`, `privacy-policy.html`): add one `@media (max-width: 767px)` block to each:
- `.policy-page` top padding 140 → 110
- `h1` 36 → 28
- `.policy-section` margin-bottom 40 → 28

### 5. Mobile card fixes
- **templatemo css, ≤767:**
  - `.review-card` padding → `24px 20px`; quote icon 36 → 28
  - `.project-slider` height 210 → 180
  - `.project-card-body` padding → 20px
  - `.process-step` padding → `20px 18px`; number circle 48 → 40
- **packages.css:**
  - `.offer-features` → `repeat(2, minmax(0,1fr))`, one column at ≤575
  - `.offer-actions` → `flex-wrap: wrap`
  - `.offer-col` max-width 440px, centred at ≤767, to match the services bento
- **services.css:**
  - featured `.svc-icon` 56 → 46 at ≤767
  - `.svc-bento` gap 24 → 16 at ≤767
  - `.svc-mini span` 15.5 → 14 at ≤575 (two per row on phones)
- **showcase.css,** new `@media (max-width: 767px)` block:
  - `.ws-head` stacks (column, gap 8)
  - `.ws-num` → 56
  - `.ws-pkg-inner` left padding 56 → 20
  - `.ws-pkg-head` padding → `16px`
  - `.ws-other` padding → `22px 18px 18px`, icon 56 → 46
  - grid gap 22 → 16
- **contact.css:** move `.cc-badge` (≤767) so it can't overlap the text: place it inline under the name instead of `right: 56px`.

### 6. Header logo (9 HTML files)
Remove `height:100px` from the inline style on the header logo `<img>`. Add a CSS rule `.header-area .logo img { height: 72px }`, 56px at ≤767. Files:
- `index.html:266`
- `cr-pricing.html:192`
- `service-pricing.html:194`
- `privacy-policy.html:148`
- `services/*/index.html:134` (5 files)

### Out of scope
- Colours, layout and section order: no redesign.
- Removing dead CSS (`.service-item`, `.box-item`, the duplicate mobile-nav block) and normalising 992/991 breakpoints. These don't change what users see. I can do them separately if wanted.

## Files touched
- `frontend/assets/css/templatemo-chain-app-dev.css`: variables, heading retargeting, mobile spacing and cards
- `frontend/assets/css/services.css`, `packages.css`, `showcase.css`, `contact.css`: map onto the scale, plus mobile fixes
- `frontend/index.html`, `cr-pricing.html`, `service-pricing.html`, `privacy-policy.html`, `services/*/index.html`: logo inline style; the three policy pages also get the mobile media block

## Verification
1. Serve the site:
   - Ideally with the backend (`STATIC_DIR=../frontend`, `http://localhost:7002`), so the packages, projects and reviews cards render.
   - Otherwise statically: `cd frontend && python3 -m http.server 7001`. The packages, projects and reviews cards stay empty this way.
2. In Chrome, screenshot these pages before and after at 375px, 768px and 1280px widths:
   - `index.html`
   - one service page (`/services/website-ecommerce/`)
   - `privacy-policy.html`
3. Check:
   - headings are consistent (hero h1, then section h2, then card titles)
   - the `<em>` in headings is coloured and not italic
   - no horizontal scroll at 360px (`document.documentElement.scrollWidth === innerWidth`)
   - cards are noticeably more compact on mobile
   - desktop looks essentially unchanged apart from the heading fixes
