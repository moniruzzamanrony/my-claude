# Fix: `invalid_scope` when RMS requests a DAS machine token

## Context
`GET /api/dasAssignments/fileNumbers` fails with `ClientAuthorizationException: [invalid_scope]`.
The error is thrown while RMS fetches the client_credentials token, before any call reaches DAS.

**Root cause:** RMS's `rms-client` registration asks Atmetis Connect for scope `DAS_ADMIN`. Atmetis
Connect only grants scopes listed in the client's DB row (`client_app.scopes`, split on `,` in
`AtmetisRegisteredClientRepository.java:70`). The local `Rms` row predates the feature, so it only has
`openid,profile,email,address,phone,organization,roles`.

The earlier `InitData.java` change doesn't help an existing DB.
`createClientApps()` returns early when `clientAppRepository.count() != 0`, so it only seeds empty
databases. Stage and prod would fail the same way.

## Fix: a Liquibase data changeset (one place, every environment)
Atmetis Connect already runs Liquibase on startup (`spring.liquibase.enabled=true`, master
`db/changelog/db.changelog-master.xml`), and that happens before `InitData` runs. Add one changeset to
`atmetis-connect/src/main/resources/db/changelog/db.changelog-1.0.xml`, following the existing
changesets there:

```xml
<changeSet author="rony29" id="<epoch-ms>-1">
  <comment>Rms needs DAS_ADMIN to call DAS machine apis (file number search)</comment>
  <sql>
    UPDATE client_app SET scopes = CONCAT(scopes, ',DAS_ADMIN')
    WHERE client_id = 'Rms' AND scopes NOT LIKE '%DAS_ADMIN%'
  </sql>
</changeSet>
```

- **Existing DB (local/stage/prod):** appends `DAS_ADMIN` once. The `NOT LIKE` guard keeps it idempotent.
- **Fresh DB:** updates no rows, because the table is still empty. Then `InitData` seeds `Rms` with
  `DAS_ADMIN` (the earlier change, kept as is).
- `scopes` is `VARCHAR(255)`. The new value is about 60 characters.
- This removes the "edit stage/prod by hand" step from the previous plan.

## Files
| Repo | File | Action |
|------|------|--------|
| atmetis-connect | `src/main/resources/db/changelog/db.changelog-1.0.xml` | Add the changeset above |

Nothing changes in RMS or DAS. Their config was already correct.

## Verification
1. Restart Atmetis Connect and check the log for the changeset being applied. Then confirm the row:
   `SELECT scopes FROM atmetis_connect_db.client_app WHERE client_id='Rms';` → ends with `,DAS_ADMIN`.
2. Restart RMS, or log out and in again. A failed token attempt isn't cached, but a fresh session rules it out.
3. Dashboard → new session → type 4 or more characters → the dropdown shows DAS file numbers. If DAS then
   returns 403, its `ApiAuthorizationConfig` (`SCOPE_DAS_ADMIN`) isn't running the updated code. Restart DAS.
4. Atmetis Connect compiles/starts cleanly (`./mvnw -o compile`; Liquibase validates on startup).

**Quick unblock without restarting Atmetis Connect** (local only, optional): run the same `UPDATE` in
MySQL by hand. Liquibase will then see no matching row and do nothing.
