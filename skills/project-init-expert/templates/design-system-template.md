# Design System

## Direction

- **Product / audience:** {{…}}
- **Personality:** {{e.g. trustworthy, precise, calm}}
- **Chosen direction:** {{name}}: {{why it fits}}
- **Alternatives considered:** {{names, one line each}}
- **Design tools used:** {{e.g. "Figma (file: …)" / "none, explored directly in code"}}. List only tools actually used.

## Color

| Token | Light | Dark | Use |
|---|---|---|---|
| `primary` | `{{#…}}` | `{{#…}}` | Primary actions, focus |
| `background` / `surface` / `muted` | | | Layers |
| `foreground` / `muted-foreground` | | | Text |
| `success` / `warning` / `danger` / `info` | | | Semantic states |

Contrast checks: {{text on background ≥ 4.5:1 ✔, …}}

## Typography

- Families: {{heading}} / {{body}} / {{mono}} (source: {{Google Fonts / system}})
- Scale: {{xs 12/16 · sm 14/20 · base 16/24 · lg 18/28 · xl 20/28 · 2xl 24/32 · 3xl 30/36 …}}
- Weights: {{400 / 500 / 600 / 700}}; tabular numerals for data: {{yes/no}}

## Spacing, radius, elevation

- Spacing scale: {{4 px base: 4, 8, 12, 16, 24, 32, 48, 64}}
- Radius: {{sm 4 · md 8 · lg 12 · full}}, used for {{…}}
- Elevation: {{0 flat · 1 cards · 2 popovers · 3 dialogs}}

## Components

- Source: {{shadcn/ui in components/ui · RN theme components · Material Components}}
- Buttons: {{variants, sizes, when to use each}}
- Forms: {{label placement, validation messaging, required marker}}
- Feedback: {{toast / inline / banner rules}}; empty, loading and error state patterns
- Ownership: {{primitives vs feature components}}

## Icons

{{Lucide / @expo/vector-icons / Material Symbols}}; sizes {{16/20/24}}; stroke {{1.5/2}}; icon-only buttons need labels.

## Layout and breakpoints

| Name | Min width | Layout notes |
|---|---|---|
| mobile | 0 | {{single column, bottom/drawer nav}} |
| tablet | {{768}} | {{…}} |
| desktop | {{1024/1280}} | {{…}} |
| wide | {{1536}} | {{max content width …}} |

## Accessibility

Target {{WCAG 2.2 AA}}. Keyboard reachable, visible focus, labelled inputs, touch targets
≥ {{44pt/48dp}}, reduced motion respected, screen-reader labels on icon-only controls.

## Motion

Durations {{150 / 200 / 300 ms}}, easing {{…}}. Used for {{state change, enter/exit}}.
Disabled under reduced motion.

## Visual QA log

| Date | Screens | Viewports / devices | Issues fixed |
|---|---|---|---|
| {{…}} | {{…}} | {{375 / 768 / 1440}} | {{…}} |
