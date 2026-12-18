#!/usr/bin/env bash
set -euo pipefail

# v2 packaging lives in package_v2.sh; keep scripts/package.sh as the stable entry point.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec bash "$SCRIPT_DIR/package_v2.sh" "$@"
