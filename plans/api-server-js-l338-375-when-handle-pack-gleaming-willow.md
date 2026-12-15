# Email notification on package request (Maileroo)

## Context
When a visitor submits `POST /api/package-request` (`api/server.js:338` `handlePackageRequest`), the request is only saved to `package_requests`. The team wants an email to **eproni29@gmail.com** each time, sent through **Maileroo** from `KothaAI <hello@kothaai.xyz>` (config copied from the user's KothaAI Spring app). Config must stay out of the repo, same as the DB credentials.

Maileroo API (checked against current docs, maileroo.com/docs/api-reference/emails/send-email):
`POST https://smtp.maileroo.com/api/v2/emails`, header `X-Api-Key: <key>`, JSON
`{ from: {address, display_name}, to: [{address}], subject, html, plain }` → 200 `{ success: true, ... }`.
The `from` domain (kothaai.xyz) must be verified in the Maileroo account that owns the key.

## Changes

### 1. `api/server.js`
- **Config** (next to the other constants, ~line 46):
  - `MAILEROO_API_KEY = process.env.MAILEROO_API_KEY || ''`
  - `MAIL_FROM = process.env.MAIL_FROM || 'KothaAI <hello@kothaai.xyz>'`
  - `MAIL_TO = process.env.MAIL_TO || 'eproni29@gmail.com'` (comma list allowed)
  - If the key is empty: log once at startup `[techvius-api] MAILEROO_API_KEY not set — request emails disabled.` (not a fatal error; the API still works).
- **New section `/* ───── Email (Maileroo) ───── */`** before Handlers:
  - `parseAddress('Name <a@b>')` → `{ address, display_name }` (plain address → `{ address }`).
  - `escapeHtml(s)` for user-supplied values (name, phone, item name) in the HTML body.
  - `async function sendRequestEmail(row, currency)`: returns immediately if no key; otherwise `fetch(MAILEROO_URL, { method: 'POST', headers: { 'X-Api-Key', 'Content-Type': 'application/json' }, body, signal: AbortSignal.timeout(10_000) })`. Non-2xx → throw with status + response text (truncated).
  - Subject: `New package request: <itemName>`; body (html + plain) lists customer name, phone (as `tel:` link), item type / name / id, price snapshot + currency (or "—"), IP, time in `CATALOG_TZ`.
- **`handlePackageRequest`**: after `await saveRequest(...)`, fire-and-forget:
  ```js
  sendRequestEmail(row, item.currency).catch((err) => console.error('[mail] request email failed:', err.message));
  ```
  (build the `row` object once and pass it to both `saveRequest` and the mailer). Not awaited, so a slow/failed Maileroo call never delays or fails the visitor's response — the DB row remains the source of truth. Rate limiting already happens before this, so mail volume is capped by the existing limits (5/IP/10 min, 200/hour global).
- Update the header doc comment with `MAILEROO_API_KEY`, `MAIL_FROM`, `MAIL_TO`.

Uses Node's built-in `fetch` (Node 22 in Docker, ≥20.6 locally) — no new dependency.

### 2. `docker-compose.yml` (api.environment)
```yaml
MAILEROO_API_KEY: ${MAILEROO_API_KEY:-}
MAIL_FROM: ${MAIL_FROM:-KothaAI <hello@kothaai.xyz>}
MAIL_TO: ${MAIL_TO:-eproni29@gmail.com}
```

### 3. `.env.example` (root) and `api/.env.example`
Add a commented "Request notification email (Maileroo)" block with `MAILEROO_API_KEY=`, `MAIL_FROM=…`, `MAIL_TO=…`. The real key goes only in the gitignored `.env` / `.env.local` / `api/.env` (deploy.sh already uploads `.env` with `chmod 600`).

## Verification
1. `node --check api/server.js`.
2. Local: put a real `MAILEROO_API_KEY` in `api/.env`, `cd api && npm run dev`, then
   `curl -X POST localhost:7002/api/package-request -H 'Content-Type: application/json' -d '{"item_type":"package","item_id":"<an active slug>","name":"Test User","phone":"01700000000"}'`
   → 201 response immediately; email arrives at eproni29@gmail.com; no `[mail]` error in the log.
3. Without the key: same request still returns 201 and the startup log shows the "emails disabled" line.
4. With a wrong key: request still returns 201; log shows `[mail] request email failed: 401 …`.
5. Docker: add the key to `.env.local`, `docker compose --env-file .env.local up -d --build`, repeat step 2 against port 7002.
