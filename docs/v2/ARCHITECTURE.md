# WarbandMate v2 Architecture

This is a concise map of the v2 implementation. `docs/v2/CONTRACT.md` remains
the authoritative API/manifest contract; this document explains how the pieces
fit together.

## Repository and add-on layout

```text
addons/
├── WarbandMate/                 host (required by companions)
│   ├── WarbandMate.toc
│   ├── Core/                    Init, Runtime, Storage, ErrorLog, GameInfo, Prices
│   ├── Settings/                Renderer (embedded settings UI)
│   ├── UI/                      Style, Components, Window
│   └── Modules/                 built-in pages (loaded in TOC order)
└── WarbandMate_<Domain>/        8 companions (Inventory, Fishing, Cooking,
    ├── WarbandMate_<Domain>.toc    Archaeology, Leveling, Macros, Teleport,
    ├── Localization.lua            Waypoint)
    ├── ... runtime/services ...
    ├── Views.lua
    └── Manifest.lua
```

Every Lua file is loaded by WoW with `local addonName, ns = ...`. The host
modules share the host namespace `ns`; each companion gets its own namespace
table. Legacy 1.x code is archived under `legacy/` (gitignored) and is never
part of a v2 build.

## Host core

### Initialization (`Core/Init.lua`)

- Sets `ns.name`, `ns.version` (TOC `## Version`, default `2.0.0`), detects
  `zhCN`/`zhTW` and defines `ns.T(en, zh)`.
- Provides `ns.SafeCall`, stack capture, print/debug helpers, error logging and
  the character-key helpers (`GetCharacterKey`, `GetCurrentCharacterKey`).
- Exposes the global plugin API `WarbandMateAPI` (`apiVersion = 1`).
- Creates the single event frame `WarbandMateEventFrame`:
  - `ADDON_LOADED` for the host: `Storage:Init()` then `Registry:Finalize()`.
  - `PLAYER_LOGIN`: `Lifecycle:EnableAll()`.
  - `PLAYER_LOGOUT`: `Lifecycle:DisableAll()`.
  - `ADDON_ACTION_BLOCKED` / `ADDON_ACTION_FORBIDDEN`: logs blocked actions
    involving WarbandMate when they concern the host.
  - Dispatches every event through `Runtime:DispatchEvent`.
- Registers the `/wm` (and `/warbandmate`) slash command.

### Runtime (`Core/Runtime.lua`)

- **Services**: `RegisterService(name, version, table)` / `GetService(name)`;
  `module.requires` and `feature.requires` entries are checked against this
  registry (`optional = false` is a hard dependency).
- **Events**: `Runtime:RegisterEvent(event, callback, owner)` registers on the
  host event frame once and appends handlers; `UnregisterEvent(token)` and
  `DispatchEvent(event, ...)` call handlers via `SafeCall`. Event names are
  validated with `C_EventUtils.IsEventValid` when available.
- **Commands**: `Runtime:RegisterCommand(name, spec)` stores slash commands;
  module manifests automatically register `/wm <module-id>` plus extra
  `commands` entries. `HandleSlash` resolves aliases and calls handlers safely.
- **Registry**: stores modules in definition order, normalizes defaults,
  resolves optional manifest `group` keys to simplified page groups
  (`GetCategoryGroups` / `GetCategoryGroup` / `GetModuleGroup`; sparse
  categories fall back to one group per module), rejects duplicate
  module/feature ids, computes `configOnly` / `hasSettings`, builds per-module
  control lists from custom `controls` and generated `feature`/`option`
  controls, prepares settings storage (`Prepare`) and builds a searchable
  index (`Search`, with grouped page paths such as `界面 › 地图` and control
  paths `界面 › 地图 › 小地图 › 设置项`).
- **Lifecycle**: creates per-feature contexts (`CreateContext`) and enables /
  disables modules and features. `ctx` provides event registration, timers,
  `HookGlobal`, `HookScript`, cleanup callbacks, option access, DB/settings,
  print/log/copy and combat deferral. `SetFeatureOption` calls `applyOption`
  when present, otherwise restarts the feature; `SetFeatureEnabled` persists
  state and applies it when the module is enabled.
- **Help/commands**: toggle/show/hide/settings/search/errors/version/help/debug.

### Storage and errors (`Core/Storage.lua`, `Core/ErrorLog.lua`, `Core/GameInfo.lua`)

- `WarbandMateDB` schema version 1 with defaults for suite settings, module
  slices, characters, weekly data, professions, profiles (saved/backups),
  market prices (`prices`) and errors. `WarbandMateDB.global.game` caches persisted client/build/expansion/
  max-level constants and `WarbandMateDB.global.characterSummary` caches
  roster totals and max-level character counts for host modules and companions.
- `GameInfo` reads official APIs (`GetBuildInfo`, `WOW_PROJECT_ID`,
  `GetExpansionLevel`, `GetMaximumExpansionLevel`, `GetMaxLevelForPlayerExpansion`,
  `GetMaxPlayerLevel`, `GetMaxLevelForLatestExpansion`,
  `GetMaxLevelForExpansionLevel`, `MAX_PLAYER_LEVEL`) with guarded fallbacks,
  refreshes on `PLAYER_MAX_LEVEL_UPDATE` / `UPDATE_EXPANSION_LEVEL` /
  `MAX_EXPANSION_LEVEL_UPDATED` / world / level-up events, and exposes
  `WarbandMateAPI:GetGameInfo()`, `GetMaxPlayerLevel()`, `IsMaxLevel()`,
  `GetCharacterSummary()` plus the versioned `game` service.
- Host modules use `module.db = WarbandMateDB` and their settings/data slice in
  `WarbandMateDB.modules[module.id]` (`module.slice` / `module.settings`).
- A module with `savedVariable` (companions) gets its own global SavedVariables
  table with `settings` and `data`; `Storage:EnsureModuleDB` initializes it.
- `InitDefaults` seeds feature enabled flags, option defaults and custom control
  values. `ResetModuleSettings` restores storage defaults; `IsModuleDefault` /
  `HasNonDefaultModuleSettings` / `HasAnyNonDefaultSettings` compare effective
  values (including custom `get` controls) against defaults;
  `Settings:ResetModuleToDefaults` / `ResetAllToDefaults` reapply custom setters,
  feature lifecycle and notifications. `ExportModuleSettings` /
  `ImportModuleSettings` round-trip settings. `OnSettingsChanged` / `OnEnable` /
  `OnDisable` hooks are optional module callbacks.
- `ErrorLog` stores up to 50 entries in `WarbandMateDB.errors` (label, message,
  stack, timestamp, version, zone). Entries logged before storage init are
  buffered as pending and flushed on `Storage:Init`.

## UI and settings

- `UI/` is the **host-owned internal GUI library**: all host modules, the
  settings renderer and companion views compose UI through `ns.UI` /
  `WarbandMateAPI:GetUI()`. The library owns tokens, frames, simplified
  self-drawn controls (no native templates for small controls; native templates
  only for large window shells), layout/measurement helpers, focus/popup
  coordination, reusable `status` tables, structured tooltips and cleanup
  conventions. Callers own data, localization and callbacks.
- `UI/Style.lua` defines the single-style dark tokens (colors, fonts, spacing,
  sizes, tile states, motion, optional version background registry).
- `UI/Components.lua` provides the shared native-widget helpers: self-drawn
  labels, headers, panels, buttons, checkboxes, inputs, search boxes, text
  areas, sliders, dropdowns, tabs, lists, tables, cards, progress bars/stats,
  section/sub headers, icon tiles/grids, version backgrounds, empty states,
  tooltips (structured specs with viewport scroll/owner hide), viewer/copy
  dialogs, focus/popup management, text measurement and cursor-link helpers.
- `UI/Business.lua` and `UI/Data.lua` provide business composites (including
  the host-owned `CreateLevelingBar` floating XP panel) and data resolvers.
- `UI/Window.lua` owns the single `WarbandMateFrame` window:
  - bottom category strip (from `ns.CATEGORY_ORDER`),
  - top group tab strip for the active category: 6 simplified `interface`
    groups (提示信息/动作条/单位与姓名板/背包与物品/地图/画面与界面) and 3
    `gameplay` groups (拾取与商人/自动交互/导航); sparse categories keep one
    tab per module, with no page-header sibling tabs/switchers,
  - fixed-height content viewport; grouped tabs share one page: config-only
    settings are merged into one scroll with module/feature section headers
    (`Settings:RenderModules`), while grouped views share the normal sub-tab
    bar with one merged `设置` sub-tab. Page headers hold title, description
    and right-side reset/reload actions only; grouped reset resets every
    module in the group.
- `BuildModulePanel` creates:
  - one sub-tab per manifest `view` (`kind = "view"`, calls `view.create`
    with a view context), and
  - an automatic `设置` sub-tab when `hasSettings` is true, rendered inline by
    `Settings/Renderer.lua`; config-only modules have just this single page.
- `UI:OpenTab(id)`, `UI:OpenSettings(moduleId)`, `UI:OpenSetting(controlId)`,
  `UI:OpenSearch(query)` and `UI:RequestRefresh()` are the public navigation
  entry points (mirrored on `WarbandMateAPI`). Search results include pages
  and settings controls; selecting a control opens its module settings and
  highlights the control.
- Error-log viewing uses the shared viewer window (`UI:ShowViewerWindow`).
- Settings are never registered as ESC categories; all configuration lives in
  the module pages.
- View state persistence: `Settings/Renderer.lua` and `CreateList`/`CreateIconGrid`
  accept `status` tables for normalized scroll/selection restoration; the main
  window stores its position in `WandbandMateDB.settings.windowPosition`.
- Profiles exposes `ns.ProfileOps` and `ns.ProfileHooks` (saved/applied/copied/
  deleted/backup/imported/reset events); data-sync exports use the versioned
  `WARBANDMATE_PROFILES_V2` header with checksum while importing V1 or V2 text.

### Performance diagnostics (`Core/Diagnostics.lua`)

- Registers the versioned `diagnostics` service (v1) and runs always-on,
  low-overhead threshold checks hooked into the host event frame `OnUpdate`,
  `Runtime:DispatchEvent`, feature timer/ticker contexts, `CreateList:SetData`
  and the collection builder/query/snapshot paths.
- Breaches are rate-limited (default 60 s per metric/key, max 30 logs per
  session, suppressed counts reported on the next log) and written to a
  separate `WandbandMateDB.perfLog` ring (50 entries) with `perf:<metric>`
  labels (`frame`, `event`, `timer`, `list`, `collection.slice`,
  `collection.build`, `collection.query`, `snapshot`, `memory`), so real
  errors in `WandbandMateDB.errors` are not evicted. `tools\Get-WarbandMateLog.ps1`
  merges both tables; `/wm perf log` and `/wm perf clear` manage the perf log.
- Thresholds live in `ns.Diagnostics.thresholds` (frame 100 ms with a 10 s
  grace period after login/entering world; mid-size frame hitches below
  500 ms are logged only when an addon event/timer used >= 5 ms in the last
  1 s, while >= 500 ms frames always log; event/timer 12 ms, list SetData
  20 ms / non-virtual >= 300 entries, collection slice 25 ms, query 30 ms,
  snapshot 50 ms, background build total 15000 ms (per-slice budget stays 25 ms), Lua heap 256 MB / growth 96 MB, addon memory
  64 MB with per-addon breakdown); `/wm perf [status|reset]` inspects or resets
  session counters.
- Lua growth diagnostics keep a high-water `memoryBaselineKB` (never lowered
  on GC dips, so the normal ~50 MB heap sawtooth does not re-trigger logs) and
  rebase it to the current heap after a logged growth breach; the absolute Lua
  threshold logs once per crossing with an 8 MB re-arm margin. `Storage:Init`
  prunes legacy `perf:*` entries from `errors` and, once for diagnostics log v2,
  clears noisy persisted `perfLog` entries from older builds.

### Collection catalog (`Core/Collection.lua` + `Modules/Collection.lua`)

- Registers the versioned `collection` service (v1) and the `collection` module in the
  `character` category with `collection.overview` and `collection.catalog` views plus
  an automatic settings subtab.
- Reads mounts, pets, toys and transmog appearances directly from `C_MountJournal`,
  `C_PetJournal`, `C_ToyBox` and `C_TransmogCollection`; no item/source database is
  bundled. Source types are normalized from client enums and raw localized source
  text is shown as-is.
- Builds the in-memory catalog in a chunked coroutine (3.5 ms slice budget with
  per-entry yields for transmog, per-kind debounced refresh events) and persists
  only compact known/collected ID snapshots (`2|`-prefixed encounter-order IDs in
  chunked strings, with legacy delta-string decoding), up to 200 recent
  acquisitions and target keys under `WarbandMateDB.data.collection`.
- Catalog entries avoid per-entry `searchBlob` strings (query derives lower-case
  labels through cached kind/source/expansion text) and keep only needed fields;
  item metadata caches are capped at 4096 and cleared after each build so a full
  transmog scan does not retain tens of MB. Transmog source/list calls use
  fixed-return `pcall` helpers instead of allocating result tables, and snapshot
  encode/decode yields within the slice budget.
- First run establishes a silent baseline; later diffs record newly collected entries,
  and interface/build changes compute “new this build” IDs from the known snapshot.
- `collection.history` owns snapshot/event lifecycle with options for including
  transmog and optional chat notification; views use host UI helpers, native
  preview tooltips and target buttons. The catalog, recent and target lists are
  virtualized (`CreateList` `virtual = true`) so thousands of appearances and up
  to 200 history rows only pool visible rows; the Inventory search list is also
  virtualized.

### Restored inventory, vendor and Auction House integrations

- `Core/Prices.lua` registers the shared read-only `prices` service backed by
  `WarbandMateDB.prices`, with an optional Auctionator API v1 provider, manual
  overrides, cache diagnostics, `/wm price` and a user-triggered single-item
  `C_AuctionHouse` scan. The host `tooltip.market` feature appends cached auction
  reference prices and data age to item tooltips.
- `WarbandMate_Inventory` ports the full InventoryMate data model into
  `Localization.lua`, `Service.lua`, `Transfer.lua`, `BagSkin.lua`, `Views.lua`
  and `Manifest.lua`: per-character `chars`, bags/reagent/bank/warband/equipped
  containers plus offline mail/auctions/guild-bank/void caches, multi-guild
  summaries, account-wide currency aggregation, structured search filters,
  price-backed shopping estimates, Auctionator list export, native container
  transfer/sort actions and the opt-in simplified native bag skin.
- The host `vendor` module focuses on automation: restock list view and
  Auctionator export, auto restock (opt-in), and durability/bag-space alerts
  (opt-in) plus `/wm vendor restock ...` commands. Manual merchant actions
  (repair, selling poor/gray items) and the junk view/feature were removed;
  the module keeps its restock view and automatic settings subtab. Loot keeps
  its recent-loot view and settings subtab.
- Existing v2 contracts are preserved: manifest features/options use stable IDs,
  all new UI uses host components, all reads are guarded against secret values,
  and no third-party add-on is required for any feature.

## Native ownership and taint safety

- Blizzard-created frames are only inspected/hooked through read-only
  `HookScript`/`hooksecurefunc`; never assign custom fields to them. Per-frame
  bookkeeping belongs in weak-key tables inside the module that needs it.
- Feature contexts undo event registration, timers/tickers and cleanups on
  disable; modules must restore any CVars or frames they changed.
- Manifest `owns` documents native frames a module interacts with.

## Extension path for new modules

1. Decide whether it is a built-in page in `addons/WarbandMate/Modules/` (add
   the file to the host TOC) or a companion add-on (own folder/TOC with
   `## Dependencies: WarbandMate`).
2. Define a localized title/description, an approved category and optional
   `views`, `features`, `options`, `controls`, `commands` and `requires`.
3. Register via `WarbandMateAPI:DefineModule(manifest)`; implement view
   `create`/`refresh` functions and feature `activate`/`deactivate`/`cleanup`
   (or `applyOption`) following the context API.
4. Add localizations and run `python scripts/check_v2.py` plus
   `lua tests/v2/run.lua`.

## Waypoint visual ownership

- `WarbandMate_Waypoint` keeps business logic/settings in its companion files
  (`Localization.lua`, `Views.lua`, `Manifest.lua`, TOC) and carries no copied
  static media assets.
- World marker drawing stays in the host UI component library
  (`UI:CreateWorldMarker` in `UI/Components.lua`), which is the only place
  `check_v2.py` allows raw `CreateFrame` calls. It is self-drawn from built-in
  `WHITE8X8` gradients, rotated solid textures, and original-color WoW atlases.
