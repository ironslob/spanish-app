#!/usr/bin/env bash
# Runs every applicable check and prints PASS, FAIL or NOT RUN (with a reason) for each. Exits 1 on any FAIL.
#   scripts/check.sh          fast checks (no UI suite)
#   scripts/check.sh --ui     also run the UI smoke suite
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
with_ui=0
[[ "${1:-}" == "--ui" ]] && with_ui=1

mkdir -p "$ROOT/build/logs"
results=()
failed=0

record() { results+=("$1|$2|$3"); [[ "$2" == "FAIL" ]] && failed=1; return 0; }

check() {
    local name="$1"; shift
    local log="$ROOT/build/logs/${name// /-}.log"
    if "$@" >"$log" 2>&1; then record "$name" PASS ""; else record "$name" FAIL "see $log"; fi
}

skip() { record "$1" "NOT RUN" "$2"; }

check "core purity" "$ROOT/scripts/check-core-purity.sh"

if xcrun --find swift-format >/dev/null 2>&1 || command -v swift-format >/dev/null 2>&1; then
    check "format" "$ROOT/scripts/format.sh" --check
else
    skip "format" "swift-format is not installed"
fi

if command -v swift >/dev/null 2>&1; then
    check "core tests" "$ROOT/scripts/test-core.sh"
    check "content validation (prototype)" "$ROOT/scripts/validate-content.sh" --profile prototype
else
    skip "core tests" "swift is not installed"
    skip "content validation (prototype)" "swift is not installed"
fi

if command -v node >/dev/null 2>&1 && command -v npm >/dev/null 2>&1; then
    check "web tests and build" "$ROOT/scripts/test-web.sh"
else
    skip "web tests and build" "node and npm are not installed"
fi

if [[ "$(uname)" == "Darwin" ]] && command -v xcodegen >/dev/null 2>&1 && [[ -n "$(sim_udid)" ]]; then
    if [[ $with_ui -eq 1 ]]; then check "ios build, integration and UI tests" "$ROOT/scripts/test-ios.sh" --ui
    else check "ios build and integration tests" "$ROOT/scripts/test-ios.sh"; fi
    [[ $with_ui -eq 0 ]] && skip "ios UI tests" "run scripts/check.sh --ui"
else
    skip "ios build and tests" "needs macOS, XcodeGen and simulator '$PINNED_SIM_DEVICE' on iOS $PINNED_SIM_OS"
fi

# Gates that need external things this repository can't provide.
skip "release content profile" "content is 720 entries (600 verbs and nouns, 120 phrases), all review status pending (needs a named reviewer and full approval)"
skip "CI workflow" "CI is Milestone 4 (build-plan M4-T05)"
skip "physical device and TestFlight" "needs a signing identity and a device (Milestone 4)"

echo
printf '%-45s %-8s %s\n' "CHECK" "RESULT" "NOTE"
for row in "${results[@]}"; do IFS='|' read -r name result note <<<"$row"; printf '%-45s %-8s %s\n' "$name" "$result" "$note"; done
exit $failed
