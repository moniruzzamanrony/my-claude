# Design Patterns and Over-Engineering

Evaluate patterns in **both directions**.

## Misapplied or unnecessary (over-engineering)

- An interface with exactly one implementation, no test double and no plugin point
  (`FooService` + `FooServiceImpl`). Context: some frameworks and teams use this by
  convention. If the convention is consistent, report it at most as Low, or not at all.
- Factories or builders for objects with trivial construction.
- Abstract base classes with a single subclass.
- Hand-rolled singletons in a DI-managed application.
- Pass-through layers that add no logic (a controller → service → manager → repository
  chain where the middle layers only delegate).
- Generic "framework inside the app" code (custom event buses, rule engines) with
  one use case.

## Missing where a concrete need exists

- Repeated type-code conditionals → Strategy or polymorphism.
- Complex object construction repeated in many places → Builder or factory.
- Cross-cutting concerns copy-pasted (auth checks, timing, retries) → the framework's
  interceptor, AOP or middleware.
- Tight coupling to an external API across many classes → an adapter / gateway at the boundary.

Recommend a pattern only with the concrete current problem it solves (YAGNI). Prefer the
framework's built-in mechanism over hand-rolling a pattern.

## References

- Refactoring.Guru, design patterns: https://refactoring.guru/design-patterns
- Fowler, YAGNI: https://martinfowler.com/bliki/Yagni.html
- Fowler, Gateway: https://martinfowler.com/articles/gateway-pattern.html
- Fowler, Catalog of Patterns of Enterprise Application Architecture: https://martinfowler.com/eaaCatalog/
- Spring Framework, AOP: https://docs.spring.io/spring-framework/reference/core/aop.html
