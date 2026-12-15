# Reporting Format

## Finding ID prefixes

| Prefix | Category |
|---|---|
| ARCH | Architecture |
| PKG | Packaging |
| NAME | Naming |
| SOLID | SOLID |
| CLEAN | Clean code / complexity / duplication |
| PAT | Design patterns |
| DEP | Dependencies |
| TEST | Testing |
| ERR | Error handling / logging / validation |
| SEC | Security |
| PERF | Performance |
| DOC | Documentation |
| CFG | Configuration |

IDs are numbered `PREFIX-001`, `PREFIX-002`, … and **stay stable across re-analyses**.

## Status values

- Analysis: `Confirmed issue` | `Potential issue` | `Improvement opportunity`
- Lifecycle (in the summary tables): `Open` | `In progress` | `Resolved` | `Partially resolved` | `Deferred` | `Rejected`

## Finding template

````markdown
### ARCH-001: Business logic in controller

| Severity | Category | Status | Effort | Regression risk |
|---|---|---|---|---|
| High | Architecture | Confirmed issue | Medium | Medium |

**Location**
- File: `src/main/java/com/example/order/OrderController.java`
- Lines: 45–78
- Class / method: `OrderController#createOrder`

**Evidence**
What is actually in the code. A short excerpt (≤15 lines) when it helps, with no secrets.

**Problem**
The technical issue.

**Why it matters**
Concrete impact on maintainability, testability, reliability or scalability.

**Best-practice references**
- [Title](https://real.url) (one line on how it supports this recommendation)

**Recommendation**
The proposed change, sized to the problem.

**Before / After** (when useful)
```java
// before
// after
```

**Expected benefits**
- …

**Lifecycle:** Open
````

## Rules

- Paths are repository-relative. Line numbers come from the analyzed commit (record the
  SHA in the README).
- Quote at most ~15 lines of code per finding. Never quote secrets.
- One finding is one problem. If the same pattern repeats in many places, write one finding
  with an "Occurrences" list rather than N near-identical findings.
- Contextual recommendations say so explicitly ("Contextual: worthwhile only if …").
- Categories with no findings still get a section: "Reviewed: <what was checked>. No issues found."
- Use relative Markdown links between report files.
