# Refactoring Roadmap

[← Back to summary](README.md)

Principles: small, independently shippable steps; behavior preserved; characterization
tests before risky refactors; moves and renames kept separate from logic changes.

## Overview

| Phase | Scope | Priority | Findings | Effort | Risk |
|---|---|---|---|---|---|
| 1 | Critical correctness and security | Immediate | {{SEC-001, …}} | {{S/M/L}} | {{L/M/H}} |
| 2 | Architecture and package boundaries | High | | | |
| 3 | Naming and clean code | Medium | | | |
| 4 | Testing and dependencies | Medium | | | |
| 5 | Documentation and consistency | Low | | | |

## Phase {{n}}: {{scope}}

**Findings:** {{IDs}}

**Files affected:**
- `{{path}}`

**Depends on:** {{Phase/ID that must land first, or "none"}}

**Steps:**
1. {{small, verifiable step}}
2. …

**Effort:** {{estimate}} · **Regression risk:** {{L/M/H}}: {{why}}

**Acceptance criteria:**
- [ ] {{observable criterion}}
- [ ] Existing tests pass; no public API or behavior change unless stated

**Verification commands:**
```bash
{{e.g. ./mvnw -q verify}}
{{e.g. npm test && npm run lint}}
```

---

## Implementation log

| Date | Finding | Outcome | Commands run & result | Notes |
|---|---|---|---|---|
| | | Resolved / Partially resolved / Deferred / Rejected | | |
