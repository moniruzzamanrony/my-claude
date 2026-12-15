# Make the DAS file-number lookup fail cleanly when DAS is down

## Context
`DasAssignmentController.searchFileNumbers` calls DAS with `WebClient...block()` and handles no errors. If DAS fails:
- **DAS refuses connections or returns 4xx/5xx:** `block()` throws `WebClientRequestException` or `WebClientResponseException`. `GlobalResponseEntityExceptionHandler.handleConflict` catches it, logs a full stack trace at ERROR and returns **500 "Something went wrong"**.
- **DAS hangs (slow, network black hole):** the `WebClient` bean (`OAuth2SecurityConfig.java:189`) has no response timeout, so `block()` can wait forever. Each debounced keystroke ties up one Tomcat thread. The browser's `switchMap` cancels its own request but does not free the server thread, so enough of these can **use up the server's request threads**.
- **Frontend:** `HttpErrorInterceptor` runs before the component's `catchError`, so **every failed keystroke shows a red "server internal error" alert**. After that `catchError` returns `[]`. Because `[editable]="!isAtmetisUser"`, **AtMetis users cannot pick a file number and the Continue button stays disabled**. They cannot create sessions until DAS comes back. Non-AtMetis users never call DAS and are not affected.

## Changes
1. **`rms-server/.../controller/DasAssignmentController.java`**
   - Add a `.timeout(Duration.ofSeconds(5))` constant so no request thread waits forever.
   - Wrap the call and map any `WebClientException` or `TimeoutException` to `new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "DAS unavailable")`. The existing `ResponseEntityExceptionHandler` base already turns this into a 503 without logging a stack trace. Log one WARN line instead.
2. **`rms-client/.../service/das-assignment.service.ts`**: send the request with `context: new HttpContext().set(BYPASS_ERROR_INTERCEPTOR, true)` so a typeahead failure stops showing a global alert on every keystroke.
3. **`rms-client/.../views/dashboard/dashboard/dashboard.component.{ts,html}`**: in the existing `catchError`, set a `dasUnavailable` flag and show an inline message under the file-number field (new i18n key `dashboard.dasUnavailable`). Clear the flag on the next successful response.

Open product question (not in scope unless decided): should AtMetis users fall back to free-text entry while DAS is down? Today they stay blocked, which is safe for "validate against DAS" but stops their work.

## Verification
- Point `das.url` at a closed port. Typing in the field should give a 503, one WARN log line, no global alert and the inline message.
- Point `das.url` at a listener that never responds (e.g. `nc -l 9999`). Each request should return 503 after about 5s.
- With DAS up, the typeahead should behave as before.
- `./mvnw spotless:apply` and `npx prettier --write` on the changed files.
