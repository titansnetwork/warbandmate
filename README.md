# WarbandMate

WarbandMate is a Warband-wide quality-of-life add-on suite for World of Warcraft
Retail (Interface `120107`). Version **2.0.0** is a complete rewrite: one host
add-on, focused companion add-ons, a single declarative settings registry and a
shared native in-window UI framework.

> **Upgrading from 1.x:** v2 has no migration path. Remove every old
> `WarbandMate*` folder from `Interface/AddOns` and delete/reset old
> `WarbandMate*.lua` SavedVariables files before installing v2.

## Modules

The host (`addons/WarbandMate`) is required for every companion. Module IDs are
also slash commands (`/wm <id>`). Modules without real data/operations are pure
configuration pages generated from the settings schema; modules with data pages
get an automatic final `设置 / Settings` subtab.

### Host built-in pages

| Category | Module IDs |
|---|---|
| 角色 Character | `overview` 战团总览, `matrix` 职业矩阵, `characters` 战团角色, `names` 命名建议, `weekly` 每周进度, `gold` 金币, `profiles` 配置方案 |
| 专业 Professions | `blacksmithing` 锻造, `engineering` 工程学, `alchemy` 炼金术, `enchanting` 附魔, `herbalism` 草药学, `mining` 采矿, `leatherworking` 制皮, `tailoring` 裁缝, `jewelcrafting` 珠宝加工, `inscription` 铭文, `skinning` 剥皮 |
| 界面 Interface | `tooltip` 提示信息, `actionbars` 动作条, `unitframes` 单位框架, `resourcebars` 资源条, `nameplates` 姓名板, `minimap` 小地图, `worldmap` 世界地图, `gearlv` 装备与物品等级, `statspanel` 属性面板, `cameradisplay` 镜头与画面, `uielements` 界面元素 |
| 游戏 Gameplay | `loot` 拾取, `vendor` 商人, `autointeraction` 自动交互 |
| 社交 Social | `chat` 聊天与社交 |
| 任务 Quests | `quest` 任务 |
| 设置 Settings | `about` 关于, `suitesettings` WarbandMate 设置 |

### Companion add-ons (8)

| Folder | Module ID | Category | Page |
|---|---|---|---|
| `WarbandMate_Inventory` | `inventory` | Interface | 背包与物品 / Bags & Inventory |
| `WarbandMate_Fishing` | `fishing` | Professions | 钓鱼 / Fishing |
| `WarbandMate_Cooking` | `cooking` | Professions | 烹饪 / Cooking |
| `WarbandMate_Archaeology` | `archaeology` | Professions | 考古学 / Archaeology |
| `WarbandMate_Leveling` | `leveling` | Character | 升级 / Leveling |
| `WarbandMate_Macros` | `macros` | Character | 宏 / Macros |
| `WarbandMate_Teleport` | `teleport` | Gameplay | 传送 / Teleport |
| `WarbandMate_Waypoint` | `waypoint` | Gameplay | 路径点 / Waypoints |

Companion add-ons declare `## Dependencies: WarbandMate`, own their SavedVariables
and register themselves via `WarbandMateAPI:DefineModule`. `Inventory` provides
the shared `items@1` service consumed by tooltip/cooking/vendor integrations and
`prices@1` (host) provides cached Auctionator/manual/scanned market prices.
Inventory tracks all characters' bags, reagent bag, character/warband banks,
equipped gear, offline mail, auctions, guild banks and void storage, plus
currencies, multi-guild summaries, shopping lists with price estimates and
Auctionator export, native transfer/sort actions and an opt-in native bag skin.
The host Vendor page restores auto restock, junk list, alerts and restock
export; Tooltip has opt-in auction reference price, per-character and guild
bank count lines.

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

   Or extract `dist/WarbandMate-2.0.0.zip` into `Interface/AddOns/`.
4. Launch the game and use `/wm` to open the window.

## Commands

All commands use `/wm` (alias `/warbandmate`):

| Command | Purpose |
|---|---|
| `/wm` | Toggle the main window |
| `/wm show` / `/wm hide` | Show or hide the main window |
| `/wm <module-id>` | Open a module page (e.g. `/wm tooltip`, `/wm fishing`, `/wm inventory`) |
| `/wm settings [module-id]` | Open suite settings or a module's settings page |
| `/wm search <text>` | Search pages, features and settings (English or Chinese) |
| `/wm errors [show\|clear\|copy]` | Show, clear or copy the runtime error log |
| `/wm version` | Show version, Interface, schema, character and error counts |
| `/wm help` | List commands and module shortcuts |
| `/wm debug [on\|off]` | Toggle debug messages |
| `/wm inv [scan\|find <text>\|tobank\|frombank\|towarband\|fromwarband\|toguild\|fromguild\|sortbags\|sortbank\|sortwarband\|cur [id]\|guilds [itemID]\|shop [add\|remove\|clear\|list]]` | Inventory scan/search, transfers/sort, currency/guild/shop actions |
| `/wm vendor [repair\|sell\|junk\|restock [add\|remove <itemID>\|clear\|list\|export\|buy]]` | Vendor repair/sell/restock actions and restock export |
| `/wm price [itemID\|scan <itemID>\|clear\|status]` | Query or scan cached Auction House prices |

## Development

All v2 source lives under `addons/`.

```bash
python scripts/check_v2.py       # TOC/files, luac syntax, banned tokens/terms
lua tests/v2/run.lua             # headless runtime tests (tests/v2/stub.lua)
bash scripts/check.sh            # static checks + Lua tests + luac -p
bash scripts/package_v2.sh       # build and assert dist/WarbandMate-2.0.0.zip
```

On Windows: `python scripts\check_v2.py`, `lua tests\v2\run.lua`, and
`tools/deploy.ps1` (mirrors `addons/` into the WoW `Interface/AddOns`, backs up
existing add-ons to `backups/`, and removes stale legacy folders before copying).
After deploying, `/reload` in game and check the runtime log with
`tools/Get-WarbandMateLog.ps1 -Last 20 -Full`.

Public download site (`https://wm.titans.network`):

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
- [`docs/v2/DEPLOY_SITE.md`](docs/v2/DEPLOY_SITE.md) — `wm.titans.network` download site build/deploy
- [`CONTRIBUTING.md`](CONTRIBUTING.md), [`SECURITY.md`](SECURITY.md), [`CHANGELOG.md`](CHANGELOG.md), [`NOTICE.md`](NOTICE.md)

## License

MIT — see [`LICENSE`](LICENSE). Not affiliated with Blizzard Entertainment.
