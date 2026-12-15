# Plan: "Packages & Products" section with offer countdown + request modal saved to techvius_db

## Context
TechViUs wants to sell ready-made bundles (e.g. **Shop Pack**: e-commerce website, Facebook Page ready, 1 month free KothaAI, 20 products free entry — regular ৳50,000, offer ৳40,000 with a live countdown) and showcase SaaS products (e.g. **KothaAI**) on the homepage, placed **before "What We Do Best For Your Business"** (`#services`, index.html:252). Content must be editable from `assets/data/` (same pattern as projects/clients/reviews). Each card has a **Request Package** button → modal collecting **Name + Contact number** → saved in the **MySQL/MariaDB `techvius_db`** on the VPS via a small **PHP endpoint** (site is otherwise static nginx; current contact form only does `mailto:`).

## Design decisions
- **Data-driven**: one JSON file `assets/data/packages.json` with `packages[]` and `products[]`. Adding/editing an offer = edit JSON, no HTML/JS change.
- **Server never trusts client prices**: the PHP endpoint receives only `item_type` + `item_id` + name + phone, re-reads `packages.json` server-side to validate the id and snapshot the name/price active at request time.
- **One shared countdown ticker** (single `setInterval` updating all `[data-countdown]` nodes) instead of a timer per card; when `offerEndsAt` passes the card falls back to regular price and hides the timer automatically.
- **One reusable modal** (Bootstrap 5.1.3 `bootstrap.Modal`, already bundled) for both packages and products — the button carries `data-item-type` / `data-item-id`.
- **Secrets outside web root**: `deploy.sh` does `rm -rf /var/www/techvius.com/*` on every deploy, so DB credentials live in `/etc/techvius/db.php` (overridable via `TECHVIUS_DB_CONFIG` env), never in the repo.
- Separate `packages.js` / `packages.css` files rather than growing the 3.6k-line template CSS or `data-loader.js` (which has no interactivity concerns). Same IIFE + `'use strict'` style as `data-loader.js`.

## Files

### 1. `assets/data/packages.json` (new)
```json
{
  "packages": [{
    "id": "shop-pack",
    "name": "Shop Pack",
    "tagline": "Launch your online shop in days",
    "image": "assets/images/packages/shop-pack.webp",
    "badge": "Limited Offer",
    "highlight": true,
    "features": ["E-commerce Website", "Facebook Page Ready", "1 Month Free KothaAI Subscription", "20 Products Free Entry"],
    "currency": "৳",
    "regularPrice": 50000,
    "offerPrice": 40000,
    "offerEndsAt": "2026-12-31T23:59:59+06:00",
    "ctaLabel": "Request Package",
    "active": true
  }],
  "products": [{
    "id": "kothaai",
    "name": "KothaAI",
    "type": "SaaS",
    "logo": "assets/images/products/kothaai.webp",
    "description": "AI customer-chat assistant for your business pages.",
    "features": ["..."],
    "priceLabel": "Monthly subscription",
    "url": "https://kothaai.xyz",
    "ctaLabel": "Request Demo",
    "active": true
  }]
}
```
Package cards show an **image** (not an icon) at the top — `image` points to a file in new folder `assets/images/packages/` (`.webp`/`.jpg`/`.png`, rendered with `loading="lazy"`, fixed aspect ratio + `object-fit: cover` so any upload looks consistent; if the file is missing, a neutral navy→cyan gradient placeholder shows instead). Products use `logo` the same way. I'll add a placeholder `shop-pack.webp` you can replace. `active:false` hides an item; `offerPrice`/`offerEndsAt` optional (no offer → just regular price, no timer). Copy for KothaAI placeholders to be confirmed by user before deploy.

### 2. `index.html`
- New `<div id="packages" class="packages-section section">` inserted right before `<!-- ***** Services Start ***** -->` (line 252), with the existing `section-heading` markup ("Packages & *Products*"), two containers: `#packages-grid` and `#products-grid` (sub-heading "Our SaaS Products").
- Nav: add `<li class="scroll-to-section"><a href="#packages">Packages</a></li>` before Services (~line 40).
- Modal markup `#package-request-modal` (before scripts): shows selected item name + price, form `#package-request-form` with `name` (required, max 100), `phone` (required, `type="tel"`, pattern), hidden `item_type`/`item_id`, hidden honeypot `website` field, consent line linking `privacy-policy.html`, submit button with loading state, inline success/error message area.
- `<link rel="stylesheet" href="assets/css/packages.css">` after template CSS; `<script src="assets/js/packages.js"></script>` after `data-loader.js`.

### 3. `assets/js/packages.js` (new, ~200 lines, small focused functions)
- `CONFIG` constants: `DATA_URL`, `API_URL = 'api/package-request.php'`, `PHONE_RE`.
- `escapeHtml()`, `formatPrice(amount, currency)` (via `Intl.NumberFormat('en-IN')` → ৳40,000), `discountPercent()`.
- `renderPackageCard(p)` / `renderProductCard(p)` → template strings; strikethrough regular price, offer price, "Save 20%" badge, `<div data-countdown="ISO">` with days/hrs/min/sec slots, CTA button with `data-item-type/id/name/price`.
- `Countdown` module: `start()` one 1s interval; `tick()` updates each node; on expiry adds `.offer-expired` to card (CSS swaps to regular price) and stops when no live nodes remain; pauses on `document.hidden`.
- `RequestModal` module: delegated click on `[data-request-item]` → fill modal + `bootstrap.Modal.getOrCreateInstance().show()`; submit → client validation → `fetch(API_URL, {method:'POST', headers:{'Content-Type':'application/json'}, body})` → handle `{ok:true}` / `{ok:false,error}`; disable button while pending; reset on `hidden.bs.modal`; fires `gtag('event','generate_lead',{form_id:'package-request', item_id})` if `gtag` exists (matches `analytics.js:103`).
- Boot on `DOMContentLoaded`; on JSON load failure hide the section (console error, same as data-loader).

### 4. `assets/css/packages.css` (new)
Uses existing palette (`#080b52` navy, `#48c9f3` cyan, `#2a2a2a`, `#666`): card with rounded corners/shadow matching `.service-item`, 16:9 image header (`object-fit: cover`, gradient fallback background, badge overlaid on the image), highlighted card ribbon badge, price block, countdown boxes, feature check-list, product card with logo, modal styling reusing `.form-control-custom` / `.contact-submit-btn` look; responsive (1 col mobile, 2–3 cols desktop).

### 5. `api/package-request.php` (new)
- Accepts only `POST` + JSON (405/415 otherwise); `Content-Type: application/json` response `{ok, message|error}`.
- Validate: honeypot empty; `item_type ∈ {package, product}`; `item_id` exists & `active` in `../assets/data/packages.json`; name 2–100 chars (trimmed, tags stripped); phone normalized to digits/`+`, 7–20 chars.
- Rate limit: reject if ≥5 rows from same IP in last 10 minutes (DB query on indexed `(ip_address, created_at)`), → 429.
- PDO MySQL (`utf8mb4`, `ERRMODE_EXCEPTION`, `EMULATE_PREPARES=false`), prepared `INSERT`; snapshots `item_name`, `price_snapshot` (offer price if offer still live, else regular).
- Credentials from `require getenv('TECHVIUS_DB_CONFIG') ?: '/etc/techvius/db.php'` (returns `['dsn'=>..., 'user'=>..., 'pass'=>...]`); errors logged via `error_log`, generic 500 message to client.

### 6. `api/config.sample.php` (new) — template of `/etc/techvius/db.php` (no real secrets).

### 7. `db/package_requests.sql` (new)
```sql
CREATE TABLE IF NOT EXISTS package_requests (
  id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  item_type ENUM('package','product') NOT NULL,
  item_id VARCHAR(64) NOT NULL,
  item_name VARCHAR(150) NOT NULL,
  price_snapshot INT UNSIGNED NULL,
  customer_name VARCHAR(100) NOT NULL,
  contact_number VARCHAR(20) NOT NULL,
  status ENUM('new','contacted','converted','closed') NOT NULL DEFAULT 'new',
  ip_address VARCHAR(45) NULL,
  user_agent VARCHAR(255) NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_created (created_at),
  KEY idx_ip_created (ip_address, created_at),
  KEY idx_item (item_type, item_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
```

### 8. `README.md` — document `packages.json` fields, the API, one-time server setup:
- `apt install php-fpm php-mysql`; run `db/package_requests.sql` against `techvius_db`; create a least-privilege MySQL user (`INSERT, SELECT` on `techvius_db.package_requests`); create `/etc/techvius/db.php` (chmod 640, owner root:www-data).
- nginx snippet: `location ~ ^/api/.+\.php$ { include snippets/fastcgi-php.conf; fastcgi_pass unix:/run/php/php-fpm.sock; }`, `location ~ ^/(db|api/config\.sample\.php) { deny all; }`.

### 9. `privacy-policy.html` — one paragraph: package requests store name, phone, IP for follow-up.

## Out of scope (mention to user)
- Admin UI to view requests (query the table directly for now; can add later).
- `deploy.sh` has the server root password in plaintext and committed to git — recommend moving to SSH keys (not changing it in this task).

## Verification
1. `php -l api/package-request.php`.
2. Local: `mysql` with the schema + `php -S localhost:8080` from repo root (serves static + PHP), `TECHVIUS_DB_CONFIG=./local-db.php`.
3. Browser (Chrome tools): section renders before Services, prices ৳50,000 struck / ৳40,000, countdown ticks; set `offerEndsAt` to past → regular price only, no timer; `active:false` hides card; mobile width layout.
4. Modal: open from Shop Pack and KothaAI, empty/invalid phone blocked, valid submit → success message, row present in `package_requests` with correct `price_snapshot`; tampered `item_id` via curl → 422; 6 rapid submits → 429; GET → 405.
5. No console errors; existing projects/clients/reviews still load.
