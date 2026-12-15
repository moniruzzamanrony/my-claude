# One "Attach" button → gallery popup with "Upload From Device"

## Context
Post media can be added two ways today: a dashed "+ Add" tile that opens the OS file picker (`FacebookPostForm.tsx:300-311`), and a "Pick From AI Gallery" badge that opens `GalleryPickerModal`. The badge is shown only on plans with `SINGLE_POST_GENERATE`. Device uploads reach the gallery only as a side effect of saving a post (`saveToGallery` flag → `PostService#keepUploadsInGallery`).

New flow: one prominent **Attach** button opens the gallery popup. The popup gets an **Upload From Device** button that uploads the chosen file(s) straight into the gallery's *Uploaded* tab. The user then picks from the grid, the same way they pick today; an upload is not auto-attached. Media rules stay as they are: a Reel takes video only, Instagram takes photos only, and feed posts and Stories take images or video. Campaign Maker's Reel card switches to the same popup with videos only.

## Ground rules
- **One implementation per concern.** The device upload lives only in `GalleryBrowser`'s picker. The `mediaKind` → file `accept` mapping is one exported constant. The post-format → gallery-kind mapping is one constant. No copy of the upload or accept logic goes in the post form or the campaign card.
- **Names say what the thing is.** It is "media" when it can be an image or a video, and "image" only when it really is one. A service method is an imperative verb, not an event name.
- **Nothing left unused.** Every symbol, prop, i18n key, DTO field and comment that this change orphans is deleted in the same change.

## Backend (`../kothaai-backend`)
1. **New endpoint** in `designer/gallery/GalleryController.java`: `@PostMapping(value = "/galleries/uploads", consumes = MULTIPART_FORM_DATA)` with handler `upload(merchant, @RequestParam MultipartFile file)` → `ApiResponse<GalleryResponse>` (201).
   - The plural `uploads` is a collection resource, matching how `/galleries` is named.
   - It rejects a content type that isn't `image/*` or `video/*` (400, using the controller's existing error style).
   - It takes one file per request, so each video stays under the 50MB multipart limit (`application.yml:69`).
   - No plan-feature guard, the same as listing.
2. Rename `GalleryService#fileUploaded(merchantId, fileName, bytes, mimeType)` to `saveUpload(String merchantId, MultipartFile file)`. It now returns the saved `Gallery` and reads the name, bytes and content type itself, so its only caller doesn't unpack the file. The existing `uploadTitle` helper and the SSE `publishAfterCommit` are reused as they are.
3. **Remove the dead path:** `PostService#keepUploadsInGallery` and its two calls (lines 177 and 353), and the `saveToGallery` field and comments in `post/dto/CreatePostRequest.java` and `UpdatePostRequest.java`. Also update the `GallerySource.java` comment that points at the old flow. No DB column is involved.

## Frontend
### API / hook (`src/features/designer/`)
- `api/galleryApi.ts`:
  - Add `uploadGalleryMedia(file: File): Promise<GalleryImage>`, which posts FormData `file` to `/designer/galleries/uploads`.
  - Add `export const GALLERY_MEDIA_ACCEPT: Record<GalleryMediaKind, string> = { ALL: 'image/*,video/*', IMAGES: 'image/*', VIDEOS: 'video/*' }`. This is the single source for the file-input `accept` and sits beside the `GalleryMediaKind` type it maps.
- `hooks/useGallery.ts`: add `useUploadGalleryMedia()`. It invalidates `GALLERY_QUERY_KEY` on success, the same way `useDeleteGalleryImage` does.

### Gallery popup: `GalleryBrowser.tsx` (picker variant only)
- In the picker `controls`, add an **Upload From Device** button: a `PRIMARY_BUTTON`-styled `<label>` around a hidden `<input type="file" multiple accept={GALLERY_MEDIA_ACCEPT[mediaKind]}>`.
  - It is gated by `const canUpload = variant === 'picker'`, next to the existing `canCreate` flags.
  - It is disabled and reads "Uploading…" while the mutation is pending.
- `handleUploadFromDevice(event)` uploads the files one after another with `mutateAsync`.
  - Afterwards it calls `setStatus('UPLOADED')`, which already resets to page 1 through the existing effect, so the new files sit at the top ready to pick.
  - It shows one toast with the count, and an error toast through `getApiErrorMessage` for any failure.
- Update `designer.picker.title` and `intro` copy to say "Pick or upload media".

### Post form: `FacebookPostForm.tsx`
- Remove the header gallery badge (256-265) and the dashed file-input tile (300-311).
- Add one **Attach** entry point, `AttachMediaButton` (its look is under *Form redesign* below).
  - It is shown when `!readOnly` and `images.length < maxImages`. The `canGenerate` gate is dropped, because every plan must be able to attach media.
  - It opens `GalleryPickerModal`.
- Replace `MEDIA_ACCEPT` with one mapping per post format, so the ternaries go:
  `const MEDIA_OPTIONS: Record<FacebookPostMedia, { galleryKind: GalleryMediaKind; attachLabelKey: string }>`
  - `video` → `VIDEOS` / `attachVideo`
  - `photos` → `IMAGES` / `attachImages`
  - `images` and `imageOrVideo` → `ALL` / `attachMedia`

  This replaces the inline `!offersImagePicks ? 'VIDEOS' : mediaKind === 'photos' ? …` on line 405 and the label ternary on line 261.
- Rename local names to say "media": `isImagePickerOpen` → `isMediaPickerOpen`, `addImages` → `addMedia`, `removeImage` → `removeMedia`. The `FacebookPostDraft.images` field keeps its name, because its callers (SinglePostForm, PostPlannerCreateForm) are outside this change.
- Delete what this leaves unused: `handleFilesChange`, the `ChangeEvent` import, the `markDeviceUpload` import and `MEDIA_ACCEPT`. Update the component's header comment ("upload, gallery/AI pick" → "attach from gallery or device").
- `addMedia` keeps its video/photo mixing check, and gallery picks already pass through it.

### Form redesign: `FacebookPostForm.tsx` (one component, so Single Post and the Post Planner both get it)
The redesigned form runs in the order the merchant works: write, add media, choose when. Each step is a clearly separated section.

```
┌ Post content ───────────────────────────────────────────┐
│ ┌─────────────────────────────────────────────────────┐ │
│ │ textarea                                            │ │
│ ├─────────────────────────────────────────────────────┤ │
│ │ 😊  ✨ Write with AI   🕘 AI history      120/63,206 │ │  ← composer toolbar
│ └─────────────────────────────────────────────────────┘ │
├ Images or Videos ─────────────────────────── 1 / 4 ─────┤
│ [thumb ×] [▶ thumb ×] [ + Attach Images/Videos ]        │
│ Up to 4 photos or videos.                               │
│ Photos of <product> - tap to add  [..] [..]             │
├ (schedule slot: Post now / date-time) ──────────────────┤
└─────────────────────────────────────────────────────────┘
```

1. **Composer.** The textarea and a toolbar sit in one bordered box. The toolbar sits under the text: emoji, Write with AI and AI history on the left, and the character count on the right, turning red when over the limit. Everything that acts on the text is now next to the text. The separate count line with its `-mt-3` hack goes away.
   - The toolbar reuses `EmojiPickerButton` and `AiGenerationStatusBadge` unchanged.
   - Moving the actions out of the label row leaves `Textarea`'s `labelAction` prop with no users, so remove it from `src/shared/ui/Textarea.tsx`.
2. **Media section.**
   - The header holds the section title (existing `mediaKind` title keys, via the new `MEDIA_OPTIONS` map) and a `count / max` counter. The counter replaces guessing why Attach is disabled.
   - **Empty state:** a full-width dashed drop-style card with `ImageIcon`, the bold label "Attach Images/Videos", and the sub-line "Pick from your gallery or upload from your device" (new key `promotions.form.attachHint`). One obvious first action.
   - **With media:** thumbnails grow from 80 to 96px and Attach becomes a compact tile at the end of the row (hidden at the max).
   - Videos get a `PlayIcon` overlay so they are told apart from photos at a glance.
   - The remove (×) button grows to a 24px hit area for touch.
   - The hint and the product-photo suggestions stay under the grid.
   - The empty card and the compact tile are **one** `AttachMediaButton` inner component with a `variant: 'empty' | 'compact'` prop, so there is no duplicated markup.
3. **Schedule last.** The `schedule` slot moves after the media section, right above the caller's submit buttons. The prop and both callers (`SinglePostForm`, `PostPlannerCreateForm`) are unchanged.
4. **Sections.** Sections are separated with a light divider (`border-t border-slate-100 pt-4`) instead of the current flat `gap-4` stack. The read-only "already posted" banner and the Story no-caption note keep their places.

### Campaign Reel card: `campaign-maker/CampaignPostCard.tsx`
- Replace the `<label><input type="file" accept="video/*">` (188-204) with a `<button>` of the same classes.
  - It sets `isVideoPickerOpen`, which renders `GalleryPickerModal` with `mediaKind="VIDEOS"`, `remaining={1}` and `onPick={onUploadVideo}`.
  - The Upload/Replace video labels stay.
- Delete `handleVideoChange` and the `ChangeEvent` import. Rename the prop `onUploadVideo` to `onVideoChosen`, since the card no longer uploads anything itself, and update its one caller `CampaignReviewPage.tsx:225`.
- `post-planner/AiGenerationStatusBadge.tsx:8`: its comment still mentions the "image-picker button", so drop that reference.

### Dead code from the old save-to-gallery flag
- `post-planner/mediaPreview.ts`: delete `deviceUploads`, `markDeviceUpload`, `isDeviceUpload` and `forgetDeviceUpload`.
- `post-planner/api/postApi.ts`: `appendAttachments` appends only `attachments`. Drop the `saveToGallery` append, the `forgetDeviceUpload` calls and the import.
- `GalleryPickerModal.tsx`: tidy its comments. Its props and behaviour stay unchanged.

### i18n (`src/shared/i18n/locales/en.json` and `bn.json`, kept in sync for `locales.test.ts`)
- Add `promotions.form.attachMedia` ("Attach Images/Videos"), `attachVideo` ("Attach Video"), `attachImages` ("Attach Images"), `attachHint` ("Pick from your gallery or upload from your device") and `mediaCount` ("{{count}} / {{max}}").
- Add `designer.picker.uploadFromDevice` ("Upload From Device"), `uploading`, `uploaded_one`/`_other` and `uploadFailed`.
- Remove `promotions.form.pickFromGallery`, `pickVideoFromGallery` and `add`. The only user of each is the code removed above.
- After the edit, grep for every removed symbol and key so nothing references it (`markDeviceUpload|isDeviceUpload|forgetDeviceUpload|saveToGallery|keepUploadsInGallery|fileUploaded|MEDIA_ACCEPT|pickFromGallery|pickVideoFromGallery|onUploadVideo`).

## Out of scope
Product images, the profile avatar and service documents keep their own direct uploads. They aren't post media.

## Verification
- Backend: `./mvnw -q compile`, then run the existing tests (e.g. `./mvnw test -Dtest='*Post*,*Gallery*'`).
- Frontend: `npm run lint`, `npm run typecheck` (or `tsc -b`) and `npm test` (this includes the locale parity test).
- Manual (`npm run dev`):
  1. Single Post (feed): Attach → popup → Upload From Device with 2 photos → the Uploaded tab shows both → pick one → it appears in the form. Picking a video next to photos still shows the "can't mix" toast.
  2. Reel: the popup lists videos only, and the file dialog accepts only video.
  3. Instagram (`photos`): only images are listed and accepted.
  4. Save a post with a gallery-picked file → no duplicate row appears in the Uploaded tab.
  5. Campaign Maker Reel card → Upload video → popup (videos) → upload and pick → the video is attached through `onUploadVideo`.
  6. On a plan without `SINGLE_POST_GENERATE`, the Attach button still shows and works.
  7. Redesign: the empty form shows the big Attach card, which turns into the compact tile once media is added and disappears at the max. The counter updates, videos show the play overlay, and the toolbar count turns red past 63,206. The schedule sits last in both Single Post and Post Planner, and the form looks right at mobile width.
