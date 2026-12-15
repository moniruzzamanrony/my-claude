# Backend product/service search for every picker

## Context
Several pickers load the whole catalog once (`useProducts()` = one 500-row page, `useServiceProfiles()` = every service) and filter it in the browser. The user wants them all to work the same way: the merchant types a name, a **debounced backend search** returns matches, and they pick from the results.

The four pickers in scope:

| Picker | File | Today |
|---|---|---|
| Poster / video subject | `src/features/designer/components/GeneratePosterModal.tsx` | inline search box + radio list, client filter (products + services) |
| Campaign subjects (multi) | `src/features/promotions/components/campaign-maker/CampaignSubjectPicker.tsx` | inline search box + checkbox list, client filter (products + services) |
| AI post content: service | `src/features/promotions/components/post-planner/AIGenerateContentModal.tsx` | `SearchableSelect`, services filtered client-side (products already use `useProductSearch`) |
| Order form: product | `src/features/products/components/OrderFormModal.tsx` | plain `<select>` over `useProducts()` |

## Backend (`kothaai-backend`)
1. **Products: filter to active ones on the server.** Add `ACTIVE` to `product/ProductListFilter.java`, and handle it in `ProductService#getForMerchant` (`cb.isTrue(root.get("active"))`) next to the existing `INACTIVE` branch. `GET /products?search=&status=ACTIVE&size=20` then returns only usable products, so a 20-row limit isn't eaten up by inactive rows. The products page filter is unaffected; `ACTIVE` is only added.
2. **Services: new paginated search endpoint.** Add `GET /service-profiles/search?search=&page=0&size=20` to `service/ServiceProfileController.java`.
   - Returns `ApiResponse<PagedResponse<ServiceProfileResponse>>`, the same paged shape as `GET /products`.
   - Contents: the merchant's **active** services whose name contains the text (case-insensitive), newest first.
   - `size` is clamped like the products endpoint does.
   - Backed by a `Page<ServiceProfile>` repository method in `ServiceProfileRepository` (`findByMerchantIdAndActiveTrueAndNameContainingIgnoreCase(merchantId, name, Pageable)`) and a `ServiceProfileService#search`.
   - Each item is a full `ServiceProfileResponse`, so `coreFeatures` comes along for the poster modal.
   - `GET /service-profiles` itself is unchanged; the Services page still uses it.

**Both search APIs are paginated** (`page`, `size` in; `totalPages` out), and the UI below loads further pages as the merchant scrolls.

## Frontend (`kothaai-merchant-app`)

### Shared pieces
- **`src/shared/lib/useDebouncedValue.ts`** (new): `useDebouncedValue(value, delayMs = 300)`, the same `setTimeout` pattern `GalleryBrowser`/`ProductsPage` already write inline.
- **`useProductSearch(search)`** in `src/features/products/hooks/useProducts.ts`, rebuilt on `useInfiniteQuery`:
  - debounce the trimmed text internally
  - each page requests `getProducts(page, 20, { search, status: 'ACTIVE' })`, and the client-side `.filter(active)` goes
  - `getNextPageParam` returns `page + 1` while `page + 1 < totalPages`
  - returns `{ items` (all loaded pages flattened)`, isLoading` (first page only)`, hasMore, isLoadingMore, loadMore }`
  - fix `SEARCH_RESULT_SIZE` (currently `200000000`) to `20`
  - stays disabled while blank, so an empty box shows "Type to search"
  - `GenerateAIImageFormModal` and `AIGenerateContentModal` switch to `.items` and get the debounce and paging for free.
- **`'ACTIVE'`** added to `ProductStatusFilter` in `productApi.ts`.
- **`searchServiceProfiles(search, page, size)`** in `src/features/services/api/serviceProfileApi.ts`, returning `PagedResponse<ServiceProfile>` via `fromSpringPage` (`src/shared/lib/pagination.ts`). A **`useServiceSearch(search)`** hook (new file in `src/features/services/hooks/`) mirrors `useProductSearch` with the same return shape.
- **Loading more on scroll:** a new **`src/shared/ui/LoadMoreRow.tsx`** goes at the end of a scrolling result list.
  - While `hasMore`, it renders a sentinel that calls `loadMore()` when it scrolls into view (`IntersectionObserver`, rooted on the list).
  - It shows "Loading more..." while the next page is fetching, and a "Load more" button as a fallback.
  - Already-loaded rows stay on screen while the next page arrives (only the first page shows the skeleton).
- **`SearchableSelect`** (`src/shared/ui/SearchableSelect.tsx`) gets optional `hasMore` / `isLoadingMore` / `onLoadMore` props and renders `LoadMoreRow` under its options. Pickers that don't pass them behave as today.
- **`useProduct(id)`** hook over the existing `getProduct(id)` (`productApi.ts:212`), for the order form's edit mode.
- **Delete `useProducts()` and `PICKER_PAGE_SIZE`**, which have no callers left after this (per the "always remove dead code" rule).

### Pickers
- **GeneratePosterModal and CampaignSubjectPicker:** keep the current look (Products/Services tabs, search box, radio or checkbox rows), but:
  - fill the rows from `useProductSearch` / `useServiceSearch` for the active tab
  - before anything is typed, show "Type to search" instead of the whole catalog
  - show a loading state while the first page loads, then load further pages on scroll through `LoadMoreRow` inside the `max-h-52` list
  - **Poster modal:** store the picked `Product` / `ServiceProfile` object in state, not just `{type, id}`. Offers (`product.offers`) and core features (`service.coreFeatures`) are read from it today via `products.data` / `services.data`, and those lists go away. Show the picked item as a small "Selected: <name>" line so it stays visible after the merchant searches again.
  - **Campaign picker:** already lists picked subjects (with names) below, so it only needs the data swap.
- **AIGenerateContentModal (services):** feed the `SearchableSelect` from `useServiceSearch(serviceQuery)` and remove the client-side `useMemo` filter and the "a shop has a handful of services" comment. Pass `hasMore` / `onLoadMore` for both the service and the product dropdowns.
- **GenerateAIImageFormModal (products):** pass `hasMore` / `onLoadMore` to its existing `SearchableSelect`.
- **OrderFormModal:**
  - replace the `<select>` with a paging `SearchableSelect` + `useProductSearch`, wired to the form's `productId` through `setValue`
  - get the unit price from `useProduct(productId)`, so edit mode prices correctly before anything is searched
  - keep the existing order's name visible via `order.productName` until another product is picked.

### i18n
Add "Type to search", "Loading more..." and "Load more" strings where a picker lacks them, in `en.json` and `bn.json`. Reuse `promotions.generate.typeToSearch` / `noProducts` / `noServices` where they already exist.

## Verification
- **Backend:** compile with `JAVA_HOME=…/ms-25.0.4.1 ./mvnw -q -o compile -DskipTests`. With a running backend, check that `GET /service-profiles/search?search=x` returns only active matches and `GET /products?status=ACTIVE&search=x` excludes inactive products.
- **Frontend:** `npx tsc -b --noEmit`, `npx oxlint` and `npx prettier --check` on the touched files.
- **Manual pass in the app** (watch the Network tab: one request per pause in typing, not per keystroke):
  - Paging: search a short term that matches more than 20 items. Scroll to the bottom of the list and confirm page 2 loads and is appended, and that the earlier rows stay. Confirm the loading row disappears on the last page.
  - Poster / video: search a product, pick it, confirm offers appear; search a service, confirm core features appear.
  - Campaign maker: pick from two different searches, and confirm both stay selected.
  - AI post content: search and pick a service.
  - Order form: create an order via search. Then edit an existing order and confirm the total uses the product's price before anything is typed.
