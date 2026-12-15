# Show the demo video on the home page

## Context
The demo video (`site.demoYoutubeVideoLink`, youtu.be/3YrL2iDcwu8) is only reachable through the hero's "Watch demo" ghost button, which opens the shared `VideoPopup`. The goal is to make it visible on the home page in two places without changing the hero's layout or visual language (orange gradient `bg-grad`, `border-grad`, orange glow, pulsing play halo, white rounded cards with `shadow-lg`). The user chose **both**:
1. a small floating video card inside the hero graphic that opens the existing popup, and
2. a new large "See it in action" section between the Marquee and LiveDemo that plays inline.

## Reuse (no new video plumbing)
- `src/lib/youtube.ts`: `youtubePosterUrl`, `videoPopupAttrs`
- `src/components/common/VideoPopup.tsx`: already handles any `a[data-video-popup]` click, so the hero card is just a link
- `src/components/ui/InlineVideo.tsx`: poster, scrim, pulsing play button, inline iframe on click
- `src/components/sections/MerchantTalk.tsx`: framing pattern to copy (`rounded-3xl p-3.5 border-grad` frame plus a blurred `bg-grad` glow `::before`, `next/image` poster with `fill`)
- `SectionHeading` / `Eyebrow`, `Container`, `trackAttrs`, `defer-render` utility, `InViewWatcher`

## 1. Hero floating video card
**File:** `src/components/hero/NetworkGraphic.tsx` (+ `NetworkGraphic.module.css`)
- Add an `<a>` card (`.videoCard`) as a sibling of `.floatChat`, positioned at the bottom-right of `.net` (mirroring the chat bubble at the top-left). Final `right`/`bottom` values get tuned so the card doesn't cover the "Campaign Planner" or "Ads Boosting" labels.
- Content: a 16:9 poster thumbnail (`youtubePosterUrl`, `next/image`, about 30cqw wide, rounded 12px) with a small `bg-grad` play button and ping halo, plus a caption row (sparkle icon, "Watch demo", duration chip). White card with the same border, radius, shadow and `cqw` font sizing as `.floatChat`.
- `href={site.demoYoutubeVideoLink}`, `{...videoPopupAttrs(t.ui.a11y.demoVideo)}`, `{...trackAttrs("cta_demo", { location: "hero_card" })}`, `aria-label`. It's a real link, so it isn't `aria-hidden`. The wrapper is `role="img"`, though, so the card goes **outside** the `role="img"` element: wrap `.net` and the card in a relative container, or move `role="img"` onto the inner layer.
- `data-parallax="video"`: extend `HeroParallax.tsx` to also move this element (for example ±18/14px, the same direction as the chat bubble) if it's present. It stays optional so other pages that use the graphic keep working.
- Motion: a gentle float keyframe (like the toasts) under `prefers-reduced-motion: no-preference`, paused when `[data-inview=false]`. Hidden on narrow screens at the same breakpoint that hides `.floatChat`. On mobile, the new section below covers the video.
- Check other callers of `NetworkGraphic` (`grep NetworkGraphic src`). If it's used outside the home page, gate the card with a `showVideo` prop that only `Hero.tsx` passes.

## 2. New "See it in action" section
**New file:** `src/components/sections/DemoVideo.tsx` (server component), `id="demo-video"`
- `SectionHeading` with an eyebrow ("See it in action") and a title ("Watch kothaAI run your page in 2 minutes"), centred.
- Stage: `max-w-[1040px] mx-auto relative`, with a soft `bg-grad` blurred glow behind it (same as MerchantTalk's `before:` glow).
- Frame: a browser-chrome bar (three dots plus a `kothaai.xyz` pill) on top of a `rounded-3xl p-3 border-grad shadow-[0_18px_46px_rgba(238,117,26,.16)]` card, with an inner `relative aspect-video overflow-hidden rounded-2xl bg-ink` that holds `<InlineVideo href={site.demoYoutubeVideoLink} …>`. The poster is `youtubePosterUrl` → `next/image fill`. The children are a top-left badge ("Product demo") and a bottom-left title plus duration, copied from TalkCard's overlay markup.
- 3–4 floating feature chips around the frame (AI Designer, AI Content Writer, Auto Reply, Orders & Alerts), styled like `NetworkGraphic`'s `.label.hot` pills, with a slow float animation. They're hidden at `max560` and are `aria-hidden`.
- Below the frame, an optional row with the existing primary CTA (`Button href="#pricing"`) and a trust line.
- The section gets `defer-render` and `py-(--section-y)`.

**Wire-up:**
- `src/app/[lang]/page.tsx`: render `<DemoVideo />` after the first-screen `<div>` (Hero + Marquee) and before `<LiveDemo />`. Add `"demo-video"` to the `InViewWatcher` ids.
- Content: add `demoVideoSection` (eyebrow, title, badge, playLabel, duration, chip labels, card caption) to `src/content/en/home.ts` and `src/content/bn/home.ts`, and add the type in `src/content/types.ts` if types are declared there. `parity.test.ts` requires en/bn key parity.
- The domain-specific `next/image` config already allows `i.ytimg.com`, because MerchantTalk uses it. Verify this in `next.config.*`.

## Before coding
Per AGENTS.md, skim `node_modules/next/dist/docs/` for `next/image` and any changed conventions in Next 16.3.

## Verification
- `pnpm typecheck && pnpm lint && pnpm test` (the content parity test matters here).
- `pnpm dev`, then open `/en` and `/bn` and check:
  - The hero card sits bottom-right, doesn't cover labels, moves with parallax, and opens the popup with the video.
  - The new section renders under the marquee. The play button swaps in the inline iframe.
  - At 375px wide the hero card is hidden, the section stacks and there's no horizontal scroll.
  - With reduced motion on, there are no float or ping animations.
- `pnpm test:visual`: home snapshots will change. Review the diffs and update the baselines.
- `pnpm size`: confirm first-load JS barely changes. The new section is a server component, and `InlineVideo` is already in the bundle.
