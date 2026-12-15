#!/usr/bin/env bash
# Builds the debug APK, installs it on a device, and runs the Maestro UI flows.
#
#   scripts/ui_test.sh                       # every flow in .maestro/
#   scripts/ui_test.sh .maestro/search.yaml  # only the given flows
#
# Environment:
#   DEVICE          adb serial to use (default: the only connected device)
#   MAESTRO_OUTPUT  where the report, screenshots and logs go (default: build/maestro)
#   SKIP_BUILD=1    install the APK that is already built
#
# The flows start the app with cleared storage, so they erase any history and
# bookmarks on the device.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_ID="id.fachrul.pranala"
APK="$ROOT/build/app/outputs/flutter-apk/app-debug.apk"
OUT="${MAESTRO_OUTPUT:-$ROOT/build/maestro}"
MIN_MAESTRO="2.14.0"

fail() { echo "ui_test: $*" >&2; exit 1; }

command -v maestro >/dev/null || fail "maestro not found; install it from https://docs.maestro.dev"
command -v adb >/dev/null || fail "adb not found; add the Android SDK platform-tools to PATH"

version="$(maestro --version 2>/dev/null | tail -n 1)"
lowest="$(printf '%s\n%s\n' "$MIN_MAESTRO" "$version" | sort -V | head -n 1)"
[ "$lowest" = "$MIN_MAESTRO" ] || fail "maestro $version is too old; need $MIN_MAESTRO or newer (maestro upgrade)"

if [ -z "${DEVICE:-}" ]; then
  devices="$(adb devices | awk 'NR > 1 && $2 == "device" { print $1 }')"
  [ -n "$devices" ] || fail "no device or emulator connected (adb devices)"
  [ "$(printf '%s\n' "$devices" | wc -l | tr -d ' ')" = 1 ] \
    || fail "several devices connected; pick one with DEVICE=<serial>"
  DEVICE="$devices"
fi

if [ "${SKIP_BUILD:-0}" != 1 ]; then
  (cd "$ROOT" && flutter build apk --debug)
fi
[ -f "$APK" ] || fail "$APK is missing; build it first"

echo "Installing on $DEVICE"
if ! adb -s "$DEVICE" install -r "$APK"; then
  # A full emulator or a build signed with other keys: install from scratch.
  adb -s "$DEVICE" uninstall "$APP_ID" >/dev/null 2>&1 || true
  adb -s "$DEVICE" install "$APK"
fi

flows=("$@")
[ ${#flows[@]} -gt 0 ] || flows=("$ROOT/.maestro")

mkdir -p "$OUT"
maestro --device "$DEVICE" test \
  --format junit --output "$OUT/report.xml" \
  --test-output-dir "$OUT" \
  "${flows[@]}"
