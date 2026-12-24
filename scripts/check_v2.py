#!/usr/bin/env python3
"""Static validation for the WarbandMate v2 addons in ``addons/``.

Checks:
- the addon directory layout (host + exactly ten companion folders)
- TOC metadata, listed file existence and Lua version assignments
- Lua syntax with ``luac -p`` when available
- banned legacy API/brand tokens
- forbidden legacy display terminology inside Lua string literals
- icon style policy: official atlas first, registered minimal custom TGA art

This script only inspects ``addons/``; legacy root folders are intentionally ignored.
"""

from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ADDONS_DIR = ROOT / "addons"

HOST = "WarbandMate"
EXPECTED_COMPANIONS = [
    "WarbandMate_Inventory",
    "WarbandMate_Fishing",
    "WarbandMate_Cooking",
    "WarbandMate_Archaeology",
    "WarbandMate_Leveling",
    "WarbandMate_Macros",
    "WarbandMate_Teleport",
    "WarbandMate_Waypoint",
    "WarbandMate_Dungeon",
    "WarbandMate_MapNotes",
]

# Official WoW addon-list category names. Includes the Blizzard TOC
# `Category` values (Character Advancement, Bags & Inventory, Professions,
# User Interface, Auction & Economy, Tooltips, Quality of Life, Miscellaneous)
# as well as the community directory categories used on Warcraft Wiki.
OFFICIAL_CATEGORIES = {
    "Character Advancement",
    "Bags & Inventory",
    "Auction & Economy",
    "Tooltips",
    "Quality of Life",
    "Miscellaneous",
    "Action Bars",
    "Auctions",
    "Buffs & Debuffs",
    "Chat",
    "Collections",
    "Combat",
    "Data Broker",
    "Development Tools",
    "Dungeons & Raids",
    "Equipment",
    "Expansion Features",
    "Housing",
    "Inventory",
    "Libraries",
    "Loot",
    "Map",
    "Media",
    "Minigames",
    "Other",
    "Pet Battles",
    "Professions",
    "PvP",
    "Quests",
    "Roleplay",
    "UI Overhaul",
    "Unit Frames",
    "User Interface",
}

LEGACY_API_TOKENS = [
    "RegisterPlugin",
    "CreateFeatureModule",
    "RegisterSettingsOptions",
    "EmbedSettings",
    "DataHub",
    "OpenEnhancements",
    "TAB_META_BY_ID",
]

OLD_BRAND_TOKENS = [
    "GoldMate",
    "TipMate",
    "HUDMate",
    "InventoryMate",
    "FishingMate",
    "CookingMate",
    "ArchaeologyMate",
    "LevelMate",
    "MacroMate",
    "TeleportMate",
    "WaypointMate",
    "LootMate",
    "VendorMate",
    "QuestMate",
    "ChatMate",
    "PromptMate",
    "AutoMate",
    "MapMate",
    "UIMate",
    "ResourceBarMate",
    "UnitFrameMate",
    "SkinMate",
    "WorldQuestMate",
]

# Forbidden old display names / terminology inside user-visible Lua strings.
BANNED_DISPLAY_SUBSTRINGS = [
    "界面增强",
    "界面精简",
    "任务自动化",
    "每周活动",
    "路标",
    "库存助手",
    "拾取助手",
    "配置档",
    "套件",
    "角色配置",
    "装等",
    "团本",
    "账户汇总",
    "商人售价",
    "账号通用",
    "战团共享",
    "Warband Shared",
    "Warband shared",
]
BANNED_DISPLAY_EXACT = re.compile(r"^(?:prompt|prompts|clean|enhance)$", re.IGNORECASE)
BANNED_CJK_REPLACEMENTS = [
    (re.compile(r"考古(?!学)"), "考古 -> 考古学"),
    (re.compile(r"工程(?!学)"), "工程 -> 工程学"),
    (re.compile(r"炼金(?!术)"), "炼金 -> 炼金术"),
]
BANNED_CJK_ABBREVIATIONS = [
    (re.compile(r"(?<![A-Za-z])M\+(?![A-Za-z])"), "M+ -> 史诗钥石"),
    (re.compile(r"(?<![A-Za-z])AH(?![A-Za-z])"), "AH -> 拍卖行"),
]

errors: list[str] = []
warnings: list[str] = []


def fail(message: str) -> None:
    errors.append(message)
    print(f"[FAIL] {message}")


def warn(message: str) -> None:
    warnings.append(message)
    print(f"[WARN] {message}")


def rel(path: Path) -> str:
    try:
        return path.relative_to(ROOT).as_posix()
    except ValueError:
        return path.as_posix()


def read_text(path: Path) -> str:
    data = path.read_bytes()
    try:
        return data.decode("utf-8-sig")
    except UnicodeDecodeError:
        warn(f"{rel(path)}: not valid UTF-8; decoding with replacement characters")
        return data.decode("utf-8", errors="replace")


def parse_toc(path: Path) -> tuple[dict[str, str], list[str]]:
    meta: dict[str, str] = {}
    files: list[str] = []
    for raw in read_text(path).splitlines():
        line = raw.strip()
        if not line:
            continue
        if line.startswith("##"):
            match = re.match(r"^##\s*([^:]+?)\s*:\s*(.*)$", line)
            if match:
                meta[match.group(1).strip()] = match.group(2).strip()
        elif not line.startswith("#"):
            files.append(line.replace("\\", "/"))
    return meta, files


def iter_string_literals(text: str):
    """Yield (line_number, string_text) for simple Lua quoted/long strings.

    Comments (line and block) are skipped so documentation never triggers the
    terminology check.
    """
    i = 0
    line = 1
    n = len(text)
    while i < n:
        ch = text[i]
        if ch == "\n":
            line += 1
            i += 1
            continue
        if ch == "-" and i + 1 < n and text[i + 1] == "-":
            long_open = re.match(r"--\[(=*)\[", text[i:])
            if long_open:
                eq = long_open.group(1)
                closing = "]" + eq + "]"
                end = text.find(closing, i + len(long_open.group(0)))
                if end == -1:
                    line += text[i:].count("\n")
                    return
                line += text[i:end + len(closing)].count("\n")
                i = end + len(closing)
                continue
            end = text.find("\n", i)
            if end == -1:
                return
            i = end
            continue
        if ch in ('"', "'"):
            quote = ch
            start_line = line
            i += 1
            buf: list[str] = []
            while i < n:
                cur = text[i]
                if cur == "\\":
                    if i + 1 < n:
                        nxt = text[i + 1]
                        if nxt == "\n":
                            line += 1
                        else:
                            buf.append(nxt)
                        i += 2
                        continue
                    i += 1
                    break
                if cur == quote:
                    i += 1
                    break
                if cur == "\n":
                    line += 1
                buf.append(cur)
                i += 1
            yield start_line, "".join(buf)
            continue
        if ch == "[":
            long_open = re.match(r"\[(=*)\[", text[i:])
            if long_open:
                eq = long_open.group(1)
                closing = "]" + eq + "]"
                start_line = line
                content_start = i + len(long_open.group(0))
                end = text.find(closing, content_start)
                if end == -1:
                    yield start_line, text[content_start:]
                    return
                content = text[content_start:end]
                yield start_line, content
                line += text[i:end + len(closing)].count("\n")
                i = end + len(closing)
                continue
        i += 1


def find_luac() -> list[str] | None:
    env = os.environ.get("LUAC")
    candidates = []
    if env:
        candidates.append([env])
    for name in ("luac", "luac5.4", "luac5.3", "luac5.1"):
        found = shutil.which(name)
        if found:
            candidates.append([found])
            break
    return candidates[0] if candidates else None


def check_lua_syntax(lua_files: list[Path]) -> None:
    luac = find_luac()
    if not luac:
        warn("luac not found; skipping Lua syntax check")
        return
    for path in lua_files:
        result = subprocess.run(
            [luac[0], "-p", str(path)],
            capture_output=True,
            text=True,
            timeout=20,
        )
        if result.returncode != 0:
            detail = (result.stderr or result.stdout or "").strip().replace("\n", " | ")
            fail(f"{rel(path)}: luac syntax error: {detail}")


def check_addon(addon_dir: Path, is_host: bool, lua_files: list[Path]) -> None:
    name = addon_dir.name
    toc = addon_dir / f"{name}.toc"
    if not addon_dir.is_dir():
        fail(f"missing addon folder: addons/{name}")
        return
    if not toc.is_file():
        fail(f"{rel(addon_dir)}: missing TOC file {name}.toc")
        return

    meta, files = parse_toc(toc)
    interface = meta.get("Interface")
    if interface != "120107":
        fail(f"{rel(toc)}: ## Interface must be 120107 (got {interface!r})")
    version = meta.get("Version")
    if version != "2.1.0":
        fail(f"{rel(toc)}: ## Version must be 2.1.0 (got {version!r})")
    title = meta.get("Title", "")
    if not title.startswith("WarbandMate"):
        fail(f"{rel(toc)}: ## Title must start with 'WarbandMate' (got {title!r})")
    category = meta.get("Category")
    if category not in OFFICIAL_CATEGORIES:
        fail(f"{rel(toc)}: ## Category must be an official addon category (got {category!r})")
    if not meta.get("Category-zhCN"):
        fail(f"{rel(toc)}: missing ## Category-zhCN")
    if not is_host:
        deps = meta.get("Dependencies", "")
        dep_names = [item.strip() for item in deps.split(",") if item.strip()]
        if HOST not in dep_names:
            fail(f"{rel(toc)}: companion ## Dependencies must include {HOST} (got {deps!r})")
    elif meta.get("Dependencies") and HOST in meta.get("Dependencies", ""):
        fail(f"{rel(toc)}: host TOC must not depend on itself")

    for relative in files:
        target = (addon_dir / relative).resolve()
        try:
            target.relative_to(addon_dir.resolve())
        except ValueError:
            fail(f"{rel(toc)}: listed file escapes addon folder: {relative}")
            continue
        if not target.is_file():
            fail(f"{rel(toc)}: listed file does not exist: {relative}")

    # Any `ns.version = "<ver>"` assignment must match the TOC version.
    version_pattern = re.compile(r"\bns\.version\s*=\s*([\"'])([^\"']+)\1")
    found_version = False
    for lua in sorted(addon_dir.rglob("*.lua")):
        text = read_text(lua)
        for match in version_pattern.finditer(text):
            found_version = True
            if match.group(2) != version:
                line = text.count("\n", 0, match.start()) + 1
                fail(f"{rel(lua)}:{line}: ns.version {match.group(2)!r} does not match TOC version {version!r}")
    if is_host and not found_version:
        fail(f"{rel(addon_dir)}: host must set ns.version = \"{version or '2.1.0'}\"")


def check_legacy_tokens(lua_files: list[Path]) -> None:
    api_patterns = [(token, re.compile(rf"\b{re.escape(token)}\b")) for token in LEGACY_API_TOKENS]
    brand_patterns = [(token, re.compile(rf"\b{re.escape(token)}\b")) for token in OLD_BRAND_TOKENS]
    for path in lua_files:
        text = read_text(path)
        lines = text.splitlines()
        for token, pattern in api_patterns + brand_patterns:
            for match in pattern.finditer(text):
                line_no = text.count("\n", 0, match.start()) + 1
                kind = "legacy API token" if token in LEGACY_API_TOKENS else "legacy brand name"
                fail(f"{rel(path)}:{line_no}: banned {kind} {token!r}: {lines[line_no - 1].strip()}")


def check_terminology(lua_files: list[Path]) -> None:
    for path in lua_files:
        text = read_text(path)
        for line_no, literal in iter_string_literals(text):
            stripped = literal.strip()
            if not stripped:
                continue
            if BANNED_DISPLAY_EXACT.match(stripped):
                fail(f"{rel(path)}:{line_no}: banned legacy display name {stripped!r}")
                continue
            for token in BANNED_DISPLAY_SUBSTRINGS:
                if token in literal:
                    fail(f"{rel(path)}:{line_no}: banned terminology {token!r} in string: {stripped[:120]!r}")
                    break
            else:
                has_cjk = any("\u4e00" <= ch <= "\u9fff" for ch in literal)
                for regex, description in BANNED_CJK_REPLACEMENTS:
                    if regex.search(literal):
                        fail(f"{rel(path)}:{line_no}: banned terminology ({description}) in string: {stripped[:120]!r}")
                        break
                else:
                    if has_cjk:
                        for regex, description in BANNED_CJK_ABBREVIATIONS:
                            if regex.search(literal):
                                fail(f"{rel(path)}:{line_no}: banned abbreviation ({description}) in string: {stripped[:120]!r}")
                                break


BANNED_COMPONENT_NAMES = [
    "MakeLabel", "AddTextPair", "AddAlignedStatPair", "CreateListView",
    "KeyValueList", "StatGrid", "ListingToolbar", "FilterBar",
    "SplitPane", "DetailPane",
]


def check_component_discipline(lua_files: list[Path]) -> None:
    """Keep the standard GUI library central.

    Component constructors (CreateFrame/CreateFontString) are allowed only in
    the host UI library. Business modules and companion addons must use the
    standard components and UI.Style tokens through them.
    """
    raw_pattern = re.compile(r"\bCreateFrame\s*\(|:\s*CreateFontString\s*\(")
    token_pattern = re.compile(r"\bUI\.Style\.(?:fonts|colors)\b")
    banned_patterns = [(name, re.compile(rf"\b{re.escape(name)}\b")) for name in BANNED_COMPONENT_NAMES]
    for path in lua_files:
        relpath = path.relative_to(ADDONS_DIR).as_posix()
        text = read_text(path)
        lines = text.splitlines()
        is_ui_library = relpath.startswith(f"{HOST}/UI/")
        is_core_frame = relpath == f"{HOST}/Core/Init.lua"
        if not is_ui_library and not is_core_frame:
            for match in raw_pattern.finditer(text):
                line_no = text.count("\n", 0, match.start()) + 1
                fail(f"{rel(path)}:{line_no}: raw frame/font creation must use the standard UI component library: {lines[line_no - 1].strip()}")
            for match in token_pattern.finditer(text):
                line_no = text.count("\n", 0, match.start()) + 1
                fail(f"{rel(path)}:{line_no}: direct UI.Style fonts/colors access outside the UI library: {lines[line_no - 1].strip()}")
        for name, pattern in banned_patterns:
            for match in pattern.finditer(text):
                line_no = text.count("\n", 0, match.start()) + 1
                fail(f"{rel(path)}:{line_no}: removed/non-standard component helper {name!r}: {lines[line_no - 1].strip()}")


def check_consistency_rules(lua_files: list[Path]) -> None:
    """Keep money/visual/migration/platform logic on one shared implementation."""
    rules = [
        (
            "GetMoneyString",
            re.compile(r"\bGetMoneyString\b"),
            lambda relpath: relpath == f"{HOST}/UI/Data.lua",
            "money formatting must go through UI:FormatMoney and UI.Data",
        ),
        (
            "SetDesaturated",
            re.compile(r"(?<!VisualState)\.SetDesaturated\b"),
            lambda relpath: relpath.startswith(f"{HOST}/UI/"),
            "texture dimming must use UI.VisualState or host UI components",
        ),
        (
            "settings.migrations assignment",
            re.compile(r"settings\.migrations\.[A-Za-z0-9_]+\s*="),
            lambda relpath: False,
            "persisted migrations must use ns.Migrations:Run(db, key, ...)",
        ),
        (
            "direct CreateTexture method",
            re.compile(r":\s*CreateTexture\s*\("),
            lambda relpath: relpath.startswith(f"{HOST}/UI/"),
            "specialized textures must use UI:CreateTextureRegion or host UI components",
        ),
    ]
    for path in lua_files:
        relpath = path.relative_to(ADDONS_DIR).as_posix()
        text = read_text(path)
        lines = text.splitlines()
        for name, pattern, allowed, reason in rules:
            if allowed(relpath):
                continue
            for match in pattern.finditer(text):
                line_no = text.count("\n", 0, match.start()) + 1
                fail(f"{rel(path)}:{line_no}: {name} forbidden: {reason}: {lines[line_no - 1].strip()}")


def check_icon_style(lua_files: list[Path]) -> None:
    """Enforce official-atlas-first with only registered minimal custom TGA art."""
    style_path = ADDONS_DIR / HOST / "UI" / "Style.lua"
    if not style_path.is_file():
        fail("missing host UI/Style.lua for icon registry check")
        return
    style_text = read_text(style_path)
    for marker, message in (
        ("officialAtlasFirst = true",
         "iconPolicy must enable officialAtlasFirst"),
        ("bundleExtractedBlizzardAssets = false",
         "iconPolicy must forbid bundling extracted Blizzard assets"),
        ('previewDir = "assets"',
         "iconPolicy must declare the non-deployed assets preview directory"),
    ):
        if marker not in style_text:
            fail(f"{rel(style_path)}: {message}")

    media_dir = ADDONS_DIR / HOST / "media"
    tga_files = sorted(media_dir.glob("*.tga")) if media_dir.is_dir() else []
    for tga in tga_files:
        if tga.name not in style_text:
            fail(f"{rel(tga)}: custom TGA asset is not registered in {rel(style_path)}")

    # No extracted Blizzard or stray custom binary art outside the host media root.
    for path in sorted(ADDONS_DIR.rglob("*")):
        if not path.is_file() or path.suffix.lower() not in {".tga", ".blp"}:
            continue
        try:
            path.relative_to(media_dir)
            continue
        except ValueError:
            pass
        fail(f"{rel(path)}: art binaries may only live in {rel(media_dir)}; "
             "reference official Blizzard assets at runtime instead of bundling them")

    custom_path_re = re.compile(
        r"Interface[/\\]+AddOns[/\\]+WarbandMate[/\\]+media[/\\]",
        re.IGNORECASE,
    )
    for path in lua_files:
        if path == style_path:
            continue
        text = read_text(path)
        for line_no, literal in iter_string_literals(text):
            if custom_path_re.search(literal):
                fail(f"{rel(path)}:{line_no}: custom media path outside UI/Style.lua; "
                     "register it in UI.Style.icons and read via UI:GetStyleTexture()")


def main() -> int:
    print("WarbandMate v2 static checks (addons/ only)")
    if not ADDONS_DIR.is_dir():
        fail("addons/ directory not found")
        print(f"\n{len(errors)} error(s), {len(warnings)} warning(s)")
        return 1

    dirs = sorted(p for p in ADDONS_DIR.iterdir() if p.is_dir() and p.name.startswith("WarbandMate"))
    names = [p.name for p in dirs]

    if HOST not in names:
        fail(f"missing host addon folder addons/{HOST}")

    companions = sorted(n for n in names if n.startswith("WarbandMate_"))
    expected = sorted(EXPECTED_COMPANIONS)
    for missing in [n for n in expected if n not in companions]:
        fail(f"missing expected companion addon folder addons/{missing}")
    for extra in [n for n in companions if n not in expected]:
        fail(f"unexpected companion addon folder addons/{extra} (expected exactly the 10 documented companions)")

    # Collect all Lua files in addons/ (also from unexpected directories, so checks still apply).
    lua_files = sorted(ADDONS_DIR.rglob("*.lua"))
    if not lua_files:
        fail("no Lua files found under addons/")

    for addon_dir in dirs:
        if addon_dir.name == HOST or addon_dir.name in EXPECTED_COMPANIONS:
            for lua in addon_dir.rglob("*.lua"):
                if lua not in lua_files:
                    lua_files.append(lua)
            check_addon(addon_dir, addon_dir.name == HOST, lua_files)

    lua_files = sorted(set(lua_files))
    check_lua_syntax(lua_files)
    check_legacy_tokens(lua_files)
    check_terminology(lua_files)
    check_component_discipline(lua_files)
    check_consistency_rules(lua_files)
    check_icon_style(lua_files)

    print(f"\nChecked {len(lua_files)} Lua file(s) in {len(dirs)} addon folder(s).")
    if warnings:
        print(f"{len(warnings)} warning(s)")
    if errors:
        print(f"{len(errors)} error(s)")
        return 1
    print("All v2 static checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
