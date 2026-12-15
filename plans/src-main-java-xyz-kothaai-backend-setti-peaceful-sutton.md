# Default AI assistant persona instructions (MESSAGE_REPLY)

## Context
Every merchant should start with a named AI sales assistant in their inbox: the AI has a Bangladeshi name, always gives that name when a customer asks who it is, and opens each new conversation with a short introduction in the customer's language. These are stored as ordinary `AiInstruction` rows in the `MESSAGE_REPLY` domain. That way they show up under the merchant's AI instructions, where the merchant can edit or delete them. They are already injected into the inbox prompt through `{{merchant_instructions}}` (`InboxReplyPrompt.systemInstruction` → `AiInstructionService.instructionsForPrompt`).

What the user decided:
- The real shop name is saved into the text at creation time.
- New signups get the instructions, and existing merchants are backfilled.

## The default instructions
`{name}` is one random name per merchant, shared by every row. `{shop}` is `merchant.companyName`.
1. **Name**, saved twice: once as `MESSAGE_REPLY` and once as `COMMENTS_REPLY`.
   Text: `Your name is {name}. Always speak as {name}, and give this name whenever a customer asks who you are.`
2. **Intro**, saved as `MESSAGE_REPLY` only, so public comment replies don't open with "Hi, I'm…".
   Text: `When a conversation starts, first introduce yourself: "Hi, I'm {name}, Sales Assistant of {shop}. How can I help you?" Say it in the customer's language - Bangla if they write in Bangla, English if they write in English.`

That makes 3 rows per merchant. Everything is driven by `AiInstruction` rows, with no prompt code changes. `CommentReplyPrompt` already appends `COMMENTS_REPLY` instructions (`CommentReplyPrompt.java:115`).

These fit the existing inbox rules: the GREETING rule (greet back plus an offer to help) and the 15-word reply limit. The intro is about 12 words.

## Changes

### 1. `settings/instruction/AiInstructionService.java`
- Add a private static list of common Bangladeshi first names, mixed male and female (e.g. Rahim, Karim, Ayesha, Nusrat, Tanvir, Farhana, Sabbir, Mitu, Rakib, Sumaiya, …, about 20).
- Add `@Transactional public void createDefaults(String merchantId, String shopName)`:
  - Picks one name with `ThreadLocalRandom`.
  - Saves the three rows (name × `MESSAGE_REPLY` and `COMMENTS_REPLY`, intro × `MESSAGE_REPLY`) through `aiInstructionRepository.saveAll`, the same builder used by `create()`.
- Add a short comment explaining why these are created and where (`AuthService.signup`).

### 2. `auth/AuthService.java`
- Inject `AiInstructionService`.
- In `signup()`, right after `notificationSettingsService.createDefault(...)`, call `aiInstructionService.createDefaults(merchant.getId(), merchant.getCompanyName())`.
- `companyName` is `@NotBlank` in `SignupRequest`, so it is always present.
- `adminRegister` is left unchanged, because admins have no inbox.

### 3. Backfill: new changeset in `db/changelog/changes/1.3.1-update-db.xml`
Changeset id: `1.3.1-default-assistant-persona-instructions`. It is one SQL block:
- A CTE `picked` selects `id`, `company_name` and a random name for every live merchant:
  - Filter: `role = 0` (MERCHANT), `coalesce(is_deleted,false) = false`, and `company_name` not null or blank.
  - The name expression is `(ARRAY[...same names...])[1 + floor(random() * n)::int]`.
  - Postgres materialises a CTE that calls `random()`, so all three rows for a merchant get the same name.
- `INSERT INTO ai_instructions (...)` of three `UNION ALL` selects from `picked`:
  - Name row with `domain 1` (MESSAGE_REPLY).
  - Name row with `domain 0` (COMMENTS_REPLY).
  - Intro row with `domain 1`.
  - Id generation follows the existing `1.3.1-add-whatsapp-message-handle` changeset: `lpad(floor(random() * 1e16)::bigint::text, 16, '0')`.
  - Other columns: `created_by 'system'`, `now()`, `is_deleted false`, `version 0`.
  - Shop names are concatenated in SQL (`'... of ' || company_name || '. How can I help you?'`), so quotes inside a shop name are safe.
- Guard: skip merchants that already have an instruction starting with `Your name is `, so the backfill can't double up.
- `<rollback>`: delete the rows with `created_by = 'system'` whose text starts with `Your name is ` or `When a conversation starts, first introduce yourself`.

## Not changed
- No prompt code (`InboxReplyPrompt`, `CommentReplyPrompt`, `instructionsForPrompt`): the persona comes entirely from these `AiInstruction` rows.
- Frontends: the rows show up in the existing AI-instructions list.

## Verification
- `./mvnw -q -o compile`. Per project memory, don't boot the app (schedulers make live Meta/Gemini calls) and don't add tests.
- Review the changeset SQL by eye: column list matches `ai_instructions` in `000-baseline.xml`, and the CTE is referenced twice.
- After deploy:
  - Sign up a new merchant, then list their AI instructions. There should be 3 rows with the same name: the name rule under `MESSAGE_REPLY` and `COMMENTS_REPLY`, and the intro under `MESSAGE_REPLY` with the shop name.
  - A fresh Messenger "hi" should get back "Hi, I'm {name}, Sales Assistant of {shop}…" in the customer's language.
  - A comment asking "who are you?" should be answered with the name, but with no intro line.
