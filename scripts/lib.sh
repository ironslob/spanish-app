# Shared helpers, sourced by the other scripts.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=toolchain.env
source "$ROOT/scripts/toolchain.env"

# Prints the simulator destination for xcodebuild, resolved by name and OS (never by device identifier).
sim_destination() {
    echo "platform=iOS Simulator,name=${PINNED_SIM_DEVICE},OS=${PINNED_SIM_OS}"
}

# UDID of the pinned simulator, or empty when it is not installed.
sim_udid() {
    xcrun simctl list devices available "iOS ${PINNED_SIM_OS}" 2>/dev/null \
        | awk -v name="$PINNED_SIM_DEVICE" '
            { line=$0; sub(/^ +/, "", line) }
            index(line, name " (") == 1 { if (match(line, /\([0-9A-F-]{36}\)/)) { print substr(line, RSTART+1, RLENGTH-2); exit } }'
}
