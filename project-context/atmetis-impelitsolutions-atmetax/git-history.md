# Git history
Analysed 2026-12-15. Range: full history `ee734c6b` (2021-06-10) … `origin/develop` `faec0973` (2026-12-01); current branch HEAD `98ff5d49`. Not shallow.

## Branching (observed / high)
- `develop` = integration; `main` = production. `main` was fast-forwarded to develop at `7313b2e8` (2025-11-12); develop is **72 commits ahead** of main (all 2026 work unreleased to prod as of 2026-12-15).
- Feature branches: `<issue#>-<gitlab-issue-title-slug>` (e.g. `456-bug-building-details-becomes-empty-when-visited-directly-in-an-existing-session`). 171 remote branches retained (not deleted after merge).
- CI builds images only for `main`/`develop` (`.gitlab-ci.yml:39-41`).
- Tags: v0.1 (2024-01-15) … v1.0 (2024-09-04), v1.1 (2025-09-08), v1.2 (2025-10-30), v1.2.1 (2025-12-18). No tags in 2026.

## Commit messages (observed / high)
- MRs are **squash-merged** by GitLab: `Resolve "<issue title>"` (343 of 497 non-merge commits) + merge commit `Merge branch '<branch>' into 'develop'`.
- Free-form messages for direct/unsquashed commits (`Java upgraded to version 25`, `tests removed whose functionality no longer exists`).
- On the current branch commits use `<issue#>: <summary>` (`0f0f6cab`, `98ff5d49`).

## Contributors (no merges, all time / since 2025)
| Author | All | 2025-26 | Main areas |
|---|---|---|---|
| Moniruzzaman Rony | 208 | 20 | admin UI, dashboard UI, session backend, threejs |
| Abdullah AL Habib | 133 | 14 | schema, session, DB changelogs, security |
| Imtiaz Shakil Siddique / imtiazShakil (inferred same person, two git identities) | 139 | 18 | core, threejs rendering, Docker/CI, Java upgrades |
| Mazedul Islam | 13 | 0 | — |
| Md Belal Hossain (also `belal`) | 4+ | 4 | system questions, building-details collector, bug 456 |
Activity: 2022:259, 2023:304, 2024:235, 2025:27, 2026:72 commits.

## Churn hotspots (all time)
`J/session/SessionCRUDServiceImpl.java` 58 · `J/core/InitData.java` 53 · i18n `en.json`/`nl.json` 52 · `session-schema-form.component.ts` 42 · `city-json-canvas.component.ts` 41 · `admin.module.ts` 38 · `session-tabs.component.ts/.html` 36 · `SchemaCRUDServiceImpl` 30 · `VariableCRUDServiceImpl` 29.
Since 2026-01-01: i18n files, `SessionCRUDServiceImpl` 12, `InitData` 11, `SessionQdslRepositoryImpl` 9, `geospatial-city-json-canvas.component.ts` 9, `session-tabs.component.ts` 9, `ApiAuthorizationConfig` 8, `BuildingDetailsServiceImpl` 8.

## Major refactors / evolution
| When | Commit | Change |
|---|---|---|
| 2022-12 | issue 119 | Liquibase added (later disabled) |
| 2023 | issues 114/115 | Angular 13→14, Boot 2.6→2.7 (now Angular 17, Boot 3.5) |
| 2026-02-10 | `e89213c8` | **Simplify Schema Design** (−1013 lines; InitData rewritten) |
| 2026-02-17 | `28d0c86f` | Remove schema linkage from BuildingElement |
| 2026-03-31 | `5a1797fa` | Organization connected to schema, not building functions |
| 2026-07-03 | `b9674680` | Session phase for AtMetax v3 |
| 2026-08-17 | `fce8ce74` | Java upgraded to 25 |
| 2026-09-28/29 | `c0d6dbe6`, `b623213c` | SessionSchemaEntityValue aligned with V3; SchemaQuestionResponse → SessionQuestionResponse |
| 2026-10-19 | `eef48cbc` | System questions introduced |
| 2026-12-01 | `e09135f3` | System variables for main/outbuilding |

## Reverts / bug-fix patterns
- Only 3 reverts ever (`aaa18d95` 2022, `8626b8a4` 2023, `29363871` 2025 — cosmetic).
- 96 of 497 non-merge commits mention bug/fix. Recurring bug areas: session wizard state across tabs (issues 432, 446, 456), schema redesign fallout (430, 438, 451, 452), canvas rendering (439, 450).

## Open local branches
- `455-create-system-variables-to-set-limit-for-outbuilding-and-main-building` — 10+ local commits (limits, connected-buildings dialog), not on develop.
- `456-…` (current) — 2 commits, bug 456 fix.
