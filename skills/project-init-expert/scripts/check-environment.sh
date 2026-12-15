#!/usr/bin/env bash
# Read-only toolchain inspection for project-init-expert.
# Usage: check-environment.sh <stack> [destination]
#   stack: spring-boot | react | nextjs | fastapi | react-native | android
# Prints what is installed and what is missing. Modifies nothing.
# Exit code: 0 = all required tools found, 1 = something required is missing, 2 = usage error.

STACK="${1:-}"
DEST="${2:-}"
MISSING_REQUIRED=0

usage() {
  echo "Usage: $0 <spring-boot|react|nextjs|fastapi|react-native|android> [destination]" >&2
  exit 2
}
[ -z "$STACK" ] && usage

# check <label> <command> <required:yes|no> <version-args...>
check() {
  local label="$1" cmd="$2" required="$3"; shift 3
  if command -v "$cmd" >/dev/null 2>&1; then
    local v
    v="$("$cmd" "$@" 2>&1 | grep -v '^\s*$' | head -n 1)"
    printf '  %-22s FOUND    %s\n' "$label" "$v"
  else
    if [ "$required" = "yes" ]; then
      printf '  %-22s MISSING  (required)\n' "$label"
      MISSING_REQUIRED=1
    else
      printf '  %-22s missing  (optional)\n' "$label"
    fi
  fi
}

echo "== System"
printf '  %-22s %s\n' "OS" "$(uname -s) $(uname -r) ($(uname -m))"
[ "$(uname -s)" = "Darwin" ] && command -v sw_vers >/dev/null && printf '  %-22s %s\n' "macOS" "$(sw_vers -productVersion)"
check "git" git no --version
check "docker" docker no --version
check "curl" curl no --version

echo "== Toolchain for: $STACK"
case "$STACK" in
  spring-boot)
    check "java" java yes -version
    check "javac" javac yes -version
    check "mvn (optional; mvnw is generated)" mvn no -version
    check "gradle" gradle no --version
    check "unzip" unzip yes -v
    check "jq" jq no --version
    [ -n "${JAVA_HOME:-}" ] && printf '  %-22s %s\n' "JAVA_HOME" "$JAVA_HOME"
    [ -x /usr/libexec/java_home ] && { echo "  Installed JDKs:"; /usr/libexec/java_home -V 2>&1 | grep -E '^[[:space:]]+[0-9]' | sed 's/^[[:space:]]*/    /'; }
    ;;
  react|nextjs|react-native)
    check "node" node yes --version
    check "npm" npm yes --version
    check "npx" npx yes --version
    check "pnpm" pnpm no --version
    check "yarn" yarn no --version
    check "bun" bun no --version
    if [ "$STACK" = "react-native" ]; then
      check "watchman" watchman no --version
      check "xcodebuild (iOS)" xcodebuild no -version
      check "pod (CocoaPods)" pod no --version
      check "adb (Android)" adb no version
      check "eas-cli" eas no --version
      if command -v xcrun >/dev/null 2>&1; then
        echo "  iOS simulators booted: $(xcrun simctl list devices booted 2>/dev/null | grep -c Booted)"
      fi
    fi
    ;;
  fastapi)
    check "uv" uv yes --version
    check "python3" python3 no --version
    command -v uv >/dev/null 2>&1 && { echo "  uv-managed Pythons:"; uv python list --only-installed 2>/dev/null | head -n 10 | sed 's/^/    /'; }
    ;;
  android)
    check "java" java yes -version
    check "gradle (for wrapper)" gradle no --version
    check "adb" adb no version
    check "sdkmanager" sdkmanager no --version
    SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
    [ -z "$SDK" ] && [ -d "$HOME/Library/Android/sdk" ] && SDK="$HOME/Library/Android/sdk"
    [ -z "$SDK" ] && [ -d "$HOME/Android/Sdk" ] && SDK="$HOME/Android/Sdk"
    if [ -n "$SDK" ] && [ -d "$SDK" ]; then
      printf '  %-22s FOUND    %s\n' "Android SDK" "$SDK"
      [ -d "$SDK/platforms" ] && echo "  Platforms:    $(ls "$SDK/platforms" 2>/dev/null | tr '\n' ' ')"
      [ -d "$SDK/build-tools" ] && echo "  Build-tools:  $(ls "$SDK/build-tools" 2>/dev/null | tr '\n' ' ')"
    else
      printf '  %-22s MISSING  (required: install Android Studio or the command-line tools)\n' "Android SDK"
      MISSING_REQUIRED=1
    fi
    command -v adb >/dev/null 2>&1 && echo "  Connected devices/emulators: $(adb devices 2>/dev/null | sed '1d' | grep -c 'device$')"
    ;;
  *) usage ;;
esac

if [ -n "$DEST" ]; then
  echo "== Destination: $DEST"
  if [ ! -e "$DEST" ]; then
    echo "  does not exist (will be created)"
    PARENT="$(dirname "$DEST")"
    [ -w "$PARENT" ] && echo "  parent is writable" || echo "  WARNING: parent '$PARENT' is not writable or does not exist"
  elif [ -d "$DEST" ]; then
    COUNT="$(ls -A "$DEST" 2>/dev/null | wc -l | tr -d ' ')"
    if [ "$COUNT" = "0" ]; then
      echo "  exists and is EMPTY"
    else
      echo "  exists and is NOT EMPTY ($COUNT entries): ask before writing"
      ls -A "$DEST" | head -n 15 | sed 's/^/    /'
    fi
  else
    echo "  exists and is a FILE, not a directory: choose another destination"
  fi
  if command -v git >/dev/null 2>&1; then
    CHECK_DIR="$DEST"; [ -d "$CHECK_DIR" ] || CHECK_DIR="$(dirname "$DEST")"
    TOP="$(git -C "$CHECK_DIR" rev-parse --show-toplevel 2>/dev/null)"
    [ -n "$TOP" ] && echo "  NOTE: inside existing git repository: $TOP (don't run git init; ask)"
  fi
fi

echo
if [ "$MISSING_REQUIRED" = "1" ]; then
  echo "RESULT: required tools are missing (see MISSING above)."
  exit 1
fi
echo "RESULT: required tools found. Still verify version compatibility against the official docs."
exit 0
