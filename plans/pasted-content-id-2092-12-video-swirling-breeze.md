# 12. Video Preview — Gallery & My Posts

## Context
Merchants should be able to watch a generated video without downloading it first. Some of this exists already, but it's hard to find, and the code is split up:

- **Gallery** (`features/designer/components/GalleryImageCard.tsx`, `GalleryBrowser.tsx`): a video card shows a still first frame and a small "Video" pill. The card's main button is **Download**. Clicking the thumbnail does open a preview modal, but nothing tells the user that. In the picker, clicking the thumbnail adds the video to the post straight away, so the only way to watch it first is a menu item.
- **My Posts** (`features/promotions/components/my-posts/PostRow.tsx`): the row thumbnail is a muted `<video>` with no play icon, and clicking it does nothing. To watch the video you have to open **View Post**, then click the media.
- **Duplication:** the same "thumbnail with play badge + full-size player" is written separately in `postDisplay.tsx` (`MediaThumbnail` + `MediaLightbox`) and `GalleryBrowser.tsx` (preview modal body). Each copy behaves differently. For example, the post lightbox doesn't close on Escape.
- **First frame:** on iOS Safari, `preload="metadata"` alone shows a black tile instead of the first frame.

Goal: build one shared media preview and use it on both screens. Every video thumbnail then looks the same and plays in place with one click.

## Approach

### 1. New shared module `src/shared/ui/MediaPreview.tsx`
It is moved out of `features/promotions/components/postDisplay.tsx` and made generic:
- `PreviewMedia` type `{ url: string; isVideo: boolean }`. This replaces `PostPreviewMedia`, which nothing outside postDisplay uses.
- `MediaThumbnail({ media, className, badgeSize? })`: for an image, `<img loading="lazy">`. For a video, a muted, `playsInline`, `preload="metadata"` `<video>` with `src={url + '#t=0.1'}` so the first frame shows on iOS, plus a centred play badge. Grids never load or autoplay the full video. Only the preview does.
- `MediaPlayer({ media, className })`: the full-size view. For an image, `<img>`. For a video, `<video controls autoPlay playsInline>` with an empty captions `<track>`.
- `MediaLightbox({ media, onClose })`: a full-bleed dark overlay built on a native `<dialog>` with `showModal()`, rendered through a portal (same pattern as `shared/ui/Modal.tsx`). That gives Escape-to-close, focus trapping and correct stacking, including when it opens on top of `PostDetailsModal`. It shows `MediaPlayer` and a close button.

### 2. My Posts
- `postDisplay.tsx`: delete the local `MediaLightbox`, `MediaThumbnail` and `PostPreviewMedia`, and import the shared ones. `MediaGrid` keeps its layout logic.
- `PostRow.tsx`: make the thumbnail a `<button>` that opens `MediaLightbox` for `post.attachments[0]` (state lives inside the row). Use `MediaThumbnail` with the small badge so video rows show a play icon. A row with no media keeps its placeholder and is not clickable. **Result:** a video in My Posts plays with one click from the list, and still plays from View Post too.

### 3. Gallery
- `GalleryImageCard.tsx`: draw the ready thumbnail with `MediaThumbnail`, which adds the centred play badge and keeps the hover-scale class. Remove the bottom-left "Video" pill, since the play badge already says it's a video. The thumbnail now always calls `onPreview`, in the picker too. The **Use video / Use image** button on the card still picks straight away, and the preview already has a **Use** button. Rule everywhere: thumbnail = preview, button = action.
- `GalleryBrowser.tsx`: in the preview modal, replace the inline `<video>`/`<img>` with `<MediaPlayer>`. The title, date, Download and Use buttons stay.

### 4. Cleanup (dead code / i18n)
- Move `promotions.preview.playVideo`, `closePreview` and `viewLarger` to `common.preview.*` in `shared/i18n/locales/en.json` and `bn.json`, because the shared module now uses them. `viewMore` stays under promotions.
- Delete `designer.card.video` from both locale files once the pill is gone. Also delete any imports left unused (`PlayIcon`/`XIcon` in postDisplay and GalleryImageCard, `isVideo` usage checks).

## Files
- **new** `src/shared/ui/MediaPreview.tsx`
- `src/features/promotions/components/postDisplay.tsx`
- `src/features/promotions/components/my-posts/PostRow.tsx`
- `src/features/designer/components/GalleryImageCard.tsx`
- `src/features/designer/components/GalleryBrowser.tsx`
- `src/shared/i18n/locales/en.json`, `bn.json`

Reuse: `isVideo()` (`designer/api/galleryApi.ts`) and `attachment.mediaType === 'VIDEO'` to build `PreviewMedia`, plus `PlayIcon`/`XIcon` from `shared/ui/icons.tsx`.

Out of scope (could adopt the shared pieces later): `MediaTile`, `FacebookPostForm`, `CampaignPostCard`, `ReelsPreview`, `MessageMedia`.

## Verification
1. `npm run build`, `npm run lint`, `npm test`. They must pass, with no unused-import warnings.
2. `npm run dev`, then:
   - **Gallery page:** video cards show the first frame and a centred play badge. Clicking the thumbnail opens the modal and the video plays with controls. The Network tab shows no full download until it plays. Download still works.
   - **Gallery picker** (post form → pick from gallery, including the Reel picker): clicking the thumbnail previews, **Use video** in the modal attaches it, and the card's **Use video** button attaches directly.
   - **My Posts:** a video row shows a play badge. Clicking it opens the lightbox and plays. Escape and the ✕ both close it. View Post → clicking the media still plays, and Escape closes only the lightbox, not the details modal.
   - Switch to Bangla to check the labels, and check on mobile width / iOS Safari that the first frame shows.
