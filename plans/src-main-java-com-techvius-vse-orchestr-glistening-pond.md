# CoreOrchestrator: plan the employee's working day

## Context
`VseOrchestrator` handles conversation: motive detection, clarifying questions and answers. Nothing owns the **work**.
`CoreOrchestrator` will own the employee's day. It will:

- collect their tasks from conversation, GitHub and Jira
- plan the day as prioritised, time-boxed sessions
- break each task into steps using the existing `PlannerAgent`
- take progress updates, both when the employee volunteers them and by checking in after each session
- write a day-end report

Unfinished work carries over to the next day's plan.

Decisions confirmed with you:
- It plans the **employee's** day.
- Tasks come from **conversation + DB, GitHub and Jira**.
- **`CoreOrchestrator` is the top-level entry point.** You will delete `VseOrchestrator` later or turn it into a conversation agent, so nothing new depends on it and **it is not modified**. `CoreOrchestrator` receives all input. It handles work intents itself and forwards chat to one swappable bridge.

## Design principles (senior input)
1. **The LLM understands, the code decides.** qwen3.5 4B is weak at time arithmetic and ordering, so priority scoring and time-boxing are deterministic Java. That makes them repeatable and explainable ("X is first because it's due today and HIGH"). The brain is used only to:
   - pull structured fields out of speech (task, update)
   - estimate effort when none is given
   - phrase the spoken summary and the report
2. **Close the planner's learning loop.** `PlannerVectorService.recordOutcome` exists but nothing calls it. When a task is DONE or DROPPED, record SUCCEEDED or FAILED for its planner session, with the employee's update as feedback.
3. **Reuse the existing patterns.** That means:
   - Lombok `@RequiredArgsConstructor`
   - one worker thread plus a `session` counter that drops stale work (as in `VseOrchestrator`)
   - DB failures caught as `DataAccessException | TransactionException`, so VSE keeps working without memory
   - `brain.askJson` with a schema map (as with `NAME_SCHEMA` and `PlannerAgent.SCHEMA`)
4. **No extra LLM call per utterance.** Add a `category` field to the motive detector's JSON so routing costs nothing, instead of a second classification call. Voice latency matters.
5. **Credentials come from `/setup`.** They are saved in `~/.vse/engine-config.json` and read through `Engine.load()`. They are never stored in the DB or printed. Because the file now holds tokens, `Engine.save` writes it owner-only (`rw-------`).

## Domain: `persistence/workday/` (Hibernate `ddl-auto: update` creates the tables)
All entities extend `BaseModel` and follow `PlannerVector`'s style: package-private constructors and mutators, changed only through their service.

| Entity | Key fields |
|---|---|
| `WorkTask` | employee FK; `source` (CONVERSATION/GITHUB/JIRA); `externalKey` (e.g. `org/repo#12`, `PROJ-42`; unique with employee+source); title; description; url; `priority` (CRITICAL/HIGH/MEDIUM/LOW); `estimateMinutes`; `dueDate`; `status` (TODO/IN_PROGRESS/BLOCKED/DONE/DROPPED); `blocker`; `plannerSessionId` |
| `DayPlan` | employee FK; `date` (unique with employee); `status` (PLANNED/CLOSED); `report` (text, set at day end) |
| `WorkSession` | dayPlan FK; task FK (null for meetings and breaks); `kind` (FOCUS/MEETING/BREAK); `plannedStart`/`plannedEnd`; `order`; `status` (PLANNED/ACTIVE/DONE/SKIPPED/CARRIED_OVER) |
| `TaskUpdate` | task FK; session FK (nullable); `text` (as said); `progress` 0–100; `statusAfter`; `blocker` |

Services: `WorkTaskService` (upsert by external key, open tasks, apply update) and `DayPlanService` (today's plan, replace the PLANNED sessions, close day). Both are `@Transactional` like `PlannerVectorService`.

## Task sources: `integration/task/`
- `TaskSource` interface: `name()`, `configured()`, `List<ExternalTask> fetchOpen(Employee)`.
- `GitHubTaskSource`: `GET https://api.github.com/search/issues?q=is:open assignee:{username}`. The username and token come from `EngineConfig.integrations().github()`. GitHub labels such as `priority:high` and `P1` map to priority, and the milestone date maps to the due date.
- `JiraTaskSource`: `POST {base-url}/rest/api/3/search/jql` with `assignee = currentUser() AND statusCategory != Done`. The old `/search` endpoint has been retired. It uses basic auth with the email and API token from `EngineConfig.integrations().jira()`, which also gives `baseUrl`. It maps Jira priority and `duedate`.
- A source counts as `configured()` when its section of the config is filled in. The sources read `Engine.load()` on every sync, so re-running `/setup` takes effect at the next `/start`.
- Both use the JDK `HttpClient` and the `tools.jackson` `JsonMapper` already in use, so **no new dependency** is needed. A source that isn't configured is skipped silently. A failed source gets one `out.warning` and the others carry on.
- `TaskSyncService.sync(employee)` upserts by (source, externalKey). It marks tasks closed upstream as DONE and never overwrites priority or estimate fields that the employee set by voice. It runs on `start()`, every `vse.workday.sync-interval`, and when asked.

## Planning: `orchestrator/workday/`
- **`DayScheduler`** (pure Java): `plan(openTasks, fixedEvents, carriedOver, WorkdayProperties, now) → List<PlannedSession>`. It has two steps:
  - *Score*: priority weight (CRITICAL 100, HIGH 60, MEDIUM 30, LOW 10), plus due-date urgency (overdue +80, today +50, tomorrow +20), plus +15 per day carried over. BLOCKED tasks are excluded.
  - *Time-box*:
    1. Place fixed events (meetings and lunch) first.
    2. Fill the free gaps in score order with focus blocks of at most `focus-minutes`, with a break between blocks.
    3. Split a task longer than one block across several sessions.
    4. Anything that doesn't fit stays as backlog and is named in the summary.
  - It starts from `max(now, workday.start)`, so re-planning mid-day works.
- **Breaking tasks into steps**: for each task placed today without a `plannerSessionId`, run `PlannerAgent` through `AgentManager.run`. Store the session id on the task. The steps are shown when that session starts. A FAILED plan becomes a clarifying question the next time the task comes up.
- **`TaskInterpreter`**: `brain.askJson` with schemas for:
  - *new task*: title, priority, due date, estimate, fixed start/end for meetings
  - *update*: which of today's tasks (the ids are given in the prompt), status, progress, blocker, note
- **`DayReporter`**: builds the facts in code (done, in progress with %, blocked with reason, planned vs actual sessions, carry-overs, tomorrow's top 3). The brain phrases them under fixed headings: *Done · In progress · Blockers · Tomorrow*. The report is saved to `DayPlan.report` and to `~/.vse/reports/YYYY-MM-DD.md`, printed in full, and a 2–3 sentence version is spoken.
- **`WorkdayProperties`**: `@ConfigurationProperties("vse.workday")`, modelled on `voice/VoiceProperties.java`. Fields: start (09:00), end (18:00), lunch (13:00–14:00), focus-minutes (90), break-minutes (15), report-at (17:45), check-in (true), sync-interval (30m). These are added to `application.yml`. There are no credentials here: they live in `engine-config.json`.

## `/setup` and `engine-config.json`
- `engine/EngineConfig.java`: add `Integrations integrations` with nested records:
  - `GitHub(String username, String token)`
  - `Jira(String baseUrl, String email, String token)`
  
  Either may be null. Old config files still load, because `Engine` already disables `FAIL_ON_UNKNOWN_PROPERTIES` and missing fields become null.
- `cli/command/SetupCommand.java`: after the working folder, ask **optional** questions, where blank means skip:
  - GitHub username, then GitHub token. The default username is the employee's `github` `ShareableAccount` username if there is one.
  - Jira base URL, then email, then API token. The Jira questions are asked only if the base URL is given.
  
  Tokens use `InputValueBuilder.mask('*')`, which jline console-ui supports. When re-running setup, a blank token keeps the saved one. Pass the new section to `new EngineConfig(...)`, which is its only caller.
- `engine/Engine.java`: in `save`, after writing, set POSIX permissions to `rw-------` when the file system supports it.
- `EngineConfig.employeeId` is **the employee whose day `CoreOrchestrator` plans** (add `EmployeeService.find(Long id)`), not `current()`'s "first employee".

## `CoreOrchestrator` (rewrite the stub)
`@Component @RequiredArgsConstructor`, `implements Orchestrator`. The copied unused imports are removed. It has one `vse-core` worker thread plus a `ScheduledExecutorService` for timers, and the timers only submit work onto the worker. It uses the same `session` counter pattern as `VseOrchestrator.submit`.

- **`start()`**:
  1. Load the current employee.
  2. Sync the sources.
  3. Load today's `DayPlan`, or create one. Unfinished sessions from the last open day become CARRIED_OVER, and that day is closed with an auto-report if it had none.
  4. Schedule today.
  5. Speak the summary ("You've got 4 focus sessions; first up, …").
  6. Arm timers: a check-in at each session end, the report at `report-at`, and periodic sync.
- **`stop()`**: bump `session`, cancel the timers and clear the pending check-in. Data stays in the DB.
- **`destroy()`**: `shutdownNow()` on both executors.
- **`handle(Input said, Response motive)`** (private, called from `accept`) routes by `motive.category()`:
  - `TASK_ADD`: interpret, save, re-plan the rest of the day if the task is urgent, then confirm
  - `TASK_UPDATE`: interpret, save the `TaskUpdate`, set task status, and record the planner outcome on DONE or DROPPED. BLOCKED re-plans the remaining sessions.
  - `PLAN_DAY`: re-plan from now
  - `SHOW_PLAN`: read the plan back
  - `DAY_REPORT`: report now
  - `SYNC_TASKS`: sync, then re-plan
- **Check-in**: when a session ends it asks "How did *task* go?" and sets `pendingCheckIn`. The next utterance to `accept` is treated as an update to that task. This copies the `askingName` pattern from `VseOrchestrator` without depending on that class.

## Entry point and conversation bridge
- **`Orchestrator.java`**: add `void accept(Input said)` next to `start/stop/destroy`, so callers depend only on the interface.
- **The entry points switch from `VseOrchestrator` to `Orchestrator`**, which is backed by `CoreOrchestrator`:
  - `cli/shell/InteractiveShell.java:146` (`accept`)
  - `voice/VoiceEventListener.java` (`accept`)
  - `cli/command/StopCommand.java` (`stop`)
  - `cli/command/StartCommand.java`. It keeps calling `VseOrchestrator.begin()` for the greeting and employee-status warnings, then calls `orchestrator.start()`. `SpeakingService` queues lines, so the plan summary is said after the greeting.
  - `VoiceEventListenerTest` changes only its constructor argument, to keep it compiling.
- **`CoreOrchestrator.accept(said)`** runs on the core worker:
  1. If a check-in is pending, the input is treated as an update.
  2. Otherwise it runs `MotiveDetectorAgent` through `AgentManager`.
  3. A work category is handled here (see `handle` above). If the motive is unclear, it asks the detector's question once.
  4. `CONVERSATION` is passed to a **`ConversationBridge`** interface (`void converse(Input said)`).
- **`ConversationBridge` for now**: one implementation, `VseConversationBridge`, which calls `vseOrchestrator.accept(said)` and nothing else. It is the only new reference to `VseOrchestrator`. When you turn VSE into a conversation agent or delete it, replace this one class, for example with one that runs an agent named `conversation`. Known temporary cost: chat input runs the motive detector twice, once here and once inside `VseOrchestrator`, which adds roughly 1–3 s on qwen 4B. It goes away when the bridge is replaced.
- **`start()` checks the employee itself.** It loads the employee given by `EngineConfig.employeeId` through `EmployeeService.find`, and requires the employee to be present, onboarded and ACTIVE, and otherwise stays silent, because `VseOrchestrator` already warns.

## Other changes to existing code
- `agent/motivedetector/Response.java`: add `Category category` (CONVERSATION, TASK_ADD, TASK_UPDATE, PLAN_DAY, SHOW_PLAN, DAY_REPORT, SYNC_TASKS). Add it to the schema in `MotiveDetectorAgent` and to the prompt `resources/prompt/audio-transcript-intention-analyzer-system-instructions.md`, with one example per category. A null category means CONVERSATION. `VseOrchestrator` ignores the new field.
- `cli/command/`: add `/plan` (show or re-plan today) and `/report` (day-end report now) as thin Picocli commands, like `StopCommand`.

## Implementation order
1. Domain entities and services, plus `WorkdayProperties` and its YAML.
2. `DayScheduler`, `TaskInterpreter`, `DayReporter`.
3. `CoreOrchestrator` lifecycle, `accept`, routing and timers, plus `ConversationBridge`. Switch the entry points to `Orchestrator`, and add the motive category and the commands. At this point conversation tasks work end to end and chat behaves as before.
4. Add `EngineConfig.integrations`, the `/setup` questions and the owner-only file permissions. Then `TaskSource`, `TaskSyncService` and `GitHubTaskSource`.
5. `JiraTaskSource`.

Per your standing preference, no new tests. Only existing tests are kept compiling, e.g. `VoiceEventListenerTest`, if a constructor changes.

## Verification
1. `./mvnw -q compile`, then `./mvnw test` so existing tests still pass.
2. Start Postgres and Ollama, run VSE, then `/start`. You should be welcomed and then hear a summary of an empty plan. Ask an ordinary question, such as "what is a deadlock?". It should still be answered, which shows the bridge to `VseOrchestrator` works.
3. Type: "add a task: fix the login timeout, high priority, due today, about 2 hours". The task is confirmed, and `select * from work_task` shows it.
4. Type "I have a meeting from 3 to 4", then "plan my day". The console shows focus sessions around lunch and the meeting, and the login task comes first.
5. Type "the login timeout is done". The task becomes DONE, a `task_update` row is added, and `planner_vector.outcome` becomes SUCCEEDED for its session.
6. Run `/report`. The report is printed and spoken briefly, and `~/.vse/reports/<today>.md` and `day_plan.report` are filled in.
7. Run `/stop`, then `/setup`, and enter your GitHub username and token (the token is hidden while typed). Check that `~/.vse/engine-config.json` has an `integrations.github` section and that `ls -l` shows `-rw-------`. Then run `/start` and say "sync my tasks". The assigned issues appear as tasks.
8. Run `/setup` again and fill in the Jira base URL, email and token. A blank GitHub token must keep the saved one. Run `/start` and sync. The Jira issues appear alongside the GitHub ones.
9. An old `engine-config.json` without `integrations` still loads. `/start` works, and only conversation tasks are used.
10. To check the timers, set `focus-minutes: 2` temporarily and confirm VSE checks in when a session ends.
