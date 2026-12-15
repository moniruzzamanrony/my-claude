# Email every server ERROR to techvius29@gmail.com

## Context
Today server errors only go to the log, so a developer has to dig through the logs to find them. The goal is that every error on the server (a failed request, a scheduler job, a Kafka listener, an async task) sends an email to **techvius29@gmail.com** with enough detail to fix it without opening the logs.

Everything in the app already logs failures at `ERROR` (`GlobalExceptionHandler.handleException`, Spring's scheduled-task error handler, the Kafka `DefaultErrorHandler`, the `@Async` catch blocks). The most complete hook is the **logging layer**: a Logback appender on the ROOT logger that receives every `ERROR` event, no matter where it came from. Client 4xx errors are logged at `WARN`, so they are not emailed.

There's no SMTP server, only Maileroo (`shared/mail/MailService`). So the appender sends through `MailService` instead of Logback's SMTPAppender, which would need a new mail dependency and SMTP credentials.

## Design

### New package `xyz.kothaai.backend.shared.erroralert`

**`ErrorAlertMailAppender extends AppenderBase<ILoggingEvent>`** (Logback appender)
- Only `ERROR`-level events go through.
- **No feedback loop:** skips events from `xyz.kothaai.backend.shared.mail.*`, `xyz.kothaai.backend.shared.erroralert.*` and `com.maileroo.*`. Otherwise a failed alert send, which itself logs an ERROR in `MailService.send`, would trigger another alert.
- **Captured on the logging thread** (before handing off): timestamp, logger, thread, formatted message, full stack trace (`ThrowableProxyUtil.asString`, including causes), MDC. If a request is in progress, it also captures the HTTP method, URI and query string, client IP and User-Agent (`RequestContextHolder`), plus the authenticated principal name (`SecurityContextHolder`). Bodies and headers are never captured, because they can hold tokens and passwords.
- **Duplicate suppression:** the fingerprint is logger + exception class + first frame of the stack trace (or the message template if there's no exception). The same fingerprint is mailed at most once per `dedupe-window` (default 10 min). The next email for it says "occurred N more times since last alert", so an outage like a dropped DB connection doesn't flood the inbox.
- **Hourly cap:** at most `max-per-hour` emails (default 30). Events over the cap are counted and reported in the next email.
- **Async send:** emails are sent on a virtual thread, so a 30s Maileroo call never blocks the request or job that logged the error. `append` never throws.

**`ErrorAlertMailBody`** (small builder) builds the HTML email from the captured event. Every value is passed through `HtmlUtils.htmlEscape`, because messages and URIs can contain user input. The stack trace goes in a `<pre>` block. Subject: `[KothaAI <profile>] <ExceptionSimpleName>: <message, cut to 120 chars>`. Header: environment, host, time (in `application.timezone`). It doesn't use a `mail/*.html` template, because the layout is a developer report, not a customer email (`MailTemplates` also doesn't escape values).

**`ErrorAlertMailConfig`** (`@Configuration`)
- Reads `application.error-alerts.*`. If `enabled` is true, on `ApplicationReadyEvent` it creates the appender, gives it `MailService`, the recipient, the limits and the active profile, starts it, and attaches it to the ROOT logger (`LoggerContext.getLogger(Logger.ROOT_LOGGER_NAME)`).
- `@PreDestroy` detaches and stops the appender.
- Attaching it in code instead of in `logback-spring.xml` lets the appender use the `MailService` Spring bean directly, with no static holder. It's still configured from the yml.
- Errors logged before the app is ready (startup failures) aren't covered, because `MailService` doesn't exist yet. Those already show up in the deploy and boot logs.

### Config (`application.yml` / profile files)
```yaml
application:
  error-alerts:
    enabled: false
    recipient: techvius29@gmail.com
    dedupe-window: 10m
    max-per-hour: 30
```
- `application-prod.yml`: `error-alerts.enabled: true`.
- Dev stays disabled: local errors would otherwise email the team, and dev usually has no Maileroo key anyway.

### Files
- new: `src/main/java/xyz/kothaai/backend/shared/erroralert/ErrorAlertMailAppender.java`
- new: `src/main/java/xyz/kothaai/backend/shared/erroralert/ErrorAlertMailBody.java`
- new: `src/main/java/xyz/kothaai/backend/shared/erroralert/ErrorAlertMailConfig.java`
- edit: `src/main/resources/application.yml`, `src/main/resources/application-prod.yml`
- reuse: `shared/mail/MailService.send(to, subject, html)`, which never throws and returns false on failure
- No new dependencies: Logback comes with spring-boot-starter.

## Verification
- `./mvnw -q compile` (don't boot locally, because the schedulers make live Meta/Gemini calls).
- After deploying to prod: call an endpoint that throws (or watch for the next real ERROR). Check that techvius29@gmail.com gets one email with the request, user and stack trace, and that repeats within 10 min are folded into the next email instead of each being sent.
