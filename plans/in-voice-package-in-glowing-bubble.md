# Understand → plan → delegate with a target → each agent completes its target

## Context
At the moment `VseOrchestrator` passes each new request to `AgentRouter`, where the LLM picks one agent name, and the agent gets the raw text. Nobody checks the request was understood, nothing announces slow work, and an agent isn't told *why* it got the request or *what done looks like*.

The user wants it to work like a team lead and engineers:
- **`VseOrchestrator`** understands the request:
  - if it is unclear, it asks clarifying questions, one at a time, up to 3;
  - it makes the **execution plan**: which agent or agents are needed, in what order, and what each one is responsible for;
  - if the work takes time, it says "Okay, I'm working on it" first.
- **Handing a request to an agent**, it must **explain** (what the user wants, context, earlier results) and **say the target** (what this agent must achieve).
- **Each agent owns its target:** it understands it, makes its own internal plan, asks if something is unclear, says when it's working on something long, and completes it.

The plans stay internal. The user hears only clarifying questions, the "working on it" line, the short hand-over line, and the results.

## Changes

### 1. Structured JSON from the LLM
- **`model/llm/LanguageModel`:** add `default String chat(List<ChatMessage>, Map<String, Object> jsonSchema)`. By default it calls `chat(...)`.
- **`OllamaLanguageModel`:** override it and pass the schema as Ollama's `format`. `ChatRequest.Builder.format(Object)` exists in Spring AI 2.1.0 (checked), so the answer is valid JSON in that shape.
- **`PromptedLanguageModel`:** delegate it, with the system prompt prepended.
- **`agent/Brain`:** add `<T> Optional<T> askJson(systemPrompt, question, schema, Class<T>)`, parsed with Jackson 3 `JsonMapper`. It returns empty if the model isn't loaded or fails.

### 2. Speaking from anywhere: `agent/AgentVoice` (`@Component`)
- `say(text)` prints `VSE › …` and speaks it; `show(text)` only prints.
- `VseOrchestrator.say` moves here, so an agent can speak at once, mid-task.

### 3. The orchestrator's plan
- **`orchestrator/ExecutionPlan` record:**
  - `understood`: one clear sentence;
  - `clear`;
  - `clarifyingQuestion`: in the user's language;
  - `longRunning`;
  - `List<Assignment> assignments`, in order. An empty list means VSE answers itself.
- **`orchestrator/Assignment(String agent, String explanation, String target)`:** the agent's name, the explanation (the context the agent needs), and the target (what it must achieve; its definition of done).
- **`orchestrator/RequestPlanner`** replaces `AgentRouter`, which is deleted.
  - One `brain.askJson(...)` call with the schema; the agent name is limited to the `Agent` beans' names.
  - **The prompt** lists each agent's `name: purpose`, and says that `[]` means VSE answers itself (questions, explanations, coding help, small talk).
  - **The input:** the request, the last few conversation turns, and any clarification Q&A so far.
  - **Fallback:** if the model can't plan, it returns clear, short, no assignments, which is today's behaviour.

### 4. `VseOrchestrator.handle` (no agent holds the conversation)
1. **Pending clarification:** if one is pending, this input is its answer; plan again with it.
2. **Unclear:** if `!clear` and fewer than 3 rounds have been asked, say `clarifyingQuestion` and wait. Otherwise act on the plan as it is.
3. **Long-running:** if `longRunning`, say "Okay, I'm working on it." (or "ঠিক আছে, আমি কাজ করছি।" for a Bangla request).
4. **No assignments:** VSE answers itself, as today.
5. **Assignments:** queue them and **start the first**:
   - say a short hand-over line, e.g. "Onboarding will take this: update your organization to Brain Station 23."
   - call `agent.start(new AgentTask(request, explanation, target))`.
6. **When an agent's turn is `finished`:** start the next assignment. Its explanation gets "Done before you: {agent}: {its last words}" added, so later agents build on earlier results. When the queue is empty, control returns to the orchestrator.
7. **`/stop` and a new `/start`** clear the pending clarification and the queue.

### 5. Agents own their target (`agent` package)
- **`AgentTask(HearingQuestion request, String explanation, String target)`:** `Agent.start(AgentTask task)` replaces `start(HearingQuestion)`. A `null` task means VSE opened the conversation itself, as on the first `/start`.
- **`PlanAction(name, description)`**, and **`agent/AgentPlan`**: understood, clear, clarifyingQuestion, action, longRunning, steps.
- **`agent/TaskPlanner`:** the agent-level planner.
  - It asks the LLM how the agent should reach the target with its actions; `action` is limited to the agent's action names.
  - The input: the agent's name and purpose, the actions, the task's explanation, target and request, and any clarifications.
- **`PlanningAgent`** (abstract base, `implements Agent`) holds the loop, written once:
  - **`start(task)`:**
    - `null` → `startUnprompted()`.
    - Otherwise plan. If unclear, ask, up to 3 rounds. If long-running, `voice.say("Okay, I'm working on it.")`. Then `execute(plan, task)`.
  - **`reply(said)`:** while clarifying, plan again; otherwise the agent's `proceed(said)`.
  - **Agents implement:** `actions()`, `startUnprompted()`, `execute(plan, task)` and `proceed(said)`.

### 6. `OnboardingAgent extends PlanningAgent`
- **`startUnprompted()`:** today's opening, "Which organization do you work for?".
- **`proceed(said)`:** today's `reply` state machine, unchanged.
- **`actions()`**, the first being the default:
  - `onboard`: from the beginning;
  - `change_organization`: pick out the organization named in the target or request through the existing name-picking prompt, then look it up, ask for the file if it is unknown, then the questions. If no organization is named, ask for it.
  - `update_answers`: same organization (from `EmployeeService.current()`), write the questions again and ask them. Falls back to `onboard` if there's no employee.
  - `not_mine`: the target isn't onboarding work. Return `done` and say so, so the orchestrator moves on.

No new tests, per preference. Existing tests are updated to compile and must pass.

## Verification
1. `./mvnw test`.
2. A scratch run with the real `qwen3.5:4b` through Ollama and a temporary PostgreSQL container, driving `VseOrchestrator` with typed `HearingQuestion`s and capturing what `AgentVoice` says:
   - **"hello"**: no assignments; VSE answers.
   - **"fix it"**: one clarifying question from the orchestrator; the answer leads to a plan.
   - **"I joined Brain Station 23, update my company"**: one assignment (onboarding, with explanation and target); the hand-over line is said. Onboarding plans `change_organization`, picks out "Brain Station 23", and asks for the responsibilities file.
   - **"answer my onboarding questions again"**: onboarding `update_answers`; "working on it" is said if the plan marks it long-running.
   - **A Bangla request:** the clarifying question and the working line come out in Bangla.
   - **First `/start`:** unchanged, the intro and the organization question.
   - Measure the planning cost: one orchestrator call plus one agent call per request.
   - Only one agent exists, so the **multi-agent queue** is exercised by checking that a plan with two assignments runs both in order, the second getting the first's result.
