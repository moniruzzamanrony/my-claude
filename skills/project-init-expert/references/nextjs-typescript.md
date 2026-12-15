# Next.js (TypeScript, App Router)

## Questions (one round)

- Router: **App Router** (default). Pages Router only for a stated reason.
- Database: **none** (default) / PostgreSQL (Prisma or Drizzle, only if requested) / other.
- Authentication: **none** (default) / Auth.js / a provider SDK (Clerk, Supabase…), only if
  requested.
- Deployment target: **unspecified** (default) / Vercel / Node server / Docker (then
  `output: "standalone"`) / static export.
- Package manager: **npm** (default) / pnpm / yarn / bun.
- Product purpose, users and screens: needed for the design workflow.

## Versions

Check that `node --version` meets the current Next.js minimum (see the installation docs or
`npm view next engines`). Use `create-next-app@latest`.

## Initialization

```bash
npx create-next-app@latest <name> --ts --app --eslint --tailwind --src-dir \
  --import-alias "@/*" --use-npm
```

Flags change between versions (linter choice, bundler, `--yes`). Run
`npx create-next-app@latest --help` first and pass every option explicitly so that it
does not prompt. Then `npx shadcn@latest init`, `lucide-react`, and Prettier with
`prettier-plugin-tailwindcss` and `eslint-config-prettier`.

## Structure

```
src/
├── app/                         # routing only: layouts, pages, loading/error/not-found, route handlers
│   ├── layout.tsx               # root layout, fonts (next/font), metadata
│   ├── page.tsx
│   ├── (marketing)/ (app)/      # route groups when sections differ in layout
│   └── api/health/route.ts      # health route handler
├── components/ui/               # shadcn primitives
├── components/                  # shared components
├── features/<feature>/          # components/, actions.ts (server actions), queries.ts, types.ts
├── lib/                         # utils, client-safe helpers
├── server/                      # server-only modules (db, env, services): `import "server-only"`
└── styles/ (or app/globals.css) # Tailwind + design tokens
```

Pages stay thin: they compose feature components and call server-side queries.

## Rules

- **Server Components by default.** Add `"use client"` only at the leaf that needs state,
  effects, browser APIs or event handlers. Pass serializable props across the boundary.
- Secrets are read only in server code (`src/server/env.ts`, validated, e.g. with zod).
  `NEXT_PUBLIC_*` is public and inlined into the bundle.
- Mutations use Server Actions or Route Handlers, with input validation on the server.
- Every route segment that fetches data gets `loading.tsx` and `error.tsx`, plus
  `not-found.tsx` where relevant.
- Metadata API (`metadata` / `generateMetadata`) for titles, descriptions and Open Graph.
- Caching and rendering: the defaults differ between major versions. Read the caching docs
  for the installed version and make every route's strategy explicit (static, dynamic,
  revalidated). Write the choice down in `docs/architecture.md`.
- `next/font` for fonts and `next/image` for images.
- Use the lint command the generator configures. Recent versions call ESLint directly
  instead of `next lint`.

## Testing

- Vitest + React Testing Library for client components and pure logic (see the Next.js
  Vitest guide). Async Server Components are not supported by Vitest: cover them with
  Playwright e2e when e2e is requested.
- Example: a test for a feature component or a server-side pure function, with
  meaningful assertions.

## Scripts

`dev`, `build`, `start`, `lint`, `format`, `format:check`, `typecheck` (`tsc --noEmit`),
`test`, `test:watch`.

## Starter

Root layout with fonts, metadata and design tokens; a home page built from the design
discovery (no create-next-app boilerplate left); `GET /api/health` → `{ status: "ok" }`;
loading and error boundaries; one tested feature component.

## Smoke

`npm run build && npm start`, then `curl -sf localhost:3000/api/health` and
`curl -sf localhost:3000/`. Stop the server afterwards.

## References

- Installation: https://nextjs.org/docs/app/getting-started/installation
- Project structure: https://nextjs.org/docs/app/getting-started/project-structure
- Server and Client Components: https://nextjs.org/docs/app/getting-started/server-and-client-components
- Route Handlers: https://nextjs.org/docs/app/getting-started/route-handlers
- Metadata: https://nextjs.org/docs/app/getting-started/metadata-and-og-images
- Caching: https://nextjs.org/docs/app/guides/caching
- Environment variables: https://nextjs.org/docs/app/guides/environment-variables
- Testing with Vitest: https://nextjs.org/docs/app/guides/testing/vitest
- shadcn/ui with Next.js: https://ui.shadcn.com/docs/installation/next
