# Signup with a required package (2-step form, `?plan=<packageId>` pre-selects)

## Context
Today `/signup` only creates the account (company, email, password). Packages are picked later from `/billing/subscription-packages`. The new flow: every signup must choose a package. Paid packages go to EPS checkout and free ones are activated right away. A link like `/signup?plan=<packageId>` (for example from the kothaai.xyz pricing page) arrives with that package already selected on step 2.

Backend facts this relies on (verified in `kothaai-backend`):
- `GET /public/subscription-packages` lists packages with no session needed (`PublicSubscriptionPackageController`). It has the same fields as `SubscriptionPackage`.
- `POST /public/auth/signup` returns `accessToken` and sets the refresh cookie.
- `POST /payment-gateway/subscriptions` needs auth and a `billingAddress` (name, email and **phone** are required), even for free packages. A free package is activated on the spot and its `redirectUrl` points to the success page, so the frontend handles both cases the same way: `window.location.href = redirectUrl`.
- Checkout does not require a verified email on the backend.

No backend change is needed.

## Flow
1. **Step 1 – Account:** company name, email and password, as today. "Continue" runs `trigger(['companyName','email','password'])` and moves to step 2 only if those pass. Nothing is sent yet.
2. **Step 2 – Package:** a compact radio list of packages (name, price, credits, validity), with the `?plan=` one pre-selected, plus a required **phone** field. Buttons: Back, and a submit labelled "Activate free plan" or "Pay ৳X securely" depending on the selected price.
3. **Submit:** `signup` → `checkoutSubscription` (sends the new token in an explicit `Authorization` header, so it doesn't go through the store) → `setAccessToken` → `window.location.href = redirectUrl`. Billing address = `{ customerName: companyName, customerEmail: email, customerPhone: phone, customerCountry: 'Bangladesh' }`.
   - The token is only written to the store at the end. Writing it earlier would make `PublicOnlyRoute` redirect to the dashboard before checkout finishes.
   - **Signup fails** (for example, the email is taken): show the error on step 2. The user can go Back to fix it.
   - **Signup succeeds but checkout fails:** the account already exists. Set the token, `navigate('/billing/subscription-packages', { replace: true })` in the same tick, and show an error toast so the user can retry from the normal billing page.

## Changes

### `src/features/settings/api/subscriptionPackageApi.ts`
- Add `getPublicSubscriptionPackages()` → `apiClient.get('/public/subscription-packages')`, returning `SubscriptionPackage[]` (same shape).

### `src/features/billing/hooks/useSubscriptionPackages.ts`
- Add `usePublicSubscriptionPackages()` (queryKey `['public-subscription-packages']`) next to the existing hook.

### `src/features/payments/api/paymentApi.ts`
- `checkoutSubscription(payload, accessToken?)`: when a token is passed, send it as the `Authorization` header (`{ headers: { Authorization: \`Bearer ${accessToken}\` } }`). The request interceptor only sets the header when the store has a token, so this explicit header is the one used. Existing callers stay the same.

### `src/features/auth/api/schemas.ts`
- Add `signupWithPackageSchema = signupSchema.extend({ packageId: z.string().min(1, zodError('auth.validation.package')), phone: billingAddressSchema.shape.customerPhone })` and its `SignupWithPackageInput` type. `signupSchema` stays as the payload type for `signup()`.

### `src/features/auth/hooks/useSignup.ts` → replaced by `useSignupWithPackage.ts`
- `useMutation` whose `mutationFn` runs `signup({companyName,email,password})` and then `checkoutSubscription({ packageId, billingAddress }, accessToken)`. It returns `{ accessToken, redirectUrl }`, and on a checkout failure it throws a typed error that carries `accessToken`, so the form can handle the "account created, payment failed" case.
- Delete `useSignup.ts`. Its only caller is `SignupForm`, and it would be dead code otherwise (per the always-remove-dead-code rule).

### `src/features/auth/components/SignupForm.tsx`
- `useForm<SignupWithPackageInput>` with `defaultValues.packageId = searchParams.get('plan') ?? ''` (`useSearchParams`).
- `step` state: `'account' | 'package'`, with a small 2-step indicator at the top (`1 Account — 2 Package`).
- When the packages load, if `packageId` isn't in the list (bad or retired id), clear it so nothing invalid is pre-selected.
- Submit: on success, `setAccessToken` then `window.location.href = redirectUrl`. Failure handling is described under Flow.

### New `src/features/auth/components/SignupPackagePicker.tsx`
- Radio list with `register('packageId')`, sized for the 22rem auth card: one row per package with name, `formatCurrency(price)`, and credits/validity chips. A "Best value" tag uses `bestValueFlag`, and the selected row gets a brand ring.
- Loading → `Skeleton` rows. Error or empty → an inline message. The package validation error is shown below the list.
- Reuses `formatCurrency` (`@/shared/lib/currency.utils`) and the existing icons (`AiCreditsIcon`, `CalendarIcon`).

### i18n: `src/shared/i18n/locales/en.json` and `bn.json`
- `auth.signup.steps.account`, `auth.signup.steps.package`, `auth.signup.choosePackage`, `auth.signup.packagesLoadError`, `auth.signup.noPackages`, `auth.signup.paymentFailedAfterSignup`, `auth.validation.package`, and `common.actions.back` if it's missing.
- Reuse the existing labels `billing.packages.activateFree`, `billing.packages.paySecurely`, `billing.packages.activating`, `billing.packages.redirecting`, `billing.packages.bestValue` and `payments.fields.phone`.

## Verification
- `npm run lint`, `npm run build` (type-check), and `npm test` (`locales.test.ts` checks that the en and bn keys match).
- Manually on the local dev server:
  - `/signup` → step 1 validation blocks Continue → step 2 has no package selected → submit shows "select a package".
  - `/signup?plan=<paidId>` → step 2 has that package pre-selected → submit creates the account and redirects to EPS. After EPS sends the user back, `/billing/payment-result` loads with the session restored from the refresh cookie.
  - `/signup?plan=<freeId>` → the button reads "Activate free plan" → lands on the success page with an active subscription.
  - `/signup?plan=garbage` → nothing is pre-selected.
  - Existing email → error on step 2, and Back keeps the entered values.
  - Force checkout to fail (for example, block the request in devtools) → the user lands on `/billing/subscription-packages`, logged in, with an error toast.
