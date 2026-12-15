# Module map
Verified 2026-12-15. Category: observed. Confidence: high.

## Backend packages (`J/`)
| Package | Responsibility |
|---|---|
| `core` | `BaseModel`, `BaseDto`, `RestRuntimeException`+`RestExceptionHandler`, `ShallowMapper`, `Patchable`, `ValidatableDto`, `SchemaEntity`, generic services (`core/services`), API constants (`core/api`), enums (`ExceptionType`, `FieldNames`, `SchemaEntityType`), `AngularRoutingController`, **`InitData`** (1611-line `ApplicationRunner` seeding roles, colours and a demo schema when `atmetax.db.initialize=true`) |
| `security` | OIDC config, URL authz (`ApiAuthorizationConfig`), OIDC user service, impersonation, `RequestContext` |
| `user`, `organization` | Users/orgs synced from OIDC, `RoleEnum` |
| `schema` | Schema, org assignment, process sequence DAG, clone (`SchemaCloneServiceImpl` 630 lines), question visibility, result manager/evaluator |
| `question` (+`answer`) | Questions/answers, system questions, question evaluator |
| `condition` | Conditions + evaluator/converter/graph |
| `variable` | Variables/expressions, `VariableType` (system vars), tokenizer, evaluator, net-cost manager, building-element price sync (`VariableCRUDServiceImpl` 787 lines) |
| `function` | MIN/MAX/SQRT/TRUNC/CEIL functions + evaluator |
| `formulagroup` (+`formula`, `formulaunit`) | Cost-sheet formulas, result updater, appraiser overrides |
| `codedictionary` | Schema-unique codes, `CodeValidatorUtils` |
| `session` (+`sessionquestionresponse`, `schemaentityvalue`, `formularesponse`, `dashboardquestionresponse`) | Sessions and all per-session data; highest-churn package |
| `dashboardquestion` (+`dashboardanswer`, `dashboardquestionorganizationgroup`) | Pre-session questions per org group |
| `rebuildingcost` | `SchemaComputationServiceImpl` orchestration |
| `buildingelement` (+category/component/componentcosttype/componentprice/price) | Price catalogue → `P_<code>` variables |
| `buildingdetails` | 3DBAG details per pand/session, override application, surrounding buildings (one native spatial query) |
| `building`, `address`, `cadastralparcel`, `pandparcel` | Read-only `@Immutable` BAG/BRK entities + Querydsl lookups; main/outbuilding classification |
| `buildingfunction` (+`buildingfunctioncolor`) | Building-function types, colours, per-session summaries |
| `cityjson` | CityJSON DTOs |
| `report` | Jasper PDF generation |
| `feedback`, `emailsender` | Feedback e-mail via `JavaMailSender` |

## Frontend areas (`APP/`)
| Area | Responsibility |
|---|---|
| `core/` | Interceptors (error, auth), `ApiConstants`/`ApiPrefix`, `SnackBarService`, `UserService` (localStorage user), `ThemeService`, `OperationType` |
| `shared/` | `SharedModule` (re-exports Material/Forms/Translate/Router; static injector), dialogs, breadcrumb, header, spinner, `confirmationDialogDecorator`, pipes, validators, `MaterialModule` |
| `models/` | ~60 model classes, each with `XxxJson` interface and `buildFormGroup()` |
| `dashboard/` | Session list, session wizard (`session-tabs`), building viewer/designer, building-details collector, result, report; client-side evaluator services (condition/variable/function/question) |
| `admin/` | CRUD screens: schemas (tabs Question/Condition/Variable/Function/FormulaGroup), building-element prices, dashboard questions, building-function colours, formula units, users |
| `threejs/` | Canvas components, vendored CityJSON loader, physics/mesh tools, BRT floor service |
| `layouts/` | footer only; shell is in `app.component.html` |
