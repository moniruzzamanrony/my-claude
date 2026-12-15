# Android Native (Java, XML Views)

App source is **100% Java** with XML layouts and Android Views. No Jetpack Compose, and no
Kotlin source files.

## Questions (one round)

- Minimum SDK: propose a value from current platform distribution data (commonly 24–26)
  and confirm. Use the latest stable `compileSdk` / `targetSdk` (check Google Play's
  target-API requirement).
- Screens: single screen / several (then single-Activity + Fragments + Navigation
  component with an XML nav graph).
- Local database: **none** (default) / Room (Java annotation processor).
- Network API: **none** (default) / REST, using Retrofit + OkHttp (+ Gson or Moshi).
- Device permissions needed (camera, location, notifications…).
- `applicationId` / namespace (reverse-DNS).
- Gradle build script language: **Groovy DSL** (default here, keeps the repo Kotlin-free)
  / Kotlin DSL (Android Studio's own default).

## Toolchain

- JDK version required by the current Android Gradle Plugin (AGP). Check the AGP release
  notes and the compatibility table for the AGP ↔ Gradle ↔ JDK matrix.
- Android SDK: `$ANDROID_HOME` (macOS default `~/Library/Android/sdk`), with the platform
  for `compileSdk` and the build-tools installed (`sdkmanager --list_installed`).
- No Android SDK → `NEEDS USER ACTION` (install Android Studio or the command-line tools).
  Do not install it silently.

## Initialization

There is no official stand-alone CLI project generator. Use one of:

1. **Android Studio wizard** (canonical): *New Project → Empty Views Activity →
   Language: Java*, with the chosen minimum SDK and build-config language. Ask the user to
   run it, then continue from the generated project.
2. **Reproduce that template by hand** (default when the user wants it fully automated),
   using versions resolved from the official release pages:

```
settings.gradle                 # pluginManagement + dependencyResolutionManagement (google(), mavenCentral())
build.gradle                    # plugins { alias(libs.plugins.android.application) apply false }
gradle.properties               # org.gradle.jvmargs, android.useAndroidX=true, android.nonTransitiveRClass=true
gradle/libs.versions.toml       # version catalog: agp, appcompat, material, activity, constraintlayout, lifecycle, junit, androidx-test
gradle/wrapper/…                # generated with `gradle wrapper --gradle-version <compatible>`, never hand-written
local.properties                # sdk.dir=… (git-ignored)
app/build.gradle                # namespace, compileSdk, defaultConfig{applicationId,minSdk,targetSdk,versionCode,versionName,testInstrumentationRunner},
                                # buildTypes, compileOptions (Java version), buildFeatures { viewBinding true }
app/proguard-rules.pro
app/src/main/AndroidManifest.xml
app/src/main/java/<pkg>/MainActivity.java
app/src/main/res/layout/activity_main.xml
app/src/main/res/values/{strings,colors,themes,dimens}.xml, values-night/themes.xml
app/src/main/res/drawable/ + mipmap-anydpi/ (adaptive launcher icon from vector drawables)
app/src/main/res/xml/{backup_rules,data_extraction_rules}.xml
app/src/test/java/<pkg>/…       # local JVM unit tests
app/src/androidTest/java/<pkg>/ # instrumented tests
```

If no `gradle` binary is installed to create the wrapper, ask the user to install it
(e.g. `brew install gradle`) or to use option 1.

## Architecture

```
<pkg>/
├── <App>Application.java       # creates AppContainer (manual DI)
├── di/AppContainer.java        # constructs repositories and data sources (no Hilt unless requested)
├── ui/<feature>/               # <Feature>Fragment/Activity, <Feature>ViewModel, <Feature>UiState, adapters
├── data/<feature>/             # <Feature>Repository, remote/ (Retrofit API), local/ (Room DAO, entity)
└── domain/                     # only if real business rules emerge
```

- Single-Activity + Fragments + Navigation (XML graph) when there are several screens.
- `ViewModel` + `LiveData` (Java-friendly) exposing an immutable UI-state object;
  Views observe with `getViewLifecycleOwner()` in Fragments.
- Repository is the single source of truth for data. Background work goes on an
  `Executor`. Never do I/O on the main thread.
- ViewBinding, not `findViewById`. No data binding unless needed.
- Lifecycle-aware: no Context or View references held in ViewModels; save transient UI
  state through `SavedStateHandle`.
- Edge-to-edge: recent target SDKs enforce it. Apply window insets as the current template
  does (`EdgeToEdge.enable` + insets listener).
- Resources: every user-facing string in `strings.xml`; colors, dimensions and styles in
  resources; a Material 3 theme (`Theme.Material3.*`) with a `values-night` variant;
  `contentDescription` on images.
- Permissions: declared in the manifest, requested at runtime at the point of use with
  `ActivityResultLauncher`; handle denial.

## Quality tooling

- Android Lint: `lint { abortOnError true; warningsAsErrors false }` plus a baseline only if
  needed (with the reason documented).
- Spotless Gradle plugin with google-java-format (AOSP style) or palantir-java-format.
- Optional: Checkstyle for naming rules.

## Testing

- Local unit tests (JUnit 4, as the Android template uses) for ViewModels and
  repositories. Use `androidx.arch.core:core-testing` (`InstantTaskExecutorRule`) for LiveData.
- Instrumented tests (`androidx.test.ext:junit`, Espresso) for a basic UI check. They need
  an emulator or device; otherwise `NEEDS USER ACTION`.

## Commands

| Purpose | Command |
|---|---|
| Format / check | `./gradlew spotlessApply` / `./gradlew spotlessCheck` |
| Lint | `./gradlew lint` (or `lintDebug`) |
| Unit tests | `./gradlew testDebugUnitTest` |
| Build | `./gradlew assembleDebug` |
| Instrumented | `./gradlew connectedDebugAndroidTest` (device required) |
| Smoke | `adb devices` → `./gradlew installDebug` → `adb shell am start -n <appId>/<pkg>.MainActivity` |

## Starter

`MainActivity` (or a host Activity + first Fragment) with an XML layout styled through the
theme, a ViewModel exposing UI state, a repository stub only if a data source exists, and a
unit test for the ViewModel.

## References

- Create a project: https://developer.android.com/studio/projects/create-project
- Guide to app architecture: https://developer.android.com/topic/architecture
- AGP release notes / compatibility: https://developer.android.com/build/releases/gradle-plugin
- Version catalogs: https://developer.android.com/build/migrate-to-catalogs
- ViewModel: https://developer.android.com/topic/libraries/architecture/viewmodel
- View binding: https://developer.android.com/topic/libraries/view-binding
- Navigation: https://developer.android.com/guide/navigation
- Room: https://developer.android.com/training/data-storage/room
- Permissions: https://developer.android.com/training/permissions/requesting
- Edge-to-edge: https://developer.android.com/develop/ui/views/layout/edge-to-edge
- Testing fundamentals: https://developer.android.com/training/testing/fundamentals
- Target API requirements: https://developer.android.com/google/play/requirements/target-sdk
- Material Components for Android: https://github.com/material-components/material-components-android
