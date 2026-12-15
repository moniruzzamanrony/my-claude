# Dependencies
Verified 2026-12-15 from `app/pom.xml`, `app/server/pom.xml`, `FE/package.json`.

## Backend
| Dependency | Version | Notes |
|---|---|---|
| Java | 25 | upgraded `fce8ce74` (2026-08-17) |
| spring-boot-starter-parent | 3.5.14 | web, data-jpa, security, oauth2-client, mail, devtools |
| hibernate-spatial | (BOM) | JTS geometry for BAG/BRK |
| mysql-connector-j | (BOM) | runtime |
| Querydsl jpa/apt (jakarta) | (BOM `${querydsl.version}`) | 17 Qdsl repos |
| MapStruct | 1.5.3.Final | old relative to Java 25 |
| Lombok + lombok-mapstruct-binding 0.2.0 | (BOM) | |
| liquibase-core | (BOM) | disabled at runtime |
| JasperReports + jasperreports-pdf | 7.0.3 | templates authored in Jaspersoft Studio 7.0.3 |
| nl.atmetis:calibri | 1.0 | Jasper font extension, in-repo Maven repo `app/server/repo` (Calibri is MS-licensed — licensing unverified) |
| commons-lang3 | (BOM) | |
| Test: spring-boot-starter-test, spring-security-test, H2 | (BOM) | |
| Spotless + google-java-format | 1.36.1 | |
| frontend-maven-plugin | 1.15.0 | Node v20.11.0 |

## Frontend
| Dependency | Version |
|---|---|
| Angular core/router/forms/animations, Material, CDK | ^17.2 |
| TypeScript | ~5.3.3 |
| RxJS | ~7.4.0 |
| zone.js | 0.14 |
| three / @types/three | 0.161 |
| lil-gui, fast-triangle-triangle-intersection | — |
| @ngx-translate/core / http-loader | 15 / 8 |
| Tailwind CSS | 3.4.3 (preflight off, `important: "#tw-important"`) |
| @jsplumb/browser-ui, lodash-es, ng2-pdf-viewer, ngx-currency, ngx-indexed-db | — |
| Karma 6.4, Jasmine 5.1, ng-mocks 14 | test |
| ESLint 9, typescript-eslint, **angular-eslint 19.2.0** (skew vs Angular 17), Prettier 3.2.5 | lint |

## Runtime services
MySQL 8+, AtmetisConnect (OIDC), shared BAG/3DBAG/BRK tables (Bag-Webapp / Python BRK importer), SMTP relay.
