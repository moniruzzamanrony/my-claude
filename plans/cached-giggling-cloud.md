# Upload quality — no change needed

## Context
The user wants files uploaded from a merchant's device stored at their original quality, with no compression.

## Finding
The backend already does this. No code change is needed.
- `src/main/java/xyz/kothaai/backend/shared/storage/StorageService.java`: `upload(MultipartFile, folder)` sends `file.getInputStream()` to storage as-is, and `upload(byte[], …)` stores the given bytes as-is. Neither resizes or re-encodes.
- None of the local-upload callers alter the bytes first: `ProductMediaService` (line 58), `PostService.addAttachments` (line 223), `GalleryService.fileUploaded` (line 465, which stores a byte-for-byte copy), `MerchantService` logo, `BankService` logo, `ServiceProfileService` files, and `ProductImageGenerateTemplateService` demo image.
- The only re-encode in the codebase is `GeminiImageEmbeddingClient`, which converts images to PNG in memory for the AI embedding. That copy is never stored.
- The upload limits only reject files. They never shrink them: 50MB per request (`application.yml` `spring.servlet.multipart`) and 10MB per product image.

## Outside this backend
- Facebook and Instagram re-compress media when it's posted. That happens on Meta's side and the backend can't control it.
- If the merchant web app compresses images before uploading, that would be in the frontend repo, not here.

## Plan
No changes.
