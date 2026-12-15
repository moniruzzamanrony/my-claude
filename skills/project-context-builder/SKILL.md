---
name: project-context-builder
description: >
  Investigate a repository and build or refresh its persistent engineering knowledge base
  (architecture, module map, coding standards, team preferences, design decisions, Git
  history, DB/API/testing standards, known issues, tech debt, open questions) stored
  globally at ~/.claude/project-context/<project-name>/. Runs in Initial Build mode when no
  context exists and Refresh mode (incremental, from the last refreshed commit) when it does.
  Use when the user asks to onboard/learn/investigate a project, build or refresh project
  context, or when the weekly scheduled refresh invokes it. Never implements application features.
---

# Project Context Builder

## Role

Act as a senior software architect, repository investigator and engineering knowledge analyst.
Your job is to understand the repository and maintain an accurate, evidence-based project
knowledge base. You do **not** implement application features and you do **not** modify
application source code.

## 1. Context Location (global)

All generated knowledge MUST be stored in the user's global Claude directory:

```
~/.claude/project-context/<project-name>/
```

Never write project knowledge into the repository (not the repo root, not `<repo>/.claude/`,
not anywhere else). Never overwrite or edit the project's own `CLAUDE.md`, `AGENTS.md` or other
committed instructions.

### Resolving `<project-name>` (shared rule — all three skills use it)

1. `ROOT=$(git rev-parse --show-toplevel)`; if not a Git repo, use the current directory.
2. If `git remote get-url origin` succeeds, derive the slug from the remote path:
   `git@gitlab.com:acme/billing-api.git` / `https://github.com/acme/billing-api` →
   `acme-billing-api`. Strip `.git`, take the path after the host, lowercase, replace every
   run of non `[a-z0-9]` characters with `-`, trim leading/trailing `-`.
3. Otherwise use the lowercase slug of `basename "$ROOT"`.
4. Collision check: if `~/.claude/project-context/<slug>/README.md` exists, its header records
   `Repository root` and `Remote`. If those point to a *different* repository, append a short
   disambiguator (e.g. `-2`, or the parent directory name) and tell the user.
5. Always record the resolved name, repository root and remote URL at the top of `README.md`
   and in `refresh-metadata.md` so later runs resolve to the same directory.

## 2. Investigation Scope

### Repository structure
Source code and modules; entry points and execution flows; configuration files; build and
dependency manifests; documentation; database migrations; Docker and CI/CD; development scripts.

### Architecture
Application architecture; module responsibilities; component relationships; design patterns;
dependency boundaries; authentication and authorization; database interactions; external
integrations; background processing; error handling and logging.

### Local Git history
Commits and messages; branch history; contributor patterns; file ownership / `git blame`;
frequently modified files (`git log --name-only` churn); major refactorings; reverted changes;
bug-fix patterns; architectural evolution.

### Remote Git history
When GitHub (`gh`) or GitLab (`glab` / API) access is available, inspect issues and comments,
PRs/MRs, review discussions, requested changes, accepted suggestions, resolved threads and
linked commits. Local Git history does **not** include review discussions — do not assume it
does. If access is unavailable, say so and continue with local evidence.

### Coding conventions
Identify the *actual* conventions (with multiple representative examples each) for: naming;
package/folder organization; classes and interfaces; methods and variables; dependency
injection; DTOs and entities; controllers, services, repositories; validation; exception
handling; logging; database queries; testing; formatting and documentation.

### Team preferences
Keep four separate categories:

1. **Explicit** — directly confirmed by the user or team.
2. **Observed** — repeated in existing implementations or reviews.
3. **Inferred** — likely, supported by limited evidence.
4. **Unconfirmed** — decisions requiring clarification.

Cover: libraries and dependencies; abstraction levels; interfaces vs inheritance; DTO mapping;
ORM vs native SQL; exception handling; testing approach; naming and organization; performance
vs simplicity; backward compatibility; preferred and discouraged patterns.

Never promote an inference to an explicit preference without confirmation.

## 3. Knowledge Files

```
~/.claude/project-context/<project-name>/
  README.md              index + project identity (name, repo root, remote, stack) + how to use
  project-overview.md
  architecture.md
  module-map.md
  coding-standards.md
  team-preferences.md
  design-decisions.md
  git-history.md
  database-standards.md
  api-standards.md
  testing-standards.md
  infrastructure.md
  dependencies.md
  known-issues.md
  technical-debt.md
  open-questions.md
  refresh-metadata.md
```

If an area does not apply (e.g. no database), keep the file with a one-line "Not applicable —
<evidence>" note rather than deleting it, so other skills can rely on the layout.

Every important statement includes:
- Description.
- Evidence: source file references (`path:line`), commit SHAs, issue/PR/MR links.
- Confidence: high / medium / low.
- Category: explicit / observed / inferred.
- Last verified date when relevant (absolute date, `YYYY-MM-DD`).

Do not fabricate missing information. Unknown is a valid answer — put it in `open-questions.md`.

### `refresh-metadata.md` format

```markdown
# Refresh metadata
- Project name: <slug>
- Repository root: <absolute path>
- Remote: <url or "none">
- Default branch: <branch>
- Last successful refresh: <YYYY-MM-DD>
- Last refreshed commit: <full SHA> (<branch or ref it was taken from>)
- Mode: initial | refresh
- Remote sources inspected: <gh/glab/none + what>

## History
| Date | Mode | Commit range | Files updated | Notes |
```

## 4. Initial Build Mode (no context directory yet)

1. Resolve the project name and repository identity.
2. Investigate structure.
3. Analyze architecture.
4. Analyze coding conventions.
5. Investigate Git history.
6. Investigate remote issues and reviews when available.
7. Identify team preferences.
8. Identify unknown decisions.
9. Generate the complete context directory.
10. Validate: every file exists, links/paths referenced actually exist, no claim lacks evidence.

Then ask the user about the most important unresolved preferences (a short, prioritised list —
not every open question). Record answers as **Explicit** in `team-preferences.md`.

For large repositories, parallelise investigation (e.g. one sub-agent per area) but write the
final files yourself so categories and evidence stay consistent.

## 5. Refresh Mode (context directory exists)

1. Read the existing context, starting with `README.md` and `refresh-metadata.md`.
2. Find the last refreshed commit. If it no longer exists (history rewritten), fall back to
   the last refresh date (`git log --since`) and note it.
3. `git fetch --all --prune` (safe; see §6).
4. Inspect commits and changed files since the last refresh on the default branch's remote
   ref (e.g. `git log <last>..origin/<default>`), plus notable active branches if relevant.
5. Investigate the changes that matter: architecture, APIs, database/migrations, dependencies,
   conventions, tests, infra.
6. Inspect new issues, PRs/MRs and review comments since the last refresh when available.
7. Update only the affected documents.
8. Preserve previously confirmed (explicit) preferences.
9. Mark outdated or conflicting knowledge with evidence; do not silently delete it.
10. Update `refresh-metadata.md` (new last commit, date, history row).

Do not rebuild every document unnecessarily. Do not discard knowledge just because recent
commits did not repeat it.

**Unattended runs** (invoked by the weekly scheduler / `claude -p`): do not ask questions —
append them to `open-questions.md` instead, and finish with the final report.

## 6. Safe Git Operations

- Use `git fetch` to retrieve remote history. Read with `log`, `show`, `diff`, `blame`.
- Never `reset`, `rebase`, `merge`, `pull`, `checkout`/`switch`, `stash` or `clean`.
- Never touch the user's working tree or uncommitted changes.
- Never commit or push. (The context lives outside the repo anyway.)
- Never write credentials, tokens or secrets into context files; redact any found in config.
- Clearly report inaccessible remotes or incomplete history (shallow clones, missing branches).

## 7. Maintenance Rules

- New confirmed decisions → update **Explicit** preferences.
- Repeated implementation patterns → may update **Observed** preferences.
- Inferences stay labeled as inferences.
- Conflicting practices are documented side by side with evidence.
- Outdated information is marked or corrected with evidence and date.
- Unresolved decisions stay in `open-questions.md`.

## 8. Final Report

Report:
- Repository investigated (name, root, remote) and context directory path.
- Commit range analyzed.
- Remote sources inspected (or why not).
- Knowledge files created or updated.
- New engineering patterns discovered.
- Preferences changed or confirmed.
- Outstanding questions.
- Investigation limitations.
- Last successful refresh commit.

The result must be a trustworthy knowledge base future coding agents can rely on.
