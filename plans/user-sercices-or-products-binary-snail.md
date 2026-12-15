# Poster form: one "Which do you want to focus on?" choice instead of feature chips + the Offer design

## Context
Today the "Make a poster" / "Generate video" form (`GeneratePosterModal`) has two separate ways to steer the poster:
- **Feature chips** ("Which features should the poster show?"). Several can be picked, and they only appear for a
  service.
- **An Offer design card** (products only). Picking it shows a list of running offers to choose from.

The developer wants both replaced by one radio question, **"Which do you want to focus on?"**:
- **All features**: the default.
- **Each core feature**: one at a time. Services only, since products have none.
- **Each offer or package** covering the pick.

The Offer design card goes away.

Decided with the developer:
- **One pick.** A product gets *All features* + its offers. A service gets *All features* + each feature + its offers.
- **Offer focus = any design + the offer.** Product promotion, New arrival, Storytelling, Service package and Live
  demo can all carry an offer, for products and services alike.
- **Offers listed:** running and upcoming. Ended offers are left out.

Facts that shape the plan:
- **Poster types are not stored in the database.** `PosterType` is only the `posterType` name inside `ai_job.input`
  JSON, so dropping OFFER needs no migration. A queued OFFER job would fail on `PosterType.valueOf` and its gallery
  row is discarded by `onFailed`. That is acceptable: only jobs still waiting are affected.
- **All three service designs already use features.** For a product design no feature is ever offered.
- **Offers are not allowed today.** `ProductPromotion` and `NewArrival` briefs and prompts strictly forbid an offer
  or discount. `Storytelling` and `LiveDemo` forbid inventing one. Those rules become "only the offer in the brief".

## Change set

### Backend: `kothaai-backend` (`J` = `src/main/java/xyz/kothaai/backend`, `R` = `src/main/resources`)
| # | File | Action |
|---|---|---|
| 1 | `J/marketing/poster/offer/OfferPosterGenerator.java`, `R/prompts/poster/offer-poster.md`, `PosterType.OFFER` | **Delete.** Move `offer/PosterBankResolver` → `support/` (it's still used) and delete the empty `offer/` package |
| 2 | `PosterGenerator.needsOffer()`, `PosterTypeResponse.needsOffer`, `PosterVideoMaker` `case OFFER` | Remove |
| 3 | `PosterOffer` | Add `LocalDate startDate`. Brief shows "Offer starts" only when the offer is upcoming |
| 4 | `support/PosterBrief` | New `offer(PosterOffer)` that writes the block the Offer design used: name, tagline, details in the merchant's own words, regular price (`PosterOffer.taka`), starts, valid until, partner banks. Writes nothing when null |
| 5 | `support/PosterDrawer.draw` | Add the partner-bank logos as reference images when `request.offer()` has banks. One place for every design |
| 6 | The 5 generators (`productpromotion`, `newarrival`, `storytelling`, `servicepackage`, `livedemo`) | `brief()` adds `.offer(request.offer())`. The closing "show no price/discount/offer" line becomes conditional: with an offer, show that offer exactly as given and nothing else. Bump each `PROMPT_VERSION` (e.g. `product-promotion-v4`) |
| 7 | Their 5 prompt files under `R/prompts/poster/` | Replace the blanket "no offer" rules with an **Offer** section: only when the brief has an offer block, show its name/tagline/details/dates/banks as given; never invent one; otherwise no price or discount (unchanged behaviour) |
| 8 | `J/offer/Offer.java` + `OfferService` | `isEndedOn(today)`. `getRunningFor` → `getForPoster(id, merchantId, type, subjectId)`: owned, covers the subject, not ended (upcoming allowed) |
| 9 | `J/designer/gallery/GalleryService.queueDesign` / `posterOffer` | Offer read whenever `offerId` is sent, for any type, not only when `needsOffer`. Pass `startDate` |
| 10 | `GenerateProductPosterRequest` docs (`featureNames`, `offerId`), `ProductPosterJobHandler` input/rebuild | Add the `offerStartDate` key. Update the comments |
| 11 | `~/ai/kothaai-backend/CLAUDE.md` | Offers/poster notes |

`featureNames` stays a list in the API, because the campaign builder also sends one. The form now sends one name or
none. No change for campaigns: they pass a null offer.

### Frontend: `kothaai-merchant-app`
| # | File | Action |
|---|---|---|
| 12 | `src/features/designer/components/GeneratePosterModal.tsx` | Replace `featureNames` + `offerId` state, the feature chips fieldset and the needs-offer fieldset with one `focus` state: `{kind:'ALL'} \| {kind:'FEATURE',name} \| {kind:'OFFER',id}`, default ALL, reset on open and on a new pick. A radio fieldset after the design cards. Feature options appear when the pick is a service and the type `usesFeatures`. Offer options come from `useOffers(open && !!subject)` covering the pick with `offerStatus` ≠ ENDED; an upcoming one reads "Offer · starts {date}". Small links under the list: "Create an offer" (always) and "Add Core Feature" (a service with no features); both reuse the existing `OfferFormModal` / `ServiceFormModal` wiring. An offer created here is auto-focused when it covers the pick and hasn't ended. Submit sends `featureNames: [name]` or `offerId` from the focus. Remove `needsOffer`, `toggleFeature`, and the `(needsOffer && !offerId)` disable rule |
| 13 | `src/features/designer/api/galleryApi.ts` | Remove `PosterTypeOption.needsOffer`. Fix the `PosterType` / `featureNames` / `offerId` comments |
| 14 | `en.json` / `bn.json` `designer.poster` | Add `focus` "Which do you want to focus on?", `focusAll` "All features", `focusOffer` / `focusOfferUpcoming` ("Offer · until {{date}}" / "Offer · starts {{date}}"). Remove `features`, `featuresHint`, `offer`, `noOffers` and `noFeatures` if they're no longer used. Keep `addOffer` and `addFeature` |
| 15 | `~/ai/kothaai-merchant-app/CLAUDE.md` | Poster form note |

## Patterns reused
- **Offer block:** the brief lines and bank-logo handling from `OfferPosterGenerator` (moved, not rewritten).
  `PosterBrief.line()` already skips blank values.
- **Offer filtering:** `offerStatus` / `useOffers` from `features/offers`.
- **Single-pick radio:** the radio-list styling already used for the subject picker.

## Not doing
- Campaign posters stay as they are (no offer).
- No music-mood change for video posters with an offer.
- No DB change.

## Risks
- **Prompt edits change output for every design.** The no-offer path keeps today's rules word for word inside the
  conditional, so posters without an offer should look the same. The version bump marks the new prompts.
- **OFFER jobs already queued** when this deploys fail once, and their gallery card disappears.

## Verification
- **Backend:**
  - `JAVA_HOME=$(/usr/libexec/java_home -v 25) ./mvnw -q -o test-compile -DskipTests`.
  - `grep -rn "OFFER\b\|needsOffer\|OfferPosterGenerator\|offer-poster" src` shows only intended hits.
- **Frontend:**
  - `npx tsc -b --noEmit`, `npm run lint` (baseline 3), `npm run test -- --run`.
  - Locale parity test passes.
  - `grep -rn "needsOffer\|featuresHint\|noOffers" src` returns nothing.
- **Browser** at `localhost:4500/designer`, without submitting:
  - **Product:** no Offer design card. The focus list shows All features + its running/upcoming offers.
  - **Service:** the list also shows each core feature.
  - **Defaults and links:** All features is picked by default, and the "Create an offer" link opens the offer form.
