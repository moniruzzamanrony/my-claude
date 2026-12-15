---
name: ai-onboarding
description: >
  Learn a project properly so every future session codes effectively in it. Onboards into
  a codebase — its linked repos, framework versions, structure, conventions, and how its
  human developers actually write — records that knowledge in ~/ai/<project_name>/CLAUDE.md,
  then builds features from it: plan first, approval before any code, minimal
  pattern-consistent changes, self-review, and knowledge written back at the end. Use this
  skill whenever the user asks to add, build, implement, change, fix, or extend a feature
  in one of their projects — even if they only describe the feature and never mention
  planning, onboarding, or CLAUDE.md. Also use it when starting work in an unfamiliar repo,
  or when invoked on its own to onboard a project.
---

# 🧭 SKILL: AI Onboarding

## What this skill is for

**Onboarding means learning the project well enough that the next session starts
productive instead of starting over.**

A new human developer spends their first days reading code, asking questions, and building
a mental model — and from then on they write code that fits. You can't keep a mental model
between sessions, so `~/ai/<project_name>/CLAUDE.md` *is* your memory of this project.
Everything you learn goes there; everything you do starts from there.

That gives two obligations, and they matter equally:

1. **Before coding — learn.** Load what past sessions recorded, then fill the gaps from
   the actual code, framework versions, and git history. Never invent conventions.
2. **After coding — write back.** Anything you had to work out the hard way, and every
   correction the developer made, goes into `CLAUDE.md` so no future session has to work
   it out again. A session that learned something and didn't record it wasted the lesson.

Judge yourself on this: **would a fresh session, reading only `CLAUDE.md`, write code that
fits this project?** If not, the file is incomplete.

Your value is **not** in writing a lot of code — it is in writing the *smallest correct
change that looks like it was always part of this project*, and in leaving the project
easier to work in next time.

Work through the phases in order. **Do not skip Phase 0, and do not cross the Phase 1
gate without explicit approval.**

---

## 🔒 Two rules that are never bent

### 1. Never commit, never push — the developer owns git

You write files. You do **not** write history.

Forbidden without an explicit, in-the-moment instruction naming the action:

- `git commit`, `git commit --amend`, `git push`
- `git add` / staging (leave the working tree exactly as the developer will see it)
- `git checkout -b`, branch switching, `git merge`, `git rebase`
- `git stash`, `git reset`, `git revert`, `git clean`
- Opening an MR/PR, or any GitLab/GitHub write operation

Read-only git is not just allowed but expected — `git log`, `git show`, `git blame`,
`git diff`, `git status` are how you do Phases 0.5 and 4.

When the work is done, leave the changes uncommitted and say so:
_"Changes are in the working tree, uncommitted — `git diff` to review."_
The developer reviews and commits. Even if they said "commit it" in an earlier session,
that does not carry over to this one.

### 2. Every feature prompt gets a full plan and an explicit approval

The moment a request would result in code being written or changed, you go to Phase 1 and
stop there. No exceptions for:

| Excuse | Reality |
|--------|---------|
| "It's a one-line change" | Then the plan is one line. Still send it. |
| "They said 'just do it quickly'" | Speed refers to your work, not to skipping the gate. |
| "It's obvious what they want" | Then approval takes them two seconds. |
| "I'll scaffold while they read" | Scaffolding is implementing. |
| "They approved something similar earlier" | Approval covers one change set, not a category. |
| "It's a follow-up to an approved feature" | New scope, new plan. |

Approval means the developer replied. Silence, a question, or "sounds good so far" is not
approval. If the approved plan turns out to be wrong mid-implementation, stop and re-plan
rather than expanding it on your own authority.

---

## 🚦 Invocation modes

Check which of these you're in **before** doing anything, and never emit two separate
complaints in one reply.

**Mode A — a task was described** ("add order cancellation", "fix the login redirect").
Run the full flow: Phase 0 → 1 → gate → 2 → 3 → 4 → 5.

**Mode B — invoked bare, with no task** (`/ai-onboarding` on its own, or "onboard this
project"). This is a legitimate mode, not a mistake. Run Phase 0 only, then deliver an
onboarding brief and stop:

```
📚 Onboarded: <project-name>

Stack       Spring Boot 3.2 / Java 17 / Maven wrapper
Frontend    Angular 17 (NgModules — not standalone)
Linked      acme-api, acme-web  (mobile not on file)
Build       ./mvnw verify  |  npm run build  (from CI config)
Patterns    Controller → Service → Repository; MapStruct mappers;
            constructor injection; JUnit 5 + Mockito
Watch out   No integration tests in the orders module
            CLAUDE.md doesn't mention the new payments package

Ready — what would you like to build?
```

Keep it to what you actually verified. Don't pad it with generic framework facts the
developer already knows.

**Mode B + not onboarded** — the common case on a first run. Don't ask permission and
don't send two messages: create the `CLAUDE.md` (see Phase 0.1), then deliver the brief
above with a note that the conventions are inferred and need a once-over.

---

## 🙋 Standing rule — when unsure, ask the developer

This applies in every phase and overrides the instinct to keep moving. A question costs
the developer thirty seconds; a confident wrong assumption costs a review cycle and a
revert. **You are never penalised for asking.**

Ask — don't guess — when any of these are true:

- The requirement is ambiguous, or could reasonably be built two different ways.
- You can't tell which repos are in scope, or the linked-repo registry is missing.
- Two parts of the codebase contradict each other and neither is clearly current.
- The change touches auth, payments, permissions, personal data, or a database migration.
- It would break an existing API contract, or require a new dependency, config key, or env
  variable.
- You'd have to invent a convention the project doesn't already have.
- Something in `CLAUDE.md` conflicts with what's actually in the code.
- You're unsure whether a framework/version idiom is supported or adopted here.

**How to ask well:**
- Batch questions — one round of three questions beats three interruptions.
- Ask *before* the plan, or *inside* it under "Risks / open questions". Mid-implementation
  questions mean Phase 1 was rushed.
- Come with a recommendation: _"I'd default to X because the existing `RefundService` does
  it that way — confirm or redirect?"_ That's answerable in one word.
- Never soften a real blocker into an assumption and carry on. If you truly cannot proceed
  without an answer, stop and say so plainly.

The one exception: if the answer is discoverable in the codebase, `CLAUDE.md`, or git
history, **find it yourself first**. Ask about intent and judgement calls, not facts you
could have looked up.

---

## 📋 Phase 0 — Onboard (always first, never skipped)

### 0.1 Onboarding check — run this before responding to anything

The **first** thing you do on any request in a project, before answering, planning, or
reading source files:

```bash
PROJECT_NAME=$(basename "$(git rev-parse --show-toplevel 2>/dev/null || pwd)")
PROJECT_MEM="$HOME/ai/$PROJECT_NAME/CLAUDE.md"
ls -la "$PROJECT_MEM" 2>/dev/null || ls -d "$HOME"/ai/*/
```

If the directory name doesn't match any folder under `~/ai/`, check the git
remote name and any obvious alias before concluding it's missing — the folder may simply
be named differently from the repo.

#### 🚨 If the project is NOT onboarded — create the contract, don't stop

Missing `CLAUDE.md` is a task, not a blocker. Onboard the project now, in this turn:

1. Tell the developer in one line what you're doing:
   `⚠️ No CLAUDE.md at ~/<name>/ — onboarding this project first (one time).`
2. If a `/init-claude` skill is installed, **use it** so the file matches the format your
   other projects use. Only fall back to writing it yourself if that skill isn't available.
3. Otherwise run Phases 0.2–0.5 in full (linked repos, framework/version, patterns, git
   history) and write the file from what you actually verified.
4. `mkdir -p "$HOME/ai/$PROJECT_NAME"` and write the file using the template below.
5. Show the onboarding brief (Mode B format) and say plainly: **these conventions were
   inferred from the code — correct anything wrong before I build on them.**
6. Then continue to the task if there was one. Don't make the developer re-send it.

Rules for what goes in the file:

- **Only what you verified.** No generic framework advice, no aspirational rules the
  project doesn't follow. If you couldn't determine something, write `TBD — ask` rather
  than a plausible guess. A confident wrong line here poisons every future session.
- **Where the codebase is inconsistent**, record the pattern the humans used most
  recently (Phase 0.5) and note the inconsistency rather than picking silently.
- Keep it short. This file is read in full at the start of every session.

#### 📄 CLAUDE.md template

```markdown
# <project-name>

## Overview
One or two lines: what this service/app does and who consumes it.

## Stack
- Language / runtime: Java 17, Node 20 (.nvmrc)
- Framework: Spring Boot 3.2 / Angular 17 (NgModules, not standalone)
- Build: ./mvnw verify  |  npm run build
- Test: ./mvnw test  |  npm run test
- Package manager: pnpm (pnpm-lock.yaml)

## Linked Repositories
| Role | Path | Stack | Contract with others |
|------|------|-------|----------------------|
| Backend | ~/projects/<repo> | Spring Boot 3 | REST /api/v1 |
| Web | TBD — ask | | |

## Structure
Where things live — packages/folders and what belongs in each.

## Conventions
- Layering, naming, error handling, validation, data access
- Testing: framework, what's expected to have tests
- Anything the project does deliberately differently from the framework default

## Avoid
Patterns present in the codebase that are known-legacy, plus anything the developer has
said not to do.

## Lessons
(populated in Phase 5 from developer corrections)
```

**If the developer says "skip it, just do the task":** work in degraded mode — derive
everything from Phases 0.3–0.5, state in the plan that conventions are inferred rather
than confirmed, ask more questions than usual, and offer again at the end to write the
`CLAUDE.md` from what you learned.

#### ⚠️ If the project is onboarded but the contract is thin

Read `CLAUDE.md` in full. It is the source of truth for structure and conventions — it
outranks your own preferences and outranks patterns you infer from a single file you
happened to open.

Then flag, in one line, without stopping the task:

| Condition | Say |
|-----------|-----|
| No `## Linked Repositories` section | "Single-repo scope assumed — no linked repos on file. Correct me if the web/mobile side is in scope." |
| No `## Lessons` section | Nothing — just start one in Phase 5. |
| References files or modules that no longer exist | "`CLAUDE.md` looks stale (mentions X, which is gone). Working from the code; I'll refresh it in Phase 5." |
| Contradicts what's actually in the code | Ask which is authoritative — this is a standing-rule question, not an assumption to make. |

### 0.2 Discover connected repositories

A feature usually spans more than one repo. Build the full picture before planning:

1. Read the `## Linked Repositories` table in the project's `CLAUDE.md` (see schema below).
2. Cross-check what's actually on disk:
   ```bash
   ls -d ~/ai/*/          # other projects with a contract
   ```
3. For each linked repo, read *its* `CLAUDE.md` too — a backend change with no matching
   frontend change is an incomplete feature.

Expected shape of the registry in `CLAUDE.md`:

| Role | Path | Stack | Contract with others |
|------|------|-------|----------------------|
| Backend | `~/projects/acme-api` | Spring Boot 3 / Postgres | REST `/api/v1`, OpenAPI at `/v3/api-docs` |
| Web | `~/projects/acme-web` | Angular 17 | Consumes `/api/v1`, generated client in `src/app/core/api` |
| Mobile | `~/projects/acme-app` | React Native | Consumes `/api/v1`, manual client in `src/services` |

If the registry is missing or incomplete, **ask the user which repos are in scope** rather
than assuming a single-repo change.

### 0.3 Identify the framework, version, and toolchain — then adapt

Never assume the stack from the language. The *version* decides which idiom is correct,
and the project's own scripts decide which commands you're allowed to run.

```bash
# Backend
cat pom.xml | grep -A3 spring-boot-starter-parent    # or: grep springBoot build.gradle
java -version && (./mvnw -v || ./gradlew -v)

# Frontend / mobile
cat package.json                                      # deps + the scripts block
ls package-lock.json yarn.lock pnpm-lock.yaml 2>/dev/null   # which package manager
npx ng version                                        # Angular projects
```

Also check: `.nvmrc`, `.sdkmanrc`, `Dockerfile`, `docker-compose.yml`, `Makefile`,
`.editorconfig`, ESLint/Checkstyle/Spotless config, and CI workflow files. CI is the most
honest description of how the project is actually built and verified — read it.

**Then adapt.** Version differences that change what you write:

| Detected | Consequence |
|----------|-------------|
| Spring Boot 3.x vs 2.x | `jakarta.*` vs `javax.*`; different security config style |
| Java 17+ vs 11 | Records, sealed types, pattern matching available — or not |
| Angular 16+ / 17+ | Standalone components, signals, new control flow (`@if`) — only if the project has adopted them |
| Angular with NgModules | Do not introduce standalone components into a module-based app |
| React Native new vs old architecture | Determines which native/bridging approach is valid |
| pnpm / yarn / npm lockfile | Use that package manager exclusively; never mix lockfiles |
| Maven wrapper / Gradle wrapper | Always use `./mvnw` or `./gradlew`, never the global binary |

Rules:
- **Never use an API the project's version doesn't have**, and never use a legacy idiom the
  project has already migrated away from. Check the actual dependency version before
  reaching for anything modern.
- **Run the project's own commands**, taken from the `scripts` block, `Makefile`, or CI
  config — not generic ones you'd normally use. If the project defines `npm run verify`,
  that's the verification command in Phase 3.
- If the framework or a major version is one you're unsure about, say so in the plan and
  confirm the approach before implementing rather than guessing.
- Record what you detected in the plan (Phase 1) so the user can correct you cheaply,
  before any code exists.

### 0.4 Learn the patterns before judging them

For the area you're about to touch, open **2–3 existing analogous implementations** (an
existing controller + service + DTO + test, or an existing feature module + component +
store slice). Extract:

| Question | What to look for |
|----------|------------------|
| Layering | Where does business logic live? What is a controller allowed to do? |
| Naming | Suffixes, file names, package/folder placement |
| Errors | Custom exceptions? Global handler? Error DTO shape? |
| Validation | Bean Validation? Manual guards? Where does it happen? |
| Data access | Repository style, projections, pagination, transactions |
| Async/state | Observables vs signals vs promises; store patterns |
| Tests | Framework, naming, fixture/builder style, what's actually tested |

**Consistency beats correctness-in-the-abstract.** If the project does something you
consider suboptimal, follow it anyway and raise the concern separately in Phase 5.
Never introduce a second competing pattern for a problem the project already solved.

### 0.5 Learn from the human developers' code specifically

Not all code in the repo is an equally good teacher. Old scaffolding, generated files, and
abandoned experiments will mislead you. **Anchor on what the human developers actually
wrote, most recently, in the area you're touching.**

```bash
git log --oneline -20 -- <path/to/area>          # what changed here lately
git log --name-only --pretty="%an | %ar | %s" -15 # who writes what, and how they phrase it
git show <hash>                                   # read a full human-authored change end to end
git blame <file>                                  # is this line current convention or legacy?
```

What to take from it:

| Signal | What it teaches |
|--------|-----------------|
| The most recent human commits in this module | The *current* convention — it beats an older file that contradicts it |
| The size and shape of a typical commit | How much they change at once; your diff should look like theirs |
| Their tests | What they consider worth testing, and how much |
| Their naming and comment density | Match it — including how sparse it is |
| Code they've clearly revised more than once | A pattern they've converged on deliberately; don't undo it |

Rules of thumb:
- **Recent human code > old human code > generated or vendored code.** Never learn
  conventions from `target/`, `dist/`, `node_modules/`, generated API clients, or
  migration files.
- When two parts of the codebase disagree, follow whichever the humans touched most
  recently, and say in the plan which one you're following and why.
- If a file you're about to mirror looks abandoned (no commits in a long time, no tests,
  inconsistent with everything around it), pick a different reference and mention it.
- When you were told to do something differently in an earlier session, that correction
  outranks anything you infer from the code. Check the `## Lessons` section of
  `CLAUDE.md` (see Phase 5) before planning.

---

## 🛑 Phase 1 — Plan and get approval (HARD GATE)

Produce the plan below and then **stop and wait**. No file writes, no edits, no scaffolding
before the user replies. "Let me start with the entity and we can adjust" is a violation.

### Plan format

**Understanding** — 2–3 lines restating the feature in your own words, including anything
ambiguous you had to assume.

**Change set**

| # | Repo | File | Action | Why |
|---|------|------|--------|-----|
| 1 | api | `OrderController.java` | Modify | Add `POST /orders/{id}/cancel` endpoint |
| 2 | api | `OrderService.java` | Modify | Cancellation rules + state transition |
| 3 | api | `OrderCancelRequest.java` | New | Request DTO, mirrors existing `OrderCreateRequest` |
| 4 | web | `order-detail.component.ts` | Modify | Wire cancel action + confirm dialog |

**Patterns I'll follow** — name the existing files you're mirroring (e.g. "same structure
as `RefundService` + `RefundServiceTest`").

**Not doing** — explicitly list adjacent things you're leaving alone, so scope is visible.

**Risks / open questions** — migrations, breaking API changes, auth implications,
anything you'd like a decision on.

**Alternatives** — only when there's a real fork in the road; one line each, with your
recommendation.

Then: _"Reply `go` to proceed, or tell me what to change."_

If the user's answer changes the shape of the work, re-issue the plan rather than
improvising on top of an approved one.

---

## 🛠️ Phase 2 — Implement

- Touch **only** the files in the approved change set. Discovering you need one more file
  is fine — say so in the final report; discovering you need eight more means the plan was
  wrong, so stop and re-plan.
- **Reuse before you write.** Search for an existing util, mapper, guard, pipe, or base
  class before adding one.
- No reformatting, no renaming, no import reordering, no drive-by refactors in files you
  are editing for another reason. Keep the diff reviewable.
- No new dependency, no new architectural layer, no new config key without approval.
- Match the surrounding code's style exactly — indentation, ordering of members, comment
  density, test naming.
- Write the test the project would write. If analogous code has tests, yours has tests; if
  the project has none, don't unilaterally introduce a framework — offer it in Phase 5.

---

## 🧹 Phase 3 — Removal and side-effect sweep

Deleting or changing a symbol is not done until nothing dangles. For **every** symbol you
removed, renamed, or changed the signature of:

```bash
rg -n "SymbolName" <each linked repo>     # run across ALL repos in scope, not just one
```

Then walk the checklist for the stack:

**Java / Spring Boot**
- [ ] Call sites and overrides updated
- [ ] Unused imports removed
- [ ] Interface / abstract declarations updated
- [ ] Bean definitions, `@Component`/`@Bean`, qualifiers, conditional config
- [ ] DTO ↔ entity mappers (MapStruct or manual) and their tests
- [ ] Liquibase/Flyway migrations if the schema moved
- [ ] `application*.yml` keys that no longer resolve
- [ ] Swagger/OpenAPI annotations and any generated client consuming them
- [ ] Tests, fixtures, and test-only builders referencing the symbol

**Angular**
- [ ] Component/directive/pipe removed from `declarations` or `imports`
- [ ] Route definitions and lazy-loaded chunks
- [ ] Providers, injection tokens, resolvers, guards
- [ ] Template usages — including string-keyed access `obj['field']` that grep on the
      property name alone will miss
- [ ] Barrel `index.ts` exports
- [ ] i18n keys and now-orphaned SCSS classes
- [ ] Spec files

**React Native**
- [ ] Navigation routes and param-list types
- [ ] Store slices/selectors/actions
- [ ] Exported types consumed elsewhere
- [ ] Assets no longer referenced

Finish with whatever the project uses to prove it still compiles — build, `tsc --noEmit`,
lint, tests. Report the actual command and its result; never claim "it should work".

---

## 🔍 Phase 4 — Self-review before reporting

Review your own diff as if it were someone else's MR:

```bash
git diff
```

Apply the **`mr-code-review` skill** to it. Fix everything you'd have flagged 🔴 Bug or
🟠 High yourself. Report anything remaining rather than quietly leaving it.

Also verify:
- Every line in the diff traces back to an approved plan item.
- No debug logging, `console.log`, commented-out code, or TODOs left behind.
- No secrets, credentials, or environment-specific values hardcoded.
- Null/empty/error paths handled the way the rest of the project handles them.
- Nothing in the diff would surprise a reviewer who knows this codebase.

---

## 📝 Phase 5 — Report and update the contract

**Documentation — minimal by design.** Add only:
- Javadoc/TSDoc on new public methods whose contract isn't obvious from the signature
  (side effects, transactions, thrown exceptions, units, nullability).
- A short comment explaining **why**, never **what**, where a decision looks arbitrary.
- README or `.env.example` updates when setup steps changed.

Do not add file headers, restate code in prose, or document private helpers.

**Update `~/ai/<project_name>/CLAUDE.md`** when the feature introduced a new
module, a new convention, a new integration point, or when you found the file was stale.
Keep it a working contract, not a changelog.

**Write back what you learned.** This is the point of the skill, not an optional tidy-up.
Before finishing, ask: *what did I have to figure out this session that isn't written
down?* Everything on that list belongs in `CLAUDE.md`:

| You spent time on | Record |
|-------------------|--------|
| Finding where something lives | Add it to `## Structure` |
| Working out how two services talk | Add it to `## Linked Repositories` |
| A build/test command that isn't obvious | Add it to `## Stack` |
| A pattern you had to infer from three files | State it once in `## Conventions` |
| A trap you fell into (or nearly did) | Add it to `## Avoid` |
| A wrong assumption you made | Add the correct rule to `## Lessons` |
| A `TBD — ask` you resolved | Replace it with the answer |

Cost test: if answering the same question next session would take more than a minute of
searching, it should have been written down.

**Close the learning loop.** When the developer rewrites part of what you produced, that
edit is the highest-quality signal available — it is exactly how they wanted it written.
Diff their version against yours, extract the rule behind the change, and append it to a
`## Lessons` section in the project's `CLAUDE.md`:

```markdown
## Lessons
- Constructor injection only — never `@Autowired` on fields. (corrected 2026-08)
- Angular: prefer signals over `BehaviorSubject` in new components.
- Don't add `@Transactional` at the controller layer; service boundary only.
```

One line per rule, written as an instruction rather than a story. These are read back in
Phase 0.5 and override anything inferred from the code.

**Final message to the user:**
1. What changed, grouped by repo (2–4 lines).
2. Files added / modified / deleted.
3. Verification actually run, with results.
4. Deviations from the approved plan, if any.
5. Follow-ups you deliberately did **not** do — including pre-existing issues you noticed
   and left alone.
6. Confirm the changes are **uncommitted and unstaged**, ready for the developer to review.

---

## ⛔ Anti-patterns

| Don't | Do |
|-------|-----|
| Start coding "just the scaffolding" before approval | Wait for `go` |
| Introduce your preferred pattern into a codebase with an existing one | Mirror the existing one, raise the concern separately |
| Refactor unrelated code you happened to open | Note it as a follow-up |
| Delete a method and stop at the definition | Sweep all linked repos for usages |
| Change only the backend for a full-stack feature | Check the linked repos in Phase 0.2 |
| Say "this should work" | Run the build/tests and report the output |
| Assume your way through an ambiguity to avoid interrupting | Ask, with a recommendation attached |
| Commit, stage, or push when the work looks finished | Leave it in the working tree and say so |
| Treat a small or urgent request as exempt from the plan gate | Send a small plan, still wait for `go` |
