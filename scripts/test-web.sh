#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$ROOT/web"
if [[ ! -d node_modules ]]; then
  npm ci
fi
npm test
npm run build
GITHUB_PAGES=true npm run build

