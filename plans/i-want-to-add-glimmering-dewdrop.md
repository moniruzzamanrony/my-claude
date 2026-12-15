# Planner: plan questions correctly, and answer the user when a plan fails

## Context

The question "To develop a REST API using Spring Boot. How can I do this?" came back from the planner as `FAILED`, and VSE stayed silent.

**Why the plan failed.** The planner's prompt (`prompt/task-planner-system-instructions.md`, `{{agents}}`) lists the other agents **by name only**. In `PlannerAgent.instructions(...)` that list is `AgentManager.getAllAgentName()` minus `planner`, so the model saw:

```
- `conversation-agent`
- `motive-detector-agent`
```

From the names alone it guessed both are "conversational flow management" agents. Its own `explain` says so. The prompt also says "If no listed agent can do a step … `FAILED`". The model did follow its rules: it just wasn't told that `conversation-agent` answers questions. On top of that, `motive-detector-agent` is a pipeline stage, not something a step can be given to, so it shouldn't be offered at all.

**Why VSE said nothing.** The rewritten `CoreOrchestrator.onPlan` only logs. A `FAILED` plan's `explain` holds what to ask the user, or which capability is missing, but it never reaches the user.

**Intended outcome:**
- The planner knows what each agent can do, and only sees agents a step can be assigned to. A how-to question then plans as a single `conversation-agent` step.
- When planning fails, VSE tells the user in one short spoken sentence: either a clarifying question or "I can't do that yet, because …". The next thing the user says is combined with the request, so the question gets answered.

## Changes

### 1. Agents describe themselves: `agent/Agent.java`

Add two default methods:
- `String description()`: what the agent can do, written for the planner. It defaults to `""`.
- `boolean plannable()`: whether plan steps may be assigned to it. It defaults to `true`.

Per agent:
- `ConversationAgent`: `description()` returns roughly "Answers questions and talks things through: explains concepts and how to do things (e.g. how to build a REST API with Spring Boot), discusses designs, reviews code pasted into the conversation. It can't read or change files, run commands or use other tools."
- `MotiveDetectorAgent` and `PlannerAgent`: `plannable()` returns `false`.

### 2. Only offer plannable agents, with their descriptions

- `agent/AgentManager.java`: add `List<Agent> plannableAgents()`, which returns the indexed agents that are plannable. Keep `getAllAgentName()` as it is.
- `agent/planner/PlannerAgent.instructions(...)`: build `{{agents}}` from `plannableAgents()` as ``- `name`: description``, replacing the `filter(!name.equals(name()))` it does now.
- `resources/prompt/task-planner-system-instructions.md`:
  - Under **Status definitions**, add: "A request that only needs an answer (a question, an explanation, how-to guidance or advice) is `SUCCESS` with one step for the agent that answers questions."
  - Add example 6: the REST-API how-to question, planned as one `conversation-agent` step.

### 3. Answer the user when it can't proceed: `orchestrator/CoreOrchestrator.java`

- **Bring back one worker thread, `vse-core`.** Agent callbacks are submitted to it, with the session check as before, so the conversation state and the brain call stay off the agents' threads. Re-inject `Brain`, `ConsoleOut` and `SpeakingService`.
- **When the plan is `FAILED`:**
  - `reply(request, plan.explain())` asks the brain, with a short instruction (the old `QUESTION` prompt, extended), to turn `explain` into one sentence said aloud. If something is missing or unclear, that sentence is the question to ask. If a capability is missing, it says VSE can't do that yet and why.
  - VSE then says that sentence: `ConsoleOut.reply`, `SpeakingService.speak`, and `ContextManager.record("VSE", …)`.
  - If the brain gives nothing back, VSE says `explain` as it is.
- **When the motive is `INCOMPLETE` or `AMBIGUOUS`,** VSE does the same with `motive.action()`, instead of only logging "Not planned". This is the same gap.
- **Pending clarification.** After VSE asks something, it keeps `Clarifying(request, asked)`. The next input is sent through the pipeline as `request + " " + answer`, the same way the earlier orchestrator did. After 3 questions in a row it stops asking: it logs the result and says it couldn't work out the request.
- **`SUCCESS` plans are still only logged,** as you asked. Carrying out a plan's steps (for example, running `conversation-agent` to actually answer) is a separate next step.

## Critical files

- `src/main/java/com/techvius/vse/agent/Agent.java`
- `src/main/java/com/techvius/vse/agent/AgentManager.java`
- `src/main/java/com/techvius/vse/agent/conversation/ConversationAgent.java`
- `src/main/java/com/techvius/vse/agent/motivedetector/MotiveDetectorAgent.java`
- `src/main/java/com/techvius/vse/agent/planner/PlannerAgent.java`
- `src/main/resources/prompt/task-planner-system-instructions.md`
- `src/main/java/com/techvius/vse/orchestrator/CoreOrchestrator.java`

No new tests, per your preference. Existing tests must still compile and pass.

## Verification

1. Run `./mvnw -q compile`, then the unit tests, excluding `InitDataTest` and `VirtualSoftwareEngineerApplicationTests`.
2. Run the `vse` configuration (shell and logs), `/start`, then type `To develop a REST API using Spring Boot. How can I do this?`.
   - `vse.log` should show `Plan … "status":"SUCCESS"`, with one step whose `agentName` is `conversation-agent`.
3. Type `Fix the bug.`
   - VSE should say a question aloud, such as "Which bug do you mean, and where does it happen?".
   - The log should show the `FAILED` plan.
   - Answer "the login page throws a 500". The log should show the combined request being planned again.
4. Type `Deploy the app to production on AWS`.
   - VSE should say it can't do that yet, because no agent can deploy.
