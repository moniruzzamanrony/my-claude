# Outbuilding / main building limit system variables + submit modal

## Context
Commit e09135f3 added `SYS_MAIN_BUILDING_COUNT`, `SYS_OUT_BUILDING_COUNT` and `SYS_OUT_BUILDING_TOTAL_SURFACE`, and `BuildingDetails` (client) now carries `outBuildingCount`, `outBuildingTotalSurface` and `mainBuildingCount`. We now need three **limit** system variables. Unlike most system variables, these get a **default expression** when a schema is created:

| Variable | Default | Compared with |
|---|---|---|
| `SYS_OUT_BUILDING_COUNT_LIMIT` | `1` | `outBuildingCount` |
| `SYS_MAIN_BUILDING_COUNT_LIMIT` | `1` | `mainBuildingCount` |
| `SYS_OUT_BUILDING_TOTAL_SURFACE_LIMIT` | `25` | `outBuildingTotalSurface` |

When the user clicks Submit in the building details collector and any value is larger than its limit, a modal opens.

Decisions:
- Admins **cannot** edit the limits. Like `SYS_NET_COST`, they keep the existing "system variables can't have expression" guards. No admin UI change.
- The modal is the existing, unused `InfoDialogComponent` (title, message, Close). It lists every exceeded limit, and **the form is not submitted** while a value is over its limit. If you would rather have Cancel/Continue, that is a small swap; say so when approving.

## Backend (`app/server/src/main/java/nl/atmetis/atmetax/`)

1. **`variable/VariableType.java`**: add only the three constants, using the existing 2-arg constructor. The class structure, constructor and fields stay as they are. Place them after `SYS_OUT_BUILDING_TOTAL_SURFACE`, inside the system range (< 50000):
   ```java
   SYS_MAIN_BUILDING_COUNT_LIMIT(20400, "Maximum number of main buildings"),
   SYS_OUT_BUILDING_COUNT_LIMIT(20500, "Maximum number of outbuildings"),
   SYS_OUT_BUILDING_TOTAL_SURFACE_LIMIT(20600, "Maximum total surface area of all outbuildings"),
   ```
2. **`variable/VariableTypeDto.java`**: add the three names next to the existing SYS_*_BUILDING entries.
3. **`variable/VariableCRUDServiceImpl`**: add a private static map in this class, with no new file:
   ```java
   private static final Map<VariableType, String> SYSTEM_VARIABLE_DEFAULT_EXPRESSIONS = Map.of(
       VariableType.SYS_MAIN_BUILDING_COUNT_LIMIT, "1",
       VariableType.SYS_OUT_BUILDING_COUNT_LIMIT, "1",
       VariableType.SYS_OUT_BUILDING_TOTAL_SURFACE_LIMIT, "25");
   ```
   In `generateSystemVariables`, after the `SYS_NET_COST` block (lines 326-330, unchanged), add:
   ```java
   String defaultExpression = SYSTEM_VARIABLE_DEFAULT_EXPRESSIONS.get(varType);
   if (defaultExpression != null) {
     VariableExpressionDto dto = new VariableExpressionDto();
     dto.setTruthyExpression(defaultExpression);
     createVariableExpression(variable, dto);
   }
   ```
   This reuses the existing private `createVariableExpression(Variable, VariableExpressionDto)` (postfix conversion and sequence recalculation).
4. **`core/InitData.java`** (private `generateSystemVariables`, about lines 1554-1574): give the three limit variables their default expressions (`"1"`, `"1"`, `"25"`) inline, so dev seed schemas get them. Follow the existing `SYS_NET_COST` hand-built expression near line 1146.
5. **`buildingdetails/BuildingDetailsDto.java`**: add nullable `Double outBuildingCountLimit`, `mainBuildingCountLimit`, `outBuildingTotalSurfaceLimit`.
6. **`buildingdetails/BuildingDetailsServiceImpl.getBuildingDetailsBySessionCode`**: add a private `applyBuildingLimits(BuildingDetailsDto, long schemaId)` and call it in **both** return branches (line ~102 and ~122):
   - Load the schema's system variables with `variableInfoService.getSystemVariables(schemaId)` (the override branch already loads these, so reuse that list there).
   - For each limit type, read the root expression's `truthyExpression` and parse it as a double.
   - If the variable or expression is missing or unparsable, leave the limit `null` and the client skips that check. Schemas created before this change have no such variables, because nothing backfills them.
   - Check that `getSystemVariables` returns variables with their expression set loaded (`Variable.variableExpressionSet`). If it is lazy, the call already runs inside the service, so add `@Transactional(readOnly = true)` on the method if needed.

The camelCase aliases (`outBuildingCountLimit`, …) the `VariableType` static map generates don't clash with existing keys. The limits are not part of the submitted form payload, so the session-variables PUT is unaffected.

## Frontend (`app/client/atmetax-client-app/src/`)

1. **`app/models/BuildingDetails.ts`**: add `outBuildingCountLimit`, `mainBuildingCountLimit` and `outBuildingTotalSurfaceLimit` to the class (next to lines 83-85) and to the `BuildingDetailsJson` interface (~195-197). They are not form fields; `buildFormGroup()` is driven by `building-details-collector.fields.ts`, so it needs no change.
2. **`app/dashboard/components/building-details-collector/building-details-collector.component.ts`**
   - In `onSubmit()`, after the existing `_isMultipleRowCleared` and `_hasCompleteBuildingFunctionRow` checks and before building the payload, call a new `_getExceededLimitMessages(buildingDetailsValues)`.
   - That method reads the (possibly user-edited) values from `buildingDetailsValues["connectedBuildings"]` (`outBuildingCount`, `mainBuildingCount`, `outBuildingTotalSurface`) and compares each with its `this.buildingDetails.*Limit`. A value counts as exceeded when `limit != null && value > limit`.
   - It returns one translated line per exceeded limit, using `this._translateService.instant(key, { value, limit })`.
   - If any lines come back, open `this._dialog.open(InfoDialogComponent, { data: { title, message } })` with the lines joined by newlines, then `return` without emitting.
   - Import `InfoDialogComponent` from `app/shared/components/info-dialog/info-dialog.component.ts`. `MatDialog` and `TranslateService` are already injected (constructor lines 79-83).
   - If the message needs line breaks, check that `info-dialog.component.html` renders them (`white-space: pre-line`) and add that style if it doesn't.
3. **`assets/i18n/en.json` and `nl.json`**: under `"building-details-collector"` (line ~171), add a `limits` block:
   - `title`: "Building limits exceeded"
   - `outBuildingCount`: "Number of outbuildings ({{value}}) exceeds the limit of {{limit}}."
   - `mainBuildingCount`: same pattern for main buildings
   - `outBuildingTotalSurface`: "Total outbuilding surface ({{value}} m²) exceeds the limit of {{limit}} m²."

   Add Dutch equivalents in `nl.json`.

## Verification
- Backend: `./gradlew compileJava` (or `mvn compile`, whichever the server uses), plus existing tests for `VariableCRUDServiceImpl` / `BuildingDetailsServiceImpl` if present.
- Create a new schema from the admin UI. The variable list should show the three `*_LIMIT` variables with expressions `1`, `1`, `25`, their edit and delete buttons disabled, and the "view expression graph" button enabled.
- Call `GET /api/sessions/{code}/building-details`. The response includes the three limit fields, both for a fresh session and for one with submitted values. An old schema without the variables returns `null` limits, and no modal appears.
- Client: run `ng build` / lint. In the dashboard, open a session whose pand has 2 or more outbuildings (or type `outBuildingCount = 2` in the form) and click Submit. The modal lists the exceeded limit and nothing is submitted. Lower the value to 1 or less and submit: it succeeds as before.
