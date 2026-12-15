# Coding standards (actual, as observed)
Verified 2026-12-15. Each item: Category / Confidence. Abbreviations: see `README.md`.

## Formatting & tooling
- **Java: google-java-format 1.36.1 via Spotless**, `check` bound to `compile`, `ratchetFrom origin/develop` → only files changed vs develop are enforced (`app/pom.xml:58-81`). Explicit (README IDE setup `README.md:33-36`) / high. Old untouched files may be unformatted — format only what you touch.
- **Frontend: Prettier 3 defaults** (`FE/.prettierrc` = `{}`), `.editorconfig` double quotes + 2 spaces, ESLint 9 flat config incl. angular-eslint template/a11y rules (`FE/eslint.config.js:7-47`); Spotless runs prettier on changed files (`app/client/pom.xml:160-189`). Explicit (README) / high.

## Java backend
### Naming & files (observed / high)
Per feature package: `X` (entity), `XApi` (path constants), `XController`, `XCRUDService`+`XCRUDServiceImpl`, `XInfoService`+`XInfoServiceImpl`, `XRepository`, `XQdslRepository`+`XQdslRepositoryImpl`, `XDto`, `XMapper`, `XConverterService`. Examples: `J/question/*`, `J/session/*`, `J/variable/*`. Engine roles: `*EvaluatorService`, `*ManagerService`.
### Controllers (observed / high)
- `@RestController @RequiredArgsConstructor`, **no class-level `@RequestMapping`**; each method maps a full-path constant from `XApi` (`J/question/QuestionController.java:25-45` + `J/question/QuestionApi.java:23-39`; `J/session/SessionController.java:32-48`). Exception: `J/user/UserController.java:16`.
- Return DTOs directly; deletes return `boolean`; `ResponseEntity` only for binary/PDF (`J/report/ReportController.java:28-48`).
- Paging: `page`/`size` from `ApiParams` → `PageRequest.of` → `Page<Dto>` (`J/session/SessionController.java:42-48`).
### Services (observed / high)
- Always interface + `Impl`; CRUD services extend `DtoCRUDService<Dto>`/`SchemaDtoCRUDService<Dto>`; Info services extend `EntityInfoService<Entity>` and must not depend on higher-level services. Some interfaces are `sealed … permits` (`J/dashboardquestion/DashboardQuestionInfoService.java:6-7`).
- `@Transactional`: **use `jakarta.transaction.Transactional`** (explicit, confirmed 2026-12-15; 18 files). Spring's annotation appears in 2 legacy files (`VariableCRUDServiceImpl`, `FunctionCRUDServiceImpl`).
### DI (observed / high)
Constructor injection via Lombok `@RequiredArgsConstructor` with `private final` fields (106 files; e.g. `J/session/SessionCRUDServiceImpl.java:43-55`). **0 `@Autowired`.** Field injection only for `@PersistenceContext` (Qdsl impls) and `@Value`.
### Entities (observed / high)
- Extend `BaseModel` (IDENTITY `long id`, `@Version int version`, UTC `createdDate/modifiedDate` via `@PrePersist/@PreUpdate`) (`J/core/BaseModel.java:19-54`).
- Lombok `@Data @EqualsAndHashCode(callSuper = true) @NoArgsConstructor`; every association `FetchType.LAZY` with `@ToString.Exclude @EqualsAndHashCode.Exclude` (`J/question/Question.java:33-70`, `J/variable/Variable.java:27-51`).
- Reserved-word tables quoted: `@Table(name = "\"schema\"")` (`J/schema/Schema.java:33`, `J/condition/Condition.java:33`, `J/function/Function.java:29`).
- **Enums persisted as int codes** with a nested `@Converter(autoApply = true)` + static lookup map (`J/question/QuestionType.java:26-76`, `J/variable/VariableType.java:214-270`, `J/condition/ConditionOperator.java:27-71`). New enums should follow this pattern (inferred).
- External BAG/BRK tables: `@Immutable`, do not extend `BaseModel` (`J/pandparcel/PandParcel.java:24-46`).
### DTOs & mapping (observed / high)
- `*Dto` Lombok `@Data` classes extending `BaseDto` (`J/core/BaseDto.java:9-18`, `J/question/QuestionDto.java:21-45`); mirror enums `*TypeDto`; records only for small projections (`J/core/EntityId.java:7`, `J/session/SessionResultDto.java:7`). No `*Request/*Response` naming.
- MapStruct `componentModel = SPRING`, mappers extend `ShallowMapper`; method vocabulary `shallowMap`, `shallowUpdate`, `shallowClone` (`J/question/QuestionMapper.java:14-37`). Partial update via `Patchable<T>`.
### Repositories (observed / high)
- Spring Data derived queries only (**0 `@Query`**); projections (`Optional<EntityId>`, records, interfaces) (`J/session/SessionRepository.java:14-28`); `@EntityGraph` occasionally (`J/question/QuestionRepository.java:39-41`).
- Complex reads: Querydsl fragment `XQdslRepository`/`Impl` with `new JPAQueryFactory(entityManager)` (17 files; `J/pandparcel/PandParcelQdslRepositoryImpl.java:25-40`).
- Native SQL only where unavoidable (MySQL spatial index) (`J/buildingdetails/BuildingDetailsEntityManagerServiceImpl.java:46-73`).
### Validation (observed / high)
**No Bean Validation** (0 `@Valid/@NotNull`). DTOs implement `ValidatableDto.hasValidInfo()`; services call it manually and throw `RestRuntimeException(INVALID_DATA, …)` (`J/core/ValidatableDto.java:3-10`, `J/session/SessionCRUDServiceImpl.java:77`, `J/schema/SchemaCRUDServiceImpl.java:40`).
### Exceptions & logging (observed / high)
- Throw `RestRuntimeException(ExceptionType, message[, data])`; `ExceptionType` maps to HTTP status; one `@ControllerAdvice` returns `{data, ERROR_TYPE, message}` (`J/core/RestRuntimeException.java:17-54`, `J/core/enums/ExceptionType.java:14-29`, `J/core/RestExceptionHandler.java:17-35`).
- Lombok `@Slf4j`. **`log.error` in stage/prod e-mails the team** (SMTP appender, `R/logback-spring.xml:35-54,82-91`) — use `warn` for expected data problems (inferred).
### Javadoc
Sporadic; some classes carry `@since <date>` (e.g. `J/schema/SchemaOrganization.java`). Observed / medium.

## Angular frontend
- CLI naming `kebab.component.ts|html|scss|spec.ts`, selector prefix `app-` (lint-enforced). Models/pipes PascalCase files (`APP/models/Session.ts`, `APP/shared/pipes/IsTitle.ts`); `Functionn` avoids reserved word. Observed / high.
- NgModules (85 components, 5 standalone). **New components: declare in the existing feature NgModule** (explicit, confirmed 2026-12-15); the few standalone ones (`building-details-collector`) are exceptions.
- Admin feature triad `x-list` / `x-form-dialog` / `x-form`; list opens `MatDialog` and patches `dataSource` on `afterClosed()`; deletes wrapped in `@confirmationDialogDecorator({message})` (`APP/admin/components/function/function-list/function-list.component.ts:70-110`). Observed / high.
- **Reactive forms only** (0 ngModel). **Use `UntypedFormGroup`** like existing code (explicit, confirmed 2026-12-15; 65 files), typed `FormGroup<…>` exists in 3. Models expose `buildFormGroup()` (`APP/models/IForm.ts:3-6`). Submit buttons in parent use `form="<id>"`. Observed / high.
- Services: `@Injectable({providedIn:"root"})`, return `Observable<XxxJson>`; components wrap with `new Xxx(json)`. Injected fields named `private _xxxService` (134 occurrences); constructor injection (only `building-viewer` uses `inject()`). Observed / high.
- Models: class + `XxxJson` interface, constructor `(json | null)` fills defaults (`APP/models/BaseModel.ts:1-26`). Observed / high.
- Unsubscribe: `_destroyed$` + `takeUntil` most common in newer code (`APP/dashboard/components/session-tabs/session-tabs.component.ts:76,101-104`); also `takeUntilDestroyed`, `| async`, and many bare subscribes. Observed / medium.
- Errors: rely on `HttpErrorInterceptor` snackbar; use `SnackBarService` success/warn/info; user-facing text via `translateService.instant`/`| translate` with dotted kebab keys (`dashboard.session.tabs-title.building-details`); **add keys to both `en.json` and `nl.json`**. Observed / high.
- Imports: mix of `src/app/...` absolute (40 files) and relative; tsconfig aliases (`@app`, `@core`…) unused. Observed / high.
- Control flow: both `*ngIf` and `@if` in use (`session-tabs.component.html:18` vs `:35`). Observed / high.
