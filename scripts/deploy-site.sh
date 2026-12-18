#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

"$ROOT/scripts/build_site.sh"

if command -v launchctl >/dev/null 2>&1 && [[ -z "${WM_DEPLOY_DIR:-}" ]]; then
    launchctl kickstart -k "gui/$(id -u)/network.titans.wm-site" 2>/dev/null || true
fi

echo
echo "checking public site: https://wm.titans.network/"
curl -sS -I https://wm.titans.network/ --max-time 20 | head -3
