#!/usr/bin/env bash
# Checks the pinned toolchain, generates the Xcode project and installs the pre-commit hook.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

fail=0
need() { echo "ERROR: $1" >&2; fail=1; }

xcode_version="$(xcodebuild -version 2>/dev/null | awk '/^Xcode/ {print $2}')"
xcode_build="$(xcodebuild -version 2>/dev/null | awk '/^Build version/ {print $3}')"
swift_version="$(swift --version 2>&1 | sed -nE 's/.*Swift version ([0-9.]+).*/\1/p' | head -1)"
xcodegen_version="$(xcodegen --version 2>/dev/null | sed -nE 's/^Version: ([0-9.]+).*/\1/p' | head -1)"

echo "Pinned:   Xcode $PINNED_XCODE_VERSION ($PINNED_XCODE_BUILD), Swift $PINNED_SWIFT_VERSION, XcodeGen $PINNED_XCODEGEN_VERSION, simulator $PINNED_SIM_DEVICE / iOS $PINNED_SIM_OS"
echo "Observed: Xcode ${xcode_version:-missing} (${xcode_build:-?}), Swift ${swift_version:-missing}, XcodeGen ${xcodegen_version:-missing}"

[[ "$xcode_version" == "$PINNED_XCODE_VERSION" ]] || need "Xcode $PINNED_XCODE_VERSION is required, found '${xcode_version:-none}'. Install it, or update scripts/toolchain.env, the README and CI together (see spec/build-plan.md section 2.1)."
[[ "$xcode_build" == "$PINNED_XCODE_BUILD" ]] || need "Xcode build $PINNED_XCODE_BUILD is required, found '${xcode_build:-none}'."
[[ "$swift_version" == "$PINNED_SWIFT_VERSION" ]] || need "Swift $PINNED_SWIFT_VERSION is required, found '${swift_version:-none}'."
[[ "$xcodegen_version" == "$PINNED_XCODEGEN_VERSION" ]] || need "XcodeGen $PINNED_XCODEGEN_VERSION is required (brew install xcodegen), found '${xcodegen_version:-none}'."
[[ -n "$(sim_udid)" ]] || need "Simulator '$PINNED_SIM_DEVICE' on iOS $PINNED_SIM_OS is not installed (Xcode > Settings > Components)."

if [[ $fail -ne 0 ]]; then exit 1; fi

if [[ -f "$ROOT/ios/project.yml" ]]; then
    ensure_signing_config
    (cd "$ROOT/ios" && xcodegen generate --quiet)
    echo "Generated ios/*.xcodeproj from ios/project.yml"
fi

hook="$ROOT/.git/hooks/pre-commit"
if [[ -d "$ROOT/.git" ]]; then
    mkdir -p "$ROOT/.git/hooks"
    cat > "$hook" <<'HOOK'
#!/usr/bin/env bash
# Installed by scripts/bootstrap.sh
exec "$(git rev-parse --show-toplevel)/scripts/format.sh" --check
HOOK
    chmod +x "$hook"
    echo "Installed pre-commit hook (format check)"
fi
echo "Bootstrap OK"
