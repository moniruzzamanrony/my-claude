# Plan: one file at a time, 20MB images / 50MB videos, with an upload progress bar, using one shared approach

## Context
Today each upload site works differently:
- Some allow picking several files and some only one.
- Size limits vary: 5MB (merchant logo), 10MB (product images, service files), 50MB (video), and none at all for gallery uploads and campaign reel videos.
- No upload shows progress, only a spinner. There are no `onUploadProgress` calls anywhere.
- Service logos and docs wait until Save and go up in one big multipart request. With 20MB files that request can exceed the 50MB per-request limit.

Decisions confirmed with you:
- **Single pick:** the file chooser takes one file. It uploads immediately with a progress bar, and the picker is disabled until that upload finishes.
- **Services upload on pick:** service logos and docs move to upload-on-pick, like the feature demo files. The service form then saves only URLs.
- **Posts keep their deferred save:** post attachments still go up when the post is saved, and the Save shows one progress bar.
- **Limits:** every image and PDF (including the merchant logo) is limited to 20MB, and every video to 50MB. Front end and back end enforce the same numbers.

## Backend (`kothaai-backend`)
1. **One size rule in one place.** `shared/storage/StorageService.upload(MultipartFile, folder)` already handles every file a merchant uploads. Add `MAX_VIDEO_BYTES = 50MB` (for `video/*`) and `MAX_FILE_BYTES = 20MB` (images, PDFs, everything else). Reject anything larger with "`<name>` must be `<N>`MB or smaller."
   - Gallery, posts and the campaign reel get the limit through this too, with no changes in those services.
   - Then delete the now-duplicate checks:
     - `ServiceProfileService.FileKind.maxBytes` and its size check in `validate()`. The type check stays.
     - `ProductMediaService.MAX_FILE_SIZE_BYTES` and its check.
     - `MerchantService.MAX_LOGO_SIZE_BYTES` and its check.
   - The admin-only bank logo keeps its own 5MB check.
2. **`application.yml` (multipart):**
   - `max-file-size: 50MB` stays.
   - `max-request-size` goes from 50MB to 100MB, because a post can carry 4 images of 20MB each.
   - **Ops:** nginx `client_max_body_size` on the host must be at least 100M. It's not in the repo, so it needs updating on the server.
3. **Services take URLs instead of files:**
   - `POST /service-profiles/files` gains `@RequestParam kind` with values `DEMO | LOGO | DOC`. These map to the type checks: `DEMO` accepts image or video, `LOGO` image only, `DOC` image or PDF. Rename `uploadDemoFile` to `uploadFile(merchantId, kind, file)`.
   - `create` and `updateFull` drop their `logos` and `docs` `MultipartFile` lists:
     - Create now takes `logoUrls` and `serviceRelatedDocs` (a JSON string, the same way `ServiceProfileFullUpdateRequest` takes them).
     - The AI-autofill source check becomes `!serviceRelatedDocs.isEmpty()`.
   - Delete `docDescriptions`, `uploadAll`, `uploadDocs` and `countFiles` (if nothing else uses it), and `checkFileCount`'s file arithmetic. The count check stays on list sizes.
   - Update the comments that mention "multipart create/full-update".

## Frontend: shared building blocks (new)
- **`src/shared/lib/upload.ts`**
  - `MAX_IMAGE_BYTES = 20MB`, `MAX_VIDEO_BYTES = 50MB`, `MAX_PDF_BYTES = 20MB`. These match `StorageService`.
  - `type UploadKind = 'image' | 'video' | 'pdf'`.
  - `acceptFor(kinds)` builds the `accept` string.
  - `uploadProblem(file, kinds)` returns `{ key, params } | null` for a wrong type or a file that's too large.
  - `type OnUploadProgress = (percent: number) => void`.
  - `withUploadProgress(file, onProgress?)` returns the axios config `{ onUploadProgress }`, with percent = `loaded / (total ?? file.size)` capped at 99 until the server responds.
- **`src/shared/lib/useSingleUpload.ts`**
  - `useSingleUpload<T>({ kinds, upload: (file, onProgress) => Promise<T>, onUploaded: (result: T, file: File) => void })` returns `{ accept, progress: number | null, isUploading, pick(file) }`.
  - `pick(file)` validates the file and shows the problem as a toast, then tracks progress. On failure it shows `getApiErrorMessage(err, t('common.upload.failed'))`.
  - This is the only upload flow in the app.
- **`src/shared/ui/UploadProgress.tsx`**
  - `ProgressBar({ percent })`: the track and gradient fill taken from `ImportProductModal.tsx:173-180`. Switch `ImportProductModal` over to it so the bar exists only once.
  - `UploadProgress({ percent })`: the text "Uploading… 42%" with the bar underneath, for button-style pickers.
- **`src/shared/ui/MediaPickerTile.tsx`**
  - Moved from `features/services/components/MediaPickerLabel.tsx`, and the old file is deleted.
  - Props: `{ label, accept, progress: number | null, onFile(file) }`.
  - Always a single pick, so the `multiple` prop is removed.
  - Shows a mini bar and the percent while uploading, with the input disabled.
- **i18n (en and bn), new `common.upload.*` keys:**
  - `notAllowed` ("{{name}} can't be uploaded here.")
  - `tooLarge` ("{{name}} is larger than {{max}}MB.")
  - `uploading` ("Uploading… {{percent}}%")
  - `failed`
  - Delete the keys these replace:
    - `services.files.tooLarge`, `services.files.notImage*`, `services.files.uploading`, `services.files.uploadFailed`
    - `services.files.new`, which only the pending tile used
    - `services.video.*`
    - `products.images.tooLarge`, `products.images.notImage`, `products.images.uploading`, `products.images.uploadFailed`
    - `settings.form.notImage`, `settings.form.logoTooLarge`, `settings.form.uploading`
    - `designer.picker.uploading`, `designer.picker.uploadFailed`, `designer.picker.uploaded_other`
  - Update `settings.form.logoHint` to "up to 20MB".

## Frontend: apply the shared building blocks at every upload site
In every upload API function, add an `onProgress?` argument and pass it as `withUploadProgress(file, onProgress)`. In every mutation hook, change the variables to `{ file, onProgress }` and keep the existing cache invalidation.

| Site | Change |
|---|---|
| Service feature demo files: `services/components/FileUrlListField.tsx` | Use `useSingleUpload` and `MediaPickerTile`. Add a `kinds` prop: `['image','video']` for demo files and `['image']` for logos. Delete `Promise.all` and the local size constants. |
| Service logos: `ServiceInfoTab.tsx` | Replace `PendingMediaListField` with `FileUrlListField kinds={['image']}` bound to `logoUrls`. |
| Service docs: `services/components/DocListField.tsx` | Picking a doc uploads it at once (`uploadServiceFile(file, 'DOC', onProgress)`) and adds `{url, description: ''}` to the docs. Delete the pending-doc props and show `UploadProgress` while it uploads. |
| Service API: `services/api/serviceProfileApi.ts` | `uploadServiceFile(file, kind, onProgress)`. Create sends `logoUrls` and `serviceRelatedDocs`. Delete `PendingDoc`, `ServiceFiles`, the file appends in `toCreateFormData` / `toFullUpdateFormData`, and `docDescriptions`. Clean up `useCreateServiceProfile`, `useUpdateServiceProfileFull` and `ServiceInfoTab`: remove `logoFiles`, `docFiles` and `markFilesSaved`'s file reset. |
| Services dead code | Delete `PendingMediaListField.tsx`, `PendingMediaTile` (in `MediaTile.tsx`), `hooks/useObjectUrl.ts` and `components/fileLimit.ts`. Single pick plus hiding the picker at `MAX_FILES` already covers the file limit. |
| Product images: `products/components/ProductImagesPanel.tsx` | `MediaPickerTile` plus `useSingleUpload(['image'])`, one file per request on the existing endpoint. Hide the picker at `MAX_IMAGES`, and delete the multi-file count check and `MAX_FILE_SIZE_BYTES`. |
| Merchant logo: `settings/components/ProfileSettingsForm.tsx` | `useSingleUpload(['image'])` plus `UploadProgress`. Delete `MAX_LOGO_SIZE_BYTES` and `handleLogoChange`'s checks. |
| Gallery "upload from device": `designer/components/GalleryBrowser.tsx` | Single pick and `useSingleUpload` (kinds come from `mediaKind`). Delete the loop. Add the client-side size and type checks it lacks today, plus `UploadProgress`. |
| Campaign reel video: `campaign-maker/CampaignReviewPage.tsx` / `CampaignPostCard.tsx` | `useUploadCampaignReelVideo` takes `onProgress`, and the card shows `UploadProgress` in place of the bare busy state. |
| Posts (deferred): `post-planner/api/postApi.ts` `createPost` / `updatePost` | Take `onProgress` only when the save carries files. `SinglePostForm.tsx` and `DayPlanForm.tsx` (`saveActiveDay`) show `UploadProgress` above `FormActions` while saving. Files are already limited to 20MB/50MB when picked through the gallery picker. |

## Verification
- **Front end:** run `npx tsc -b --noEmit` in the merchant app, and `grep` that none of the deleted keys or symbols are still referenced (`PendingDoc`, `ServiceFiles`, `MediaPickerLabel`, `withinFileLimit`, `useObjectUrl`, the old i18n keys). Make sure en.json and bn.json still have the same keys.
- **Back end:** run `./mvnw -q compile` and the existing tests.
- **Manual check (`npm run dev` and the backend):**
  - For each site (service logo, doc and demo file; product image; merchant logo; gallery upload; reel video; a post with 4 images): the chooser allows only one file, and the bar climbs to 100% (use DevTools network throttling "Fast 3G" to see it).
  - A 25MB image and a 60MB video are rejected by the client toast, and also by the server if the client check is bypassed.
  - A service created and edited with logos and docs reloads with them.
  - AI autofill with only a doc as its source still starts.
