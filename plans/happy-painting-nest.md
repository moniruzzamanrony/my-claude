# Plan: revert the offer refactor + per-template required fields (package price)

## Context
- Commit `9978b74e` replaced the separate **Offer** poster type (`offer-poster.md`, `OfferPosterGenerator`, `needsOffer()`) with a shared `offer-addon.md` that any type could carry. The user wants that **whole commit reverted**, back to the previous design.
- New rule: each master template sets its own **required fields**. If a required field is missing, the design is never queued. The API returns an error the app shows as a **modal with a guide**.
- The case that prompted this: a merchant picks a service *feature* (not a priced package) with the **Service package** template. Today the AI looks for a price inside the background job and quietly draws a poster with no price. The new behaviour: the request is refused up front with a guide like "Enter the package price to use the Service package template".
- Before this commit, `needsOffer()` was the one case of this rule. It becomes part of the new mechanism.

## Step 1 — Revert `9978b74e`
`git revert --no-commit 9978b74e`. I already checked that it merges with HEAD (`e3b9db90`) with no conflicts. This brings back `PosterType.OFFER`, `offer/OfferPosterGenerator`, `offer-poster.md`, `needsOffer()`, `OfferService#getRunningFor` and the old `PosterOffer`/`PosterDrawer`. It deletes `offer-addon.md` and `PosterBrief#offerRule`. Nothing is committed unless the user asks.

The skill `.claude/skills/kothaai-master-poster-generator/` and its identical copy in `.agents/skills/…` were rewritten around the add-on in HEAD (`e3b9db90`), so the revert doesn't touch them. In both copies, remove the "Offers are built in" section, the offer hand-off/`offerRule` wiring and the "Offer check", and point back to `needsOffer`. That pointer is then replaced in Step 3. Keep the unrelated label clean-ups from that commit.

## Step 2 — Required fields per template
**`marketing/poster/PosterInput.java` (new enum).** These are the inputs a template can require. Each has a merchant-facing `label` and a `guide` in plain English:
- `OFFER`: "Offer". Guide: "An Offer poster shows one of this product's running offers. Create an offer for it under Offers, then pick it here."
- `PACKAGE_PRICE`: "Package price". Guide: "A Service package poster shows everything included with its price as the total, so it can't be made without one. Enter the package price, e.g. 4999. To promote a feature without a price, pick another poster type such as Storytelling."

**`PosterGenerator`.** Replace `needsOffer()` with `default Set<PosterInput> requiredInputs() { return Set.of(); }`. Delete `needsOffer` and update every caller.
- `OfferPosterGenerator` → `Set.of(OFFER)`
- `ServicePackagePosterGenerator` → `Set.of(PACKAGE_PRICE)`

**`PosterTypeResponse`.** Replace `needsOffer` with `requiredInputs` (sorted list), so the form can mark fields as required before it is submitted.

**Error for the modal.**
- `AppException`: add `MissingInputException`, a **422** status that carries a `details` body. This follows the existing "402 = credit modal" approach.
- `GlobalExceptionHandler`: add a handler that returns `ApiResponse<Object>(422, message, details)`.
- Body record `designer/gallery/MissingPosterInputs(PosterType posterType, String title, List<Missing> missing)`, with `Missing(PosterInput input, String label, String guide)`. Example:
  ```json
  {"code":422,"message":"A Service package poster can't be made without a package price.",
   "body":{"posterType":"SERVICE_PACKAGE","title":"Add a package price",
           "missing":[{"input":"PACKAGE_PRICE","label":"Package price","guide":"A Service package poster shows …"}]}}
  ```

**`GenerateProductPosterRequest`.**
- Add `BigDecimal packagePrice` (`@Positive`, optional).
- Add `BigDecimal regularPackagePrice` (`@Positive`, optional). It drives the strike-through the master prompt already supports.

**`GalleryService#queueDesign`.**
- Right after `requireMadeFor`, add `requireInputs(generator, request)`. It collects every missing `PosterInput` (offer: `offerId` blank; package price: `packagePrice` null) and throws `MissingInputException` before any credit, employee or daily-limit check.
- Remove the old "Choose one of the offers." throw in `posterOffer`, because the new check covers it.
- Add a plain 400 when `regularPackagePrice` is not higher than `packagePrice`.

**Price through the job.**
- `PosterRequest` gets `PosterPrice packagePrice`, a new record `(BigDecimal price, BigDecimal regularPrice)` that is null when absent.
- `ProductPosterJobHandler#input`/`drawPoster` store and read it under the keys `packagePrice` / `regularPackagePrice`.

## Step 3 — Service package uses the supplied price
- **`ServicePackagePosterGenerator`**
  - The brief gets `Package price (use exactly)` as `PosterOffer.taka(price) + " Taka"`, plus the regular price when one is given.
  - The closing line always says to show the price as the list's total.
  - Fail fast if a job has no price (a job queued before this change).
  - Bump the version to `service-package-v2`.
- **`ServicePackagePosterBriefWriter`.** The price now comes from the form, so remove the dead price-finding code:
  - `price`/`regularPrice` from `PackageBrief` and the system instruction
  - the `headline`/`merchantDirection` params, which were read only to find a price
- **`service-package-poster.md`.** Package price is no longer optional:
  - §1: mark it required.
  - §3: the price block always shows; drop the "When no package price is supplied…" bullet.
  - §7 item 4, §9 priority list and the Final Instruction: stop saying "only when supplied".
- **Skill (both copies).** In "Pin the rest down", **Inputs** asks for the template's required fields (`requiredInputs()`). Each new `PosterInput` needs a label and a guide, and `GalleryService#requireInputs` must check it. Also:
  - `generator-template.md` shows the `requiredInputs()` override.
  - `scripts/draw_demos_example.py` mirrors the new brief: the price is always present and the text step no longer sends headline/direction.

## Out of scope / for the merchant app (not in this repo)
- Show the modal on a 422 (title + each `guide`).
- Add Package price / Regular price inputs for the Service package type.
- Read `requiredInputs` instead of `needsOffer`.

## Verification
- Per the project's own rules: compile only (`./mvnw -q compile`), no app boot and no tests.
- Grep that nothing still refers to `needsOffer`, `offer-addon`, `offerRule` or `PackageBrief#price`.
- Re-read `service-package-poster.md` §1 against the generator's brief labels.
- Walk through by reading the code: a SERVICE_PACKAGE request with a feature and no `packagePrice` throws `MissingInputException` before `ensureSufficientAiCredit` and before any job or gallery row is created. An OFFER request without `offerId` gets the same 422 with the offer guide.
