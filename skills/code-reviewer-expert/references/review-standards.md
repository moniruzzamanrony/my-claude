# Review Standards

What to look at, and how to decide whether it is worth a comment.

## Source order

1. The repo's documented rules (`AGENTS.md`, `CLAUDE.md`, `CONTRIBUTING.md`, `CODING_STANDARDS.md`, lint configs, ADRs). **These always win.** If the repo endorses something a general rule would flag, don't flag it.
2. Established patterns in the surrounding code (how sibling modules do the same thing).
3. General engineering practice and the smell baseline below.

Skip anything tooling already enforces (formatter, linter, type checker, CI checks).

## Axis 1: Is it built right?

**Correctness**
- Does each branch do what the name, comment, docs and PR description promise? Trace one promise (API shape, status code, state transition, error message, flag) end to end.
- Null/empty/missing input, boundary values, wrong order, duplicate requests, retries, time zones, overflow, encoding.
- Error paths: is state left consistent after a failure halfway through? Can the operation be retried, or is the entity stuck?
- Async: trace past the await/callback. What fires or renders at the end of the chain?

**Security**
- Untrusted input reaching SQL, templates/HTML, shell, file paths, redirects, URL fetches (SSRF), deserialization.
- AuthN/AuthZ: does the endpoint check that the caller owns the resource, not just that they are logged in? Is a check repeated after a re-fetch (TOCTOU)?
- Secrets in logs, errors, responses, client bundles or committed config. Over-broad scopes or permissions.
- "The UI doesn't expose it" is not a security boundary.

**Performance and data**
- Queries in loops (N+1), missing indexes for new WHERE/ORDER BY, unbounded result sets, missing pagination.
- Migrations: locks on large tables, non-backward-compatible schema changes during rolling deploys, missing data backfill, irreversible down-migrations.
- Transactions: boundaries, isolation, side effects (emails, events) fired before commit.
- Resource lifecycle: acquire/release on all paths, caches without eviction, leaks.
- Calculate rather than guess: a cold path that runs once per deploy isn't worth optimizing.

**Concurrency**
- Shared mutable state, check-then-act races, lock ordering, unawaited promises, shutdown order. Name the specific interleaving; "might race" isn't a finding.

**Design and maintainability**
- Fits the existing architecture and dependency direction (controller → service → repository, etc.).
- New abstractions that the existing codebase already has, or that serve no current need.
- A new file/helper/type that duplicates an existing one: search and show where it already lives.
- Names, comments and error messages that say something different from what the code does.

**Tests**
- Would the test fail if the feature were deleted? If not, it proves nothing.
- Risky branches and error paths without tests. Tests that assert on mocks or call counts rather than outcomes.
- Test at the right layer (unit vs integration), realistic data, no timing-dependent assertions.

**Compatibility**
- Public API/DTO/event/schema changes: removed or renamed fields, changed types, changed defaults, changed status codes. Are clients, mobile apps, consumers or stored data affected?
- Config/env var changes documented and defaulted.

## Axis 2: Is it the right thing?

Against the issue/spec/PR description:

- Requirements missing or only partly implemented.
- Behavior that wasn't asked for (scope creep). Mention it, but don't block on it unless it adds risk.
- Requirements that look implemented but behave wrongly.

Quote the spec line for each such finding. With no spec, say "no spec available" rather than inventing requirements.

## Smell baseline (judgement calls, never hard violations)

Use only when the smell causes a real cost in this change, and phrase it as "possibly". The repo's conventions override these.

| Smell | What it is | Fix |
|---|---|---|
| Mysterious Name | Name doesn't reveal what it does or holds | Rename |
| Duplicated Code | Same logic shape in more than one place | Extract, call from both |
| Feature Envy | Method uses another object's data more than its own | Move it to that data |
| Data Clumps | Same fields/params always travel together | Bundle into a type |
| Primitive Obsession | String/number standing in for a domain concept | Small dedicated type |
| Repeated Switches | Same switch/if-cascade on the same type in several places | Polymorphism or a shared map |
| Shotgun Surgery | One logical change needs scattered edits | Gather what changes together |
| Divergent Change | One module edited for unrelated reasons | Split by reason to change |
| Speculative Generality | Hooks/params/abstractions for needs nobody has | Inline until needed |
| Message Chains | Long `a.b().c().d()` navigation | Hide behind one method |
| Middle Man | Class/function that only delegates | Call the target directly |
| Refused Bequest | Subclass ignores most of what it inherits | Composition |

## Calibrating the threshold

Ask: **does merging without this change cause a real problem?**

- Bug, security issue, data risk, broken contract, or a clear breach of a documented team rule → comment.
- Real maintainability cost → comment, marked non-blocking if it is.
- Preference or an equally good alternative → leave it out.
- Bigger refactor beyond this change → suggest as a follow-up, explicitly not blocking.
- Pre-existing issue → only in scope if the new code depends on it, worsens it, or describes it wrongly.

## Severity

Rate the consequence (what a user, operator or future developer experiences), not the mechanism ("unused variable", "setState after unmount").

- **Critical**: exploitable security hole, data loss or corruption, outage of a core path.
- **High**: main functional path broken, contract broken for clients, likely production incident.
- **Medium**: edge-case correctness, performance at realistic scale, missing error handling with user-visible effect.
- **Low**: minor but meaningful maintainability (misleading name, duplicated logic, missing test on a risky branch).
