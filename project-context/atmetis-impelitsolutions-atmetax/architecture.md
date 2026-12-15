# Architecture
Verified 2026-12-15 against `faec0973`. Abbreviations: see `README.md`.

## 1. Deployment shape (observed, high)
Single Spring Boot fat jar serves both REST API (`/api/**`) and the Angular SPA (bundled as the
`atmetax-client` jar on the classpath under `/static`). SPA deep links are forwarded by
`J/core/controller/AngularRoutingController.java:38-47`. Port 8082 (`R/application.properties:2`).
MySQL is the only datastore; BAG/3DBAG/BRK tables owned by other systems live on the same datasource
and are mapped as `@Immutable` entities. No HTTP client to external services exists (0 RestTemplate/WebClient/RestClient/Feign under `J/`). No scheduling, async or caching (0 `@Scheduled/@Async/@Cacheable`).

## 2. Backend layering (observed, high)
`XController` (+ `XApi` path constants) → `XCRUDService`/`XInfoService` interfaces → `*Impl` → Spring Data `XRepository` (+ Querydsl `XQdslRepository(Impl)`) → `X` entity (extends `BaseModel`).
Engine services: `*EvaluatorService`, `*ConverterService`, `*ManagerService`.
- `InfoService` = read-only lookups, "must not depend on any other high level services" (`J/core/services/EntityInfoService.java:6-14`) — a deliberate rule to avoid cyclic service dependencies.
- Generic bases: `DtoCRUDService`, `SchemaDtoCRUDService`, `EntityInfoService` in `J/core/services`.
- Mapping: MapStruct mappers extending `ShallowMapper` (`J/core/ShallowMapper.java:8-23`); deep graphs via hand-written `*ConverterService`.

## 3. Security (observed, high)
- OIDC login (`oauth2Login`) against AtmetisConnect, server-side HTTP session (12h, `R/application.properties:3`), cookie CSRF token readable by SPA. `J/security/config/OAuth2SecurityConfig.java:49-95`.
- On login `AtmetaxOidcUserService` requires `uuid` + `organization.uuid` claims and upserts Organization + User (`J/security/oauth2/AtmetaxOidcUserService.java:35-78`).
- URL authorization centralised in `J/security/config/ApiAuthorizationConfig.java` (first match wins); dashboard endpoints open to all roles; **everything else under `/api/**` is `ROLE_ADMIN`** (`:70`). No method security (0 `@PreAuthorize`).
- Data isolation: sessions always looked up by `(userId, code)` with user from `RequestContext.getCurrentUser()` (`J/session/SessionRepository.java:23`, `J/security/RequestContext.java:35-42`).
- Impersonation: `SwitchUserFilter` (`OAuth2SecurityConfig.java:124-132`).
- `/api/**` returns 401 instead of redirect; the SPA's `HttpAuthErrorInterceptor` redirects to `oauth2/authorization/atmetax-reg` on 401/403 (`APP/core/interceptors/http-auth-error.interceptor.ts:24-28`). No bearer tokens.

## 4. Calculation engine (observed, high unless noted)
### Design time
1. Creating a schema generates system variables + system questions (`J/schema/SchemaCRUDServiceImpl.java:56-58` → `J/variable/VariableCRUDServiceImpl.java:300-331`, `J/question/QuestionCRUDServiceImpl.java:349-364`).
2. Every structural change runs `SchemaProcessSequenceServiceImpl.calculateSequence` (`J/schema/SchemaProcessSequenceServiceImpl.java:137-251`): dependency graph over Q/C/V/F → DFS cycle detection (throws `INVALID_DATA "cycle detected"`, surfaced specially in the SPA) → Kahn topological order → connected "groups" → persisted `SchemaProcessSequence(+Group)`.
3. `NetCostVarManagerServiceImpl.manageSchema` regenerates `SYS_NET_COST = SYS_RESULT_ADJUSTMENT + Σ formula values`, excluding formulas that depend on SYS_NET_COST (e.g. VAT) (`J/variable/NetCostVarManagerServiceImpl.java:30-87`, `J/schema/SysNetCostVarInfoServiceImpl.java:20-51`).
### Run time
1. `POST /api/sessions/{code}/question-responses` → `SessionRebuildingCostManagerServiceImpl.saveAndComputeResponse` (`J/session/SessionRebuildingCostManagerServiceImpl.java:26-55`) → `SchemaComputationServiceImpl.compute` (`J/rebuildingcost/SchemaComputationServiceImpl.java:28-39`).
2. `SchemaResultManagerServiceImpl.manage` (`J/schema/SchemaResultManagerServiceImpl.java:49-236`): loads stored values + sequence, **prunes to groups touched by changed entities**, evaluates in order via `SchemaResultEvaluatorServiceImpl` (dispatch to Question/Condition/Variable/Function evaluators), diffs and persists `SessionSchemaEntityValue`.
   - Semantics: `Map<SchemaEntity, Double>`; missing key = not applicable; condition truthy at `>= 1.0`; variable expressions are postfix stack machines; division by zero removes the variable (`J/variable/VariableEvaluatorServiceImpl.java:82-135`).
3. `FormulaResultUpdaterServiceImpl.adjustResult` recomputes affected formulas for old and new values, applies appraiser `FormulaResponse` overrides, and **adds the delta** to `Session.result` — the result is maintained incrementally, not recalculated from scratch (`J/formulagroup/formula/FormulaResultUpdaterServiceImpl.java:31-90`).
4. Appraiser formula overrides (`FormulaResponseHandlerServiceImpl`) write the delta into `SYS_RESULT_ADJUSTMENT` and re-run compute.
5. Building details: `PUT /api/sessions/{code}/variables` → `SessionCRUDServiceImpl.updateSessionVariables` stores numbers as system-variable values and text as system-question responses (`J/session/SessionCRUDServiceImpl.java:129-189,339-375`). **Compute is not triggered here** (see `known-issues.md` KI-2).
6. Report: `POST .../report` → `J/report/ReportGeneratorServiceImpl.java` fills Jasper templates (`R/report.templates/*.jrxml` with committed `.jasper`) → PDF, with canvas screenshots sent by the client from IndexedDB.

### System variables & main/outbuilding (added Dec 2026, issue 454)
`SYS_MAIN_BUILDING_COUNT`, `SYS_OUT_BUILDING_COUNT`, `SYS_OUT_BUILDING_TOTAL_SURFACE` (`J/variable/VariableType.java:202-204`). Derived in `J/pandparcel/PandParcelQdslRepositoryImpl.java:69-131` (pands on same cadastral parcel; no address objects ⇒ outbuilding). Exposed by `BuildingDetailsServiceImpl.getBuildingDetailsBySessionCode` when the session has no saved values; otherwise session values win (`J/buildingdetails/BuildingDetailsServiceImpl.java:80-126`). `VariableType.parseEnum` maps client camelCase keys (`mainBuildingCount`) to types (`VariableType.java:220-237`). Maintainer note: adding a type requires updating `getSystemVariables` and `generateSystemVariables` (`VariableType.java:17-21`). Branch `455-…` (local, unmerged) is extending this with limits/expressions.

## 5. Frontend architecture (observed, high)
- Angular 17.2, NgModule bootstrap; lazy modules `''`→Dashboard, `canvas`→Threejs, `admin`→Admin (`APP/app-routing.module.ts:3-20`). No route guards/resolvers — authz is server-side.
- **No state library**; state is in component fields passed down via `@Input` (0 BehaviorSubject/signals in app code). `SessionTabsComponent` is the wizard's state owner.
- Session wizard: linear `mat-stepper` in `APP/dashboard/components/session-tabs/` — dashboard questions → session info → canvas (viewer for BAG pand / designer for drawn building) → building details → schema questions → result → report. Steps render lazily with `*ngIf` on selected index, so children re-init each visit. Step indices = `tabStepOffset` + constants (`session-tabs.constants.ts` — added on branch 456, not on develop yet).
- Bug 456 fix (branch, `98ff5d49`, unmerged): building data moved to `SessionTabsComponent`, loaded in `onStepChange` for both tab clicks and Save & Next; collector/viewer only render once data exists.
- HTTP: services build URLs as `${ApiPrefix.value}${ApiConstants.api}/${Feature ApiConstants.x}`, same origin; `HttpErrorInterceptor` snackbars every error (opt-out `SKIP_INTERCEPTOR`).
- 3D: `APP/threejs/` with a vendored CityJSON loader (`cityjson-threejs-loader/`, eslint-disabled), geospatial canvas, physics/mesh tools, lil-gui.
- i18n: ngx-translate, `en` + `nl` (218 keys each), language from user profile.
