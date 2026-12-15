# API standards
Verified 2026-12-15. Category observed, confidence high unless noted.

- Base path `/api` (`J/core/api/ApiProvider.java:4`). Resource paths plural, kebab-case: `/api/sessions/{sessionCode}/formula-group-results`, `/api/sessions/{code}/variables`, `/api/sessions/{code}/question-responses`.
- Paths are `public static final String` constants in a per-feature `XApi` class (`J/session/SessionApi.java:21-36`); query-param names in `J/core/api/ApiParams.java` (`page`, `size`, `includedField`…).
- Sessions addressed by **code** (not id) and always scoped to the current user.
- Pagination: Spring `Page<Dto>` JSON (client model `APP/models/Page.ts`).
- Optional expansions via `includedField` → `FieldNames` enum (`J/question/QuestionController.java:32-39`).
- Bodies: `*Dto` JSON; dates `OffsetDateTime` in DTOs ↔ UTC `LocalDateTime` in entities (`J/core/ShallowMapper.java`).
- Delete returns `boolean`; PDF via `ResponseEntity<byte[]>` (`J/report/ReportController.java:28-48`).
- Errors: `{ "data": {...}, "ERROR_TYPE": "<ExceptionType>", "message": "..." }` with status from `ExceptionType` (`J/core/RestExceptionHandler.java:17-35`). 412 used for "entity referenced elsewhere" with references in `data` (`J/core/services/impl/SchemaEntityDeleteServiceImpl.java:64`). Plain `RuntimeException` → generic 500.
- SPA reads `error.message` for 400/404 and special-cases "cycle detected" (`APP/core/interceptors/http-error.interceptor.ts:25-46`).

## Authorization rules (`J/security/config/ApiAuthorizationConfig.java`)
- **New dashboard (appraiser) endpoints must be added to the allow-list**, otherwise they fall into `/api/** → ROLE_ADMIN` (`:70`). This file changed 8× in 2026 for exactly that reason.
- Public: `/favicon.ico`, `/assets/**`. `/api/users/me/**` all roles. Impersonation `/login/impersonate` for admin/domain-admin.
- Known gap: `DELETE /api/formula-response/{id}/sessions/{code}` not on allow-list (only POST is, `:207-212`) → admin-only (see `known-issues.md` KI-4).
- CSRF: cookie `XSRF-TOKEN`; Angular `HttpClientXsrfModule` sends header automatically.
