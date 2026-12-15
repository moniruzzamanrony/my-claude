# React (TypeScript, Vite SPA)

Plain React = a Vite SPA. If the user needs SSR, SEO-critical pages or server-side
secrets, recommend Next.js instead and confirm before continuing.

## Questions (one round)

- Rendering: **client-side SPA** (default). Anything else → suggest Next.js.
- Routing: **yes, React Router** (default when there is more than one screen) / none.
- Backend API: none / existing REST API (base URL) / to be built. If an API exists, add
  TanStack Query plus a typed fetch client.
- UI library: **Tailwind + shadcn/ui on Radix** (default) / user's choice.
- Package manager: **npm** (default) / pnpm / yarn / bun, if installed.
- Product purpose, users and screens: needed for the design workflow (reference
  `frontend-design-excellence.md`).

## Versions

`node --version` must satisfy the `engines` range of the current `create-vite`
(`npm view create-vite engines`). Look up current versions with `npm view <pkg> version`.

## Initialization

```bash
npm create vite@latest <name> -- --template react-ts
```

If the generator prompts interactively, check `npm create vite@latest -- --help` for
non-interactive flags. Do not let it auto-start a dev server. Then `npm install`.
Remove the counter demo and its assets.

## Additions

- Path alias `@/* → src/*` in `tsconfig.app.json` and `vite.config.ts` (`resolve.alias`).
- Tailwind CSS via its official Vite plugin, following the docs for the current major
  version. Then `npx shadcn@latest init`, following the shadcn Vite installation guide.
  Add components with `npx shadcn@latest add <component>` only as they are needed.
- `lucide-react` for icons.
- `react-router` when routing is needed (follow the current major version's package name
  and data-router API).
- Prettier, `eslint-config-prettier` and `prettier-plugin-tailwindcss`; add
  `eslint-plugin-jsx-a11y` to the generated flat ESLint config.
- Vitest, jsdom, `@testing-library/react`, `@testing-library/user-event` and
  `@testing-library/jest-dom`. Configure `test` in `vite.config.ts` with a setup file.

## Structure

```
src/
├── main.tsx
├── app/                     # App.tsx, providers, router definition, layouts
├── components/ui/           # shadcn primitives (owned code)
├── components/              # shared app-level components (header, empty-state…)
├── features/<feature>/      # components/, hooks/, api/, types.ts, index.ts (public surface)
├── lib/                     # api-client.ts, env.ts (typed import.meta.env), utils.ts (cn)
├── styles/globals.css       # Tailwind + design tokens (CSS variables)
└── test/setup.ts
```

Features import from each other only through their `index.ts`. `components/ui` imports
nothing from `features`.

## Rules

- TypeScript `strict` (keep the template's strict flags); no `any` without a reason; typed props.
- Function components and hooks; follow the Rules of Hooks (lint-enforced); compose rather
  than inherit; lift state only as far as needed.
- Server state lives in TanStack Query (when there is an API); UI state is local or in
  context. Add a global store only for real cross-cutting client state.
- Env: only `VITE_*` variables reach the client, and **everything in them is public**.
  Never put secrets in a SPA.
- Every data view has loading, empty, error and success states.
- Accessibility per the design reference; semantic elements before ARIA.

## Scripts (package.json)

`dev`, `build` (type-check + vite build), `preview`, `lint`, `format`, `format:check`,
`typecheck` (`tsc -b` or `tsc --noEmit -p tsconfig.app.json`, matching the template),
`test` (`vitest run`), `test:watch`.

## Starter

An app shell (layout, navigation for the chosen screens) and one real feature view built
from the design discovery, with realistic copy and loading / empty / error states. A
component test asserts user-visible behavior.

## References

- React, build from scratch: https://react.dev/learn/build-a-react-app-from-scratch
- Vite guide: https://vite.dev/guide/
- React Router: https://reactrouter.com/
- TanStack Query: https://tanstack.com/query/latest
- Vitest: https://vitest.dev/guide/
- React Testing Library: https://testing-library.com/docs/react-testing-library/intro/
- shadcn/ui with Vite: https://ui.shadcn.com/docs/installation/vite
- Tailwind CSS with Vite: https://tailwindcss.com/docs/installation/using-vite
- Rules of Hooks: https://react.dev/reference/rules/rules-of-hooks
