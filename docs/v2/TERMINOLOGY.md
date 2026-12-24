# WarbandMate v2 Terminology

Use these terms consistently in code, manifest fields, comments, changelogs and
user-visible text.

## Structure terms

| Concept | Term (en / zh) | Meaning |
|---|---|---|
| Navigation group | category / 分类 | One of the categories below; drives bottom category strip and manifest `category`. |
| Page group | group / 页面分组 | Optional manifest `group` key merging related module pages under one simplified top tab; grouped config-only settings render as grouped sections in one page, and page headers never add sibling tabs. |
| Module page | page / module / 页面、模块 | A `DefineModule` manifest entry with an id used by `/wbm <id>`. |
| View sub-tab | view / 视图子页 | A manifest `views[]` entry with its own `create` (and optional `refresh`) rendered inside the module page. |
| Settings sub-tab | settings / 设置 | Automatic last sub-tab rendered by `Settings/Renderer.lua` when `hasSettings` is true. |
| Config-only page | config-only / 纯设置页 | Module with no `views`; settings fill the page directly. |
| Feature | feature / 功能 | Toggleable behavior with `activate`/`deactivate`/optional `applyOption`, stored in `settings.enabled[feature.id]`. |
| Option | option / 选项 | Typed sub-setting of a feature (`boolean`, `slider`, `select`, `input`, …), stored in `settings.options[feature.id][key]`. |
| Custom control | control / 控件 | Module-level settings descriptor in `controls[]` (`header`, `info`, `boolean`, `slider`, `select`, `input`, `button`), stored in `settings.values[key]` unless `get`/`set` is supplied. |
| Service | service / 服务 | Versioned table registered through `RegisterService` and requested via `requires`. |
| Context | ctx / 上下文 | Per-feature runtime object passed to `activate`/`deactivate`/`applyOption` and view calls. |
| Saved variable | SavedVariables / 存档变量 | Per-add-on persistent global table (`WarbandMateDB`, `WarbandMate_*DB`). |

## Categories

| Key | English | 中文 | Order |
|---|---|---|---|
| `character` | Character | 角色 | 1 |
| `items` | Items | 物品 | 2 |
| `adventure` | Explore | 探索 | 3 |
| `collection` | Collection | 藏品 | 4 |
| `interface` | Interface | 界面 | 5 |
| `macros` | Macros | 宏 | 6 |
| `profession` | Professions | 专业 | 7 |
| `settings` | Settings | 设置 | 8 |

The runtime maps an invalid or missing category to the internal `other` 其他
fallback; manifest authors must use the keys above. Legacy remembered category
keys remain readable during migration: `gameplay`, `quests` and `explore`
resolve to `adventure` (now labelled 探索/Explore), and `social` resolves to
`interface`.

`adventure` keeps the **current character** as its operational scope for
dungeon lockouts/CD, kills, manual marks, reset and difficulty sync.
`collection` remains the explicit **warband-wide** exception because
mount/pet/toy/transmog collection data is account-level in WoW. Cross-character
lockout data, if added later, is a read-only warband CD snapshot and must be
labelled separately from live current-character lockouts (see
`ARCHITECTURE.md` → Data scope).

### Adventure hierarchy (data vs UI levels)

| Level | Scope | Owns | Primary UI |
|---|---|---|---|
| Expansion 资料片 | Browse/filter | expansion logo, ordinal, instance count | `dungeon.catalog` left cards; `collection.catalog` left category rail (entries sortable by expansion) |
| Instance 副本 | Instance-level | expansion/kind, available difficulties, CD/lockout/reset, total bosses, overall boss/collection progress, entrance navigation | catalog rows; detail header/cards; `drops` scope = all bosses; `dungeon.progress` |
| Boss 首领 | Boss-level | pin/route step/floor, focus target, lockout kills, manual kill mark, optional flag, per-boss loot count and `collected/total loot` | selected boss pin/row; target panel actions; `loot` scope = current boss |
| Item / Drop 物品与战利品 | Item-level | item ID/name/icon/quality/kind (mount/pet/toy/transmog), collected state, all sources (instance + boss [+ difficulty]) | dungeon detail loot rows (global `collection.drops` tab removed); item tooltips |
| Collection 藏品 | Warband-level | account-wide mounts/pets/toys/heirlooms/appearances/housing decor + seven special collection categories, recent acquisitions, wishlist | `collection.catalog` (default mounts, left rail includes special groups, 3-column cards) + `collection.wishlist` |

Interaction rules:
- Open-action buttons use the `打开** / Open ...` label pattern (`打开地图 / Open Map`,
  `打开藏品 / Open Collection`, `打开副本 / Open Instance`, `打开传送 / Open Teleport`,
  `打开<专业名> / Open <Profession>` such as `打开工程学 / Open Engineering` or
  `打开钓鱼 / Open Fishing`, `打开宏伟宝库 / Open Great Vault`, `打开日志 / Open Log`);
  never label an action button with only the bare target noun.
- Setting-item markers: an independent-panel setting shows a trailing panel
  glyph (`独立面板 / Independent Panel`); a setting that needs a UI reload shows
  a trailing refresh glyph (`需要重载界面 / Requires UI Reload`); settings with
  both properties show panel then refresh. Markers are metadata flags
  (`panel = true` / `reload = true`) rendered inline after the setting label,
  never text suffixes.
- Opening an instance detail starts at **instance level** (no boss target, all
  bosses shown, drop scope `all bosses`). Clicking a boss row or map pin enters
  **boss level** (highlights that boss/route, shows boss actions, drop scope
  switches to `current boss`). Clicking the selected boss/pin again clears the
  selection and returns to instance level; the selection is persisted per
  character/instance.
- The former `collection.drops` global item-list tab was removed; dungeon detail
  drop rows and item tooltips remain the drop-level UI. The `collection`
  module exposes only `collection.catalog` (default mounts) and
  `collection.wishlist`, each with a 3-column icon+name card grid.

### Profession hierarchy (data vs UI levels)

| Level | Scope | Owns | Primary UI |
|---|---|---|---|
| Expansion 资料片 | Skill-line version | independent skill line, concentration currency, knowledge/spec config | left expansion card rail on overview and every profession module |
| Profession 专业 | Profession + expansion | per-character skill, recipes, records, concentration, profession config, tools | top-level profession modules (`professions` overview + 11 profession pages + companions); skill/recipe character lists |
| Character 角色 | Character + profession + expansion | skill/max, concentration amount/max, available knowledge and spec tab states, equipped tool/accessory slots | level-3 gathering/crafting detail page opened from a character row |

- `Concentration` is `专注值` (crafting profession resource per character/expansion, cap 1000).
- `profession config` is `专业配置` (available knowledge points and specialization tab lock/unlock states).
- `profession tools` is `专业工具` (equipped tool/accessory slots); `profession accessories` is `专业配饰` (the accessory slots shown alongside the tool in character rows and detail cards); do not use `角色配置` or `配置档`.
- `difficulty button` is `难度按钮`: fixed 80×22 px single-line control matching common button height, showing
  only the difficulty name, tinted by the official lockout rule (`无 / 每日 / 每周 / 单次`
  = None / Daily / Weekly / Once; normal dungeons None, heroic Daily, Mythic
  dungeons and all raid difficulties including LFR Weekly) with the same-hue
  base/border (border darker than the fill) and a discrete five-stage
  (0/25/50/75/100%) total-unique-loot collection fill; tooltips show state
  (`已锁定 / 无锁定 / 可击杀`), official lockout rule, aggregate unique loot
  progress and click hint, never a per-kind breakdown.

## Page groups

The bottom categories follow user goals: 角色 (warband identity/roster and
leveling), 物品 (bags, vendors, loot, gold/ledger), 探索 (dungeons and
map/travel content), 藏品 (first-level Collection page), 界面 (high-frequency
interface enhancements, chat, interaction and display settings), 宏 (first-level
Macros page), 专业 (profession hub + specialty professions) and 设置 (suite
settings, profiles, about). Related modules merge under one simplified group tab
so there are not dozens of tiny pages:

- each group is one top tab/page; page headers never add sibling tabs or
  switchers after the title;
- config-only grouped modules merge their settings into one scroll, grouped by
  module title and their feature `group` section headers;
- grouped modules with views expose all their views as the page's sub-tabs
  plus one merged `设置` sub-tab;
- module ids, `/wbm <id>` commands (including legacy profession commands),
  settings storage, views/sub-tabs and search deep links stay per module
  (search paths use `分类 › 分组 › 模块`);
- a manifest may set `hidden = true` for legacy command compatibility without
  showing a page in navigation or search; no hidden `weekly` module is registered —
  the roster scanner lives in the always-enabled `characters` module and legacy
  `db.weekly` remains writable compatibility data only.

| Category | Key | 中文 | English | Modules |
|---|---|---|---|---|
| `character` | `warband` | 战团汇总 | Warband Summary | `overview`, `matrix`, `summary`, `grids`, `achievements` (views: `summary.account`, `summary.activity`, `grids.equipment`, `grids.currencies`, `grids.professions`, `grids.mythicplus`, `grids.reputations`, `grids.quests`, `achievements.matrix`; overview/matrix views first) |
| `items` | `bags` | 背包与物品 | Bags & Items | `inventory`, `gearlv`, `itemoverlay` |
| `items` | `economy` | 金币与账本 | Gold & Ledger | `gold`, `ledger` |
| `adventure` | `travel` | 地图与传送 | Maps & Travel | `teleport`, `mapnotes`, `waypoint` |
| `collection` | (no group) | 藏品 | Collection | `collection` (views: catalog, wishlist) |
| `interface` | `tooltip` | 提示信息 | Tooltips | `tooltip` |
| `interface` | `actionbars` | 动作条 | Action Bars | `actionbars` |
| `interface` | `units` | 单位与姓名板 | Units & Nameplates | `unitframes`, `resourcebars`, `nameplates`, `statspanel` |
| `interface` | `maps` | 小地图与世界地图 | Minimap & World Map | `minimap`, `worldmap` |
| `interface` | `chat` | 聊天 | Chat | `chat` |
| `interface` | (no group) | 自动交互 / 信息栏 | Auto Interaction / Info Bar | `autointeraction`, `infobar` |
| `interface` | `visuals` | 画面与窗口 | Display & Windows | `cameradisplay`, `uielements`, `windowmove` |
| `macros` | (no group) | 宏 | Macros | `macros` (views: general, common) |

Ungrouped top-level pages: 角色 战团角色/命名建议/升级; 物品 商人补货、拾取、背包与物品、
金币与账本; 探索 地下城与团队副本、地图与传送、任务、日程提醒; 藏品 藏品; 界面
提示信息/动作条/单位与姓名板/小地图与世界地图/聊天/自动交互/画面与窗口/信息栏; 宏 宏; 专业
专业总览 + 钓鱼/烹饪/考古学; 设置 关于/配置方案/WarbandMate 设置.

The legacy `navigation` group key resolves to `interface › maps`; the old
`lootvendor` grouping was removed; `loot` and `vendor` now live under `items`,
`quest` joins `adventure`, and `macros` / `profiles` live under
`macros` / `settings` respectively. `collection` and `macros` are first-level
bottom category tabs (not second-level tabs under Explore/Interface).

## Approved page titles and ids

| id | 中文 | English | Kind |
|---|---|---|---|
| `overview` | 职业分布 | Class Distribution | view inside `warband` group (class/spec cards only; first group subtab) |
| `matrix` | 种族分布 | Race Distribution | view inside `warband` group (race × class heatmap table; second group subtab) |
| `characters` | 战团角色 | Warband Characters | ungrouped character top-level page (view; race/class filters; list rows show 角色 / `等级数值+级 专精 职业` / 金币) |
| `names` | 命名建议 | Name Suggestions | ungrouped character top-level page before `leveling` (view; subtab 命名/Names) |
| `summary` | 战团汇总 | Warband Summary | module (views: `summary.account` realm-grouped account table; `summary.activity` mail/auction activity overview; both business data tables with search/filter popover/column config and sortable headers) |
| `summary.activity` | 活动总览 | Activity Overview | view (realm-grouped per-character mail count/gold/earliest expiry, auction count/buyout value/earliest expiry and last update columns with collapsible `-`/`+` realm subtotal headers, activity-only filter toggle, search, fixed footer sums with 共 n 项 count, tooltip entry details, right-click clear cache confirmation) |
| `grids` | 战团矩阵 | Warband Grids | module (views: `grids.equipment` equipment/level/item-level + 19-slot matrix; `grids.currencies` character rows grouped by realm × icon-only currency columns; `grids.professions` character rows grouped by realm × 14 icon-only profession skill columns; `grids.mythicplus` character rows grouped by realm × keystone, Great Vault and per-dungeon weekly best columns; `grids.reputations` faction rows × roster character columns; `grids.quests` realm-grouped character rows × Total/Daily/Weekly/Callings/Campaign/Other/Ready quest count columns; all use compact search/filter/refresh/columns toolbar, fixed summary footer and column config) |
| `grids.equipment` | 装备矩阵 | Equipment Grid | view (realm-grouped character rows with collapsible `-`/`+` realm slot subtotal headers; sortable character/level/item-level columns + optional 19 slot columns; compact filter popover + column config; fixed footer counts/average) |
| `grids.currencies` | 货币矩阵 | Currency Grid | view (realm-grouped character rows with collapsible `-`/`+` realm subtotal headers, sortable icon-only currency columns with 56–72 px min/max width and horizontal scroll, realm group rows with 共 n 项 label and footer-style aggregates, fixed footer sum/max with 共 n 项 count, compact search/scope/transferable popover and column config, no bottom hint) |
| `grids.professions` | 专业矩阵 | Profession Grid | view (realm-grouped character rows with collapsible `-`/`+` realm coverage headers, sortable icon-only profession columns for all 14 professions with 52–64 px min/max width, expansion selector + only-known toggle, realm group rows with 共 n 项 label and coverage aggregates, fixed footer coverage counts with 共 n 项 character count, row tooltips with skill/max, column config) |
| `grids.mythicplus` | 史诗钥石矩阵 | Mythic+ Grid | view (realm-grouped character rows with collapsible `-`/`+` realm subtotal headers, keystone/vault columns + sortable icon-only dungeon weekly-best columns with 52–64 px min/max width, unlocked-vault filter toggle, realm group rows with 共 n 项 label and footer-style max/count aggregates, fixed footer max weekly bests/counts with 共 n 项 character count, row tooltips with keystone, weekly best times and vault slots, column config) |
| `grids.reputations` | 声望矩阵 | Reputation Grid | view (faction rows × Account-wide column + roster character columns; account-wide rows show one account-wide standing with source character, character-scope rows show per-character standings; account-wide and watched filter toggles, faction/ID search, account-wide/character-column sort, footer account-wide + character tracked counts, row tooltips, column config) |
| `grids.quests` | 任务矩阵 | Quest Grid | view (realm-grouped character rows with collapsible `-`/`+` realm subtotal headers and Total/Daily/Weekly/Callings/Campaign/Other/Ready quest count columns, footer-style realm/footer sums, sortable character/level/metric columns, search + only-with-quest-log filter toggle, missing-snapshot placeholder `·`, tooltips with counts and snapshot time, column config) |
| `achievements` | 成就 | Achievements | module (group `warband`; view `achievements.matrix`: category rows × roster character columns with completed/total progress, search + progress-only filter, refresh and column config, fixed footer completed sums) |
| `achievements.matrix` | 成就矩阵 | Achievement Matrix | view (category rows with total achievement count suffix; per-character `completed/total` cells colored good/accent/muted, `·` for missing snapshots; header tooltips with level/class, recorded/account points and updated time; footer category count + completed sums) |
| `gold` | 金币 | Gold | view (subtab 余额总览/Balance) |
| `ledger` | 收支账本 | Ledger | module (`items › economy`; views `ledger.summary`, `ledger.auction`, `ledger.vendors`, `ledger.records` + settings; service `ledger` v1) |
| `ledger.summary` | 流水总览 | Ledger Overview | view (time range/character filters, income/outgoing/net/count stats, by-kind and by-character lists, monitor/limit hint) |
| `ledger.auction` | 拍卖行 | Auction House | view (all/sale/buy/listing/failure/token categories; time/item/amount/count/character/source rows with localized failure subtype) |
| `ledger.vendors` | 商人 | Vendors | view (all/sale/purchase/repair/flight/training/trading post categories) |
| `ledger.records` | 往来记录 | Records | view (all/mail/trade/crafting/quest/loot/mission categories) |
| `professions` | 专业总览 | Professions | module (single view `professions.overview`: 3-column × 14 profession cards + expansion rail) |
| `professions.overview` | 总览 | Overview | view (cards open the matching top-level profession page) |
| `professions.<profId>` | 锻造/工程学/炼金术/附魔/草药学/采矿/制皮/裁缝/珠宝加工/铭文/剥皮 | Blacksmithing / Engineering / Alchemy / Enchanting / Herbalism / Mining / Leatherworking / Tailoring / Jewelcrafting / Inscription / Skinning | view inside top-level module `<profId>` (left expansion rail + skill/recipe character lists; click character opens level-3 detail) |
| `professions` tabs | 总览 + 11 个专业子页 | Overview + 11 profession tabs | view tabs shown under the merged 专业总览 page: `professions.overview`, then `professions.blacksmithing`, `professions.engineering`, `professions.alchemy`, `professions.enchanting`, `professions.herbalism`, `professions.mining`, `professions.leatherworking`, `professions.tailoring`, `professions.jewelcrafting`, `professions.inscription`, `professions.skinning`; Fishing, Cooking and Archaeology remain separate companion pages |
| `collection` | 藏品 | Collection | view (catalog + wishlist, 3-column icon+name cards; first-level category tab) |
| `macros` | 宏 | Macros | companion view (general + common macros; first-level category tab) |
| `leveling` | 升级 | Leveling | companion view |
| `profiles` | 配置方案 | Profiles | view |
| `fishing` | 钓鱼 | Fishing | companion view |
| `cooking` | 烹饪 | Cooking | companion view |
| `archaeology` | 考古学 | Archaeology | companion view |
| `blacksmithing` | 锻造 | Blacksmithing | top-level profession module (view `professions.blacksmithing`) |
| `engineering` | 工程学 | Engineering | top-level profession module (view `professions.engineering`) |
| `alchemy` | 炼金术 | Alchemy | top-level profession module (view `professions.alchemy`) |
| `enchanting` | 附魔 | Enchanting | top-level profession module (view `professions.enchanting`) |
| `herbalism` | 草药学 | Herbalism | top-level profession module (view `professions.herbalism`) |
| `mining` | 采矿 | Mining | top-level profession module (view `professions.mining`) |
| `leatherworking` | 制皮 | Leatherworking | top-level profession module (view `professions.leatherworking`) |
| `tailoring` | 裁缝 | Tailoring | top-level profession module (view `professions.tailoring`) |
| `jewelcrafting` | 珠宝加工 | Jewelcrafting | top-level profession module (view `professions.jewelcrafting`) |
| `inscription` | 铭文 | Inscription | top-level profession module (view `professions.inscription`) |
| `skinning` | 剥皮 | Skinning | top-level profession module (view `professions.skinning`) |
| `tooltip` | 提示信息 | Tooltips | config |
| `actionbars` | 动作条 | Action Bars | config |
| `unitframes` | 单位框架 | Unit Frames | config |
| `resourcebars` | 资源条 | Resource Bars | config |
| `nameplates` | 姓名板 | Nameplates | config |
| `minimap` | 小地图 | Minimap | config |
| `worldmap` | 世界地图 | World Map | config |
| `gearlv` | 装备与物品等级 | Gear & Item Level | config |
| `statspanel` | 属性面板 | Stats Panel | config |
| `cameradisplay` | 镜头与画面 | Camera & Display | config |
| `uielements` | 界面元素 | UI Elements | config |
| `windowmove` | 窗口移动 | Window Movement | config |
| `loot` | 拾取 | Loot | view |
| `vendor` | 商人补货 | Vendor Restock | view (补货清单 + auto settings) |
| `autointeraction` | 自动交互 | Auto Interaction | config |
| `teleport` | 传送 | Teleport | companion view |
| `waypoint` | 路径点 | Waypoints | companion view |
| `dungeon` | 地下城与团队副本 | Dungeons & Raids | companion module (views `dungeon.catalog`, `dungeon.route`, `dungeon.navigation`, `dungeon.progress`, `dungeon.delves`, hidden legacy `dungeon.loot`) |
| `inventory` | 背包与物品 | Bags & Items | companion module (views `inventory.search`, `inventory.currency`, `inventory.guild`, `inventory.shop` + settings) |
| `itemoverlay` | 物品图标叠加 | Item Icon Overlays | config (features `itemoverlay.itemLevel`, `.collection`, `.utility`, `.recipe`) |
| `mapnotes` | 地图笔记 | Map Notes | companion module (view `mapnotes.search` + settings) |
| `infobar` | 信息栏 | Info Bar | config (feature `infobar.performance` default off) |
| `chat` | 聊天 | Chat | config |
| `quest` | 任务 | Quests | view (`quest.log` quest log table + auto settings subtab) |
| `agenda` | 日程提醒 | Agenda | module (views `agenda.reminders`/`agenda.calendar`: aggregated mail/auction/lockout/vault/concentration/quest reminders with urgency filter, search, sorting, fixed footer count and monthly calendar grid) |
| `agenda.reminders` | 提醒列表 | Reminders | view (type/title/character/due/status columns, urgent-only filter, reminder tooltips, row click opens related module, column config) |
| `agenda.calendar` | 日历 | Calendar | view (Monday-first 42-cell month grid with reminder counts/tooltips, selected-day virtual list, undated-reminder note, month navigation and Today) |
| `about` | 关于 | About | view |
| `suitesettings` | WarbandMate 设置 | Suite Settings | config |

## Forbidden legacy terminology

These old names must not appear in user-visible strings or page names (and old
brand/API tokens must not appear in `addons/` Lua files):

| Do not use | Use instead |
|---|---|
| 界面增强 / 界面精简 | 界面 (category) / individual page names |
| 任务自动化 | 自动交互 or the specific page name |
| 每周活动 | 每周进度 |
| 路标 (as a page name) | 路径点 |
| 角色配置 | 配置方案 |
| 库存助手 / 拾取助手 | 背包与物品 / 拾取 |
| Prompt / Prompts, Clean / Enhance (as page names) | approved page titles above |
| 配置档 | 配置方案 |
| 套件 | 插件组合 / WarbandMate 设置 (context-dependent) |
| 装等 | 物品等级 |
| 团本 | 团队副本 |
| M+ | 史诗钥石 |
| AH | 拍卖行 |
| 考古 / 工程 / 炼金 | 考古学 / 工程学 / 炼金术 |
| Old brands (`TipMate`, `GoldMate`, `HUDMate`, `InventoryMate`, …) | WarbandMate / companion domain names |
| Legacy APIs (`RegisterPlugin`, `CreateFeatureModule`, `RegisterSettingsOptions`, `EmbedSettings`, `DataHub`, `OpenEnhancements`, `TAB_META_BY_ID`) | `DefineModule` + manifest fields |

## Localization and naming rules

### Consistency terminology (enforced)

| Do not use | Use instead |
|---|---|
| 账户 / 账户汇总 | 账号 / 账号汇总 |
| 商人售价 / Vendor price (player sell value) | 出售价格 / Sell price |
| 黑市 (as UI title/option) | 黑市拍卖行 / Black Market Auction House |
| Shared (English for account-wide data) | Account-wide / 账号共享 |
| 特殊收藏分类 (when referring to Collection categories) | 特殊藏品分类 / special collection categories |

- Copy is outcome-driven: describe what the user sees and when, never internal
  architecture terms ("shared item utility evaluation", cache names, hook
  names). Keep option descriptions to one or two plain sentences.
- `scripts/check_v2.py` rejects the forbidden strings above plus legacy terms
  (`账户汇总`, `商人售价`) and enforces shared money formatting and visual state
  helpers. Add new terminology here before using it in UI.

- Built-in host modules write user text with `ns.T("English", "中文")`;
  companions keep `Localization.lua` tables and choose `zhCN` when
  `GetLocale() == "zhCN"` (`zhTW` may also use Chinese).
- Module ids, view ids, feature ids, option keys and control keys are lowercase
  ASCII identifiers. Feature/option ids are usually namespaced with the module
  id (e.g. `tooltip.cursor`, `gearlv.panel`).
- Commands are `/wbm`, `/wbm help`, `/wbm settings [module]`, `/wbm search <text>`,
  `/wbm errors`, `/wbm version`, and `/wbm <module-id>` (no legacy `/fm`, `/mm`
  or other prefixes).
- SavedVariables follow `WarbandMateDB` (host) and
  `WarbandMate_<Domain>DB` (companions).
