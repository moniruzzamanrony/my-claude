# Fix `[invalid_scope]` on RMS → DAS client_credentials token request

## Context
`DasAssignmentController` asks atmetis-connect for a `client_credentials` token using registration `rms-client` (client `Rms`, scope `DAS_ADMIN`). The auth server rejects it with `invalid_scope` because the **`Rms` row already in the `client_app` table doesn't list `DAS_ADMIN`**.

`InitData.createClientApps()` in atmetis-connect was already changed to add `DAS_ADMIN` to `Rms`, but it returns early when `clientAppRepository.count() != 0`. So that change only affects a fresh database. Local, stage and release databases all still have the old scopes. The RMS side (`application.properties`, `OAuth2SecurityConfig.clientCredentials()`, the controller) is correct and needs no change.

## Change (one file in atmetis-connect, no RMS changes)
`/Volumes/Workspaces/Office/atmetis-connect/src/main/resources/db/changelog/db.changelog-1.0.xml`: add a Liquibase changeset that appends `DAS_ADMIN` to the existing `Rms` client and skips rows that already have it:

```xml
<changeSet author="rony29" id="1763452800000-1">
  <comment>Grant Rms client DAS_ADMIN scope so rms can call das as a machine client</comment>
  <sql>
    UPDATE client_app
    SET scopes = CONCAT(scopes, ',DAS_ADMIN')
    WHERE client_id = 'Rms'
      AND FIND_IN_SET('DAS_ADMIN', scopes) = 0
  </sql>
</changeSet>
```
- Liquibase runs this once in every environment (dev, stage and production), so nobody has to edit a database by hand.
- On a fresh database, `InitData` already seeds `DAS_ADMIN`. The `FIND_IN_SET` guard makes the update do nothing in that case. The changeset runs before `InitData`, while the table is still empty, so it matches no rows anyway.
- MySQL syntax (`CONCAT`/`FIND_IN_SET`), which matches the existing `BIT(1)`/`VARCHAR(255 BYTE)` changesets.

## Verification
1. Restart atmetis-connect (dev profile). Confirm the Liquibase log shows the changeset ran, and that `SELECT scopes FROM client_app WHERE client_id='Rms'` ends with `,DAS_ADMIN`.
2. Request a token directly:
   `curl -s -X POST http://localhost:9090/oauth2/token -d grant_type=client_credentials -d client_id=Rms -d client_secret=rms_secret -d scope=DAS_ADMIN`. You should get an `access_token`, not `invalid_scope`.
3. Start DAS (8081) and RMS, then call the RMS file-number search endpoint (`DasAssignmentApi.FILE_NUMBERS_PATH?fileNumber=...`) from the dashboard. It should return a list with no `OAuth2AuthorizationException` in the RMS log.
