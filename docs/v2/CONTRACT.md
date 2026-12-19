# WarbandMate v2 Developer Contract

This file is the implementation contract for the v2 rewrite in `addons/`.
All code must be Lua 5.1 compatible (Retail WoW) and also parse under Lua 5.4.

## Addon layout

- Host: `addons/WarbandMate/` (Core/, Settings/, UI/, Modules/).
- Companions: `addons/WarbandMate_<Domain>/` with:
  - `WarbandMate_<Domain>.toc` (`## Interface: 120107`, `## Title: WarbandMate · <Name>`,
    `## Title-zhCN`, `## Version: 2.0.0`, `## Dependencies: WarbandMate`,
    `## Category`, `## Category-zhCN`, `## SavedVariables: WarbandMate_<Domain>DB`)
  - `Localization.lua`, runtime/services files, `Views.lua`, `Manifest.lua`.
- The host TOC lists all built-in module files. Companion TOC files must list their own files.
- No legacy APIs/names: no `RegisterPlugin`, `CreateFeatureModule`, `RegisterSettingsOptions`,
  `EmbedSettings`, `DataHub`, `TAB_META_BY_ID`, `OpenEnhancements`, old brands (`TipMate`, `HUDMate`, …).

## Host API (`WarbandMateAPI`, v1)

- `DefineModule(manifest) -> ok, err`
- `RegisterService(name, version, serviceTable)` / `GetService(name)`
- `RegisterCommand(name, { usage, help, aliases, run })` (extra commands; module id command is auto-registered)
- `RegisterEvent(event, callback)` / `UnregisterEvent(token)`
- `Print(message)`, `Debug(message)`, `LogError(moduleID, message)`, `CopyText(text)`
- `GetUI()` -> host UI component library
- `GetGameInfo()` / `GetGameConstants()` -> persisted client/build/expansion/max-level snapshot
  (`clientVersion`, `interfaceVersion`, `project`, `expansionLevel`, `maxLevel`, `updatedAt`, ...)
- `GetMaxPlayerLevel()` -> current account-active max level (official APIs, guarded fallback)
- `IsMaxLevel(level)` -> whether `level` (or player level when omitted) is at the current cap
- `GetCharacterSummary()` -> persisted `{ totalCharacters, maxLevel, maxLevelCount, highestLevel,
  currentLevel, currentAtMaxLevel, updatedAt }`
- Service `game` (v1): `GetInfo`, `GetConstants`, `GetMaxLevel`, `IsMaxLevel`,
  `GetCharacterSummary`, `Refresh`
- Service `prices` (v1, host `Core/Prices.lua`): cached market prices in
  `WarbandMateDB.prices` (`schemaVersion = 1`, `items` capped at 5000, 6 h TTL,
  30 s miss cache), `Get(itemID, link, options)`, `GetPrice`, `Refresh`,
  `SetManual`, `Clear`, `GetDiagnostics`, `RegisterProvider`/`UnregisterProvider`,
  built-in optional Auctionator API v1 provider (`auctionator`), and user-triggered
  single-item `C_AuctionHouse` scan (`ScanItem`/`OnSearchResults`, source
  `warbandmate`). Command: `/wm price [itemID | scan <itemID> | clear | status]`.
- Companion service `items` (v1, Inventory): account-wide `Query`, `Find`,
  `GetTotal`, `GetTotalAt`, `GetLocations`, `Count`, `Search`, `ScanExternal`,
  `GetCurrencies`/`GetCurrencySummary`/`GetCurrencyTotal`, `GetGuilds`/
  `GetGuildItems`/`GetGuildSummary`, and Auctionator shopping-list export via
  `CreateShoppingList`/`ExportShoppingList`.
- Global storage: `WarbandMateDB.global.game` and `WarbandMateDB.global.characterSummary`,
  refreshed on login, world enter, level-up, zone change and expansion/max-level update events.
- `OpenTab(id)`, `OpenSettings(moduleId)`, `OpenSetting(controlID)`, `RequestRefresh()`
- `GetModule(id)`, `GetModules()`
- `GetCurrentCharacterKey()`, `GetCharacterKey(name, realm)`, `GetCurrentCharacter()`, `GetCharacters()`
- Host core also exposes `ns.T(en, zh)`, `ns.SafeCall`, `ns.ErrorLog`, `ns.db`.
- For built-in modules in `addons/WarbandMate/Modules/*.lua`: read locale with `ns.T(en, zh)`.
- Companion addons have their own `local addonName, ns = ...`; define locale tables in
  `Localization.lua` selecting zhCN via `GetLocale() == "zhCN"`. They call `WarbandMateAPI:DefineModule(manifest)`.

## Manifest

```lua
{
  id = "inventory",                     -- unique, equals tab id and /wm command
  api = 1,
  title = "背包与物品", description = "…",
  category = "interface",               -- character|profession|interface|gameplay|social|quests|settings
  group = "gear",                       -- optional simplified page group (see TERMINOLOGY.md)
  order = 10,
  keywords = { "背包", "inventory", "items" },
  savedVariable = "WarbandMate_InventoryDB",  -- optional for companions
  owns = { "ContainerFrame" },          -- documented native ownership
  requires = { { id = "items", min = 1, optional = true } },
  views = {                             -- optional; each becomes a subtab (kind "view")
    {
      id = "inventory.search", title = "物品搜索", keywords = { … },
      create = function(panel, ctx) … end,
      refresh = function(panel, ctx) … end, -- optional
    },
  },
  hasSettings = true,                   -- optional; auto true when features/controls exist or no views
  features = {
    {
      id = "tooltip.cursor",
      name = "鼠标位置提示信息", description = "…", default = false, order = 10,
      keywords = { … },
      options = {
        { key = "anchor", type = "select", default = "corner", name = "锚点位置", description = "…",
          choices = { { value = "corner", label = "鼠标角落" }, { value = "cursor", label = "光标中心" } } },
        { key = "noCombat", type = "boolean", default = true, name = "战斗中保持角落", description = "…" },
      },
      requires = { { id = "items", min = 1, optional = true } },
      activate = function(ctx) … end,     -- optional; install events/hooks with ctx
      deactivate = function(ctx) … end,   -- optional; fully undo; ctx cleanup also runs
      applyOption = function(ctx, key, value) … end,
    },
  },
  controls = {                          -- optional custom settings (rendered after features)
    { type = "header", name = "窗口" },
    { type = "boolean", key = "suite.showOnMinimap", name = "…", description = "…", default = true,
      get = function(module) … end, set = function(module, value) … end },
    { type = "slider", key = "…", min = 0.5, max = 1.5, step = 0.05, name = "…", description = "…",
      formatter = function(v) return string.format("%.0f%%", v * 100) end },
    { type = "select", key = "…", name = "…", description = "…",
      choices = { { value = "a", label = "…" } } },
    { type = "input", key = "…", name = "…", description = "…" },
    { type = "button", key = "…", name = "…", description = "…", label = "立即执行", onClick = function(module) … end },
    { type = "info", name = "…" },
  },
  commands = {
    { id = "inventory", aliases = { "inv" }, help = "打开背包与物品页面。" },
    { id = "inv", usage = "/wm inv …", help = "…", run = function(rest) … end },
  },
}
```

- Module with `views`: view subtabs + automatic last `设置` subtab when `hasSettings`.
- Module without `views`: config-only page; settings auto-rendered full width.
- Optional `group` selects a host-defined simplified page group in dense
  categories (`interface`, `gameplay`): grouped modules share one top tab/page,
  config-only module settings are merged into grouped sections in one settings
  page, and modules with views contribute sub-tabs plus one merged settings
  sub-tab. Page headers never add sibling page tabs/switchers. Module ids,
  `/wm <id>` commands, settings slices, views/sub-tabs and search deep links
  stay per module; reset on a merged page resets all modules in the group.
  Feature `group` remains the inner settings section header.
- Custom control default storage: `module.settings.values[key]`.
- Feature state storage: `module.settings.enabled[feature.id]`; option storage:
  `module.settings.options[feature.id][option.key]`.
- Reload-required settings: set `reload = true` on a feature, option or custom
  control. Host `ns.Reload` snapshots watched values at `PLAYER_LOGIN` and
  compares current values across settings changes; the main window top-right
  reload icon is disabled when values match the loaded baseline, enables when
  any watched value differs (or a manual `ns.Reload:MarkPending(key, name)`
  action is pending), and opens a confirmation dialog before invoking
  `C_UI.Reload()` / `ReloadUI()`. Reverting a setting clears pending; idempotent
  one-shot actions use manual pending keys. Settings pages mirror the pending
  state with a header-right `重载界面` button; `恢复默认` appears only when the
  page differs from defaults. The main settings page's reset button restores all
  module/suite default settings items through `Storage:IsModuleDefault` /
  `HasAnyNonDefaultSettings` and `Settings:ResetAllToDefaults`.
- A module with savedVariable gets `module.db = _G[savedVariable]` with `settings` and `data` tables.
  Built-in host modules share `ns.db` (`WarbandMateDB`) and their slice is in `module.slice`
  (`WarbandMateDB.modules[id]`); `module.settings` is `module.slice.settings`. For persistent data
  use `module.db` fields (e.g. `module.db.characters`) or `ctx.db`.

## Feature lifecycle context (`ctx`)

- `ctx:RegisterEvent(event, function(event, ...) end)` – auto unregistered on deactivate.
- `ctx:NewTimer(delay, callback)`, `ctx:NewTicker(interval, callback)`
- `ctx:HookGlobal("GameTooltip_SetDefaultAnchor", function(...) end)`
- `ctx:HookScript(frame, "OnShow", function(...) end)`
- `ctx:AddCleanup(fn)` / return function from `activate` as cleanup.
- `ctx:GetOption(key)`, `ctx:GetModule()`, `ctx.db`, `ctx.settings`, `ctx.module`
- `ctx:Print(msg)`, `ctx:LogError(msg)`, `ctx:Copy(text)`
- `ctx:IsCombat()`, `ctx:DeferOutOfCombat(fn)`
- Only register events/hooks when a feature is enabled; deactivate must restore CVars/frames.
- Native Blizzard frames: read-only hooks; never write custom fields on Blizzard-created frames.
  Use weak-key tables inside the module for per-frame state (e.g. `setmetatable({}, { __mode = "k" })`).

## UI component library (`WarbandMateAPI:GetUI()` / `ns.UI`)

The full standard component catalog and signatures are in
[`docs/v2/COMPONENTS.md`](COMPONENTS.md). Summary:

- All factories use opts tables: `UI:CreateX(parent, opts)`.
- Standard widgets: `CreatePanel`, `CreateLabel`, `CreateHeading`, `CreateButton`,
  `CreateIconButton`, `CreateCheckbox`, `CreateInput`, `CreateSearchBox`,
  `CreateTextArea`, `CreateSlider`, `CreateDropdown`, `CreateTabs`, `CreateToolbar`,
  `CreateList`, `CreateTable`, `CreateCard`, `CreateProgressBar`,
  `CreateProgressStat`, `CreateSectionHeader`, `CreateSubHeader`, `CreateBadge`,
  `CreateColorCell`, `CreateIconTile`, `CreateIconGrid`, `CreateEmptyState`, `ShowConfirmDialog`,
  `ShowViewerWindow`, `ShowCopyDialog`, `AttachTooltip`,
  `RegisterVersionBackground`/`ApplyVersionBackground`, `MeasureText`.
  Small controls are self-drawn simplified components using `UI.Style` tokens;
  native templates are only used for large window shells. Use `UI.Style` tokens
  through components; no raw `CreateFrame`/`CreateFontString` in modules or
  companion views.
- Structured `AttachTooltip` specs support title/status/fields/cost/badges/
  preview/footer with optional max-height scrolling; strings remain supported.
- Native preview specs (`native = { kind, id, ... }` or direct
  `kind` + `id`/`itemID`/`spellID`/etc.) display Blizzard `GameTooltip` content
  through guarded setters (`SetItemByID`, `SetToyByItemID`, `SetMountBySpellID`,
  `SetSpellByID`, `SetCompanionPet`, `SetRecipeResultItem`, `SetHyperlink` with
  native text fallback) and owner-aware hide-on-leave for item, toy, mount, pet,
  spell, transmog and recipe previews in standard business buttons/rows.
- Inputs/text areas support `acceptLinks`, `SetTextSilent` and disabled focus
  clearing; scroll frames/lists/grids accept `status` tables for normalized
  scroll/selection persistence; inputs/dropdowns/window share the library
  focus/popup manager (`SetFocus/ClearFocus/SetActivePopup/CloseActivePopup`).
- Business components (`UI/Business.lua`): `CreateCharacterRow`,
  `CreateCollectionRow` (`CreateItemRow`, `CreateSpellRow`, `CreateToyRow`,
  `CreateMountRow`, `CreatePetRow`, `CreateTransmogRow`), `CreateItemButton`,
  `CreateSpellButton`, `CreateToyButton`, `CreateMountButton`, `CreatePetButton`,
  `CreateTransmogButton`, `CreateMoneyFrame`, `CreateProfessionRow`,
  `CreateRecipeRow`, `CreateLevelingBar`, `CreateGearPreviewPanel`; data/formatting via `UI.Data` (`Item`, `Spell`, `Toy`,
  `Mount`, `Pet`, `Transmog`, `ClassInfo`, `QualityColor`, `Recipe`, `Currency`)
  and `UI:FormatMoney`, `UI:FormatNumber`, `UI:FormatDuration`,
  `UI:FormatPercent`, `UI:FormatDateTime`.
- `UI:AddPageHeader` is host-owned per module page; do not call it inside a view.
- Layout: view content host width 948; 1:1 columns 468/456 with 24px gutter (right x=492).
- All user-facing strings must be localized (built-in: `ns.T(en, zh)`; companion: `ns.L` tables).

## Categories and terms (must follow)

Categories: `character` 角色, `profession` 专业, `interface` 界面, `gameplay` 游戏,
`social` 社交, `quests` 任务, `settings` 设置.

Approved page/tab titles (zh / en) and ids:
- `overview` 战团总览 / Warband Overview (view; two-column stats/class summary + quick panel/component toggles)
- `matrix` 职业矩阵 / Class Matrix (view; scrollable race × class grid with colored count cells)
- `characters` 战团角色 / Warband Characters (view)
- `names` 命名建议 / Name Suggestions (view)
- `weekly` 每周进度 / Weekly Progress (view)
- `gold` 金币 / Gold (view)
- `leveling` 升级 / Leveling (view: 升级规划/升级履历 + auto settings) — companion
- `profiles` 配置方案 / Profiles (view: 方案/备份/数据同步 + auto settings)
- `fishing` 钓鱼 / Fishing (view: 专业/统计 + auto settings) — companion
- `cooking` 烹饪 / Cooking (view: 总览/配方) — companion
- `archaeology` 考古学 / Archaeology (view: 总览/进度) — companion
- `blacksmithing` 锻造 / Blacksmithing; `engineering` 工程学 / Engineering;
  `alchemy` 炼金术 / Alchemy; `enchanting` 附魔 / Enchanting;
  `herbalism` 草药学 / Herbalism; `mining` 采矿 / Mining;
  `leatherworking` 制皮 / Leatherworking; `tailoring` 裁缝 / Tailoring;
  `jewelcrafting` 珠宝加工 / Jewelcrafting; `inscription` 铭文 / Inscription;
  `skinning` 剥皮 / Skinning — host generic profession pages (view: 熟练度/配方/记录 via workspace)
- `tooltip` 提示信息 / Tooltips (config)
- `actionbars` 动作条 / Action Bars (config)
- `unitframes` 单位框架 / Unit Frames (config)
- `resourcebars` 资源条 / Resource Bars (config)
- `nameplates` 姓名板 / Nameplates (config)
- `minimap` 小地图 / Minimap (config)
- `worldmap` 世界地图 / World Map (config)
- `gearlv` 装备与物品等级 / Gear & Item Level (config)
- `statspanel` 属性面板 / Stats Panel (config)
- `cameradisplay` 镜头与画面 / Camera & Display (config)
- `uielements` 界面元素 / UI Elements (config)
- `windowmove` 窗口移动 / Window Movement (config)
- `loot` 拾取 / Loot (view: 最近拾取 + auto settings)
- `vendor` 商人 / Vendor (view: 商人/灰色物品/补货清单 + auto settings)
- `autointeraction` 自动交互 / Auto Interaction (config)
- `teleport` 传送 / Teleport (view: 传送) — companion
- `waypoint` 路径点 / Waypoints (view: 路点/当前导航 + auto settings) — companion
- `chat` 聊天与社交 / Chat & Social (config)
- `quest` 任务 / Quests (config)
- `about` 关于 / About (view)
- `suitesettings` WarbandMate 设置 / Suite Settings (config)

Old names forbidden in user-visible text: 界面增强, 界面精简, 任务自动化, 每周活动,
战利品 (as page name; 拾取 is page), 路标 (as page name; 路径点 is page),
角色配置 (use 配置方案), 库存助手, 拾取助手, Prompt/Prompts, Clean/Enhance
(as page names), 配置档, 套件, 装等 (use 物品等级), 团本 (use 团队副本), M+ (use 史诗钥石),
AH (use 拍卖行), 考古/工程/炼金 (use 考古学/工程学/炼金术).
