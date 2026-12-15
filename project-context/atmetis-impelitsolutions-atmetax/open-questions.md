# Open questions
Prioritised. Answered items move to `team-preferences.md` → Explicit.

## High priority
1. ~~DB migrations~~ — **Answered 2026-12-15:** rely on `ddl-auto=update`, no changesets (see team-preferences Explicit). Remaining sub-question: should the stale changelog be deleted or kept?
2. **System variables for existing schemas:** How do pre-existing schemas get new `SYS_*` variables (e.g. main/outbuilding from issue 454)? Manual re-creation, clone, or a planned backfill? (KI-3)
3. **Recompute on building-details save** (`SessionCRUDServiceImpl.java:147`): when/why will compute be re-enabled? Is the stale result acceptable meanwhile? (KI-2)
4. **Report endpoint** (`ReportGeneratorServiceImpl.java:223-302`): is the broken report known and tracked? (KI-1)
5. **Release cadence:** develop is 72 commits ahead of main (no release since 2025-12). When is the next `main` merge/tag?

## Medium priority
6. ~~Angular style~~ — **Answered 2026-12-15:** match existing feature module, `UntypedFormGroup`. (Still open: `inject()` vs constructor injection — default to constructor per observed pattern.)
7. ~~Tests~~ — **Answered 2026-12-15:** optional, add when practical.
8. ~~`@Transactional`~~ — **Answered 2026-12-15:** `jakarta.transaction.Transactional`.
9. Is `DELETE /api/formula-response/...` intentionally admin-only? (KI-4)
10. Feature-branch commit message format: `<issue#>: <summary>`? (Squash title is GitLab default.)
11. Are committed secrets (`R/application.properties:9`) rotated/overridden in stage/prod? Plan to remove? (KI-6)

## Low priority
12. Is Bag-Webapp only a data populator (shared DB) or is an HTTP integration planned?
13. Calibri font jar committed — licensing cleared?
14. Should `Documents/` stale files be updated or archived?
15. Is the FirefoxNightly CI Karma dependency intentional?

## Investigation limitations
- GitLab issues/MRs/review threads not accessible (no `glab`, no token, project private → API 404). Review-derived preferences are absent.
