#!/usr/bin/env bash
# swift-format over every Swift source. `--check` lints in strict mode and changes nothing.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

if command -v swift-format >/dev/null 2>&1; then FORMATTER=(swift-format)
elif xcrun --find swift-format >/dev/null 2>&1; then FORMATTER=(xcrun swift-format)
else echo "swift-format not found" >&2; exit 2; fi

config="$ROOT/.swift-format"
files=()
while IFS= read -r f; do files+=("$f"); done < <(find "$ROOT/packages" "$ROOT/ios" -name '*.swift' -not -path '*/.build/*' -not -path '*/build/*' 2>/dev/null)
[[ ${#files[@]} -gt 0 ]] || { echo "no Swift files"; exit 0; }

if [[ "${1:-}" == "--check" ]]; then
    "${FORMATTER[@]}" lint --strict --configuration "$config" "${files[@]}"
    echo "format check: OK (${#files[@]} files)"
else
    "${FORMATTER[@]}" format --in-place --configuration "$config" "${files[@]}"
    echo "formatted ${#files[@]} files"
fi
