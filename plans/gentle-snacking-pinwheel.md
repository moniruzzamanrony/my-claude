# Extract DasAssignmentService from DasAssignmentController

## Context
`DasAssignmentController` currently makes the OAuth2 `WebClient` call to DAS itself. That puts business logic in the controller. The user wants it moved into a `DasAssignmentService` in **rms-service**, following that module's interface + impl convention (e.g. `DasImportAssignmentMappingService` / `impl/DasImportAssignmentMappingServiceImpl`). The controller should end up only delegating.

## Changes (4 files)

### 1. `app/rms-service/pom.xml`: add 2 dependencies
`rms-service` has no `WebClient` or OAuth2-client classes yet. Add the plain artifacts (not starters, so no auto-config moves into the service module). Their versions come from the Boot 3.5.14 parent. This matches how `spring-webmvc` is already declared there:
```xml
<dependency>
  <groupId>org.springframework</groupId>
  <artifactId>spring-webflux</artifactId>
</dependency>
<dependency>
  <groupId>org.springframework.security</groupId>
  <artifactId>spring-security-oauth2-client</artifactId>
</dependency>
```
The `WebClient` bean stays in `rms-server`'s `OAuth2SecurityConfig` and is injected at runtime.

### 2. New `app/rms-service/src/main/java/nl/atmetis/rms/service/DasAssignmentService.java`
```java
public interface DasAssignmentService {
  List<String> searchFileNumbers(String fileNumberQuery);
}
```

### 3. New `app/rms-service/src/main/java/nl/atmetis/rms/service/impl/DasAssignmentServiceImpl.java`
`@Service @RequiredArgsConstructor`. It moves over from the controller, unchanged:
- the class Javadoc ("DAS only accepts machine (client_credentials) tokens")
- the `DAS_FILE_NUMBER_SEARCH_PATH` and `RMS_MACHINE_CLIENT` constants
- `@Value("${das.url}") dasUrl`
- the `WebClient webClient` field
- the `webClient.get()…attributes(clientRegistrationId(RMS_MACHINE_CLIENT))…block()` call

`ApiParameters` is in `rms-server`, so the service can't see it. Add `/** Query parameter name DAS expects for the file number search. */ private static final String DAS_FILE_NUMBER_PARAM = "fileNumber";`. This is DAS's parameter name, which is a separate thing from RMS's own API parameter. Every field keeps a short doc comment (CLAUDE.md).

### 4. `app/rms-server/src/main/java/nl/atmetis/rms/controller/DasAssignmentController.java`: thin
- Inject `private final DasAssignmentService dasAssignmentService;` (with a doc comment) in place of `WebClient`, `dasUrl` and the constants.
- `searchFileNumbers(@RequestParam(ApiParameters.FILE_NUMBER) String fileNumberQuery)` → `return dasAssignmentService.searchFileNumbers(fileNumberQuery);`
- Remove the imports that are no longer used (`clientRegistrationId`, `Value`, `ParameterizedTypeReference`, `WebClient`). Change the class Javadoc to "Exposes DAS assignment lookups to the RMS client."

No changes to the frontend, properties or `OAuth2SecurityConfig`. The endpoint URL and response stay the same.

## Verification
1. `cd app && mvn -q -pl rms-service,rms-server -am spotless:apply compile` (format + compile both modules).
2. `mvn -pl rms-server -am test` to check nothing else breaks.
3. Manual: run rms-server with the `dev` profile and DAS on :8081. Type 4 or more characters in the dashboard's new-session file-number field and check that suggestions still appear (`GET /api/dasAssignments/fileNumbers?fileNumber=…` → 200).
