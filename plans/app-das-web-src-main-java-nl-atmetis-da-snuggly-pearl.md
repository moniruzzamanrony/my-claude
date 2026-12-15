# Restrict `GET /api/assignments/file-numbers` to RMS (machine scope)

## Context
`AssignmentController#searchFileNumbers` is meant for RMS to validate a DAS file number. Today it falls
through to the `/api/** → authenticated()` baseline, so any signed-in DAS user can call it. We restrict it to
machine clients holding `SCOPE_DAS_ADMIN` (`AtmetisScriptAuthority`), which is how DAS already secures
machine-only endpoints (e.g. `POST /api/addresses/batch`). The user chose this option. No tests.

## Change: `das-web/src/main/java/nl/atmetis/das/web/config/ApiAuthorizationConfig.java`
1. Constructor: call `fileNumberSearchSecurity();` after `createAssignmentFromCompletedSecurity();`, before the
   `/api/**` baseline.
2. Add the method next to the other assignment rules (same style as `createAssignmentFromCompletedSecurity`):
```java
private void fileNumberSearchSecurity() {
  // GET /api/assignments/file-numbers => machine clients only (RMS via DAS_ADMIN scope)
  addMatchersToAuthorizeRequest(
      Assignment.ASSIGNMENT_BASE_PATH + Assignment.ASSIGNMENT_FILE_NUMBER_SEARCH,
      new HttpMethod[] {HttpMethod.GET},
      new String[] {AtmetisScriptAuthority});
}
```
Result: a JWT with `SCOPE_DAS_ADMIN` → allowed. DAS users (any `ROLE_*`, including admins) → 403. No token → 401.

## Outside DAS (for the RMS rollout, not changed here)
- RMS must call with a `client_credentials` token that requests the `DAS_ADMIN` scope. In atmetis-connect,
  the `Rms` client currently has only `ClientScopes`, so `DAS_ADMIN` has to be added to its scopes.
  RMS also needs a client_credentials registration, like DAS's `das-client`.
- `AtmetisScripts` and `ModxBot` also hold `DAS_ADMIN`, so they can call this endpoint too (an accepted trade-off).

## Verification
- `./mvnw -q -o -pl das-web -am compile` (includes the spotless check).
