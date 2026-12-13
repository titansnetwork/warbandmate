#!/usr/bin/env python3
"""Repository checks for WarbandMate.

No WoW client required. This validates naming, metadata, file lists,
localization key parity and localization usage. Lua syntax is checked by
scripts/check.sh when luaparse is available.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
errors: list[str] = []
warnings: list[str] = []


def fail(message: str) -> None:
    errors.append(message)


def warn(message: str) -> None:
    warnings.append(message)


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def toc_version(path: Path) -> str | None:
    match = re.search(r"^## Version:\s*(\S+)", read(path), re.MULTILINE)
    return match.group(1) if match else None


def lua_version(path: Path) -> str | None:
    match = re.search(r'ns\.version\s*=\s*"([^"]+)"', read(path))
    return match.group(1) if match else None


def localization_keys(path: Path, prefix: str) -> tuple[set[str], set[str]]:
    text = read(path)
    if "local zhCN = {" not in text:
        fail(f"{path}: missing zhCN table")
        return set(), set()
    en_part, zh_part = text.split("local zhCN = {", 1)
    pattern = re.compile(rf"^\s*({prefix}[A-Z0-9_]+)\s*=", re.MULTILINE)
    return set(pattern.findall(en_part)), set(pattern.findall(zh_part))


def duplicate_keys(text: str, prefix: str) -> list[str]:
    pattern = re.compile(rf"^\s*({prefix}[A-Z0-9_]+)\s*=", re.MULTILINE)
    seen: set[str] = set()
    duplicates: list[str] = []
    for key in pattern.findall(text):
        if key in seen and key not in duplicates:
            duplicates.append(key)
        seen.add(key)
    return duplicates


def used_keys(addon: Path, prefix: str) -> set[str]:
    keys: set[str] = set()
    pattern = re.compile(rf"\bL\.({prefix}[A-Z0-9_]+)")
    for path in addon.rglob("*.lua"):
        keys.update(pattern.findall(read(path)))
    return keys


def check_addon(folder: str) -> None:
    addon = ROOT / folder
    toc = addon / f"{folder}.toc"
    core = addon / "Core.lua"
    loc = addon / "Localization.lua"

    if not addon.is_dir():
        fail(f"missing addon folder: {folder}")
        return
    if not toc.is_file():
        fail(f"missing TOC: {toc}")
        return
    if not loc.is_file():
        fail(f"missing Localization.lua: {addon}")
        return

    tv = toc_version(toc)
    lv = lua_version(core) if core.is_file() else None
    if not tv:
        fail(f"{toc}: missing ## Version")
    if core.is_file() and not lv:
        fail(f"{core}: missing ns.version")
    if tv and lv and tv != lv:
        fail(f"{folder}: TOC version {tv} != Core.lua version {lv}")

    # Every runtime file listed in the TOC must exist.
    for line in read(toc).splitlines():
        line = line.strip()
        if not line or line.startswith("##"):
            continue
        if line.startswith("#"):
            continue
        if not (addon / line).is_file():
            fail(f"{toc}: listed file missing: {line}")

    # Localization parity and usage.
    prefixes = {
        "WarbandMate": "WM_",
        "WarbandMate_Fishing": "WM_FISH_",
        "WarbandMate_Quest": "WM_QUEST_",
        "WarbandMate_Chat": "WM_CHAT_",
        "WarbandMate_UI": "WM_UI_",
        "WarbandMate_Macros": "WM_MACROS_",
        "WarbandMate_Inventory": "WM_INV_",
        "WarbandMate_Cooking": "WM_COOK_",
        "WarbandMate_Archaeology": "WM_ARCH_",
        "WarbandMate_Tooltip": "WM_TIP_",
        "WarbandMate_Gold": "WM_GOLD_",
        "WarbandMate_Vendor": "WM_VENDOR_",
        "WarbandMate_Teleport": "WM_TP_",
        "WarbandMate_Loot": "WM_LOOT_",
    }
    prefix = prefixes.get(folder, "WM_")
    loc_text = read(loc)
    en_part, zh_part = loc_text.split("local zhCN = {", 1)
    en_keys, zh_keys = localization_keys(loc, prefix)
    for label, part in (("enUS", en_part), ("zhCN", zh_part)):
        duplicates = duplicate_keys(part, prefix)
        if duplicates:
            fail(f"{loc}: duplicate {label} keys: {', '.join(duplicates[:8])}")

    if en_keys != zh_keys:
        missing_zh = sorted(en_keys - zh_keys)
        missing_en = sorted(zh_keys - en_keys)
        if missing_zh:
            fail(f"{loc}: missing zhCN keys: {', '.join(missing_zh[:8])}")
        if missing_en:
            fail(f"{loc}: missing enUS keys: {', '.join(missing_en[:8])}")

    used = used_keys(addon, prefix)
    undefined = sorted(used - en_keys)
    if undefined:
        fail(f"{addon}: used but undefined keys: {', '.join(undefined[:12])}")

    # Plugin contract checks.
    if folder != "WarbandMate":
        toc_text = read(toc)
        if "## Dependencies: WarbandMate" not in toc_text:
            fail(f"{toc}: missing ## Dependencies: WarbandMate")
        host_file = addon / "Host.lua"
        module_file = addon / "Module.lua"
        ok_plugin = host_file.is_file() and "WarbandMateAPI:RegisterPlugin" in read(host_file)
        ok_module = module_file.is_file() and (
            "WarbandMateAPI:RegisterPlugin" in read(module_file)
            or "RegisterFeatureModule" in read(module_file)
            or "CreateFeatureModule" in read(module_file)
        )
        if not ok_plugin and not ok_module:
            fail(f"{addon}: missing Host.lua or Module.lua registration")


def check_legacy() -> None:
    bad_patterns = [
        re.compile(r"\bRoleMate\b"),
        re.compile(r"\bROLEMATE\b"),
        re.compile(r"\bRM_[A-Z0-9_]+"),
        re.compile(r"/rm(?![A-Za-z0-9_])"),
    ]
    for addon in (
        "WarbandMate", "WarbandMate_Fishing", "WarbandMate_Inventory",
        "WarbandMate_Cooking", "WarbandMate_Archaeology",
        "WarbandMate_Tooltip", "WarbandMate_Gold",
        "WarbandMate_Vendor", "WarbandMate_Teleport",
        "WarbandMate_Loot",
    ):
        for path in (ROOT / addon).rglob("*"):
            if path.suffix not in {".lua", ".toc", ".xml"} or not path.is_file():
                continue
            text = read(path)
            for pattern in bad_patterns:
                if pattern.search(text):
                    fail(f"{path}: legacy naming found: {pattern.pattern}")


def check_root_docs() -> None:
    for name in ("README.md", "docs/SUITE_PLAN.md", "docs/PLUGIN_API.md", "docs/ENGINEERING.md"):
        if not (ROOT / name).is_file():
            warn(f"missing documentation: {name}")


def main() -> int:
    for folder in (
        "WarbandMate", "WarbandMate_Fishing",
        "WarbandMate_Quest", "WarbandMate_Chat",
        "WarbandMate_UI",
        "WarbandMate_Macros",
        "WarbandMate_Inventory",
        "WarbandMate_Cooking", "WarbandMate_Archaeology",
        "WarbandMate_Tooltip", "WarbandMate_Gold",
        "WarbandMate_Vendor", "WarbandMate_Teleport",
        "WarbandMate_Loot",
    ):
        check_addon(folder)
    check_legacy()
    check_root_docs()

    for message in warnings:
        print(f"WARN  {message}")
    for message in errors:
        print(f"FAIL  {message}")
    if errors:
        print(f"\n{len(errors)} check(s) failed")
        return 1
    print("\nAll project checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
