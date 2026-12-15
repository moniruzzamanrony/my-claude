# {{Project Name}}

{{One-paragraph description: what it is, who it is for.}}

## Tech stack

| Area | Choice |
|---|---|
| Language / runtime | {{e.g. Java 21}} |
| Framework | {{e.g. Spring Boot x.y}} |
| Build / package manager | {{…}} |
| Testing | {{…}} |
| Formatting / linting | {{…}} |
| {{UI / DB / Auth, only if present}} | {{…}} |

## Architecture overview

{{2–4 sentences. Link: see [docs/architecture.md](docs/architecture.md).
For UIs: see [docs/design-system.md](docs/design-system.md).}}

## Project structure

```
{{trimmed tree with a one-line purpose per folder}}
```

## Prerequisites

- {{runtime + version}}
- {{tooling, e.g. Android SDK, uv}}

## Getting started

```bash
{{install command}}
{{copy env: cp .env.example .env, only if env vars exist}}
{{run command}}
```

Then open {{URL / health endpoint / emulator}}.

## Commands

| Task | Command |
|---|---|
| Run (dev) | `{{…}}` |
| Test | `{{…}}` |
| Lint | `{{…}}` |
| Format | `{{…}}` |
| Type check | `{{…}}` |
| Build | `{{…}}` |

## Configuration

| Variable | Required | Default | Description |
|---|---|---|---|
| `{{VAR}}` | {{yes/no}} | `{{…}}` | {{…}} |

Secrets are never committed. Use `.env` locally (git-ignored).

## Engineering conventions

- {{3–6 key bullets, e.g. feature-oriented packages; constructor injection; DTOs validated at the boundary}}
- Full rules for contributors and AI assistants: [CLAUDE.md](CLAUDE.md)
