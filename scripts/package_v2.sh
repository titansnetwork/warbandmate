#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

HOST_TOC="addons/WarbandMate/WarbandMate.toc"
if [[ ! -f "$HOST_TOC" ]]; then
    echo "missing $HOST_TOC" >&2
    exit 1
fi

VERSION="$(tr -d '\r' < "$HOST_TOC" | sed -n 's/^## Version:[[:space:]]*//p' | head -n1 | tr -d '[:space:]')"
if [[ -z "$VERSION" ]]; then
    echo "cannot read version from $HOST_TOC" >&2
    exit 1
fi

ADDON_NAMES=()
for dir in addons/WarbandMate*; do
    [[ -d "$dir" ]] || continue
    name="$(basename "$dir")"
    if [[ -f "$dir/$name.toc" ]]; then
        ADDON_NAMES+=("$name")
    fi
done

if [[ ${#ADDON_NAMES[@]} -eq 0 ]]; then
    echo "no addon folders found under addons/" >&2
    exit 1
fi

DOC_FILES=()
for doc in LICENSE README.md README.zhCN.md CHANGELOG.md NOTICE.md; do
    if [[ -f "$doc" ]]; then
        DOC_FILES+=("$doc")
    fi
done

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

mkdir -p dist
ZIP_REL="dist/WarbandMate-$VERSION.zip"
ZIP_ABS="$ROOT/$ZIP_REL"
rm -f "$ZIP_ABS"

if command -v zip >/dev/null 2>&1; then
    (
        cd addons
        zip -r -X "$ZIP_ABS" "${ADDON_NAMES[@]}" \
            -x '*.DS_Store' '*/.DS_Store' '*.zip' '*/__pycache__/*' '*.pyc' \
            >/dev/null
    )
    if [[ ${#DOC_FILES[@]} -gt 0 ]]; then
        zip -j -X "$ZIP_ABS" "${DOC_FILES[@]}" >/dev/null
    fi
elif [[ -n "$PYTHON_BIN" ]]; then
    "$PYTHON_BIN" - "$ZIP_REL" "${ADDON_NAMES[@]}" -- "${DOC_FILES[@]}" <<'PY'
import os
import sys
import zipfile

zip_rel = sys.argv[1]
args = sys.argv[2:]
sep = args.index("--")
addons = args[:sep]
docs = args[sep + 1:]
root = os.getcwd()
addons_root = os.path.join(root, "addons")
zip_path = os.path.join(root, zip_rel)

with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as archive:
    for addon in addons:
        base = os.path.join(addons_root, addon)
        for dirpath, dirnames, filenames in os.walk(base):
            dirnames[:] = sorted(d for d in dirnames if d != "__pycache__")
            for filename in sorted(filenames):
                if filename == ".DS_Store" or filename.endswith(".zip") or filename.endswith(".pyc"):
                    continue
                full = os.path.join(dirpath, filename)
                arcname = os.path.relpath(full, addons_root).replace(os.sep, "/")
                archive.write(full, arcname)
    for doc in docs:
        full = os.path.join(root, doc)
        if os.path.isfile(full):
            archive.write(full, doc)
PY
else
    echo "neither zip nor python is available to build the archive" >&2
    exit 1
fi

if [[ ! -f "$ZIP_ABS" ]]; then
    echo "failed to create $ZIP_REL" >&2
    exit 1
fi

# --- content assertions ------------------------------------------------------
if command -v unzip >/dev/null 2>&1; then
    ENTRIES="$(unzip -Z1 "$ZIP_ABS" | tr -d '\r')"
elif [[ -n "$PYTHON_BIN" ]]; then
    ENTRIES="$("$PYTHON_BIN" - "$ZIP_REL" <<'PY'
import os
import sys
import zipfile

with zipfile.ZipFile(os.path.join(os.getcwd(), sys.argv[1]), "r") as archive:
    for name in archive.namelist():
        print(name)
PY
)"
else
    echo "cannot verify archive contents (neither unzip nor python available)" >&2
    exit 1
fi

entry_count=0
while IFS= read -r entry; do
    [[ -n "$entry" ]] && entry_count=$((entry_count + 1))
done <<< "$ENTRIES"

require_entry() {
    local wanted="$1"
    if ! printf '%s\n' "$ENTRIES" | grep -Fxq "$wanted"; then
        echo "zip assertion failed: missing $wanted" >&2
        exit 1
    fi
}

for addon in "${ADDON_NAMES[@]}"; do
    require_entry "$addon/$addon.toc"
done
for doc in "${DOC_FILES[@]}"; do
    require_entry "$doc"
done

echo "built $ZIP_REL ($entry_count entries, ${#ADDON_NAMES[@]} addons)"
