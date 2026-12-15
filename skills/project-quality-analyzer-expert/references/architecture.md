# Architecture, Packaging and Dependencies

## What to verify (not assume)

- **Real layering.** Trace imports. A `service` package that imports web/HTTP types, or an
  entity that calls a repository, is a boundary leak, whatever the folders are named.
- **Module boundaries.** Can a feature be understood and changed mostly inside one
  module or package? Count how many packages a typical change touches.
- **Dependency direction.** Domain or business code should not depend on delivery
  mechanisms (web, CLI, messaging) or infrastructure details, unless the project
  deliberately chose a simpler layered style. Judge that against its size.
- **Cycles.** Package or module cycles (A → B → A). Detect them from imports, or with the
  build tool where available (e.g. `madge --circular` for JS/TS if already installed,
  `go vet`, the module system, or ArchUnit tests already in the repo).
- **God modules.** `common`, `util`, `shared` or `core` packages that every package
  depends on and that keep growing unrelated helpers.
- **Integration boundaries.** External API clients, DB access and messaging isolated
  behind a clear seam, not scattered through business logic.

## Packaging styles

| Style | Fits when | Smells |
|---|---|---|
| Layer-based (`controller/ service/ repository/`) | Small apps, a single domain | Features spread across every layer, huge flat packages, everything `public` |
| Feature/domain-based (`order/ customer/ shared/`) | Several domains, growing teams | Cross-feature reach-ins, a duplicated "shared" dumping ground |
| Hybrid (feature first, layer inside) | Medium and large apps | Inconsistent application across modules |

Recommend a change only when you can show the concrete cost of the current style:
cross-package coupling, change amplification, or unclear ownership. A small layered
project that works well is **not** a finding.

## Package-level checks

- Packages that are too large (rule of thumb: dozens of unrelated types). Report counts.
- Packages with unrelated responsibilities (low cohesion).
- Needless nesting (`com.x.app.module.impl.impl`).
- Inconsistent structure between sibling modules.
- Visibility: in Java and Kotlin, everything `public` when package-private would enforce
  boundaries.

## Dependency checks

- Unused declared dependencies; used-but-undeclared (transitive reliance).
- Several libraries doing the same job (two HTTP clients, two JSON libraries, two date libraries).
- Versions pinned inconsistently across modules; no BOM / version catalog in multi-module builds.
- Known-vulnerable or end-of-life versions. Only claim this with a verifiable source
  (an advisory URL, or output from the ecosystem's audit tool run read-only).

## References (verify relevance; prefer the project's framework version)

- Fowler, Presentation–Domain–Data Layering: https://martinfowler.com/bliki/PresentationDomainDataLayering.html
- Spring Boot, Structuring Your Code: https://docs.spring.io/spring-boot/reference/using/structuring-your-code.html
- Spring Modulith (module boundaries in Spring apps): https://docs.spring.io/spring-modulith/reference/
- ArchUnit (enforce architecture rules in tests): https://www.archunit.org/
- C4 model (documenting architecture): https://c4model.com/
- Architecture Decision Records: https://adr.github.io/
- Angular style guide (folder structure): https://angular.dev/style-guide
- Go, organizing a module: https://go.dev/doc/modules/layout
- Python packaging guide: https://packaging.python.org/en/latest/
- Fowler, Bounded Context: https://martinfowler.com/bliki/BoundedContext.html
