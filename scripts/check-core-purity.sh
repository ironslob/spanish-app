#!/usr/bin/env bash
# Fails if LearningCore sources import UI/persistence/system frameworks or read the ambient clock or calendar.
# Usage: check-core-purity.sh [directory]   (defaults to packages/LearningCore/Sources)
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIR="${1:-$ROOT/packages/LearningCore/Sources}"

status=0
report() { echo "FAIL: $1"; status=1; }

# Forbidden imports (any import form, including `@preconcurrency import` and `import struct X.Y`).
if hits=$(grep -rnE '^[[:space:]]*(@[A-Za-z]+[[:space:]]+)*import[[:space:]]+(struct |class |enum |protocol |func |var |let |typealias )?(SwiftUI|SwiftData|UIKit|AppKit|Combine|OSLog|os|CoreData|Network)\b' "$DIR" --include='*.swift' 2>/dev/null); then
    report "forbidden import in LearningCore:"; echo "$hits"
fi
# Ambient time sources. Strip line comments first so documentation may mention them.
while IFS= read -r file; do
    stripped=$(sed -E 's://.*$::' "$file")
    if printf '%s\n' "$stripped" | grep -nE '(^|[^A-Za-z0-9_.])Date\(\)|Calendar\.current|TimeZone\.current|Locale\.current|\.autoupdatingCurrent' >/tmp/purity-hits.$$; then
        report "ambient time/locale use in $file:"; cat /tmp/purity-hits.$$
    fi
done < <(find "$DIR" -name '*.swift')
rm -f /tmp/purity-hits.$$

if [[ $status -eq 0 ]]; then echo "LearningCore purity: OK ($DIR)"; fi
exit $status
