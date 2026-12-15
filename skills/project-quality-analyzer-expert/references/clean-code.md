# Clean Code, Complexity, Error Handling, Performance

## Readability and complexity

- Long functions and deep nesting. Report concrete numbers (lines, nesting depth, branch
  count), not only "too long".
- Long parameter lists, boolean flag parameters, and primitive obsession for domain concepts.
- Magic numbers and strings that carry business meaning.
- Commented-out code, dead code, unused private members and unreachable branches.
- Misleading comments that contradict the code.

## Duplication

- Copy-pasted blocks. Find them with targeted `grep` on distinctive lines, or a duplicate
  detector the project already has (e.g. PMD CPD, jscpd). Show **both** locations.
- Do not demand DRY for code that only looks alike but changes for different reasons.
  Coincidental duplication is fine (see "Rule of Three").

## Error handling and logging

- Swallowed exceptions (`catch {}`, `except: pass`), catch-all handlers that hide bugs,
  exceptions used for control flow.
- Inconsistent error responses across APIs; no centralized handler where the framework
  offers one (e.g. Spring `@ControllerAdvice`, Express error middleware).
- Logging: wrong levels, string concatenation in hot paths, missing context, and **logged
  secrets or PII**.
- Validation scattered or missing at trust boundaries.

## Performance (obvious issues only)

- N+1 queries (a query inside a loop; lazy-loading inside an iteration).
- Unbounded queries or result sets with no pagination.
- Blocking I/O on request threads or event loops where the framework is async.
- Repeated expensive computation that could be hoisted out or cached.
- Report as **Potential issue** unless you can show the hot path or the data volume.

## References

- Fowler, Code Smell: https://martinfowler.com/bliki/CodeSmell.html
- Refactoring catalog: https://refactoring.com/catalog/
- Refactoring.Guru, code smells: https://refactoring.guru/refactoring/smells
- Rule of Three: https://en.wikipedia.org/wiki/Rule_of_three_(computer_programming)
- Cyclomatic complexity: https://en.wikipedia.org/wiki/Cyclomatic_complexity
- OWASP Logging Cheat Sheet: https://cheatsheetseries.owasp.org/cheatsheets/Logging_Cheat_Sheet.html
- OWASP Error Handling Cheat Sheet: https://cheatsheetseries.owasp.org/cheatsheets/Error_Handling_Cheat_Sheet.html
- Spring Boot, error handling: https://docs.spring.io/spring-boot/reference/web/servlet.html#web.servlet.spring-mvc.error-handling
- Hibernate ORM user guide (fetching): https://docs.jboss.org/hibernate/orm/current/userguide/html_single/Hibernate_User_Guide.html#fetching
