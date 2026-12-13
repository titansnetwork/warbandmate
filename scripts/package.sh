#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

TOC="WarbandMate/WarbandMate.toc"
if [[ ! -f "$TOC" ]]; then
    echo "missing $TOC" >&2
    exit 1
fi

VERSION="$(awk -F': ' '/^## Version:/{print $2; exit}' "$TOC" | tr -d '\r')"
if [[ -z "$VERSION" ]]; then
    echo "cannot read version from $TOC" >&2
    exit 1
fi

ADDONS=("WarbandMate")
for dir in WarbandMate_*; do
    if [[ -d "$dir" && -f "$dir/$(basename "$dir").toc" ]]; then
        ADDONS+=("$dir")
    fi
done

mkdir -p dist
ZIP="dist/WarbandMate-$VERSION.zip"
rm -f "$ZIP"

zip -r -X "$ZIP" "${ADDONS[@]}" \
    -x '*.DS_Store' '*/.DS_Store' '*.zip' \
    >/dev/null

echo "built $ZIP"
unzip -l "$ZIP" | tail -1
