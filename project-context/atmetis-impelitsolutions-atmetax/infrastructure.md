# Infrastructure
Verified 2026-12-15. Observed / high unless noted. Secrets intentionally not reproduced.

## Build
- Maven wrapper 3.9.6 (`app/.mvn/wrapper/maven-wrapper.properties`); parent `app/pom.xml` (modules `server`, `client`).
- Maven profiles `dev` (default) / `stage` / `production` set `spring-profile`, filtered into `spring.profiles.active=@spring-profile@` (`R/application.properties:5`) — profile baked at build time, overridable by env.
- Client module: frontend-maven-plugin installs Node v20.11.0, `npm install` (initialize), Angular build (package; `dev` profile → development configuration, unoptimised), Karma (install). Output → `app/client/src/main/resources/static` (git-ignored).
- Local dev: `cd app && ./mvnw clean install` then `./mvnw -f ./server spring-boot:run`; frontend `ng serve` on 4200 with proxy `/api`, `/oauth2`, `/logout` → 8082 (`FE/proxy.conf.dev.json`). Requires local MySQL + AtmetisConnect on 9090.

## Docker (`app/Dockerfile`)
- Builder `eclipse-temurin:25-jdk-noble` + Firefox (for Karma during `install`); `./mvnw clean install -Dspotless.check.skip` (no `-P` → dev Maven profile); Spring Boot layertools.
- Runtime `eclipse-temurin:25-jre-noble`, non-root user `spring`, `JarLauncher`, `EXPOSE 8082`. No HEALTHCHECK. JVM memory flags commented out.

## CI (`.gitlab-ci.yml`)
- `test`: `./mvnw test` in `eclipse-temurin:25-jdk-jammy`, all branches.
- `build-image`: buildx multi-arch (amd64+arm64) → `registry.gitlab.com/atmetis-impelitsolutions/atmetax/<branch>:<sha>` and `:latest`, only `main`/`develop`.
- No deploy stage; deploy is manual `docker pull` + `docker run --network=host --env-file=env --volume logs:/home/spring/logs` (`README.md:102-114`).

## Profiles / config
| Profile | Notes |
|---|---|
| base | port 8082, session timeout 12h, OAuth2 registration `atmetax-reg` (provider `atmetis-connect`, scopes openid/profile/email/organization/roles), ddl-auto update, Liquibase off, SMTP relay port 25, feedback recipients |
| dev | issuer `http://localhost:9090`, MySQL localhost root, `atmetax.db.initialize=true`, SQL logging, livereload 35731 |
| stage | issuer `https://developauth.atmetis.nl` |
| production | issuer `https://auth.atmetis.nl` |
Stage/prod secrets injected by env file on server (Spring relaxed binding). **Committed secrets exist in base/dev properties** (see `known-issues.md` KI-6).

## Logging (`R/logback-spring.xml`)
Console + rolling file `./logs/atmetax-application.log` (daily/10 MB, 90 days, 1 GB cap); stage/prod add SMTP appender e-mailing every ERROR; `nl.atmetis.atmetax` at DEBUG in stage/prod.

## Ports
8082 app · 4200 ng serve · 35731 livereload · 3306 MySQL · 9090 local AtmetisConnect.

## Observability
No actuator, no health endpoint, no metrics/APM.
