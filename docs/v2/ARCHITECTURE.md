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
│   ├── UI/                      Style, Components, MapPins (+ XML template), Window
│   └── Modules/                 built-in pages (loaded in TOC order)
└── WarbandMate_<Domain>/        10 companions (Inventory, Fishing, Cooking,
    ├── WarbandMate_<Domain>.toc    Archaeology, Leveling, Macros, Teleport,
    ├── Localization.lua            Waypoint, Dungeon, MapNotes)
    ├── ... runtime/services ...
    ├── Views.lua
    └── Manifest.lua
```

Host map services: `UI/MapPins.lua` + `UI/MapPins.xml` provide the single
`WorldMapFrame` data provider (`mapPins@1`) for native `MapCanvasPinMixin` pins,
`OpenMap`/`SetUserWaypoint` helpers and the visual-only `worldmap.clearFog`
overlay hook. Pin refresh/acquire is deferred while `InCombatLockdown()` is true
and retried on `PLAYER_REGEN_ENABLED` (`WOW-104`). `WarbandMate_MapNotes`
(`mapnotes@1`) owns static data transformed from authorized MapNotes node data
for search and optional minimap sync; it no longer registers a world-map pin
source so `WarbandMate_Dungeon` is the single authoritative source for
dungeon/raid/delve entrance pins, instance-floor boss pins, and the active
navigation target (with the top-right filter menu). `Waypoint` registers
`waypoint@1` so other modules can set the native user waypoint and tracking
marker; the dungeon navigation planner reuses it for the minimap arrow/beam.
`dungeon.mapControls` (default on) keeps a top-right map display settings
button on `WorldMapFrame` (world and dungeon floor maps) and on the addon's
dungeon detail map; the world map menu's master toggle uses the host
`WarbandMateAPI:SetFeatureEnabled(moduleId, featureId, enabled)` bridge to
toggle `dungeon.worldMap` live.

Every Lua file is loaded by WoW with `local addonName, ns = ...`. The host
modules share the host namespace `ns`; each companion gets its own namespace
table. Legacy 1.x code is archived under `legacy/` (gitignored) and is never
part of a v2 build.

Engineering consistency is governed by `docs/v2/ENGINEERING_RULES.md`:
single-source item/money/terminology resolution, snapshot read APIs with
`ns.CopyTable`, one overlay debounce controller, `ns.Migrations:Run` for all
persisted migrations, and `UI.VisualState` for non-component dimming/restore.

## Host core

### Initialization (`Core/Init.lua`)

- Sets `ns.name`, `ns.version` (TOC `## Version`, default `2.1.0`), detects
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
- Registers the `/wbm` (and `/warbandmate`) slash command.

### Runtime (`Core/Runtime.lua`)

- **Services**: `RegisterService(name, version, table)` / `GetService(name)`;
  `module.requires` and `feature.requires` entries are checked against this
  registry (`optional = false` is a hard dependency).
- **Events**: `Runtime:RegisterEvent(event, callback, owner)` registers on the
  host event frame once and appends handlers; `UnregisterEvent(token)` and
  `DispatchEvent(event, ...)` call handlers via `SafeCall`. Event names are
  validated with `C_EventUtils.IsEventValid` when available.
- **Commands**: `Runtime:RegisterCommand(name, spec)` stores slash commands;
  module manifests automatically register `/wbm <module-id>` plus extra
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
- `Core/Migrations.lua` owns persisted migration bookkeeping:
  `ns.Migrations:Run(db, key, callback, opts)` records completion in
  `db.migrations[key]`, guards failures with error logging, and replaces
  ad-hoc `settings.migrations.*` writes. Existing `diagnosticsLogVersion` and
  `reputationScopeVersion` values remain readable compatibility fields; new
  migrations use the registry only.
- `UI/Data.lua` exposes `Data.ItemProfile(value, opts)` as the single item
  metadata resolver (`name/link/quality/icon/itemLevel/displayItemLevel/maxStack/
  equipLoc/classID/subClassID/bindType/expansionID/sellPrice/resolved`) backed by
  a shared client cache with `ResetItemCache`; `Data.CACHE_LIMITS` bounds
  item/spell/toy/mount/pet/transmog resolver caches (clear-on-overflow keeps
  the triggering hot entry) so long sessions cannot grow them without limit.
  `Data.Item` is a thin adapter.
  `UI:FormatMoney` is the only implementation allowed to call `GetMoneyString`.
- `Modules/ItemOverlay.lua` uses one module-level debounce scheduler
  (`RequestOverlayRefresh` / `BindOverlayFeature`) and one settings sync path via
  `OnSettingsChanged`; feature `applyOption` hooks do not call `Sync*` again.
- `UI/VisualState.lua` provides `Capture`, `Restore`, `SetDimmed` and
  `SetDesaturated` for non-component textures, plus
  `UI:CreateTextureRegion(parent, name, layer, template, sublevel)` for
  specialized map/avatar/bag textures (direct `:CreateTexture(` calls are
  forbidden outside host `UI/`). `UI/ItemUtilityOverlay.lua` owns the utility
  dim controller (`Configure/Apply/Restore/RestoreAll/IsEnabled/IsDimmed`);
  `UI/ItemLevel.lua` only drives scanner lifecycle and delegates utility
  evaluation/dimming to it.

### Warband summary and roster snapshot (`Modules/CharacterData.lua`, `Modules/Summary.lua`, `Modules/Grids.lua`)

- `CharacterData` owns the persisted `WarbandMateDB.characters` snapshot and
  registers the `roster` service (v1): `GetEntries`, `GetCharacter(key)`,
  `GetAccountReputations()`, `Refresh(opts)` and `GetReputationFactions()`.
  Login/zone/level/spec events refresh the current character
  using guarded APIs: existing identity/class/race/level/item level/gold/zone
  plus `GetSubZoneText` (`subZone`), `GetBindLocation` (`hearthstone`),
  `GetTimePlayed` (`played` seconds), `GetXPExhaustion` (`restXP`),
  `GetRestState` (`restState`, `restStateName`, `restBonus`),
  `GetGuildInfo("player")` (`guildName`, `guildRank`, `guildRankIndex`),
  `GetInventoryItemID("player", slot)` for slots 1–19 (`equipment` as a compact
  `slot → itemID` map; empty slots omitted, names/icons resolved on demand) and
  `C_Reputation` standings split by real API scope (`isAccountWide` /
  `IsAccountWideReputation`): character-scope entries go to
  `char.reputations[factionID]`, account-wide entries go once to
  `db.accountReputations[factionID]` with `updatedAt` and `sourceCharKey`;
  shared `db.reputationFactions[factionID]` stores `name`, `scope`
  (`"account"`/`"character"`) and compatibility `accountWide`. Legacy snapshots
  migrate once (`reputationScopeVersion = 2`) by moving marked account-wide
  entries into the shared store using the newest `lastSeen`.
  Missing/failed APIs leave fields empty and never block snapshot refresh.
  The `characters` module owns the roster scanner lifecycle (`OnEnable` registers
  login/zone/level/spec/quest-log events and records the initial snapshot;
  `OnDisable` unregisters), so no hidden legacy `weekly` module or command is
  registered. Legacy `db.weekly` data remains writable for compatibility only.
  `roster` also stores compact character tags (`char.altGroups`,
  `char.bankTypes`, `char.tagsUpdatedAt`) edited through
  `SetAltGroups/GetAltGroups/SetBankTypes/GetBankTypes`; tag writes bump
  `db.revision`, return snapshots, normalize/sort unique strings and are copied
  into `BuildCharacterEntries` (`entry.altGroups`, `entry.bankTypes`).
  The Characters page list row shows the class icon + character name, the
  level/specialization/class line (`90级 冰霜 法师`; English `90 Frost Mage`,
  omitting an unknown spec) and the character's gold; the detail card keeps
  realm/level/item level/gold/zone/last-seen, notes, Alt group and Bank marker
  inputs with a Save Tags button (writes via the roster service); Summary account profiles
  add Equipment (Head/Chest/Legs/Main Hand names resolved by `ItemProfile`),
  Bag Usage (cached `items:GetCharacterUsage` counts), Skills (current-expansion
  profession columns from `professions:GetSkillEntries` snapshots), Currencies
  (dynamic per-currency columns from `items:GetCurrencies`/
  `GetCharacterCurrencies`, summed or account-wide max in the footer) and
  Misc & Notes (notes, alt groups, bank markers, favorite), with filters for
  Realm, Level Range bands, Profession, Alt Group, Bank Marker and Notes
  alongside faction/class/race/favorites. `tooltip.inventory` optionally lists
  characters tagged with bank markers (`showBankAlts`, default off) from the
  roster snapshot; `showHearthstones` (default off) lists the recorded binding
  count and up to `listLimit` (4–12, default 4) character binding locations
  when hovering a Hearthstone (item 6948) from the same roster snapshot; the
  same `listLimit` caps per-character, guild-bank and storage-character detail
  lines. `tooltip.inventory` also exposes
  `showRecipeStatus` (default off): recipe-class items resolve `C_Item.GetItemSpell`
  and `professions:GetRecipeKnowledge` to show learned learners (up to three)
  or the not-learned-yet status, hiding the line for unscanned/non-recipe items.
  Aggregated inventory guild entries carry `tabs` (`index`, `count`, optional
  tab `name` from the guild snapshot); `tooltip.inventory` option
  `showGuildTabs` (default off, dependent on `showGuilds`) appends up to three
  per-tab quantities to each guild bank line, with a localized `+N tabs`
  overflow and a `Tab N / 页签 N` fallback when a tab has no stored name.
- `Summary` (`summary`, category `character`, group `warband`, view
  `summary.account`) renders the account table through `UI:CreateDataTable`
  (`UI/DataTable.lua`): realm group headers with collapsible `-`/`+` bordered
  toggles, label followed by `（共 n 项）` and footer-style aggregates rendered
  in their column positions (gold sum, played sum, item-level average, rest XP
  sum in the experience profile), character rows with
  class icon/class color, and a fixed footer summary row (values only, hover
  tooltips) computed from all filtered characters (count in `共 n 项` structure,
  gold sum, played sum, positive-only item-level average, rest XP sum in the
  experience profile). In-table realm `总计` rows are removed because the footer
  is the total. Title bar shows the title only (no stat/description). The
  compact right-aligned table toolbar contains search, grouped filter popover
  (profile, faction, class, race, realm, level range, profession, alt group,
  bank marker, favorites, notes), refresh and column configuration;
  clicking chained header buttons sorts with stacked accent/muted arrows
  (default name ascending). Missing values show `·`, clicking a character row
  opens the roster, and the module is read-only.
- `Summary` also provides `summary.activity` (`Activity Overview` /
  `活动总览`) through `UI:CreateDataTable`: roster characters grouped by realm
  with collapsible `-`/`+` realm group headers showing inline footer-style
  subtotal aggregates, and columns for mail
  count/gold/earliest expiry, active auction count/buyout value/earliest expiry
  and latest snapshot time read from the Inventory items service
  `GetCharacterActivity(key)` (`activity.mail` / `activity.auctions` snapshots
  captured on `MAIL_SHOW`/`MAIL_INBOX_UPDATE`/`OWNED_AUCTIONS_UPDATED`).
  Scanned-but-empty shows `0`, unscanned shows `·`; sortable columns, fixed
  footer sums with `共 n 项` count, activity-only filter toggle, search,
  detailed mail/auction row tooltips, row click opens `characters`, and
  right-click opens a confirmation dialog to clear that character's activity
  cache (`ClearActivity`). `WarbandMate_Inventory/Service.lua` stores bounded
  snapshots (≤60 mail messages/≤8 attachments each, ≤120 active owned auctions)
  in `char.data.activity` and preserves them across container rescans.
- `UI:CreateDataTable` (`UI/DataTable.lua`) is the shared business table:
  dim rounded outer border, pinned 26 px header/footer + separators, virtualized
  body with horizontal scroll when columns exceed the viewport width (column
  `minWidth`/`maxWidth`/`align` support; default table width 948 px, 100% of the
  standard content area), light-yellow
  column headers, auto aggregate recommendation (`dataType`/`aggregate`), group
  rows with `（共 n 项）` count labels and footer-style per-column aggregate cells
  (computed from group member rows), compact
  toolbar (search/filter/refresh/columns), filter/column popovers, session
  column visibility state (`hiddenColumns` shared table, reset on reload), group
  headers with toggles, row tooltips/click/
  double-click/right-click hooks and `Update`/`SetData`/`SetColumns`/
  `SetColumnVisible`/`SetHorizontalScroll`/`Refresh` methods. Row cells use a
  bare row-level FontString (no redundant initial layout) plus cached
  visibility/text/geometry/style/color/icon state, so rebinding unchanged cells
  performs no label Show/Hide/SetPoint calls; icon-only centered cells anchor
  from the row `LEFT` edge (`CENTER` point, `LEFT` relative point, `x = gridX +
  columnWidth / 2`) so icons align with header columns; virtual lists cache row background
  colors and re-anchor rows only when their bound entry index changes. Dense
  matrix grids (currency/reputation/achievement) opt into `overscan = 0` to cap
  first-bind cell creation, while `UI:CreateMatrixGrid` remains as a legacy
  helper.
- `Grids` (`grids`, category `character`, group `warband`, views
  `grids.equipment`, `grids.currencies`, `grids.professions`,
  `grids.mythicplus`, `grids.reputations` and `grids.quests`) also renders
  through `UI:CreateDataTable` with the same compact toolbar. Realm-grouped
  character tables (`summary.activity`, `grids.equipment`, `grids.currencies`,
  `grids.professions`, `grids.mythicplus`, `grids.quests`) use collapsible
  `-`/`+` realm group headers with inline footer-style subtotal aggregates
  (character-column matrices `grids.reputations`/`achievements.matrix` stay
  flat because columns are characters, not realms):
  - `grids.equipment` renders filtered roster characters grouped by realm with
    collapsible realm headers/subtotals: 128 px character
    column (class icon + class-colored name, required), 46 px right-aligned
    level, 70 px right-aligned item level and 19 × 36 px equipment slot columns
    (optional columns hideable via column config). Name/level/item-level
    headers sort with stacked arrows; footer shows character count, positive-only
    item-level average and per-slot equipped counts (level aggregate disabled),
    values only with hover tooltips. Slot cells use quality-bordered
    `UI:CreateItemIcon` icons or `·`; icon-only slot cells center on their
    column from the row's left edge so icons align with headers; native item
    tooltips; row click opens
    `characters`; no bottom description hint.
  - `grids.currencies` renders roster characters grouped by realm (realm group
    header rows labelled `Realm（共 n 项）` with footer-style per-column
    aggregates, character rows with class icon + level; no bottom subtotal
    rows)
    against unpaged icon-only currency columns with `minWidth=56`/`maxWidth=72`
    (enough for 5–7 digits; icon 18 px, width adapts up to 72 within 754 px
    remaining, and many currencies trigger the table horizontal scrollbar
    instead of shrinking below 56 px). Every column sorts; active text headers
    use stacked arrows, active currency headers show a small accent arrow. Cells
    read `GetCharacterCurrencies(key)`: recorded zero `0`, missing snapshot/entry
    `·`, account-wide values accented. Group-row aggregates follow footer logic
    (per-character sums, account-wide max); the fixed footer shows `共 n 项`
    character count, per-character sums and account-wide maxima with tooltips
    (account-wide maximum for account-wide currencies). Compact toolbar search,
    scope/transferable filter popover, refresh and column config; no pager and no
    bottom description hint; row tooltips explain realms/group aggregates/characters.
  - `grids.professions` renders roster characters grouped by realm (realm group
    header rows labelled `Realm（共 n 项）` with footer-style profession coverage
    counts, class icon/level rows; no bottom subtotal rows) against unpaged
    icon-only columns for all 14 professions from `Professions:GetProfessionDefs()`
    (`minWidth=52`/`maxWidth=64`, icons via `Professions:GetProfessionIcon`).
    Skills are read per selected expansion (`Professions:GetSkillEntries`)
    with an expansion filter popover (Midnight/The War Within/Dragonflight) and
    an `仅已学专业`/Only known professions toggle; search matches either
    profession columns (narrowing columns) or character name/realm/class
    (filtering rows). Every column sorts; profession cell values show current
    skill (`·` for missing entries, maxed skills accented `good`); group cells
    count characters per profession using footer count logic; fixed footer shows `共 n 项`
    character count and per-profession coverage counts with tooltips; header
    tooltips show expansion and tracked character counts; row tooltips list
    learned skills as `skill/max`; clicking a row opens `characters`. No pager,
    no bottom description hint.
  - `grids.mythicplus` renders roster characters grouped by realm (realm group
    header rows labelled `Realm（共 n 项）` with footer-style aggregates,
    class icon/level rows; no bottom subtotal rows) against fixed
    `Keystone` / `Vault` columns and dynamic icon-only columns for the season's
    Mythic+ dungeons (union of `C_ChallengeMode.GetMapTable()` and map IDs found
    in tracker snapshots; `minWidth=52`/`maxWidth=64`, map icon from
    `GetMapUIInfo` or snapshot). Data comes from the dungeon `dungeon` service
    `GetTrackerCharacters()` snapshot `mythicPlus` (owned keystone, weekly
    bests, Great Vault M+ slots recorded by `Tracker:RecordMythicPlus`).
    Weekly bests and vault progress past `weeklyResetAt` are treated as
    expired (`·`), while the owned keystone stays visible. Cells show `+N` for
    keystone/weekly-best levels (keystone cell also includes the dungeon name),
    vault shows `unlocked/total` with `★` when rewards are ready; group cells
    follow footer logic (max keystone/weekly-best per column, count of characters
    with unlocked vault slots). Footer shows `共 n 项`, highest keystone, highest weekly best per map
    and count of characters with unlocked vault slots, all with tooltips.
    Compact toolbar search matches character name/realm/class or dungeon
    name/ID (dungeon match narrows map columns), Filters popover has `仅宝库可领取`
    / unlocked-rewards-only toggle, Columns can hide any optional column; row
    tooltips list level/class, keystone map/time limit, all weekly bests with
    `+level (mm:ss)` and vault slot progress; clicking a row opens `characters`.
    No pager and no bottom hint.
  - `grids.reputations` renders a faction × scope matrix: rows are the union
    of shared `roster:GetAccountReputations()` entries and character-scope
    `reputations` snapshots (names/scopes from `GetReputationFactions()`),
    first column 220 px `Faction` (required), then a 112 px `Account-wide /
    账号共享` column for account-wide standings, followed by one 96–132 px
    character column per roster character for character-scope standings.
    Account-wide rows show the single account-wide reaction in the
    `Account-wide / 账号共享` column and `·` in character columns;
    character-scope rows show values in character columns and `·` in
    `Account-wide / 账号共享`. Columns sort by faction name, account-wide
    standing, or character standing; footer shows `共 n 项` faction count,
    account-wide tracked count, and each character's tracked character-scope
    faction count. Compact toolbar search matches faction name/ID, Filters
    popover toggles `仅账号共享` and `仅已关注阵营`, Columns can hide optional
    columns; row tooltips show account-wide rows once as `账号共享：Reaction
    (standing / next) … updated by SourceCharacter` and character-scope rows as
    per-character `Name: Reaction (standing / next) [at-war/bonus/watched]`
    lines. No groups, pager or bottom hint.
  - `grids.quests` renders roster characters grouped by realm (collapsible
    `-`/`+` realm group header rows labelled `Realm（共 n 项）` with footer-style sums, class
    icon/level rows; no subtotal rows) with summary columns for recorded quest
    log counts: Total, Daily, Weekly, Callings, Campaign, Other and Ready
    (exclusive buckets by classification Calling/Campaign then frequency
    Weekly/Daily, remaining Other; Ready counts `ready=true`). Characters
    without a quest-log snapshot show `·` and are excluded from sums; footer
    shows `共 n 项` character count and all metric sums with tooltips. Columns
    sort (character/level/metric counts), compact toolbar search matches
    character name/realm/class, Filters popover toggles
    `仅显示已记录任务日志的角色`, Columns can hide optional columns; row
    tooltips show category counts and snapshot time; clicking a row opens
    `characters`. No pager or bottom hint.
  - `achievements.matrix` (Achievements module) renders achievement category
    rows against roster character columns using `Achievements:GetCategories()`
    and `GetCharacters()` snapshots. Category column is 240 px (required,
    name + localized `（n 项成就）` suffix, sortable by name, footer counts
    categories); each character column (112 px, sortable by completed count,
    footer sums completed achievements with tooltip) shows `completed/total`
    in good (complete), accent (partial) or muted (zero), and `·` when no
    character snapshot exists. Compact toolbar: search category name/ID,
    Filters popover `仅显示已有进度的分类 / Only categories with progress`,
    Refresh (starts sharded current-character scan) and Columns config (all
    character columns hideable, category required). Row tooltips show total
    achievements/available points plus per-character progress points; header
    tooltips show level/class, recorded points, account points and snapshot
    time. Fixed footer aggregates completed sums; no pager or bottom hint.
  - `agenda.reminders` (Agenda module, Explore top-level page after Quests)
    aggregates read-only time-sensitive reminders from existing snapshots:
    mailbox earliest expiry and active auction earliest expiry (Inventory
    activity), active dungeon lockout reset timers (Dungeon tracker, expired
    rows skipped), active Great Vault rewards availability, ready-to-turn-in
    quest counts (roster quest log), and profession concentration full/soon
    timers (Professions concentration entries, mirroring 1 point per 6 minutes
    and limited to 7 days ahead unless already full). Reminder rows are capped
    at 200 and rendered with `UI:CreateDataTable` (`agendaReminderTable`,
    948 px) in columns Type 104, Reminder 350 (required, footer `共 n 项`
    count), Character 150, Due 150 and Status 100; rows sort by any column,
    color expired/soon/ready/upcoming statuses (bad/warn/good/muted), show
    type/title/character/status/due/remaining tooltips, and click opens the
    related module (`inventory`, `dungeon`, `quest`, `professions`). Compact
    toolbar search matches reminder title/type/character; Filters popover
    toggles `仅显示需处理提醒 / Only actionable reminders` (hides upcoming);
    Refresh refreshes the roster snapshot before rebuilding rows; Columns
    config can hide optional columns while Reminder stays required. No pager
    or bottom hint.
  - `agenda.calendar` (second Agenda view, `Calendar / 日历`) reuses the same
    `CollectReminders(now)` snapshot and buckets dated reminders by local
    `YYYY-MM-DD`; undated reminders are counted separately. It renders a
    Monday-first month grid of 42 fixed day buttons beside a 264 px
    selected-day panel: day cells show the day number (accent for today, value
    for selected) and a reminder count colored by priority (bad > warn > good
    > accent) with structured tooltips listing up to six reminders; the
    selected-day list uses virtual `UI:CreateList` (`overscan = 0`, empty
    state) and row click opens the related module. The 260 px section bar
    shows the month's reminder total; `<` / `>` navigate months (selecting day
    1) and `今天 / Today` returns to the current date.

### Data scope: current character vs warband

- **Teleport availability is live current-character state.** `WarbandMate_Teleport` keeps the static `CATALOG` separate from per-entry tri-state availability (`available`, `unavailable`, `unknown`) resolved through guarded real APIs (`IsPlayerSpell` / `C_SpellBook.IsSpellKnown` / `C_Spell.IsSpellKnown`, `PlayerHasToy` / `C_ToyBox`, `C_Item.GetItemCount` / `GetItemCount` and optional Inventory scan state). No-data probes return `unknown` rather than defaulting to available; the view subscribes to `PLAYER_LOGIN`, `PLAYER_ENTERING_WORLD`, `SPELLS_CHANGED`, `LEARNED_SPELL_IN_SKILL_LINE`, `SKILL_LINES_CHANGED`, `NEW_TOY_ADDED`, bag/bank/account-bank updates and `ITEM_DATA_LOAD_RESULT`, debounces refreshes (0.2 s) and updates the availability list without requiring the manual Refresh button. The Available-only filter hides confirmed unavailable rows but keeps unknown rows visible with a checking state.

- **Adventure operational scope is the current character.** Instance lockouts/CD,
  saved kills, manual kill marks, focus, difficulty view state and dungeon reset
  are character-bound in WoW (`GetNumSavedInstances` / `ResetInstances` /
  `SetDungeonDifficultyID` only describe or affect the logged-in character).
  Store per-character state under `characterKey` (`GetCurrentCharacterKey()`);
  never aggregate it into a warband total. Global UI preferences (for example
  the dungeon `syncGameDifficulty` toggle) remain suite preferences.
- **Collection is the explicit warband-wide exception** in `adventure`: mounts,
  pets, toys and transmog completion are account/warband data from the client
  and cannot be attributed to one character. Keep its title/description clear
  as warband collection.
- **Loot history and quest automation** operate on the current character's
  observed events; any account-completed shortcut (for example
  `C_QuestLog.IsQuestFlaggedCompletedOnAccount`) must be labelled as account
  level rather than character progress.
- **Cross-character lockout snapshots** are read-only cached data keyed by
  character (`WarbandMate_DungeonDB.data.tracker.characters[characterKey]`, captured
  across realms and factions) with a capture timestamp. They are labelled as
  snapshots (`进度与统计 → 副本锁定`), never override live current-character
  lockouts, never enable reset, set game difficulty, or claim the current
  character can loot when the live API has no lockout data. Expired lockouts are
  retained from the previous snapshot for the optional `Show expired` toggle;
  favorited instances remain visible as a shopping reminder. Global world-map
  display filters (`dungeon.mapPins.dungeons/raids/delves/bountifulOnly/bosses/route`)
  and the active world-map navigation target (`db.data.navigation` in the
  dungeon module) are UI preferences stored in module settings/data, not
  per-character lockout snapshots. Currencies, honor/
  conquest weekly caps, quests, cooldowns, Mythic+ keystone, weekly best
  dungeon runs and Great Vault M+ slot progress (`mythicPlus` snapshot:
  `capturedAt`, `weeklyResetAt`, `keystone`, `bests[mapID]`, `vault`) shown for
  other characters come only from their own last snapshot and are refreshed
  when each character logs in, on `PLAYER_ENTERING_WORLD`, `WEEKLY_REWARDS_UPDATE`
  and `CHALLENGE_MODE_COMPLETED`, or via Refresh; daily/weekly values
  (including weekly bests and Great Vault progress) expire at their recorded
  reset time while the owned keystone remains valid.
- `Quest` (`quest`, category `adventure`, view `quest.log` + automatic settings
  subtab) stores compact `char.questLog = { updatedAt, quests[questID] = { level,
  difficulty, group, frequency, classification, campaignID, ready/bounty/task/
  story } }` from `C_QuestLog.GetInfo` entries (headers/hidden skipped, ≤200),
  with localized quest titles shared in `db.questTitles` (`roster:GetQuestTitles()`)
  and lightweight refresh on `QUEST_LOG_UPDATE` plus full snapshot events. The
  view uses `UI:CreateDataTable` grouped by character with `（共 n 项）` headers,
  Quest/Level/Type/Ready/Updated columns, ready-count group/footer aggregates,
  search, ready-only and repeatable-only filters, sortable columns, column
  configuration and quest metadata tooltips; automation settings remain on the
  auto-generated Settings subtab.
- The `dungeon.progress` (`进度与统计`) page combines these account snapshots
  with the existing per-instance boss checklist/achievements/reputations tab;
  its account tabs are read-only and all tooltip/config controls use the host UI
  components.
- The `dungeon.delves` (`地下堡`) page and `dungeon.delveHelper` HUD read live
  client state (map POI schedule, current delve/companion/weekly currencies) and
  do not persist character snapshots; companion progress and resource summaries
  are current-login readings. Delve leaving and opt-in Speed Run tier selection
  are restricted to out-of-combat actions and never automate combat or looting.
- `Dungeon:GetScope()` / the `dungeon` service `GetScope()` return `"character"`;
  dungeon view state is persisted under `data.viewByCharacter[characterKey]`
  (legacy account-wide `selectedInstance` / `difficultyByInstance` migrate once
  into the first character that opens the module).
- **Dungeon navigation planner (`Navigation.lua` + `NavigationView.lua`)**:
  `dungeon.navigation` (default off) adds the `dungeon.navigation` view with
  destination search across dungeons/raids/delves/MapNotes/custom coordinates,
  plan steps built by projecting player and target coordinates through the
  `C_Map` parent hierarchy, and optional native world-map route/target pins
  (`dungeon.navigation` pin source) plus native user waypoint integration.
  The `WorldMapFrame` canvas overlay resolves routes in priority order:
  navigation plan route > explicit route-view route > automatic route for the
  currently displayed dungeon floor (falling back to connected boss-pin legs
  when floor route segments are absent); map-pin source queries wake the
  overlay when the shown floor changes. Floor boss pins on the official map
  hide their duplicate portrait icon and render only a rounded order-number
  badge at the avatar's top-left, while the world-map settings button is
  anchored inside the map canvas top-right and remains visible.
  `Catalog.lua` exposes `GetFloorRouteSegments` and `GetInstancesForFloorMap`
  for reuse by the route view, floor boss pins (`dungeon.floorBosses`) and
  navigation. Dungeon detail loot resolves names from journal loot hints and
  item links (filtering client `Item #0` placeholders), the loot tab uses
  official `战利品` terminology and Chinese UI uses `首领` for bosses; the
  custom detail map cover-fills its inset border with cropped tile UVs, aligns
  its header and uses a 42 px single-row target action strip.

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
  areas, sliders, dropdowns, tabs, lists, tables, cards, icon-card guide tiles
  (`CreateGuideCard`), progress bars/stats, section/sub headers, icon
  tiles/grids, version backgrounds, empty states, tooltips (structured specs
  with viewport scroll/owner hide), viewer/copy dialogs, focus/popup management,
  text measurement and cursor-link helpers.
- `UI/Business.lua` and `UI/Data.lua` provide business composites (including
  the host-owned `CreateLevelingBar` floating XP panel) and data resolvers.
- `UI/Window.lua` owns the single `WarbandMateFrame` window:
  - bottom category strip (from `ns.CATEGORY_ORDER`: 角色/物品/探索/藏品/界面/宏/专业/设置),
  - top group tab strip for the active category: grouped pages merge related
    modules (角色 › 战团汇总 with 职业分布/种族分布 sub-tabs first, plus 战团角色 /
    命名建议 / 升级 top tabs; 物品 › 背包与物品 / 金币与账本; 探索 › 地图与传送 / 任务 /
    日程提醒; 界面 › 提示信息/动作条/单位与姓名板/小地图与世界地图/聊天/自动交互/
    画面与窗口/信息栏; 专业/设置 pages keep module tabs), with no page-header sibling
    tabs/switchers,
  - fixed-height content viewport; grouped tabs share one page: config-only
    settings are merged into one scroll classified only by module title headers
    (`Settings:RenderModules` suppresses inner feature/custom headers), while
    grouped views share the normal sub-tab bar with one merged `设置` sub-tab.
    Single-module settings pages keep flat feature-group/custom headers with
    same-group features contiguous. Page headers hold title, description and
    right-side reset/reload actions only; grouped reset resets every module in
    the group. Hidden legacy modules (`hidden = true`) stay
    command-compatible without appearing in navigation/search.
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
  the module pages. `SuiteSettings` exposes unified maintenance actions:
  Refresh Character Snapshot (calls `roster:Refresh` with `source = "settings"`,
  `forceGold = true`) and Clear Activity Cache (confirmed danger action calling
  `items:ClearActivity`), both followed by `RequestRefresh`.
- View state persistence: `Settings/Renderer.lua` and `CreateList`/`CreateIconGrid`
  accept `status` tables for normalized scroll/selection restoration; the main
  window stores its position in `WarbandMateDB.settings.windowPosition`.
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
  separate `WarbandMateDB.perfLog` ring (50 entries) with `perf:<metric>`
  labels (`frame`, `event`, `timer`, `list`, `collection.slice`,
  `collection.build`, `collection.query`, `snapshot`, `memory`), so real
  errors in `WarbandMateDB.errors` are not evicted. `tools\Get-WarbandMateLog.ps1`
  merges both tables; `/wbm perf log` and `/wbm perf clear` manage the perf log.
- Thresholds live in `ns.Diagnostics.thresholds` (frame 100 ms with a 10 s
  grace period after login/entering world; mid-size frame hitches below
  500 ms are logged only when an addon event/timer used >= 5 ms in the last
  1 s, while >= 500 ms frames always log; event/timer 12 ms, list SetData
  20 ms / non-virtual >= 300 entries, collection slice 25 ms, query 30 ms,
  snapshot 50 ms, background build total 15000 ms (per-slice budget stays 25 ms), Lua heap 256 MB / growth 96 MB, addon memory
  64 MB with per-addon breakdown); `/wbm perf [status|reset]` inspects or resets
  session counters.
- Lua growth diagnostics keep a high-water `memoryBaselineKB` (never lowered
  on GC dips, so the normal ~50 MB heap sawtooth does not re-trigger logs) and
  rebase it to the current heap after a logged growth breach; the absolute Lua
  threshold logs once per crossing with an 8 MB re-arm margin. `Storage:Init`
  prunes legacy `perf:*` entries from `errors` and, once for diagnostics log v2,
  clears noisy persisted `perfLog` entries from older builds.

### Collection catalog (`Core/Collection.lua` + `Modules/Collection.lua`)

- `collection` (`藏品 / Collection`) registers two hub views:
  `collection.catalog` (first/default; opens directly on `坐骑 / Mount`) and
  `collection.wishlist` (all main-kind wishlist entries). The former
  `collection.overview`, `collection.drops` and `collection.special` tabs are
  removed from the UI; `collection.lootPreview` (migrated from
  `dungeon.lootPreview`) still owns the shared hover try-on preview setting used
  by Dungeon route loot.
  Both views share one category rail + simplified header + card grid page
  builder: the rail lists mounts, pets, toys, heirlooms,
  appearances, housing (营区) and the seven special groups backed by
  `ns.CollectionExtras` / `Core/CollectionExtrasData.lua` (manuscripts 365,
  soulshapes 73, dirigible 40, Pepe 18, druid forms 85, warlock 35, hunter
  skill books 11); the right header keeps only search, collection progress
  (summary + bar) and the official Collections Journal button. Wishlist rail
  counts show wishlist collected/total per kind or special group. Cards use
  `UI:CreateCollectionCard` at 3 columns × 216×76 with a visible outer border,
  compact 40 px icon and 2-line name only (source/type details remain in
  tooltips).
- Registers the `collection` module in the first-level `collection` category with
  `collection.catalog` and `collection.wishlist` views plus an automatic
  settings subtab.
- Reads mounts, pets, toys, heirlooms, housing decor and transmog appearances
  directly from `C_MountJournal`, `C_PetJournal`, `C_ToyBox`, `C_Heirloom`,
  `C_HousingCatalog` (async catalog searcher) and `C_TransmogCollection`; no
  item/source database is bundled. Source types are normalized from client
  enums (`Enum.MountSourceType`, `Enum.TransmogCollectionSource`,
  `Enum.HeirloomSource`) and raw localized source text is shown as-is; housing
  results are deduplicated by recordID and collected when stored, placed or
  redeemable counts are positive.
- Builds the in-memory catalog in a chunked coroutine (3.5 ms slice budget with
  per-entry yields for transmog, per-kind debounced refresh events) and persists
  only compact known/collected ID snapshots (`2|`-prefixed encounter-order IDs in
  chunked strings, with legacy delta-string decoding), up to 200 recent
  acquisitions and wishlist/target keys under `WarbandMateDB.data.collection`.
  Wishlist targets accept both core entry keys and special collection keys
  (`group:index`), with `SetWishlist`/`ToggleWishlist`/`IsWishlisted` aliases.
- Catalog entries avoid per-entry `searchBlob` strings (query derives lower-case
  labels through cached kind/source/expansion text) and keep only needed fields
  plus precomputed sort keys (`_sortExpansion/_sortName/_sortQuality/_sortKind`)
  so `Query` performs single string comparisons instead of nested label
  lookups; item metadata caches are capped at 4096 and cleared after each build
  so a full transmog scan does not retain tens of MB. Transmog source/list
  calls use fixed-return `pcall` helpers instead of allocating result tables,
  and snapshot encode/decode yields within the slice budget.
- First run establishes a silent baseline; later diffs record newly collected
  entries, and interface/build changes compute “new this build” IDs from the
  known snapshot.
- `collection.history` owns snapshot/event lifecycle with options for including
  appearances and optional chat notification; views use host UI helpers,
  `UI:CreateCardGrid`/`UI:CreateCollectionCard`, native preview tooltips and
  card shortcut handlers (left/Ctrl preview via FrameXML `DressUp*` with
  official journal fallback, Shift chat link, Shift+Ctrl wishlist, Alt
  official journal). Both catalog and wishlist grids pool only visible/overscan
  cards in 3 columns; the Inventory search list is also virtualized.

### Restored inventory, vendor and Auction House integrations

- `Core/Prices.lua` registers the shared read-only `prices` service backed by
  `WarbandMateDB.prices`, with an optional Auctionator API v1 provider, manual
  overrides, cache diagnostics, `/wbm price` and a user-triggered single-item
  `C_AuctionHouse` scan. The host `tooltip.market` feature appends cached auction
  reference prices and data age to item tooltips.
- Host `ledger` (`items › economy`, order 55) records local gold/item transactions
  from eight opt-in monitor features (`ledger.monitor.auction`, `.vendor`,
  `.crafting`, `.quest`, `.loot`, `.mail`, `.trade`, `.mission`), with
  `ledger.maxEntries` (500–5000, default 2000), `ledger.ignoreTransfers`
  (default true) and confirmed `ledger.clear` controls. Its four views are
  `ledger.summary` (time range/character filters, income/outgoing/net/count,
  by-kind and by-character summaries), `ledger.auction` (sale/buy/listing/
  failure/token rows), `ledger.vendors` (sale/purchase/repair/flight/training/
  trading-post rows) and `ledger.records` (mail/trade/crafting/quest/loot/mission
  rows) using the shared virtual list; failure/state subtypes are localized at
  render time. Service `ledger` v1 returns deep-copied snapshots via
  `GetEntries(filter)`, `GetSummary(filter)`, `GetItemStats(item, realm)` and
  `HasData()`.
- `Modules/Tooltip.lua` (`tooltip`, interface config page) exposes 13 opt-in
  features: `tooltip.itemid` (spell ID, icon ID, max stack, expansion, bonus/
  gem/enhancement IDs, title icon, modifier-show-all), `tooltip.unitInfo`,
  `tooltip.inventory` (storage breakdown, per-character/guild-bank/storage
  character/hearthstone lines, shared `listLimit` 4–12, currency total, recipe
  source and learned-status lines, guild tab breakdown), `tooltip.ledger`,
  `tooltip.market`, `tooltip.cursor`, `tooltip.nofade`, `tooltip.itemInfo`
  (item level + sell price), `tooltip.collections`, `tooltip.player`,
  `tooltip.currencyID`, `tooltip.questID` and `tooltip.achievementID`.
  `TooltipDataProcessor` registrations are lazy/once per data type with
  `OnTooltipSetItem`/`OnTooltipSetSpell` fallbacks; all appended lines use guarded
  reads and `RefreshTooltip`.
- `WarbandMate_Inventory` ports the full InventoryMate data model into
  `Localization.lua`, `Service.lua`, `Transfer.lua`, `BagSkin.lua`, `Views.lua`
  and `Manifest.lua`: per-character `chars`, bags/reagent/bank/warband/equipped
  containers plus offline mail/auctions/guild-bank/void caches, multi-guild
  summaries with per-guild tab metadata (`tabs`, `tabCount`, last visit
  `updatedAt`), guild-item quality/tab filters, account-wide currency aggregation,
  structured search filters (location, quality, equipment slot, item-level
  range, expansion via `Data.ExpansionName`, optional character/realm result
  colors, plus optional warband recipe results via `Professions:SearchRecipes`
  when the default-off Include recipes checkbox is enabled; `/wbm search <text>`
  routes matching item/recipe queries directly to this view with prefilled
  query and recipe toggle, falling back to page/settings search otherwise),
  price-backed shopping estimates, Auctionator list export, native container
  transfer/sort actions and the opt-in simplified native bag skin.
- The host `vendor` module focuses on automation: restock list view and
  Auctionator export, auto restock (opt-in), and durability/bag-space alerts
  (opt-in) plus `/wbm vendor restock ...` commands. Manual merchant actions
  (repair, selling poor/gray items) and the junk view/feature were removed;
  the module keeps its restock view and automatic settings subtab. Loot keeps
  its recent-loot view and settings subtab.
- Existing v2 contracts are preserved: manifest features/options use stable IDs,
  all new UI uses host components, all reads are guarded against secret values,
  and no third-party add-on is required for any feature.

### Independent info bar, item overlays and profession overview

- `Modules/InfoBar.lua` (`infobar`, config-only) owns `infobar.performance`:
  FPS/Ping/durability readout above the bottom-right toolbar, default off for new
  installs; legacy `statspanel.performance` enabled/options are migrated once in
  `OnEnable`. `StatsPanel.lua` keeps only the character attribute panel.
- `Modules/ItemOverlay.lua` (`itemoverlay`, grouped under `items/bags`) owns
  `itemoverlay.itemLevel`, `itemoverlay.collection`, `itemoverlay.utility` and
  `itemoverlay.recipe`, with one shared set of display-scope controls
  (`itemoverlay.showBags/showBank/showMerchant/showAuction/showOther/showFlyout`)
  for the two badge features plus per-badge position/fontSize/hideKnown options
  and utility `showMerchant`/`showAuction` options; legacy
  `gearlv.itemOverlay` / `collection.itemOverlay` settings are migrated once.
  `itemoverlay.utility` uses shared `UI.ItemUtility` to desaturate/dim only
  duplicate merchant, auction house and Black Market icons, restores captured
  texture state on recycle/disable, and refreshes on merchant/auction/Black
  Market/item/collection events with 0.2 s debouncing. Shared scope changes
  refresh active overlays immediately. `itemoverlay.recipe` (default off) colors
  recipe items sold by merchants/AH/Black Market using `UI.RecipeOverlay`:
  resolves `UI.Data.ItemProfile` recipe class plus `C_Item.GetItemSpell` to a
  recipe spell ID, queries `professions:GetRecipeKnowledge(recipeID)` from
  scanned profession recipes (green `good` if any warband character learned it,
  amber `warn` if scanned but unlearned, hidden when unscanned/not a recipe),
  and draws a colored border on a controller-owned plain annotation frame
  (`ApplySurfaceBorderOverlay`) without writing Blizzard button fields.
- `professions` is the 专业总览 / Professions overview module with one view
  `professions.overview` (3-column × 14-card grid + expansion rail). Each of the
  11 craft professions is its own top-level profession module (`blacksmithing`,
  `engineering`, `alchemy`, `enchanting`, `herbalism`, `mining`,
  `leatherworking`, `tailoring`, `jewelcrafting`, `inscription`, `skinning`)
  with one `professions.<profId>` view, alongside companion modules `fishing`,
  `cooking`, `archaeology`. Overview cards, profession slash commands and
  MapNotes profession pins open the matching module directly (`/wbm <profId>` and
  aliases such as `/wbm bs`); `/wbm professions` opens the overview hub. Every
  profession module has a left expansion rail (Midnight / The War Within /
  Dragonflight) and a right character overview with a shared character filter:
  the top list shows characters by skill progress and the bottom list shows
  characters by recipe progress, conditionally displaying concentration
  (crafting professions), profession tools and accessories when the APIs return
  them. Clicking a character opens its level-3 gathering or crafting detail page
  (skill, concentration and profession tool/accessory cards plus gathering
  records or recipes) with a Back button. The service stores per-expansion
  `skills`, `concentration`, `configs` and `tools` under
  `db.professions[<kind>][profId][expansion][charKey]`, scanning the five
  `GetProfessions` slots and the open profession window's expansion variants
  (`GetChildProfessionInfos`) for concentration/knowledge/spec tabs,
  `GetInventoryItemID("player", slot)` for equipped profession tools and
  accessories, and `GetAllRecipeIDs`/`GetRecipeInfo`/`GetRecipeSchematic` on
  the active variant for compact recipe entries (`recipes` per profession/
  expansion with per-character learned state, recipe name, output item ID and
  compact `reagents` string `itemID:quantity,...` max 8 item slots; scans
  throttled 2 s, capped 600 per scan and 2400 stored entries, learned-only
  schematic lookups); legacy `current` keys resolve to the current expansion.
  `Professions:GetRecipeReagents(recipe)` parses compact reagent strings/tables
  and resolves names through `ReadItemInfo` (fallback `#itemID`). Crafting
  detail pages list recipe materials count in each row, provide recipe name/ID
  search plus a known-only filter, and show the selected recipe's materials in
  a left-side `Recipe Materials / 配方材料` card (up to 5 lines plus `+n`).
  `Professions:GetRecipeUses(itemID)` lazily indexes learned
  recipes by output item for `tooltip.inventory` option `showRecipes`
  (default false, up to 3 `Recipe: Profession · Recipe (Character)` lines,
  shown even when the item has no inventory total).
- Intrusive defaults are opt-in: Action Bars, levelling HUD, Delve helper, world
  map pins, quest tracker glow and Info Bar default off for fresh installs while
  passive tracking/scanning features stay on; existing saved choices are kept.
- Settings render at most two parent/child levels: generated options indent
  under their feature, and option-to-option behavior uses `dependsOn = "<option
  key>"` while `parent` stays the feature/control key (`Registry:BuildControls`
  normalizes sibling references). `Settings/Renderer.lua` evaluates parent and
  `dependsOn` requirements and dims dependent controls while any requirement is
  off; grouped multi-module settings pages show only module-title headers.
- `autointeraction` feature `auto.mailRecipients` (default off) hooks
  `SendMailNameEditBox` via `ctx:HookScript` after activation, `ADDON_LOADED`
  (`Blizzard_MailFrame`) or `MAIL_SHOW`; it suggests up to 8 deduplicated roster
  names from the current realm from `roster:GetEntries()` snapshots, renders a
  `UI:CreatePanel`/`UI:CreateButton` popup, completes via click or Up/Down plus
  Tab/Enter (`SetText` + `HighlightText` + `SetCursorPosition`), hides on exact
  match/focus loss (0.12 s delayed `HasFocus` check)/mail close/disable, and
  stores all state in a module-level table without writing Blizzard frame
  fields or replacing scripts (`WOW-144`).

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

## Scope boundaries and non-goals

- No online account sharing or cross-account messaging. `profiles.sync`
  (text export/import with checksum) is the supported migration/backup path;
  no account-sharing service, chat protocol or remote request queue is built.
- No legacy expansion systems: garrisons/covenant conduits/soulbinds/cipher
  research, talent trees, spellbook matrix, legacy archaeology race matrices or
  wardrobe-set matrices are intentionally not implemented.
- No guild communication framework, remote guild-member gear requests or
  local guild-member roster view (P3, deferred by design; `inventory.guild`
  covers local guild bank snapshots, tabs, quality filter and last visit).
- Agenda covers aggregated snapshots (mail, auctions, lockouts, Great Vault,
  concentration, ready quests) and a lightweight reminder calendar; it does not
  ingest Blizzard in-game calendar events or item timers.
- Tooltip gathering-node counts and generic item-source lookup are not
  fabricated: the client does not expose a reliable world node → item ID or a
  complete item-source database to addons, so those lines are omitted while
  client/API-backed expansion, recipe source/status, storage, bank, hearthstone
  and currency lines remain available.
- No third-party libraries, static Altoholic/DataStore databases or copied
  third-party code/assets are bundled. Authorized RetroRuns/MapNotes/
  ManuscriptsJournal data is scoped by `NOTICE.md`.
