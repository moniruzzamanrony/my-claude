# Revert the outbuilding-surface confirmation dialog

## Context
Commit `6d4f3b8b` ("Add confirmation dialog for outbuilding surface area limit") added a confirm dialog shown on submit when the outbuilding total surface is over 5 m². The user doesn't want it in this MR.

That commit also renamed Java enums (`SYS_OUTBUILDING_*` → `SYS_OUT_BUILDING_*`, `OUTBUILDING_*` → `OUT_BUILDING_*`) in 4 server files. Those renames are not part of the dialog and **stay**, so a plain `git revert 6d4f3b8b` won't work. Only the 6 client files are reverted.

No later commit touches these 6 client files (checked with `git log`), so restoring them to their state before `6d4f3b8b` is exact and safe.

## Change
Restore the client files from the parent commit:

```
git checkout 6d4f3b8b^ -- \
  app/client/atmetax-client-app/src/app/dashboard/components/building-details-collector/building-details-collector.component.ts \
  app/client/atmetax-client-app/src/app/shared/components/confirmation-dialog/ConfirmationDialogConfig.ts \
  app/client/atmetax-client-app/src/app/shared/components/confirmation-dialog/confirmation-dialog.component.html \
  app/client/atmetax-client-app/src/app/shared/components/confirmation-dialog/confirmation-dialog.component.ts \
  app/client/atmetax-client-app/src/assets/i18n/en.json \
  app/client/atmetax-client-app/src/assets/i18n/nl.json
```

What this removes:
- `building-details-collector.component.ts`: `OUT_BUILDING_SURFACE_LIMIT`, the `ConfirmationDialogService` / `filter` imports and injection, the dialog branch in submit, `_emitPayload()` split (logic inlined back), `_exceedsOutBuildingSurfaceLimit()`.
- Shared confirmation dialog: the `yesButtonText` / `noButtonText` options (buttons go back to hardcoded "Yes"/"No").
- `en.json` / `nl.json`: the `outBuildingSurfaceConfirmation` keys.

Not touched: the 4 Java files (enum renames), and everything else on the branch.

Changes stay uncommitted unless the user asks for a commit.

## Verification
- `grep -rn "OUT_BUILDING_SURFACE_LIMIT\|outBuildingSurfaceConfirmation\|yesButtonText\|noButtonText" app/client/atmetax-client-app/src` → no hits.
- `git diff 6d4f3b8b^ -- <the 6 files>` → empty.
- Build the client (`npx ng build` in `app/client/atmetax-client-app`) to confirm it compiles.
