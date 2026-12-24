# Shared helpers, sourced by the other scripts.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=toolchain.env
source "$ROOT/scripts/toolchain.env"

# Prints the simulator destination for xcodebuild, resolved by name and OS (never by device identifier).
sim_destination() {
    echo "platform=iOS Simulator,name=${PINNED_SIM_DEVICE},OS=${PINNED_SIM_OS}"
}

# Local signing file. Device builds need the real team; simulator builds with CODE_SIGNING_ALLOWED=NO do not.
ensure_signing_config() {
    local dest="$ROOT/ios/Config/Signing.xcconfig"
    local example="$ROOT/ios/Config/Signing.xcconfig.example"
    if [[ ! -f "$dest" ]]; then
        cp "$example" "$dest"
        echo "Created ios/Config/Signing.xcconfig from the example (team 547PA5L58A, bundle id com.codebrewery.vocabulary)."
    fi
}

# UDID of the pinned simulator, or empty when it is not installed.
sim_udid() {
    xcrun simctl list devices available "iOS ${PINNED_SIM_OS}" 2>/dev/null \
        | awk -v name="$PINNED_SIM_DEVICE" '
            { line=$0; sub(/^ +/, "", line) }
            index(line, name " (") == 1 { if (match(line, /\([0-9A-F-]{36}\)/)) { print substr(line, RSTART+1, RLENGTH-2); exit } }'
}
