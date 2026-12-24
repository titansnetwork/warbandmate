# WarbandMate v2 Developer Contract

This file is the implementation contract for the v2 rewrite in `addons/`.
All code must be Lua 5.1 compatible (Retail WoW) and also parse under Lua 5.4.

## Addon layout

- Host: `addons/WarbandMate/` (Core/, Settings/, UI/, Modules/).
- Companions: `addons/WarbandMate_<Domain>/` with:
  - `WarbandMate_<Domain>.toc` (`## Interface: 120107`, `## Title: WarbandMate · <Name>`,
    `## Title-zhCN`, `## Version: 2.1.0`, `## Dependencies: WarbandMate`,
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
- `SetFeatureEnabled(moduleId, featureId, enabled)` -> live feature toggle bridge used by
  `dungeon.mapControls` and other host features (persists settings through the lifecycle)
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
  `warbandmate`). Command: `/wbm price [itemID | scan <itemID> | clear | status]`.
- Host service `ledger` (v1, `Modules/Ledger.lua`): read-only access to
  `WarbandMateDB.modules.ledger.data` (`version = 1`, bounded `entries` up to
  the configured 500–5000 limit, per-realm `market` statistics).
  `GetEntries(filter)` returns a newest-first deep-copied snapshot filtered by
  `t`/`from`/`to`, `char`, `kinds`, `limit` and `ignoreTransfers`;
  `GetSummary(filter)` returns totals/by-kind/by-character; `GetItemStats(item,
  realm)` returns market stats (`successes`, `failures`, `lastSold`,
  `lastBought`, `sold`, `bought`); `HasData()` reports whether entries exist.
- Host service `vendor` (v1, `Modules/Vendor.lua`): `IsMerchantOpen`,
  `RestockAtMerchant(force)`, `GetRestockList()` snapshot,
  `AddRestockItem(itemID, target)`, `RemoveRestockItem(itemID)`,
  `ClearRestock`, `ExportRestockToAuctionator`.
- Companion service `items` (v1, Inventory): account-wide `Query`, `Find`,
  `GetTotal`, `GetTotalAt`, `GetLocations`, `Count`, `Search`, `ScanExternal`,
  `GetCurrencies`/`GetCurrencySummary`/`GetCurrencyTotal`/`GetCharacterCurrencies`,
  `GetCharacterActivity`/`GetActivities`/`ClearActivity`,
  `GetGuilds`/
  `GetGuildItems(guildKey, opts)`/`GetGuildTabs(guildKey)`/`GetGuildSummary`, and Auctionator shopping-list export via
  `CreateShoppingList`/`ExportShoppingList`. Guild summaries expose `updatedAt`, `tabs` and `tabCount`; `GetGuildItems` accepts `{ minQuality, tab }` filters and returns item counts with optional per-tab totals. `Query` accepts structured filters
  `location`, `minQuality`, `equipLoc`, `minItemLevel`, `maxItemLevel` in
  addition to `search`, `category` and `sort`. Currency aggregate rows expose
  `accountWide` and `isAccountTransferable` (from currency snapshots; nil when
  unknown/old data); `GetCharacterCurrencies(key)` returns the raw per-character
  currency map. `GetCharacterActivity(key)` returns the optional per-character
  mail/auction metadata snapshot (`activity.mail`: `scannedAt/count/unread/
  returned/money/cod/earliestExpiry/entries`, capped at 60 messages with ≤8
  attachments each; `activity.auctions`: `scannedAt/count/totalBid/totalBuyout/
  earliestExpiry/entries`, capped at 120 active owned auctions);
  `GetActivities()` lists characters with activity snapshots and
  `ClearActivity(key)` clears one or all caches.
- Host service `roster` (v1, `CharacterData`): read-only character snapshot
  access and refresh used by Summary, Grids and roster views:
  `GetEntries()`, `GetCharacter(key)`, `GetAccountReputations()`, `Refresh(opts)`.
  Character snapshots additionally record `subZone`, `hearthstone`, `played`
  seconds, `restXP`, rest state/name/bonus, guild name/rank/rank index,
  `equipment` (slot 1–19 → itemID map), character-scope sparse `reputations`
  (only non-account-wide engaged/watched/at-war/bonus factions), shared
  `db.reputationFactions` definitions with `scope = "account"|"character"` and
  `accountWide` compatibility flag exposed via `GetReputationFactions()`, and
  a single shared `db.accountReputations[factionID]` store for account-wide
  standings (`updatedAt`, `sourceCharKey`) exposed via
  `GetAccountReputations()`; legacy per-character account-wide entries migrate
  once under `db.reputationScopeVersion = 2` by keeping the newest snapshot.
  Compact `questLog` (current quest log entries with shared
  `db.questTitles` titles exposed via `GetQuestTitles()`) is stored when the
  guarded APIs are available.
- Host service `professions` (v1, `Professions`): per-character profession
  snapshots keyed by expansion (`GetProfessionDefs()` ordered 14-definition
  list, `GetProfessionName(id)`, `GetProfessionIcon(id)`,
  `GetSkillEntries(profId, version)`, `GetExpansionDefs()`,
  `GetExpansionName(key)`, `GetCurrentExpansionKey()`, plus existing
  concentration/config/tool/recipe accessors); opening a profession window
  scans up to 600 `GetAllRecipeIDs` entries via `GetRecipeInfo` (2 s throttle,
  learned-only `GetRecipeSchematic` output item/reagent lookup capped at 2400
  stored entries per profession/version) into compact `{ recipeID, name,
  learned, itemID, reagents, icon, skillUp, charKey, charName }` entries,
  where `reagents` is a compact `itemID:quantity,...` string (max 8 item slots,
  currency slots skipped); `RegisterRecipeScan` merges per character;
  `GetRecipeUses(itemID)` read-only aggregates learned recipes by output item
  (`profId`, `profession`, `version`, `recipeID`, `name`, `chars[]` with
  `charKey`/`charName`/`charRealm`) and `GetRecipeReagents(recipe)` parses/
  resolves `{ itemID, quantity, name, icon }` lists. `SearchRecipes(text, opts)`
  searches the cached learned recipe catalog across professions/expansions
  (recipe name/ID/profession substring, default limit 60, max 200) and returns
  grouped recipe result rows (`kind = "recipe"`, unique `key`, `profId`,
  `profession`, `version`, `recipeID`, `name`, `icon`, `itemID`, `reagents`,
  `learned`, `chars[]`). `grids.professions`
  consumes `GetProfessionDefs()`/`GetSkillEntries`/`GetProfessionIcon`
  read-only; profession crafting detail pages add recipe name/ID search,
  known-only filtering and a selected-recipe materials card; `tooltip.inventory`
  option `showRecipes` (default false) consumes `GetRecipeUses` for up to three
  recipe attribution lines. Inventory `inventory.search` consumes
  `SearchRecipes` when its default-off `Include recipes` checkbox is enabled
  and the search box is non-empty.
- Host service `achievements` (v1, `Achievements`): sharded current-character
  achievement category snapshot (`GetCategories()`, `GetCharacters()`,
  `GetCharacter(key)`, `ScanCurrentCharacter({ force, immediate })`). Stored
  under `WarbandMateDB.achievements`: shared `categories[catID] = { id, name,
  parent, total, totalPoints }` plus per-character `characters[key] = { name,
  updatedAt, points, accountPoints, categories[catID] = { completed, points } }`.
  Scans `GetCategoryList()`, `GetCategoryInfo`, `GetCategoryNumAchievements`
  and `GetAchievementInfo(catID, index)` (skips guild/statistic entries, reads
  `wasEarnedByMe`), processing ≤25 achievements per timer slice; getters are
  read-only snapshots (`GetCategories`/`GetCharacters`/`GetCharacter` return deep
  copies and do not create the store when absent) and missing snapshots render as `·`.
- Companion service `dungeon` (v1, `WarbandMate_Dungeon`): catalog/navigation
  read APIs plus read-only tracker accessors `GetTracker()`,
  `GetTrackerCharacters()`, `GetTrackerLockouts(showExpired)`,
  `GetTrackerCurrencies()`, `GetTrackerWeekly(showBonusRolls)` and
  `GetTrackerHistory()`. Tracker getters return isolated deep-copied snapshots (the
  current-character `isCurrent` flag is computed on the copy, never written into
  the persisted snapshot; nested lockout/character tables are isolated too). Tracker
  character snapshots include
  `mythicPlus = { capturedAt, weeklyResetAt, keystone, bests, vault }` (owned
  keystone map/level, per-map weekly best level/duration, Great Vault M+
  `activities`/`available`); `grids.mythicplus` consumes
  `GetTrackerCharacters()` read-only.
- Host UI `UI:CreateDataTable(parent, opts)` (business table component,
  `UI/DataTable.lua`): pinned sortable/icon-only header (26 px, equal to 26 px
  footer), light-yellow header labels, dim rounded border + header/footer
  dividers, virtualized body with synchronized horizontal scroll when columns
  exceed the viewport width (table `width` defaults to 948 px, 100% of the standard
  content area), fixed footer summary row (auto count/sum/avg/min/max from
  column attributes; row count uses `共 %d 项`/`%d items`; values/format with
  tooltips), compact toolbar (search, filter popover, refresh, columns config
  popover), column `minWidth`/`maxWidth`/`align` (with table default `align`),
  group headers/toggles, row click/double-click/context hooks, session column
  visibility state (`hiddenColumns` shared table; not persisted across reload) and
  `SetData`/`SetColumns`/`Update`/`Refresh`/`SetColumnVisible`/`SetHorizontalScroll`
  APIs. `UI:CreateMatrixGrid` remains as legacy helper.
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
  id = "inventory",                     -- unique, equals tab id and /wbm command
  api = 1,
  title = "背包与物品", description = "…",
  category = "items",                   -- adventure|character|items|collection|interface|macros|profession|settings
  group = "bags",                       -- optional simplified page group (see TERMINOLOGY.md)
  order = 10,
  keywords = { "背包", "inventory", "items" },
  savedVariable = "WarbandMate_InventoryDB",  -- optional for companions
  owns = { "ContainerFrame" },          -- documented native ownership
  requires = { { id = "items", min = 1, optional = true } },
  views = {                             -- optional; each becomes a subtab (kind "view")
    {
      id = "inventory.search", title = "跨角色搜索", keywords = { … },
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
    { id = "inv", usage = "/wbm inv …", help = "…", run = function(rest) … end },
  },
}
```

- Module with `views`: view subtabs + automatic last `设置` subtab when `hasSettings`.
- Module without `views`: config-only page; settings auto-rendered full width.
- Optional `group` selects a host-defined simplified page group in the dense
  `interface` category: grouped modules share one top tab/page,
  config-only module settings are merged into grouped sections in one settings
  page, and modules with views contribute sub-tabs plus one merged settings
  sub-tab. Page headers never add sibling page tabs/switchers. Module ids,
  `/wbm <id>` commands, settings slices, views/sub-tabs and search deep links
  stay per module; reset on a merged page resets all modules in the group.
  On grouped multi-module settings pages module titles are the only
  classification headers (inner feature `group`/custom headers are suppressed);
  on single-module pages feature `group` remains the flat inner header and
  same-group features render contiguously.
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
- Setting-item markers: set `panel = true` (alias `hasPanel = true`) on a
  feature, option or custom control that owns an independent panel; the
  settings renderer appends a 14 px panel glyph after that setting label.
  `reload = true` / `requiresReload = true` on a feature, option or custom
  control appends a 14 px refresh glyph; a feature-level reload flag also marks
  its option rows, and custom action buttons whose action schedules a reload
  pending key declare `reload = true` (for example the window layout reset
  buttons). Controls with both flags show panel then refresh icons. Generated
  feature/option controls preserve `panel`/`reload` in `module._controls`;
  markers use `UI:CreateIcon` with `crop = false` and structured hover
  tooltips (`Independent Panel / 独立面板`, `Requires UI Reload / 需要重载界面`).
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
  `CreateInlineProgress`, `CreateProgressStat`, `CreateSectionHeader`, `CreateSubHeader`, `CreateBadge`,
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
- Item icon quality borders are a shared mandatory contract: raw item icons use
  `UI:CreateItemIcon` / `UI:CreateIcon` + `icon:SetItemQuality(quality)` /
  `UI:ApplyItemQualityBorder(frame, quality)` driven by `UI.Data.QualityColor`
  (0 gray, 1 white, 2 green, 3 blue, 4 purple, 5 orange, 6 artifact gold, 7
  heirloom cyan; unknown -> common white); recycled rows reapply quality on
  every bind; `CreateItemButton`, `CreateToyButton`, `CreateTransmogButton` and
  `CreateCollectionCard` use the same tokens. Non-item icons (class, race,
  profession, expansion, map, delve, macro, currency, category, settings
  markers) stay neutral.
- 工程一致性规则见 `docs/v2/ENGINEERING_RULES.md`：物品/金钱/术语/投影必须单一真源，服务读接口返回快照或拷贝，overlay 共用一个防抖控制器，迁移统一走 `ns.Migrations:Run`，置灰统一走 `UI.VisualState`；静态检查会拦截 `GetMoneyString` 越界使用、直接 `.SetDesaturated`、`settings.migrations.*` 写入和已禁用术语。
- Native item overlays are shared helpers: `UI.ItemLevel` owns item level
  badges and the native/custom button scan engine (plus
  `ConfigureCollectionOverlay` and `ConfigureUtilityOverlay`), while
  `UI.CollectionStatus` resolves transmog/mount/pet/toy/decor/ensemble state,
  bind type and catalyze readiness for `itemoverlay.collection` badges and
  `tooltip.collections` lines. `UI.ItemUtility` evaluates shared item
  usefulness/reasons (`duplicate`, `needed`, `maybe`, `unusable`) for
  `itemoverlay.utility` (dim only duplicate merchant/auction/Black Market item
  icons, restoring captured texture state on recycle/disable) and tooltip
  collection integration. Item tooltip info renders item level and vendor sell
  price on one compact line and expansion detail resolves localized
  `EXPANSION_NAME<expacID>`.
- Special collection metadata and resolution live in `ns.CollectionExtras`
  (`Core/CollectionExtras.lua`) with compact factual data in
  `Core/CollectionExtrasData.lua`; the seven special groups are rendered in the
  `collection.catalog` and `collection.wishlist` left category rails through
  host UI components and structured tooltips (the separate `collection.special`
  tab no longer exists).
- `UI:AddPageHeader` is host-owned per module page; do not call it inside a view.
- Layout: view content host width 948; 1:1 columns 468/456 with 24px gutter (right x=492).
- All user-facing strings must be localized (built-in: `ns.T(en, zh)`; companion: `ns.L` tables).

## Categories and terms (must follow)

Categories (bottom tab order): `character` 角色, `items` 物品,
`adventure` 探索 (Explore), `collection` 藏品 (Collection), `interface` 界面,
`macros` 宏 (Macros), `profession` 专业, `settings` 设置. `collection` and
`macros` are first-level category tabs with their own page, not second-level
tabs under Explore/Interface.
Invalid/missing categories fall back to the internal `other` 其他 bucket; legacy
keys `gameplay`/`quests`/`explore` resolve to `adventure` and `social` resolves
to `interface`. Manifests may set `hidden = true` to stay registered and
command-compatible without appearing in navigation or search.

Approved page groups:
- `character` / `warband` 战团汇总 / Warband Summary: `overview`, `matrix`, `summary` (views `summary.account`, `summary.activity`), `grids` (views `grids.equipment`, `grids.currencies`, `grids.professions`, `grids.mythicplus`, `grids.reputations`, `grids.quests`), `achievements` (view `achievements.matrix`); overview (`职业分布`) and matrix (`种族分布`) views come first in the group's subtab bar before the summary/grids/achievements views. `characters` (`战团角色`) and `names` (`命名建议`) are ungrouped top-level character tabs, ordered after `warband` and before `leveling` (the old `roster` / `战团名册` group is removed).
- `items` / `bags` 背包与物品 / Bags & Items: `inventory`, `gearlv`, `itemoverlay`
- `items` / `economy` 金币与账本 / Gold & Ledger: `gold`, `ledger`
- `adventure` / `travel` 地图与传送 / Maps & Travel: `teleport`, `mapnotes`, `waypoint`
- `interface` / `tooltip` 提示信息 / Tooltips: `tooltip`
- `interface` / `actionbars` 动作条 / Action Bars: `actionbars`
- `interface` / `units` 单位与姓名板 / Units & Nameplates: `unitframes`, `resourcebars`, `nameplates`, `statspanel`
- `interface` / `maps` 小地图与世界地图 / Minimap & World Map: `minimap`, `worldmap`
- `interface` / `chat` 聊天 / Chat: `chat`
- `interface` / `visuals` 画面与窗口 / Display & Windows: `cameradisplay`, `uielements`, `windowmove`

Ungrouped top-level pages: `leveling` under character; `vendor`, `loot` under
items; `dungeon`, `quest`, `agenda` under adventure; `collection` as its own `collection`
category; `autointeraction`, `infobar` under interface; `macros` as its own
`macros` category; under profession, `professions` (single
view `professions.overview`) plus the 11 top-level profession modules
`blacksmithing`, `engineering`, `alchemy`, `enchanting`, `herbalism`, `mining`,
`leatherworking`, `tailoring`, `jewelcrafting`, `inscription`, `skinning` (each
with view `professions.<profId>`) and companion modules `fishing`, `cooking`,
`archaeology`; `about`, `profiles`, `suitesettings` under settings.

Settings hierarchy and dependencies: generated option rows stay indented under
their owning feature (`parent = "<feature or full control key>"`; an option
sibling reference is normalized to the feature-level parent). Behavioral
option-to-option dependencies use `dependsOn = "<option key>"` (custom controls
may use a full control id) and the renderer disables/dims the dependent entry
when the parent or any `dependsOn` control is off. Custom `controls` use the
full control key as `parent`. Default rules: intrusive visual overrides (Action
Bars, HUDs, world-map pin layers, quest glow, Info Bar) default off for fresh
installs; only passive tracking/scanning features default on. Existing saved
choices are never overwritten by default changes; moved settings migrate once
in `OnEnable`.

Approved page/tab titles (zh / en) and ids:
- `overview` 职业分布 / Class Distribution (group `warband`; view; 4-column × 4-row class cards with all spec icon+count chips; account overview stat list removed)
- `matrix` 种族分布 / Race Distribution (group `warband`; view; race × class heatmap table, clickable cells filtered into the roster; duplicates counted, no completion KPIs)
- `characters` 战团角色 / Warband Characters (ungrouped character top-level page before `names`/`leveling`; view; race + class filters)
- `names` 命名建议 / Name Suggestions (ungrouped character top-level page immediately before `leveling`; view; race + class filters)
- `summary` 战团汇总 / Warband Summary (group `warband`; views `summary.account` and `summary.activity`: account table grouped by realm with group header rows showing `（共 n 项）` and footer-style column aggregates, totals footer, compact search/filter/refresh/columns toolbar whose Filters popover includes the View selector for Account Summary / Experience & Rest / Location & Hearthstone / Guild / Equipment / Bag Usage / Skills / Currencies / Misc & Notes plus realm/faction/class/race/profession/level-range/alt-group/bank-marker/notes and favorites filters; sorting happens through DataTable column headers; plus Activity Overview table of per-character mail count/gold/expiry, auction count/buyout value/expiry and last update time with activity-only filter, search, hover details, and right-click clear cache confirmation; clicking a character row opens the roster)
- `ledger` 收支账本 / Ledger (items › economy; views `ledger.summary`, `ledger.auction`, `ledger.vendors`, `ledger.records` + settings: time range and character filters, income/outgoing/net/count stats and by-kind/by-character summary; auction all/sale/buy/listing/failure/token, vendor all/sale/purchase/repair/flight/training/trading-post, and records all/mail/trade/crafting/quest/loot/mission lists with pinned toolbar refresh)
- `grids` 战团矩阵 / Warband Grids (group `warband`; views `grids.equipment`, `grids.currencies`, `grids.professions`, `grids.mythicplus`, `grids.reputations`, `grids.quests`: full-width data tables with compact search/filter/refresh/columns toolbar and fixed summary footer; `grids.mythicplus` shows keystone, Great Vault slot progress and per-dungeon weekly bests from dungeon tracker snapshots; `grids.reputations` shows faction rows × roster character columns with reaction labels, account-wide/watched filters and per-character tracked-faction footer counts; `grids.quests` shows realms × character rows with Total/Daily/Weekly/Callings/Campaign/Other/Ready quest counts from quest log snapshots)
- `achievements` 成就 / Achievements (group `warband`; view `achievements.matrix`: category rows × roster character columns with `completed/total` progress, points in header/row tooltips, search/filter/refresh/columns toolbar and fixed footer completed sums)
- `gold` 金币 / Gold (view: 余额总览 / Balance) — items › economy
- `inventory` 背包与物品 / Bags & Items (companion; views `inventory.search`, `inventory.currency`, `inventory.guild`, `inventory.shop` + settings) — items › bags
- `itemoverlay` 物品图标叠加 / Item Icon Overlays (config; features `itemoverlay.itemLevel`, `.collection`, `.utility`, `.recipe`) — items › bags
- `collection` 藏品 / Collection (views: 藏品目录/Collection, 心愿单/Wishlist; 3-column icon+name cards)
- `professions` 专业总览 / Professions (single view `professions.overview`: 3-column × 14 compact profession cards + expansion rail; cards open the matching top-level profession page directly)
- `profession`-level modules: `blacksmithing` 锻造 / Blacksmithing, `engineering` 工程学 / Engineering, `alchemy` 炼金术 / Alchemy, `enchanting` 附魔 / Enchanting, `herbalism` 草药学 / Herbalism, `mining` 采矿 / Mining, `leatherworking` 制皮 / Leatherworking, `tailoring` 裁缝 / Tailoring, `jewelcrafting` 珠宝加工 / Jewelcrafting, `inscription` 铭文 / Inscription, `skinning` 剥皮 / Skinning (each single view `professions.<profId>`: left expansion rail + right skill/recipe character lists; clicking a character opens a gathering or crafting detail page with Back navigation)
- `profession` companions: `fishing` 钓鱼 / Fishing (view: 专业/统计 + auto settings); `cooking` 烹饪 / Cooking (view: 总览/配方); `archaeology` 考古学 / Archaeology (view: 总览/进度)
- `leveling` 升级 / Leveling (view: 当前进度/升级记录 character cards + auto settings) — companion
- `profiles` 配置方案 / Profiles (view: 方案/备份/导入导出 + auto settings) — settings
- Each top-level profession module registers `/wbm <profId>` and its short aliases (for example `/wbm bs` / `/wbm mining`) as hidden shortcuts that open that profession page directly; `/wbm professions` opens the overview hub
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
- `vendor` 商人补货 / Vendor Restock (view: 补货清单 + auto settings)
- `autointeraction` 自动交互 / Auto Interaction (config)
- `infobar` 信息栏 / Info Bar (config; feature `infobar.performance` default off)
- `chat` 聊天 / Chat (config)
- `quest` 任务 / Quests (views: `quest.log` Quest Log with character-grouped quest rows, filters/search/sorting/columns + auto settings subtab for quest automation features)
- `teleport` 传送 / Teleport (view: 传送; static catalog with tri-state availability and live event refresh) — companion
- `waypoint` 路径点 / Waypoints (view: 路径点 list + auto settings) — companion
- `mapnotes` 地图笔记 / Map Notes (view `mapnotes.search` + settings: category/minimap/conditional filters; companion) — adventure › travel
- `dungeon` 地下城与团队副本 / Dungeons & Raids (companion; views `dungeon.catalog`, `dungeon.route`, `dungeon.navigation`, `dungeon.progress`, `dungeon.delves`, plus hidden legacy `dungeon.loot`; settings for map controls/world map/tracker/delve helper)
- `agenda` 日程提醒 / Agenda (views `agenda.reminders` and `agenda.calendar`: mail/auction expiry, active lockouts, Great Vault availability, ready quests and concentration-full reminders with urgency/search filters, sortable data table and fixed footer count; plus a Monday-first monthly calendar grid with day reminder counts/tooltips, selected-day virtual list, undated reminder note, month navigation and Today button)
- `about` 关于 / About (view)
- `suitesettings` WarbandMate 设置 / Suite Settings (config)

Old names forbidden in user-visible text: 界面增强, 界面精简, 任务自动化, 每周活动,
路标 (as page name; 路径点 is page), 角色配置 (use 配置方案), 库存助手, 拾取助手,
Prompt/Prompts, Clean/Enhance (as page names), 配置档, 套件, 装等 (use 物品等级),
团本 (use 团队副本), M+ (use 史诗钥石), AH (use 拍卖行), 考古/工程/炼金
(use 考古学/工程学/炼金术). Official Chinese loot terminology is 战利品 (dungeon
detail loot tab/list); official Chinese boss terminology is 首领 (do not display
“Boss” in Chinese UI text).
