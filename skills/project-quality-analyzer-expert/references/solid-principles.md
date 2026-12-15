# SOLID Principles: how to detect violations with evidence

SOLID is a set of heuristics, not laws. Report a violation only when it causes a concrete
cost: hard-to-test code, change amplification, fragile substitution, or forced
dependencies. Small scripts and simple CRUD code often do not need SOLID-driven structure.

| Principle | Evidence to look for | Not a violation when |
|---|---|---|
| **SRP**: one reason to change | A class or function mixing HTTP, validation, business rules, persistence and notifications; very long classes with unrelated method groups; constructors with many unrelated collaborators | A cohesive class is large because the domain concept is large |
| **OCP**: extend without modifying | `switch` / `if-else` chains on type codes repeated in several places, each edited whenever a new variant is added | A single switch in one place that rarely changes |
| **LSP**: subtypes substitutable | Overrides that throw `UnsupportedOperationException`, strengthen preconditions, or return incompatible results; `instanceof` checks on the subtype by callers | — |
| **ISP**: small client-specific interfaces | Implementations with empty or throwing methods; clients depending on a fat interface and using one method | The interface is small and every implementer needs all of it |
| **DIP**: depend on abstractions at boundaries | Business logic instantiating infrastructure directly (`new HttpClient()`, static DB access) so it cannot be tested in isolation | Depending on a stable concrete type (e.g. a value object) or on framework-injected beans |

For each finding, state *which* change or test becomes hard because of the violation.

## References

- SOLID overview: https://en.wikipedia.org/wiki/SOLID
- Robert C. Martin, "The Single Responsibility Principle": https://blog.cleancoder.com/uncle-bob/2014/05/08/SingleReponsibilityPrinciple.html
- Robert C. Martin, "The Open Closed Principle": https://blog.cleancoder.com/uncle-bob/2014/05/12/TheOpenClosedPrinciple.html
- Liskov substitution principle: https://en.wikipedia.org/wiki/Liskov_substitution_principle
- Fowler, Inversion of Control containers and Dependency Injection: https://martinfowler.com/articles/injection.html
- Refactoring catalog (Replace Conditional with Polymorphism, Extract Class…): https://refactoring.com/catalog/
