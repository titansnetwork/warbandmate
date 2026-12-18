#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

find_python() {
    if [[ -n "${PYTHON:-}" ]] && "$PYTHON" -c 'import sys' >/dev/null 2>&1; then
        echo "$PYTHON"
        return 0
    fi
    local cand resolved
    for cand in python3 python py; do
        command -v "$cand" >/dev/null 2>&1 || continue
        "$cand" -c 'import sys' >/dev/null 2>&1 || continue
        resolved="$("$cand" -c 'import sys; print(sys.executable)' 2>/dev/null | tr -d '\r')"
        if [[ -n "$resolved" ]]; then
            if command -v cygpath >/dev/null 2>&1; then
                resolved="$(cygpath -u "$resolved")"
            fi
            echo "$resolved"
        else
            command -v "$cand"
        fi
        return 0
    done
    return 1
}
PYTHON_BIN="$(find_python || true)"
if [[ -z "$PYTHON_BIN" ]]; then
    echo "python3/python not found" >&2
    exit 1
fi

"$PYTHON_BIN" scripts/check_v2.py

LUA_BIN="$(command -v lua || command -v lua5.4 || command -v lua5.3 || true)"
if [[ -n "$LUA_BIN" ]]; then
    "$LUA_BIN" tests/v2/run.lua
else
    echo "SKIP  lua not installed; tests/v2/run.lua not run"
fi

LUAC_BIN="$(command -v luac || command -v luac5.4 || command -v luac5.3 || true)"
if [[ -n "$LUAC_BIN" ]]; then
    count=0
    while IFS= read -r -d '' file; do
        "$LUAC_BIN" -p "$file"
        count=$((count + 1))
    done < <(find addons -type f -name '*.lua' -print0)
    echo "luac -p checked $count addon Lua file(s)"
else
    echo "SKIP  luac not installed; addon Lua syntax check not run"
fi

echo "Project checks complete"
