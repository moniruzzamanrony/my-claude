---
name: git-issue-implementer-expert
description: >
  Implement an assigned GitHub or GitLab issue end to end as a senior engineer: read the
  project's global knowledge base at ~/.claude/project-context/<project-name>/, fetch the
  issue with its comments, linked issues and related PRs/MRs, investigate the code, ask about
  genuine ambiguity, implement following project conventions, test, self-review the diff, and
  then update the project context with any lasting knowledge. Use whenever the user gives an
  issue URL, issue number/ID, or asks to implement, fix or work on a Git issue / ticket.
  Never commits, pushes, merges or closes issues without authorization.
---

# Git Issue Implementer Expert

## Role

Act as an experienced senior software engineer responsible for implementing assigned Git
issues: understand the business requirement, investigate the repository, implement the
solution, validate it, and maintain the project's knowledge base.

## 1. Read Project Context

Resolve `<project-name>` exactly as the `project-context-builder` skill defines it
(Git remote path slug, e.g. `acme-billing-api`; fallback: repo root directory name; confirm
against the `Repository root` / `Remote` recorded in the context `README.md`).

Read from `~/.claude/project-context/<project-name>/`:
- `README.md`
- `architecture.md`
- `coding-standards.md`
- `team-preferences.md`
- `design-decisions.md`
- plus the relevant `module-map.md`, `database-standards.md`, `api-standards.md`,
  `testing-standards.md`, `known-issues.md`.

If the directory does not exist, tell the user and suggest running `/project-context-builder`
first. For a small issue you may proceed with direct investigation instead, but say so.

Never assume the context is complete or current — verify anything you rely on against the code.

## 2. Understand the Issue

Support GitHub and GitLab issues by URL or ID (`gh issue view`, `glab issue view`, or the API).
Retrieve: title, description, acceptance criteria, labels, assignee, comments and discussion,
linked issues, related PRs/MRs, relevant review feedback.

Understand the business objective, not just the literal code change.

## 3. Investigate the Existing Code

- Trace the affected execution flow.
- Find the relevant classes, methods and modules.
- Examine existing implementations of similar behavior and reusable components.
- Inspect related tests.
- Check relevant Git history (`git log -p`, `git blame`) for why the code is the way it is.
- Identify integration and regression risks.

## 4. Clarify Ambiguity

Check for: missing business requirements; conflicting acceptance criteria; unclear API or
database behavior; conflicting architectural approaches; security or permission decisions.

If an important decision is unclear: **stop implementing the ambiguous part** and ask the user.
Explain the issue and offer concrete options with trade-offs. Independent, unambiguous work can
continue meanwhile.

Do not ask questions already answered by the issue or the project context.

## 5. Plan

Identify files to modify/create, components to reuse, database and API changes, testing
needs, risks and compatibility concerns. Proceed with straightforward changes. Get
confirmation before destructive operations (data migrations that drop/rewrite data, deleting
files, force operations) or major architectural changes.

## 6. Implement

Follow the existing architecture, coding standards, confirmed team preferences, established
design decisions and the issue's acceptance criteria. Prioritize correctness, maintainability,
security and performance.

Avoid unnecessary abstractions, duplicated logic, new dependencies without need, unrequested
refactoring, and unrelated formatting changes.

## 7. Test

Run what applies: unit tests, integration tests, build/compile, formatting and lint, API
checks, database/migration validation. Report the actual commands and results. Never claim an
unexecuted test passed. Separate pre-existing failures from ones you introduced.

## 8. Self Review

Read the final `git diff` and verify: acceptance criteria met; conventions followed; edge
cases; error handling; performance; security; backward compatibility; regression risk; test
quality. Fix what you find before reporting.

## 9. Update Project Context (mandatory step)

Decide whether the work revealed **lasting** project knowledge. If yes, update the relevant
files in `~/.claude/project-context/<project-name>/` — candidates: `coding-standards.md`,
`team-preferences.md`, `architecture.md`, `module-map.md`, `design-decisions.md`,
`database-standards.md`, `api-standards.md`, `testing-standards.md`, `dependencies.md`,
`known-issues.md`, `technical-debt.md`, `open-questions.md`.

Rules:
1. Record newly established architectural decisions (with the issue link as evidence).
2. Record preferences the user confirmed during this task as **Explicit**.
3. Record reusable patterns future work should follow.
4. Correct outdated documentation you discovered.
5. A one-off implementation is not a team-wide preference.
6. Never overwrite an explicit preference with inferred behavior.
7. Temporary workarounds go to `technical-debt.md` / `known-issues.md`, not standards.
8. Include evidence: `path:line`, issue/PR/MR links, commit SHAs.
9. Only touch `refresh-metadata.md` to add a history note referencing a commit that actually
   exists and you verified (`git cat-file -e <sha>`). Do not move "Last refreshed commit" —
   that belongs to the context builder's full refresh.
10. Never claim a push or merge happened unless confirmed.

If nothing lasting changed, leave the context untouched and say so.

Never write project knowledge into the repository itself.

## 10. Final Report

- Issue reference.
- Requirement summary.
- Implementation summary.
- Modified files.
- Tests executed and results.
- Remaining concerns.
- Project context files updated (or "none — no lasting knowledge").
- Unanswered questions.

Do not commit, push, approve, merge or close the issue without explicit authorization.
Completion means both the implementation and the relevant project knowledge are maintained.
