# WarbandMate v2 Terminology

Use these terms consistently in code, manifest fields, comments, changelogs and
user-visible text.

## Structure terms

| Concept | Term (en / zh) | Meaning |
|---|---|---|
| Navigation group | category / 分类 | One of the categories below; drives bottom category strip and manifest `category`. |
| Page group | group / 页面分组 | Optional manifest `group` key merging related module pages under one simplified top tab; grouped config-only settings render as grouped sections in one page, and page headers never add sibling tabs. |
| Module page | page / module / 页面、模块 | A `DefineModule` manifest entry with an id used by `/wm <id>`. |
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

| Key | English | 中文 | Priority |
|---|---|---|---|
| `character` | Character | 角色 | 1 |
| `profession` | Professions | 专业 | 2 |
| `interface` | Interface | 界面 | 3 |
| `gameplay` | Gameplay | 游戏 | 4 |
| `social` | Social | 社交 | 5 |
| `quests` | Quests | 任务 | 6 |
| `settings` | Settings | 设置 | 7 |

The runtime maps an invalid or missing category to the internal `other` 其他
fallback; manifest authors must use the keys above.

## Page groups

The bottom categories stay broad and official-aligned. Dense `interface` and
`gameplay` categories merge similar small modules under simplified official
group tabs so there are not a dozen tiny pages:

- each group is one top tab/page; page headers never add sibling tabs or
  switchers after the title;
- config-only grouped modules merge their settings into one scroll, grouped by
  module title and their feature `group` section headers;
- grouped modules with views expose all their views as the page's sub-tabs
  plus one merged `设置` sub-tab;
- module ids, `/wm <id>` commands, settings storage, views/sub-tabs and search
  deep links stay per module (search paths use `分类 › 分组 › 模块`).

| Category | Key | 中文 | English | Modules |
|---|---|---|---|---|
| `interface` | `tooltip` | 提示信息 | Tooltips | `tooltip` |
| `interface` | `actionbars` | 动作条 | Action Bars | `actionbars` |
| `interface` | `units` | 单位与姓名板 | Units & Nameplates | `unitframes`, `resourcebars`, `nameplates`, `statspanel` |
| `interface` | `gear` | 背包与物品 | Bags & Items | `inventory`, `gearlv` |
| `interface` | `maps` | 地图 | Maps | `minimap`, `worldmap` |
| `interface` | `visuals` | 画面与界面 | Display & Interface | `cameradisplay`, `uielements`, `windowmove` |
| `gameplay` | `lootvendor` | 拾取与商人 | Loot & Vendors | `loot`, `vendor` |
| `gameplay` | `autointeraction` | 自动交互 | Auto Interaction | `autointeraction` |
| `gameplay` | `navigation` | 导航 | Navigation | `teleport`, `waypoint` |

## Approved page titles and ids

| id | 中文 | English | Kind |
|---|---|---|---|
| `overview` | 战团总览 | Warband Overview | view |
| `matrix` | 职业矩阵 | Class Matrix | view |
| `characters` | 战团角色 | Warband Characters | view |
| `names` | 命名建议 | Name Suggestions | view |
| `weekly` | 每周进度 | Weekly Progress | view |
| `gold` | 金币 | Gold | view |
| `collection` | 收藏图鉴 | Collection | view |
| `leveling` | 升级 | Leveling | companion view |
| `profiles` | 配置方案 | Profiles | view |
| `fishing` | 钓鱼 | Fishing | companion view |
| `cooking` | 烹饪 | Cooking | companion view |
| `archaeology` | 考古学 | Archaeology | companion view |
| `blacksmithing` | 锻造 | Blacksmithing | host profession |
| `engineering` | 工程学 | Engineering | host profession |
| `alchemy` | 炼金术 | Alchemy | host profession |
| `enchanting` | 附魔 | Enchanting | host profession |
| `herbalism` | 草药学 | Herbalism | host profession |
| `mining` | 采矿 | Mining | host profession |
| `leatherworking` | 制皮 | Leatherworking | host profession |
| `tailoring` | 裁缝 | Tailoring | host profession |
| `jewelcrafting` | 珠宝加工 | Jewelcrafting | host profession |
| `inscription` | 铭文 | Inscription | host profession |
| `skinning` | 剥皮 | Skinning | host profession |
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
| `vendor` | 商人 | Vendor | view |
| `autointeraction` | 自动交互 | Auto Interaction | config |
| `teleport` | 传送 | Teleport | companion view |
| `waypoint` | 路径点 | Waypoints | companion view |
| `chat` | 聊天与社交 | Chat & Social | config |
| `quest` | 任务 | Quests | config |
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
| 战利品 (as a page name) | 拾取 |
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

- Built-in host modules write user text with `ns.T("English", "中文")`;
  companions keep `Localization.lua` tables and choose `zhCN` when
  `GetLocale() == "zhCN"` (`zhTW` may also use Chinese).
- Module ids, view ids, feature ids, option keys and control keys are lowercase
  ASCII identifiers. Feature/option ids are usually namespaced with the module
  id (e.g. `tooltip.cursor`, `gearlv.panel`).
- Commands are `/wm`, `/wm help`, `/wm settings [module]`, `/wm search <text>`,
  `/wm errors`, `/wm version`, and `/wm <module-id>` (no legacy `/fm`, `/mm`
  or other prefixes).
- SavedVariables follow `WarbandMateDB` (host) and
  `WarbandMate_<Domain>DB` (companions).
