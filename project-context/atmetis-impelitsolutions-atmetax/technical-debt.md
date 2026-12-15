# Technical debt
Inventory as of 2026-12-15. Category observed unless marked.

## Backend
- **Large classes:** `InitData` 1611 lines, `VariableCRUDServiceImpl` 787, `SchemaCloneServiceImpl` 630, `ReportGeneratorServiceImpl` 491, `QuestionCRUDServiceImpl` 412, `FormulaGroupCRUDServiceImpl` 396, `SessionQuestionResponseCRUDServiceImpl` 385, `SessionCRUDServiceImpl` 377.
- **Dead/legacy after schema redesign:** `FunctionType.isCumulativeType()` checks non-existent SUM/AVG/MUL/COUNT but is still called (`J/function/FunctionType.java:51-54`); `SchemaType`/`CompositeSchemaType` only used by `BuildingElementMapper`; stale `Schema` Javadoc; `CodeDictionaryQdslRepositoryImpl.java:41-60` commented and returns `emptyList()`.
- **Duplication:** system-variable/question generation in both `InitData.java:1555-1600` and CRUD services; enum converter boilerplate ×~10; radio default-answer logic in Dashboard + Question CRUD services; `uuid` claim check duplicated.
- **Interface bloat:** `SessionCRUDServiceImpl` implements generic CRUD methods that throw "not implemented" (`:70-73,300-318`).
- **Inconsistencies:** mixed `@Transactional` imports; `new ObjectMapper()` per call in `J/session/SessionMapper.java:34-44`; ratchet-only formatting leaves unformatted legacy files.
- **Tests:** 2 disabled integration tests pending InitData fix; no controller/security tests.
- **7 TODOs** (e.g. `ReportGeneratorServiceImpl.java:151,223`, `SessionCRUDServiceImpl.java:93,147`, `QuestionCRUDServiceImpl.java:362`).
- **Tooling:** MapStruct 1.5.3 old; no actuator/health; Liquibase drift.

## Frontend
- **Large components:** `object.physics.computer.ts` 825, `city-json-canvas.component.ts` 715, `session-tabs.component.ts` 690 (+325-line template; owns all wizard state), `session-question-response-form` 519, `condition-form` 495, `session-form` 408 (+455-line template).
- **Type safety:** `strictNullChecks: false` (`FE/tsconfig.json:9`); 157 `any` (mostly vendored loader); 65 files with `UntypedFormGroup`; 39 `eslint-disable`.
- **Mixed idioms:** `*ngIf` vs `@if`; 3 unsubscribe styles + 152 bare subscribes; relative vs `src/app` imports; unused tsconfig aliases.
- **Duplication:** two `OperationType` enums; `persistSession`≡`createSession`, `updateSession`≡`updateUserSession` (`APP/dashboard/services/session.service.ts`); list-dialog update logic copy-pasted in 10 admin lists.
- **Stale docs:** `updateSessionVariables` comment says backend not implemented (`session.service.ts:89-90`); collector doc names old callers; `FE/README.md` is Angular 13 CLI boilerplate.
- **Tests:** 112/120 specs are scaffolds.
- **Tooling:** angular-eslint 19 vs Angular 17; CI Karma depends on FirefoxNightly; default Maven build ships dev bundle.
- **4 TODOs** (e.g. `session-report.component.ts:32` parses URL instead of route param).

## Repo / docs
- `Documents/data_model.txt` (2021) and `migration_strategy.txt` (2024) stale.
- 171 remote branches never cleaned up.
- Committed `.jasper` binaries must be recompiled by hand when `.jrxml` changes (no Jasper plugin).
