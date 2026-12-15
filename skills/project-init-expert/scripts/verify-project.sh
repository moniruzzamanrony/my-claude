#!/usr/bin/env bash
# Verification for a project created by project-init-expert.
# Usage: verify-project.sh <project-dir>
# Detects the stack, then runs install, format check, lint, type check, tests and build.
# Prints a PASS / FAIL / SKIPPED / NEEDS USER ACTION table.
# Exit code: 0 = no FAIL, 1 = at least one FAIL, 2 = usage error.
# Does not start servers or emulators; do the smoke test and visual QA separately.

DIR="${1:-}"
[ -z "$DIR" ] || [ ! -d "$DIR" ] && { echo "Usage: $0 <project-dir>" >&2; exit 2; }
cd "$DIR" || exit 2

export CI=true            # non-interactive, single-run test runners
LOGDIR="$(mktemp -d "${TMPDIR:-/tmp}/verify-project.XXXXXX")"
RESULTS=""
ANY_FAIL=0

record() { RESULTS="${RESULTS}$1|$2|$3
"; }

# run_step <name> <command string>
run_step() {
  local name="$1" cmd="$2" log
  log="$LOGDIR/$(echo "$name" | tr ' /' '__').log"
  echo "── $name: $cmd"
  if bash -c "$cmd" >"$log" 2>&1; then
    record "$name" "PASS" "$cmd"
  else
    record "$name" "FAIL" "$cmd (log: $log)"
    ANY_FAIL=1
    tail -n 25 "$log" | sed 's/^/   │ /'
  fi
}
skip()  { record "$1" "SKIPPED" "$2"; }
needs() { record "$1" "NEEDS USER ACTION" "$2"; }

has_npm_script() { node -e "const s=require('./package.json').scripts||{};process.exit(s['$1']?0:1)" 2>/dev/null; }
has_dep() { node -e "const p=require('./package.json');const d={...p.dependencies,...p.devDependencies};process.exit(d['$1']?0:1)" 2>/dev/null; }

STACK="unknown"
if [ -f app/src/main/AndroidManifest.xml ] && { [ -f build.gradle ] || [ -f build.gradle.kts ]; }; then STACK="android"
elif [ -f pom.xml ]; then STACK="maven"
elif [ -f build.gradle ] || [ -f build.gradle.kts ]; then STACK="gradle"
elif [ -f pyproject.toml ]; then STACK="python"
elif [ -f package.json ]; then
  if has_dep expo; then STACK="expo"; elif has_dep next; then STACK="nextjs"; else STACK="node"; fi
fi
echo "Detected stack: $STACK  (logs: $LOGDIR)"
echo

case "$STACK" in
  maven)
    MVN="./mvnw"; [ -x "$MVN" ] || MVN="mvn"
    run_step "Compile" "$MVN -q -B -DskipTests compile"
    if grep -q spotless pom.xml; then run_step "Format check" "$MVN -q -B spotless:check"; else skip "Format check" "spotless not configured"; fi
    if grep -q maven-checkstyle-plugin pom.xml; then run_step "Static analysis" "$MVN -q -B checkstyle:check"; else skip "Static analysis" "checkstyle not configured"; fi
    run_step "Tests" "$MVN -B test"
    run_step "Build" "$MVN -q -B -DskipTests package"
    ;;
  gradle)
    GW="./gradlew"; [ -x "$GW" ] || GW="gradle"
    if grep -qs spotless build.gradle build.gradle.kts; then run_step "Format check" "$GW spotlessCheck"; else skip "Format check" "spotless not configured"; fi
    run_step "Tests" "$GW test"
    run_step "Build" "$GW build -x test"
    ;;
  android)
    SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
    if [ -z "$SDK" ] && ! grep -qs '^sdk.dir' local.properties; then
      needs "Android SDK" "set ANDROID_HOME or sdk.dir in local.properties"
    else
      GW="./gradlew"
      if [ ! -x "$GW" ]; then needs "Gradle wrapper" "generate with: gradle wrapper"; else
        if grep -qs spotless build.gradle build.gradle.kts app/build.gradle app/build.gradle.kts; then run_step "Format check" "$GW spotlessCheck"; else skip "Format check" "spotless not configured"; fi
        run_step "Android Lint" "$GW lintDebug"
        run_step "Unit tests" "$GW testDebugUnitTest"
        run_step "Build" "$GW assembleDebug"
        if command -v adb >/dev/null 2>&1 && [ "$(adb devices | sed '1d' | grep -c 'device$')" -gt 0 ]; then
          run_step "Instrumented tests" "$GW connectedDebugAndroidTest"
        else
          needs "Instrumented tests" "no emulator/device connected"
        fi
      fi
    fi
    ;;
  python)
    if command -v uv >/dev/null 2>&1; then
      if [ -f uv.lock ]; then run_step "Install" "uv sync --locked"; else run_step "Install" "uv sync"; fi
      run_step "Format check" "uv run ruff format --check ."
      run_step "Lint" "uv run ruff check ."
      if grep -q mypy pyproject.toml; then run_step "Type check" "uv run mypy src"; else skip "Type check" "mypy not configured"; fi
      if [ -d tests ]; then run_step "Tests" "uv run pytest"; else needs "Tests" "no tests/ directory"; fi
      if grep -q '^\[build-system\]' pyproject.toml; then run_step "Build" "uv build --out-dir $LOGDIR/dist"; else skip "Build" "no build-system (app project)"; fi
    else
      needs "uv" "install uv: https://docs.astral.sh/uv/"
    fi
    ;;
  node|nextjs|expo)
    PM="npm"; RUN="npm run"; INSTALL="npm install"
    if [ -f pnpm-lock.yaml ]; then PM="pnpm"; RUN="pnpm run"; INSTALL="pnpm install --frozen-lockfile"
    elif [ -f yarn.lock ]; then PM="yarn"; RUN="yarn run"; INSTALL="yarn install"
    elif [ -f bun.lock ] || [ -f bun.lockb ]; then PM="bun"; RUN="bun run"; INSTALL="bun install"
    elif [ -f package-lock.json ]; then INSTALL="npm ci"; fi
    run_step "Install ($PM)" "$INSTALL"
    if has_npm_script format:check; then run_step "Format check" "$RUN format:check"; else skip "Format check" "no format:check script"; fi
    if has_npm_script lint; then run_step "Lint" "$RUN lint"
    elif [ "$STACK" = "expo" ]; then run_step "Lint" "npx expo lint"
    else skip "Lint" "no lint script"; fi
    if has_npm_script typecheck; then run_step "Type check" "$RUN typecheck"
    elif [ -f tsconfig.json ]; then run_step "Type check" "npx tsc --noEmit"
    else skip "Type check" "no TypeScript"; fi
    if has_npm_script test; then run_step "Tests" "$RUN test"; else needs "Tests" "no test script"; fi
    if [ "$STACK" = "expo" ]; then
      run_step "Expo doctor" "npx expo-doctor"
      run_step "Bundle (android)" "npx expo export --platform android --output-dir $LOGDIR/expo-export"
    elif has_npm_script build; then run_step "Build" "$RUN build"
    else skip "Build" "no build script"; fi
    ;;
  *)
    echo "Could not detect the project type in $(pwd)." >&2
    exit 2
    ;;
esac

# Repository hygiene
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  TRACKED_ENV="$(git ls-files | grep -E '(^|/)\.env(\..+)?$' | grep -v -E '\.env\.example$')"
  if [ -n "$TRACKED_ENV" ]; then record "No secrets tracked" "FAIL" "tracked env files: $(echo $TRACKED_ENV)"; ANY_FAIL=1
  else record "No secrets tracked" "PASS" "no .env files tracked"; fi
else
  skip "No secrets tracked" "not a git repository"
fi
for f in README.md CLAUDE.md docs/architecture.md .editorconfig .gitignore; do
  if [ -f "$f" ]; then record "Has $f" "PASS" ""; else record "Has $f" "FAIL" "missing"; ANY_FAIL=1; fi
done

echo
echo "| Item | Status | Evidence |"
echo "|---|---|---|"
printf '%s' "$RESULTS" | while IFS='|' read -r n s d; do
  [ -n "$n" ] && echo "| $n | $s | ${d:+\`$d\`} |"
done
echo
echo "Not covered here (do manually): smoke test (start the app, hit health/first screen), visual QA for UIs."
exit $ANY_FAIL
