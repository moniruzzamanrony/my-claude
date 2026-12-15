# Plan: Split repo into `frontend/` + `backend/` (NestJS + TypeORM), same repo

## Context
Today the static site sits at the repo root and the API is a single hand-rolled file, `api/server.js` (Node `http` + `mysql2`), serving:
- `GET /api/catalog`: packages/products from `catalog_items`, cached 60 s, with a stale copy served on DB error
- `POST /api/package-request`: lead capture into `package_requests` (honeypot, validation, server-side price snapshot, DB-backed rate limit of 5/IP/10 min and 200/h overall, Maileroo email)

The goal is a clear two-app monorepo (no second repo) where the backend is a structured NestJS app using an ORM (TypeORM, the user's choice). Scope for v1 is **parity only**: the same endpoints and the same JSON contract, so `frontend/assets/js/packages.js` keeps working unchanged. Ports (7001 web, 7002 API), the compose service name `api` and `api.techvius.com` routing all stay the same.

## Target layout
```
techvius.com/
├── frontend/              # git mv of: *.html, robots.txt, sitemap.xml, assets/, vendor/, Dockerfile, .dockerignore
├── backend/               # new NestJS app (replaces api/)
│   ├── src/
│   │   ├── main.ts
│   │   ├── app.module.ts
│   │   ├── config/        env.validation.ts (DB_*, HOST, PORT, CATALOG_TZ, CORS_ORIGINS, TRUST_PROXY, MAILEROO_*, MAIL_*, STATIC_DIR)
│   │   ├── database/      typeorm.config.ts, data-source.ts (CLI), migrations/
│   │   ├── common/        http-exception.filter.ts, response-headers.interceptor.ts, same-origin.guard.ts, client-ip.service.ts, json-body.ts
│   │   ├── catalog/       catalog.module/controller/service.ts, catalog-item.entity.ts, catalog-item.mapper.ts, pricing.ts
│   │   ├── package-requests/ module/controller/service.ts, package-request.entity.ts, dto/create-package-request.dto.ts, normalize.ts
│   │   └── mail/          mail.module.ts, mail.service.ts (Maileroo)
│   ├── test/              unit + e2e (jest + supertest, from the Nest scaffold)
│   ├── Dockerfile, .dockerignore, .env.example, package.json, tsconfig*.json, nest-cli.json
├── docker-compose.yml, deploy.sh, .env.example, README.md
```
The old API is **deleted entirely**: `git rm -r api/` removes `server.js`, `package.json`, `package-lock.json`, `Dockerfile`, `.dockerignore`, `.env.example` and the committed `api/.env`. The root `db/` is also removed, because its SQL moves into TypeORM migrations. Nothing refers to `server.js` afterwards: comments in `packages.js`, `docker-compose.yml`, `.env.example` and the README are updated.

## Steps

### 1. Move the site into `frontend/` (its own commit, history kept via `git mv`)
- `git mv index.html cr-pricing.html privacy-policy.html service-pricing.html robots.txt sitemap.xml assets vendor Dockerfile .dockerignore frontend/`
- Leave `frontend/Dockerfile` and `.dockerignore` contents as they are. The build context becomes `./frontend`, so the same allow-list still applies. Update only the header comment.
- `packages.js` needs no change: `API_BASE` logic is the same.

### 2. Scaffold the NestJS backend
- `npx @nestjs/cli new backend --package-manager npm --skip-git --strict` (Nest 11, Node 22).
- Add deps: `@nestjs/config`, `@nestjs/typeorm`, `typeorm`, `mysql2`, `class-validator`, `class-transformer`, `@nestjs/serve-static` (local dev only).
- Scripts: `start:dev` (`nest start --watch`), `start:prod` (`node dist/main`), `migration:generate`, `migration:run`, `migration:revert` (via `typeorm-ts-node-commonjs -d src/database/data-source.ts`).

### 3. Config and database (TypeORM)
- `ConfigModule.forRoot({ isGlobal: true, validate })`. Fail fast if `DB_USER`/`DB_PASSWORD`/`DB_NAME` are missing, as `server.js:64` does.
- `TypeOrmModule.forRootAsync`: `type: 'mysql'`, `charset: 'utf8mb4'`, `extra: { connectionLimit: 5 }`, `synchronize: false`, `migrationsRun: false`, `dateStrings: ['DATETIME']` so `offer_ends_at` stays a wall-clock string (as `DATE_FORMAT` gave). The mapper then turns `"YYYY-MM-DD HH:MM:SS"` into `"YYYY-MM-DDTHH:MM:SS" + CATALOG_TZ`. Map SSL the same way: `DB_SSL=verify` → `{}`, `required` → `{ rejectUnauthorized: false }`.
- Entities mirror the existing tables column for column:
  - `CatalogItem` → `catalog_items`: enums `item_type` and `media_type`; `highlight`/`active` tinyint with a boolean transformer; `regular_price`/`offer_price` unsigned int, nullable.
  - `PackageRequest` → `package_requests`: `status` enum, default `'new'`; `created_at` `CreateDateColumn`.
- Migrations replace `db/*.sql`:
  - `InitialSchema`: raw `CREATE TABLE IF NOT EXISTS` for both tables, so it is a no-op on the existing prod DB.
  - `SeedCatalog`: the two rows, inserted with `INSERT IGNORE`.
  - Run them manually with an admin DB user. The runtime user `techvius_web` has only SELECT/INSERT, and the app never runs migrations on boot. Document this in the README.

### 4. Port behaviour from `api/server.js` (the logic carries over, now in Nest structure)
| server.js | Nest home |
|---|---|
| `toCatalogItem`, `KIND_LABELS` (L244–272) | `catalog/catalog-item.mapper.ts` |
| `fetchCatalog`, `cachedCatalog` 60 s + stale fallback + in-flight dedupe (L274–302) | `CatalogService.getCached()` / `getFresh()` using `Repository<CatalogItem>.find({ where: { active: true }, order: { sortOrder: 'ASC', id: 'ASC' } })` |
| `findActiveItem`, `currentPrice` (L305–318) | `catalog/pricing.ts` (pure functions, unit tested) |
| `isRateLimited`, `saveRequest` (L322–343) | `PackageRequestsService` via repository `count` with `MoreThan(...)`, or a QueryBuilder with `NOW() - INTERVAL` (keep DB time), and `save` |
| `normalizeName`, `normalizePhone` (L228–240) | `package-requests/normalize.ts` |
| Maileroo `sendRequestEmail`, `parseAddress`, `escapeHtml`, `localTime` (L347–405) | `MailService`, fire-and-forget after save, errors only logged |
| `isTrustedPeer`, `clientIp` (X-Real-IP, TRUST_PROXY BlockList + DNS) (L133–175) | `common/client-ip.service.ts` (copied as is; do **not** use Express `trust proxy`, which reads X-Forwarded-For) |
| CORS (`applyCors`, preflight) | `app.enableCors({ origin: (o, cb) => cb(null, allowed(o)), methods: 'GET,POST,OPTIONS', allowedHeaders: 'Content-Type', maxAge: 86400 })` |
| Origin check on POST (L199–206) | `SameOriginGuard` on the POST route → 403 `Forbidden.` |
| 415 / 413 (4 KB) / 400 invalid or non-object JSON | `json-body.ts`: a raw `express.json({ limit: '4kb', strict: true })` with custom error mapping, plus a content-type check in the guard. The filter maps body-parser errors to the same messages |
| `{ok:false,error}` errors and a generic 500 message | `HttpExceptionFilter` (global) |
| `nosniff` + `Cache-Control: no-store` | Global interceptor (or `app.use` middleware) |
| 405 + `Allow` for wrong methods | `@All()` fallback handlers in each controller that throw 405 |
| `STATIC_DIR` dev mode | `ServeStaticModule.forRootAsync` registered only when `STATIC_DIR` is set, excluding `/api/*` |
| Timeouts and graceful shutdown | `server.requestTimeout/headersTimeout = 10_000` on `app.getHttpServer()`; `app.enableShutdownHooks()` |

- `POST /api/package-request` flow, same order as now:
  1. If the honeypot is set → 200 with the success message.
  2. Validate the name, then the phone → 422 with the same messages.
  3. Fetch the catalog **fresh** → 422 `This package is no longer available.`
  4. Check the rate limit → 429.
  5. Save, send the email without awaiting it, return 201.
  The DTO stays permissive (`@IsOptional() @IsString()`), and the service applies normalization so the error order and texts match the current API.
- `main.ts`: global prefix `api`; listen on `HOST` (default 127.0.0.1) and `PORT` (default 7002); log the same startup lines.

### 5. Docker, compose, deploy
- `backend/Dockerfile`: multi-stage `node:22-alpine`. The build stage runs `npm ci` and `npm run build`. The runtime stage runs `npm ci --omit=dev`, copies `dist/`, sets `ENV HOST=0.0.0.0 PORT=7002`, `USER node`, `CMD ["node","dist/main.js"]`.
- `backend/.dockerignore`: `node_modules`, `dist`, `.env`, `*.env`, `test`, `Dockerfile`.
- `docker-compose.yml`: `web.build: ./frontend`, `api.build: ./backend`. The service name `api`, ports, env and healthcheck (`/api/catalog`) stay the same.
- `deploy.sh`: change the `--exclude='./api/.env'` exclude and the safety-net regex to `./backend/.env`; add `--exclude='dist'`. Nothing else changes.
- `backend/.env.example`: copied from `api/.env.example`, with `STATIC_DIR=../frontend`.
- `.gitignore`: add `dist/`.

### 6. Docs
- README: new tree; local dev becomes `cd backend && npm i && npm run start:dev`; migration commands replace "run db/*.sql"; replace every `api/` path with `backend/` or `frontend/`.

## Verification
1. `cd backend && npm run build && npm run lint && npm test`. Unit tests cover the mapper (offer TZ suffix, video vs image), `currentPrice` (live, expired and no-end offers), `normalizeName`/`normalizePhone`, and the ClientIp trust rules.
2. Contract check, without the old server: before deleting `api/`, save `curl -s localhost:7002/api/catalog | jq -S` to the scratchpad as a snapshot, if the old API is running locally. Afterwards, diff the new API's output against that snapshot; it must be empty. Otherwise, check the shape against what `packages.js` reads: `id, name, type, tagline, features[], image|video+poster, logo, badge, highlight, currency, regularPrice, offerPrice, offerEndsAt, priceLabel, url, ctaLabel`.
3. curl matrix on `POST /api/package-request`:
   - 201 when valid; a row is saved with `price_snapshot`.
   - 200 with the honeypot set; no row is saved.
   - 422 for a bad name, a bad phone, or an unknown slug.
   - 415 for a non-JSON content type.
   - 413 for a body over 4 KB.
   - 400 for malformed JSON or an array body.
   - 403 for a foreign `Origin`.
   - 429 on the 6th request within 10 minutes.
   - `OPTIONS` returns the CORS headers for an allowed origin.
   - `GET` on the POST route returns 405 with `Allow`.
4. `npm run migration:run` against an existing DB: a no-op, with only the `migrations` table created.
5. `docker compose --env-file .env.local up -d --build`: both containers become healthy. `http://localhost:7001` shows the Packages cards, and the Request modal submits successfully.
6. Dev mode: with `STATIC_DIR=../frontend`, `http://localhost:7002` serves the site and the API on one port.

## Commits (on current `backend` branch)
1. `Move static site into frontend/`: git mv only, plus Dockerfile, compose, deploy and README path updates.
2. `Replace api/server.js with NestJS + TypeORM backend`: `git rm -r api/ db/`, then add `backend/`.

Note: `api/.env`, `.env`, `.env.local` and `.deploy.env` are currently **tracked in git** even though `.gitignore` lists them. Untracking them (`git rm --cached`) is part of this change. Any credentials in them stay in git history and should be rotated; tell the user.
