# Plan: planner vector memory (`planner_vector`): the planner learns from past plans

## Context
`PlannerAgent` plans every request from scratch. You want plans stored in a vector table so the system can learn and improve its planning. The approach:
1. **Remember:** each clear (`OK`) plan is saved in pgvector with the embedding of the request it answered.
2. **Recall:** before planning, the most similar past plans are retrieved and added to the prompt.
3. **Learn:** each plan has an outcome. It starts as `NOT_RUN`, and a `recordOutcome(sessionId, SUCCEEDED/FAILED, feedback)` API lets the future executor mark it. The prompt shows each past plan with its outcome: reuse what worked, avoid what failed.

This follows the project's existing pgvector pattern (`ColleagueVoice` entity + native cosine query + `@Transactional` service), not Spring AI's `VectorStore`. Hibernate's `ddl-auto: update` creates the table, and the app still starts when the database is down. Embeddings come through the project's own `OllamaClient`, using the already configured `spring.ai.ollama.embedding.model: nomic-embed-text` (768 dimensions).

## Step 0: make the app start (needed before anything else)
The context test currently fails with two beans named `contextMaker`. Fix:
- Rename `agent/motivedetector/ContextMaker` → `MotiveDetectorContextMaker`, and `agent/planner/ContextMaker` → `PlannerContextMaker`.
- Each agent injects its own concrete class instead of the `Context` interface. Two `Context` beans would otherwise be ambiguous.
- `PlannerContextMaker`: remove the unused `AgentManager` field. It creates a cycle: AgentManager → agents → PlannerAgent → PlannerContextMaker → AgentManager. Use `@RequiredArgsConstructor`.

## Changes

1. **`model/llm/OllamaClient.java`**
   - `@Value("${spring.ai.ollama.embedding.model:nomic-embed-text}") private final String embeddingModel;`
   - `load()`: after the existing loop, pull `embeddingModel` if `!has(...)`, reusing `pull()`. Don't add it to `models()`: `/api/generate` can't load an embedding model, and `isLoaded()` / the status bar should stay as they are. Ollama loads it on demand; it's ~270 MB and loads quickly.
   - `public float[] embed(String text)`: POST `/api/embed` `{model, input: text, keep_alive: KEEP_LOADED}`, read `embeddings[0]` into a `float[]`, and throw `ModelException` on failure. Same style as `chat()`.

2. **`model/llm/Brain.java`**: `public Optional<float[]> embed(String text)` wraps `ollama.embed`, returning empty on `ModelException`. Thinking stays usable when embedding fails.

3. **`persistence/planner/PlannerVector.java`** (new entity, table `planner_vector`), modelled on `ColleagueVoice`:
   - `DIMENSIONS = 768` (nomic-embed-text)
   - `sessionId` (unique, the planner session that made it), `input` (text), `task` (text), `executionType` (enum string), `workflow` (text: the steps as JSON)
   - `outcome` (`PlanOutcome` enum string, default `NOT_RUN`), `feedback` (text, nullable)
   - `@JdbcTypeCode(SqlTypes.VECTOR) @Array(length = DIMENSIONS) float[] embedding`
   - Timestamps and version come from `BaseModel`.
   - **`PlanOutcome.java`**: `NOT_RUN, SUCCEEDED, FAILED`.

4. **`persistence/planner/PlannerVectorRepository.java`**: `JpaRepository<PlannerVector, Long>` plus:
   - native `similar(@Param("embedding") String literal, @Param("minSimilarity") double, @Param("limit") int)`: `select * from planner_vector where 1 - (embedding <=> cast(:embedding as vector)) >= :minSimilarity order by embedding <=> cast(:embedding as vector) limit :limit`
   - `Optional<PlannerVector> findBySessionId(String)`

5. **`persistence/planner/PlannerVectorService.java`** (`@Service`; documented as throwing DataAccess/Transaction exceptions, like `ColleagueVoiceService`):
   - `remember(String sessionId, float[] embedding, Response plan)`: saves only `OK` plans with at least one step; the workflow is serialized with Jackson 3 `JsonMapper`.
   - `similar(float[] embedding)`: up to `RECALL = 3` plans with similarity ≥ `MIN_SIMILARITY = 0.75`.
   - `recordOutcome(String sessionId, PlanOutcome outcome, String feedback)`: the learning signal, for the future executor. Returns false if no plan has that session id.
   - The pgvector literal helper is the same as `ColleagueVoiceService.literal`. Move it to a small shared `shared/persistence/PgVector.literal(float[])` and use it from both services.

6. **`agent/planner/PlannerAgent.java`**: inject `Brain` (already), `PlannerVectorService`. In `detect(id, input)`:
   1. `Optional<float[]> embedding = brain.embed(input.text())`
   2. `past = embedding.map(plannerVectors::similar)`; a database error gives an empty list, so planning goes on without memory.
   3. Instructions: replace `{{agents}}` (as now) and the new `{{pastPlans}}` with the formatted past plans, or "(none yet)".
   4. After a successful answer: `plannerVectors.remember(id, embedding, response)` when an embedding exists, catching database errors. The `AgentStatusEvent`'s session id is the key `recordOutcome` uses later.
   - Format of a past plan: `Request: …` / `Outcome: SUCCEEDED | FAILED | NOT RUN YET` (+ `Feedback: …`) / `Plan: {executionType, workflow JSON}`.

7. **`resources/prompt/task-planner-system-instructions.md`**: add a `## Past plans` section with `{{pastPlans}}`, plus rules:
   - The past plans answered similar requests; use them only as guidance, and plan for the request in front of you.
   - Reuse the structure of plans that `SUCCEEDED`, and avoid repeating steps whose plan `FAILED` (read the feedback).
   - `NOT RUN YET` plans are unproven; don't copy them blindly.
   - Never copy names, files or details from a past plan unless the current request or context gives them.

Lombok constructors only (`@RequiredArgsConstructor`, `@Value` on final fields); no new tests (per memory).

## Verification
- `./mvnw -q compile test-compile`
- `./mvnw test -Dtest=VirtualSoftwareEngineerApplicationTests`: the context loads (Step 0 fixed). It doesn't need a database.
- With Postgres and Ollama running: `/start`, then say or type a clear request twice, worded slightly differently. Then check:
  - `select session_id, input, outcome from planner_vector;` shows the plan.
  - On the second request, the planner prompt includes the first plan under "Past plans" (log the instructions at debug level during the check, or step through `detect` in a debugger).
- Database down → planning still works, just with no memory saved or recalled.
