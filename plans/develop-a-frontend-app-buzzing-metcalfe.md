# Plan: TechViUs Studio — Next.js frontend + the backend features it needs

## Context
The Spring Boot API (Phases 1–4) can only be driven through Swagger or curl. The user wants a web app with an
eye-catching design that can do everything from the UI:
- create and track jobs;
- approve during generation, with the approval gates chosen per job in the brief form;
- review every asset;
- generate API keys.

Decisions made with the user:
| Topic | Decision |
|---|---|
| Job list | New `GET /api/v1/videos` (paged, per client) |
| Auth | Login with an API key. It is stored in an encrypted httpOnly cookie, and a Next.js server proxy adds `X-API-Key`; browser JS never sees it |
| Location | **New separate project `/Volumes/Workspaces/TechVius/techvius-video-generator-admin-ui`** (its own git repo, Dockerfile and compose file). Backend changes (B1–B3) stay in `techvius-video-generator` |
| Approval gates | Concept (existing) + **script** + **storyboard**, each on/off per job. Script and storyboard: Approve or Regenerate with notes |
| API keys | Stored in the database. An admin console creates clients and keys; each client manages its own keys. Env `API_KEYS` stays as the bootstrap |
| Design | Dark cinematic studio: near-black, glass panels, violet→cyan gradients, glowing live progress, light mode available |

Following the saved preference ("no need write test"), I add no new tests. I only update existing tests that
break when a signature or rule changes.

Work goes phase by phase (B1→B3, then F1→F4). I stop after each phase to report.

---

## B1 — Backend: job list + `/me`
- `GET /api/v1/videos?status=&page=0&size=20` (size ≤ 50) in `VideoGenerationController`.
  - `VideoGenerationJobRepository`: a JPQL constructor projection on `clientId` (optional `status`), ordered
    by `createdAt DESC`. It does not read the jsonb `request_payload`. The existing index V2
    `idx_job_client_created` covers it.
  - New DTOs: `JobSummaryResponse` (jobId, productName, videoType, durationSeconds, aspectRatio,
    resolution, language, status, currentStage, progressPercent, errorCode, createdAt, updatedAt,
    finishedAt) and `PageResponse<T>` (items, page, size, totalItems, totalPages).
  - `VideoJobService.list(...)` uses the existing `read(...)` helper.
- `GET /api/v1/me` → `{clientId, displayName, admin, keyId, keySource: DATABASE|ENVIRONMENT}`. The UI uses it
  for the login check and to decide which menu items to show.
- **Security fix:** `src/main/resources/application.yml:617` commits a default Gemini key
  (`${GEMINI_API_KEY:AQ.Ab8…}`). Change it to `${GEMINI_API_KEY:}`. **The user must rotate the key**
  (it is in git history).

## B2 — Backend: API key management (ADR 0009)
- **Flyway `V6__api_clients_and_keys.sql`:**
  - `api_client` (client_id PK, display_name, is_admin, created_at, created_by, disabled_at);
  - `api_key` (id uuid PK, client_id FK, name, display_prefix, key_hash bytea UNIQUE, created_at,
    created_by, last_used_at, revoked_at), with an index on `client_id`.
- **Key format:** `tvk_` + 32 bytes from `SecureRandom`, base64url. Only the SHA-256 hash is stored
  (same approach as today, ADR 0005). The raw key is returned once, at creation. `display_prefix` holds the
  first 8 characters, shown in the UI.
- **`ApiKeyRegistry.authenticate`** checks env entries first (unchanged, constant-time), then looks up the
  hash in the DB. A key is rejected if it is revoked or its client is disabled.
  - `last_used_at` is updated with a conditional UPDATE, only when the stored value is older than 5 min, so
    requests don't cause a write each time.
  - `ApiClient` becomes `(clientId, admin, keyId)`. The filter grants `ROLE_API_CLIENT`, plus `ROLE_ADMIN`
    for admins.
- **Bootstrap:** env keys keep working. New `ADMIN_CLIENTS` (default `local`) names the env clients that
  are admins. Startup still fails if `API_KEYS` is empty, so there is always a way in.
- **Endpoints:**
  - Self-service:
    - `GET /api/v1/keys` lists my keys (no secrets);
    - `POST /api/v1/keys {name}` returns `{key, ...}` once;
    - `DELETE /api/v1/keys/{id}` revokes a key. Revoking the key currently in use returns
      `409 CANNOT_REVOKE_CURRENT_KEY`.
  - Admin (`/api/v1/admin/**`, `hasRole("ADMIN")` in `SecurityConfig`):
    - `GET /clients` lists DB clients and env clients; env clients are flagged read-only;
    - `POST /clients {clientId, displayName, admin}` creates a client and its first key, returned once.
      An id already used by an env client is rejected;
    - `PATCH /clients/{id} {disabled}` disables or enables a client;
    - `GET/POST /clients/{id}/keys` and `DELETE /clients/{id}/keys/{keyId}` manage that client's keys.
- New code lives in `security/` and `controller/ApiKeyController`, `controller/AdminController`.
  Entities and repositories follow the existing patterns.
- Errors use the existing RFC 9457 `problem(...)` helper with stable codes (`CLIENT_EXISTS`,
  `KEY_NOT_FOUND`, …).

## B3 — Backend: script and storyboard approval gates (ADR 0010)
- **Request:** new optional `GenerateVideoRequest.scriptApprovalRequired` and
  `storyboardApprovalRequired` (default false). `approvalRequired` keeps its meaning (the concept gate).
  Old stored payloads lack the fields and read as false, so `SCHEMA_VERSION` stays 1.
- **Statuses:** new `WAITING_FOR_SCRIPT_APPROVAL` (25 %) after `GENERATING_SCRIPT`, and
  `WAITING_FOR_STORYBOARD_APPROVAL` (35 %) after `GENERATING_STORYBOARD`, both `Kind.WAITING` and placed in
  enum order. `status` is `VARCHAR(40)` with no CHECK constraint, so the schema does not change for these.
- **`JobStatus.canTransitionTo`:**
  - the default forward rule excludes all three WAITING states;
  - explicit rules: script stage → script gate; script gate → storyboard stage (approve) or → script stage
    (revise); storyboard stage → storyboard gate; storyboard gate → next applicable stage (approve) or →
    storyboard stage (revise).
- **`PipelinePlan.nextAfter`** enters each gate when the request asks for it, like the existing concept
  gate. On approve, it continues with `nextAfter(stage)` without the gate.
- **Revisions:**
  - V6 adds `script_revision_notes` and `storyboard_revision_notes` to `video_generation_job`.
  - `ScriptGenerationService` / `StoryboardService` add `{{previousVersion}}` and `{{revisionNotes}}` to
    `script.user.md` / `storyboard.user.md`; both are empty on the first run.
  - Each revise creates a new version, which the existing version columns already support.
  - New `app.pipeline.max-revisions` (default 3 per gate) limits cost; `409 REVISION_LIMIT_REACHED` once it
    is used up.
- **Endpoints** (`VideoGenerationController`):
  - `POST /{id}/script/approve`
  - `POST /{id}/script/revise {notes}` (1–2000 characters)
  - `POST /{id}/storyboard/approve`
  - `POST /{id}/storyboard/revise {notes}`
  - Wrong state → `409 NOT_WAITING_FOR_SCRIPT_APPROVAL` / `NOT_WAITING_FOR_STORYBOARD_APPROVAL`.
- **`JobStatusResponse`** gains `approvalGates {concept, script, storyboard}` so the UI can draw the right
  stepper.
- README: API table, the new request fields, `ADMIN_CLIENTS`, and the key-management section.

---

## F1 — Frontend foundation (`/Volumes/Workspaces/TechVius/techvius-video-generator-admin-ui`)
Scaffold it with `pnpm create next-app@16.5` (TypeScript, App Router, `src/`, Tailwind, ESLint), then run
`git init`. There is no commit until the user asks for one.
**Stack** (checked with `npm view` on 2026-12-07):
- Next.js 16.5 (App Router, TS strict, `output: "standalone"`), Tailwind CSS 4.3, shadcn/ui (Radix);
- `motion` for animation, which respects `prefers-reduced-motion`; lucide icons; sonner toasts;
- TanStack Query 5, react-hook-form + zod, iron-session, pnpm.

Before writing the request-interception file, I'll check Next 16's official docs to see whether it is
`proxy.ts` or `middleware.ts`.

**Design system** (`src/app/globals.css` `@theme` tokens):
- Base and panels:
  - base `#07070B` with a faint animated aurora (violet/cyan radial blurs) behind the app;
  - glass panels: `bg-white/[0.04]`, `backdrop-blur-xl`, `border-white/10`, inner highlight.
- Colours:
  - accent gradient violet-500 → fuchsia-500 → cyan-400, used on primary buttons, active nav, focus rings
    and progress bars (a shimmering sweep while a stage runs);
  - status colours: running = cyan pulse, waiting = amber glow ("Your approval needed"),
    completed = emerald, failed = rose, cancelled = zinc.
- Type: Geist Sans and Geist Mono via `next/font`, plus Noto Sans Bengali so Bangla concepts and scripts
  render correctly.
- Light mode through `next-themes` (cinematic dark is the default). Contrast meets WCAG AA. Keyboard focus
  is visible.

**Auth and BFF proxy:**
- Server env: `API_BASE_URL`, `SESSION_SECRET` (≥ 32 chars).
- `/login`: a full-bleed aurora hero and a glass card with an API-key field (show/hide).
  - A server action calls `GET /api/v1/me`. On 200 it stores `{apiKey, clientId, admin}` in an
    iron-session cookie (httpOnly, `Secure` in production, `SameSite=Lax`, 7 days).
  - On 401 it shows an inline error.
- Logout destroys the session. The route guard redirects to `/login` when there is no session.
- **`app/api/backend/[...path]/route.ts`** (Node runtime, `force-dynamic`) for GET/POST/PATCH/DELETE:
  - only paths under `v1/` are allowed;
  - only `Content-Type`, `Idempotency-Key`, `Range`, `If-None-Match` and `Accept` are forwarded, and
    `X-API-Key` is added;
  - bodies are streamed back unbuffered: SSE (`X-Accel-Buffering: no`) and MP4/WAV range responses (206,
    `Content-Range`, `ETag`, `Content-Disposition`);
  - `request.signal` is passed on, so closing a tab ends the SSE upstream;
  - mutating methods require a same-origin `Origin` header (CSRF);
  - an upstream 401 clears the session.

  `<video>`, `<audio>` and `EventSource` cannot send headers, so this proxy is required anyway.
- **API layer:**
  - `src/lib/api/types.ts` mirrors every Java DTO and enum as TS types: the 30 `PrebuiltVoice` names with
    their character, aspect/resolution labels, and the `JobStatus` order including the new gates;
  - `client.ts` is a typed fetch wrapper. Problem details become
    `ApiError {status, code, detail, errors[]}`;
  - `src/lib/domain/job-status.ts` holds stage order, labels, terminal/active helpers, and which tabs unlock
    at which stage.
- **Shell:**
  - collapsible glass sidebar: Dashboard, New video, API keys, Admin (admin only), with a client badge and
    logout;
  - top bar with a theme toggle;
  - `error.tsx`, `not-found.tsx`, loading skeletons with shimmer.

## F2 — Jobs: dashboard and brief form
- **Dashboard `/jobs`:**
  - stat tiles (in progress / waiting for you / completed / failed);
  - an "Action needed" strip for jobs in any WAITING state;
  - a job grid or table (toggle) with status badges and gradient progress bars;
  - status filter chips, pagination, and an empty state with a big "Create your first video" CTA;
  - refreshes every 5 s while any listed job is active.
- **New video `/jobs/new`:** a multi-step wizard with a live summary side panel.
  - Steps: Product → Brand → Video → Actor → Audio → Approvals & review.
  - A zod schema mirrors the bean-validation limits:
    - lengths;
    - features/benefits ≤ 20;
    - imageUrls ≤ 6, https only, with thumbnail previews;
    - colors ≤ 6 `#RRGGBB` with swatch pickers;
    - duration preset chips 10/20/30/60 or custom 5–120;
    - actor `origin` required, and `customOrigin` when it is OTHER;
    - voice-over needs gender or voiceName;
    - at least one of voice-over or music;
    - BCP-47 `languageCode`;
    - music volume slider.
  - Visual pickers:
    - aspect-ratio tiles drawn to shape (9:16, 16:9, 1:1, 4:5);
    - video-type cards with icons;
    - a voice gallery of 30 voices (name + character chips) with a gender filter;
    - music-style cards.
  - **Approvals step:** three toggles with explanations: concept (on by default), script, and storyboard
    ("pause before paid clip generation"). Next to them, an approximate clip-cost hint: duration ×
    $0.07/s (720p) or $0.10/s (1080p), from the README.
  - One `Idempotency-Key` per wizard session prevents duplicate jobs. `VALIDATION_FAILED` field errors are
    mapped back to their step and field. "Fill sample brief" loads the README example. On 202 the app
    animates to `/jobs/{id}`.

## F3 — Job workspace `/jobs/[id]`
- **Hero header:**
  - product name, status badge, a big gradient progress bar;
  - an animated stage stepper whose gate nodes appear only for enabled gates; the active node glows, and a
    gate node pulses amber;
  - timestamps.
  - Cancel opens a confirm dialog and is shown for non-terminal jobs. Retry is shown for FAILED jobs, in an
    error card with the code, message and failed stage.
- **Live updates:** `useJobEvents` opens an `EventSource` on `/api/backend/v1/videos/{id}/events`.
  - Each `status` event is written into the query cache, and the relevant tab queries are invalidated when
    the stage changes.
  - The stream closes when the job reaches a terminal state. If it fails, the hook falls back to polling
    every 5 s.
  - A "● Live" indicator shows the connection state.
  - When a gate opens, a toast says so and the app switches to that tab.
- **Tabs** (locked with a lock icon until their stage is reached; a 409 `*_NOT_READY` shows a waiting
  illustration, not an error):
  - **Concepts:** three cards with gradient borders, the recommended one with a ✦ badge, showing hook, angle,
    USP, benefits, CTA and rationale. At the concept gate the user selects a card, adds optional notes and
    clicks "Approve & continue". The selected concept stays highlighted afterwards.
  - **Script:** title, sections with purpose chips (HOOK…CTA), full narration, word count and estimated
    speech time. A version switcher shows the latest version. At the script gate an action bar offers
    **Approve** or **Regenerate with notes** (dialog), with the remaining revisions shown.
  - **Storyboard:** style guide, a horizontal proportional scene timeline (click to jump), and scene cards
    (narration, on-screen text, camera, transition, sound effects). At the storyboard gate the action bar
    shows the cost hint.
  - **Voice-over:** voice, style and notes, then per-scene custom audio players with a waveform-style
    progress bar, durations and level. A warning appears where `timeStretchRatio` is set.
  - **Scenes:** "x / y ready" ring and a grid of clip cards framed to the aspect ratio, each with a shimmer
    while generating, an inline player when READY, version and measurements, and the error if any. Refetches
    every 5 s during `GENERATING_SCENES`.
  - **Result:** a large cinematic player, MP4 and SRT download buttons, measurement chips (resolution, fps,
    length, size, codecs, loudness), the music source with licence and attribution, and QA status.

## F4 — Keys and admin
- **API keys `/settings/keys`:**
  - a table of my keys (name, `tvk_ab12…` prefix, created, last used, status), with the current key marked
    and not revocable;
  - "Generate key" dialog: name it, and the key is shown once in a reveal panel with copy and an
    "I've stored it" confirmation;
  - Revoke asks for confirmation.
- **Admin `/admin/clients`** (only visible and reachable for admins):
  - a client list (env clients read-only), "New client" (id, display name, admin flag, then the first key
    is shown once), disable/enable;
  - a client detail page to manage that client's keys.

## Ops and docs
- **Admin UI project:**
  - `Dockerfile`: multi-stage, `node:24-alpine`, standalone build, non-root, port 3000;
  - its own `docker-compose.yml` with the `web` service (`API_BASE_URL`, default
    `http://host.docker.internal:8080`; `SESSION_SECRET: ${SESSION_SECRET:?…}`;
    `${WEB_PORT:-3000}:3000`);
  - `.env.example`;
  - `README.md`: setup, env, scripts, and how to point it at the API;
  - `docs/adr/0001-bff-and-cookie-session.md`.
- **Backend project:**
  - `docker-compose.yml` passes `ADMIN_CLIENTS` to `app`, and `.env.example` gets it;
  - ADRs 0009 (DB-backed API keys, roles, bootstrap) and 0010 (approval gates and revisions);
  - README sections, including a link to the admin UI project;
  - `docs/ARCHITECTURE.md` status diagram updated with the gates.

## Verification
1. **Backend:** `./mvnw test`. The existing suite passes; tests that break on signature or rule changes are
   updated. Then curl checks:
   - `/me`;
   - `/videos` paging and filter, isolated per client;
   - create a key, authenticate with it, revoke it → 401;
   - a disabled client → 401;
   - a non-admin calling `/admin/**` → 403;
   - gate flow with Gemini unavailable: submit with all three gates and check the status order.
   Before summing test counts, delete the stale surefire reports (see memory).
2. **Frontend:** `pnpm lint`, `pnpm typecheck` and `pnpm build` are clean.
3. **Browser walkthrough** (`./mvnw spring-boot:test-run` + `pnpm dev`, through Claude in Chrome):
   - login (wrong key / right key) and logout; the API key is never visible in JS, storage or browser
     network requests;
   - generate a key, log in with it, revoke it;
   - admin creates a client;
   - the wizard's validation and submit;
   - live stepper over SSE; concept, script and storyboard gates: approve, and revise with notes;
   - cancel; retry a failed job;
   - scene and result video play and seek (Range); MP4 and SRT download; dark and light mode; mobile width.

   A full paid run (~$3 for 30 s at 1080p) happens only with the user's go-ahead. Without it, I stop at
   the storyboard gate, which costs only text tokens.
4. Run `docker compose up -d --build` in both projects. The admin UI container reaches the API, and login
   works at :3000.

**Needed from the user:** the raw key of an env-configured client, used for the first login as admin.
