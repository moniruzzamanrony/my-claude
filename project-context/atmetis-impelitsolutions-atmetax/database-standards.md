# Database standards
MySQL 8, database `atmetax_db` (`README.md:10-11`). Verified 2026-12-15.

## ⚠ Schema management reality (observed / high)
- `spring.jpa.hibernate.ddl-auto=update` and **`spring.liquibase.enabled=false`** in the base config; no profile overrides (`R/application.properties:19-23`). Tests: `ddl-auto=create`, H2 (`app/server/src/test/resources/application-test.properties:1-3`).
- Liquibase changelog (`R/db/changelog/db.changelog-master.xml` → `db-changelog-1.xml` 157 changesets, `db-changelog-2.xml` 13) last changed **2024-11-05** (`391-change-cityjson-column-to-mediumtext`). Entities added since are missing from it: `BuildingFunctionColor`, `SchemaOrganization`, `SessionQuestionResponse`/`SessionQuestionAnswerResponse` (changelog still has `schema_question_response`).
- Whether stage/prod env sets `SPRING_LIQUIBASE_ENABLED` is unknown (env file not in repo) → open question.
- Column-size fixes done in entities directly (`2f1dad0c`, `54722cf4`).
- Config/master data moved stage→prod manually via `mysqldump` once (Jan 2024) (`Documents/migration_strategy.txt`, stale table list).

**Explicit (user confirmed 2026-12-15): schema changes rely on `ddl-auto=update` — change the JPA entity; do not add Liquibase changesets.**

## Legacy: Liquibase changeset conventions (for reference only)
- XML only; new files `db-changelog-<N>.xml` included from master.
- id: `<issue#>-<issue-title-slug>` (e.g. `391-change-cityjson-column-to-mediumtext`, `db-changelog-2.xml:137`); author: short username (`habib`, `moniruzzamanrony`, `imtiaz`).
- No rollback/preconditions/contexts used. Mostly schema-only; no data inserts.

## Naming (observed / high)
- Tables/columns snake_case, singular (`building_element_component_price`).
- Every owned table: `id BIGINT AUTO_INCREMENT`, `created_date`, `modified_date` (UTC `LocalDateTime`), `version INT NOT NULL` (optimistic lock) — from `BaseModel` (`J/core/BaseModel.java:28-53`).
- Reserved words (`schema`, `function`, `condition`, `user`) quoted in `@Table`.
- FKs: Hibernate-generated names in baseline (`FK1exbkfkl304arg354ggeuyhbb`), `ON DELETE/UPDATE RESTRICT`; hand-written indexes descriptive (`session_user_id_code_unique_index`, `db-changelog-2.xml:39`).
- Enums stored as INT codes (nested JPA converters). Booleans `BIT(1)`; large text `MEDIUMTEXT` (city_json).

## External (not owned) tables (observed / high)
`verblijfsobject`, `pand`, `` `3dbag` ``, `cadastralparcels__cadastralparcel`, `pand_parcel` — `@Immutable`, populated by other systems (BAG webapp / Python BRK importer). Never write to them; never add them to migrations. Spatial columns via `hibernate-spatial`; MySQL spatial index requires native query (`J/buildingdetails/BuildingDetailsEntityManagerServiceImpl.java:46-73`).

## Query conventions
See `coding-standards.md` → Repositories (derived queries, Querydsl fragments, no `@Query`). Slow-query log threshold 100 ms (`R/application.properties:25`).

## Seed data
`J/core/InitData.java` (`ApplicationRunner`): roles + building-function colours always; demo schema when `atmetax.db.initialize=true` (dev, test). Duplicates system-variable generation logic (`InitData.java:1555-1600`).
