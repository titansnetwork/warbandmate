#!/usr/bin/env bash
set -euo pipefail
exec cloudflared tunnel --config "$HOME/.cloudflared/wm.yml" run wm
