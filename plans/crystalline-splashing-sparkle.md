# Let the RMS user token call DAS file-number search

## Context
RMS calls DAS `GET /api/assignments/file-numbers` with the logged-in user's `rms-reg` token (the machine `rms-client` setup was already removed). DAS returns **403** because its rule (`das/.../ApiAuthorizationConfig.java:194-198`) requires `SCOPE_RMS_ADMIN`, and the user token only has `openid, profile, email, organization, roles`.

The user wants to keep the user token and has already allowed `RMS_ADMIN` in DAS. So the token needs the `RMS_ADMIN` scope. Spring only puts a scope in the token when two things are both true:
- RMS asks for it during login (the `rms-reg` scope list), and
- the auth server's `Rms` client is allowed to have it (`client_app.scopes`, read in `AtmetisRegisteredClientRepository.java:67-70`; the default `ClientSettings` means no consent screen).

Today the `Rms` client's allowed scopes are `openid,profile,email,address,phone,organization,roles,das_file_number_search` (`atmetis-connect/.../InitData.java:87`). `RMS_ADMIN` isn't there.

Risk is small: in DAS, `RMS_ADMIN` only unlocks the file-number endpoint (it's used nowhere else).

## Changes

### 1. RMS: request the scope at login
`app/rms-server/src/main/resources/application.properties:16`
```
spring.security.oauth2.client.registration.rms-reg.scope=openid, profile, email, organization, roles, RMS_ADMIN
```
`DasAssignmentController` stays as it is now: no `clientRegistrationId`, so `setDefaultOAuth2AuthorizedClient(true)` sends the user's token.

### 2. Auth server database: allow the scope for the existing `Rms` row
`InitData` only seeds an empty database, so the existing row needs a one-time update:
```sql
UPDATE client_app SET scopes = CONCAT(scopes, ',RMS_ADMIN') WHERE client_id = 'Rms';
```
(This can be done in atmetis-connect's admin UI instead, if it has one.)

### 3. Auth server seed data: same scope for new databases
`atmetis-connect/src/main/java/nl/atmetis/connect/model/InitData.java:87`
```java
String rmsScopes = clientScopes + ",das_file_number_search," + MachineScopes.RMS_ADMIN.name();
```
This is in another repo and keeps fresh local setups in sync. Leave it out if you'd rather not touch atmetis-connect.

## Order matters
Do step 2 before restarting RMS with step 1. Otherwise every login fails with `invalid_scope`.

## Verification
1. Apply step 2 and restart the auth server if it caches clients. Then rebuild and restart RMS: `target/classes` is stale.
2. Log out of RMS and log in again. Existing sessions hold the old token without the scope.
3. Optionally decode the access token (e.g. jwt.io) and check that `scope` contains `RMS_ADMIN`.
4. Run the file-number search in the RMS UI, or call `GET /api/das/...` (the `DasAssignmentApi.FILE_NUMBERS_PATH`). Expect 200 with a JSON list instead of 403.
