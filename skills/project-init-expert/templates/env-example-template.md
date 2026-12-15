# `.env.example` template

Create `.env.example` only when the project reads environment variables. Every variable
the code reads must appear here with a **placeholder, never a real value**, plus a comment.
Make sure `.env` is in `.gitignore` and `.env.example` is not.

```dotenv
# ── Application ─────────────────────────────────────────────
# Runtime environment: local | test | staging | production
APP_ENV=local
# HTTP port the server listens on
PORT={{8080 | 8000 | 3000}}

# ── Database (only if a DB is configured) ──────────────────
# Connection URL. Use a local dev DB; never point at production.
DATABASE_URL={{postgresql://app:app@localhost:5432/app}}

# ── Security (only if auth is configured) ──────────────────
# Secret used to sign tokens. Generate with: openssl rand -base64 32
JWT_SECRET=change-me

# ── External services (only those actually used) ───────────
# {{SERVICE}}_API_KEY=

# ── Client-exposed (frontend only) ─────────────────────────
# WARNING: {{VITE_ | NEXT_PUBLIC_ | EXPO_PUBLIC_}} values are bundled into the client and are PUBLIC.
{{PREFIX}}API_BASE_URL=http://localhost:8080
```

Stack notes:

- Spring Boot: reference variables in `application.yaml` as `${DATABASE_URL}`. Boot does
  not read `.env` by itself, so document `export $(grep -v '^#' .env | xargs)`, or use
  `spring.config.import` with an optional local file, or the IDE run config.
- FastAPI: `pydantic-settings` reads `.env` through `model_config = SettingsConfigDict(env_file=".env")`.
- Vite / Next.js / Expo read `.env` files natively; only prefixed variables reach the client.
- Android: there is no `.env`. Put build-time values in `local.properties` or
  `gradle.properties` (git-ignored if secret) and expose them via `buildConfigField`.
  Never ship secrets in an APK.
