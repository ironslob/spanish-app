#!/usr/bin/env bash
# Builds, installs and launches the Debug app on the pinned simulator.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

udid="$(sim_udid)"
[[ -n "$udid" ]] || { echo "Simulator '$PINNED_SIM_DEVICE' on iOS $PINNED_SIM_OS is unavailable." >&2; exit 3; }

cd "$ROOT/ios"
ensure_signing_config
xcodegen generate --quiet
xcodebuild -project VocabularyApp.xcodeproj -scheme VocabularyApp -configuration Debug \
    -destination "$(sim_destination)" -derivedDataPath "$ROOT/build/DerivedData" CODE_SIGNING_ALLOWED=NO build \
    | grep -E "error:|\*\* BUILD" || true

app="$ROOT/build/DerivedData/Build/Products/Debug-iphonesimulator/VocabularyApp.app"
bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")"
xcrun simctl boot "$udid" 2>/dev/null || true
open -a Simulator --args -CurrentDeviceUDID "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" -b >/dev/null
xcrun simctl install "$udid" "$app"
xcrun simctl launch "$udid" "$bundle_id" "$@"
