# Review: insert_19_04932.sql / insert_20_11102.sql (DAS legacy dossier inserts)

## Context
Two hand-written SQL scripts in `/Volumes/Workspaces/Office/das-review-491-issue/` add the missing dossiers
19.04932 (source: `_dossieroverzicht.xlsx` row 5078 + `das/Documents/AssignmentFiles/addresslist_RMS.csv:1038`)
and 20.11102 (source: `BulkOpdrachten-149.pdf`). The review checked them against:
- JPA domain `das/app/das-repository/.../model/*.java` and the real DDL (DAS dump `Data/das_db_2026_Jul_07_032631.tgz`)
- the 2021 migration that created the "same shape" rows: `das/app/das-scripts/dossier_parser/*`
- the reference rows 19.07846 (id 8103) and 20.11100–20.11104 (ids 11497–11500) in that dump.

Verified OK: all NOT NULL columns are filled, enum ints match converters, file numbers 4932/11102 are free
(unique key is `(file_number, sub_file_number)` with no year), invoice 19701635 is free, orgs 12602/5634, user 9 (GK),
addresses 9083056 (Hanzeweg 7, 7491BK) and 5198566 (De Lind 57, 5061HT), risk types 4/8, and third-party role 1 (Adviseur) are all correct.
`internal_remark 'R '` and the `', volledig adres: …'` remark match what the migration produces.

## Fixes to apply

### insert_19_04932.sql
1. **Schedule date (bug):** `'2019-06-14 09:00:00'` → `'2019-05-14 09:00:00'` (start and end). Change the comment to 14-05-2019 11:00 CEST.
   Col R (`uiterste bezoekdatum`, 43630) is the deadline. The visit is col T (`geplande bezoekdatum`, 43599), the column the migration used (`visit_date_indx`).
2. **customer_id:** `33836` → `2265` (Coöperatie Licent). All 162 migrated "Licent Assuradeuren BV" dossiers use 2265. No assignment uses 33836.
3. **sla_date:** add `sla_date = '2019-07-12'` (received date + 70 days, the same as every 2019 Licent INSPECTIE/EN_ROUTE dossier and 8103).
4. Optional: `planner_id` (8103 has 31). Not enforced for COMPLETED.

### insert_20_11102.sql
1. **risk_object_address (data-integrity bug):** add one row per risk object linking to address 5198566.
   Every one of the 48,694 risk objects in prod has one; the visit address must be in the risk addresses (`Assignment.java:155-160`).
2. **planner_id:** set it (neighbours use 10 = GvK). All 332 PLANNING rows have one, and `AssignmentCrudServiceImpl.java:383-387` throws on save without it.
3. **sla_date:** add `'2021-04-30'` (2020-11-01 + 180 days, sla_record id 4; same as 11497–11500).
4. **Status PLANNING:** needs the user's decision. There are 0 open 2019–2021 dossiers in prod, and the neighbours are all COMPLETED.
5. Wrap the script in `START TRANSACTION … COMMIT` and capture IDs with `LAST_INSERT_ID()` like the 19 file, instead of `WHERE o.name = …` lookups. A re-run currently duplicates the org, third party and risk objects.
6. Optional: put the ObjectOpmerking in `risk_object.remark`.

### Both
- After running, restart DAS. The new organizations are only added to the Hibernate Search index at startup
  (`HibernateSearchIndexer` @PostConstruct → `OrganizationIndexService.reindexAll`), so they won't show in org search until then.

## Verification
Run each script on a copy of the dump, then:
- `SELECT * FROM assignment WHERE file_number IN (4932,11102)` and compare with ids 8103 / 11498.
- `SELECT ro.id FROM risk_object ro LEFT JOIN risk_object_address roa ON roa.risk_object_id=ro.id WHERE roa.id IS NULL` returns 0 rows.
- Open both dossiers in the DAS UI: edit and save 20.11102 (no planner error), and check that the 19.04932 visit shows 14-05-2019 11:00.
