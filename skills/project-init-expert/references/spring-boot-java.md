# Spring Boot (Java)

## Questions (one round; skip what is known)

- Application type: **REST API** (default) / server-rendered web app (Thymeleaf; then the
  frontend design workflow applies) / worker or batch.
- Database: **none** (default) / PostgreSQL / MySQL / other. If a DB is chosen, Flyway
  (default) or Liquibase.
- Authentication: **none** (default) / JWT resource server / session login / OAuth2 login.
- Integrations: messaging, outbound HTTP, cache, mail. Add only those named.
- Build tool: **Maven** (default) / Gradle. Java version: newest LTS that is installed and
  supported by the resolved Boot version.

## Versions (resolve at execution time)

```bash
curl -s -H 'Accept: application/vnd.initializr.v2.2+json' https://start.spring.io \
  | jq '{boot: .bootVersion.default, java: .javaVersion.values | map(.id), deps: [.dependencies.values[].values[].id]}'
```

Use `bootVersion.default` (the current stable) and a `javaVersion` present in the
metadata that matches the installed JDK. Check the Boot system requirements page if
unsure. Use dependency IDs exactly as the metadata lists them. Never guess them.

## Initialization (Spring Initializr)

```bash
curl -sf https://start.spring.io/starter.zip \
  -d type=maven-project -d language=java -d packaging=jar \
  -d bootVersion=<boot> -d javaVersion=<java> \
  -d groupId=<com.acme> -d artifactId=<app-name> -d name=<app-name> \
  -d description="<desc>" -d packageName=<com.acme.appname> \
  -d dependencies=web,validation,actuator[,data-jpa,flyway,postgresql,security,...] \
  -o <tmpdir>/starter.zip && unzip -q <tmpdir>/starter.zip -d <destination>
```

Use `type=gradle-project` (or `gradle-project-kotlin`, only if asked) for Gradle. Keep the
generated wrapper (`mvnw`) and use it for every command.

## Structure (feature-oriented)

```
src/main/java/com/acme/appname/
├── AppNameApplication.java
├── config/                       # @Configuration, @ConfigurationProperties records
├── shared/web/                   # GlobalExceptionHandler (ProblemDetail), shared web types
└── <feature>/                    # one package per feature, created when it has code
    ├── <Feature>Controller.java
    ├── <Feature>Service.java
    ├── <Feature>Repository.java  # only with persistence
    ├── <Feature>.java            # entity (only with persistence)
    └── dto/  <Feature>Request.java, <Feature>Response.java (records)
src/main/resources/
├── application.yaml              # defaults; secrets via ${ENV_VAR}
├── application-local.yaml        # local overrides (no secrets)
└── db/migration/V1__init.sql     # only with Flyway
```

## Rules

- Constructor injection only (no field `@Autowired`). Fields `final`.
- Controllers: HTTP mapping only; validate with `@Valid` on DTO records (Jakarta
  Validation); never expose entities in the API.
- Services hold business logic; transactions (`@Transactional`) on service methods.
- Centralized errors: `@RestControllerAdvice` returning `ProblemDetail` (RFC 9457);
  domain exceptions mapped there.
- Typed config: `@ConfigurationProperties` records, validated with `@Validated`.
- Actuator: expose only `health` (and `info` if useful) by default.
- Logging: SLF4J via Boot's default Logback; parameterized messages; no secrets.
- JPA: `spring.jpa.open-in-view=false`, `ddl-auto=validate`, schema only through
  migrations; Testcontainers for DB integration tests.
- API base path `/api/v1/...`; plural resource nouns; kebab-case paths.
- Add springdoc-openapi only if API docs are requested. Check that its version is
  compatible with the resolved Boot version.

## Quality tooling

- **Spotless** (`com.diffplug.spotless:spotless-maven-plugin`) with palantir-java-format
  or google-java-format (AOSP style, 4-space), plus `removeUnusedImports` and `importOrder`.
  Bind `check` to `verify`.
- **Checkstyle** (optional, small rule set): naming, unused or star imports, no
  `System.out`. Do not duplicate formatting rules that Spotless already enforces.
- Use the plugin versions current on Maven Central. Look them up; don't guess.

## Testing

- Use the test dependencies Initializr generates (JUnit Jupiter, Mockito, AssertJ).
- Example tests: a plain unit test of the service, and a web slice test of the controller
  (`@WebMvcTest` with a mocked service). Annotation packages moved between Boot
  generations, so import them from the resolved version.
- The generated `contextLoads` test may stay, but it does not count as the example test.

## Starter

`GET /api/v1/info` → `InfoController` → `InfoService`, which reads app name and version
from an `@ConfigurationProperties` record. It shows the controller → service → config
chain with tests. Health comes from Actuator `/actuator/health`.

## Commands

| Purpose | Maven |
|---|---|
| Run (local) | `./mvnw spring-boot:run -Dspring-boot.run.profiles=local` |
| Format / check | `./mvnw spotless:apply` / `./mvnw spotless:check` |
| Test | `./mvnw test` |
| Full verify | `./mvnw verify` |
| Package | `./mvnw -DskipTests package` |
| Smoke | `curl -sf localhost:8080/actuator/health` |

## References

- Spring Boot reference: https://docs.spring.io/spring-boot/reference/
- System requirements: https://docs.spring.io/spring-boot/system-requirements.html
- Spring Initializr: https://start.spring.io/ (API docs: https://github.com/spring-io/initializr)
- Structuring your code: https://docs.spring.io/spring-boot/reference/using/structuring-your-code.html
- Externalized configuration: https://docs.spring.io/spring-boot/reference/features/external-config.html
- Testing: https://docs.spring.io/spring-boot/reference/testing/index.html
- Actuator endpoints: https://docs.spring.io/spring-boot/reference/actuator/endpoints.html
- Spring MVC error responses (ProblemDetail): https://docs.spring.io/spring-framework/reference/web/webmvc/mvc-ann-rest-exceptions.html
- Flyway with Spring Boot: https://docs.spring.io/spring-boot/how-to/data-initialization.html
- Spotless: https://github.com/diffplug/spotless/tree/main/plugin-maven
