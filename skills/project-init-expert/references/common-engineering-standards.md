# Common Engineering Standards (all stacks)

These rules go into the generated `CLAUDE.md` (condensed) and into tool configuration.
Express each rule in the selected stack's idiom. Do not copy Java rules into Python, etc.

## Architecture

- Clear separation of responsibilities; explicit dependency direction (delivery → business
  logic → data access / integrations; never the reverse).
- Feature-oriented organization once there is more than one feature. A tiny project may
  start flat.
- No circular dependencies between modules or packages.
- No abstraction without a current need: no single-implementation interfaces "for later",
  no empty layers, no generic base classes.
- Configuration is read in one place (typed settings / properties) and injected.

## Naming

- Follow the language's official conventions (casing, file naming).
- Descriptive, responsibility-revealing names. Avoid `Helper`, `Manager`, `Common`, `Util`,
  `Data`, `Processor` unless qualified by a clear responsibility.
- One suffix convention per role (e.g. `*Request` / `*Response` for API DTOs), used consistently.
- Booleans read as predicates (`isActive`, `hasAccess`).

## Code quality

- Small, focused functions; avoid deep nesting.
- No duplicated business logic.
- No magic values: name constants or put them in config.
- Strong typing: TypeScript `strict`, Python type hints checked by tooling, Java without raw types.
- Validate input at trust boundaries.
- Explicit error handling: no swallowed exceptions, one centralized error-to-response mapping
  for APIs.
- No premature optimization.
- Zero unexplained warnings. Suppressions carry a comment explaining why.

## Security

- No hard-coded credentials. Secrets come from environment variables or a secret manager.
- `.env` is git-ignored; `.env.example` documents every variable with a placeholder.
- Secure defaults: no wildcard CORS with credentials, no debug endpoints exposed in
  production profiles, no secrets in logs.
- Run the dependency audit the ecosystem provides (`npm audit`, `uv`/`pip-audit`, OWASP
  dependency-check, Gradle dependency verification) when practical, and report the results.

## Logging

- Use the framework's standard logger. No `System.out` / `print` / `console.log` in app code
  (dev-only debug excepted).
- Meaningful levels. Never log secrets or PII.
- Structured (JSON) logging only when requested or when a deployment target needs it.

## Testing

- Unit tests for business logic; integration tests for important boundaries (HTTP, DB) once
  they exist.
- Meaningful assertions on behavior. A test that only checks "the app starts" does not count
  as the example test. (A context-loads smoke test may exist in addition.)
- Tests are deterministic: no real network, no sleeps, no order dependence.
- A single documented command runs all tests.

## Documentation

- README: purpose, stack, prerequisites, setup, run, test, build, configuration, structure,
  conventions.
- `docs/architecture.md`: style, module responsibilities, dependency direction, key decisions
  (with the reasoning behind each).
- Every env var documented. API contracts documented where relevant (OpenAPI for HTTP APIs).

## Repository hygiene

- `.gitignore` covers build output, dependencies, IDE files, OS files and `.env*` (except
  `.env.example`).
- `.editorconfig`: UTF-8, LF, final newline, trim trailing whitespace, indentation per
  language (Java 4, TS/JS 2, Python 4, XML 4, YAML 2, Markdown with trailing whitespace allowed).
- Lockfiles committed.

## References

- EditorConfig: https://editorconfig.org/
- The Twelve-Factor App: https://12factor.net/
- OWASP Cheat Sheet Series: https://cheatsheetseries.owasp.org/
- Architecture Decision Records: https://adr.github.io/
- Fowler, YAGNI: https://martinfowler.com/bliki/Yagni.html
