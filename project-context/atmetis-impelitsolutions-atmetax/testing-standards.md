# Testing standards
Verified 2026-12-15.

**Explicit (user confirmed 2026-12-15): tests are optional for features/bug fixes — add them when practical (engine logic is the usual candidate); not required for an MR.**

## Backend (`T/`) — observed / high
- JUnit 5 + `org.junit.jupiter.api.Assertions` (no AssertJ) + Mockito.
- **Unit tests:** hand-built mocks `Mockito.mock(...)` passed into the Impl constructor; no `@ExtendWith/@InjectMocks` (`T/schema/SchemaProcessSequenceServiceTest.java:10-15`).
- **DB tests:** `@DataJpaTest @ActiveProfiles("test") @Import(InitData.class)` on H2 (`T/session/SessionQdslRepositoryTest.java:21-22`); builders in `T/DbTestUtils.java`.
- No `@SpringBootTest`, MockMvc, security tests or Testcontainers.
- 82 `@Test` in 14 classes, concentrated on the engine (ConditionEvaluator 25, JasperReportTemplates 11, VariableEvaluator 8, QuestionEvaluator 7, SchemaQuestionVisibility 7, FunctionEvaluator 5, SchemaProcessSequence 5, MathExpressionTokenizer 4, …).
- `SchemaResultManagerServiceTest` both tests `@Disabled("fix this after fixing init data")` (`:118`, `:199`).
- `JasperReportTemplatesTest` writes PDFs into `app/server/testReports/` (git-ignored).
- Naming: `*Test` classes, behavioural method names (`leftOperandShouldEqualRightOperand`); newer tests use `@DisplayName`.
- Gaps: controllers, security, building details / pand-parcel classification, `updateSessionVariables`, report generation.
- CI: `./mvnw test` on every branch (`.gitlab-ci.yml:16-25`).

## Frontend — observed / high
- Karma 6.4 + Jasmine 5.1, Firefox launcher; CI config `karma.conf.ci.js` uses FirefoxNightly headless. Runs in Maven **`install`** phase (not `test`), so `./mvnw test` in CI does **not** run frontend tests (`app/client/pom.xml:90-116`).
- 120 spec files; 112 are only the CLI "should create" scaffold. Meaningful: `condition-evaluator.service.spec.ts` (26), `MathExpressionTokenizer.spec.ts` (21), question/variable/function evaluator specs, `building-details-collector.component.spec.ts` (5).
- Team prunes obsolete specs rather than rewriting (`20394d1a`).

## Running locally
```
cd app && ./mvnw test                                  # backend
cd app/client/atmetax-client-app && npx ng test         # frontend (needs Firefox)
```
