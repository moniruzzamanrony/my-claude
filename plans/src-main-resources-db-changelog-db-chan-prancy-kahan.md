# Simplify Rms scope changeset per review comment

## Context
A reviewer pointed out that changeset `1795334400000-1` in
`src/main/resources/db/changelog/db.changelog-1.0.xml` is more defensive than needed:
- Fresh DB: no `Rms` row exists yet, so the update matches nothing; InitData later creates Rms with the scope.
- Existing DB: Rms was created by InitData and always has non-empty `scopes`, so NULL/empty handling is unnecessary.

## Change (single file: `db.changelog-1.0.xml`, lines 23-32)
Replace the changeset body with:

```xml
<!-- Grant Rms client the das_file_number_search scope on existing databases.
     On a fresh DB this runs before InitData and matches no rows. -->
<changeSet author="rony29" id="1795334400000-1">
  <update tableName="client_app">
    <column name="scopes" valueComputed="CONCAT(scopes, ',das_file_number_search')"/>
    <where>client_id = 'Rms' AND scopes NOT LIKE '%das_file_number_search%'</where>
  </update>
</changeSet>
```

- `where` clause: exactly the reviewer's suggestion.
- `valueComputed`: the `CASE WHEN scopes IS NULL OR TRIM(scopes) = ''` branch is dropped too, since it relies on the same assumption the reviewer stated (scopes is never null/empty). Keeping it would be inconsistent with the simplified `where`.
- Keep the same changeset `id`/`author`.

## Caveat
Editing the changeset changes its Liquibase checksum. If it has already run on any database (e.g. a local dev DB), startup will fail validation. Fix by deleting that row from `DATABASECHANGELOG` (id `1795334400000-1`) or running `clear-checksums`. Not an issue for environments where it hasn't been applied.

## Verification
- Start the app against an existing local DB without the scope → Rms `scopes` gets `,das_file_number_search` appended once.
- Restart → changeset not re-run; no duplicate.
- Fresh DB → changeset matches no rows; InitData seeds Rms with the scope.
