#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PORT="${WM_SITE_PORT:-8787}"
SITE="${WM_SITE_DIR:-$HOME/Library/Application Support/WarbandMate/site}"
if [[ ! -d "$SITE" ]]; then
    SITE="$ROOT/site"
fi
exec python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$SITE"
