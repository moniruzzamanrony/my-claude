# Project Quality Report: {{PROJECT_NAME}}

| | |
|---|---|
| Analysis date | {{YYYY-MM-DD}} |
| Commit analyzed | `{{SHA}}` on `{{BRANCH}}` (working tree: {{clean / N uncommitted files}}) |
| Language(s) | {{e.g. Java 21, TypeScript 5.x}} |
| Framework(s) | {{e.g. Spring Boot 3.x, Angular 18}} |
| Build system | {{Maven / Gradle / npm / …}} |
| Scope | {{Full audit / Focused: categories…}} |

## Overall architecture assessment

{{2–4 sentences: the verified architecture style, how well the boundaries hold, and the
biggest structural risk.}}

## Executive summary

{{5–8 bullet points a tech lead can act on.}}

## Findings overview

**Total findings:** {{N}}

| Severity | Count |
|---|---|
| Critical | {{n}} |
| High | {{n}} |
| Medium | {{n}} |
| Low | {{n}} |

| Status | Count |
|---|---|
| Confirmed issue | {{n}} |
| Potential issue | {{n}} |
| Improvement opportunity | {{n}} |

### All findings

| ID | Category | Finding | Severity | Status | Lifecycle | Report |
|---|---|---|---|---|---|---|
| {{ARCH-001}} | {{Architecture}} | {{title}} | {{High}} | {{Confirmed issue}} | Open | [02](02-architecture-analysis.md#arch-001) |

## Highest-priority improvements

1. **{{ID}}**: {{one line}}
2. …

## Reports

1. [Project overview](01-project-overview.md)
2. [Architecture analysis](02-architecture-analysis.md)
3. [Package structure](03-package-structure.md)
4. [Naming conventions](04-naming-conventions.md)
5. [Clean code and SOLID](05-clean-code-and-solid.md)
6. [Design patterns](06-design-patterns.md)
7. [Dependency analysis](07-dependency-analysis.md)
8. [Testing and security](08-testing-and-security.md)
9. [Improvement recommendations](09-improvement-recommendations.md)
10. [Refactoring roadmap](10-refactoring-roadmap.md)

## Analysis limitations

- {{e.g. Tests not executed because they require a running database.}}
- {{e.g. Runtime performance not measured; PERF findings are static.}}
- {{e.g. Generated code under target/ and vendor/ excluded.}}

## Change history

| Date | Commit | Mode | Notes |
|---|---|---|---|
| {{YYYY-MM-DD}} | `{{SHA}}` | Analysis | Initial report |
