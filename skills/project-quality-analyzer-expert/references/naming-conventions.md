# Naming Conventions

## Principles

1. **The project's own consistent convention wins** over an external guide, unless it
   harms clarity. Inconsistency *within* the project is the main finding to look for.
2. Names describe responsibility and behavior, not implementation trivia.
3. Never propose renaming public API, wire formats, DB tables/columns or config keys
   without flagging the compatibility and migration cost (Regression risk: High).

## What to check

| Element | Look for |
|---|---|
| Classes / types | Vague nouns (`Manager`, `Helper`, `Util`, `Data`, `Processor`, `Handler` with no qualifier); names that no longer match the responsibility |
| Methods / functions | Vague verbs (`process`, `handle`, `doIt`, `execute` without context); getters with side effects; boolean methods not phrased as predicates (`isX`, `hasX`, `canX`) |
| Variables | Single letters outside tiny scopes, `obj`, `tmp`, `data`, `list2`, misleading plurality |
| Interfaces | `I` prefix or `Impl` suffix used inconsistently with the ecosystem; a single `FooImpl` for a `Foo` that has no second implementation (see design-patterns.md) |
| DTOs / entities | Mixed suffixes (`Dto`, `DTO`, `Request`, `Model`, `VO`) for the same role; entities exposed directly as API payloads |
| Constants / enums | Casing per language; magic values that deserve a name |
| Packages / modules | Casing per language; generic names (`common`, `misc`, `stuff`) |
| DB tables / columns | Mixed singular and plural, mixed casing, cryptic abbreviations |
| API endpoints | Verbs in resource paths, mixed plural and singular, inconsistent casing, unclear nesting |

## Output format

| Existing | Proposed | Location | Reason |
|---|---|---|---|
| `DataManager` | `OrderRepository` | `src/.../DataManager.java:12` | Only persists orders; name hides the responsibility |

## Language references

- Java (Oracle naming conventions): https://www.oracle.com/java/technologies/javase/codeconventions-namingconventions.html
- Google Java Style Guide: https://google.github.io/styleguide/javaguide.html
- Kotlin coding conventions: https://kotlinlang.org/docs/coding-conventions.html
- Python PEP 8: https://peps.python.org/pep-0008/
- Go, Effective Go (names): https://go.dev/doc/effective_go#names
- Go code review comments: https://go.dev/wiki/CodeReviewComments
- TypeScript / JavaScript (Google TS style guide): https://google.github.io/styleguide/tsguide.html
- C# / .NET naming guidelines: https://learn.microsoft.com/en-us/dotnet/standard/design-guidelines/naming-guidelines
- Rust API guidelines (naming): https://rust-lang.github.io/api-guidelines/naming.html
- Angular style guide: https://angular.dev/style-guide
- REST resource naming (Microsoft REST API Guidelines): https://github.com/microsoft/api-guidelines
- Google AIP-122 resource names: https://google.aip.dev/122
- Fowler, Two Hard Things (naming): https://martinfowler.com/bliki/TwoHardThings.html
