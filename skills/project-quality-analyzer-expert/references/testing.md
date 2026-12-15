# Testing, Security, Configuration, Documentation

## Testing

- Inventory: test directories, frameworks, counts of unit / integration / e2e tests, and
  which modules have none. Report numbers.
- Coverage: read existing coverage reports if present (JaCoCo, Istanbul/nyc, coverage.py).
  Do **not** claim a percentage you did not measure.
- Testability blockers: static calls to infrastructure, `new` inside business logic, hidden
  time / random / environment dependencies, very large classes.
- Test quality: no assertions, assertions on mocks only, sleep-based waits, order-dependent
  tests, disabled or skipped tests with no reason given.
- Before any risky refactor in the roadmap, recommend characterization tests for the area.
- Run tests only if it is safe and cheap (no external services, no data mutation). Record
  the exact command and the real result.

## Security (static review; not a penetration test)

- Hard-coded secrets, tokens, passwords and private keys in source, config or history-visible
  files. **Do not reproduce secret values in the report.** Give path, line and type only.
- Injection risks: string-built SQL, shell or LDAP calls; unsanitized template rendering.
- Missing or inconsistent authorization checks on endpoints.
- Insecure defaults: CORS `*` with credentials, disabled CSRF without reason, debug
  endpoints exposed, verbose error responses.
- Unsafe deserialization; weak crypto or hashing; TLS verification disabled.
- Mark any security finding with real exploit potential as Critical or High, and keep its
  description factual.

## Configuration

- Environment-specific values hard-coded in code.
- Missing separation per environment, or inconsistent property names across profiles.
- Secrets in committed config instead of environment variables or a secret manager.
- Config that is duplicated across modules and drifts.

## Documentation

- A README with setup, run, test and deploy steps. Check whether those steps still match
  the build files.
- API docs (OpenAPI / Swagger, typedoc, etc.) present and generated, not stale.
- Architecture docs or ADRs for the major decisions.

## References

- Fowler, The Practical Test Pyramid: https://martinfowler.com/articles/practical-test-pyramid.html
- Feathers / characterization testing: https://en.wikipedia.org/wiki/Characterization_test
- Spring Boot, Testing: https://docs.spring.io/spring-boot/reference/testing/index.html
- OWASP Top 10: https://owasp.org/www-project-top-ten/
- OWASP Cheat Sheet Series: https://cheatsheetseries.owasp.org/
- OWASP Secrets Management Cheat Sheet: https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html
- OWASP SQL Injection Prevention: https://cheatsheetseries.owasp.org/cheatsheets/SQL_Injection_Prevention_Cheat_Sheet.html
- The Twelve-Factor App, Config: https://12factor.net/config
- Spring Boot, Externalized Configuration: https://docs.spring.io/spring-boot/reference/features/external-config.html
- OpenAPI Specification: https://spec.openapis.org/oas/latest.html
