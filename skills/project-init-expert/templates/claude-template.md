# CLAUDE.md

{{Project Name}}: {{one-line purpose}}. Stack: {{framework + language + key libs}}.

## Commands

- Run: `{{…}}`
- Test: `{{…}}` (single test: `{{…}}`)
- Lint / format: `{{…}}` / `{{…}}`
- Type check / build: `{{…}}`
- Before finishing any change, run: `{{the one-line verify command}}`

## Architecture

- Style: {{e.g. feature-oriented modules; thin controllers → services → repositories}}
- Dependency direction: {{e.g. web → service → data; features depend on `shared`, never on each other's internals}}
- Details: `docs/architecture.md`{{, design system: `docs/design-system.md`}}

## Folder responsibilities

| Path | Owns |
|---|---|
| `{{path}}` | {{responsibility}} |

## Conventions

- Naming: {{language casing rules; suffixes per role, e.g. `*Request`/`*Response`; avoid Helper/Manager/Util without a clear responsibility}}
- New feature = new `{{features/<name>}}` folder; create subfolders only when they have code.
- Errors: {{the centralized mechanism and error shape}}. Never swallow exceptions.
- Logging: {{logger}}; no secrets or PII in logs; no `{{print/System.out/console.log}}`.
- Config: read only via {{typed settings mechanism}}; secrets only from env.
- No new dependency without a clear need. Note why in the PR or commit message.
- No single-implementation interfaces or speculative abstractions.
{{- UI: use design tokens only (no raw hex/px in components); every data view has loading/empty/error states; keep accessibility rules in docs/design-system.md.}}

## Testing

- Unit-test business logic; integration-test boundaries ({{HTTP/DB}}).
- Assert behavior, not implementation. No sleeps, no real network.
- Put tests in `{{test path convention}}`.

## Security

- Never commit `.env` or credentials; update `.env.example` when adding a variable.
- Validate all external input at the boundary.
{{- Client-exposed env prefix `{{VITE_/NEXT_PUBLIC_/EXPO_PUBLIC_}}` is public: never put secrets in it.}}
