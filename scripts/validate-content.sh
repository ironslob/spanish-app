#!/usr/bin/env bash
# Validates content/ with the shared LearningCore validator.  Usage: validate-content.sh [--profile prototype|release]
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
profile="prototype"
if [[ "${1:-}" == "--profile" ]]; then profile="${2:?profile name}"; fi
cd "$ROOT/packages/LearningCore"
swift run --quiet validate-content --content "$ROOT/content" --profile "$profile"
