# Show the building modal when there are outbuildings, and colour main and outbuildings separately

## Context
At the moment the modal in `building-details-collector` opens only when a limit is exceeded. It colours the session's own building and greys out every other connected building. The user wants:
- **When it opens:** when the main building count limit is exceeded, when the outbuilding surface limit is exceeded, **or when the pand has outbuildings within the surface limit**. It stays closed when there is nothing to show.
- **Colouring:**
  - The session's main building is always coloured (calculated).
  - Outbuildings are coloured when their total surface is within the limit, and grey when it's exceeded.
  - Other main buildings are always grey.
- **Message:** when nothing is exceeded, show a new "included in the calculation" message instead of the "grey buildings are not calculated because:" explanation.

Blocker: `ConnectedBuildingsDto.buildings` is one flat list (the requested pand first, then all the rest), so the client can't tell outbuildings apart. The server already knows which is which (`ConnectedBuildingsSummary.mainBuildingPandIds` / `outBuildingPandIds`). It just has to send them split.

## Server: `app/server/src/main/java/nl/atmetis/atmetax/buildingdetails/`
1. **`ConnectedBuildingsDto.java`**: replace `List<CityJsonDto> buildings` with:
   - `CityJsonDto requestedBuilding`: the session's own pand.
   - `List<CityJsonDto> mainBuildings`: the other connected main buildings.
   - `List<CityJsonDto> outBuildings`: the connected outbuildings, not counting the requested pand.
2. **`BuildingDetailsServiceImpl.getConnectedBuildings()`**: build the two lists from `summary.mainBuildingPandIds()` and `summary.outBuildingPandIds()`, with `pandId` removed from both. The requested pand can be classified as an outbuilding when it has 0 addresses.
   - Add a small private helper, `findCityJsons(Set<String> pandIds)`. It returns `List.of()` when the set is empty, otherwise `buildingDetailsRepository.findCityJsonsByPandIdIn(pandIds)`. This keeps the existing guard against an empty `IN`.

## Client: `app/client/atmetax-client-app/src/`
3. **`app/models/ConnectedBuildings.ts`**: mirror the DTO with `requestedBuilding: CityJSON; mainBuildings: CityJSON[]; outBuildings: CityJSON[]`.
4. **`building-details-collector.component.ts`**:
   - **`onSubmit()`**: open the modal when `exceededLimitMessages.length > 0 || this.buildingDetails?.outBuildingCount > 0`. Otherwise call `_submitPayload()` as before.
   - **`_openExceededLimitsDialog()`** (rename to `_openConnectedBuildingsDialog`):
     - `outBuildingsCalculated` is true when the outbuilding total surface is within the limit (a missing limit or value counts as within).
     - `cityJsons` lists, in order:
       - the requested building, with no material, so it is coloured;
       - the outbuildings, with no material when `outBuildingsCalculated` and `DEFAULT_BUILDING_COLOR` otherwise;
       - the main buildings, always `DEFAULT_BUILDING_COLOR`.
     - The message is `[explanation, ...exceededLimitMessages]` when any limit is exceeded. Otherwise it is the new `limits.included` text.
     - The title is `limits.title` ("Building limits exceeded") when a limit is exceeded. Otherwise it is the new `limits.includedTitle`.
     - The legend shows "Not calculated" only when at least one grey building is drawn.
   - Rename the doc comments on `_confirmExceededLimits` and the dialog method to match the new behaviour.
5. **`assets/i18n/en.json` and `nl.json`**, under `building-details-collector.limits`, add:
   - `includedTitle`: "Buildings in the calculation" / "Gebouwen in de berekening"
   - `included`: "The main building and its outbuildings are included in the calculation." / "Het hoofdgebouw en de bijgebouwen worden meegenomen in de berekening."

The dialog component (`city-json-confirmation-dialog`) needs no changes. `cityJsons` and `legend` already take what's described above.

## Verification
- Server: from `app/server`, run Maven `spotless:apply`, then `compile` (`~/.m2/wrapper/dists/apache-maven-3.9.9-bin/.../bin/mvn -o`).
- Client:
  - `npx prettier --write` on the changed files.
  - `npx tsc -p tsconfig.app.json --noEmit` and `npx eslint` on the collector.
  - `npx ng test --include='**/building-details-collector.component.spec.ts' --include='**/city-json-confirmation-dialog.component.spec.ts' --watch=false`.
- `GET .../building-details/{pandId}/connected-buildings` should return `requestedBuilding`, `mainBuildings` and `outBuildings`.
- In the UI, submit the building details step for:
  - a pand with outbuildings ≤ 25 m²: the modal opens with the "included" title and message, main building and outbuildings coloured, and no "Not calculated" legend;
  - a pand with outbuildings > 25 m²: the "exceeded" message, outbuildings grey;
  - a pand with more than one main building: the other main buildings are grey;
  - a pand with no outbuildings and one main building: no modal, and the step submits straight away.
