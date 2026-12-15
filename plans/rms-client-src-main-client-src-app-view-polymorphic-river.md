# Validate the dashboard file-number input against the DAS format

## Context
DAS formats file numbers as `YY.NNNNN`, with an optional `.sub` suffix (`getFormattedFileNo()`): for example `25.00123` or `25.00123.2`. Today the dashboard input only checks a minimum length of 2, and the typeahead searches DAS from 2 characters. The server now rejects queries shorter than 3 characters (`@Size(min = 3)`).

Wanted behaviour:
- **Search:** start once the user has typed the year prefix, e.g. `23.` (3 characters). Typing `23` alone does not search.
- **Validation:** the input is valid only when it matches the full DAS format.

## Changes

### 1. `views/dashboard/dashboard/dashboard.component.ts`
- Replace `fileNumberMinLength` with one regex. The input's `[pattern]` validator and the search check both use it. It matches the DAS format, and also any partly typed value from the year prefix on (`23.`, `23.001`, `23.00123.`):
  ```ts
  /** DAS file number (YY.NNNNN[.sub], e.g. 25.00123.2), also matched while partly typed from "25." on */
  readonly fileNumberPattern = /^\d{2}\.(\d{0,4}|\d{5}(\.\d*)?)$/;
  ```
  `[pattern]` takes a `RegExp` as is. The regex has no `g` flag, so `test()` has no state between calls.
- In `searchFileNumbers`, replace `query.length < this.fileNumberMinLength` with `!this.fileNumberPattern.test(query)`. The shortest match is `23.` (3 characters), which also meets the server's `@Size(min = 3)`.
- The field counts as valid while partly typed (e.g. `23.`). A complete file number is still required, because the session buttons are enabled only after a DAS file number is picked (`isFileNumberFromDas`). DAS only returns complete numbers.

### 2. `views/dashboard/dashboard/dashboard.component.html` (input at ~297)
- Replace `[minlength]="fileNumberMinLength"` with `[pattern]="fileNumberPattern"`.
- Replace the minlength `<small>` block with a pattern block: `*ngIf="fileNumberInput.errors?.pattern && fileNumberInput.touched"`, translated through `error.validation.fileNumberFormat`.
- Keep `required`, `maxlength`, the red border, the session-button disabling and the "select from DAS" hint. They read `fileNumberInput.invalid` and `.valid`, so the pattern is picked up automatically.
- The copy-session modal's `newFileNumberInput` (`minlength="4"`) stays as it is.

### 3. `assets/i18n/en.json` and `nl.json`, under `error.validation`
- en: `"fileNumberFormat": "{{field}} must have the format YY.NNNNN, e.g. 25.00123"`
- nl: `"fileNumberFormat": "{{field}} moet het formaat JJ.NNNNN hebben, bijv. 25.00123"`

`error.validation.minLength` stays in both files because the copy-session modal still uses it.

### 4. RMS API: `rms-server/.../controller/DasAssignmentController.java`
- Replace `@Size(min = 3)` with the same rule, then swap the import to `jakarta.validation.constraints.Pattern`:
  ```java
  @RequestParam(ApiParameters.FILE_NUMBER) @Pattern(regexp = FILE_NUMBER_QUERY_PATTERN) String fileNumberQuery
  ```
  ```java
  /** DAS file number (YY.NNNNN[.sub]), also matched while partly typed from "25." on. */
  private static final String FILE_NUMBER_QUERY_PATTERN = "\\d{2}\\.(\\d{0,4}|\\d{5}(\\.\\d*)?)";
  ```
  `@Pattern` matches the whole string, so the regex needs no `^…$`. A query that doesn't match gets a 400 from Spring's built-in method validation, through `ResponseEntityExceptionHandler`. That covers the old 3-character minimum (shortest match `23.`), so `@Size` goes.

### 5. DAS API (`/Volumes/Workspaces/Office/das/app`, separate repo)
- `das-web/pom.xml`: add `spring-boot-starter-validation`. Bean Validation isn't on the classpath there yet.
- `das-web/.../controller/AssignmentController.java` `searchFileNumbers` (~line 299): add the same `FILE_NUMBER_QUERY_PATTERN` constant and `@Pattern(regexp = FILE_NUMBER_QUERY_PATTERN)` on `fileNumberQuery`.
  - Spring Boot 3.5.14 checks the constraint on its own, so no `@Validated` is needed. `RestExceptionHandler` doesn't catch `HandlerMethodValidationException`, so Spring's `DefaultHandlerExceptionResolver` returns a 400.
  - `AssignmentRetrievalServiceImpl.searchFormattedFileNumbers` already strips whitespace and treats blank as empty; it stays as it is. A blank query now gets a 400 before it reaches the service.
- Format with Spotless and compile `das-web`.

## Verification
- RMS: `./mvnw -pl rms-server compile spotless:check`. DAS: `./mvnw -pl das-web -am compile` and `spotless:check`.
- `curl` (with a token) to DAS `/api/assignments/file-numbers?fileNumber=23` → 400; `?fileNumber=23.` → 200 with a list. The same two checks against RMS's `/das-assignments/file-numbers`.
- `npx prettier --check` on the changed client files; `ng build` compiles.
- In the app (dashboard → Session tab, Network tab open):
  - `23`: no request to `/das-assignments/file-numbers`
  - `23.`: one request after the 300 ms debounce; suggestions appear
  - `abc` or `23.001234`: no request; after blur, the format message shows
  - choose `25.00123` from the list: input valid, session buttons enabled
  - type `25.00123` by hand without choosing it: valid format, but the "select from DAS" hint shows and the buttons stay disabled (unchanged behaviour)
