#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

python3 scripts/check_project.py

if command -v node >/dev/null 2>&1; then
    if [[ -d tests/node_modules ]]; then
        NODE_PATH="$ROOT/tests/node_modules" node scripts/lua_syntax.js
    elif node -e 'require("luaparse")' >/dev/null 2>&1; then
        node scripts/lua_syntax.js
    else
        echo "SKIP  luaparse not installed (run ./tests/run.sh once)"
    fi
else
    echo "SKIP  node not installed (optional)"
fi

if [[ -d tests/node_modules ]]; then
    (cd tests && node run.js)
else
    echo "SKIP  tests/node_modules not installed (run ./tests/run.sh)"
fi

if command -v luacheck >/dev/null 2>&1; then
    if [[ -f .luacheckrc ]]; then
        luacheck WarbandMate WarbandMate_Fishing WarbandMate_Inventory WarbandMate_Cooking WarbandMate_Archaeology WarbandMate_Tooltip WarbandMate_Gold
    fi
fi

echo "Project checks complete"
