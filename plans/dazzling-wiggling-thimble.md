# Plan: show the connected-buildings modal when outbuildings are within the limit too, and colour main buildings and outbuildings

## Context
`BuildingDetailsCollectorComponent.onSubmit()` opens the 3D `CityJsonConfirmationDialogComponent` only when a limit is exceeded (main building count > limit, or outbuilding total surface > limit). In that dialog the requested pand keeps its own colours and every other building is grey.

What's wanted:
- **Trigger:** also open the modal when the pand has outbuildings (`outBuildingCount > 0`) and their total surface is **within** its limit. The user then sees what goes into the calculation before submitting.
- **Colours:** main building in one colour, outbuildings in another. Outbuildings always get the outbuilding colour, never grey.
- **Main count:** only the requested pand counts as the main building (the count is treated as 1). Any other main buildings (count > 1) are shown grey as "not calculated". The existing count-exceeded message still appears when the count is over the limit.

Blocker: `GET /building-details/{pandId}/connected-buildings` returns one flat `buildings` list (requested pand first). The client can't tell other main buildings from outbuildings, so the backend has to return them split.

## Backend (server)
1. `buildingdetails/ConnectedBuildingsDto.java`: replace `List<CityJsonDto> buildings` with:
   - `mainBuildings`: the requested pand first, then the other main buildings
   - `outBuildings`: the outbuildings, not counting the requested pand
2. `buildingdetails/BuildingDetailsServiceImpl.getConnectedBuildings()`: build the two lists from the existing `ConnectedBuildingsSummary` (`mainBuildingPandIds` / `outBuildingPandIds`, each minus `pandId`). Reuse `buildingDetailsRepository.findCityJsonsByPandIdIn()` once per non-empty set. No change to the summary query.

## Client
3. `models/ConnectedBuildings.ts`: change `buildings: CityJSON[]` to `mainBuildings: CityJSON[]` (requested first) and `outBuildings: CityJSON[]`.
4. `models/BuildingFunctionColor.ts` (next to `DEFAULT_BUILDING_COLOR`): add `OUT_BUILDING_COLOR`, a distinct material (for example orange: walls `0xf4a404`, roof `0xc77d00`, ground `0xf4a404`).
5. `building-details-collector.component.ts`:
   - `onSubmit()`: open the dialog when `exceededLimitMessages.length > 0 || this._hasOutBuildingsWithinLimit()`, otherwise submit straight away.
   - New `_hasOutBuildingsWithinLimit()`: `outBuildingCount > 0` and (`outBuildingTotalSurfaceLimit == null` or `outBuildingTotalSurface <= limit`).
   - `_openExceededLimitsDialog()` (rename it to `_openConnectedBuildingsDialog`):
     - `cityJsons`: `mainBuildings[0]` keeps its own colours (`material: undefined`), other `mainBuildings` get `DEFAULT_BUILDING_COLOR` (grey), and every `outBuildings` entry gets `OUT_BUILDING_COLOR`.
     - Title and message: when limits are exceeded, keep the existing `limits.title`, `limits.explanation` and messages. When none is exceeded (outbuildings within the limit), use the new `limits.withinTitle` and `limits.withinExplanation`, plus a `limits.outBuildingTotalSurfaceWithin` line ({{value}}, {{limit}}).
     - Legend: "Main building" (`defaultCityObjectMaterial.wallSurfaceColor`) and "Outbuilding" (`OUT_BUILDING_COLOR.wallSurfaceColor`); add "Not calculated" (grey) only when there is more than one main building.
   - Update the doc comments on `_confirmExceededLimits` / `_getExceededLimitMessages` to say what the dialog now covers.
6. `assets/i18n/en.json` and `nl.json`, under `building-details-collector.limits`:
   - `legend.mainBuilding` ("Main building" / "Hoofdgebouw"), `legend.outBuilding` ("Outbuilding" / "Bijgebouw"), and keep `legend.notCalculated`
   - `withinTitle` ("Connected buildings" / "Verbonden gebouwen")
   - `withinExplanation` ("The main building and its outbuildings are included in the calculation." / "Het hoofdgebouw en de bijgebouwen worden meegenomen in de berekening.")
   - `outBuildingTotalSurfaceWithin` ("Total outbuilding surface ({{value}} m²) is within the limit of {{limit}} m²." / "Totale oppervlakte bijgebouwen ({{value}} m²) valt binnen de limiet van {{limit}} m².")
   - Update `explanation` so it no longer says *only* the main building is calculated when outbuildings are coloured too. For example: "Main building and outbuildings are shown in colour; grey buildings are not calculated because:"
   - Remove `legend.calculated` if nothing uses it any more.

## Verification
- `./gradlew compileJava` (server) and `npx ng build` / `npx tsc --noEmit -p tsconfig.app.json` (client).
- Manual checks in the app, on the building-details form:
  1. A pand with 1 main building and outbuildings within the surface limit: the modal opens, main building blue, outbuildings orange, and Continue submits.
  2. A pand whose outbuilding surface is over the limit: the modal shows the exceeded message, outbuildings are still orange.
  3. A pand with 2+ main buildings over the count limit: the extra main buildings are grey and the legend shows "Not calculated".
  4. A pand with no outbuildings and no exceeded limits: no modal, it submits directly.
