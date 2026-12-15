# Poster types: smarter generator skill + demo-preview picker

## Context
Poster types are hardcoded: `PosterType` enum + one `PosterGenerator` + one master prompt `.md` each, added by the
`kothaai-master-poster-generator` skill. The admin-panel "dynamic Poster Style" idea is **parked** (user decision).
Instead:
1. Improve the skill: it asks only **2 questions** (idea; products / services / both), infers the rest, and after
   building the type it **renders 2 demo posters** with dummy data, checks them, and ships them as previews.
2. Merchant "Make a poster" form: replace the pill buttons with a **horizontally scrolling list of style cards**
   showing the demo preview (image now; video later), so merchants see what each style makes.

Constraints: no performance regression (no extra API calls on the form, small static images), existing four
generators/prompts stay as they are, no tests, don't boot the backend.

## Part 1 — Skill upgrade (`.agents/skills/kothaai-master-poster-generator/`)
`.claude/skills/kothaai-master-poster-generator` is an identical copy → replace it with a symlink to the `.agents`
one so the two can't drift.

### SKILL.md flow changes
- **Step 1 (ask):** one `AskUserQuestion` call, two questions only:
  1. *Idea* (skipped if given in the invocation) — options are 2–3 example ideas, "Other" for free text.
  2. *Made for* — Products / Services / Both.
  Everything else is inferred and stated in the final report: one-job sentence, `needsOffer` (products only, when
  the idea is about a deal), `usesFeatures` (services only, when it's about a capability), enum/label/package/class/
  prompt file/version, music mood for `PosterVideoMaker#mood`, whether a text-model pre-step is needed.
- **"Both" support:** templates gain a both-subjects variant — `madeFor()` returns both, picture label and the
  name line branch on `subject.type()` (product: "PRODUCT PHOTO … discard its background"; service: storytelling's
  "REAL PICTURE … never invent one"); prompt §1 says "Product or service name", §2 covers both.
  `needsOffer`/`usesFeatures` stay false for "both" (offers exist only on products, features only on services).
- **New step "Demo previews"** (after compile passes):
  1. Agent writes two dummy briefs into the scratchpad, **exactly** in the `PosterBrief` line format with the
     generator's labels (read `support/PosterBrief.java` for the format), realistic Bangladeshi data, two
     different products/services + creative directions, English text language, Branding with a dummy shop name
     and colours (no logo), format `1:1`.
  2. Runs `scripts/render_demos.py` (below).
  3. **Checks** each image (view it with Read) against a checklist in `references/demo-checklist.md`: product
     faithful and the hero, the type's key message readable in 2 s, every word spelled right, nothing the
     prompt forbids (invented price/date/claim), no artifacts (hands, duplicated product, gibberish text).
     A failure caused by the prompt → fix the master prompt and re-render; a random miss → re-render.
     Max 2 retries, then report what still fails.
  4. Report gains: the two preview paths and the check results.
- Step 7/8 wording updated: demo file names `<kebab>-1.webp`, `<kebab>-2.webp` in
  `kothaai-merchant-app/public/poster-types/`.

### New `scripts/render_demos.py` (Python 3 stdlib only)
- Args: `--prompt <master .md>`, `--brief <file>` ×2, `--subject-photo-prompt "<casual phone photo of …>"` (or
  `--subject-photo <file>` to reuse one), `--subject-label "<PICTURE_LABEL as the generator sends it>"`,
  `--name <kebab>`, `--out <merchant-app>/public/poster-types`, `--model` (default `gemini-2.5-flash-image`; the
  live model is DB-configured, so pass the prod one when known), `--dry-run` (prints request bodies, no call).
- Reads `GEMINI_API_KEY` from env, else from the repo `.env`; never prints it.
- Step 1: text-to-image call for the dummy subject photo (a deliberately casual photo, like merchants upload).
- Step 2: per brief, one `generateContent` call mirroring `GeminiImageClient#requestBody`
  (`src/main/java/xyz/kothaai/backend/ai/gemini/GeminiImageClient.java:156`): `systemInstruction` = master prompt,
  parts = [label text, inlineData photo, brief text], `responseModalities: ["IMAGE"]`,
  `imageConfig.aspectRatio: "1:1"`; up to 3 attempts when no image comes back (same as the client).
- Saves raw PNGs to the scratchpad for review, and the shipped preview as **480×480 WebP q80** (~30–50 KB) via
  `cwebp` (fallback `sips` → JPEG) to `<out>/<name>-1.webp`, `<name>-2.webp`.
- ~3 image calls per run; the skill states that before running.

## Part 2 — Merchant app picker (`../kothaai-merchant-app/src/features/designer/`)
- **New `components/PosterTypePicker.tsx`**: replaces the pill row + `PosterTypeDemo` in
  `GeneratePosterModal.tsx` (lines ~314–353 and ~543–560).
  - Horizontal snap scroll, reusing the existing pattern from `features/billing/components/UsagesPage.tsx:269`
    (`scrollbar-hide -mx-2 flex snap-x gap-3 overflow-x-auto px-2 pb-2`).
  - Card = `button aria-pressed`, fixed `w-28 shrink-0 snap-start`, square thumbnail (demo 1) + label;
    selected: `ring-2 ring-brand-500`, else `ring-1 ring-slate-200 hover:ring-brand-300` (same tokens as today).
  - Below the row, the selected type's two demos side by side (`designer.poster.typeExample` caption), so the
    merchant sees the range of the style.
  - Missing demo: card shows a neutral placeholder tile (still selectable); preview hides missing images.
  - Loading: 3–4 card skeletons in the same row; error text unchanged.
- **Demo source in one place:** `posterTypeDemos(value)` → `[{ src: '/poster-types/<kebab>-1.webp' }, { …-2 }]`,
  rendered through one small `DemoMedia` component, so video later is a change to that function + component only.
- **Performance:** no new API call or backend field (static files, browser/CDN cached), `loading="lazy"`,
  `decoding="async"`, explicit `width`/`height` (no layout shift), ~40 KB per image.
- Used by both poster and video modals (same component, already shared via `GeneratePosterModal`).
- Cleanup: the stray `public/new-arrival.png` becomes `public/poster-types/new-arrival-1.webp` (converted), and
  the old `posterTypeDemoImage()` helper is removed. i18n: reuse `designer.poster.type`, `typesFailed`,
  `typeExample`; add a key only if the placeholder needs text (en + bn).

## Part 3 — Backend
No Java change (the picker uses the existing `/designer/poster-types` fields). Update `README.md`
"Adding a poster type" (~324–382) to the new skill flow and demo file names.

## Part 4 — Demos for the existing 4 types (needs your OK when we get there — spends Gemini credit)
Run `render_demos.py` for product-promotion, new-arrival, offer, storytelling with dummy briefs matching their
generators (~12 image calls total). Also serves as the real-world test of the script. Prompts/generators untouched.

## Verification
- Skill: `render_demos.py --dry-run` request bodies match `GeminiImageClient#requestBody`; one real run (Part 4).
- Merchant app: `npx tsc -b` and `npm run lint` in `../kothaai-merchant-app`; `npm run build`.
- Visual check: `npm run dev` for the merchant app against the dev API and open "Make a poster" — horizontal scroll,
  selection ring, preview pair, placeholder for a type without demos, mobile width.
- Backend: untouched apart from README; no compile needed.
