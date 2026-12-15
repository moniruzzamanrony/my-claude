# Plan: confirm popup when the `OUTBUILDING_SURFACE_SUM` schema condition is true on building-details submit

## Context
An admin created a schema **Condition** with code `OUTBUILDING_SURFACE_SUM` (operand: the
`SYS_OUTBUILDING_SURFACE_SUM` variable). When the user submits the building-details form and that
condition is true, show a **Yes/No popup**: Yes = save anyway and go to the next step, No = close
and stay on the form. Message text: dummy (user will change it later).

### Existing trigger approach (findings)
- Schema conditions today only **show/hide questions** (client `SchemaEvaluatorService` /
  `ConditionEvaluatorService` over `GET /schemas/{id}/question-visibilities`) and pick **variable
  expressions** (server). No condition → message/popup mechanism exists, and this condition is not
  in any user-facing API (question-visibilities only returns entities grouped with questions).
- The server can evaluate a single condition: `ConditionInfoService.findByCodeAndSchemaId(code, schemaId)`
  + `ConditionEvaluatorService.evaluate(condition, Map<SchemaEntity, Double>, questionResponses)` which
  writes `1.0/0.0` under `SchemaEntity(CONDITION, id)`. Precedent for hard-coded codes:
  `NetCostVarManagerServiceImpl` (`SYS_NET_COST.name()`).
- Building-details submit: `BuildingDetailsCollectorComponent.onSubmit` → emits payload →
  `session-tabs.component.ts#onBuildingDetailsSubmit` → `SessionService.updateSessionVariables` →
  `PUT /sessions/{code}/variables` → `SessionCRUDServiceImpl.updateSessionVariables`.
- Reusable popup: `ConfirmationDialogService.openDialog({message})` (shared, Yes/No, returns
  `Observable<boolean>`), `SharedModule` already imported by `DashboardModule`.

### Blocker found (must fix, otherwise the condition is always false)
`SessionCRUDServiceImpl.SystemValues` maps payload keys only via `VariableType.parseEnum`, which
expects `outbuildingSurfaceSum` / `outbuildingCount` / `mainbuildingCount`. The form sends
`outBuildingTotalSurface` / `outBuildingCount` / `mainBuildingCount` (the `BuildingDetailsFieldMapping`
keys), so those three values are **silently dropped and never saved**.

## Approach — server check before save, client confirms and resubmits
Two-phase on the existing endpoint: first submit runs the check; if the condition is true the server
saves nothing and returns **412 PRECONDITION_FAILED**; the client shows the popup; **Yes** resubmits
with `?confirmed=true` (check skipped, values saved), **No** does nothing.

### Server (`app/server/.../`)
1. **`buildingdetails/BuildingDetailsFieldMapping.java`** — add a static key lookup
   `static BuildingDetailsFieldMapping parseKey(String key)` (map built once from `values()`, null if unknown).
2. **`session/SessionCRUDServiceImpl.java`**
   - `SystemValues`: resolve `VariableType` via `BuildingDetailsFieldMapping.parseKey(key)` first,
     fall back to `VariableType.parseEnum(key)` (fixes the blocker; other keys unchanged).
   - `updateSessionVariables(..., boolean confirmed)`: after `new SystemValues(values)` and **before**
     persisting: `if (!confirmed && isOutBuildingSurfaceConditionMet(schema, systemValues.variableValues))
     throw new RestRuntimeException(ExceptionType.PRECONDITION_FAILED, Map.of("conditionCode", OUTBUILDING_SURFACE_SUM_CONDITION_CODE));`
   - private `isOutBuildingSurfaceConditionMet`: condition not in schema → false; else build
     `Map<SchemaEntity, Double>` = `SchemaEntity(VARIABLE, sysVar.id) → submitted value` for the
     submitted system variables, `conditionEvaluatorService.evaluate(condition, map, Map.of())`,
     return `map.get(SchemaEntity(CONDITION, condition.id)) == 1.0`.
   - constant `OUTBUILDING_SURFACE_SUM_CONDITION_CODE = "OUTBUILDING_SURFACE_SUM"`; inject
     `ConditionInfoService` + `ConditionEvaluatorService`.
   - Limitation (documented in Javadoc): operands must be variables/expressions; a function/condition
     operand has no value in the map → condition evaluates false → no popup.
3. **`session/SessionCRUDService.java`** + **`session/SessionController.java`** — add
   `@RequestParam(defaultValue = "false") boolean confirmed` and pass it through.

### Client (`app/client/atmetax-client-app/src/`)
4. **`app/dashboard/services/session.service.ts`** — `updateSessionVariables(code, values, confirmed = false)`:
   send `confirmed` as query param when true; `context: new HttpContext().set(SKIP_INTERCEPTOR, true)`
   so the 412 doesn't also raise the global generic snackbar (pattern from `admin/services/condition.service.ts`).
5. **`app/dashboard/components/session-tabs/session-tabs.component.ts`** — inject
   `ConfirmationDialogService`; `onBuildingDetailsSubmit(payload, confirmed = false)`:
   on error `status === 412` → `openDialog({ message: translate("building-details-collector.confirmations.outBuildingSurfaceSum") })`
   → on `true` call `onBuildingDetailsSubmit(payload, true)`; other errors keep the existing
   `errors.submitFailed` snackbar. `isLoading = false` before opening the dialog.
6. **`assets/i18n/en.json` / `nl.json`** — dummy `building-details-collector.confirmations.outBuildingSurfaceSum`
   text (EN + NL placeholder, to be replaced by the user).

## Verification
- `mvn -q compile` (server) and `npm run build` / `ng test --include building-details-collector` (client) locally.
- Schema **without** the condition: submit behaves as today; `outBuildingTotalSurface` etc. are now
  saved (re-open the step → values shown).
- Schema **with** condition true for the entered value: popup appears, nothing saved;
  **No** → stays on form; **Yes** → saved and stepper advances (network: second PUT has `?confirmed=true`).
- Condition false → saves directly, no popup. Other server errors → `submitFailed` snackbar.
