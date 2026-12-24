# WarbandMate

WarbandMate is a Warband-wide quality-of-life add-on suite for World of Warcraft
Retail (Interface `120107`). Version **2.1.0** adds the warband summary page and
richer cross-character search on top of the v2 rewrite: one host
add-on, focused companion add-ons, a single declarative settings registry and a
shared native in-window UI framework.

> **Upgrading from 1.x:** v2 has no migration path. Remove every old
> `WarbandMate*` folder from `Interface/AddOns` and delete/reset old
> `WarbandMate*.lua` SavedVariables files before installing v2.

## Modules

The host (`addons/WarbandMate`) is required for every companion. Module IDs are
also slash commands (`/wbm <id>`). Modules without real data/operations are pure
configuration pages generated from the settings schema; modules with data pages
get an automatic final `设置 / Settings` subtab.

### Host built-in pages

| Category | Top-level pages | Modules / subpages |
|---|---|---|
| 角色 Character | 战团汇总 | `overview` Class Distribution, `matrix` Race Distribution, `summary` Account Summary / Activity Overview, `grids` Equipment / Currencies / Professions / Mythic+ / Reputations / Quests, `achievements` Achievement Matrix; ungrouped `characters` Warband Characters and `names` Names |
| 角色 Character | Leveling | `leveling` Current Progress, History, HUD settings |
| 物品 Items | 背包与物品 | `inventory` Search/Currencies/Guild Banks/Shopping List, `gearlv` Gear & Item Level, `itemoverlay` Item Icon Overlays (container actions in the Search toolbar) |
| 物品 Items | 商人补货 | `vendor` Vendor Restock list, auto restock and alerts |
| 物品 Items | 拾取 | `loot` Recent Loot, auto loot and notifications |
| 物品 Items | 金币与账本 | `gold` Balance + `ledger` Overview/Auction House/Vendor History/Records |
| 探索 Explore | 地下城与团队副本 | `dungeon` Instances, Instance Details (difficulty loot, route, lockout and collection progress), Delves |
| 探索 Explore | 地图与传送 | `teleport` Teleports, `mapnotes` Map Notes, `waypoint` Waypoints |
| 探索 Explore | 任务 / 日程提醒 | `quest` Quest Log + auto settings, `agenda` Reminders / Calendar |
| 藏品 Collection | 藏品 | `collection` Collection Catalog, Wishlist, collection progress, previews and settings |
| 界面 Interface | Tooltips · Action Bars · Units & Nameplates · Minimap & World Map · Chat · Auto Interaction · Display & Windows · Info Bar | `tooltip`, `actionbars`, `unitframes`/`resourcebars`/`nameplates`/`statspanel`, `minimap`/`worldmap`, `chat`, `autointeraction`, `cameradisplay`/`uielements`/`windowmove`, `infobar` |
| 宏 Macros | 宏 | `macros` General Macros, Common Macros, editor quick commands |
| 专业 Professions | 专业总览 | `professions` overview cards plus 11 profession pages; Fishing, Cooking and Archaeology remain dedicated pages |
| 设置 Settings | 关于 · 配置方案 · WarbandMate 设置 | `about`, `profiles`, `suitesettings` |

> Legacy module IDs and `/wbm <id>` commands stay compatible (for example
> `/wbm blacksmithing` opens the Blacksmithing page directly). The old `weekly`
> module was removed from the registry; its snapshot fields live in the always-enabled
> roster scanner (`characters`), and legacy `db.weekly` data remains writable only for
> compatibility.

Not implemented by design: online account sharing (use `profiles.sync` export/import),
legacy garrisons/covenants/talents/spellbook systems, guild communication or remote
guild-member gear requests, and bundled third-party libraries or Altoholic/DataStore
databases.

### Companion add-ons (10)

| Folder | Module ID | Category | Page |
|---|---|---|---|
| `WarbandMate_Inventory` | `inventory` | Items (Bags & Items) | 背包与物品 / Bags & Items |
| `WarbandMate_Fishing` | `fishing` | Professions | 钓鱼 / Fishing |
| `WarbandMate_Cooking` | `cooking` | Professions | 烹饪 / Cooking |
| `WarbandMate_Archaeology` | `archaeology` | Professions | 考古学 / Archaeology |
| `WarbandMate_Leveling` | `leveling` | Character | 升级 / Leveling |
| `WarbandMate_Macros` | `macros` | Macros | 宏 / Macros |
| `WarbandMate_Teleport` | `teleport` | Explore (Maps & Travel) | 传送 / Teleport |
| `WarbandMate_Waypoint` | `waypoint` | Explore (Maps & Travel) | 路径点 / Waypoints |
| `WarbandMate_Dungeon` | `dungeon` | Explore | 地下城与团队副本 / Dungeons & Raids |
| `WarbandMate_MapNotes` | `mapnotes` | Explore (Maps & Travel) | 地图笔记 / Map Notes |

Companion add-ons declare `## Dependencies: WarbandMate`, own their SavedVariables
and register themselves via `WarbandMateAPI:DefineModule`. `Inventory` provides
the shared `items@1` service consumed by tooltip/cooking/vendor integrations and
`prices@1` (host) provides cached Auctionator/manual/scanned market prices.
Inventory tracks all characters' bags, reagent bag, character/warband banks,
equipped gear, offline mail, auctions, guild banks and void storage, plus
currencies, multi-guild summaries, shopping lists with price estimates and
Auctionator export, native transfer/sort actions and an opt-in native bag skin.
The Vendor Restock page provides auto restock, durability/bag alerts and restock
export; Tooltips provides opt-in item/spell IDs, unit target info, auction reference
prices and ledger market lines, storage/per-character/guild-bank/tab counts, recipe
sources/learned status, collection/catalyze status, player/currency/quest/achievement
IDs and item level/sell price lines.

## Installation

1. Close the game (or prepare to `/reload`).
2. Remove old `WarbandMate*` folders and old SavedVariables if upgrading from 1.x.
3. Copy the desired folders from `addons/` into:

   ```text
   World of Warcraft/_retail_/Interface/AddOns/
   ├── WarbandMate/
   ├── WarbandMate_Inventory/
   └── ... (optional companions)
   ```

   Or extract `dist/WarbandMate-2.1.0.zip` into `Interface/AddOns/`.
4. Launch the game and use `/wbm` to open the window.

## Commands

All commands use `/wbm` (alias `/warbandmate`). WoW reserves `/wm` for its
built-in world-marker command, so WarbandMate no longer registers `/wm`.

| Command | Purpose |
|---|---|
| `/wbm` | Toggle the main window |
| `/wbm show` / `/wbm hide` | Show or hide the main window |
| `/wbm <module-id>` | Open a module page (e.g. `/wbm tooltip`, `/wbm fishing`, `/wbm inventory`) |
| `/wbm settings [module-id]` | Open suite settings or a module's settings page |
| `/wbm search <text>` | Search pages, features and settings (English or Chinese) |
| `/wbm errors [show\|clear\|copy]` | Show, clear or copy the runtime error log |
| `/wbm version` | Show version, Interface, schema, character and error counts |
| `/wbm help` | List commands and module shortcuts |
| `/wbm debug [on\|off]` | Toggle debug messages |
| `/wbm inv [scan\|find <text>\|tobank\|frombank\|towarband\|fromwarband\|toguild\|fromguild\|sortbags\|sortbank\|sortwarband\|cur [id]\|guilds [itemID]\|shop [add\|remove\|clear\|list]]` | Inventory scan/search, transfers/sort, currency/guild/shop actions |
| `/wbm vendor [restock [add\|remove <itemID>\|clear\|list\|export\|buy]]` | Restock list, auto restock and Auctionator export |
| `/wbm price [itemID\|scan <itemID>\|clear\|status]` | Query or scan cached Auction House prices |

## Development

All v2 source lives under `addons/`.

```bash
python scripts/check_v2.py       # TOC/files, luac syntax, banned tokens/terms
lua tests/v2/run.lua             # headless runtime tests (tests/v2/stub.lua)
bash scripts/check.sh            # static checks + Lua tests + luac -p
bash scripts/package_v2.sh       # build and assert dist/WarbandMate-2.1.0.zip
```

On Windows: `python scripts\check_v2.py`, `lua tests\v2\run.lua`, and
`tools/deploy.ps1` (mirrors `addons/` into the WoW `Interface/AddOns`, backs up
existing add-ons to `backups/`, and removes stale legacy folders before copying).
After deploying, `/reload` in game and check the runtime log with
`tools/Get-WarbandMateLog.ps1 -Last 20 -Full`.

Public download site (`https://wbm.titans.network`):

```bash
bash scripts/build_site.sh   # build dist zip + site/ (optional WM_DEPLOY_DIR=...)
bash scripts/deploy-site.sh  # build, mirror to origin and check public domain
```

### Documentation

- [`docs/v2/CONTRACT.md`](docs/v2/CONTRACT.md) — developer contract, manifest and API
- [`docs/v2/ARCHITECTURE.md`](docs/v2/ARCHITECTURE.md) — runtime, registry, lifecycle and UI structure
- [`docs/v2/TERMINOLOGY.md`](docs/v2/TERMINOLOGY.md) — categories, page names, banned terms
- [`docs/v2/UI_STANDARD.md`](docs/v2/UI_STANDARD.md) — layout, style tokens, components and settings
- [`docs/v2/COMPONENTS.md`](docs/v2/COMPONENTS.md) — standard GUI and business component catalog/API
- [`docs/v2/LESSONS.md`](docs/v2/LESSONS.md) — reusable UI/architecture/testing lessons
- [`docs/v2/ENGINEERING_RULES.md`](docs/v2/ENGINEERING_RULES.md) — mandatory consistency rules
- [`docs/v2/WOW_API_NOTES.md`](docs/v2/WOW_API_NOTES.md) — verified WoW API/mechanic notes (`WOW-xxx`)
- [`docs/v2/QUALITY_AUDIT_2026-12-24.md`](docs/v2/QUALITY_AUDIT_2026-12-24.md) — full implementation audit and plan completion status
- [`docs/v2/DEPLOY_SITE.md`](docs/v2/DEPLOY_SITE.md) — `wm.titans.network` download site build/deploy
- [`CONTRIBUTING.md`](CONTRIBUTING.md), [`SECURITY.md`](SECURITY.md), [`CHANGELOG.md`](CHANGELOG.md), [`NOTICE.md`](NOTICE.md)

## License

MIT — see [`LICENSE`](LICENSE). Not affiliated with Blizzard Entertainment.
