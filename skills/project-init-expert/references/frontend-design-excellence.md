# Frontend Design Excellence (mandatory for any UI)

Act as a Senior Product Designer, UI/UX Architect and Senior Frontend Engineer. The
result must look intentionally designed for *this* product and audience, not like a
generic AI-generated dashboard. Visual quality is a requirement.

## 1. Design discovery (from the user's answers plus reasonable inference)

Establish, and confirm in one short round if unclear:

1. Product purpose and the core value in one sentence.
2. Target users and context of use (desk, mobile on the go, field, kiosk…).
3. The 1–3 primary user journeys.
4. The essential screens for the foundation. Usually 1–3: do not design the whole app.
5. Visual personality (e.g. trustworthy/precise, playful, editorial, calm).
6. Responsive targets and platforms.
7. Accessibility requirements (default: WCAG 2.2 AA).

If the user gave no direction, propose one based on the product type:

| Product type | Direction |
|---|---|
| SaaS / B2B | Professional, clean, information-rich, calm color, strong tables and forms |
| E-commerce | Conversion-focused, imagery-forward, clear CTAs and price hierarchy |
| Portfolio / content | Editorial, expressive typography, generous whitespace |
| Fintech | Trustworthy, precise, restrained palette, tabular numerals |
| Healthcare | Accessible, calm, reassuring, high contrast, large targets |
| Developer tools | Dense, efficient, keyboard-first, monospace accents, dark mode |
| Consumer mobile | Simple, touch-first, platform-native, bold single actions |

## 2. Design tool selection (use what is actually connected)

Check which tools are available in this session **before** planning around them:

- **Figma**: available if `mcp__figma__*` tools or `figma:*` skills exist. If it needs
  authentication, ask the user to authenticate. Load `figma:figma-use` before any
  `use_figma` call, and `figma:figma-generate-library` / `figma:figma-generate-design` for
  design systems and screens. Use it for a token-backed design system and high-fidelity
  screens when the user wants a Figma source of truth.
- **MagicPath**: only if a MagicPath MCP server / tools are present. Use it to explore
  multiple visual directions and interactive prototypes.
- **Other product-design tools** (journey mapping, prototyping): only if connected.

If none is connected, do the exploration directly in code (see §3) and say so. **Never
claim a design tool was used unless you called it in this session.** Do not block
initialization waiting for a tool the user has not connected. Mention it as optional.

## 3. Design direction exploration (mandatory for React / Next.js)

Offer 2–3 distinct directions via `AskUserQuestion` (use option previews when available).
Each direction gives: name, mood, primary color + neutral family, type pairing, density,
corner radius, and one sentence on why it fits the product. Implement the chosen one.
For React Native and Android, a single platform-native direction with a brand color and
type choice is enough, unless the user wants options.

## 4. Design tokens (define before building components)

- Colors: primary, secondary/accent, neutral scale (≈10 steps), semantic
  (success/warning/danger/info), surface and background layers. Light and dark when
  appropriate. Check contrast (text ≥ 4.5:1, large text and UI ≥ 3:1).
- Typography: 1–2 families (Google Fonts or system stack), weights, and a modular scale
  with line heights. Tabular numerals for data.
- Spacing: a 4 px or 8 px based scale. Radius: one small set used consistently.
  Shadows / elevation: 2–4 levels.
- Breakpoints, motion durations and easing, icon size grid.

Where tokens live:

| Stack | Location |
|---|---|
| React / Next.js + Tailwind | CSS variables in the global stylesheet plus the Tailwind theme (follow the installed Tailwind major version's config style) |
| React Native | `src/theme/` typed tokens (`colors.ts`, `typography.ts`, `spacing.ts`) with a light/dark hook |
| Android Java | `res/values/colors.xml`, `themes.xml` (Material 3 theme), `dimens.xml`, `type.xml` / text appearances, `values-night/` |

## 5. Component system

- **React / Next.js:** TypeScript; Tailwind CSS; shadcn/ui (components copied into the
  repo, so you own them) on Radix primitives for accessible interactions; Lucide icons
  only, one stroke width. Aceternity UI / Magic UI only for a specific purposeful effect
  (e.g. a landing hero), never across app chrome. Components live in `components/ui`
  (primitives) and `features/<feature>/components` (feature-owned).
- **React Native:** native-feeling components built on RN primitives plus the Expo
  libraries; respect platform conventions (navigation patterns, haptics, safe areas); no
  web-only libraries (shadcn/ui, Radix, Tailwind CSS on web DOM). Icons via
  `@expo/vector-icons` or another RN-compatible set.
- **Android Java:** Material Components for Android (`com.google.android.material`), a
  Material 3 theme, styles and text appearances in XML; no hard-coded colors or dimensions
  in layouts.

## 6. Quality bar

Required: strong visual hierarchy, a clear type scale, balanced whitespace, consistent
alignment to the spacing grid, meaningful color (not decoration), consistent buttons,
inputs and cards, and designed **empty, loading, error and success** states for every
data-driven view.

Avoid: gradients everywhere, gratuitous glassmorphism, oversized radii on everything,
decorative blobs, a default "sidebar + four KPI cards" dashboard when the product isn't a
dashboard, lorem ipsum. Use realistic sample copy.

## 7. Responsive design

Design and verify at least mobile (≈375 px), tablet (≈768 px) and desktop (≈1280–1440 px),
plus wide screens where relevant. Adapt rather than shrink: navigation collapses
appropriately, tables become cards or scroll with sticky context, forms go single-column,
and primary actions stay reachable. Mobile apps handle small and large phones, plus
tablets if targeted, and both orientations if relevant.

## 8. Accessibility

Semantic HTML and landmarks; a logical heading order; full keyboard navigation; visible
focus rings; labels for every input; `aria-*` only where semantics are insufficient;
sufficient contrast; touch targets ≥ 44×44 pt (iOS) / 48×48 dp (Android);
`prefers-reduced-motion` (web) and the OS reduce-motion setting (mobile); and
screen-reader labels (`accessibilityLabel`, `contentDescription`).

## 9. Interaction and animation

Hover, focus, active and disabled states on all interactive elements. Inline form
validation with clear messages. Dialog and drawer focus trapping (Radix handles this on
web). Motion in the 150–300 ms range with easing, used to explain change, never to
decorate. Respect reduced motion.

## 10. Visual QA (do not skip)

Source review alone is not enough to claim visual quality.

1. Start the dev server (or emulator / Expo web preview where a device is unavailable).
2. Inspect each screen at the breakpoints in §7. On web, use the Chrome browser tools
   (load the `claude-in-chrome` skill first) or Playwright if the project has it. Take
   screenshots.
3. Check typography, spacing, alignment, contrast, focus visibility, keyboard flow,
   and the empty / loading / error states.
4. Fix inconsistencies and re-check.
5. Record what was checked, and how, in the readiness checklist. If no browser or device
   was available, mark Visual QA as `NEEDS USER ACTION` and list exactly what to check.

## 11. `docs/design-system.md`

Use `templates/design-system-template.md`: direction and rationale, color palette (with
contrast notes), typography, spacing, radius and elevation, component guidelines, icon
conventions, breakpoints, accessibility rules, motion guidelines, and which design tools
were used (truthfully).

## References

- WCAG 2.2: https://www.w3.org/TR/WCAG22/
- WAI-ARIA Authoring Practices: https://www.w3.org/WAI/ARIA/apg/
- shadcn/ui: https://ui.shadcn.com/docs
- Tailwind CSS: https://tailwindcss.com/docs
- Radix Primitives: https://www.radix-ui.com/primitives
- Lucide: https://lucide.dev/
- Google Fonts: https://fonts.google.com/
- Aceternity UI: https://ui.aceternity.com/
- Magic UI: https://magicui.design/
- Material Design 3: https://m3.material.io/
- Apple Human Interface Guidelines: https://developer.apple.com/design/human-interface-guidelines/
- React Native accessibility: https://reactnative.dev/docs/accessibility
- Android accessibility: https://developer.android.com/guide/topics/ui/accessibility
