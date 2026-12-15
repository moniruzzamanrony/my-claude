# Prod data reset: wipe merchant data, keep admin config

## Context
You want a fresh prod database: every merchant, their content and their history removed, while everything managed from the admin panel stays. Decisions so far:
- **Keep** admin accounts (rows in `merchants` with role ADMIN, stored as code `1`).
- **Keep** `calculator_submissions` (website leads).
- **Also clean** Kafka + Redis and the merchants' files in the storage bucket.

Prod is irreversible, so the order is: stop the app → full backup → read-only preflight → wipe in one transaction → clean storage → clean Kafka/Redis → start the app. Nothing is committed to the repo. These are one-off scripts in the scratchpad.

## Table classification (from every `@Entity` + Liquibase changelog)

**KEEP: admin-managed config** (matches the `TABLES` list in `app-settings.sh`, plus the admin-curated pickers)
`ai_models`, `ai_model_configs`, `ai_model_pricing`, `ai_credit`, `ai_credit_discount_tiers`, `ai_credit_min_balance_required`, `subscription_package`, `subscription_package_features`, `package_plan_feature`, `training_video`, `post_vibes`, `product_image_generate_templates`, `product_image_template_que_ans`, `banks` (admin-curated, `bank/Bank.java`), `business_profile_options` (admin-managed, `merchant/profileoption/BusinessProfileOption.java`), `calculator_submissions`, `databasechangelog`, `databasechangeloglock`, and `merchants` **admin rows only**.

**WIPE: merchant data and history**
`merchants` (role ≠ 1), `merchant_shop_address`, `shop_employees`, `merchant_subscription`, `free_trial_claims`, `payment`, `ai_credit_purchase_history`, `ai_credit_reserves`, `plan_feature_daily_usage`, `usage_histories`, `system_usage_histories`, `ai_jobs`, `ai_instructions` (per merchant), `faq_questions` (per merchant), `notification_settings`, `notification_settings_permissions`, `notifications`, `order_configurations`, `orders`, `platform_connections`, `posting_profiles`, `wordpress_connections`, `posts`, `attachments`, `comments`, `post_comment_reply_logs`, `post_planners`, `generated_post_contents`, `campaigns`, `campaign_subjects`, `campaign_posts`, `generated_media`, `source_assets`, `quality_check_results`, `gallery`, `products`, `product_variants`, `product_media`, `product_faqs`, `product_image_embeddings`, `vector_store` (merchant product/post/FAQ embeddings), `service_profiles`, `scrape_jobs`, `inbox_message_logs`, `inbox_conversation_reads`, `whatsapp_conversations`, `whatsapp_messages`.

**Unclassified → STOP if they exist in prod.** These are legacy tables Liquibase dropped, plus anything else prod has that the code doesn't know about: `ai_model_pricings`, `ai_credit_model_token_values`, `package_feature`, `kb_products`, `kb_product_variants`, `indexed_videos`, `image_template_agent_tasks`, `pig_ans_qs`, `post_vibe_examples`, or any other table. The preflight aborts and I'll ask you about them.

## Steps

1. **Stop the backend on prod** (`docker compose stop` for the app service over the same SSH route `deploy.sh` uses) so schedulers and Kafka consumers can't write mid-wipe. Postgres stays up.
2. **Full backup.** `pg_dump -Fc` of the prod DB (credentials from `.env`, the same `DB_URL`/`DB_USERNAME`/`DB_PASSWORD` source `app-settings.sh` uses) to a `umask 077` file outside the repo. Verify it with `pg_restore --list`.
3. **Preflight (read-only).**
   - List every `public` table with a row count. Abort if any table is in neither list above.
   - Export prod merchant IDs (`SELECT id FROM merchants WHERE role <> 1`) and the WhatsApp media keys (`whatsapp_messages.media_storage_key`) to files. Storage cleanup needs both after the rows are gone.
   - Show the admin rows that will be kept (email, role) and the counts that will be wiped. **Pause for your OK.**
4. **Wipe (one transaction, `ON_ERROR_STOP`).**
   ```sql
   BEGIN;
   TRUNCATE <every WIPE table that exists, except merchants>;  -- no CASCADE: if a KEEP table references a wiped table, it errors instead of silently emptying config
   DELETE FROM merchants WHERE role <> 1;
   -- re-count: KEEP tables unchanged, WIPE tables 0, merchants = admin count
   COMMIT;
   ```
5. **Storage bucket.** The bucket is shared with dev (`app-settings.sh` notes both profiles use it), so delete by exact prefix only, never a whole folder. Keys are `<folder>/<merchantId>/<uuid>` (`shared/storage/StorageService.java#upload`).
   - For each prod merchant ID, delete these prefixes: `designer-gallery/<id>/`, `post-attachments/<id>/`, `product-media/<id>/`, `scraped-media/<id>/`, `service-profiles/<id>/`, `merchant-logo/<id>/`, `campaigns/<id>/`.
   - `whatsapp/` is flat, so delete only the exported key list.
   - **Never touch** `bank-logos/` or `product-image-templates/`. They belong to the admin config.
   - Dry run first (object count + size per prefix) → your OK → delete. Uses the S3 endpoint and credentials from `.env` (Contabo, bucket `kothaai`).
6. **Kafka + Redis.** Run the existing `./clean-kafka-redis.sh` while the app is stopped.
7. **Start the backend.** `AdminBootstrap` sees the existing admins and skips them.

## Verification
- Post-commit counts: every KEEP table matches its preflight count; every WIPE table is 0; `merchants` holds only role 1.
- App boots cleanly (Liquibase `validate`, no FK errors in logs). Admin panel login works, and Billing Setup / AI Brain / Content / Banks / Profile options pages show their data.
- Sign up a test merchant on prod: packages, vibes, templates and profile pickers appear. Then delete that test merchant.
- Rollback path: `pg_restore --clean` from the step-2 dump. Deleted storage files can't be recovered.
