# Packages & products from the database (image or video media)

## Context
The cards in `#packages-grid` (`index.html:267`) are rendered by `assets/js/packages.js` from the static file `assets/data/packages.json`. The user wants to manage them in a DB table instead — **one row = one package or product** — with media hosted on S3, where each card shows **either an image or a video**. Decisions made: design a **new table** `catalog_items` (no suitable table exists in `rent_tech_db`); videos **autoplay muted on loop** (only while on screen), with a poster image.

Outcome: adding/editing/hiding a card = inserting/updating a row. No redeploy needed.

## Design

### 1. Table — new `db/catalog_items.sql`
| column | type | notes |
|---|---|---|
| id | INT UNSIGNED PK AI | |
| slug | VARCHAR(64) UNIQUE NOT NULL | stable id sent with requests (`item_id` in `package_requests`) — e.g. `shop-pack` |
| item_type | ENUM('package','product') | |
| name | VARCHAR(150) | |
| type_label | VARCHAR(30) NULL | chip text, e.g. `SaaS` (defaults to Package/SaaS) |
| tagline | VARCHAR(300) NULL | short description |
| features | TEXT NULL | **one feature per line** (easy to type in a DB client) |
| media_type | ENUM('image','video') NOT NULL DEFAULT 'image' | |
| media_url | VARCHAR(500) NULL | S3 URL (https) of the image or .mp4 |
| poster_url | VARCHAR(500) NULL | image shown before/instead of the video |
| logo_url | VARCHAR(500) NULL | used when there's no media (current SaaS look) |
| badge | VARCHAR(40) NULL | e.g. `Limited Offer` |
| highlight | TINYINT(1) DEFAULT 0 | |
| currency | VARCHAR(8) DEFAULT '৳' | |
| regular_price / offer_price | INT UNSIGNED NULL | |
| offer_ends_at | DATETIME NULL | entered in **Bangladesh time (+06:00)**; API converts to ISO |
| price_label | VARCHAR(60) NULL | e.g. `Monthly subscription` |
| url | VARCHAR(500) NULL | "Visit" link |
| cta_label | VARCHAR(40) NULL | |
| sort_order | INT DEFAULT 0 | lower = first |
| active | TINYINT(1) DEFAULT 1 | 0 hides the card and rejects new requests for it |
| created_at / updated_at | TIMESTAMP | |

The file also contains `INSERT`s that migrate the two current items (Shop Pack, KothaAI) with their existing `assets/images/...` paths, so the site looks identical on day one. Run it once against the DB (with user's go-ahead, like `package_requests`).

### 2. API — `api/server.js`
- Add `loadCatalog()` backed by the DB, replacing the file-based one: `SELECT … FROM catalog_items WHERE active = 1 ORDER BY sort_order, id`, mapped to the **same camelCase shape as packages.json** (`id`=slug, `regularPrice`, `offerEndsAt`, `features` = split lines, `tagline`, `type`=type_label, `image`/`logo`/`url`…) plus, for video rows, `video` + `poster`. Result grouped into `{ packages: [...], products: [...] }`.
- Cache in memory for 60 s (one DB query per minute, not per visitor).
- New route `GET /api/catalog` → that JSON, `Cache-Control: public, max-age=60`. The existing `/api/package-request` route is currently POST-only via `readJsonBody`; the new route gets its own GET check.
- `handlePackageRequest` keeps using `findActiveItem()` + `currentPrice()` unchanged — they just receive the DB catalog. Price still never comes from the browser.
- `offer_ends_at`: pool option `dateStrings: true`; convert `'2026-12-31 23:59:59'` → `'2026-12-31T23:59:59+06:00'` (offset from `CATALOG_TZ`, default `+06:00`).
- Remove `CATALOG_FILE` (code, `.env.example`, README).

### 3. Frontend — `assets/js/packages.js`
- `CONFIG.DATA_URL` → `'api/catalog'`. Loader, filtering, modal, countdown unchanged.
- `mediaHtml()`: add a video branch before the image branch:
  `<video class="offer-cover" src=… poster=… muted loop playsinline preload="metadata" data-autoplay-video aria-label=name>` — reuses `safeUrl()`/`escapeHtml()`; `.offer-cover` CSS already fits any element (`object-fit: cover`, 16:9).
- Small `AutoplayVideos` helper: `IntersectionObserver` plays videos when visible, pauses off-screen; with `prefers-reduced-motion` it doesn't autoplay (poster + `controls` instead).
- `handleImageErrors()`: also handle a failed `<video>` (fall back to poster/gradient), same as broken images today.

### 4. Cleanup & docs
- Delete `assets/data/packages.json` (DB is the source of truth); update the comment at `index.html:254`.
- README: replace the packages.json section with "Managing packages & products" — example `INSERT` for an image card and a video card, how to hide (`active=0`), S3 notes (objects must be public-read or behind CloudFront; use web-friendly MP4 H.264, short & small, plus a poster image).
- `.env.example`: drop `CATALOG_FILE`, add optional `CATALOG_TZ`.

## Critical files
- `db/catalog_items.sql` (new) · `api/server.js` · `assets/js/packages.js` · `api/.env.example` · `README.md` · `index.html` (comment only) · `assets/data/packages.json` (removed)

## Verification
1. Run `db/catalog_items.sql` on `rent_tech_db`; `SELECT` shows 2 rows.
2. `npm run dev` → `curl localhost:3001/api/catalog` returns the same data as the old packages.json (with `offerEndsAt` ending `+06:00`).
3. Open http://localhost:3001 — both cards look as before, countdown runs.
4. Temporarily `UPDATE` Shop Pack to `media_type='video'` with a public sample MP4 → card shows a muted looping video; scrolls off → paused (check in browser).
5. Set `active=0` → card disappears after ≤60 s and `POST /api/package-request` for it returns 422.
6. Submit the request form → 201, row saved with the DB price; delete test row. Revert test updates.
