# AtMetax — project context index

| Field | Value |
|---|---|
| Project name (slug) | `atmetis-impelitsolutions-atmetax` |
| Repository root | `/Volumes/Workspaces/Office/atmetax` |
| Remote | `https://gitlab.com/AtMetis-ImpelITSolutions/atmetax.git` (GitLab, private) |
| Default branch | `origin/HEAD` → `main` (release); **integration branch is `develop`** — MRs target `develop` |
| Stack | Java 25 · Spring Boot 3.5.14 · Hibernate/JPA + Querydsl · MapStruct · MySQL 8 · JasperReports 7 · Angular 17.2 (NgModules) · Angular Material · Tailwind 3 · three.js 0.161 |
| Last refresh | 2026-12-15, `origin/develop` @ `faec0973` (see `refresh-metadata.md`) |

**What it is:** a web app that calculates rebuilding costs of buildings in the Netherlands. An appraiser
opens a *session* for an address; the app pulls BAG/3DBAG/BRK geodata (from MySQL tables shared with
other AtMetis systems), renders the building in 3D, collects building details and schema questions, and
evaluates an admin-defined *schema* (questions → conditions → variables → functions → formulas) into a
rebuilding cost and a PDF report. (`README.md:1-5`)

## Path abbreviations used throughout
- `J/` = `app/server/src/main/java/nl/atmetis/atmetax/`
- `R/` = `app/server/src/main/resources/`
- `T/` = `app/server/src/test/java/nl/atmetis/atmetax/`
- `FE/` = `app/client/atmetax-client-app/`
- `APP/` = `app/client/atmetax-client-app/src/app/`

## Files
| File | Use it for |
|---|---|
| `project-overview.md` | Purpose, users, domain glossary, repo layout |
| `architecture.md` | Backend/frontend architecture, calculation engine, security, request flows |
| `module-map.md` | Every backend package and frontend area, one line each |
| `coding-standards.md` | Actual conventions (Java + Angular) with examples |
| `team-preferences.md` | Explicit / observed / inferred / unconfirmed preferences |
| `design-decisions.md` | Key decisions and their evidence |
| `git-history.md` | Branch/commit/MR conventions, contributors, churn, major refactors |
| `database-standards.md` | Liquibase (disabled!), naming, entities, external tables |
| `api-standards.md` | REST conventions, error shape, authz rules |
| `testing-standards.md` | Backend + frontend testing reality |
| `infrastructure.md` | Build, Docker, CI, profiles, logging, ports |
| `dependencies.md` | Libraries and versions |
| `known-issues.md` | Verified bugs / risks |
| `technical-debt.md` | Debt inventory |
| `open-questions.md` | Things needing team confirmation |
| `refresh-metadata.md` | Refresh history |

## How to use
1. Read this file, then `team-preferences.md` and `coding-standards.md` before writing code.
2. Check `known-issues.md` before touching session/report/system-variable code.
3. Every claim carries evidence (`path:line`, SHA) + confidence + category. Line numbers for frontend session-tabs/building-viewer reflect branch 456 HEAD `98ff5d49` (unmerged); the rest were verified on
   2026-12-15 against `faec0973`/`98ff5d49` and drift over time — re-check before relying on exact lines.
4. Remote issues/MR discussions were **not** accessible (no `glab`/token) — review-derived knowledge is absent.
