#!/usr/bin/env bash
# Unsigned simulator build and tests. Writes .xcresult bundles to build/results/.
#   scripts/test-ios.sh          build + integration tests
#   scripts/test-ios.sh --ui     build + integration tests + UI smoke suite
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

with_ui=0
[[ "${1:-}" == "--ui" ]] && with_ui=1

if [[ -z "$(sim_udid)" ]]; then
    echo "NOT RUN: simulator '$PINNED_SIM_DEVICE' on iOS $PINNED_SIM_OS is unavailable (check Xcode > Settings > Components)." >&2
    exit 3
fi

cd "$ROOT/ios"
ensure_signing_config
xcodegen generate --quiet
mkdir -p "$ROOT/build/results"
stamp="$(date +%Y%m%d-%H%M%S)"

run() {
    local name="$1"; shift
    local bundle="$ROOT/build/results/$name-$stamp.xcresult"
    echo "== $name -> $bundle"
    xcodebuild -project VocabularyApp.xcodeproj -scheme VocabularyApp \
        -destination "$(sim_destination)" -derivedDataPath "$ROOT/build/DerivedData" \
        -resultBundlePath "$bundle" CODE_SIGNING_ALLOWED=NO "$@" test 2>&1 \
        | grep -E "error:|Test Case.*failed|\*\* TEST|Executed [0-9]+ tests" | grep -v appintents | sort -u
    return "${PIPESTATUS[0]}"
}

run ios-integration -only-testing:VocabularyAppTests
if [[ $with_ui -eq 1 ]]; then run ios-ui -only-testing:VocabularyAppUITests; fi
