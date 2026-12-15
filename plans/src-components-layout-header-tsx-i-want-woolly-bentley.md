# Plan: highlight the 15-day Free Trial in the hero

## Context
The goal is to promote a **15-day Free Trial** on the home hero (`src/components/sections/Hero.tsx`).

The hero has two constraints:
- It must fit one screen. `HeroFit` measures the copy and scales it down.
- It's checked against the locked design (`design/reference.html`).

So the offer goes in places that already exist and adds **no height**:
- The pill above the headline becomes the offer.
- The main button becomes the trial button.

You chose this option. The trial terms (card or no card) aren't confirmed, so:
- The copy says only "15 দিন" / "15 days".
- The hidden FAQ item `free-trial` stays hidden.

## Design

```
[15 দিন FREE]  Trial শুরু করুন, আজই  →      ← pill, links to signup
আপনার Business-এর নতুন AI Employee …
[ 15 দিন Free Trial নিন → ]  [ ▶ Live Demo দেখুন ]
```

**The offer pill** keeps the current pill's shape, size, border and shadow (Hero.tsx line 26 classes):
- **Left:** a badge in the primary-button style: `bg-grad text-ink`, rounded-full, `px-2.5 py-0.5`, 13px, extra-bold, no wrapping. It replaces the pulsing dot (`.live`), and the gradient becomes the eye-catcher.
- **Middle:** the text, in the same 15px semibold `text-ink-2` as today.
- **Right:** `ArrowRightIcon` at 16px.
- **Behaviour:** the whole pill is a link to `site.signupUrl`. It's external, so `SmartLink` opens it in a new tab, like the header button. On hover the border turns orange (`hover:border-orange`), the same as ghost buttons. It has `max-w-full`, so at 320px the text can wrap but the badge never breaks.
- **Analytics:** `trackAttrs("cta_start", { location: "hero_offer" })`. The existing event is reused, so no change to `src/lib/track.ts`.

**The main button** `hero.primaryCta` gets its new label and its link changes from `#pricing` to `site.signupUrl`. The tracking stays `cta_start` with location `hero`.

## Changes
| File | Change |
|---|---|
| `src/content/bn/home.ts` | `hero.eyebrow` becomes `hero.offer: { badge: "15 দিন FREE", text: "Trial শুরু করুন, আজই" }`; `hero.primaryCta` becomes `"15 দিন Free Trial নিন"` |
| `src/content/en/home.ts` | `hero.offer: { badge: "15 DAYS FREE", text: "Start your trial today" }`; `primaryCta: "Start 15-day Free Trial"` (`TODO(content): review`) |
| `src/components/sections/Hero.tsx` | The pill becomes the offer link (`SmartLink`, the existing pill classes plus the hover state); the primary `Button` links to `site.signupUrl`; imports `site` |
| `docs/seo-checklist.md` | A new row under deviations: "Hero pill → 15-day trial offer; hero CTA → signup" |

`hero.eyebrow` is used only in Hero.tsx; I'll check this with a search before removing it. The bn/en key shape is enforced by `Content` and `parity.test.ts`, so both files change together.

## Not doing
- No trial terms ("কোনো Card লাগবে না"). The `free-trial` FAQ stays hidden until the terms are confirmed.
- No change to the final CTA, the pricing section, the inner-page intro or the mobile sticky bar. The intro and the sticky bar already say "Free Trial" and go to signup.
- No site-wide banner.

## Verification
- `pnpm typecheck`, `pnpm lint`, `pnpm test` (parity test included), `pnpm format:check`.
- `pnpm build`, then Playwright screenshots of the hero at 1440, 1024, 390 and 320px for `/` and `/en`. Check:
  - The pill reads well.
  - There's no horizontal overflow at 320px.
  - The hero still fits the first screen.
- `pnpm test:visual`: the hero diff should stay close to its current value (the text changes; the size doesn't).
- The pill and the main button both link to `https://app.kothaai.xyz/register`.
- The changes are left uncommitted.
