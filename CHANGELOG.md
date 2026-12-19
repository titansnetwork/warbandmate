# Changelog

## Unreleased - 2026-12-20

### Fix unclickable sub-tabs in merged settings groups

- **Reported issue**: after merging tabs into groups, some tab clicks had no
  effect.
- **Root cause**: the merged group's sub-tab callback called nonexistent
  `UI:GetModule(UI.activeTab)` instead of `ns.Registry:GetModule(...)`, so
  clicking any sub-tab inside merged groups (gear views/settings,
  teleport/waypoint views/settings, loot/vendor views/settings) raised an
  error before showing the page.
- **Fix**: resolve the active module through `ns.Registry:GetModule`; added
  regression tests that actually click grouped sub-tab buttons for gear,
  navigation and loot/vendor and assert active module + shown subtab.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 8 -Full`
  (SavedVariables 2026-12-20 00:11:49) showed no Lua errors, `blocked` or
  `forbidden` entries.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261220-001426.zip`); use `/reload` in game.

### Merge Interface/Gameplay tabs into simplified official-style groups

- **Reported issue**: Interface and Gameplay had too many scattered top tabs;
  many pages contained only 3-4 settings yet occupied a whole page. Tabs should
  follow official-style classification with simplified names and grouped
  settings inside one tab, without bringing back page-title sibling tabs.
- **Grouped navigation**: Interface now has 6 simplified tabs (提示信息 /
  动作条 / 单位与姓名板 / 背包与物品 / 地图 / 画面与界面) and Gameplay has 3
  (拾取与商人 / 自动交互 / 导航); sparse categories still use one tab per
  module. Page headers keep only title, description and reset/reload actions.
- **Merged settings pages**: `Settings:RenderModules` combines config-only
  module settings into one scroll with module section headers and existing
  feature-group headers (no per-module sub-tabs). Groups with views (背包与物品,
  拾取与商人, 导航) merge their views into the group page's normal sub-tab bar
  plus one merged `设置` sub-tab. Group reset resets all member modules.
- **Compatibility**: module ids, `/wm <id>` commands, storage slices, view
  modules, search deep links and settings highlighting remain per module;
  `UI:OpenTab(moduleId)` opens its group page and appropriate view/settings
  sub-tab, `UI:OpenSettings(moduleId)` highlights the module's controls.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 6 -Full`
  (SavedVariables 2026-12-19 23:45:51) showed no Lua errors, `blocked` or
  `forbidden` entries.
- **Docs/tests**: updated `UI_STANDARD.md`, `CONTRACT.md`, `TERMINOLOGY.md`,
  `ARCHITECTURE.md`; tests verify group tabs, label fit, shared panels/settings
  controllers, merged control indices, view contexts and no header tabs.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-235903.zip`); use `/reload` in game.

### Trim Vendor module to automation, restock list and settings

- **Reported request**: Loot & Vendor should be automation-focused; remove the
  manual Merchant function (repair gear, sell gray items), remove the Junk
  Items feature/view; keep Restock List, Vendor settings, Recent Loot and Loot
  settings.
- **Vendor cleanup**: removed views `vendor.merchant` and `vendor.junk`,
  features `vendor.repair` and `vendor.sellPoor`, manual repair/sell service
  methods (`RepairAll`, `SellJunk`, `GetJunkCount`, `GetJunkItems`) and their
  commands/helpers. Vendor now exposes only the `补货清单` view plus automatic
  `设置` subtab; `vendor.autoRestock` and `vendor.alerts` settings remain.
  `/wm vendor` now opens the restock list; `/wm vendor restock ...` unchanged.
  Loot module (recent loot + settings) is unchanged.
- **Docs/tests**: updated `ARCHITECTURE.md`; tests now assert removed
  features/views/service methods are gone while restock, auto-restock, alerts,
  Auctionator export and loot views/settings still work.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-234524.zip`); use `/reload` in game.

### Flatten settings navigation: one top tab per module, no page-title tabs

- **Reported issue**: sibling page tabs/switchers added after the page title
  (`小地图 | 世界地图`, `传送 | 路径点`) felt unfriendly; settings pages should
  be organized directly.
- **Navigation cleanup**: every module now gets one top tab in its category
  (including dense `interface` / `gameplay` categories); removed semantic
  page-group bundling (`CATEGORY_GROUPS`), the page-header sibling switcher
  buttons, group memory and `SelectGroup`. Page headers keep only title,
  description and right-side reset/reload actions.
- **Docs/tests**: updated `UI_STANDARD.md`, `CONTRACT.md`, `TERMINOLOGY.md`,
  `ARCHITECTURE.md` and `WOW_API_NOTES.md` (`WOW-045`); tests verify flat
  module tabs, label fit, no `_groupSwitchButtons`, direct tab switching and
  flat search paths.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-234300.zip`); use `/reload` in game.

### Brighten beam and restore quest atlas icons

- **Reported issue**: beam should be a bit brighter; user clarified that the
  yellow question mark is the completed-quest icon and must not be changed.
- **Beam**: raised layer alphas to 0.36/0.30/0.18 (128/80/30 px), keeping the
  corrected top-alpha-0 texture and vertex-alpha pulses.
- **Icons (`WOW-058`)**: reverted the forced marker-pin override; valid atlas
  icons render via `SetAtlas` again (including
  `UI-QuestPoi-QuestBangTurnIn` question mark for completed quests,
  `Quest-In-Progress-Icon-yellow`, `Navigation-Tombstone-Icon`, world quests
  and vignettes). Only an invalid/missing atlas (GetAtlasInfo fails or returns
  non-table / non-positive size) falls back to the shipped marker texture.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-233452.zip`); use `/reload` in game.

### Fix pulse alpha override and vignette question-mark icon fallback

- **Why the last tuning didn't change the picture (`WOW-055`)**: `OnUpdate`
  called `Texture:SetAlpha(0.88..1.0)` on the flare, halos, wisps and sparks,
  which overrides their `SetVertexColor` alpha in the client; all configured
  low alphas were ignored and those layers stayed near full opacity. Pulses
  now modulate `SetVertexColor(r,g,b, baseAlpha * fade)` directly and never
  call `SetAlpha`. Beam lowered to 128/80/30 px @ 0.26/0.22/0.13, wisps to
  32/18 px @ 0.14/0.09; flare/halo/plate values stay at the toned-down budget.
- **Question-mark center icon (`WOW-056`)**: `vignetteID == 0` was treated as
  a real vignette and `VignetteKill` atlas / failed `GetAtlasInfo` calls could
  render `?`; now vignette only when `>0` and uses the shipped
  `waypoint_marker.tga`, and atlas validation requires a table with positive
  width/height or falls back to the shipped marker texture.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-230843.zip`); use `/reload` in game.

### Tone down beam, moving wisps and diamond glow spread

- **Reported issues**: beam became too solid/bright on bright backgrounds,
  the moving wisps were too opaque (large bright blob), and the diamond glow
  spread too far / was too strong.
- **Fixes (`WOW-054`)**: beam layers lowered to 128/80/30 px
  @ 0.32/0.27/0.16 and base flare to 78x36 @ 0.07; moving wisps reduced to
  32/18 px @ 0.08/0.05; `waypoint_plate.tga` regenerated with a shorter outer
  bloom (rim sigma 0.024, outer sigma 0.04, outer alpha 26) and shown at 0.32;
  diamond halos shortened/faded to 52/34 px @ 0.03/0.04.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-224213.zip`); use `/reload` in game.

### Blend moving light points into the waypoint beam

- **Reported issue**: moving light points read as two detached bright white
  orbs above the beam instead of being integrated with the pillar.
- **Fix (`WOW-053`)**: swapped the hard-centered `waypoint_glow.tga` dots for
  wide soft `waypoint_flare.tga` warm wisps tinted with the beam color
  (40/24 px @ 0.18/0.12, no white core); travel is limited to the visible
  pillar section (`12..372 px`) over 4.2 s with a `sin^1.6` fade to 0 at both
  ends. Beam, flare, diamond, icon and footer remain unchanged.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-222211.zip`); use `/reload` in game.

### Strengthen waypoint beam visibility

- **Reported issue**: after restoring the marker icon and moving light dots,
  the user reported everything else was fine but the beam was still too faint.
- **Beam (`WOW-052`)**: regenerated `waypoint_beam.tga`/`waypoint_core.tga`
  with a gentler vertical falloff (`t^1.15`/`t^1.25`, still alpha 0 at top and
  brightest at bottom); beam layers strengthened to 132/84/32 px
  @ 0.44/0.38/0.24. Flare, diamond, marker icon, moving dots and footer
  unchanged.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-220649.zip`); use `/reload` in game.

### Restore waypoint marker icon and moving light points, strengthen beam

- **Reported issues**: latest screenshot showed the diamond marker with no
  center icon, no moving light points, and a beam that was too weak; diamond
  rim/footer were fine.
- **Icon (`WOW-051`)**: `iconImage` had been moved to the `HIGHLIGHT` texture
  layer, which did not render on this plain marker frame; moved it back to the
  last-created `OVERLAY` layer so the shipped `waypoint_marker.tga` / context
  atlas draws above the dark diamond.
- **Moving dots + beam**: restored `beamFX`/`beamPulse` (22 px @ 0.60) and
  `beamSpark` (11 px @ 0.42) using `waypoint_glow.tga` with upward motion and
  beam color tinting; strengthened the corrected soft beam to
  124/76/30 px @ 0.30/0.26/0.16 while retaining top alpha 0 orientation.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-215245.zip`); use `/reload` in game.

### Soften waypoint beam and preserve active scenario-task tracking on login

- **Reported issues**: first screenshot showed a hard thin vertical line with
  two isolated bright orbs; the follow-up screenshot showed a wide pink-white
  curtain with a hard rectangular top edge (`WOW-050`). The TGA generator used
  the wrong vertical orientation for bottom-up TGAs, putting bright alpha at
  the top edge, and the widened layers were too strong on bright backgrounds.
  Map scenario tasks could also lose tracking because entering the world
  applied the saved waypoint over the active supertracked scenario task.
- **Beam (`WOW-048`, `WOW-050`)**: fixed bottom-up TGA generation so
  `waypoint_beam.tga`/`waypoint_core.tga` have alpha 0 on the top row and
  brightest at the bottom; layers now use 110/68/24 px @ 0.18/0.16/0.08, base
  flare 90x42 @ 0.10, icon halos 64/40 px @ 0.05/0.06 and plate @ 0.42.
  Removed `beamFX`, `beamPulse` and `beamSpark` orb layers (and tint/update
  code) so the beam is a clean soft column; `OnUpdate` still pulses flare/halo.
- **Scenario tracking (`WOW-049`)**: `ApplyTrackedPin` now checks priority
  supertracking type, supertracked quest ID and `GetSuperTrackedContent`; if
  a scenario task / world quest / map pin is active it skips setting the saved
  waypoint (`false, "supertracked"`) so `PLAYER_ENTERING_WORLD` cannot replace
  the user's map tracking.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-19 21:24:28) showed no Lua errors, `blocked` or
  `forbidden` entries.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-214747.zip`); use `/reload` in game.

### Keep waypoint diamond readable at long range and replace missing icon fallback

- **Reported issue**: at 4413 yd the marker base rendered as a saturated white
  bloom that completely hid the diamond, with a `?` icon in the center.
- **Glow budget**: beam layers lowered to 160/96/40 px @ 0.16/0.20/0.28,
  base bloom to 96x46 @ 0.16 at the `+21` anchor, moving dots to
  0.55/0.40, and icon halos to 76/52 px @ 0.10/0.12.
- **Diamond visibility (`WOW-047`)**: icon halos moved to the `BACKGROUND`
  draw layer so the opaque dark diamond fill always renders above them;
  regenerated `waypoint_plate.tga` with alpha 0 across the interior and all
  edges (beveled rim only) and display it at 40 px @ 0.50 on the `OVERLAY`
  layer; icon image moved to `HIGHLIGHT`.
- **Default icon**: added shipped 64x64 `media/waypoint_marker.tga` (map pin)
  and use it as the default context icon and invalid-atlas fallback instead
  of an external icon path that could render as a question mark.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-19 20:18:05) showed no Lua errors, `blocked` or
  `forbidden` entries.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass, with regression assertions for plate transparency/rim, icon
  draw layers, shipped default texture and new glow sizes/alphas. Updated
  `docs/v2/COMPONENTS.md` and `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-202210.zip`); use `/reload` in game.

### Widen waypoint beam and fix diamond halo size/position

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-19 18:04:32) showed only `perf:memory` /
  `perf:event` diagnostics threshold entries with no Lua errors, `blocked` or
  `forbidden` entries.
- **Beam width**: widened the layered additive pillar from 104/60/30 px
  @ 0.22/0.16/0.38 to 160/96/40 px @ 0.22/0.26/0.36, keeping the smooth
  upward fade and 500 px height / `-25` bottom offset; the core stays
  translucent so the wider pillar does not bloom back into white.
- **Diamond glow**: regenerated `waypoint_flare.tga` as a 128x128 circular
  soft-glow with alpha falling smoothly to exactly 0 on every edge (the old
  texture had nonzero alpha at the left/right edges, which rendered with
  `ADD` as a hard rectangular patch). The beam bloom is now 104x56 instead of
  118x62 and centered 21 px above the beam bottom (marker y = -4) instead of
  17 px below the diamond into the footer text; the centered diamond halo
  layers are 88/64 px @ 0.18/0.23.
- **Verification**: `python scripts\check_v2.py` passes (67 Lua files) and
  `lua tests\v2\run.lua` reports 67/67 passed, including assertions for the
  new beam/flare/halo dimensions, bloom anchor, and zero-alpha flare edges.
  Recorded as `WOW-046` in `docs/v2/WOW_API_NOTES.md` and updated
  `docs/v2/COMPONENTS.md`.
- **Deployment**: deployed with `tools\deploy.ps1`, backup
  `backups\AddOns-20261219-181809.zip`; use `/reload` in game and verify the
  wider pillar and centered diamond halo.

### Fix remaining memory sawtooth and ADDON_LOADED perf log entries

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 60 -Full`
  (SavedVariables 2026-12-19 18:04:32) now had only 5 entries: four
  `perf:memory` growth entries (`luaKB=184–196MB`, `deltaKB=49–59MB`,
  `addonKB=20–34MB`) from the GC sawtooth re-lowering `memoryBaselineKB`, and
  `perf:event ADDON_LOADED gearlv.itemOverlay handlerMs=20.45` when
  `Blizzard_AuctionHouseUI` loaded. No Lua errors, `blocked`/`forbidden`
  entries, list/collection/build/slice logs (previous fixes worked; addon
  memory dropped to ~34MB total).
- **Memory diagnostics (`WOW-043`)**: `memoryBaselineKB` is now high-water only
  (not lowered when GC dips), rebased only after a logged growth breach;
  default growth threshold raised to 96MB while absolute 256MB keeps the 8MB
  re-arm.
- **`gearlv.itemOverlay` (`WOW-044`)**: `ADDON_LOADED` no longer synchronously
  runs `SyncItemOverlay`/full `RefreshNativeOverlay`; matching Blizzard addons
  map to scoped categories (`auction`/`bank`/`other`/`flyout`/`bag`) and defer
  through `RequestRefresh(categories)` (0.2s debounce).
- **Verification**: `python scripts\check_v2.py` passes (67 Lua files) and
  `lua tests\v2\run.lua` reports 67/67 passed; updated
  `docs/v2/ARCHITECTURE.md` and `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-181607.zip`); use `/reload` and re-check the log.

### Restore grouped page header switchers (Waypoint page access)

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-19 18:04:32) showed only `perf:memory` /
  `perf:event` diagnostics threshold entries with no Lua errors, `blocked` or
  `forbidden` entries.
- **Navigation group / Waypoint page hidden**: `UI:AddPageHeader` created the
  right-side header toolbar via a single TOPRIGHT point and `SetHeight(22)`
  without setting width, leaving its width at `0`. In the live client the
  child buttons anchored to the toolbar's RIGHT edge (the grouped page
  sibling switcher `传送`/`路径点`, plus conditional reload/reset actions) did
  not render, so clicking `导航` only showed `传送` and the `路径点` page was
  unreachable. The toolbar now gets an explicit header-sized rect
  (`SetSize(headerWidth, height)`), restoring the sibling switchers in all
  grouped pages and the conditional header actions.
- **Verification**: `python scripts\check_v2.py` passes (67 Lua files) and
  `lua tests\v2\run.lua` reports 67/67 passed, including assertions that the
  header toolbar has non-zero header-sized width and that navigation
  `传送`/`路径点` switcher buttons are shown. Recorded as `WOW-045` in
  `docs/v2/WOW_API_NOTES.md` (also repaired the encoding of `WOW-043`/`WOW-044`).
- **Deployment**: deployed with `tools\deploy.ps1`, backup
  `backups\AddOns-20261219-180938.zip`; use `/reload` in game and verify the
  `导航` page header shows `传送`/`路径点` switcher buttons.

### Fix collection catalog loading, transmog metadata and overview target layout

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-19 17:16:31) showed only diagnostics
  `perf:memory`/`perf:frame` entries with no Lua errors, `blocked` or
  `forbidden` entries.
- **Catalog stuck on “Reading collection data…”**: `UI:CreateList` in
  `virtual = true` mode called `scroll:SetScript("OnScroll", ...)`, but
  `ScrollFrame` has no `OnScroll` handler in the retail client (valid handlers
  include `OnVerticalScroll` / `OnHorizontalScroll` / `OnScrollRangeChanged`).
  The client raised `bad argument #2 to 'SetScript' (Usage:
  self:SetScript("scriptType", [function]))` during `CreateCatalog`, leaving
  only the filter bar + default empty label and a hidden red “构建页面失败” error
  behind the controls. Virtual lists now bind `OnVerticalScroll`, so the
  catalog finishes loading and rebinds pooled rows while scrolling.
- **Transmog names/icons/tooltips**: appearance source metadata was read only
  from `GetAppearanceSources` fields; sources without usable
  `itemID`/`name`/`icon` produced `幻化 #<visualID>` rows, question-mark icons
  and a “未知物品” icon tooltip. Representative sources are now hydrated via
  `GetAppearanceSourceInfo(sourceID)` (parsing `itemLink` for item ID/name and
  reading `icon`/`sourceType`/`isCollected`), with `GetSourceItemID` /
  `C_Transmog.GetItemIDForSource` fallbacks; `Data.Item` accepts numeric
  `itemTexture` fileIDs, and `Data.Transmog(0, extra)` keeps the supplied
  name/icon instead of falling back to “未知物品”.
- **Overview target count / catalog clear button**: the “我的目标” count label
  (`x = -108`) overlapped the 100px “随机未收集” button, clipping the count to
  “1 个目…”; moved to `x = -128`. The catalog “×” clear button was only 22px
  wide with 10px label insets, clipping its glyph; widened to 30px.
- **Verification**: `python scripts\check_v2.py` passes (67 Lua files) and
  `lua tests\v2\run.lua` reports 67/67 passed, including strict `SetText`
  string validation, virtual-list `OnVerticalScroll` binding, minimal-source
  transmog hydration, numeric icon fileID and overview target layout checks.
  Updated `docs/v2/WOW_API_NOTES.md` (`WOW-043`, `WOW-044`) and
  `docs/v2/COMPONENTS.md`.
- **Deployment**: deployed with `tools\deploy.ps1`, backup
  `backups\AddOns-20261219-180212.zip`; use `/reload` in game and re-check the
  runtime log after SavedVariables flushes.

### Fix collection/inventory perf log jank, memory and virtualized lists

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 40 -Full`
  (SavedVariables 17:16:31) captured new perf entries: `perf:list`
  `inventory.search` 1161 rows `virtual=false` taking 66–322 ms,
  `collection.recent` 200 rows `virtual=false` 59 ms, `perf:collection.build`
  20.3 s / `maxSliceMs=1648.6` on 41,587 transmog entries,
  `perf:collection.slice` snapshot 226 ms and addon memory 118 MB
  (`perf:memory addonKB=141084`). No Lua errors or `blocked` entries.
- **Virtual lists**: switched `inventory.search`, `collection.recent` and
  `collection.targets` to `virtual = true` (`overscan` 4/3/3), fixing the
  multi-hundred-ms `SetData` spikes and pooled-row memory.
- **Collection memory/build (`WOW-042`)**: removed retained per-entry
  `searchBlob` strings and derived search labels through cached tables; trimmed
  empty entry fields and duplicate fields (`sourceType`/`expansionOrder`);
  capped item metadata/expansion caches at 4096 and cleared item caches after
  each build; replaced result-table `Pcall`/temporary source tables with
  fixed-return `pcall` helpers; added fast paths in `CleanText`/`ToNumber`;
  transmog entries now check the slice budget every entry and yield every 8.
- **Snapshot slices**: v2 ID encoding uses chunked encounter-order absolute IDs
  (512 per chunk with yields) while still decoding legacy delta strings; both
  snapshot encode/decode and loops check the per-frame slice budget. Background
  full-build total threshold raised to 15 s while the 25 ms slice threshold
  stays strict.
- **Verification**: `python scripts\check_v2.py` passes (67 Lua files) and
  `lua tests\v2\run.lua` reports 67/67 passed; updated
  `docs/v2/ARCHITECTURE.md`, `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-174850.zip`); use `/reload` in game and re-check the
  log after SavedVariables flush.

### Fix macro catalog row overlap and stacked macro details

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-19 16:54:42) showed only diagnostics
  `perf:memory`/`perf:frame` threshold entries, with no Lua errors,
  `blocked` or `forbidden` entries.
- **Macro catalog rows**: two-line list rows used a 30 px pitch with the name
  at -3 and summary at -16, so Chinese name/description glyphs touched and read
  as overlapping. Rows now use `Style.sizes.rowPitchDouble` (46 px) with the
  name at -7 and summary at -25, and the summary shows the localized category +
  macro description instead of a noisy raw command preview.
- **Macro catalog detail panel**: fixed y offsets (-58/-78 body, -148/-168
  usable-by, -206/-226 notes, -270/-290 macro name) assumed a four-line macro
  body; a six-line burst macro overflowed into and overlapped "适用范围",
  "备注" and the macro name. Detail content now scrolls above the pinned
  Copy/Create footer and stacks title, description, body, usable-by, notes and
  macro name using measured label heights (`GetStringHeight` with
  `EstimateTextLines`/explicit newline fallback); the macro body sits in a
  dynamic inset box and long `/run` command lines wrap and expand it.
- **Macro list tab**: two-line rows use the same 46 px pitch and -7/-25 label
  offsets so names and body previews no longer crowd each other.
- **Verification**: `python scripts\check_v2.py` passes (67 Lua files) and
  `lua tests\v2\run.lua` reports 67/67 passed, including a regression test
  covering macro catalog/macro list row spacing, multiline detail stacking
  and long wrapped commands.
- **Deployment**: deployed with `tools\deploy.ps1`, backup
  `backups\AddOns-20261219-172015.zip`; use `/reload` in game.

### Stop diagnostics log spam and clean legacy perf entries

- **Log findings**: latest log showed repeated `perf:memory luaKB=175–196MB
  deltaKB=50–71MB` entries every minute (cooldown 60s, ring filling with
  `suppressed` counts) plus `perf:frame` 121–159ms hitches whose last addon
  handler was only 0.0–2.2ms, and old `perf:*` entries from before `perfLog`
  split still mixed into `errors`.
- **Memory diagnostics**: growth baseline now rebases to current Lua heap after
  a logged growth breach and follows a lower floor; absolute 256MB threshold
  logs once per crossing with an 8MB re-arm margin.
- **Frame diagnostics**: 100–500ms frame hitches only log when a recent addon
  event/timer used >=5ms in the last second; >=500ms frames always log and
  include `workMs`.
- **Legacy cleanup (`WOW-041`)**: `Storage:Init` removes `perf:*` entries from
  `errors` and performs a one-time `diagnosticsLogVersion = 2` migration that
  clears noisy persisted `perfLog` entries from older builds.
- **Verification**: `python scripts\check_v2.py` passes (67 Lua files) and
  `lua tests\v2\run.lua` reports 66/66 passed; updated
  `docs/v2/ARCHITECTURE.md` and `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-171623.zip`); use `/reload` in game, then re-check
  `tools\Get-WarbandMateLog.ps1` after SavedVariables flush.

### Fix over-bright waypoint beam, marker icon fallback and emblem corners

- **Screenshot fixes**: the previous waypoint beacon layered 132/74/54 px
  additive layers at 0.58/0.42/0.78 plus a full-height non-fading `REPEAT`
  wave at 0.78 and a 156×88 flare at 0.82, which saturated to a white column
  with a hard top edge and visible rectangular boundaries. The marker now
  uses only upward-fading `waypoint_beam.tga`/`waypoint_core.tga` layers:
  104/60 px @ 0.22/0.16 and 30 px core @ 0.38, a 118×62 base flare @ 0.32,
  76/56 px icon halos @ 0.18/0.24 and a 34 px diamond plate @ 0.62; the
  non-fading wave layer and unused `waypoint_wave.tga` were removed.
- **Marker context icon**: default context icon now uses the built-in
  `Interface\Icons\INV_Misc_Map_01` texture at 20 px instead of an atlas that
  can render the missing-icon question mark; atlas paths are validated with
  `C_Texture.GetAtlasInfo` and fall back to the map texture when absent.
- **Emblem corners**: restored the four solid gold right-angle corner tabs on
  `icon_minimap.tga` and `icon_portrait.tga` (64×64 / 128×128 32-bit TGA) so
  the complete medallion renders inside the circular minimap mask and
  portrait mask.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-19 16:54:42) showed only diagnostics
  `perf:memory`/`perf:frame` threshold entries with no Lua errors, `blocked`
  or `forbidden` entries from the installed v2.0.0 build.
- **Verification**: `python scripts\check_v2.py` passes (67 Lua files) and
  `lua tests\v2\run.lua` reports 66/66 passed; updated `docs/v2/COMPONENTS.md`
  and `docs/v2/WOW_API_NOTES.md` (`WOW-040`).
- **Deployment**: deployed via `tools\deploy.ps1` with backup
  `backups\AddOns-20261219-170922.zip`; use `/reload` in game.

### Eliminate bag-open stutter from item-level overlay

- **Root cause**: opening bags triggered `ContainerFrame` `OnShow`,
  `BAG_UPDATE_DELAYED`, and many `SetItemButtonQuality/Texture/Count` hooks;
  `UI/ItemLevel.lua` scheduled a full `RefreshNativeOverlay()` every 50 ms,
  and `BagSkin:Apply()` scanned all bag frames/buttons even while disabled.
- **Fixes**: button hooks enqueue only changed buttons, drained in a
  3 ms/frame queue (`ScheduleButtonQueue`); container hooks schedule
  category-scoped refreshes with a 0.2 s coalesced timer; non-force category
  refreshes only process dirty buttons; `BagSkin:Apply()` returns immediately
  when disabled with no leftover state.
- **Verification**: `python scripts\check_v2.py` passes (67 files) and
  `lua tests\v2\run.lua` reports 66/66 passed; deployed with backup
  `backups\AddOns-20261219-163018.zip`.

### Rebuild waypoint beam from pre-refactor layered beacon effect

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`;
  SavedVariables was `2026-12-19 16:00:15` showing only threshold performance
  entries from the diagnostics build and historical `blocked` records, with no
  Lua errors from the marker.
- **Legacy reference**: inspected `legacy/addons/WarbandMate_Waypoint` (1.0.x,
  before the v2 rewrite): wide feathered `beam_glow` fading strongly upward,
  narrow `beam_core`, seamless vertical-scrolling `beam_wave` streak texture
  (`REPEAT` + moving V texcoord), elliptical `beam_flare` ground bloom and a
  beveled `beacon_plate` diamond rim. Rebuilt equivalent effects with freshly
  generated TGA textures inspired by those profiles (no copied assets).
- **Beam layers (`WOW-039`)**: generated `waypoint_beam.tga` (128×512 wide
  feathered glow, bright base fading upward), `waypoint_core.tga` (64×512
  narrow warm core), `waypoint_wave.tga` (64×512 seamless tileable upward
  shimmer streaks), `waypoint_flare.tga` (128×128 elliptical bloom) and
  `waypoint_plate.tga` (128×128 beveled diamond rim); removed the temporary
  `waypoint_diamond_glow.tga`. Marker uses 132/74 px glow/outer layers
  @ 0.58/0.42 plus 54 px core @ 0.78, vertically scrolling 64 px wave layer
  @ 0.78 with `CLAMP`/`REPEAT`, 156×88 base flare @ 0.82, two 24/12 px round
  moving dots @ 1.0/0.82, 92/70 px flare halos @ 0.36/0.50 and 40 px additive
  beveled diamond plate @ 0.95; `SetBeamColor` recolors every layer.
- **Tests/docs**: updated waypoint visual regression for the five generated
  textures, layer widths/alphas, REPEAT wave and scrolling texcoord, flare,
  plate and color tinting; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md` (`WOW-039`). `python scripts\check_v2.py` passes
  67 Lua files and `lua tests\v2\run.lua` reports 66/66 passed.
- **Deployment**: deployed via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-162716.zip`. Use `/reload` and verify the upward-fading layered beam,
  scrolling shimmer/points and beveled diamond ground glow.

### Fix P0-P3 performance hotspots and harden diagnostics

- **Runtime log check**: read `2026-12-19 16:00:15` log (22 `perf:*`
  entries) and fixed the captured P0–P3 issues.
- **P0 `gearlv.itemOverlay`**: debounce refresh events (0.2 s coalesced flush),
  scope native refresh by category (`bag`/`bank`/`merchant`/`other`/`auction`/
  `flyout`), update only matching buttons on `ITEM_DATA_LOAD_RESULT`, and cache
  normalized button categories in `UI/ItemLevel.lua`.
- **P0 `actionbars.shortHotkeys`**: cache shortened keybind strings and debounce
  `ACTIONBAR_SLOT_CHANGED` / `PLAYER_ENTERING_WORLD` / `PLAYER_REGEN_ENABLED`
  refreshes (0.1 s) while keeping `UPDATE_BINDINGS` immediate.
- **P1 diagnostics**: perf entries now live in a separate
  `WandbandMateDB.perfLog` ring (50 entries) so `errors` is not evicted;
  `tools\Get-WarbandMateLog.ps1` merges both logs; `/wm perf log|clear` added;
  frame spikes get a 10 s login/enter-world grace period; memory thresholds use
  Lua heap 256 MB / growth 48 MB and add per-addon memory breakdown.
- **P2 collection**: auto-build delayed 2 s → 15 s; loops check a 3.5 ms slice
  budget; snapshot encoding/decoding moved into the build coroutine in chunks
  (no single 51 ms frame), drops the entryByID map and decodes old known IDs
  only on version change; `EncodeIDs` fast-paths sorted IDs.
- **P2 transmog fix**: `GetCategoryAppearances` returns info objects
  (`visualID`/`isCollected`), `GetAllAppearanceSources` returns
  `itemModifiedAppearanceIDs`; handle both via `GetAppearanceSources` /
  `GetAppearanceSourceInfo` and support `Enum.TransmogSource` too.
- **P3 tests/docs**: updated collection stub fixtures to retail transmog shape,
  added debounced slot-change coverage and diagnostics separate-log assertions;
  documented `WOW-036` and `WOW-037`.

### Remove extra square frame from pinpoint mode

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`;
  SavedVariables was `2026-12-19 15:55:54` with only the previously triaged
  historical `blocked` entries (WindowMove handle guard and window/scroll
  combat deferral); no new v2 Lua errors.
- **Pinpoint mode cleanup**: removed the 60×60 square focus border from the
  waypoint marker's pinpoint mode; below `pinpointDistance` the beam still
  hides and the diamond icon with name/distance/detail line remains, but no
  extra square frame is drawn. Removed the obsolete `pinpointStyle` option
  and `SetPinpointStyle`/`SetPinpointShown` component APIs.
- **Tests/docs**: removed square-frame assertions/style switching tests and
  added regression checks that no extra pinpoint frame is created; updated
  `docs/v2/COMPONENTS.md`. `python scripts\check_v2.py` passes 67 Lua files and
  `lua tests\v2\run.lua` reports 66/66 passed.
- **Deployment**: deployed via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-155930.zip`. Use `/reload` and verify close-range marker shows only the
  diamond icon and text without the square border.

### Soften waypoint beam column and fix collection catalog startup

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 30 -Full`;
  SavedVariables was `2026-12-19 15:47:16` and only contained the historical
  `blocked` entries (WindowMove handle guard and window/scroll combat deferral);
  no new logged v2 Lua errors. The catalog page's red `SetText` message is
  surfaced by the host page `pcall` error label rather than the error log.
- **Collection catalog fix (`WOW-038`)**: wrapped dynamic text writes in
  `Modules/Collection.lua` with a safe `TextValue` string coercion helper and
  hardened the shared dropdown/badge `SetText` wrappers, so building-state
  progress text and saved/API values cannot trigger
  `bad argument #2 to 'SetText' (Usage: self:SetText([string]))` and abort page
  creation.
- **Collection settings hint removed**: deleted the `数据` info hint block
  (`Collection data is read directly...`) from the collection settings
  controls; refresh/clear buttons remain.
- **Waypoint beam redesign (`WOW-037`)**: replaced the tapered spire texture
  with a full-width soft light-column TGA (feathered sides, smooth dissolving
  top, slight base fade) so it reads as a glowing pillar instead of a sharp
  horn. Widened/brightened layers to 150/86/34 px @ 0.22/0.42/0.78; icon halos
  to 96/72 px @ 0.28/0.40; reduced diamond border/fill to 26/24 px and context
  icon to 28 px.
- **Tests/docs**: updated waypoint visual assertions and collection view
  checks; updated `docs/v2/COMPONENTS.md` and `docs/v2/WOW_API_NOTES.md`
  (`WOW-037`, `WOW-038`). `python scripts\check_v2.py` passes 67 Lua files and
  `lua tests\v2\run.lua` reports 66/66 passed.
- **Deployment**: deployed mirrored addon files via `tools\deploy.ps1`;
  backup saved as `backups\AddOns-20261219-155703.zip`. Use `/reload` and verify the soft pillar
  beam/halo plus collection catalog filters and settings hint removal.

### Strengthen waypoint glow, add custom glow color and fix distance modes

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`;
  SavedVariables was `2026-12-19 15:25:33` with only the previously triaged
  historical `blocked` entries (WindowMove handle guard, window hide/scroll
  combat deferral) and no new v2 Lua errors.
- **Beam and glow**: widened and brightened the generated spire layers from
  84/52/18 px @ 0.14/0.30/0.55 to 120/72/28 px @ 0.18/0.38/0.68 while keeping
  the 500 px height and `-25` bottom offset; moving points grew to 24/12 px
  @ 0.92/0.68 and icon halos to 76/58 px @ 0.20/0.30.
- **Custom glow color**: added `beamColor` hex input option (default
  `#FFF1B4`, validated `#RRGGBB`/`RRGGBB`) plus `frame:SetBeamColor(value)`,
  recoloring beam layers, moving points and icon halos live.
- **Footer text**: reduced name and distance to 10 px and detail to 9 px
  (compact 32/44 px footer heights, y `0/-12/-24`), matching host small UI text
  instead of the oversized 12 px look.
- **Distance modes (`WOW-036`)**: aligned with WaypointUI thresholds —
  `pinpointDistance` now defaults to 325 yd (range 50-500, old saved 30 yd
  default migrates once to 325) and new `hideDistance` defaults to 25 yd
  (range 1-100). `> pinpointDistance` uses beam waypoint mode; between the
  thresholds uses pinpoint mode (beam hidden, target frame + detail line
  shown); `<= hideDistance` hides the custom marker and restores Blizzard's
  native arrow. `showPinpoint=false` keeps beam mode outside the hide range.
- **Localization**: added English/Chinese labels for the new options and
  repaired the previously corrupted Chinese option and `/way` command strings.
- **Tests/docs**: expanded waypoint regression for beam sizes/alphas, glow
  color apply/invalid fallback, footer font sizes/heights, waypoint/pinpoint/
  hidden transitions, live threshold changes, native arrow restore and legacy
  `30 -> 325` migration; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md` (`WOW-036`). Clean HEAD+changes check passes 64
  Lua static checks and 62/62 runtime tests.
- **Deployment**: mirrored from the clean HEAD+changes worktree via
  `tools\deploy.ps1` (excluding unrelated working-tree edits); backup saved as
  `backups\AddOns-20261219-153603.zip`. Use `/reload` and verify the wider glow, custom color,
  smaller footer, mid-range pinpoint mode (no beam) and <=25 yd hide behavior.

### Add threshold-based in-game performance diagnostics

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 4 -Full`;
  SavedVariables was `2026-12-19 15:25:33` with only the previously triaged
  historical `blocked` entries (old loaded line numbers); no new Lua errors.
  Use `/reload` after deployment and re-check the log for new `perf:*` or
  error entries.
- **New service**: `Core/Diagnostics.lua` (`diagnostics` v1) hooks the host
  event frame `OnUpdate`, `Runtime:DispatchEvent`, feature timer/ticker
  callbacks, `CreateList:SetData` and collection build/query/snapshot paths.
- **Threshold logging**: breaches are written to the existing runtime log as
  `perf:frame`, `perf:event`, `perf:timer`, `perf:list`,
  `perf:collection.slice`, `perf:collection.build`,
  `perf:collection.query`, `perf:snapshot` or `perf:memory` entries; per-key
  60 s cooldown and 30 logs/session cap prevent flooding, with suppressed
  counts appended to the next entry. `ErrorLog` now records `time`,
  `interface` and `inCombat` so `tools\Get-WarbandMateLog.ps1` prints useful
  context for both errors and performance logs.
- **Thresholds**: frame 100 ms (ignore >2 s loading/suspend stalls), event and
  timer 12 ms, list SetData 20 ms or non-virtual list >=300 entries,
  collection slice 25 ms, query 30 ms, snapshot 50 ms, build 5000 ms, Lua heap
  64 MB / growth 24 MB, addon memory 64 MB; `/wm perf [status|reset]` shows or
  resets counters. Logging uses `debugprofilestop`, `collectgarbage("count")`
  and guarded addon memory APIs.
- **Tests/docs**: added `diagnostics logs threshold breaches with cooldown and
  reset`; static checks pass and all 66 runtime tests pass; documented in
  `WOW_API_NOTES.md` (`WOW-035`) and `ARCHITECTURE.md`.

### Show complete emblem inside portrait and minimap circles

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 5 -Full`;
  SavedVariables was `2026-12-19 15:00:43` with only the previously triaged
  historical `blocked` entries and no new Lua errors.
- **Complete emblem in circular contexts**: replaced the cropped portrait view
  and circle-only minimap icon with dedicated pre-composed assets so the full
  emblem (gold circle plus four square corner tabs) is visible inside both
  circles.
  - `addons/WarbandMate/media/icon_portrait.tga` (128?128 32-bit TGA): complete
    emblem scaled to 0.88 and centered at y=59.871 to compensate for the native
    58 px `CircleMask` sitting 2 px above the 62 px portrait texture center;
    leaves ~3.7 px margin inside the portrait circle. `UI/Window.lua` switches
    to this asset with full `0..1` sampling instead of cropping `icon.tga`.
  - `addons/WarbandMate/media/icon_minimap.tga` (64?64 32-bit TGA): rebuilt with
    the complete emblem (27 px gold circle rim, 22 px warm-charcoal interior,
    42.7 px square block exposing four corner tabs at radius 30.2 px, bold 37?23
    px `WM`). `SuiteSetup` raises minimap `iconSize` from 18 to 22 with full
    `0..1` texture coordinates so the complete badge fits inside the circular
    mask and stays legible.
- **Tests/docs**: updated portrait/minimap regressions, `COMPONENTS.md` and
  `WOW_API_NOTES.md` (`WOW-034`). Clean HEAD check passes 64 Lua static checks
  and 62/62 runtime tests.
- **Deployment**: mirrored from clean HEAD+changes staging via
  `tools\deploy.ps1` (excluding unrelated working-tree edits); backup saved as
  `backups\AddOns-20261219-150900.zip`. Use `/reload` to verify the full emblem
  appears centered inside both circles.

### Add Collection catalog module and client API collection service

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 6 -Full`
  before edits and again before finishing; SavedVariables is `2026-12-19
  14:47:52` with only the previously triaged historical `blocked` entries
  (stacks reference line numbers from an older loaded chunk). Current source
  already defers move-handle creation, window hide and scroll mutations during
  combat (`window and scroll mutations defer during combat`, `window move
  creation defers while in combat` tests pass). No new errors are logged; after
  deployment run `/reload` in game and re-check the log.
- **New module**: added `collection` in the `character` category with
  `collection.overview` (overall/category progress, recent acquisitions,
  pinned targets, random missing suggestion) and `collection.catalog` (unified
  mount/pet/toy/transmog list with search, type/expansion/source/status/sort
  filters, target buttons, native preview tooltips), plus automatic settings
  page. Settings feature `collection.history` tracks compact snapshots with
  `includeTransmog` and opt-in `notify`; controls refresh data and clear recent
  history with confirmation.
- **Data service**: added `Core/Collection.lua` (`collection` service v1).
  Reads mounts, pets, toys and transmog appearances directly from client APIs
  with chunked coroutine building (~4ms budget), debounced collection events,
  source-type normalization, appearance-level transmog aggregation, bounded
  pet species probing, delta-encoded known/collected snapshots and up to 200
  recent entries under `WarbandMateDB.data.collection`; first run establishes
  a silent baseline and interface/build changes derive “new this build” IDs.
- **API fixes**: corrected `Data.Toy` to use `C_ToyBox.IsToyOwned` and the real
  `GetToyInfo` signature (`itemQuality` is the 6th return), corrected
  `Data.Mount` and tooltip collection status to read the retail 13-value
  `GetMountInfoByID` result (`isCollected` at field 11 instead of the trailing
  `isSteadyFlight`).
- **Tests/docs**: added collection fixtures/APIs to `tests/v2/stub.lua` and
  catalog/filter/snapshot/target/UI/feature tests to `tests/v2/run.lua`;
  updated `docs/v2/TERMINOLOGY.md`, `docs/v2/ARCHITECTURE.md` and
  `docs/v2/WOW_API_NOTES.md` (`WOW-030`..`WOW-033`). Static checks pass and
  all 64 runtime tests pass.
- **Performance fix (catalog freeze)**: the first catalog build used the
  regular `CreateList`, which creates one row frame per entry; a full
  mount/pet/toy/transmog catalog (thousands of rows) caused a client freeze.
  Added a virtualized mode to `CreateList` (`virtual = true`, pooled visible
  rows + overscan rebound on scroll) and switched `collection.catalog` to it;
  also lowered builder yield intervals for mounts/toys/transmog, precomputed
  name/expansion sort keys, and added the virtual list regression test.
- **Deployment**: mirrored host files to `Interface/AddOns` with
  `tools\deploy.ps1`; use `/reload` in game to load the new module and verify
  the log.

### Center portrait medallion in native mask and minimap button on rim line

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 6 -Full`;
  SavedVariables was `2026-12-19 14:47:52` with only the previously triaged
  historical `blocked` entries and no new Lua errors.
- **Root cause**: the icon textures themselves are pixel-centered, but the
  native 58 px `CircleMask` in `PortraitFrameTemplate` is shifted 2 px upward
  inside the 62 px portrait texture (`0..58` vs `0..62`), so a symmetric crop
  showed the medallion 2 px low; `SuiteSetup` still used a 2 px outward
  `MINIMAP_EDGE_OFFSET`, so the minimap button center sat 2 px outside the rim
  instead of directly on the border line.
- **Fixes**: portrait texture coordinates now use `0.08..0.92` horizontally
  and `0.1071..0.9471` vertically (shifted by `2/62*0.84 = 0.0271` in texture
  space) to align the gold ring concentrically with the circular mask;
  `MINIMAP_EDGE_OFFSET` changed from `2` to `0` so the minimap button center
  sits exactly on the minimap rim. Updated tests and docs
  (`COMPONENTS.md`, `WOW_API_NOTES.md` `WOW-029`).
- **Verification**: clean HEAD tests pass 64 Lua static checks and 62/62
  runtime tests; deployment mirrored from clean staging via `tools\deploy.ps1`
  (excluding unrelated working-tree edits); backup saved as
  `backups\AddOns-20261219-145558.zip`. Use `/reload` to verify both icons are
  centered.

### Replace star-shaped waypoint effects with smooth spire/glow textures

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 8 -Full`
  before edits; SavedVariables was `2026-12-19 14:47:52` with only the
  previously triaged historical `blocked` entries and no new Lua errors.
- **Root cause**: `Interface\Cooldown\star4` is a four-point sparkle texture,
  not a smooth radial glow. Using it for the whole icon halo produced four rays
  around the diamond, cropping its top half for the beam caused a split top, and
  using it for the travelling points created star sparkles instead of light
  dots.
- **Generated textures**: added procedural white-alpha assets
  `addons/WarbandMate/media/waypoint_beam.tga` (64×256, wide feathered base
  tapering continuously to one pointed top) and
  `addons/WarbandMate/media/waypoint_glow.tga` (64×64, round radial soft glow).
- **Beam and light points**: beam now uses full `0..1` texture sampling on
  `waypoint_beam.tga` in three ADD layers (84 px glow @ 0.14, 52 px outer
  @ 0.30, 18 px core @ 0.55; height 500, bottom `-25`), removing half-crop
  forking and reducing close-range overexposure. `beamPulse` (18 px) and
  `beamSpark` (9 px) travel bottom-to-top over 2.8 s using round
  `waypoint_glow.tga`.
- **Icon halo and close-range frame**: icon glow layers (58/46 px) now use the
  round radial texture instead of `star4`; close-range pinpoint frame tightened
  from 72×72/2 px edges to 60×60 with 1 px edges, 12 px corner brackets and 5%
  fill, with gentler alpha pulse (0.72 ± 0.20).
- **Docs/tests**: updated `docs/v2/COMPONENTS.md` and `WOW_API_NOTES.md`
  (`WOW-028`); updated waypoint regressions for new texture paths, full
  sampling, nested beam widths, round moving points, 60 px pinpoint size and
  1 px frame. `python scripts\check_v2.py` passes (64 Lua files) and clean-check
  `lua tests\v2\run.lua` reports 62/62 passed.
- **Deployment**: mirrored from a clean HEAD+changes staging tree via
  `tools\deploy.ps1` (excluding unrelated working-tree edits); backup saved as
  `backups\AddOns-20261219-145241.zip`. Use `/reload` and verify the beam,
  moving light dots and close-range marker.

### Fix portrait scaling and add dedicated 64px minimap icon asset

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 6 -Full`
  before edits; SavedVariables was `2026-12-19 14:37:24` with only the
  previously triaged historical `blocked` entries and no new Lua errors.
- **Window portrait scaling**: after `SetPortraitToAsset` the portrait texture
  now uses `SetTexCoord(0.08, 0.92, 0.08, 0.92)` so the circular gold medallion
  fills the native 62 px `PortraitFrameTemplate` circle instead of floating
  small inside it with a transparent rim (square corner tabs are clipped by the
  circular portrait mask).
- **Dedicated minimap icon**: added `addons/WarbandMate/media/icon_minimap.tga`
  (64×64 32-bit TGA) with a full-bleed gold circle, warm-charcoal interior and
  larger bolder 46×28 px `WM`. `SuiteSetup` passes it to
  `UI:CreateMinimapButton` with `iconTexCoord = { 0, 1, 0, 1 }`; the button
  component now supports `iconTexCoord` / `cropIcon = false` while retaining
  the legacy `0.08..0.92` crop default. This avoids downscaling the detailed
  128 px icon into the 18 px masked minimap button where it looked compressed
  and garbled.
- **Tests/docs**: stub `PortraitFrameTemplate` now exposes a portrait texture;
  added regressions for portrait texcoord, dedicated minimap asset path and
  full `0..1` minimap texcoords. Updated `docs/v2/COMPONENTS.md` and
  `WOW_API_NOTES.md` (`WOW-027`). `python scripts\check_v2.py` passes (64 Lua
  files) and `lua tests\v2\run.lua` reports 62/62 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-144526.zip`. Use `/reload` and verify the window
  portrait and minimap button icon.

### Flat warm-charcoal medallion add-on icon with four corner right angles

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before updating the asset; SavedVariables was `2026-12-19 14:05:57` with only
  the previously triaged historical `blocked` entries and no new Lua errors.
- **Icon redesign**: replaced `addons/WarbandMate/media/icon.tga` with the
  approved 128×128 32-bit BGRA TGA (transparent background, bottom-up rows,
  descriptor `0x08`). Design: flat warm-charcoal `#1A1410` interior circle
  (radius 43.5), solid gold `#E8B85B` medallion circle (radius 50, 6.5 px rim)
  and 84×84 square block behind it so only four small right-angle corners peek
  out with no divider line at the merge; Georgia Bold `WM` monogram in flat
  warm gold `#F3CA78` with `#2B1908` outline fitted to 78×36 px inside the
  inner circle. Same asset feeds TOC `IconTexture`, window portrait and the
  18 px circular-masked minimap button.
- **Docs/tests**: documented the icon geometry in `docs/v2/COMPONENTS.md`;
  `python scripts\check_v2.py` passes (64 Lua files) and `lua tests\v2\run.lua`
  reports 62/62 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-143501.zip`. Use `/reload` to see the new icon in
  the add-on list, main window portrait and minimap button.

### Minimap button moved inward to overlap the minimap border

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables was `2026-12-19 13:11:52` with only the
  previously triaged historical `blocked` entries and no new Lua errors.
- **Position**: reduced `MINIMAP_EDGE_OFFSET` in `SuiteSetup` from `10` to `2`
  so the circular minimap button center sits close to the rim (radius = minimap
  half-size + 2) instead of well outside it. At the default 45° upper-right
  position on the 140 px minimap, the 32 px button now overlaps the rim by about
  14 px (visible 24 px disc by about 10 px) rather than barely touching it.
  Drag angle, square-minimap handling and display/scale updates are unchanged.
- **Tests/docs**: added regression checking button-to-rim distance and
  substantial border overlap; updated `docs/v2/COMPONENTS.md`.
  `python scripts\check_v2.py` passes (64 Lua files) and `lua tests\v2\run.lua`
  reports 62/62 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-134542.zip`. Use `/reload` to verify the upper-right
  minimap button now sits more inward across the minimap border.

### Conditional settings header actions, global reset and top-layer confirm dialogs

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables was `2026-12-19 13:11:52` and only showed the
  previously triaged historical `blocked` entries, with no new Lua errors.
- **Header actions**: moved reload/reset out of the settings scroll footer onto
  the active module page header's right toolbar, alongside any group sibling
  switcher. `重载界面` (`Reload UI`) appears only when `ns.Reload:IsPending()`;
  `恢复默认` (`Reset to Defaults`) appears only when effective module/suite
  settings differ from defaults. Header description width reserves the visible
  toolbar controls and restores space as buttons hide. On views + settings
  modules, these actions are shown only on the `设置` subtab.
- **Default-state detection**: added `Storage:GetControlCurrentValue`,
  `IsPersistentControl`, `IsControlAtDefault`, `IsModuleDefault`,
  `HasNonDefaultModuleSettings` and `HasAnyNonDefaultSettings` covering feature
  toggles, feature options and custom `get`/`set` controls (including Profiles
  and Suite Settings external storage) with numeric tolerance.
- **Reset engine**: added `Settings:ResetModuleToDefaults(module)` (clears
  settings slice/defaults, resets custom get/set controls, re-applies feature
  lifecycle, calls `OnSettingsChanged`, evaluates reload and syncs controller)
  and `Settings:ResetAllToDefaults()` for the main `WarbandMate 设置` page's
  `恢复全部默认` button to restore every module and suite setting item while
  preserving collected data. Removed the old footer reset button from
  `Settings/Renderer.lua`.
- **Dialog layering (`WOW-026`)**: `UI:CreatePopupWindow` now creates top-level
  `FULLSCREEN_DIALOG` frames at frame level 100, and `ShowConfirmDialog` calls
  `Raise()` after showing, so reset/reload/copy/search popups stay above the
  `DIALOG` main window instead of sliding behind it.
- **Docs/tests**: documented conditional header actions, global reset and popup
  layering in `UI_STANDARD.md`, `CONTRACT.md`, `ARCHITECTURE.md`,
  `COMPONENTS.md` and `WOW_API_NOTES.md` (`WOW-026`); expanded regressions for
  conditional button visibility, header layout, module reset confirmation,
  views+settings subtab behavior, global reset of module + suite + custom
  external settings and popup strata/level. `python scripts\check_v2.py` passes
  (64 Lua files) and `lua tests\v2\run.lua` reports 62/62 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-134137.zip`. Use `/reload` and verify header
  buttons, global reset and confirm dialog stacking.

### Semantic grouped navigation for Interface and Gameplay

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables was `2026-12-19 13:11:52` and only showed the
  previously triaged historical `blocked` entries, with no new Lua errors.
- **Design**: kept the official-aligned bottom categories as broad domains,
  but stopped promoting every sparse config module to a primary tab in dense
  categories. `Interface` now presents six short semantic groups (`提示信息`,
  `动作条`, `单位与面板`, `背包与装备`, `地图`, `画面与界面`) instead of 13
  crowded tabs; `Gameplay` presents three (`拾取与商人`, `自动交互`, `导航`)
  instead of five. No module, feature, setting, view, command or saved slice
  was removed.
- **Grouped router**: added host `CATEGORY_GROUPS` metadata and normalized
  manifest `group`; `Registry:GetModuleGroup`, `GetCategoryGroups` and
  `GetCategoryGroup` build group order and keep a one-module-per-tab fallback
  for ungrouped categories (`profession`, `character`, etc.). Search page and
  control paths now include group context (e.g. `界面 › 地图`).
- **Navigation UI**: top strip tabs are semantic groups; clicking a group
  restores its last visited module (or first module). Multi-module groups show
  compact 22 px tab-style sibling switcher buttons (same three-state surfaces)
  in the active module header's right toolbar, with description width reserved
  so text never collides; switcher buttons stay in sync with `/wm <module-id>`
  and search deep links. Group labels are measured and fitted on a single row
  (interface group row occupies about 446 px of 948 px).
- **Manifest/docs**: assigned `group` to Interface/Gameplay host modules and
  Inventory/Teleport/Waypoint companions; updated `TERMINOLOGY.md`,
  `CONTRACT.md`, `ARCHITECTURE.md`, `UI_STANDARD.md` and `AGENTS.md` with the
  approved group table and navigation rules.
- **Tests**: added regression coverage for the 6/3 group tables, fallback
  groups, label-fit tab widths, no grouped module promotion to top tabs,
  header sibling switching, per-group last-page memory and grouped search
  paths. `python scripts\check_v2.py` passes (64 Lua files) and
  `lua tests\v2\run.lua` reports 61/61 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-133117.zip`. Use `/reload` and inspect the Interface
  and Gameplay top strips plus page-header sibling switchers.

## Unreleased - 2026-12-18

### Smooth soft-glow spire, moving light point and compact dark diamond

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables was `2026-12-19 13:11:52` and only showed
  historical `blocked` entries from earlier builds with no new Lua errors.
- **Smooth spire beam**: replaced the discrete `WHITE8X8` vertical strips
  (which showed visible grid/stair-step artifacts) with built-in
  `Interface\Cooldown\star4` soft radial glow textures cropped to their top
  half via `SetTexCoord(0, 1, 0, 0.5)` and stretched to 500 px: 72 px glow,
  46 px outer pillar and 18 px bright core additive layers. The radial falloff
  gives continuous feathered sides and a smooth single point at the top.
- **Restored moving light point**: `beamFX` now contains two full radial
  `star4` glow dots (26 px pulse + 12 px spark) travelling bottom-to-top over
  2.8 s with fade-in/out; `ClearAllPoints` is called before each `SetPoint` so
  anchors never accumulate.
- **Compact, darker diamond**: reduced the rotated fill from 34 px to 28 px
  and border from 36 px to 30 px; fill uses deep opaque `surfaceInset` dark
  colour (98% alpha) and the 1 px border is 45% of fill brightness. Replaced
  rotated solid glow squares with two smooth `star4` radial halos (58/46 px)
  that blend into the beam.
- **Tests**: updated waypoint regression for `star4` spire texture/crop,
  moving light point position change via OnUpdate, smooth glow layers, compact
  dark diamond size/border contrast and native 32 px icon. `python
  scripts\check_v2.py` passes (64 Lua files) and `lua tests\v2\run.lua` reports
  59/59 passed. Added `WOW-025` documentation.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-131824.zip`. Use `/reload` and verify smooth spire
  gradient, bottom-to-top moving light dots and compact diamond styling.

### Add /way workflow, close-range pinpoint details and map click placement

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables was `2026-12-19 13:11:52` and only showed
  historical `blocked` entries from prior builds, with no new Lua errors.
- **Pinpoint enhancement**:
  - added manifest options `showPinpoint` (default true),
    `pinpointDistance` (slider 5-100 yd, default 30) and `pinpointStyle`
    (`frame` / `corners`, default `frame`);
  - `UI:CreateWorldMarker` now supports a third self-drawn `detail` footer line
    (11 px, hidden until populated, footer grows to 56 px), `SetDetail(text)`
    and `SetPinpointStyle(style)` with full thin-frame vs four corner-bracket
    textures;
  - near targets show map/coordinates/note detail for saved waypoints or native
    tracked description/next-waypoint coordinates for quests; detail is hidden
    far away or when `showInfo` is off. `RefreshWorldMarker` caches pinpoint
    style/show/detail state.
- **`/way` workflow (`WOW-024`)**:
  - registered global `/way` and `/wmway` plus manifest `/wm way` command;
  - supports `/way x y [name]`, `/way map:<id> x y [name]`,
    `/way #<id> x y [name]`, `/way clear`, `/way export`,
    `/way import <data>` and `/way help`;
  - parses 0-100 percentages, 0-1 normalized values, comma decimals and trailing
    `%`; creates and tracks saved waypoints using the current map;
  - export produces single-line `WMWP1|mapID|x|y|title|note|createdAt` records
    joined by `;` with percent-escaped title/note fields and opens the host copy
    dialog; import accepts both `WMWP1` records and `/way x y name` lines,
    preserving notes/timestamps and tracking the last imported waypoint.
- **Clickable map/minimap placement (`WOW-023`)**:
  - Ctrl+Left-click on the world map canvas uses
    `WorldMapFrame:AddCanvasClickHandler` with `GetMapID()` and
    `GetNormalizedCursorPosition()` to create/track a waypoint at the cursor;
  - Ctrl+Left-click on the minimap chains the previous `OnMouseUp` script,
    converts cursor offset using minimap scale/radius and
    `C_Map.GetWorldPosFromMapPos` / `GetMapPosFromWorldPos` (including
    `rotateMinimap`/`GetPlayerFacing`) to a map waypoint;
  - non-Ctrl/other-button clicks return false and preserve native map/minimap
    behavior; hooks are installed once and respect feature active state.
- **Tests**: expanded waypoint regression for near detail line
  (map/coordinates/note), `showPinpoint`/distance threshold, pinpoint style
  switching, `/way x y name`/percent/map syntax, export/import round-trip with
  note preservation, `/way clear`, Ctrl+click world map and minimap placement.
  Updated stub C_Map world-position conversion, C_Minimap, WorldMapFrame canvas
  API and Minimap center/scale. `python scripts\check_v2.py` passes (64 Lua
  files) and `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-131513.zip`. Use `/reload` then test `/way`, map and
  minimap Ctrl+click placement and close-range detail/pinpoint styles.

### Spire beam, dark-outline glowing diamond and remove redundant marker toggle

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-19 12:22:00` with only historical
  `blocked` entries from `2026-12-18 23:43` and no new Lua errors.
- **Spire beam**: replaced uniform pillar bars with a self-drawn tapered spire
  built from additive `WHITE8X8` column strips: center column reaches 500 px,
  columns shorten linearly toward the base edges and vanish at the top to form a
  single glowing point; horizontal bell weighting feathers the sides and each
  column fades vertically to transparent at its own tip. Layers: 21 outer
  strips, 13 brighter core strips, and a 9-strip breathing core in `beamFX`.
- **Diamond icon**:
  - simplified to a dark rotated fill with a 1 px rotated outline slightly
    darker than the fill/background (computed at ~52% fill brightness) for a
    crisp contrast against the bright beam;
  - added three low-alpha additive rotated glow layers (62/52/44 px) around the
    diamond so its outer glow blends into the spire beam;
  - icon now preserves native target size by using `SetAtlas(path, true)` plus
    `C_Texture.GetAtlasInfo` width/height (falling back to 32 x 32) and keeps
    original atlas colors.
- **Removed duplicate setting**: dropped the nested `showWorldMarker`
  ("In-world marker" / "世界内导航标记") option and localization strings.
  Enabling the `waypoint.nativePin` feature now always drives the custom marker
  when active; turning the feature off disables both the native pin automation
  and custom marker. `RefreshWorldMarker` no longer checks the removed option.
- **Tests**: updated waypoint assertions for spire column heights tapering to
  the center apex, `WHITE8X8` gradients, native 32 px icon size, darker border
  than fill, layered outer glow, and removed `showWorldMarker` manifest/logic.
  `python scripts\check_v2.py` passes (64 Lua files) and
  `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-130318.zip`. Use `/reload` and check the spire point,
  feathered glow, dark 1 px diamond outline and diamond outer glow.

### Self-draw waypoint marker visuals and remove copied static media

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-19 12:22:00` and only contained
  historical `blocked` entries from `2026-12-18 23:43`, with no new Lua errors.
- **Removed static asset dependency (`WOW-022`)**: deleted all 35 copied
  WaypointUI BLP files (4.2 MB `waypoint_atlas.blp`, beam/FX masks, map pin and
  31 context-icon files) from both host and companion folders. The waypoint
  companion now carries only `Localization.lua`, `Views.lua`, `Manifest.lua`
  and its TOC; host `media/` no longer carries any waypoint-only asset.
- **Self-drawn visuals**:
  - Beam uses built-in `Interface\Buttons\WHITE8X8` with additive vertical
    gradients: 50x500 outer glow, 12x500 bright core, and a 26x160 rising pulse
    band animated over 5 s; geometry remains bottom `-25`, height 500.
  - Icon frame uses rotated (45 deg) solid `WHITE8X8` textures for the additive
    glow diamond, accent diamond frame and dark diamond fill, surrounding a
    17 px built-in WoW atlas icon in its original colors.
  - Close-range target rectangle is a self-drawn 72x72 frame (faint fill + thin
    accent border), shown by `RefreshWorldMarker` when distance is <= 30 yards
    in custom marker mode and hidden in native-arrow mode.
- **Native original-color icons (`WOW-020`)**: context icon resolution now uses
  only game atlases without recoloring: `Waypoint-MapPin-Tracked`,
  `Navigation-Tracked-Icon`, `Quest-In-Progress-Icon-yellow`,
  `UI-QuestPoi-QuestBangTurnIn`, `worldquest-icon`, `Navigation-Tombstone-Icon`,
  `Crosshair_Taxi_128`, `ArchBlob`, `VignetteKill`, or POI `atlasName`.
- **Architecture**: `UI:CreateWorldMarker` remains in host `UI/Components.lua`
  because project static checks allow raw `CreateFrame` calls only in the host
  UI library; it now contains no waypoint media paths or copied assets. The
  temporary companion `Marker.lua` wrapper and parameterized media paths were
  removed.
- **Tests**: expanded waypoint regression assertions for `WHITE8X8` gradient
  draws, rotated diamond frame, built-in atlas original-color icon switching,
  and close-range target rectangle show/hide. `python scripts\check_v2.py`
  passes (64 Lua files) and `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1` (robocopy `/MIR` also removes
  stale installed BLP files); backup saved as
  `backups\AddOns-20261219-124716.zip`. Use `/reload` or restart the client and
  check the self-drawn beam, diamond icon frame and close-range target frame.

### Show world marker for supertracked quests, world quests and map pins

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 40 -Full`
  before edits; SavedVariables was `2026-12-19 12:22:00`, newest stored entries
  are historical `blocked` logs from `2026-12-18 23:43`, and no Lua errors were
  recorded for the latest build.
- **Root cause**: `RefreshWorldMarker` required this addon's own tracked saved
  waypoint (`data.trackedId`) plus a matching native user waypoint; clicking a
  world quest on the map or a quest icon in the quest tracker supertracks a
  native quest/content target instead, so the custom world marker never ran.
- **Fix (`WOW-021`)**: the world marker now supports native supertracking
  independently of saved waypoints. Saved waypoint mode is used only when the
  native priority is `UserWaypoint` and the saved waypoint matches the native
  user waypoint; otherwise any active `C_SuperTrack` target with a
  `C_Navigation.GetFrame()` drives the marker. Target titles resolve from
  `GetSuperTrackedItemName`, quest title, or area-POI name; path-type icons
  resolve through the `WOW-020` context resolver. Feature/option descriptions
  updated in en/zh.
- **Tests**: extended `waypoint world marker follows navigation frame and
  settings` to clear `trackedId`, simulate a supertracked world quest, and
  assert the marker appears with title `World Quest Target` and the
  `IncompleteImportantQuest` icon without any saved waypoint; existing
  save-waypoint, icon, clamped and footer assertions still pass.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-123714.zip`. For the previously added context-icon
  BLP resources, fully restart the client if `/reload` still shows missing
  textures, since new files added while WoW is running may not be mapped until
  restart. Then click a world quest or quest tracker icon in game.

### Resolve remaining waypoint marker and item level badge issues

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 30 -Full`
  before edits; SavedVariables was `2026-12-19 11:57:03` and only contained
  historical `blocked` entries plus older `StatsPanel` secret errors whose
  stacks do not match the current guarded source (latest stored timestamps are
  from previous sessions; `StatsPanel.lua` already checks `issecretvalue`
  before comparisons). No new errors were stored for build `0675ada`.
  Re-check after `/reload` on this build.
- **Waypoint path-type icons (`WOW-020`)**: copied the authorized WaypointUI
  context-icon BLPs into `addons/WarbandMate/media/waypoint_context/` and added
  context resolution using `C_SuperTrack`, `C_QuestInfoSystem`, `C_QuestLog`,
  `C_AreaPOIInfo` and `Enum` (quest classification/active/ready/repeatable,
  world-quest guard, corpse/taxi/POI/dig-site/quest-offer/vignette, MapPin
  fallback). `UI:CreateWorldMarker:SetContextIcon` switches texture/atlas,
  tints only recolorable map-pin/nav/vignette icons, keeps quest colors native,
  and caches the last spec.
- **Off-screen / clamped targets (`WOW-018`)**: `RefreshWorldMarker` now reads
  `C_Navigation.HasValidScreenPosition()` and `WasClampedToScreen()`. Invalid
  or clamped targets hide the custom marker and restore Blizzard's native edge
  arrow (including when hide-native is enabled), so off-screen targets remain
  visible; returning on-screen restores the custom marker.
- **Footer scaling and long names (`WOW-019`)**: marker footer/labels call
  `SetIgnoreParentScale(true)` so `markerScale` no longer shrinks the 12 px
  text; footer width expands dynamically from 100 to 360 px based on measured
  title/distance width, and `SetTitle`/`SetDistance` skip unchanged text.
- **Refresh caching**: `RefreshWorldMarker` caches applied scale/alpha, native
  mode/native frame, beam/icon/info visibility and anchor so the 0.25 s ticker
  no longer repeatedly mutates frame levels or anchors; `HideWorldMarker`
  clears the cache.
- **Item level badges**: `UpdateCustomButton` recomputes compact/tiny tier on
  every refresh when button width changes instead of only at first label
  creation; `Style.itemLevelBadge.minFontSize` lowered from 8 to 6 so compact
  badges still scale down at the 8 px base option while default sizes remain
  13/11/10.
- **Tests**: expanded waypoint regression with context icon (MapPin re-tint,
  Important in-progress quest texture, corpse atlas), footer
  ignore-parent-scale/dynamic width, clamped/invalid screen fallback and cache
  behavior; expanded item badge regression with low-base compact scaling and
  width-change tier recalculation. `python scripts\check_v2.py` passes (64 Lua
  files) and `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-120729.zip`. Use `/reload` in game and verify path
  icons, off-screen edge arrow, readable footer text at different marker scales,
  and badge font size changes.

### Keep waypoint beam height consistent and restore readable marker text

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-19 02:10:47` and only showed the
  historical pre-fix `blocked` entries, with no new waypoint marker errors.
- **Beam height/layering (`WOW-017`)**: removed the native-visible `+24` beam
  offset. The custom beam now always keeps WaypointUI's `50 x 500` geometry and
  `-25` bottom offset in both modes. When the native `SuperTrackedFrame` arrow is
  visible (`hideNativeArrow` off), duplicate custom icon/text are hidden and
  `SetNativeArrowMode(true, SuperTrackedFrame)` drops the marker/beam frames to
  level 0 (below the native arrow's level 1 in `BACKGROUND`) so the native
  path-type icon renders in front without shortening the beam. Turning native
  arrow off restores the normal frame levels for the full custom marker.
- **Readable marker text**: custom marker name and distance font size increased
  from 8 px to 12 px with adjusted footer spacing (distance line at y -15, footer
  height 40) so text no longer looks shrunken. Option description updated in
  en/zh to match the native-arrow overlay behavior.
- **Tests**: waypoint regression asserts 12 px title/distance fonts, beam Y=-25
  and height 500 in both modes, native-visible marker/beam frame levels below
  `SuperTrackedFrame`, hidden custom icon/info beside the native arrow, and
  restored levels when native arrow is hidden. Stub `SuperTrackedFrame` now
  exposes `GetFrameLevel()`. `python scripts\check_v2.py` passes (64 Lua files)
  and `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-021828.zip`. Use `/reload` in game and check both
  beam height while toggling the native arrow option and marker text size.

### Configurable item level badge font size and waypoint beam/icon layering fix

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-19 02:04:42` and still contained only
  historical pre-fix `blocked` entries from older builds, with no new badge or
  waypoint errors. Re-check after `/reload`.
- **Item level badge font size**: added a `fontSize` slider (range 8–20, step 1,
  default 13 — a medium-small size instead of the old 11) to both
  `gearlv.slotOverlay` and `gearlv.itemOverlay`. Defaults in `UI/Style.lua`
  changed to normal 13, compact 11, tiny 10 with a minimum of 8; compact/tiny
  host item badges scale with the base option and all badges update live via
  `UpdateBadge` / `ApplyBadgeStyle`.
- **Waypoint icon occlusion (`WOW-017`)**: when `hideNativeArrow` is off and a
  visible native `SuperTrackedFrame` arrow is used, only the beam remains; the
  beam is now re-anchored with bottom at center `+24` so it emerges above the
  native path-type icon instead of covering it. Custom marker mode (native
  hidden/invisible or custom icon shown) restores WaypointUI's `-25` beam
  anchor. Also ensured setup is current: item level colors follow item quality
  and waypoint marker uses the ported WaypointUI visuals.
- **Tests**: extended the badge regression with option defaults, slider range,
  live native/compact/slot font size updates; extended waypoint regression with
  native-visible beam Y=24 and custom-marker beam Y=-25 assertions.
  `python scripts\check_v2.py` passes (64 Lua files) and
  `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-020953.zip`. Use `/reload` in game and check both
  badge font size and waypoint icon/beam layering.

### Item level badges match item quality colors

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-19 02:01:09` and still contained
  only historical pre-fix `blocked` entries from older builds, with no new item
  level or badge errors. Re-check after `/reload`.
- **Root cause**: `ItemLevel.GetColor` preferred the upgrade-track color from
  `C_Item.GetItemUpgradeInfo` over the item's quality color, so a blue Rare item
  with a green Adventurer track showed a green badge. `GetItemQuality` also
  trusted a cached/fallback quality before reading the actual item link, which
  could keep stale colors on reused native buttons.
- **Fix (`WOW-016`)**: `ItemLevel.GetColor` now always uses the item's quality
  color (`Data.QualityColor`) for item level text/badges; `GetItemQuality` now
  resolves the link via `C_Item.GetItemInfo`/`|cnIQ` first and only falls back to
  cached/button quality when link quality is unavailable. Gear preview item
  level text also follows item quality now.
- **Tests & docs**: updated badge/preview regressions to expect purple/blue
  quality colors and added assertions for blue Rare + green Adventurer track
  and stale fallback quality overriding. Added `WOW-016` to
  `docs/v2/WOW_API_NOTES.md`. `python scripts\check_v2.py` passes (64 Lua
  files) and `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-020356.zip`. Use `/reload` in game and verify blue
  items show blue badges again.

### Port WaypointUI waypoint marker visuals with authorization

- **Runtime log check**: latest SavedVariables `2026-12-19 01:47:55` still
  contained only historical pre-fix `blocked` entries from older builds, with
  no new waypoint errors; re-check after `/reload`.
- **Authorized visual port**: with the user's confirmation that WaypointUI usage
  is authorized, replaced the generated placeholder TGA beam/glow with a direct
  port of WaypointUI's waypoint frame structure and assets copied into
  `addons/WarbandMate/media/` (`waypoint_atlas.blp`, `waypoint_mask_beam.blp`,
  `waypoint_mask_beamfx.blp`, `waypoint_mappin.blp`):
  - 46 px root frame, 32 px additive diamond atlas background and 13 px map-pin
    image using WaypointUI's warm `waypoint` color token (`1, 241/255, 180/255`).
  - 50×500 additive beam anchored `BOTTOM` at center `-25`, background masked
    by the scaled 100×100 beam mask (`scale=50`), plus 50×250 FX mask sweeping
    from `-250` to `500` over 5 s behind the FX beam texture.
  - 100 px footer directly under the icon with 8 px shadowed text (`1, -1`
    shadow), title + distance lines with 3 px rhythm, no opaque panel.
  - On-show intro animation: 0.175 s fade, beam mask scale 1→50 after 0.175 s,
    icon pop 2.25→1; `showBeam`/`showInfo`/`showIcon` and adaptive native-arrow
    duplicate suppression still work on the ported fields.
- **Assets cleanup**: removed the previous generated `waypoint_beam*.tga`,
  `waypoint_pulse.tga` and `waypoint_glow.tga` placeholder files; added
  `waypoint` color token in `UI/Style.lua` and updated `docs/v2/COMPONENTS.md`.
- **Tests & checks**: `python scripts\check_v2.py` passes (64 Lua files) and
  `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-015844.zip`. Use `/reload` in game and verify the
  ported beam/icon/footer.

### Waypoint marker visual redesign and native-arrow duplicate avoidance

- **Runtime log check**: re-ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before the visual edits; SavedVariables was `2026-12-19 01:47:55` (user
  reloaded after the previous comparison/screenshot) and still held only
  historical `blocked` entries from older builds, with no new waypoint errors.
- **Visual redesign**: replaced the flat solid beam and opaque black label box
  with a layered additive light pillar: generated `media/waypoint_beam.tga`,
  `waypoint_beam_core.tga`, `waypoint_pulse.tga` and `waypoint_glow.tga`
  gradients, added an animated travelling pulse plus subtle icon glow, and
  changed the name/distance to outlined world text without a panel background.
  Icon size is 40 px, beam 56×320 px, text width 240 px.
- **No duplicate native text/icon**: when `hideNativeArrow` is off and
  `SuperTrackedFrame` is actually visible (`IsShown()` and alpha > 0.05), the
  custom icon/glow/name/distance now hide and only the soft beam stays behind
  the native arrow; if the native arrow is hidden or visually invisible
  (alpha ≤ 0.05), the full custom marker is shown as fallback. When
  `hideNativeArrow` is on (default), the native arrow stays hidden and the full
  restyled custom marker is used.
- **Tests & docs**: extended the waypoint marker regression to cover adaptive
  icon/beam visibility and native alpha fallback; updated
  `docs/v2/COMPONENTS.md` and `WOW-015`. `python scripts\check_v2.py` passes
  (64 Lua files) and `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-014911.zip`. Use `/reload` in game and verify both
  `隐藏原生导航箭头` on and off.

### Quest automation: hold Shift to pause instead of requiring Shift

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was still `2026-12-19 01:31:33` with only
  historical pre-fix `blocked` entries from older builds; no new quest/automation
  errors were recorded. Re-check after `/reload`.
- **Shift behavior fixed**: `quest.autoAccept` and `quest.autoTurnIn` previously
  exposed `requireShift` ("Hold Shift for Automation", default off), so holding
  Shift while talking to an NPC did not suppress auto interaction. Replaced it
  with `pauseWithShift` ("Hold Shift to Pause Automation / 按住 Shift 暂停自动交互",
  default on): quest auto-accept, auto turn-in, gossip selection and quest
  greeting selection now skip while Shift is held and run normally when Shift
  is released. Turning the option off restores unconditional automation.
- **Latent auto-select bug fixed**: the local `SelectAvailableQuest` helper
  shadowed the Blizzard global `SelectAvailableQuest` API, so selecting an
  available quest from `QUEST_GREETING`/gossip recursively called itself instead
  of the game API. Renamed the helper to `AutoSelectAvailableQuest`; NPC quest
  auto-accept now correctly selects available quests. Also made
  `IsShiftKeyDown` reads `pcall`-safe.
- **Tests**: added regression
  `quest automation pauses while Shift is held and resumes when released`
  covering auto accept, quest greeting selection, auto turn-in, Shift pause and
  disabling `pauseWithShift`. `python scripts\check_v2.py` passes (64 Lua files)
  and `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-014503.zip`. Use `/reload` in game, then talk to a
  quest NPC with Shift held/not held and re-check the runtime log.

### Waypoint in-world marker, native navigation fallback and settings expansion

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 15 -Full`
  before edits; SavedVariables had just been flushed at `2026-12-19 01:31:33`
  and still contained only historical pre-fix `blocked` entries from older
  builds, with no waypoint error entries. `WarbandMate_WaypointDB` showed saved
  waypoint #1 (map 56, tracked) and `waypoint.nativePin = true`; the native pin
  call was succeeding without a visible in-world marker. Re-check after
  `/reload` and tracking.
- **Reference inspection**: reviewed the local `Interface/AddOns/WaypointUI`
  implementation. It sets `showInGameNavigation` through the legacy CVar
  wrapper, creates the user waypoint with `UiMapPoint.CreateFromVector2D`,
  anchors its visible waypoint frame to `C_Navigation.GetFrame()` and reads
  `C_Navigation.GetDistance()`, hiding Blizzard's `SuperTrackedFrame` to avoid
  duplicate native arrows.
- **Native pin fallback**: `SetNativePin` now uses
  `UiMapPoint.CreateFromVector2D` (falling back to
  `UiMapPoint.CreateFromCoordinates`), resolves non-waypointable submaps to a
  waypointable parent via `C_Map.GetWorldPosFromMapPos`, and writes the
  `showInGameNavigation` CVar with `SetCVar(..., true)` / string / `C_CVar`
  fallbacks plus read-back verification.
- **Custom world marker (`WOW-015`)**: added host-owned
  `UI:CreateWorldMarker` and a waypoint companion world marker anchored to
  `C_Navigation.GetFrame()`, so the tracked waypoint (icon, vertical beam,
  name, live distance) is visible even when the native arrow remains hidden or
  invalid. It updates on navigation events and a 0.25 s ticker, hides the
  native arrow through `hooksecurefunc` while active, and restores it and
  clears the custom marker on tracking clear/deactivation.
- **Settings expansion**: the existing `waypoint.nativePin` feature now exposes
  options with defaults: `showWorldMarker` (on), `showBeam` (on), `showInfo`
  (on), `hideNativeArrow` (on), `markerScale` (0.5–2.0, default 1.0) and
  `markerAlpha` (0.2–1.0, default 1.0), all applied live via `applyOption`.
  Added EN/ZH localization and documented the component in
  `docs/v2/COMPONENTS.md` and pitfall `WOW-015` in `docs/v2/WOW_API_NOTES.md`.
- **Tests & stub**: added `UiMapPoint.CreateFromVector2D`,
  `CreateVector2D`, `C_Navigation.GetFrame` and `SuperTrackedFrame` visibility
  simulation to the stub; added regression
  `waypoint world marker follows navigation frame and settings` covering
  marker anchoring/title/distance, native arrow hiding, live option changes and
  clearing. `python scripts\check_v2.py` passes (64 Lua files) and
  `lua tests\v2\run.lua` reports 58/58 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-014107.zip`. Use `/reload` in game, open 路径点 →
  当前导航 / track the saved waypoint, verify the world marker, and re-check
  the runtime log.

### Window movement no longer blocks Adventure Guide / recommended content mouse wheel

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-19 01:17:14` and only contained
  historical pre-fix `blocked` entries (`CreateMoveHandle`,
  `WarbandMateFrame:Hide`, `Frame:Hide`, `ScrollFrame:SetVerticalScroll`) from
  older loaded builds, with no new error types. Re-check after `/reload`.
- **Root cause**: with `windowmove.drag` + `movePanels` enabled (saved
  profile had both on), `WindowMove` created a full-size
  `PanelDragBarTemplate` overlay on `EncounterJournal`. That overlay sat above
  `EncounterJournal.suggestFrame` (`useParentLevel="true"`) and swallowed mouse
  wheel input; `SetPropagateMouseClicks` / `SetPropagateMouseMotion` only
  forward clicks and motion, not wheel events. Blizzard's native
  `EJSuggestFrame_OnMouseWheel` / `JourneyProgressFrameMixin:OnMouseWheel`
  (recommended content, activities and journey wheel switching) therefore
  stopped receiving wheel input.
- **Fix (`WOW-014`)**: unprotected Blizzard windows now receive direct
  `OnMouseDown` / `OnMouseUp` / `OnMouseWheel` hooks on the original frame
  (frame mouse enabled while attached and original `EnableMouse` /
  `EnableMouseWheel` states restored on detach) instead of a full-window child
  overlay. Only protected windows keep the isolated overlay handle path. Ctrl+
  wheel scaling and drag/position/scale memory remain unchanged.
- **Docs & tests**: added `WOW-014` to `docs/v2/WOW_API_NOTES.md`; extended the
  test stub with mouse enable state getters and added regressions
  `window move preserves Adventure Guide suggested content wheel` and
  `window move keeps isolated overlay for protected frames`.
  `python scripts\check_v2.py` passes (64 Lua files) and
  `lua tests\v2\run.lua` reports 57/57 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-013011.zip`. Use `/reload` in game, then verify
  mouse-wheel switching in the Adventure Guide recommended content / journeys
  tabs and re-check the runtime log.

### Fishing stats panel appearance settings and transparent default backgrounds

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-19 01:17:14` and only held
  historical pre-fix blocked entries from older builds; no new errors. Re-check
  after `/reload` in game.
- **Fishing HUD settings**: added fishing panel settings modeled on the
  character stats panel: panel width (default 180, min 120, max 280), overall
  opacity (default 1, min 0.3), background opacity (default 0), row spacing
  (default 16), horizontal padding (default 10) and vertical padding
  (default 8). The panel now resizes its width/label/value columns
  responsively, applies spacing/padding on refresh, updates background/border/
  highlight opacity separately from text, and hides border/highlight at 0%
  background opacity.
- **Stats panel defaults/layout**: character stats panel now also uses a
  120 px minimum width and a 0% default background opacity, with responsive
  label/value column widths so the minimum-width panel does not overlap.
  Added localized EN/ZH labels and descriptions for the new fishing settings.
- **Tests**: extended stats/fishing panel tests for default transparent
  backgrounds, minimum width 120 with non-overlapping columns, opacity,
  width, spacing and padding behavior; `python scripts\check_v2.py` passes
  (64 Lua files) and `lua tests\v2\run.lua` reports 55/55 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-011936.zip`. Use `/reload` in game to apply.

### Waypoint native navigation marker visibility and CVar write fallback

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; newer save `2026-12-19 00:54:56` still contained only
  historical pre-fix `blocked` entries from older builds, with no waypoint
  errors recorded. Checked `WarbandMate_WaypointDB` saved data and found
  `waypoint.nativePin = true` but `data.waypoints = {}` (no saved/tracked
  waypoints yet). Re-check log after `/reload` and testing.
- **CVar write verification**: `WriteNavigationCVar` now verifies the value by
  reading it back after `C_CVar.SetCVar`; if it did not change, it retries with
  the legacy `SetCVar` wrapper. `EnsureNavigationCVar` no longer aborts when the
  initial read returns nil and restores only a real saved original value.
- **Native marker fallback (`WOW-013`)**: Blizzard's `SuperTrackedFrame` maps
  `Enum.NavigationState.Invalid` and `.Disabled` to alpha 0, which leaves the
  in-world navigation marker invisible on clients that keep returning those
  states for a valid tracked target. While the feature is active and any
  supertrack target exists (system quests, world quests, events/content, map
  pins, or our user waypoint), temporarily raise `Invalid`/`Disabled` alpha to 1
  when `SuperTrackedFrame:SetTargetAlphaForState` is available; restore original
  alpha when tracking stops/clears or the feature deactivates and refresh on
  `SUPER_TRACKING_CHANGED` / `NAVIGATION_FRAME_CREATED`. Added/updated `WOW-013`
  in `docs/v2/WOW_API_NOTES.md`.
- **Tests & stub**: added `C_Navigation` / `SuperTrackedFrame` simulation plus
  regression assertions for custom waypoint and system supertrack marker
  alpha override/restore and `C_CVar.SetCVar` failure fallback;
  `python scripts\check_v2.py` passes (64 Lua files) and
  `lua tests\v2\run.lua` reports 55/55 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-011332.zip`. Use `/reload` in game, then track a
  system world quest/event or add/track a waypoint, and re-check the runtime log
  and in-world navigation marker.

### Gear preview header: remove duplicate level and item-level prefix

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was still `2026-12-18 23:51:00` and only held
  historical pre-fix blocked entries from older loaded builds (already fixed;
  no new installed-version error types). Re-check the log after `/reload`.
- **Header subtitle**: `GetGearUnitSubtitle` still resolves the character level
  for the avatar badge, but no longer prepends `等级 N` / `Level N` to the
  spec/class subtitle (`守护 德鲁伊` / `Guardian Druid`); the level appears only
  in the badge under the portrait.
- **Average item level**: `BuildGearPreviewData` now passes only the numeric
  value (for example `143.4`) to `header.itemLevelText`; the header no longer
  renders the `平均物品等级:` / `Average Item Level:` prefix. Updated the
  feature/option descriptions and gear preview docs accordingly.
- **Tests & docs**: gear preview test asserts the subtitle omits the level and
  the header item level equals the numeric string only; `python scripts\check_v2.py`
  passes (64 Lua files) and `lua tests\v2\run.lua` reports 55/55 passed;
  updated `docs/v2/COMPONENTS.md` and `docs/v2/LESSONS.md`.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-004630.zip`. Use `/reload` in game to apply, then
  re-check the runtime log.

### WoW API lookup workflow and one-finding-one-entry pitfall registry

- **Pre-flight reference**: added `docs/v2/WOW_API_NOTES.md` documenting the
  authoritative lookup order (client-generated
  `Blizzard_APIDocumentationGenerated` + `/api` in-game, Blizzard UI/FrameXML
  source and mirrors, Warcraft Wiki for background, official patch notes,
  client verification with `/etrace` and runtime logs) and a planning checklist
  for new WoW mechanics/APIs/events/CVars/hooks.
- **Registry**: recorded existing findings as individual entries `WOW-001`
  through `WOW-012` (combat-locked UI mutations, load-time frame anchoring in
  combat, secret values, `ActionButtonUseKeyDown`/secure click registration,
  `showInGameNavigation`, native tooltip ownership, Blizzard frame hooks/weak
  state, CVar save/restore, optional API drift, chat lockdown/secret text,
  `C_Map` vector/secret positions, TOC interface/load order), each with the
  required guard rule and regression test reference.
- **Workflow rule**: `AGENTS.md` and `docs/v2/LESSONS.md` now require checking
  the new document before implementing new WoW mechanics/APIs and adding a new
  `WOW-xxx` row plus regression test for every newly discovered pitfall.
- **Runtime log check**: docs-only change; latest SavedVariables remains
  `2026-12-18 23:51:00` with only historical pre-fix blocked entries. No addon
  code was changed or deployed in this docs update.

### Data-list row breathing room, enlarged dropdown arrows and component spacing audit

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was still `2026-12-18 23:51:00` and only held
  earlier pre-fix blocked entries (`CreateMoveHandle`, `WarbandMateFrame:Hide`,
  `Frame:Hide`, `ScrollFrame:SetVerticalScroll`) from older loaded builds that
  were already fixed in prior updates; no new installed-version error types
  appeared. Re-check the log after `/reload` in game.
- **Bordered data rows**: increased the shared card radius to 4 px via
  `Style.radii.card = 4` (using the existing `ui_round_4.tga` mask) and raised
  bordered row defaults to 32 px single-line / 42 px two-line with 36/46 px list
  pitch. Updated `CreateCollectionRow`, `CreateCharacterRow`,
  `CreateProfessionRow` and `CreateRecipeRow` defaults/two-line alignment, and
  aligned embedded rows in Cooking recipes, Professions columns, CharacterData
  character/weekly/gold lists and Ledger character summary with 2 px top/bottom
  insets inside the roomier list rows.
- **Dropdowns**: enlarged the down/up triangle texture from 7×4 to 10×7 px,
  moved the value label to a 10 px inset with a safe right-side gap, and made
  menu rows 28 px high with 4 px inner menu padding, 10 px label insets and a
  3 px dropdown-to-menu gap.
- **Other component audit**: setting rows now use 30 px feature/header rows,
  28 px option rows and 34 px slider rows (header title re-centered at y -9);
  buttons use 10 px label padding; checkbox labels sit 6 px from the box; input
  text/hints use aligned 8/9 px insets; grouped action grids default to 32 px
  rows, 6 px row gaps, 28 px section headers and 12 px section gaps; tables use
  a 26 px header and 8 px column padding.
- **Tests & docs**: added assertions for the 4 px row/card mask, new business
  row defaults, enlarged dropdown arrow token and 28 px menu rows;
  `python scripts\check_v2.py` passes (64 Lua files) and
  `lua tests\v2\run.lua` reports 55/55 passed; updated
  `docs/v2/UI_STANDARD.md` and `docs/v2/COMPONENTS.md`.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-002648.zip`. Use `/reload` in game to apply, then
  re-check the runtime log.

### Waypoint in-world navigation cursor effect + `showInGameNavigation` CVar fix

- **Root cause**: the client account config
  (`WTF/Account/<account>/config-gm13-cache.wtf`) had
  `SET showInGameNavigation "0"`. WoW's native in-world navigation
  arrow/3D waypoint marker is hidden when this CVar is off, so setting and
  super-tracking the native user waypoint from `waypoint.nativePin` produced
  no visible in-world cursor/arrow effect.
- **Fix**: `WarbandMate_Waypoint/Views.lua` now reads the original
  `showInGameNavigation` value and forces it to `1` while the native
  navigation-pin feature is active/tracking (including re-asserting it when
  tracking), then restores the original value on feature deactivate/cleanup.
  Uses `C_CVar.GetCVar/SetCVar` with `GetCVar/SetCVar` fallback and weak-keyed
  per-context restore state.
- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was still `2026-12-18 23:51:00` and only held
  earlier pre-fix blocked entries from the previous loaded build (no new
  error types). Re-check the log after `/reload` with this build.
- **Tests & docs**: extended the waypoint companion migration test to verify
  enabling `waypoint.nativePin` sets `showInGameNavigation` to `1` and
  disabling restores `0`; `python scripts\check_v2.py` passes (64 Lua files)
  and `lua tests\v2\run.lua` reports 55/55 passed; added the CVar lesson to
  `docs/v2/LESSONS.md`.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-001953.zip`. Use `/reload` in game to apply, then
  re-check the runtime log.

### Item level badges for items + slot overlay position and tier colors

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits (SavedVariables `2026-12-18 23:29:58`) and again mid-update
  (`2026-12-18 23:51:00`). The newer log contained the previously fixed
  `Window.lua`/`Components.lua` entries from the prior loaded build plus a new
  `ADDON_ACTION_BLOCKED` pair (`UNKNOWN() blocked`) from `CreateMoveHandle`
  called by `WindowMove` during `ADDON_LOADED` while in combat. Fixed in this
  update: `CreateMoveHandle` now returns `nil` during combat and `WindowMove`
  defers all frame attach/handle creation, drag, scale, restore and reset frame
  mutations until `PLAYER_REGEN_ENABLED`; added a combat-deferral regression
  test. Re-check the log after `/reload` with this build.
- **New item overlay**: added `gearlv.itemOverlay` ("物品图标显示物品等级") for
  equippable item icons in bags/warband/character/guild banks, merchants,
  auction house, mail, vault/other windows, equipment flyouts and WarbandMate
  item lists (`UI:CreateItemButton`). Excludes paper doll slots (owned by
  `gearlv.slotOverlay`), cosmetic/decor and non-equippable items.
- **Colors**: shared `UI/ItemLevel.lua` resolver applies upgrade-track tier
  colors detected from `C_Item.GetItemUpgradeInfo` (Explorer → Myth colors),
  season threshold fallback, then item quality color. Gear preview row item
  levels use the same color helper.
- **Position & sizing**: both `gearlv.itemOverlay` and `gearlv.slotOverlay`
  expose a position dropdown limited to top-left / top-center / top-right
  (default top-center), keeping bottom stack counts clear. Badges use 11 px
  outlined text inset 3 px from the border (compact host icons use 9/8 px with
  1–2 px insets) so digits do not press the frame border.
- **Slot overlays**: character and inspect slot frames are supported (including
  secondary-hand and ranged fallbacks), use tier colors, configurable top
  position and hide cleanly when disabled; combat updates wait for
  `PLAYER_REGEN_ENABLED`.
- **Native safety**: native Blizzard overlay uses weak tables (no fields on
  Blizzard frames), hooks `SetItemButton*`/equipment flyout functions behind an
  active-feature guard and schedules refreshes without mutating protected UI in
  combat.
- **Tests & docs**: added regression coverage for position choices, native
  container item button badges, custom `CreateItemButton` badges, color
  fallback/tier color, slot overlay position/color/font, feature cleanup and
  combat-time move-handle deferral; `python scripts\check_v2.py` passes (64 Lua
  files) and `lua tests\v2\run.lua` reports 55/55 passed; updated
  `docs/v2/COMPONENTS.md`, `docs/v2/UI_STANDARD.md` and `docs/v2/LESSONS.md`.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-000026.zip`. Use `/reload` in game to apply, then
  re-check the runtime log.

### Gear preview avatar level / header item level + combat-safe UI mutations

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-18 23:29:58` and contained new
  installed-version `ADDON_ACTION_BLOCKED` entries from combat UI actions
  (`WarbandMateFrame:Hide()`, tab `Frame:Hide()`,
  `ScrollFrame:SetVerticalScroll()`). Fixed in this update by deferring
  visibility/tab/subtab/refresh mutations until `PLAYER_REGEN_ENABLED` and
  wrapping scroll offset writes with a combat guard; added regression test.
- **Gear preview header**: avatar badge now shows the character level number
  (`83`) instead of item level; average item level is restored to the header
  top-right (`平均物品等级: 131.2`) aligned with the character name, with
  dynamic width measurement and panel-width reservation so it never clips;
  level/spec/class subtitle continues without the dot separator.
- **Tests & docs**: updated gear preview tests for avatar level/header item
  level and item-level option hide/show; added combat deferral test for close
  button, tab switch, and scroll wheel. `python scripts\check_v2.py` passes (63
  Lua files) and `lua tests\v2\run.lua` reports 53/53 passed; updated
  `docs/v2/COMPONENTS.md` and `docs/v2/LESSONS.md`.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261218-233629.zip`. Use `/reload` in game to apply, then
  re-check the runtime log to confirm blocked entries are gone.

### Leveling HUD ETA wording and overlap protection

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-18 23:16:13` and still contained
  historical old-build StatsPanel/Chat/Teleport/`list:bind` entries. No new
  error types were introduced; headless suite records zero runtime errors.
- **HUD wording**: Chinese ETA text shortened to `预计12小时46分 (13,944经验/时)`
  / `预计-- (14,000经验/时)` (`预计升级` → `预计`, `/小时` → `/时`); English
  updated to `ETA ... XP/h`. Added short ETA keys for constrained widths.
- **Overlap protection**: `CreateLevelingBar` now measures the right-side
  completed/rested groups, computes available width for the left ETA text,
  clamps `etaText` width with no wrapping, and falls back to the time-only
  short ETA string (`etaShortText`) if the full text would still overflow.
- **Tests & docs**: added ETA format/fallback/width-clamp assertions in the
  leveling tests; `check_v2.py` passes (63 Lua files) and
  `lua tests\v2\run.lua` reports 52/52 passed; updated `docs/v2/LESSONS.md`.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261218-232721.zip`. Use `/reload` in game to apply.

### Teleport compendium card subtitle and default filter polish

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-18 23:16:13` and still contained
  historical old-build StatsPanel/Chat/Teleport/`list:bind` entries. No new
  error types were introduced; headless suite records zero runtime errors.
- **Card subtitles**: removed the broken `kind ? status` subtitle text (the
  screenshot `玩具？可用` was caused by concatenating `kindLabel .. " ? " ..
  statusText`). Card subtitles now show only the type label (`物品` / `玩具` /
  `法术`); availability remains recognizable through existing color/visual
  styling (green `good` subtitle + full-color icon + stronger border when
  available; muted subtitle + desaturated dimmed icon + dim border when
  unavailable).
- **Default filter**: Teleport view now defaults `availableOnly = true` and
  checks the `仅可用` checkbox on creation; toggling it off restores the full
  catalog and search/count behavior.
- **Tests & docs**: updated Teleport regression test for default
  available-only state/filtered sections, kind-only subtitles and
  available/unavailable color styles; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/LESSONS.md`. `python scripts\check_v2.py` passes (63 Lua files) and
  `lua tests\v2\run.lua` reports 52/52 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261218-232340.zip`. Use `/reload` in game to apply.

### v2 public download site tooling

- Added v2-compatible `scripts/build_site.sh` and `scripts/deploy-site.sh`
  (version/interface from `addons/WarbandMate/WarbandMate.toc`, package via
  `scripts/package.sh`, v2 module listing and install/migration notes, UTF-8
  generated `site/index.html`, `manifest.json`, `README.txt`, SHA-256 and
  zip/latest aliases, optional `WM_DEPLOY_DIR`, macOS launchd kickstart in
  deploy script) plus `docs/v2/DEPLOY_SITE.md`.
- Verified local build from Git Bash: `dist/WarbandMate-2.0.0.zip` (87 entries,
  9 addons), `site/` generated with valid UTF-8 HTML/JSON/text files.
- Public origin mirror (`https://wm.titans.network`) requires the macOS
  Application Support site directory / Cloudflare tunnel host; current Windows
  workspace has no `cloudflared`/tunnel config or Mac origin access.

### Gear preview panel detail polish

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-18 21:45:50` and still contained
  historical old-build StatsPanel/Chat/Teleport/`list:bind` entries. No new
  error types were introduced; the headless suite records zero runtime errors.
- **Slot labels**: updated Chinese equipment slot names to full official-style
  labels (`脚部`, `腕部`, `手部`, `手指`, `手指`, `饰品`, `饰品`) and centered
  the slot text horizontally/vertically inside its badge; label width now
  measures the `label` font and fills the badge.
- **Item level spacing**: widened the row item-level-to-item-name gap from 3 px
  to 8 px (`ROW_LEVEL_GAP`), updating name layout, status icon position and
  panel width calculations.
- **Circular avatar with direct item level**: replaced the square framed
  portrait with a circular masked avatar using `TempPortraitAlphaMask`
  (class-colored ring, inset dark backdrop, circular portrait texture) and
  moved the numeric average item level into a badge overlaid directly on the
  circular portrait; removed the clipped `平均物品等级: ...` header text. The
  badge hides when the item-level option is disabled.
- **Subtitle**: removed the middle dot after the level (`等级 83 惩戒 圣骑士`).
- **Tests**: updated the gear preview regression test for slot names/centering,
  8 px item-name spacing, circular portrait masks, avatar item-level badge and
  hidden badge when item level is off, and dot-free subtitle. Also extended
  `tests/v2/stub.lua` with mask texture and justification getter/setter
  support. `python scripts\check_v2.py` passes (63 Lua files) and
  `lua tests\v2\run.lua` reports 52/52 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261218-215312.zip`. Use `/reload` in game to apply.

### Leveling HUD bottom-row spacing and font consistency

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-18 21:40:58` and still contained
  historical old-build StatsPanel/Chat/Teleport/`list:bind` entries. No new
  error types were introduced; the headless suite records zero runtime errors.
- **Bottom row label spacing**: Chinese ETA formats now render `预计升级33分钟`
  / `预计升级--` with no space after `预计升级`; the Host leveling bar uses a
  zero label gap for Chinese (`labelGap = 0`) so `已完成4%` and `双倍98.1%`
  render without gaps, while English keeps its normal 5 px word spacing
  (overridable via `opts.labelGap`).
- **Uniform bottom font**: all five bottom HUD texts (`etaText`,
  `completedLabel`, `completedValue`, `restedLabel`, `restedValue`) explicitly
  use the same `levelingText` (`GameFontNormal` + `OUTLINE`) style as the top
  XP/percent row; tests assert matching font object, size, outline, and zero
  label gap.
- **Tests**: `python scripts\check_v2.py` passes (63 Lua files) and
  `lua tests\v2\run.lua` reports 52/52 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261218-214819.zip`. Use `/reload` in game to apply.

### Native GameTooltip previews for items, toys, mounts, pets, spells and recipes

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-18 21:24:37` from the previously
  loaded build and still contained historical old-build StatsPanel/Chat/
  Teleport/`list:bind` entries. Current source guards those paths and the
  headless suite records zero runtime errors.
- **Host tooltip dispatch (`UI/Components.lua`)**: extended `UI:AttachTooltip`
  to accept native GameTooltip specs (`{ native = { kind, id, ... } }` or direct
  `kind` + ID fields) in addition to structured settings/status specs. Native
  previews show immediately on hover (explicit `delay` overrides) and dispatch
  native setters through `GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")`:
  - items/transmog -> `SetItemByID` then `SetHyperlink`;
  - toys -> `SetToyByItemID` then item/link fallback;
  - spells -> `SetSpellByID` then spell link fallback;
  - mounts -> `SetMountBySpellID` (resolving `spellID` via descriptor,
    `C_MountJournal.GetMountInfoByID`, or `UI.Data.Mount`) then spell/item
    fallback;
  - pets -> `SetCompanionPet(petGUID)` (supplied GUID or resolved owned species
    GUID from `C_PetJournal.GetPetInfoByIndex`) then item/link fallback, with a
    guarded native `SetText`/`AddLine` journal source/description fallback;
  - recipes -> `SetRecipeResultItem` then spell/item fallback.
  All setters are `pcall`-guarded, check line/return success, and fall back to a
  native `GameTooltip:SetText` title (plus pet description/source) if no entity
  setter succeeds. Added `UI:ShowNativeTooltip`/`UI:HideNativeTooltip` with
  owner-aware cleanup so stale `OnLeave` never hides a newer hover's tooltip;
  structured settings tooltips remain unchanged.
- **Business components (`UI/Business.lua`, `UI/Data.lua`)**: `CreateItemButton`,
  `CreateSpellButton`, `CreateToyButton`, `CreateMountButton`,
  `CreatePetButton`, `CreateTransmogButton`, `CreateCollectionRow` and
  `CreateRecipeRow` now attach native preview metadata (`_nativeTooltip`) from
  their resolved data while keeping getters, `_tooltipText` and explicit
  `opts.tooltip` overrides. Row reuse clears stale native previews when no ID is
  bound. `Data.Pet` now caches journal `sourceText`/`description` for the native
  pet fallback.
- **Teleport companion (`WarbandMate_Teleport/Views.lua`)**: card tooltips now
  use direct native preview specs `{ kind = entry.kind, id = entry.id, name =
  entry.name }` instead of the custom structured title/preview/status panel, so
  hovering a teleport card behaves like hovering the real item/toy/spell.
- **Cooking (`WarbandMate_Cooking/Views.lua`)**: recipe rows pass their recipe
  ID through to `SetRecipe` so recipe result previews can use native
  `SetRecipeResultItem` dispatch.
- **Tests & docs**: extended `tests/v2/stub.lua` GameTooltip methods
  (`SetOwner`/`GetOwner`/`IsOwned`, `SetItemByID`, `SetHyperlink`,
  `SetToyByItemID`, `SetMountBySpellID`, `SetSpellByID`, `SetCompanionPet`,
  `SetRecipeResultItem`, call logging and hide cleanup); updated Teleport tests
  for native hover dispatch and added a regression covering all business button
  kinds, collection row delegation, stale-row clearing, setter fallback,
  adjacent-hover ownership, explicit custom tooltip override and native text
  fallback. Updated `docs/v2/COMPONENTS.md`, `docs/v2/CONTRACT.md` and
  `docs/v2/UI_STANDARD.md`. `python scripts\check_v2.py` passes (63 Lua files)
  and `lua tests\v2\run.lua` reports 52/52 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261218-214450.zip`. Use `/reload` in game to apply.

### Stats panel detail appearance settings

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-18 21:24:37` from the previously
  loaded build and still contained historical old-build StatsPanel/Teleport/
  Chat/`list:bind` entries. Current `StatsPanel` secret-number reads remain
  guarded and the headless suite records zero runtime errors.
- **New `statspanel.show` options** (all live via `applyOption` refresh):
  - `backgroundOpacity` (`背景不透明度`, 0–100%, default 100% = current look):
    scales only the panel background fill, border and top highlight alpha;
    text stays solid and unaffected. At 0% the background and border fully
    hide while labels/values remain readable.
  - `rowSpacing` (`行距`, 10–32 px, default 16): vertical spacing between
    attribute rows.
  - `groupSpacing` (`分组间距`, 0–16 px, default 2): extra gap between the
    item-level, primary and secondary groups.
  - `horizontalPadding` (`水平内边距`, 4–20 px, default 10): left/right edge
    padding for labels and values.
  - `verticalPadding` (`垂直内边距`, 2–20 px, default 8): top/bottom panel
    padding; panel height recalculates automatically.
  - Renamed the existing whole-panel `opacity` label/description to
    `整体不透明度 / Overall opacity` to distinguish it from background-only
    opacity.
- **Tests**: added `stats panel appearance settings control background opacity
  and spacing` covering option schema/defaults, fill/border alpha scaling,
  text-color preservation, interaction with overall opacity, 0% background
  hiding/restoring border, geometry changes from spacing/padding, and reset to
  defaults. `python scripts\check_v2.py` passes (63 Lua files) and
  `lua tests/v2/run.lua` reports 51/51 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261218-213028.zip`. Use `/reload` in game to apply.

### Teleport compendium redesigned as full-width icon card grid

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-18 21:07:57` from the previously
  loaded build. It still lists historical old-build StatsPanel/Teleport/Chat/
  `list:bind` entries from before the deployed fixes; no new error types were
  introduced by this change (headless runtime records zero errors).
- **Host component (`UI:CreateGroupedActionGrid`)**: added the `variant =
  "card"` icon-card mode while preserving the existing row mode/defaults.
  Card buttons now provide a 42 px framed icon, wrapping name label, subtitle/
  status line, favorite star, hover/pressed visual states and full availability
  styling (desaturated/dimmed icon, muted text and subdued border when
  unavailable; full-color icon, warm name, semantic status subtitle and stronger
  border when available). Unavailable entries clear secure `type1`/`spell1`/
  `macrotext1` attributes and invoke `onUnavailableClick` for localized
  feedback; right-click remains reserved for favorite toggles.
- **Teleport view (`WarbandMate_Teleport`)**:
  - Switched to a full-width 3-column card grid (`924` px grid = three `300` px
    cards with `12` px gutters, `58` px card height, grouped headers) replacing
    the cramped two-column text rows.
  - Icon resolution now reads live APIs (`C_Item.GetItemIconByID`,
    `GetItemInfoInstant`, `GetSpellTexture`, spell info, item info) and accepts
    both numeric file IDs and path strings, so real icons render instead of
    question marks; name resolution also falls back to item names/toy info.
  - Added availability detection and status per kind: items via owned count
    (account inventory service + item count APIs), toys via `PlayerHasToy`/
    toy-box probes, spells via `IsPlayerSpell`/`IsSpellKnown`/spellbook probes.
    Cards show `可用 / 未拥有 / 未收集 / 未学会` labels, unavailable items are
    dimmed, and clicking an unavailable card prints the reason. Available
    entries sort before unavailable ones within each expansion section.
  - Added top-bar controls: taller search (`搜索名称、类型或资料片…`), kind
    filter dropdown (`全部类型 / 物品 / 玩具 / 法术`), `仅可用` checkbox,
    dynamic count (`共 %d 项 · 可用 %d 项`) and `刷新状态` button that
    re-evaluates availability.
  - Rich structured tooltip with item/spell/skill preview icon, title, kind+ID
    badges, availability status, unavailable explanation and left/right-click
    usage/favorite hints; tooltip updates after favoriting.
- **Localization**: added bilingual keys for kind filters, availability
  statuses/reasons, counts and refreshed messages; updated module description
  and view keywords.
- **Tests & docs**: expanded the teleport regression test to cover card layout
  geometry (300×58 cards, 3 columns, 924 px fill), live icon textures,
  availability states and cleared attributes, available-only/kind/search
  filters, unavailable click feedback, rich tooltip metadata and favorite
  toggling; updated `docs/v2/COMPONENTS.md` and `docs/v2/UI_STANDARD.md`.
  `python scripts\check_v2.py` passes (63 Lua files) and
  `lua tests/v2/run.lua` reports 50/50 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261218-212711.zip`. Use `/reload` in game to apply.

### Restored bag, bank, merchant and Auction House feature set (v2 architecture)

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was still `2026-12-18 20:41:24` from the older
  loaded build and contained only historical StatsPanel secret-number,
  Teleport/`ctx`, Chat and `list:bind` entries. No new runtime errors were added
  by this change; all fixes use the current v2 contracts and are covered by
  headless tests.
- **Host `prices` service (`Core/Prices.lua`, `WarbandMate.toc`,
  `Core/Storage.lua`)**: added persisted read-only market cache under
  `WarbandMateDB.prices` (`schemaVersion = 1`, 5000-entry cap, 6 h TTL, miss
  cache), optional Auctionator API v1 provider (`auctionator`), manual prices,
  diagnostics/clear, `/wm price [itemID | scan <itemID> | clear | status]`, and
  user-triggered single-item `C_AuctionHouse` scans via
  `COMMODITY_SEARCH_RESULTS_UPDATED` / `ITEM_SEARCH_RESULTS_UPDATED`.
- **Inventory companion restored from the full legacy data model**:
  - `Service.lua`: per-character `chars`, bags/reagent bag/character bank/
    warband bank/equipped gear, offline mail/owned auctions/multi-guild bank/
    void storage caches, schema/key migrations, account-wide totals and
    per-character `chars`/`guilds` distributions, structured `Query` filters
    (`id:`, `cat:`, `quality:`, `where:`, `count:`, `ilvl:`, `sell:`, `slot:`,
    negations), `GetLocations`/`GetTotalAt`, multi-guild summaries, account-wide
    currency aggregation (sum for personal currencies, max for account-wide),
    shopping list with `prices` estimates, and Auctionator `CreateShoppingList`
    export with graceful fallback.
  - `Transfer.lua` and `BagSkin.lua`: native `C_Container`/`C_Bank` bag ↔
    character/warband/guild bank transfers with combat/cursor/restriction
    guards, native sort actions, and opt-in simplified native bag/bank skin
    (weak-key state, `hooksecurefunc` refresh hooks, combat deferral and
    restoration on disable).
  - `Localization.lua` extracted the full bilingual legacy key set plus v2 view
    keys; `Manifest.lua` now exposes the `inventory` module with search,
    currency, guild-bank and shopping-list views, auto-scan/bank options,
    bag-skin options, transfer/sort action controls and `/wm inv`
    subcommands (`scan`, `find`, `cur`, `guilds`, `shop …`, transfers, sorts).
  - `Views.lua`: richer item search (category/sort filters, detailed location/
    market/character/guild breakdown), currency and guild master-detail views,
    and shopping list with price/cost estimates and Auctionator export.
- **Host `vendor` module restored features**: added `vendor.autoRestock`
  (opt-in), `vendor.alerts` (low durability ≤ 20% / ≤ 2 free bag slots,
  warning once per threshold crossing, silently primed), a Junk Items view,
  enhanced Merchant view (status, junk vendor value, repair cost) and Restock
  view (target/have/need, add cursor, clear, manual buy, Auctionator export),
  plus `/wm vendor` commands and a `vendor` service. Auto repair/junk selling
  stay opt-in.
- **Tooltip inventory/Auction House additions**: `tooltip.inventory` gained
  `showChars` / `showGuilds` options (up to 4 character or guild lines), and a
  new off-by-default `tooltip.market` feature appends cached auction reference
  price + source + optional data age from the `prices` service.
- **Tests**: added four regression tests covering inventory containers/offline
  scans/currencies/guilds/shopping/Auctionator/commands/views, native transfer
  and bag-skin lifecycle, vendor restock/junk/alerts/commands/export, and
  prices provider/cache/AH scan/tooltip market lines. `python
  scripts\check_v2.py` passes (63 Lua files) and `lua tests/v2/run.lua` reports
  50/50 passed.
- **Deployment**: mirrored to the installed AddOns via `tools\deploy.ps1`;
  backup saved as `backups\AddOns-20261218-211749.zip`. Run `/reload` in game
  to flush SavedVariables, then re-check the runtime log.

### Character preview panel reimplementation (Gear & Item Level)

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits (SavedVariables still saved 20:23:48 from the older loaded
  build; historical StatsPanel/Teleport/Chat/`list:bind` entries unchanged).
- **Cause**: the old `gearlv.panel` rendered every gear line into one
  non-wrapping `FontString` via `body:SetText(table.concat(lines, "\n"))`, so
  `/reload` collapsed the panel to an empty dark box with only its title and
  average item level (the screenshot bug). It was also parented to `UIParent`
  at a fixed center offset, so it could never follow or hide with the character
  panel.
- **Reimplementation**: restored the previous character preview panel as a
  host-owned business component `UI:CreateGearPreviewPanel` (documented in
  `docs/v2/COMPONENTS.md`, `UI_STANDARD.md` and `CONTRACT.md`) following v2
  component/style rules with no raw frames in module code:
  - Header: class-colored portrait card with live portrait/class-icon fallback,
    class-colored character name, localized level/spec/class subtitle and
    average equipped item level on the right.
  - Rows: pooled 16 modern equipment slots (head, neck, shoulder, back, chest,
    waist, legs, feet, wrist, hands, two rings, two trinkets, main/off hand)
    with slot badge, right-aligned rounded item level, quality-colored item
    name, enchant and gem-socket status icons (active/inactive atlases with
    token fallbacks and localized hover tooltips), hover row highlight and
    native `GameTooltip:SetInventoryItem` item detail hover.
  - Panel matches the anchored paper doll height (rows scale 10–28 px with
    16 px bottom padding, adaptive width 200–520 px), and is anchored flush to
    `PaperDollFrame`'s top-right; when inspecting another player it switches to
    `InspectPaperDollFrame` and follows whichever of the character/inspect
    panels was opened last. `OnShow`/`OnHide`/`OnSizeChanged` hooks and
    `ADDON_LOADED` re-hooking keep it following, showing and hiding with the
    character panel; repositioning/dragging the character panel moves it too.
  - Options `showItemLevel` (default true; header + per-row item levels),
    `showStatusIcons` (default true; enchant/socket icons) and
    `showOwnComparison` (default false; inspect target slots show `自身 <ilvl>`
    comparison colored by better/worse), with live `applyOption` refresh.
    Feature renamed to `角色预览面板 / Character preview panel`; module and
    Overview Quick Actions descriptions/keywords updated. All unit/API reads
    are `pcall` + secret-value guarded and nullable.
- **Tests**: added `character preview panel follows character frame with gear
  enchant and socket details` covering anchors/height, header/portrait, 16
  rows, quality colors, enchant/socket statuses and tooltips, empty rows,
  item hover tooltip ownership, all three options, inspect anchor/header/own
  comparison fallback, show/hide following and cleanup. `check_v2.py` passes
  and `tests/v2/run.lua` reports 46/46 passed.

### Minimap redundant information features removed

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits (SavedVariables still saved 20:23:48 from the older loaded build;
  historical StatsPanel/Teleport/Chat/`list:bind` entries unchanged).
- Removed `minimap.coords` (`显示坐标 / Show coordinates`) and
  `minimap.clock` (`显示时钟 / Show clock`) from `MapConfig.lua`, along with
  their `信息 / Information` group, overlay tracking tables/helpers and
  coords/clock keywords, because the upper-right minimap area already provides
  this information. Minimap description/keywords now only cover mouse-wheel
  zoom and chrome hiding; the two remaining features (`minimap.zoom`,
  `minimap.hideChrome`) are unchanged.
- **Tests**: added `minimap settings omit redundant coordinates and clock
  features` verifying both features/controls are gone while zoom and chrome
  hiding remain.

### Class Matrix page + overview quick actions

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits (SavedVariables 2026-12-18 20:23:48; loaded build predates the
  20:26 deploy). It still contains historical old-build StatsPanel
  secret-number compares plus old Teleport/`ctx`/`list:bind` entries; no new
  error types from this change.
- **Classification & docs**: added `matrix` module page (`职业矩阵 / Class Matrix`)
  in `character`, order 15 (between `overview` and `characters`), approved in
  TERMINOLOGY/CONTRACT and README; overview description/keywords updated for
  the quick switches.
- **Class Matrix page**:
  - Extracted the race/class matrix out of the Overview right column into its
    own 948 px view with a scrolling content frame and persistent scroll state.
    Row pitch increased from 15 px to 24 px (20 px cells + 4 px vertical gaps),
    with header/race-label geometry aligned; class header labels use class
    colors; grid sits inside an inset panel with an 8 px inner gutter.
  - Added host component `UI:CreateColorCell` (flat colored background +
    centered label; `SetColor`/`SetText`/`SetTextColor`; `background`, `label`
    fields) and documented it in COMPONENTS/CONTRACT/UI_STANDARD. Occupied
    race/class cells use class-color fills whose alpha increases with character
    count (bright class colors switch to dark text for contrast), valid empty
    combinations get a subtle class tint plus `·`, and invalid combinations use
    neutral inset cells. A summary line reports character count and covered
    combinations; Overview and Matrix share the extracted
    `CollectOverviewData` helper.
- **Overview Quick Actions**: replaced the old right-column matrix with
  `快捷功能 / Quick Actions`, an inset panel grouping `面板 / Panels`
  (`statspanel.show`, `gearlv.panel`, `leveling.hud`, `fishing.hud`) and
  `组件 / Components` (`gearlv.slotOverlay`, `resourcebars.percent`,
  `loot.toast`). Each row uses a host checkbox with the manifest feature name,
  full feature tooltip and concise localized description; changing it calls
  `Lifecycle:SetFeatureEnabled`, reverts on failure, and refresh syncs checkbox
  state from module settings. Missing modules/features are skipped safely.
- **Tests**: added `class matrix page uses colored cells and overview quick
  actions toggle panels` covering page metadata, colored fill/alpha, valid-empty
  and invalid cells, expanded 24 px row pitch, summary, overview quick panel,
  host + companion feature toggling and refresh sync; updated expected module
  list and character view loop. `check_v2.py` passes and `tests/v2/run.lua`
  reports 44/44 passed.

### Stats panel combat display fix (secret values)

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits. Log still lists the earlier StatsPanel secret-number compare
  entries from a previously loaded build (current `ReadNumber` already guards
  secret numbers) plus old Teleport/`list:bind` entries.
- **Cause**: in combat Midnight APIs (`UnitStat`, `UnitArmor`, `GetCritChance`,
  `GetHaste`, `GetMasteryEffect`, `GetVersatilityBonus`, `GetUnitSpeed`) return
  secret values. `CollectRawStats` converted those to `nil`, so every row except
  the safe item level row was considered missing and hidden.
- **Fix**: added a persistent last-known-stat cache stored on
  `WarbandMateDB.modules.statspanel.lastStats`. Secret combat reads reuse the
  last safe value for that row instead of clearing it, so the panel keeps all
  configured rows visible during combat; non-secret reads update or clear the
  cache normally. `PLAYER_REGEN_ENABLED` now triggers a post-combat refresh.
  Item level also participates in the cache while keeping live updates when
  readable. All secret checks stay guarded (no arithmetic/comparison on secret
  values).
- **Tests**: expanded `stats panel ignores secret numbers safely` to assert all
  rows/values remain visible with cached values when every stat API returns a
  secret marker, cached stats persist to the host SavedVariables, and no errors
  are recorded.

### Global reload monitor + top-right reload icon

- **Settings requiring UI reload** (declarative `reload = true` metadata):
  - `uielements.talkingHead`, `uielements.zoneText` and
    `uielements.bossBanner`: hide native Blizzard frames through hooks; a UI
    reload guarantees complete restoration of already hidden native frames.
  - `windowmove.resetPositions` / `windowmove.resetScales` actions mark a manual
    pending reload so saved layout cleanup completes for every frame after
    reload.
  - Framework supports `reload = true` on any future feature, option (watching
    the option value and all sibling options when the feature is marked) or
    persistent custom control. All other live-applied settings do not trigger
    the icon.
- **Global monitor (`Core/Reload.lua`)**:
  - Snapshots watched values at `PLAYER_LOGIN` after lifecycle/migrations and
    compares current values whenever settings change (lifecycle setters,
    settings renderer controls/buttons/reset, storage reset/import, profile
    apply, and `UI:RequestRefresh`/`Refresh`). Reverting a setting to its loaded
    value clears pending automatically; manual pending entries persist until
    reload; newly loaded modules baseline their first observed value.
- **Top-right icon in main panel**: added `WarbandMateReloadButton` next to the
  close button using the native `UI-RefreshButton` icon. Disabled/dimmed when
  no reload is needed; enabled with accent tint when reload is pending, with a
  dynamic tooltip showing the changed setting count. Clicking opens the host
  confirmation dialog listing changed settings; cancel keeps state, confirm
  calls `C_UI.Reload()`/`ReloadUI()` (with `/reload` chat fallback).
- **Tests**: added `global reload monitor drives top-right reload icon`
  covering baseline, enable/disable icon, changed key names, revert clears,
  confirmation cancel/confirm, reload callback and manual pending action;
  `check_v2.py` passes and `tests/v2/run.lua` reports 43/43 passed.

### Window Movement module (BlizzMove-inspired)

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 8 -Full`
  before edits (SavedVariables 19:54:40). Only the previously recorded older
  StatsPanel secret-value/`list:bind`/Teleport entries remain; no live
  window-move errors.
- **Classification**: added config-only host module `windowmove`
  (`窗口移动 / Window Movement`) in the `interface` (界面) category, order 105,
  between `uielements` and gameplay modules. It owns its own global interaction
  options, lifecycle and maintenance actions, so it is a dedicated page rather
  than being embedded in the `uielements` hide/show page. Updated approved page
  terminology in `docs/v2/TERMINOLOGY.md` and `docs/v2/CONTRACT.md`.
- **Settings implemented (referenced from local BlizzMove)**:
  - Feature `windowmove.drag` (default off) with grouped options:
    `requireShift` (BlizzMove `requireMoveModifier`), `savePosStrategy`
    (`off`/`session`/`permanent`), `allowScale` (Ctrl+wheel),
    `saveScaleStrategy` (`session`/`permanent`), `scaleStep` slider
    (`0.05–0.25`, default `0.10`), `rightClickReset` (Shift+right-click resets
    position, Ctrl+right-click resets scale), and scope options `movePanels`,
    `moveDialogs`, `moveBags` replacing BlizzMove's huge frame list with
    practical grouped toggles.
  - Maintenance controls (rendered after feature rows): remembered window
    positions reset, remembered window scales reset (both with confirmation and
    localized feedback), plus gesture/help info rows.
- **Behavior**: added host `UI:CreateMoveHandle` / `UI:ReleaseMoveHandle`
  transparent drag overlays (no raw frame creation in module code) for a
  curated list of common Blizzard panels, interaction windows and bag frames.
  Dragging uses the overlay with `SetPropagateMouseClicks`/Motion, optional Shift
  gating, Ctrl+wheel scaling clamped to `0.3–2.5`, right-click resets, session
  and permanent storage in `WarbandMateDB.windowMove`, saved position/scale
  reapply on `OnShow`, `ADDON_LOADED`/`PLAYER_ENTERING_WORLD` resync, protected
  frame/combat guards with deferred restore, and full cleanup of movable/clamped
  state and handles on deactivate. `SetMovable`/`SetClampedToScreen` originals
  are restored; Blizzard frames are never written with custom fields.
- **Settings ordering**: fixed `Registry:BuildControls` to render generated
  feature/option rows before custom `controls`, matching the documented settings
  schema order and placing maintenance buttons after behavior settings.
- **Tests**: added `window move settings and live movement work` covering
  classification/defaults/controls, drag + Shift gating, saved session position
  reapply on show, permanent position/scale storage, Ctrl+wheel scaling,
  scope detach, reset buttons, and full disable cleanup; `check_v2.py` passes
  and `tests/v2/run.lua` reports 42/42 passed.

### Waypoint display + companion SavedVariables load-order fix

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 12 -Full`
  before edits (SavedVariables 19:54:40). No live Waypoint/view errors; the ring
  buffer still contains the older StatsPanel secret-number and `list:bind`
  entries from previously loaded builds (both guarded in current source).
- **Root cause (SavedVariables timing)**: WoW loads an addon's SavedVariables
  *after* its Lua files execute, before `ADDON_LOADED`. Companion `Manifest.lua`
  files call `DefineModule` while their SavedVariables global is still nil, so
  `Storage:EnsureModuleDB` created a temporary table and `module.db` pointed to
  it; WoW then overwrote the global with the persisted table. This orphaned all
  legacy companion DBs (Waypoint, Leveling, Inventory, Fishing, Cooking,
  Archaeology, Macros), so data displayed only in-memory and was lost on
  `/reload` (Waypoint appeared empty / couldn't show saved waypoints). Teleport
  was unaffected only because its DB was newly created in v2.
  - Added `## LoadSavedVariablesFirst: 1` to all 8 companion TOCs so their
    SavedVariables are ready before `DefineModule` prepares them.
  - Added host `Registry:OnAddonLoaded(loaded)` called from the host
    `ADDON_LOADED` handler to rebind `module.db` / `module.settings` (and view
    context) to the real persisted SavedVariables table and seed defaults once
    the companion's `ADDON_LOADED` fires, independent of the TOC directive.
- **Waypoint fixes**:
  - Added one-time legacy `pins`/`activePinID` → `data.waypoints`/`trackedId`
    migration, normalizing title/map/coordinates/created time so old saved
    waypoints display in the v2 list.
  - Robust secret-safe player position/map reads (vector `GetXY`, `.x/.y`,
    fallback API, no secret arithmetic); native map pin now requires a valid
    `UiMapPoint`, checks `CanSetUserWaypointOnMap`, verifies
    `SetUserWaypoint` result, super-tracks the pin, and reports localized
    failure reasons instead of failing silently. Native pin re-applies on
    feature activation and `PLAYER_ENTERING_WORLD`; Nav status reflects the
    actual Blizzard user waypoint instead of always claiming pinned.
  - Adding a waypoint now also tracks it immediately (legacy auto-track
    behavior) so it displays in the navigation view and on the map; list rows
    use the full 924 px content width with adjusted columns.
- **Tests**: added `waypoint companion rebinds SavedVariables and migrates legacy
  pins` covering the TOC directive, late DB rebind, legacy pin migration +
  active tracking, native `UiMapPoint`/super-track calls and pin status;
  `check_v2.py` passes and `tests/v2/run.lua` reports 41/41 passed.

### Recent loot full width + money/currency display fix

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` before
  edits. SavedVariables (19:24, previously loaded build) still lists the earlier
  StatsPanel/Teleport/`list:bind` entries; no loot view errors.
- **Full-width list**: the recent loot list row width now matches the content
  width minus the 24 px scrollbar gutter (`rowWidth = 924` instead of 880), and
  columns are right-anchored (time at `-8` from row right, quality/count to its
  left) with the name width derived from remaining space; row labels disable
  word wrap so every record stays on one 28 px row.
- **Money/currency display**: `ScanLootSlots` now captures the full retail
  `GetLootSlotInfo` tuple (`currencyID`, `quality`, ..., `isCoin`), records coin
  rows as `kind = "money"` with parsed copper value, currency rows as
  `kind = "currency"` (currencyID/icon/count) and items as `kind = "item"`.
  Money rows display a single-line formatted amount in gold accent with blank
  count/quality columns (no more `x0`/`普通` or multi-line overlap), currency rows
  keep their icon/count/quality, and the summary excludes money from the item
  total. Legacy saved money entries are normalized on refresh (multi-line coin
  names parsed and reformatted via `UI:FormatMoney`; zh/en coin text, commas
  and non-breaking spaces tolerated).
- **Tests**: added `recent loot fills width and formats money cleanly` covering
  width/layout, legacy normalization, money/currency/item rows, summary counts
  and the full loot scan API tuple; `check_v2.py` passes and
  `tests/v2/run.lua` reports 40/40 passed.

### Action bar settings expansion + effectiveness fixes

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` before
  edits. SavedVariables (19:15, prior loaded build) still contains the old
  `StatsPanel.lua:45` secret-number errors, Teleport `[blocked]` line 252 and
  `list:bind` entries; no action bar errors.
- **Expanded settings (EnhanceQoL/SKTools-inspired, defaults on)**: Action Bars
  now exposes 8 features with 9 sub-options:
  - Appearance: `hideArt` (hide background / end caps / page number sub-options,
    default on; targets retail `MainMenuBarArtFrame` fields including
    `PageNumber`, `ActionBarUpButton`/`ActionBarDownButton`), `hideBorders`
    (default on), `cropIcons` (default on; live `cropInset` slider 0.02–0.20,
    default 0.10) and `hideAssistedRotation` (default on).
  - Text: `hideText` (default on; separate `hideKeybinds` and `hideMacroNames`
    options, default on), `shortHotkeys` (default on; EQOL-style SM3/S1/MWU
    abbreviations using localized key tokens) and `textStyle` (default on;
    keybind/macro font size sliders and outline select with NONE option).
  - Gameplay: `redRange` (default on; SKTools-style out-of-range red tint driven
    by `ACTION_RANGE_CHECK_UPDATE`, re-applied after `UpdateUsable`, with secret
    value guards and out-of-combat slot mapping).
- **Why the old settings did not take effect**: `ForEachActionButton` only
  handled `ActionButton` and a non-existent `MultiActionButton` prefix, missing
  every extra/pet/stance bar; `hideArt` missed retail `PageNumber`/child fields
  and never re-applied after Blizzard showed art again; `hideText` hid regions
  once with no `OnShow`/update hooks; `cropIcons` could fall back to
  `NormalTexture` (the border) instead of the icon texture. Now all retail bar
  prefixes (`MultiBarBottomLeft/Right`, `Right`, `Left`, `5`–`8`, `Pet`,
  `Stance`, `ExtraAction`) are covered, Show callbacks and
  `UpdateButtonArt`/`UpdateHotkeys`/`UpdateUsable` mixin listeners re-apply live,
  and cleanup restores art, borders, text, fonts, texcoords and tints.
- **Tests/docs**: added action bar fixtures plus assertions for defaults,
  generated controls, every feature/option live apply, hooks, secret safety and
  disable cleanup; `check_v2.py` passes and `tests/v2/run.lua` reports 39/39
  passed.

### Teleport compendium grouping + secure casting fix

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` before
  edits. Latest SavedVariables (18:48) contains six `StatsPanel.lua:45` secret
  number comparison errors from the previously installed build (pending source
  now guards every numeric read with `IsSecretValue`/`ReadNumber`), three old
  `list:bind` `SetVertexColor` entries, and a live teleport `[blocked]` entry at
  `WarbandMate_Teleport/Views.lua:252` (`UseItemByName` protected call).
- **Teleport casting fix**: removed insecure `UseItemByName` / container calls
  and the insecure row `onSelect` cast. All teleport rows now use pooled
  `SecureActionButtonTemplate` buttons: spells set `type1 = "spell"` +
  `spell1 = id` (+ `unit = "player"`/`checkselfcast`), items/toys set
  `type1 = "macro"` + `macrotext1 = "/use item:<id>"`. Buttons register both
  `AnyUp` and `AnyDown` so casting works under either `ActionButtonUseKeyDown`
  CVar state, and right-click attributes stay unset. Also extended
  `UI:CreateSecureActionRow` with the same click registration plus
  `SetItem`/`SetToy`/`ClearAction`.
- **Grouping & layout (EnhanceQoL compendium logic)**: added host
  `UI:CreateGroupedActionGrid` (section headers + 2-column pooled secure action
  rows, 28 px pitch, 8 px icon inset and 34 px label inset, scroll-restoring,
  empty state) and
  rebuilt the Teleport view around it. Sections follow the compendium order:
  `收藏` (favorites, when any), `常用` (hearthstones + class teleports), then
  expansions newest to oldest (`至暗之夜` → `地心之战` → `巨龙时代` →
  `暗影国度` → `争霸艾泽拉斯` → `军团再临` → `德拉诺之王` → `熊猫人之谜` →
  `大地的裂变` → `巫妖王之怒` → `燃烧的远征` → `经典旧世`). Each section is sorted
  by localized name; search matches names, kind labels, section titles and IDs.
  Right-click toggles a persistent favorite (stored in
  `WarbandMate_TeleportDB.teleportFavorites`) with star overlay and moves the row
  into/out of the top `收藏` section.
- **Catalog cleanup**: replaced invalid IDs `23486/23489` with the intended
  classic engineering teleports (`18986/18984`), `36954/36955` with TBC
  `30544`, and corrected icon/kind resolution for hearthstone toys.
- **Tests/docs**: added grouped-grid, secure attribute, search, favorite and
  catalog assertions in `tests/v2/run.lua`; updated UI_STANDARD/COMPONENTS.
  `check_v2.py` passes and `tests/v2/run.lua` reports 38/38 passed.

### Panel movement controls + titleless Stats/Fishing panels

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables (saved 18:48) still lists only the historical old
  StatsPanel line-45/Teleport/`list:bind` ring-buffer entries; no new live error.
- **Shared movement controls**: added `UI:EnablePanelDrag` and
  `UI:IsMoveModifierDown` helpers with lock switch (`allowMove`, default true)
  and configurable modifier (`moveModifier`: Shift default / Ctrl / Alt).
  Wired into Leveling HUD, Stats Panel and Fishing HUD options; callbacks read
  live option values and only call `StartMoving` when allowed, preserving
  dragged positions and clamped screen bounds.
- **Stats Panel redesign**: removed the title label; dropped obsolete Health,
  Power and Gold rows/options; concentrated on `装等` (item level),
  primary `属性` (only the active main attribute, plus stamina and armor; unused
  primary stats hidden) and `强化属性` (crit, haste, mastery, versatility,
  movement speed) with all two-character row labels, left-aligned labels at
  `x=10`, right-aligned values at `x=-10`, compact row pitch and dynamic height.
- **Fishing HUD redesign**: removed the title label; shortened labels to
  `抛竿/渔获/上钩/用时/最佳/区域`; hides unavailable placeholder rows (`--` rate,
  time, best) and reflows compactly with aligned left labels/right values and
  dynamic panel height. Added allowMove/moveModifier feature options.
- **Tests/docs**: added shared drag/modifier assertions, stats/fishing layout
  and option tests; updated UI_STANDARD/COMPONENTS; `check_v2.py` passes and
  `tests/v2/run.lua` reports 37/37 passed.

### Slider arrow buttons + settings group header dividers

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 8 -Full`
  before edits; SavedVariables (saved 18:11) still carries only obsolete
  StatsPanel/Teleport/`list:bind` ring-buffer entries; no new live error.
- **Slider step buttons**: replaced the tiny `-` / `+` glyphs with dedicated
  antialiased arrow textures (`media\ui_arrow_left.tga`,
  `media\ui_arrow_right.tga`, 5×8 display size) on the 20×20 buttons, with
  matching hover tint and 1 px press travel. Tightened slider spacing:
  `sliderGap=4` (was 6) and `sliderValueWidth=30` (was 44) so the right arrow
  and numeric readout sit close together.
- **Settings group headers**: `Renderer` now places a bottom hairline using the
  new `UI:CreateSettingDivider` helper (same border/alpha formula as
  `CreateSettingRow`) under every group header; `settingHeaderHeight` raised to
  28 with symmetric 7 px top/bottom padding around the gold header text. The
  first row below a header is now visually bracketed by dividers above and
  below.
- **Tests/docs**: added assertions for arrow textures/sizes, tightened slider
  tokens, group header divider height/color parity and header spacing;
  `check_v2.py` passes and `tests/v2/run.lua` reports 36/36 passed.

### Leveling HUD spacing/copy refinement

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables (saved 17:40) still shows only historical old
  StatsPanel/Teleport/`list:bind` entries; no new live error.
- **Top reserved space**: `levelingBarTop` increased `13 → 24` (frame
  `450 × 64`) so the level/XP row sits comfortably inside the component with
  breathing room above it.
- **Progress bar / text lift**: `levelingBarHeight` increased `10 → 12`;
  bar text now overlaps only the top `3px` of the bar (`levelingTopTextOverlap
  = 3`, previously 8px) so the row appears lifted; bar/overlay micro-gradients
  remain.
- **Second row lift**: `levelingBottomGap` reduced `12 → 8` to bring the
  ETA/completed/rested row closer to the bar; label-to-value gap tuned to `5`.
- **Copy simplified**: removed colons from `预计升级`, `已完成`, `双倍`
  (English `Time to level`, `Completed`, `Rested`) and kept the concise
  one-line ETA/percentage format.
- **Tests**: updated geometry/copy assertions; `check_v2.py` passes and
  `tests/v2/run.lua` reports 36/36 passed.

### Global game constants, character summary and auto HUD

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables (saved 17:40) still lists the historical old
  StatsPanel/Teleport/`list:bind` entries (installed StatsPanel line 45 is a
  comment; old entries persist in the ring buffer); no new live error.
- **Official APIs evaluation**: WoW exposes `GetMaxPlayerLevel()`,
  `GetMaxLevelForPlayerExpansion()`, `GetMaxLevelForLatestExpansion()`,
  `GetMaxLevelForExpansionLevel(level)`, `GetExpansionLevel()`,
  `GetMaximumExpansionLevel()`, `GetBuildInfo()` (patch/build/interface) and
  `WOW_PROJECT_ID`; `MAX_PLAYER_LEVEL` is only a fallback. Level changes can
  fire `PLAYER_MAX_LEVEL_UPDATE`, `UPDATE_EXPANSION_LEVEL` and
  `MAX_EXPANSION_LEVEL_UPDATED`. The previous overview used the non-standard
  `GetMaxLevelForPlayer` first, so max-level counts could fall back to stale
  data.
- **Host `Core/GameInfo.lua`**: added persisted global parameters in
  `WarbandMateDB.global.game` (`addonVersion`, `schemaVersion`, `clientVersion`,
  `buildNumber`, `buildDate`, `interfaceVersion`, `projectID`, `project`,
  `expansionLevel`, `maxExpansionLevel`, `maxLevel`, `latestMaxLevel`,
  `playerExpansionMaxLevel`, source, timestamps) and
  `WarbandMateDB.global.characterSummary` (`totalCharacters`, `maxLevel`,
  `maxLevelCount`, `highestLevel`, `currentLevel`, `currentAtMaxLevel`).
  Refreshes on login, entering world, level-up, zone changes and cap/expansion
  events; exposed via `WarbandMateAPI:GetGameInfo()`, `GetMaxPlayerLevel()`,
  `IsMaxLevel()`, `GetCharacterSummary()` and the versioned `game` service.
- **Roster integration**: `CharacterData` uses the centralized cap, refreshes
  the summary after character/gold snapshots and character removal, and records
  a snapshot on `PLAYER_LEVEL_UP`. About diagnostics and `/wm version` now show
  client version, max level and max-level character count.
- **Auto leveling HUD**: `leveling.hud` is now enabled by default so it loads
  automatically while the current character is below the current max level;
  it hides at max level and reappears if the cap increases or the character is
  below cap again. One-time migration turns the old opt-in default on once and
  preserves explicit disables afterward; at max level the frame is not created
  until needed, and the timer skips work while hidden.
- **Tests**: added global constants/API/summary/dynamic-cap tests plus HUD
  auto-enable, auto-hide at cap and auto-show below cap assertions;
  `check_v2.py` passes and `tests/v2/run.lua` reports 36/36 passed.

### Leveling HUD centered top + visual polish

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 8 -Full`
  before edits; SavedVariables (saved 17:40) still lists historical
  `StatsPanel.lua:45` (installed line 45 is now a comment; old error entries
  persist in the ring buffer) and older Teleport/`list:bind` entries; no new
  HUD error appeared.
- **Placement**: the leveling HUD default moved from top-left `x=24, y=-150`
  to horizontally centered at the top with a `24` px inset (`TOPLEFT` UIParent
  `x=(uiWidth-width)/2, y=-24`); legacy saved `{24,-150}` positions are cleared
  and migrated to the new default. Drag-save now normalizes any anchor/relative
  point to clamped top-left offsets, so dragging from the centered anchor still
  persists correctly. `ApplyHudPosition` clamps within `UIParent`.
- **Design polish (UI/UX analysis)**:
  - **Height/legibility**: elevated the slim 8 px bar to 10 px (frame 56 px),
    giving the progress readout more presence without competing with the level
    title or bottom stats.
  - **Micro-gradient**: current XP fill now uses a restrained horizontal
    green micro-gradient (`levelingFillStart → levelingFillEnd`) instead of a
    near-flat fill; completed and rested overlays use matching subtle horizontal
    gradients so all segments read as one native material.
  - **Depth cue**: added a crisp 1 px top highlight (`levelingSheen`) over the
    current XP fill for a subtle beveled status-bar feel.
  - **Hierarchy/spacing**: level title uses warm `value` ivory, XP/percent text
    stays crisp white, bottom stat labels soften to `label` while values keep
    their accent colors; bottom group gap increased to 10 px and row gap to
    12 px so groups read cleanly.
- **Docs/tests**: updated design tokens and component docs; `check_v2.py` passes
  and `tests/v2/run.lua` reports 35/35 passed (including HUD default centered
  coordinates, normalized drag save and gradient/sheen assertions).

### Main window opens centered + legacy bottom-left position fix

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables (saved 16:32) still lists the historical
  `StatsPanel.lua:45` secret-value, Teleport `blocked` and `list:bind` entries
  from older builds; no new error category appeared.
- **Cause**: `EnsureFrame` initially anchored the window `CENTER`, but
  `SaveWindowPosition` treated the `CENTER` anchor's `x, y` as bottom-left
  offsets and clamped them to `0, 0`. The saved `windowPosition = { x = 0, y = 0 }`
  then reopened the window via `TOPLEFT / BOTTOMLEFT` at the screen's bottom-left.
- **Fix**: `ApplyWindowPosition` now explicitly recenters when no position is
  saved and treats a legacy unmarked `{0, 0}` as missing (clearing it); all
  other saved positions are still clamped and restored. `SaveWindowPosition`
  converts the frame's anchor point + `relativePoint` into real UIParent
  bottom-left offsets and marks dragged positions with `custom = true`, so an
  intentional bottom-left drag is preserved.
- **Tests**: added assertions for default centered open, legacy `{0, 0}`
  migration and saving a `CENTER`-anchored window as real centered offsets;
  `check_v2.py` passes and `tests/v2/run.lua` reports 35/35 passed.

### Reference-style leveling HUD + host business component

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 16:04) still repeats the historical 15:46
  StatsPanel secret-number compare (already fixed in current source: `ReadNumber`
  guards secret values before NaN/infinity checks), older-build Teleport
  `blocked/UNKNOWN` (now handled by the secure action row overlay), `list:bind`
  `Backdrop.lua` `SetVertexColor` entries and the pre-fix `Chat.lua` `ctx` error.
  No new current-source errors were present; `/reload` is needed after deploy
  to flush the saved-variable log and re-check.
- **Reference panel analysis (KP_XPBar geometry)**: the reference is a 450×8 px
  flat bar with a 20 px outlined level label overlapping the left end, 12 px
  outlined XP/percent text sitting on the bar, and a second row 11 px below the
  bar: ETA + XP/hour on the left, colored `已完成`/`双倍` stats right-aligned with
  an 8 px stat gap and 4 px label/value gap. The bar layers normal XP fill,
  rested range (blue), pending quest XP after completed XP (yellow) and
  completed quest XP (orange), clipped to 100%; the right percentage appends
  the projected `(current + completed)` value only when completed quest XP > 0.
- **New host business component**: added `UI:CreateLevelingBar(parent, opts)` in
  `UI/Business.lua` (host-owned frame/texture creation) reproducing the layout
  1:1 except colors: transparent movable frame, 8 px bar, `Style` outline fonts
  (`levelingTitle`/`levelingText` + `Style.textFlags` via new
  `UI:StyleOutlinedText`), layered `restedFill`/`pendingFill`/`completedFill`/
  `currentFill`, bottom-right stat chaining that reflows when options hide
  either stat, option toggles, drag/right-click hooks. Theme colors live in
  `Style.colors.levelingCompleted/levelingPending/levelingRested` and geometry
  in `Style.sizes/spacing.leveling*` tokens.
- **Leveling module**: the floating HUD feature now uses the component; compact
  `万/亿`/`K/M` and comma formatting, `预计升级` ETA + hourly XP, `已完成` and
  `双倍` percentages, projected percent in parentheses, quest-log XP scanning
  (`GetQuestLogRewardXP` + `C_QuestLog` complete checks on quest/level events)
  and right-click opens Leveling settings. HUD options now mirror the reference
  (`showLevel`, `showXp`, `showCompleted`, `showPending`, `showRested`,
  `showRate`); old session/level-time/session-level rows are removed from the
  HUD settings.
- **Docs/tests**: updated `docs/v2/COMPONENTS.md`, `UI_STANDARD.md`,
  `CONTRACT.md`, `ARCHITECTURE.md`; added component geometry/layer/option tests
  and a quest-XP scan/HUD payload test; `check_v2.py` passes and
  `tests/v2/run.lua` reports 35/35 passed.

### Tab pixel-seam fix + Names filters trimmed to faction/class

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 16:04) still lists the historical 15:46
  StatsPanel secret-number error (already fixed in current source) plus old
  blocked/`list:bind`/`ctx` ring-buffer entries; no unaddressed source error.
- **Tab border asset repaired**: the generated `ui_round_top_3_border.tga`
  was completely transparent due to an incorrect SDF/inset calculation, so top
  tabs had no rendered 1px edge. Regenerated both `ui_round_top_3_border.tga`
  (top/left/right, bottom open, left/right edges reach the final pixel row) and
  `ui_round_3_border.tga` (full ring) with antialiased corners. Top tabs now
  draw the same flat `windowEdge` 1px border as the content panel down to the
  panel seam.
- **No seam line under tabs**: removed the content panel's 1px top highlight
  sheen (`StyleWindowPanel highlight=0`) because the attached tab already ends
  at exact `windowSurface`; the extra row no longer appears as a 1px bright
  line below the active tab.
- **Integer tab geometry**: `FitTabWidths` now rounds all tab widths to whole
  pixels and the fit branches floor fractional widths, so tab fills/borders and
  x positions never land on half pixels; tests assert integer widths/positions.
- **Names page filters**: removed the `主题` (dimension) and `文化` (culture)
  dropdowns and their state; only `阵营` (x0, width 150) and `职业` (x158,
  width 160) remain, feeding `GetFiltered(faction, "All", classToken, "All")`.
  Detail info fields (including culture/theme text) remain informational.
- **Tests**: `check_v2.py` passes; `tests/v2/run.lua` 33/33 passes.

### Hide tooltip scrollbars when content fits

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 5 -Full` shows
  SavedVariables (saved 16:04) contains the historical 15:46 StatsPanel
  secret-number error already fixed in current source plus older-build
  blocked/`list:bind`/`ctx` ring-buffer entries; `/reload` in game is required
  to flush fresh entries.
- **Cause**: WoW can report a tiny positive `GetVerticalScrollRange()` (for
  example fractional/1 px from rounded text-height measurements), so the slim
  tooltip scrollbar showed a full-height thumb even when content fit.
- **Fix**: `ShowStructuredTooltip` now explicitly flags a fit override
  (`contentHeight <= visibleHeight`) on the scroll frame; `AttachSlimScrollBar`
  hides the bar when that flag is set, when `range <= 1`, or when the scroll
  child is no taller than the viewport (+1 px rounding tolerance), and resets
  scroll to 0. Overflowing tooltips still show/interact with the scrollbar.
- **Tests**: added overflow-visible, fit-hidden, and fractional-1 px range
  regression assertions; 33 tests and `check_v2.py` pass.

### Page-header spacing + simplified step-button slider

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables remains stale (saved 02:33) with the already
  fixed StatsPanel secret-number error and old blocked/`list:bind`/`ctx`
  entries; `/reload` in game is required to flush a fresh log.
- **Page title/description breathing room**: `AddPageHeader` description offset
  moved from `-18` to `-26`; shared `pageHeaderHeight=50`, `subtabOffset=50`,
  `subtabContentOffset=90` (was 42/42/82) keep 10 px before content/sub-tabs.
- **Slider simplification**: `CreateSlider` is now a single 24 px row:
  - left `-` / right `+` 20×20 step buttons replace min/max labels; each click
    advances one `step`, fires `onChange` and `onCommit`, and respects disabled;
  - removed the right EditBox and all manual input/percent parsing; the current
    value is a borderless right-aligned label (`sliderValueWidth=44`) showing
    only the numeric token with no unit (`2000`, `50`, `2.6`, `94`, `45`);
  - slider row height `settingRowSlider=32`; renderer centers label and slider;
  - wheel/thumb drag/snap/programmatic guards and commit-on-mouse-up retained.
- **Tests/docs**: updated slider tests for step buttons, unit-free readout,
  no edit/min/max widgets, disable behavior; added page-header offset/height
  regression assertions; 33 tests and `check_v2.py` pass.

### Compact dropdown arrow texture

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables is still stale (saved 02:33) with the already
  fixed StatsPanel secret-number historical error and old
  blocked/`list:bind`/`ctx` entries; `/reload` in game is required to flush.
- **Dropdown arrow**: replaced the large `▼/▲` font glyph with a compact
  antialiased 7×4 triangle texture (`media/ui_dropdown_arrow.tga`) whose
  vertical texture coordinate flips on open; tokenized as
  `Style.sizes.dropdownArrowWidth=7`, `dropdownArrowHeight=4`, right inset
  8 px, colored muted -> text on hover -> accent when open. This keeps the
  caret visually subordinate to the control label at both 22 and 24 px heights.
- **Tests**: assert the compact arrow texture dimensions and vertical flip on
  open/close; 33 tests and `check_v2.py` pass.

### Official-style main button face with restrained bevel and interaction states

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; the SavedVariables file is stale (saved 02:33, prior deploy)
  and still shows the `StatsPanel.lua:45` secret-value comparison error already
  fixed in current source plus historical old-build blocked/`list:bind`/`ctx`
  entries. `/reload` in game is needed to flush and confirm a fresh log.
- **One main button style**: added `buttonTop/Bottom`, `buttonHoverTop/Bottom`,
  `buttonPressedTop/Bottom`, `buttonSelectedTop/Bottom`,
  `buttonDisabledTop/Bottom`, `buttonEdge*` tokens and mapped them into
  `SURFACE_GRADIENTS`. Buttons now use a subtle official-WoW-like vertical
  bevel (lighter top, darker bottom), 1 px flat edge and 1 px top highlight.
  Default/ghost/primary/destructive share this exact face; primary and
  destructive only tint text (accent/bad).
- **Interaction states only**: normal -> hover lightens the same face and edge;
  pressed recesses the same face and moves label/icon down 1 px; selected tints
  the same face with accent edge; disabled uses the dimmed variant of the same
  face plus `disabledAlpha`; release restores position and face.
- **Tests/docs**: regression test covers subtle top>bottom gradient, hover,
  pressed 1 px travel, selected/disabled states and cross-variant face parity;
  updated `UI_STANDARD.md` / `COMPONENTS.md`. `check_v2.py` and 33 tests pass.

### Rounded tab states linked to page panel + StatsPanel secret-number fix

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; new current-version entries:
  - `[feature:statspanel:statspanel.show] StatsPanel.lua:45 attempt to compare
    local 'value' (a secret number value...)` — fixed by checking
    `issecretvalue`/`canaccessvalue` before any NaN/infinity comparison in
    `ReadNumber`; secret numbers now safely render as `--`.
  - Older historical `[blocked] UNKNOWN()` (Teleport spell-row 00:47),
    `[list:bind] Backdrop.lua` and pre-fix `ctx` entries remain from older
    builds only.
- **Tab state tokens**: added `tabIdleTop/Bottom`, `tabHoverTop/Bottom` and
  updated `tabActiveTop/Bottom`. All three states are visible (none fully
  transparent), and all three end at the exact opaque `windowSurface` RGB so
  they merge into the page panel with no seam. Gradients are restrained
  charcoal/warm-charcoal instead of a bright amber tab against a black panel.
- **Tab borders**: added 9-slice `ui_round_top_3_border.tga` and
  `ui_round_3_border.tga` edge-only masks (top/left/right for attached top
  tabs, full ring for sub-tabs), tinted with the same flat `windowEdge` token
  as the content panel. Tabs overlap the panel top edge by 1 px for all states
  so the panel border pixel is replaced cleanly; `1 px` top highlight line marks
  the active tab. No bottom divider.
- **Tests/docs**: added tab state/border assertions and a secret-number
  StatsPanel regression test; 33 tests and `check_v2.py` pass; updated
  `UI_STANDARD.md` / `COMPONENTS.md`.

### Screenshot-driven component fixes: scrollbars, unified buttons, tooltips, names layout

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 01:17) only repeats the historical 00:47
  Teleport spell-row `[blocked]` entry (already replaced with the secure action
  overlay) and old-build `list:bind`/`ctx` entries; no new error.
- **Scrollbar position**: `CreateScrollFrame` now places the slim scrollbar in
  the reserved right gutter (`rightOffset = 4 - rightInset`) instead of 16 px
  *inside* the content viewport, fixing overlap with list text/coins/names and
  putting dropdown/tooltip/list bars flush to the right edge with 4 px margin.
  Dropdown scrollbar visibility is refreshed after the menu is shown.
- **Scrollbar mouse release**: dragging stops on `OnMouseUp` and also self-checks
  `IsMouseButtonDown("LeftButton")` in the drag update, so releasing outside the
  5 px thumb can no longer leave the thumb sticking to the cursor.
- **Names layout root cause**: the Names list holder panel had anchors but no
  width (defaulting to 100 px), clipping rows/scrollbar at the left edge;
  `BuildNamesView` now sets the left column width to 468 px like the other
  1:1 views.
- **Unified button styles**: default and ghost variants now share one
  native-style flat button face (`surfacePanel` + 1 px `border`, hover
  `surfaceHover`/`borderStrong`, pressed `surfaceInset`). Primary uses the same
  face with muted bronze `surfaceSelected` fill + accent text/border; destructive
  uses the same face with red text and only tints the fill on hover/press. Removed
  all remaining button gradients/glow variables so rows of actions read as one
  system.
- **Hover tooltip redesign**:
  - Fixed stale recycled field rows overlapping description text (all pooled
    field rows are hidden at the start of each tooltip build; empty/removed
    fields cannot leak across tooltips).
  - Settings tooltips no longer force width 340; text-only tooltips auto-size
    between 160-322 px based on measured title/description width, with 10 px
    left / 12 px right / 8 px vertical padding, 14-16 px measured line heights
    (uses `GetStringHeight`/`GetNumLines` with a UTF-8-aware fallback estimate),
    darker `surfaceInset` background, flat `borderStrong` border, warm value
    title text, 40 px default preview, and a thin 4 px scrollbar that hides when
    content fits.
- **Tests**: updated regressions for scrollbar gutter placement, unified
  default/ghost button face, compact tooltip auto-width and stale/empty field
  hiding; `check_v2.py` and 32 tests pass.

### Gradient policy: flat large surfaces, micro-gradients only on compact controls

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 01:17) still only shows the historical
  00:47 Teleport spell-row blocked entry and old-build `list:bind`/`ctx`
  entries; no new errors.
- **Large components are flat**: removed all `*Top/*Bottom` gradient tokens and
  `SURFACE_GRADIENTS` mappings for large/static areas (window/page panel,
  `surface*`, `surfacePanel`, `surfaceInset`, `surfaceHover`, `surfaceSelected`,
  `surfaceDanger`, `surfaceDangerPressed`, `tile`, `tileHover`,
  `progressTrack`, `scrollTrack`, `scrollThumb`, `scrollThumbHover`). Flat
  surfaces now tint rounded masks via vertex color (`SetTextureColor`) instead
  of writing a same-color gradient; gradient state is only created on compact
  controls that explicitly need it, and a `gradientActive` guard clears it when
  switching back to a flat fill.
- **1 px detail lines instead of gradient sheens**: `UI:SetSurfaceSheen` now
  draws a crisp 1 px top inner highlight (raised surfaces) or 1 px top inset
  shadow line (recessed fields) via `SetColorTexture`; the tab highlighter uses
  the same 1 px line. No vertical gradient wash remains on panels, inputs or
  tabs.
- **Gradient scope**: only compact controls keep vertical micro-gradients —
  primary accent/hover/pressed buttons, destructive accent fill, checkbox accent
  fill, 4 px slider track/fill, progress fill, and the attached active tab
  gradient merging into the flat `windowSurface` panel color. Scrollbar
  hover/drag uses flat colors; dropdown rows stay flat.
- **Tests/docs**: updated tests to assert large window/panel/input surfaces have
  no gradient state, borders remain flat, and highlights are 1 px lines; updated
  `UI_STANDARD.md` and `COMPONENTS.md` to document the gradient policy.

### Settings row component owns dimming state

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 01:17) still only shows the historical
  00:47 Teleport spell-row blocked entry (already fixed with the secure action
  overlay) and older-build `list:bind`/`ctx` entries; no new errors.
- **Encapsulation**: `UI:CreateSettingRow` now exposes `row:SetDimmed(dimmed)`
  and `row:IsDimmed()`. The component adjusts hover/base background alpha
  internally; `Settings/Renderer.lua` only calls `entry.row:SetDimmed(not
  enabled)` instead of reaching into `row.background:SetAlpha`.
- **Tests**: component test covers dimmed hover alpha reduction; renderer test
  verifies disabled/enabled rows are dimmed through the component API.

### Settings rows: transparent by default

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 01:17) still shows the historical
  `[blocked] UNKNOWN() blocked` entry from 00:47 (Teleport spell row, already
  fixed by the `SecureActionButtonTemplate` overlay) plus old-build
  `[list:bind]`/`ctx` entries; no new error after the latest deploy.
- **Native-style row state**: `UI:CreateSettingRow` no longer applies an
  always-on `rowEven` background. Rows are transparent so the page panel shows
  through, keep only a faint 1 px bottom hairline, and show a subtle `rowHover`
  highlight only while the row/label/control is hovered. Optional
  `opts.background` still enables a persistent fill for custom callers.
- **Tests**: assert setting rows are hidden at rest, show on hover, and hide
  again on leave.

### Restrained 1-pixel visual pass after screenshot review

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 00:42) still only repeats the historical
  `[list:bind] Backdrop.lua` and pre-fix `ctx` entries from older builds; no new
  2.0.0 error type is present.
- **Why the previous pass looked off**: corners (8 px panels/tabs, 6 px cards,
  4 px controls) were too round for WoW's compact panels; borders used a
  top-to-bottom gradient that read as a glow; every component carried shadow or
  hover/focus glow plus high-contrast gradients, so states competed with content.
- **Restrained tokens**: `Style.radii` is now `panel/card/tab=3 px`,
  `control/inset=2 px`, `xl=4 px`; all surface fills are subtle micro-gradients
  with contrast reduced to a few 1/255 steps; `border*` and `windowEdge` are
  flat 1 px single colors (all border gradient tokens removed). Outer shadow
  and glow rendering was removed from `UI:ApplySurface`; only a faint top
  highlight or inset shadow (`1 px`-level alpha) remains. Legacy `SetGlow` is a
  no-op compatibility hook and `effects` glow/shadow entries are zero.
- **Component restraint**: removed shadow/glow options from panels, cards,
  buttons, inputs, dropdown menus, tooltips, badges, tiles and business icon
  buttons; hover/focus/selected states now change flat border and surface
  colors only (gold 1 px focus border instead of a focus halo). Tabs use a
  3 px top-only mask; menus/cards share the same 3 px radius. List rows and
  setting rows are flat native-style strips with 1 px hairlines rather than
  rounded blocks; this also fixes the white setting-row backgrounds seen in the
  settings screenshots by avoiding sliced vertex-alpha rows with separate
  `SetAlpha` syncing.
- **Assets/tests/docs**: removed unused 6/8 px and glow TGAs, leaving only
  `ui_round_2/3/4.tga` and `ui_round_top_3.tga`; updated regression tests to
  assert restrained radii, flat borders, no glow/shadow layers, subtle
  micro-gradients and flat setting-row backgrounds; updated `UI_STANDARD.md`
  and `COMPONENTS.md`.

### Modern rounded surface system for all custom components

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 00:42) only repeats the historical
  `[list:bind] Backdrop.lua` and pre-fix `ctx` entries from older builds. Current
  source already contains the corrected `activate(ctx)` and card color paths;
  no new 2.0.0 error type is present. `/reload` after deploy flushes a fresh log.
- **Unified surface renderer**: added `UI:ApplySurface` in `UI/Style.lua`, a
  shared layer stack (soft outer shadow, optional outer glow, 1 px bevel border,
  micro-gradient fill, top highlight or inner-shadow sheen) rendered from
  antialiased 9-slice rounded mask TGAs under `addons/WarbandMate/media/`
  (`ui_round_{2,3,4,6,8}.tga`, `ui_round_top_6.tga`, `ui_round_glow_*.tga`).
  `SetTextureSliceMargins` keeps corners crisp at any size; `SetBackdrop` flat
  square surfaces are no longer used by the component library.
- **Tokens**: added paired top/bottom surface, fill, track, thumb, accent,
  danger, border and window-edge gradient tokens; `Style.radii` (2/3/4/6/8 px),
  `Style.effects` (highlight, insetShadow, shadow, hover/focus/selected glow)
  and `Style.surfaceAssets`. Existing single-color tokens and `SetBackdropColors`
  APIs remain supported.
- **Component polish**: panels/cards/tooltips/dropdown menus use rounded corners,
  micro-gradients, bevel borders, top sheen and soft shadows; buttons, checkboxes,
  inputs, search boxes, text areas, dropdowns, sliders, scrollbars, list rows,
  progress bars, icon tiles, badges, setting rows and business icon buttons use
  rounded fills with hover/focus/selected outer glow, inset shadows on recessed
  fields, rounded slider/scrollbar tracks and thumbs, and accent-gradient
  checkboxes. Top page tabs use a top-only rounded mask with a soft highlight
  sheen; sub-tabs use fully rounded surfaces.
- **Docs/tests**: updated `UI_STANDARD.md` and `COMPONENTS.md`; extended the
  headless stub to record gradients/slice margins/vertex colors and added
  regression assertions for rounded masks, gradients, inset shadows, hover
  glow on buttons and focus glow on inputs.

### Pixel layout pass: symmetric window panel and attached downward tabs

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 00:22) still contains the historical
  `[list:bind] Backdrop.lua` and pre-fix `ctx` entries from older builds. The
  current source already has the corrected `activate(ctx)` signatures and
  card color handling (covered by the lifecycle regression test); no new 2.0.0
  error type is present. Run `/reload` after deploying to flush a fresh log.
- **Symmetric panel margins**: the page panel insets are now equal on the left,
  right and bottom (`windowPanelLeft/Right/Bottom=16`), the 948 px content
  column is centered with `windowContentLeft/Right=36` and uniform `20` px
  padding on all four sides, and the window width is derived from those tokens
  (`1020 × 698`, replacing the asymmetric `14/30/16` insets of `1032 × 698`).
- **Attached downward top tabs**: removed the bottom accent underline and the
  sub-tab baseline divider. Top tab surfaces are full-bleed and extend 1 px
  below the tab row (`windowTabOverlap=1`) to cover the panel's top border
  pixel, with `tabActiveBottom` matching `windowSurfaceTop` so the active
  gradient flows seamlessly into the page body.
- **Docs/tests**: updated `docs/v2/UI_STANDARD.md` and `docs/v2/COMPONENTS.md`;
  added regression assertions for symmetric panel margins, derived window width,
  tab overlap and matching tab/panel colors.

## Unreleased - 2026-12-17

### Window chrome, page panel and tab layout refinement

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 23:04) only contains historical
  `[list:bind] Backdrop.lua` and pre-fix `ctx` entries from older builds.
- **Page panel and padding**: the flat pure-black inset box was replaced with a
  refined page surface (`UI:StyleWindowPanel`) featuring a warm charcoal
  vertical gradient (`windowSurfaceTop` / `windowSurfaceBottom`), a muted 1 px
  bronze edge (`windowEdge`) and a faint top highlight. The panel now sits at
  `14/30/86/16` inside the frame and the 948 px content viewport is inset by
  20 px uniformly on all sides (`contentLeft=34`, `contentRight=50`,
  `contentTop=106`, `contentBottom=36`; window grows to `1032 × 698` so no page
  coordinates change). This gives the page header, setting rows and lists real
  breathing room from panel edges.
- **Top page tabs**: module tabs moved below the native portrait and aligned
  exactly with the content column (`windowTabTop=54`, left `34`, width 948) and
  now sit on the panel top edge. They were redesigned from bordered square
  boxes to borderless tabs: warm muted idle text (`tabText`), translucent warm
  hover fill (`tabHover`), active amber-to-charcoal gradient
  (`tabActiveTop` to `tabActiveBottom`) with a 2 px gold underline and faint top
  highlight. Sub-tabs reuse the same visual language plus a subtle baseline
  divider, replacing the previous boxed sub-tab buttons.
- **Palette/detail polish**: surface and border tokens shifted from neutral
  near-black/white to a warmer charcoal/bronze family with slightly more
  present hairlines; `UI:SetTextureGradient` provides native `SetGradient`
  with a flat fallback so gradient accents degrade cleanly on older clients.
- **Docs/tests**: updated `docs/v2/UI_STANDARD.md` and `COMPONENTS.md`; tests
  now assert token-driven content/backdrop anchors and tab/panel padding
  relationships (31 tests pass, `check_v2.py` passes).

### Close bottom category tab gap under frame

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` before
  edits; found new `[blocked] UNKNOWN() blocked` entry (saved 2026-12-18
  01:02) from `WarbandMate_Teleport` `CastSpellByName` on spell rows, alongside
  historical old-build entries.
- **Gap fix**: moved the category holder back up by `2px` (`BOTTOMLEFT` y
  offset `2`) so the top edge of the page tabs overlaps the frame bottom border
  like Blizzard's default tabs, removing the visible gap while keeping the
  corrected TOPLEFT alignment and heights.
- **Blocked-action fix**: Teleport spell rows now use a
  `SecureActionButtonTemplate` overlay (`UI:CreateSecureActionRow`) instead of
  calling `CastSpellByName` from insecure code; row hover is forwarded and the
  direct cast path is removed. Item/toy rows keep their existing use behavior.

### Bottom category tabs match system default alignment

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` before
  edits; only historical old-build entries.
- **Correction**: previous change bottom-aligned the category tabs, which did
  not match Blizzard's default `PanelTabButtonTemplate` behavior. Checked the
  system default in game: selected and unselected tabs share the same top edge
  attached to the frame bottom; the 32px selected tab extends 5px lower than
  the 27px unselected tabs. Category holder moved to frame bottom offset `y=0`
  and tabs restored to TOPLEFT alignment with native 27px unselected height.
- **Tests**: updated category tab anchor assertion; 32 tests pass,
  `check_v2.py` passes.

### Bottom category tab baseline alignment

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` before
  edits; only historical old-build entries (SavedVariables 2026-12-18 00:42).
- **Cause**: native `PanelTabButtonTemplate` selected tabs are 32 px tall and
  unselected tabs 27 px tall; buttons were anchored TOPLEFT, so unselected tabs
  ended 5 px higher and looked raised. The holder now matches the selected tab
  height (32 px) and all category tabs are anchored BOTTOMLEFT on the shared
  baseline (27 px unselected), keeping selected tabs at their previous top edge
  while lowering unselected tabs correctly.
- **Tests**: added holder height and BOTTOMLEFT baseline assertions; 32 tests
  pass, `check_v2.py` passes.

### Dropdown popup visibility fix

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` before
  edits; SavedVariables (2026-12-18 00:42) only contains historical old-build
  entries, no current error types.
- **Root cause**: dropdown popup and click blocker were created on `UIParent`
  at `DIALOG` strata with a low frame level derived from the blocker, so they
  rendered underneath the main window (`DIALOG` strata with child frames at
  levels up to +9). The dropdown showed its open border/arrow but the menu was
  invisible behind the window, making every dropdown appear non-functional.
- **Fix**: blocker now uses `FULLSCREEN` strata and the menu uses
  `FULLSCREEN_DIALOG`, above the main window and all its child frames; focus
  popup manager/outside-click closing behavior is unchanged. This fixes the
  Name Suggestions filter dropdowns and all settings dropdowns globally.
- **Tests**: dropdown regression test now asserts menu/blocker strata; 32 tests
  pass and `check_v2.py` passes.

### Remove divider line under top tabs

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` before
  edits; SavedVariables (2026-12-18 00:37) only shows historical old-build
  entries, no current error types.
- Removed the panel top highlight / top edge line and the active tab top accent
  line; the page panel top edge is now covered with the panel's top surface
  color so the active tab blends seamlessly into the page body without any
  horizontal divider underneath the top tab row.

### Overview metrics meaning and coverage logic

- **User direction**: item level and faction coverage are meaningful for the
  warband character overview, so they are kept and corrected rather than
  removed; the overview should stay a character-status dashboard.
- **Kept / cleaned overview set**: 角色数量、满级角色、平均物品等级、金币总额、
  组合覆盖率、联盟覆盖率、部落覆盖率；removed the low-signal
  Weekly Tracked/Latest Weekly Update/Favorites/Last Zone rows and updated the
  page description to match the actual character overview.
- **Item level fix**: `CollectCurrentCharacter` now uses the equipped average
  item level (second return of `GetAverageItemLevel`, matching legacy
  `Roster:GetItemLevel`) with overall fallback; average continues to exclude
  characters without item-level data.
- **Max-level logic fix**: removed the fallback that treated the highest
  observed level as the level cap; if the real cap is unavailable the row
  dynamically switches to "最高等级 / Highest Level" instead of reporting wrong
  max-level counts.
- **Coverage logic restored from legacy Coverage.lua**: race/class tokens are
  resolved from token, class ID or localized names; race-class buckets track
  the faction(s) of owning characters; `Both` races contribute to both
  Alliance and Horde denominators, and faction coverage only counts characters
  whose faction matches (old records missing faction infer from non-neutral
  race; neutral races require stored faction). This fixes the previous
  102/102 denominator and missed Both-faction combinations.
- **Examples for the old 3-character data**: screenshot displayed 3 classes but
  matrix only showed 2 combos because older saved records lacked race/class
  tokens; new logins now fill race/class/faction, existing records use
  localized-name/classID fallbacks where possible. Missing race on old records
  will backfill automatically after logging that character.
- **Matrix cleanup**: removed the redundant "行：种族 · 列：职业 · 数字：角色数量"
  subtitle, moved the matrix up to align with the left stats panel top (-26),
  and colored class abbreviations by class color.
- **Weekly page consistency**: `CurrentWeeklyDisplay` no longer falls back to
  `entries[1]` and mislabels another character as the current character.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` shows
  only historical old-version entries (saved 2026-12-18 00:01).
- **Verification**: `check_v2.py` passes; all 32 headless tests pass.

### Minimap button roundness, dragging and positioning

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 2026-12-18 00:01) only contains historical
  `[list:bind] Backdrop.lua` and pre-fix `ctx` entries from older builds.
- **Round appearance**: rebuilt `UI:CreateMinimapButton` on the standard
  minimap-button stack: 24 px `UI-Minimap-Background` disc, 18 px icon with the
  circular `TempPortraitAlphaMask` mask (`SetMask` / `SetMaskTexture` /
  `CreateMaskTexture` fallbacks), and a 50 px `MiniMap-TrackingBorder` overlay
  instead of the previous unmasked 20 px square tile with oversized background.
- **Drag & rim placement**: restored the legacy rim-angle positioning
  (`minimapAngle`, default 45°, radius = half minimap + 10 px, square-minimap
  correction and `DISPLAY_SIZE_CHANGED`/`UI_SCALE_CHANGED` repositioning).
  Dragging with the left mouse button now moves the button around the rim
  continuously via cursor angle and persists `settings.minimapAngle`; tooltip
  mentions drag, and left/right click actions stay unchanged.
- **Customization settings**: added `minimapAngle` default in `Storage` and
  `SuiteSettings`; settings page now has a Minimap Button section with a
  0-360° angle slider and a Reset button returning to the default upper-right
  position. Tooltip copy explains left/right click and drag.
- **Verification**: added a regression test for button sizes/scripts, default
  upper-right position, 180° left-rim move, persistence and reset; 32 tests
  pass and `check_v2.py` passes.

### Pixel alignment audit (Overview and window padding)

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 50 -Full`
  before this review; SavedVariables (saved 2026-12-18 00:01) only contains
  historical `[list:bind] Backdrop.lua` and pre-fix `ctx` entries from older
  builds, no new 2.0.0 error types.
- **Uniform panel padding**: page content padding is now exactly `20` px on all
  four sides (`windowContentPaddingX/Top/Bottom=20`; `contentBottom=36` with
  window height `698`) so the 948 px viewport stays centered inside the page
  panel with identical top/bottom/left/right margins.
- **Overview alignment**:
  - account stats panel and class distribution panel now share the same `10` px
    internal text padding (`x=10`, width `448`); class section title-to-panel
    offset is `26` px like the account section (was `22` px).
  - class distribution box height adapts to the estimated text lines instead of
    a fixed `58` px box, removing uneven bottom whitespace.
  - race/class matrix columns are distributed across the full `456` px right
    column (no unused right strip); Chinese race label column narrowed to `84`
    px (English `132` px) for tighter horizontal balance.
  - matrix header and first race row now share the same `15` px vertical pitch
    as subsequent rows (removed the extra 5 px gap under the header).

### Overview cleanup

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 23:04) only contains historical
  `[list:bind] Backdrop.lua` and pre-fix `ctx` entries from older builds.
- Removed the `Favorites & Recent` / `收藏与最近角色` list and its update logic
  from the Overview view; the full roster already lives in the Warband
  Characters view, reducing duplicate content and left-column height.

### Unified business rows across entity lists

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 22:36) still only contains historical
  `[list:bind] Backdrop.lua` and pre-fix `ctx` entries from older builds.
- **Why some lists were name-only**: the v2 component library already had
  character/item/spell/toy/profession/recipe business components, but several
  restored views built ad-hoc `CreateLabel` rows, and mount/pet/transmog only
  had data-less buttons. This pass completes the component layer and migrates
  the affected lists.
- **Component library**: `UI.Data` now resolves `Mount`, `Pet`, `Transmog`
  (and localized class names in `ClassInfo`); `UI/Business.lua` adds
  `CreateMountButton`, `CreatePetButton`, `CreateTransmogButton`,
  `CreateCollectionRow` with `CreateItemRow`/`CreateSpellRow`/`CreateToyRow`/
  `CreateMountRow`/`CreatePetRow`/`CreateTransmogRow`, and extends
  `CreateCharacterRow` with custom `meta`/`rightText`, localized class fallback
  and a `twoLine` layout.
- **Migrated lists**:
  - CharacterData overview favorites/recent, weekly progress (list + hover
    tooltip), gold recent ledger and Ledger by-character now use
    `CreateCharacterRow` (class icon, class-colored name, unified alignment).
  - Ledger record rows show the item icon via `CreateItemButton` when an
    `itemID` is present.
  - Professions skills/records use `CreateCharacterRow` (records in `twoLine`
    mode with restored legacy skill/recipe activity text and timestamp);
    Cooking recipes use `CreateRecipeRow`.
- **Docs & tests**: updated `docs/v2/COMPONENTS.md`, `UI_STANDARD.md` and
  `CONTRACT.md`; added component and populated-character-view regression tests
  (31 tests pass, `check_v2.py` passes on 57 Lua files).

### Restored 1.x feature content in the 2.0.0 modules

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 22:36) only contains historical
  `[list:bind] Backdrop.lua` and pre-fix `ctx` error entries from older builds.
  The related source fixes are already in place; `/reload` after deploying is
  needed to verify a fresh 2.0.0 log.
- **AutoInteraction**: restored PvP release-on-combat (`auto.releasePvP`),
  loot/trade confirmation warnings (`auto.confirm` with `lootWarnings`/
  `tradeWarnings`) and resurrection options (`skipCombat`/`skipAfterlife`);
  added stronger summon/invite guards.
- **Quest**: restored auto-accept filters (`skipTrivial`, `skipRepeatable`,
  `skipAccountCompleted`, `requireShift`), auto-turn-in options (`autoGossip`,
  `requireShift`), the combat objective glow panel (`quest.combatGlow`) and
  `quest.share`.
- **Chat**: restored whisper helpers (`chat.whisper`), social shield options
  (`chat.socialShield`), spam filter rules (`chat.spamFilter`), no-fade
  (`chat.noFade`) and arrow-key navigation (`chat.arrowKeys`).
- **StatsPanel**: restored attribute rows (strength, agility, intellect, armor,
  crit, haste, mastery, versatility, speed) plus movable panel width/opacity
  sliders and persisted position.
- **Tooltip**: restored item level/sell price (`tooltip.itemInfo`), mount/pet/toy
  collection status (`tooltip.collections`), warband member info
  (`tooltip.player`), and currency/quest/achievement IDs.
- **Characters/Overview/Names**: restored account overview coverage bars
  (overall/Alliance/Horde), class distribution and race-class matrix, character
  filters (faction/class/sort/favorites-only), favorite/remove-record actions and
  notes; restored the curated bilingual name catalog with theme/faction/culture/
  class filters, explanation detail panel and copy actions via new
  `Modules/NameCatalog.lua` and `Modules/GameData.lua` data modules.
- **Leveling companion**: restored a movable floating leveling HUD
  (`leveling.hud`) showing level, XP, rested XP, XP/hour, session XP, level time
  and session levels, with per-row visibility options and persisted position.
- **Fishing companion**: restored a movable floating fishing panel
  (`fishing.hud`) showing session casts, catches, catch rate, elapsed time, best
  catch and zone, with per-row visibility options and persisted position.
- **Macros companion**: restored the built-in bilingual macro catalog
  (`macros.catalog`, 104 templates) with category/class/spec/race filters,
  current-character filter, body preview/notes/tags, copy support and in-game
  macro creation/overwrite (with combat guard) through new `CatalogData.lua`,
  `Catalog.lua` and `CatalogView.lua`.
- **Intentionally not ported**: the legacy Auctionator price service (v2 uses
  the built-in Ledger market data), direct manipulation of protected Blizzard
  HUD/action-bar frames, legacy profile character-setup/sync data model, and
  Fishing automation loops (auto-cast/auto-loot/auto-equip), which conflict
  with the v2 companion designs or would bypass combat-lockdown and
  guarantee rules. These can be revisited as opt-in follow-ups if still needed.
- **Verification**: `python scripts\check_v2.py` passes (57 Lua files) and
  `lua tests\v2\run.lua` passes all 29 tests, including a new test that
  enables, fires events for and disables every module feature.

### Compact system-style settings with hover descriptions

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 5 -Full`
  before edits; SavedVariables (saved 21:49) still only contains the persisted
  21:29 `[list:bind]`/ctx historical entries from the pre-fix build, already
  fixed in source. No new error type. `/reload` after deploy is required to flush
  a fresh log.
- **Compact rows**: `Settings/Renderer.lua` now renders every setting as a
  single-line `UI:CreateSettingRow` (feature 28, option 26, slider 36, header
  26) with subtle bottom hairlines and a `rowHover` highlight. Inline setting
  descriptions are removed by default, increasing information density.
- **Hover title + description**: hovering a setting label area or its control
  shows a structured tooltip with the setting title and description (system
  settings style). `UI` structured tooltips gained a wrapped `description` body
  line under the title (`HasTooltipContent` + `EnsureTooltipPanel` +
  `ShowStructuredTooltip` updated).
- **Contextual toggle placement**: top-level features and standalone custom
  booleans place the checkbox before the title; nested boolean options place it
  after the title, right-aligned to the control column. `toggleSide =
  "before"|"after"` can override per feature/option/control.
- **Row component**: added `UI:CreateSettingRow` (`AddHoverLabel`,
  `AddHoverTarget`, `SetHoverTooltip`) to the host UI library and documented it
  in `docs/v2/COMPONENTS.md` / `docs/v2/UI_STANDARD.md`; added row-size tokens
  `settingHeaderHeight=26`, `settingRowHeight=28`, `settingRowCompact=26`,
  `settingRowSlider=36` to `UI.Style.sizes`.
- **Tests**: extended renderer regression test (compact heights, hover-only
  descriptions, feature vs option toggle side, hover tooltip title/description)
  and structured tooltip test (description shown then cleared); 28 tests pass.

### UI polish from screenshot review (2026-12-17)

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits. The SavedVariables file (saved 21:49) still lists the persisted
  21:29 entries (`[list:bind]` and the pre-fix `ctx` feature errors) from the
  50-entry ring buffer; no new error type was added. The corresponding source
  fixes remain in `UI/Business.lua`, `InterfaceConfig.lua` and `MapConfig.lua`.
  `/reload` after this deploy is required to flush a fresh log.
- **Main window clipping**: content viewport and backdrop were anchored with
  negative bottom offsets relative to the frame's bottom-right, extending
  outside the frame behind/below the native category tabs (visible in Loot rows
  and page scrollbars). They now anchor inside the frame (`content` left 18 /
  right 34 / top 82 / bottom 12; backdrop inset 4 px) using shared
  `Style.spacing` tokens; lists and scroll frames clip inside the window.
- **Settings value sync bug**: `Settings/Renderer.lua` `RegisterEntry`
  overwrote each entry's own getter/setter with the synthetic control's nil
  getters, so every toggle/dropdown/slider/input synced as nil — dropdowns
  displayed blank, sliders reset to minimum, checkboxes showed unchecked, and
  inputs emptied. Registration now keeps the entry getter/setter and `Sync()`
  displays stored values (`全部聊天窗口`, `50 条`, `200 条`, checked defaults).
- **Settings layout & controls**: option value labels/descriptions now share the
  child-toggle indentation (`optionIndent`), descriptions stay inside the text
  column, single-line titles disable wrap, checkboxes default to 20 px, sliders
  gained visible `sliderTrack`/`sliderFill` tokens, accent thumb hover and a
  20 px numeric input; dropdown text is explicitly token-colored with a ▼/▲
  state glyph.
- **Lists, rows & scrollbars**: `CreateCharacterRow` now disables wrapping and
  clamps meta width so class/level text cannot wrap under the row; slim
  scrollbars use 5 px width, 24 px minimum thumb, accent hover/drag states and
  anchor to the scroll frame's top/bottom (so Loot/settings scrollbars follow
  the viewport). Loot records now store `itemID`/`icon`/`link` from
  `GetLootSlotInfo`/`GetLootSlotLink` so item icons render instead of question
  marks (legacy records without IDs show a neutral bag placeholder).
- **About diagnostics**: latest error text is now inside an inset card instead
  of raw red text on the content backdrop.
- **StatsPanel/runtime**: StatsPanel third argument signature fix and the
  Chat/InterfaceConfig `ctx` fixes are already active; no new current-build
  errors in this check.
- **Docs & tests**: updated `docs/v2/UI_STANDARD.md` and
  `docs/v2/COMPONENTS.md`; added a regression test for renderer option sync,
  control indentation, slider fill and content-viewport bounds (28 tests pass).

### Runtime error fixes and main-frame polish

- **Runtime log check (2026-12-17 21:26, 2.0.0)**: fixed all current-version
  entries:
  - `[list:bind] Backdrop.lua:412 bad argument #1 to 'SetVertexColor'`: caused
    by `UI/Business.lua` passing a color table directly to `SetBackdropColor`;
    removed the direct color calls so cards use `CreateCard` state colors.
  - `[feature:nameplates:...] attempt to index local 'ctx' (a nil value)`:
    `InterfaceConfig.lua` (19 features) and `MapConfig.lua` (6 features) declared
    `activate = function(_, ctx)` instead of the contract's `activate(ctx)`;
    all 25 signatures corrected. Added a regression test that enables/disables
    every interface/map feature through `Lifecycle` and asserts no errors.
- **Main window panel icon**: `PortraitFrameTemplate` portrait ring was empty;
  now sets the addon icon via `SetPortraitToAsset` (with texture fallback) and
  sets the window title through both `SetTitle` and `TitleText`.
- **Tab strip (bottom category tabs + top page tabs + sub-tabs)**: bottom
  category tabs restored to the native `PanelTabButtonTemplate` +
  `PanelTemplates_SelectTab/DeselectTab` (they belong to the outer frame
  structure); top page tabs and sub-tabs use self-drawn backdrop surfaces
  (`surfacePanel` normal, `surfaceHover` hover, `surfaceSelected` active with
  accent border/text and bottom accent indicator, muted disabled).
- **Small icon**: minimap button rebuilt with the native circular minimap
  background (`UI-Minimap-Background`), centered icon, native hover highlight,
  placed dynamically on the bottom-left minimap rim, with left-click toggle and
  right-click suite settings.

### Unified internal GUI library refactor (P0–P2)

- **Runtime log check**: ran `tools/Get-WarbandMateLog.ps1 -Last 20 -Full`; the
  SavedVariables log is stale (2026-12-16 21:59, logged by legacy v1.6.26,
  1209 min old) and contains only old `blocked`/`UNKNOWN_TRANSFER`/event
  entries. No current 2.0.0 source handlers exist for `VOID_TRANSFER_DONE` or
  the old blocked paths, so no 2.0.0 code fix was applicable. `/reload` after
  deploying to verify a fresh 2.0.0 log.
- **Single style**: removed native small-control templates and replaced them
  with self-drawn simplified `BackdropTemplate` controls (buttons, tabs,
  checkboxes, inputs, search boxes, text areas, dropdowns, scrollbars, sliders,
  tooltips). Native templates remain only for large window shells.
- **Style tokens**: consolidated dark restrained palette, accent/active states,
  tile states, motion timings, density tokens (tile 40 / gap 25/20) and version
  background registry (`Style.backgrounds` + validated
  `RegisterVersionBackground`/`ApplyVersionBackground`).
- **New content components**: `CreateIconTile`, `CreateIconGrid` (auto columns,
  recycled tiles, state visuals, tooltips, scroll/selection status),
  `CreateProgressStat`, `CreateSectionHeader`/`CreateSubHeader` (capsule progress
  + optional version backgrounds), structured `AttachTooltip` (title/status/
  fields/cost/badges/preview/footer, max-height internal scroll, flip/clamp,
  pooled fields, owner-hide cleanup).
- **Scroll & state**: slim scrollbar sync scheduled after layout/content
  changes; `status` tables on scroll frames/lists/grids with normalized scroll
  and selection keys; `SetData` preserves scroll/selection instead of jumping to
  top; settings renderer stores scroll in `module.viewState.settings`.
- **Inputs & links**: `lasttext`/suppress guards prevent programmatic `SetText`
  callback loops; disabled inputs clear focus and block callbacks; optional
  `acceptLinks` drag-in item/spell/macro links (`GetCursorLinkText` /
  `InsertCursorLink`); `SetTextSilent`.
- **Dropdown & focus manager**: max-height scrolling popup, disabled items,
  pooled row cleanup, `onOpen`/`onClose`, `Close`; shared
  `UI:SetFocus/ClearFocus/SetActivePopup/CloseActivePopup`; opening another
  popup, switching tabs or hiding the window closes the previous popup.
- **Slider upgrade**: inline numeric edit box, min/max labels, mouse-wheel
  stepping, step snapping, percent formatting, `onCommit`, `_syncing` guards,
  `Enable`/`Disable` aliases; settings renderer uses the composite slider.
- **Settings predicates**: `hidden` (evaluated on build), runtime `disabled`,
  button `confirm` dialog support and input `validate` with rejection feedback.
- **Window & tabs**: main window position saved to
  `WandbandMateDB.settings.windowPosition`, restored/clamped on creation;
  category/module/sub tabs measure text via `UI:MeasureText` and auto-fit one
  row (fixes UTF-8 byte-length widths and upward-wrapping rows).
- **Profiles**: observable hooks via `ns.ProfileHooks`
  (`saved/applied/copied/deleted/backupCreated/backupRestored/backupDeleted/
  imported/reset`), `ns.ProfileOps`, copy action in saved list, automatic backup
  before import when enabled, reset-settings operation, versioned export
  `WARBANDMATE_PROFILES_V2` with checksum (V1 import remains supported).
- **Docs & tests**: updated `docs/v2/COMPONENTS.md`, `UI_STANDARD.md`,
  `ARCHITECTURE.md`, `CONTRACT.md`; added headless tests for status tables,
  input guards/links, dropdown behavior, slider, structured tooltip, section
  headers/backgrounds, settings predicates, window persistence/tab measurement
  and profile hooks/export/import.

## 2.0.0 - 2026-12-17

WarbandMate 2.0.0 is a full rewrite of the suite under `addons/`. It is a breaking
release: old 1.x folders, APIs and SavedVariables are not migrated.

### Highlights

- New host (`addons/WarbandMate`) with a single main window, category/page tab
  strips, an embedded settings renderer and shared UI components.
- New plugin API v1 (`WarbandMateAPI`): `DefineModule`, services, commands,
  events, feature lifecycle contexts, storage helpers and UI accessors.
- Feature modules are defined declaratively (manifest: views, features, options,
  controls, keywords, category, commands) and finalized through the registry.
- Unified in-window settings: every module renders its settings inline (view
  modules get a `设置` sub-tab, config-only modules show settings directly).
  Settings are no longer registered as separate ESC categories.
- Search across pages, features, options and controls with `/wm search <text>`.
- Built-in host pages: overview, characters, names, weekly progress, gold,
  profiles, profession workspaces (blacksmithing, engineering, alchemy,
  enchanting, herbalism, mining, leatherworking, tailoring, jewelcrafting,
  inscription, skinning), tooltips, action bars, unit frames, resource bars,
  nameplates, minimap, world map, gear and item level, stats panel, camera and
  display, UI elements, loot, vendor, auto interaction, chat and social, quests,
  about and suite settings.
- Companion add-ons (8): Inventory (`inventory`), Fishing (`fishing`), Cooking
  (`cooking`), Archaeology (`archaeology`), Leveling (`leveling`), Macros
  (`macros`), Teleport (`teleport`) and Waypoints (`waypoint`).
- Terminology and localization cleanup: official add-on categories, short page
  titles and localized user-facing strings; removed legacy names and APIs.
- Error log stores the last 50 errors in `WarbandMateDB.errors`; `/wm errors`
  shows, clears or copies them.

### Breaking changes / migration

- Remove all old `WarbandMate*` folders from
  `Interface/AddOns` and install the v2 folders from this repository's `addons/`.
- Delete or reset old `WTF/Account/<account>/SavedVariables/WarbandMate*.lua`
  files. v1 settings, profiles and data are not imported.
- Legacy plugin APIs (`RegisterPlugin`, `CreateFeatureModule`,
  `RegisterSettingsOptions`, `EmbedSettings`, `DataHub`, `TAB_META_BY_ID`,
  `OpenEnhancements`) and old brand names are gone.
- Only the `/wm` command surface is supported; old per-addon slash commands are
  not part of v2.

### Standard UI component library

- Added modern flat WoW-style design tokens (surfaces, borders, states, sizes,
  spacing, semantic colors) in `UI/Style.lua`.
- Rewrote `UI/Components.lua` as an opts-table standard GUI library: Panel,
  Label, Heading, Divider, Button (variants/sizes/loading), IconButton,
  Checkbox, Input, SearchBox, TextArea, Slider, Dropdown, Tabs, Toolbar, List
  (hover/selection/zebra/emptyText), Table (sortable columns, formatters),
  Card, ProgressBar, Badge, EmptyState, ConfirmDialog, Viewer/Copy window and
  Tooltip helpers.
- Added `UI/Data.lua` (formatting and Item/Spell/Toy/Class/Quality/Currency/
  Recipe resolvers with localized fallbacks) and `UI/Business.lua`:
  CharacterRow, ItemButton, SpellButton, ToyButton, MoneyFrame,
  ProfessionRow, RecipeRow.
- Migrated all host modules and all 8 companion view layers to the standard
  component API; removed raw `CreateFrame`/`CreateFontString` and direct
  Style font/color access from business code. `UI/Window.lua` and
  `Settings/Renderer.lua` now use the same components with modern flat layout.
- `check_v2.py` enforces component discipline (no raw widget creation or
  non-standard helper names outside `UI/`).
- Runtime log checked before changes: newest entries remain stale from v1.6.26;
  `/reload` after deploying this build is required to verify v2 in game.

### Engineering

- Added `tests/v2/stub.lua` and `tests/v2/run.lua` headless Lua 5.4 tests.
- Added `scripts/check_v2.py` static validation (TOC/files/syntax/terminology).
- Rewrote packaging in `scripts/package_v2.sh` (with `scripts/package.sh`
  delegating to it); archives go to `dist/WarbandMate-2.0.0.zip`.
- Updated `tools/deploy.ps1` to deploy from `addons/` and purge installed
  `WarbandMate*` folders before copying.
- Added CI, governance docs, `.editorconfig`, `.luacheckrc` and v2 docs.
- Runtime log check before v2 work (2026-12-17): installed `1.6.27`, newest logged
  entries belonged to `1.6.26` (`UNKNOWN() blocked`, legacy `VOID_TRANSFER_DONE`
  registration and `Frame:UnregisterEvent() blocked`); those legacy paths no longer
  exist in v2. After deploying 2.0.0, `/reload` is required to flush SavedVariables;
  re-run `tools/Get-WarbandMateLog.ps1 -Last 20 -Full` to confirm zero v2 errors.
- Headless v2 tests: 13 passed (manifest shape, all 43 module views and settings pages
  built/refreshed, lifecycle cleanup, storage round-trip, SavedVariables separation,
  search/commands, error log). `check_v2.py` and `luac -p` over 48 Lua files pass.
