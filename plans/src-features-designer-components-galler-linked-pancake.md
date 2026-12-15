# Keep post uploads in the gallery ("Uploaded" chip)

## Context
When a merchant adds a photo or video **from their computer** while making a post (single post form or post planner),
it is attached to that post only. To use it again they must find and upload it again. Wanted: every such local upload
is also saved to the Designer gallery, under a new **"Uploaded"** chip, so it can be picked again later (gallery page
and the post form's "Pick from gallery").

Today the gallery has no idea where a row came from (`gallery` table: no source column), and at save time a gallery
pick and a local upload are both plain `File`s in the multipart `attachments` part - indistinguishable.

## Approach

### Backend (`kothaai-backend`)
1. **`designer/gallery/GallerySource.java` (new)** - `GENERATED(0)`, `UPLOADED(1)`, int code + nested `JpaConverter`
   (same shape as `GenerationStatus`).
2. **`Gallery.java`** - `source` column (not null). **`GalleryResponse`** - add `source`.
3. **Liquibase** - append `1.3.1-add-gallery-source` to `changes/1.3.1-update-db.xml`: `gallery.source INTEGER NOT NULL
   DEFAULT 0` (every existing row = GENERATED).
4. **`GalleryService`**
   - `fileUploaded(merchantId, fileName, bytes, mimeType)`: like the existing `fileGenerated` (L429-452) - uploads its
     **own copy** to `designer-gallery/<merchantId>` (lesson: never share a storage key; gallery delete and post delete
     each delete by key), saves a `COMPLETED` row with `source = UPLOADED`, title = file name without extension,
     publishes `GalleryEvent.saved` (live grid update via SSE).
   - List: optional `source` filter. Counts: return the three status counts for GENERATED rows plus `UPLOADED`
     (one map, `Map<String, Long>`), so the chips stay consistent.
   - Check `countByMerchantIdAndStatusAndCreatedDateGreaterThanEqual` callers (daily design limits) - make them count
     GENERATED only, so uploads never use up a plan limit.
5. **`GalleryController`** - `source` request param on `GET /galleries`.
6. **Posts** - `PostController` create/update accept an optional `saveToGallery` list (one boolean per `attachments`
   file, same order). `PostService.addAttachments` registers an **after-commit** hook that files the flagged files with
   `galleryService.fileUploaded(...)`, best effort (logged, never fails the post) - same spirit as
   `CampaignGalleryFiler`. A rolled-back post files nothing.

### Merchant app (`kothaai-merchant-app`)
7. **Mark real device uploads** - `promotions/components/post-planner/mediaPreview.ts`: module `WeakSet<File>` with
   `markDeviceUpload(file)` / `isDeviceUpload(file)`. `FacebookPostForm.handleFilesChange` (the only path that sees
   computer uploads) marks each file. Gallery picks (`downloadGalleryImage`) and product photos stay unmarked - so a
   gallery item reused in a post is never copied back.
8. **`post-planner/api/postApi.ts`** `createPost`/`updatePost` - append `saveToGallery` (`isDeviceUpload(file)`) next to
   each `attachments` file. Covers SinglePostForm and the planner's DayPlanForm (both call these).
9. **Gallery UI**
   - `designer/api/galleryApi.ts`: `GallerySource` type, `source` on `GalleryImage`, `source` in `GalleryListFilters`,
     counts type gains `UPLOADED`.
   - `GalleryBrowser.tsx`: chips become All / Queued / Designing / Ready / **Uploaded**. Status chips send
     `source=GENERATED`, Uploaded sends `source=UPLOADED`, All sends neither. Uploaded empty-state text.
   - `GalleryImageCard.tsx`: an uploaded row shows an "Uploaded" badge instead of "Ready"; Reuse stays hidden (it needs
     a product + template); Download, View, Delete, and "Use this image/video" in the picker work as for designs.
   - `en.json` / `bn.json`: `designer.status.UPLOADED`, `designer.gallery.emptyByStatus.UPLOADED`, card badge.

## Not doing
- An "Upload" button on the gallery page itself (only post-time uploads, as asked).
- De-duplicating the same file uploaded in two different posts (each becomes its own gallery row).
- Admin app (no gallery there).

## Notes / risks
- Storage: each uploaded file is stored twice (post's copy + gallery's copy) - deliberate, so deleting either side is safe.
  Videos are capped at 50MB per upload.
- Picker in a Reel/photo-only post still filters by media kind (`mediaKind` VIDEOS/IMAGES), uploads included.

## Verification
- Backend: `JAVA_HOME=$(/usr/libexec/java_home -v 25) ./mvnw -q -o compile` and `test-compile` (don't run `./mvnw test`
  - it boots the app on the dev DB). Developer restarts their instance; Liquibase adds the column.
- App: `npx tsc -b --noEmit`, `npm run lint` (baseline 4 errors), `npx vitest run` (locale parity test).
- Manual: create a post with one local photo + one gallery pick -> after save the gallery's Uploaded chip shows only the
  local photo (live, no refresh); use it in a new post via "Pick from gallery"; delete the original post -> the
  gallery copy still opens; delete the gallery copy -> the post's attachment still shows. Repeat with a video in a
  Reel and in the post planner.
