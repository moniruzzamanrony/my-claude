# Design decisions
Each: decision — evidence — category — confidence.

| # | Decision | Evidence | Cat. | Conf. |
|---|---|---|---|---|
| DD-1 | One deployable: Angular bundled into Spring Boot jar via frontend-maven-plugin | `app/client/pom.xml:26-158`, `FE/angular.json:27`, `app/server/pom.xml:23-27` | observed | high |
| DD-2 | Auth delegated to AtmetisConnect OIDC with server-side session + cookie CSRF (no SPA tokens) | `J/security/config/OAuth2SecurityConfig.java:49-95` | observed | high |
| DD-3 | Geodata (BAG, 3DBAG, BRK) read directly from shared MySQL tables as `@Immutable` entities, not via APIs | `J/building/Building.java`, `J/pandparcel/PandParcel.java:14-15` | observed | high |
| DD-4 | Calculation is a DAG of schema entities with precomputed topological sequence + groups; evaluation is pruned to affected groups | `J/schema/SchemaProcessSequenceServiceImpl.java:137-251`, `J/schema/SchemaResultManagerServiceImpl.java:97-113` | observed | high |
| DD-5 | Session result maintained **incrementally** (delta added on each change) rather than recomputed | `J/formulagroup/formula/FormulaResultUpdaterServiceImpl.java:31-90` | observed | high |
| DD-6 | Appraiser adjustments flow through a synthetic `SYS_RESULT_ADJUSTMENT` variable; `SYS_NET_COST` regenerated and excludes self-dependent formulas | `J/variable/NetCostVarManagerServiceImpl.java:30-87` | observed | high |
| DD-7 | Building-element prices exposed to schemas as generated `P_<code>` variables | `J/variable/VariableCRUDServiceImpl.java:240-298` | observed | high |
| DD-8 | Building details stored as system-variable values / system-question responses per session (not a separate table) | `J/session/SessionCRUDServiceImpl.java:129-189,339-375` | observed | high |
| DD-9 | Liquibase introduced (issue 119, 2022-12) but disabled; Hibernate `ddl-auto=update` manages schema | `R/application.properties:19-23`; last changeset 2024-11 | explicit (confirmed 2026-12-15 as the intended practice) | high |
| DD-10 | Schema simplified (Feb 2026, issue 420): one schema per session, organization linked to schema not building functions (issue 423) | `e89213c8`, `5a1797fa` | observed | high |
| DD-11 | "AtMetax V3" concept (2026): session phases, `SessionSchemaEntityValue` alignment, `SchemaQuestionResponse` → `SessionQuestionResponse` rename | `b9674680`, `c0d6dbe6`, `b623213c` | observed | high |
| DD-12 | Client also evaluates conditions/variables (visibility, live preview) with services mirroring the backend evaluators | `APP/dashboard/services/condition-evaluator.service.ts` (+ spec, 26 tests) | observed | medium |
| DD-13 | PDF reports via JasperReports with hand-compiled, committed `.jasper` files and a Calibri font-extension jar in an in-repo Maven repo | `R/report.templates/`, `app/server/pom.xml:117-121,157-163` | observed | high |
| DD-14 | Errors in stage/prod are e-mailed via logback SMTP appender (no APM) | `R/logback-spring.xml:35-54` | observed | high |
| DD-15 | Bug 456: wizard parent (`SessionTabsComponent`) is the single owner of building data, loaded on step change | `98ff5d49` (branch, unmerged) | observed | medium (pending MR) |
