# Team preferences
Last updated 2026-12-15 (initial build). Never promote inferred → explicit without confirmation.

## 1. Explicit (confirmed by team / documented)
| Preference | Evidence |
|---|---|
| Java formatted with Google Java Format; Lombok used | `README.md:33-36`, `app/pom.xml:58-81` |
| Frontend linted with ESLint, formatted with Prettier, Tailwind in use | `README.md:38-43` |
| Profiles `dev` / `stage` / `production`; deploy via Docker images from GitLab registry, `develop`→stage, `main`→production | `README.md:91-114`, `.gitlab-ci.yml:28-41` |
| MRs target `develop`; branches named `<issue#>-<issue-title-slug>` (GitLab "create branch from issue") | every merge in `git log origin/develop --merges` |
| **DB schema changes rely on Hibernate `ddl-auto=update`**; just change the JPA entity, no Liquibase changeset needed | user confirmed 2026-12-15 |
| **New Angular components/forms match the existing feature module**: declare in the feature NgModule, use `UntypedFormGroup` like most of the code | user confirmed 2026-12-15 |
| **Tests are optional** for features/bug fixes: add them when practical, not required for an MR | user confirmed 2026-12-15 |
| **Use `jakarta.transaction.Transactional`** in backend code | user confirmed 2026-12-15 |

## 2. Observed (repeated in implementations)
- Constructor injection via `@RequiredArgsConstructor`; never `@Autowired`.
- Interface + `Impl` for every service; CRUD vs Info service split.
- MapStruct (`ShallowMapper`) for DTO mapping; no ModelMapper; hand-written converters for deep graphs.
- ORM first: derived queries + Querydsl; native SQL only for spatial; no `@Query`.
- Manual DTO validation (`hasValidInfo`) instead of Bean Validation.
- Single `RestRuntimeException` + `ExceptionType` for API errors.
- Enums stored as int codes via nested converter.
- Seed/demo data in Java (`InitData`), not Liquibase.
- Schema evolution via Hibernate `ddl-auto=update` (Liquibase disabled since ~Nov 2024).
- Frontend: NgModules, reactive forms, component-held state (no NgRx), `_xxxService` naming, `takeUntil(_destroyed$)`, ngx-translate en+nl.
- Bug fixes ship with UI + backend change in same MR when needed (e.g. `98ff5d49`).
- Squash-merge MRs (commit title `Resolve "<issue title>"`).

## 3. Inferred (limited evidence)
- Pragmatism/simplicity over abstraction purity (big service classes, manual validation, incremental result) — medium.
- Backward compatibility of DB data matters (production data; manual stage→prod config dump, `Documents/migration_strategy.txt`) — medium.
- Tests are written mainly for the calculation engine (consistent with explicit "tests optional") — medium.
- Specs whose functionality is removed are deleted rather than rewritten (`20394d1a`) — medium.
- Prefer `log.warn` over `log.error` for expected data issues because errors e-mail the team — low.

## 4. Unconfirmed (needs a decision — mirrored in open-questions.md)
- *(Resolved 2026-12-15 → Explicit: DB via ddl-auto, Angular match module, tests optional, jakarta `@Transactional`.)*
- Whether stage/prod env enables Liquibase (not asked; user said rely on ddl-auto).
- Commit message format on feature branches (`456: …` prefix seen on current branch; squash title is what lands).
