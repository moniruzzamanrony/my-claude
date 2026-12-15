# Allow the RMS scope (plus DAS admins) on file-number search

## Context
`GET /api/assignments/file-numbers` is currently locked to a new scope, `SCOPE_das_file_number_search`. That scope only works if someone adds it to the RMS client in `atmetis_connect_db`, and we want to skip that DB change.

RMS already calls DAS with a client-credentials JWT that carries the existing `RMS_ADMIN` scope (`AtmetisScopes.RMS_ADMIN`). For a JWT, the default resource-server converter turns that scope into the authority `SCOPE_RMS_ADMIN`. Your answers:
- the "RMS role" is the existing `RMS_ADMIN` scope
- logged-in DAS admins (SuperAdmin and DasAdmin) should also have access

## Changes

### 1. `app/das-web/src/main/java/nl/atmetis/das/web/config/ApiAuthorizationConfig.java`
- Replace `FileNumberSearchAuthority` (lines 32-33) with:
  ```java
  private final String RmsScriptAuthority =
      ApiConstants.SCOPE_PREFIX + AtmetisScopes.RMS_ADMIN.name();
  ```
- In `fileNumberSearchSecurity()` (lines 194-200), allow `{RmsScriptAuthority, SuperAdmin, DasAdmin}`. Update the comment to say: RMS machine client (RMS_ADMIN scope) and DAS admins.
- Keep the registration order you already have uncommitted. The path `/api/assignments/file-numbers` doesn't overlap any earlier matcher, so the order is harmless.
- This needs no new scope, no DB change and no converter change.

### 2. `app/das-web/src/test/java/nl/atmetis/das/web/config/ApiAuthorizationConfigTest.java`
- Add the constant `FILE_NUMBER_SEARCH = Assignment.ASSIGNMENT_BASE_PATH + Assignment.ASSIGNMENT_FILE_NUMBER_SEARCH` and add it to the `TestEndpointController` `@RequestMapping` list.
- Add the constant `SCOPE_RMS_ADMIN = "SCOPE_RMS_ADMIN"`.
- In the nested class `AssignmentControllerSecurity`, add the test `fileNumberSearch()`:
  - `assertAllowed(FILE_NUMBER_SEARCH, GET, SCOPE_RMS_ADMIN, ROLE_DAS_ADMIN)`. Also allow `ROLE_SUPER_ADMIN`, and add a constant for it if none exists.
  - `assertForbidden(FILE_NUMBER_SEARCH, GET, SCOPE_DAS_ADMIN, ROLE_DAS_STAFF, ROLE_DAS_ENGINEER, ROLE_DAS_USER)`
  - Drop `SCOPE_DAS_ADMIN` from the forbidden list if the DAS scripts should keep access. Default: forbidden, because the endpoint is meant for RMS.

## Verification
- `./mvnw -pl app/das-web test -Dtest=ApiAuthorizationConfigTest`, or the repo's Maven/Gradle wrapper equivalent.
- Manual check: get a client-credentials token for the RMS client from Atmetis Connect and confirm it contains `"scope": [... "RMS_ADMIN" ...]`. Call `GET /api/assignments/file-numbers?...` with it and expect 200. A token without that scope, or a ROLE_DAS_STAFF session, should get 403.
