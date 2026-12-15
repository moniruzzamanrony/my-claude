# Project overview

## Purpose (explicit — documented)
AtMetax calculates rebuilding costs of buildings from a physical address, using open Dutch geodata
(BAG, 3DBAG CityJSON, BRK cadastral parcels), 3D rendering, and appraiser-customisable calculation
schemas. Evidence: `README.md:1-5`. Confidence: high.

## Users / roles (observed)
- **Appraiser (`ROLE_USER`)** — creates sessions, answers questions, views result, downloads PDF report.
- **Admin (`ROLE_ADMIN`, alias `ROLE_SUPER_ADMIN`)** — maintains schemas, building-element price catalogue, dashboard questions, formula units, users.
- **Domain admin (`ROLE_DOMAIN_ADMIN`)** — admin for own organization; can impersonate non-admin users of own org.
Evidence: `J/user/RoleEnum.java:6-43`, `J/security/oauth2/AtmetaxSwitchUserServiceImpl.java:40-66`. Confidence: high.

Users authenticate via **AtmetisConnect** (sibling OIDC provider, separate repo). Each user belongs to one Organization; organizations are assigned schemas (`SchemaOrganization`), at most one active schema per organization. Evidence: `J/user/User.java:53-57`, `J/schema/SchemaCRUDServiceImpl.java:41-48`. Confidence: high.

## Domain glossary
| Term | Meaning | Evidence |
|---|---|---|
| Session | One appraisal of one building by one user; code format `YY.MM.<n>` | `J/session/Session.java:21-86`, `J/session/SessionCRUDServiceImpl.java:228-272` |
| Schema | Admin-defined calculation model (questions, conditions, variables, functions, formula groups) | `J/schema/Schema.java:19-89` |
| Schema entity | `(SchemaEntityType QS/CN/VR/FN, id)` key used by the engine | `J/core/SchemaEntity.java:13-22` |
| Code dictionary | Schema-unique codes for Q/C/V/F used in expressions (`QS50`, `VR12`) | `J/codedictionary/CodeDictionary.java:22-31` |
| System variable | `SYS_*` variable whose value is a session input (geometry, BAG attributes, main/outbuilding counts), not an expression | `J/variable/VariableType.java:202-254` |
| System question | Question of type SYS_TEXT / SYS_TEXT_DATETIME, filled from building data | `J/question/QuestionType.java:14-20` |
| Formula group / formula | Cost sheet lines; value = `varC` else `varA*varB` | `J/formulagroup/formula/FormulaInfoServiceImpl.java:24-41` |
| SYS_NET_COST / SYS_RESULT_ADJUSTMENT | Generated net-cost variable and appraiser-adjustment delta | `J/variable/NetCostVarManagerServiceImpl.java:30-87` |
| Building element / price | Price catalogue synced into `P_<code>` variables | `J/variable/VariableCRUDServiceImpl.java:240-298` |
| Dashboard question | Schema-independent pre-session questions per organization group | `J/dashboardquestion/DashboardQuestion.java:24-51` |
| Pand / verblijfsobject | BAG building / address object (read-only external tables) | `J/building/Building.java`, `J/address/Address.java:18-30` |
| Main building / outbuilding | Pand on the same cadastral parcel(s); `addressObjectCount==0` ⇒ outbuilding | `J/pandparcel/PandParcelQdslRepositoryImpl.java:69-131` |
| "V3" | Current product concept (2026); many issues "align … with AtMetax V3" | commits `b9674680`, `c0d6dbe6` |

## Repository layout
```
README.md, .gitlab-ci.yml, Documents/ (2021-2024 analysis docs, mockups; data_model.txt is stale)
app/pom.xml            Maven parent (modules: server, client); Spotless
app/Dockerfile         multi-stage image
app/server/            Spring Boot app (J/, R/, T/, repo/ = local Maven repo for Calibri font jar)
app/client/            Maven wrapper module building Angular into a jar
app/client/atmetax-client-app/   Angular 17 SPA
```
Sibling systems (separate repos): AtmetisConnect (OIDC), Bag-Webapp / Python BRK importer (populate shared MySQL tables). Evidence: `README.md:10-13`, `J/pandparcel/PandParcel.java:14-15`. Confidence: medium (Bag-Webapp coupling inferred — no HTTP client exists).
