# React Native (Expo, TypeScript, Expo Router)

Default to Expo. Never use the deprecated `react-native init`. Bare React Native only on
explicit request, via the community CLI the RN docs currently point to.

## Questions (one round)

- Platforms: **Android + iOS** (default) / one of them / plus web.
- Navigation: **Expo Router, tabs or stack** depending on the screens.
- Backend API: none / existing REST API (base URL). Add TanStack Query + a typed client if one exists.
- Native features: camera, location, notifications, biometrics, file system… Add only the
  ones named.
- App identifiers: iOS `bundleIdentifier` and Android `package` (reverse-DNS).
- EAS Build / Submit setup: **no** (default) / yes (needs an Expo account → user action).
- Product purpose, users and screens: needed for the design workflow.

## Versions

Run `node --version` against the Node requirement of the current Expo SDK. `create-expo-app@latest`
picks the current SDK. After setup, run `npx expo-doctor`.

## Initialization

```bash
npx create-expo-app@latest <name> --template default
cd <name>
npm run reset-project      # if present: moves the example app out of the way. Review it, then remove the example folder.
```

Run `npx create-expo-app@latest --help` first if flags change. **Install native-aware
packages with `npx expo install <pkg>`** so versions match the SDK.

## Additions

- Lint: `npx expo lint` (sets up `eslint-config-expo`); Prettier with
  `eslint-config-prettier`, following Expo's ESLint guide.
- Tests: `npx expo install jest-expo jest @types/jest -- --save-dev` plus
  `@testing-library/react-native`; `"jest": { "preset": "jest-expo" }`.
- Typed routes: enable `experiments.typedRoutes` in `app.json`.
- Storage: `expo-secure-store` for tokens and secrets; AsyncStorage only for non-sensitive data.

## Structure

Pick one layout and use it consistently. Expo Router supports `src/app`:

```
src/
├── app/                    # routes only: _layout.tsx, (tabs)/_layout.tsx, index.tsx, +not-found.tsx
├── features/<feature>/     # components/, hooks/, api/, types.ts
├── components/             # shared UI built on the theme
├── theme/                  # colors.ts, typography.ts, spacing.ts, useTheme.ts (light/dark)
├── lib/                    # api-client.ts, env.ts, storage.ts
└── hooks/
assets/                     # icons, splash, fonts
```

## Rules

- Strict TypeScript; typed route params.
- Platform-specific code only when needed: `Platform.select` for small differences,
  `.ios.tsx` / `.android.tsx` files for large ones.
- Safe areas (`react-native-safe-area-context`), keyboard avoidance on forms, and
  `Pressable` with visible pressed states.
- Permissions: request at the point of use with a rationale. Declare them in `app.json` /
  config plugins. Handle the "denied" state.
- Env: `EXPO_PUBLIC_*` is inlined into the bundle and is public. No secrets in the app.
- Accessibility: `accessibilityLabel` / `accessibilityRole`, dynamic type respected,
  targets ≥ 44pt / 48dp, reduce-motion respected.
- Lists use `FlatList` / `FlashList` with stable keys; never a `ScrollView` over unbounded data.

## Scripts

`start`, `android`, `ios`, `web`, `lint`, `format`, `format:check`, `typecheck`
(`tsc --noEmit`), `test` (`jest`), `doctor` (`expo-doctor`).

## Starter

Root `_layout.tsx` with theme provider, fonts and safe area; navigation for the screens
from the design discovery; a real first screen with loading / empty / error states;
and one component test.

## Verification

- `npx tsc --noEmit`, `npx expo lint`, `npx jest`, `npx expo-doctor`.
- Bundle check without a device: `npx expo export --platform android` (and `ios`). It must succeed.
- Visual QA: an iOS Simulator or Android emulator if available, else `npx expo start --web`
  in a browser as an approximation. Say which was used. A real-device check is
  `NEEDS USER ACTION` if none was possible.

## References

- Create a project: https://docs.expo.dev/get-started/create-a-project/
- Expo Router: https://docs.expo.dev/router/introduction/
- ESLint and Prettier: https://docs.expo.dev/guides/using-eslint/
- Unit testing with Jest: https://docs.expo.dev/develop/unit-testing/
- Environment variables: https://docs.expo.dev/guides/environment-variables/
- SecureStore: https://docs.expo.dev/versions/latest/sdk/securestore/
- Permissions: https://docs.expo.dev/guides/permissions/
- EAS Build: https://docs.expo.dev/build/introduction/
- React Native environment setup: https://reactnative.dev/docs/environment-setup
- React Native accessibility: https://reactnative.dev/docs/accessibility
