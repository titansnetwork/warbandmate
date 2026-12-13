# Changelog

## 1.5.30

- Class sync completion (docs/CLASS_SYNC.md): templates now capture per-specialization action bars (re-marking a template while on another spec accumulates that spec's bars; apply prefers the current spec), Edit Mode layout by name, and a conservative CVar whitelist; character list shows a Pending sync badge for same-class characters that have not applied the current template, and template changes announce the pending count

## 1.5.29

- Class templates for warband-wide sync (see docs/CLASS_SYNC.md): a saved profile can be marked as the template for its class/specialization; other same-class characters auto-apply it on login (and on specialization change), once per template version, with an automatic backup first
- Template export strings carry the template class/spec, so importing on another account applies it and stores it as a class template there

## 1.5.28

- Unified tab components: hub sub-tabs and detail tabs now use the same native PanelTabButtonTemplate as the main strip via UI:CreateSubTabButton, with gold selected labels
- Hub sub-page headings unified to sectionTitle gold small (overview/list/names/sync/profile pages); overview stat values anchored to a fixed 268px measure instead of the column edge, labels/values on standard tokens

## 1.5.27

- Characters hub absorbs Profiles, Data Sync and Gold as sub-tabs （总览/列表/命名推荐/配置文件/数据同步/金币）; top-level tabs for them removed, commands route to hub sub-tabs
- All paginated lists (Characters, Names, Macros, Profile saved/backups) converted to native scrolling lists; pagination controls removed

## 1.5.26

- Weekly Activities is now a pure statistics panel like the reference warband tables: all characters in one scrolling table per category (dense 20px rows, per-category scroll memory), pagination and the next-up footer removed

## 1.5.25

- No-fallback refactor: main window, tabs and dropdowns now use the native templates/APIs directly (PortraitFrameTemplate, PanelTabButtonTemplate, UIDropDownMenu); custom popup, frame/tab/dropdown fallbacks and the canvas settings registration API removed. Public RegisterSettingsPage API deleted in favor of RegisterSettingsOptions

## 1.5.24

- Spacing unified via UI.Style.spacing tokens (stat/class/list/table/matrix pitches); overview class rows widened from 16px to the standard 18px pitch
- Removed the duplicated data-table version from the overview column; global counts (characters/data table/errors) now show once in the main window status bar only

## 1.5.23

- Codebase refactor: removed the legacy custom settings panel and canvas fallbacks (retail native vertical layout only), deleted the retired Gaps tab and its loc keys, extracted a shared viewer-window helper for the copy dialog and error log, deduplicated section titles onto UI:AddSectionTitle, tokenized faction colors
- Project rules codified in AGENTS.md: panel responsibilities (ESC settings panels = persistent settings, main window = task operations), code standards (retail-only, native-first, shared helpers, delete dead code)

## 1.5.22

- Module taxonomy reworked into a 3-layer architecture (docs/MODULE_ARCHITECTURE.md): new Control and Social groups; Loot and Vendor move to Control > Basic
- Renames to official terms: Profile → Profiles （配置文件）, Sync → Data Sync （数据同步）, Activities → Weekly Activities （每周活动）

## 1.5.21

- UI standard review: subTitle/emptyState sanctioned as tokens, GameFontNormal restricted to sub-titles/symbols/measurement, repeated color literals replaced by UI.Style tokens (section/header/label/value), CreateLabel defaults to body style

## 1.5.20

- UI standard established (docs/UI_STANDARD.md + UI.Style tokens/helpers in UI.lua): semantic font/color/alignment/spacing rules on Blizzard GameFonts; page titles migrated to the shared label helper, sync help demoted to secondary style, overview class heading became a gold section title, status reds unified to the standard bad color

## 1.5.19

- Main tabs now use Blizzard's native PanelTabButtonTemplate (retail) with text-sized widths; the active tab is highlighted with the template's selected state plus a gold label. Hub sub-tabs share the same highlight
- Two-column pages use a wider 24px mid gutter around the divider (Overview, Characters, Profile, Fishing, Names, Macros) so columns no longer feel cramped

## 1.5.18

- Native UI audit: filter dropdowns now use Blizzard's UIDropDownMenu when available (custom popup retained only as fallback)
- Region backgrounds/borders switched from flat color fills to the native DialogBox background/border textures (dropdown menus, copy dialog, error log, edit banner, main-frame fallback)

## 1.5.17

- Pagination unified on one row everywhere (Characters, Activities, Names, Profile saved/backups lists): Prev | Next | Page n/m | Total n/m items; counts moved out of assorted corners into the pagination row

## 1.5.16

- Sub-tab scrolling is now per page: switching sub-tabs in the Characters/Professions hubs and Activities categories saves and restores each sub-page's own scroll offset instead of carrying one module-level offset (which could leave the new page scrolled out of view)
- Dropdowns: clicking an open dropdown's button now closes it instead of instantly reopening; filter titles shortened （阵营：全部 / 职业：全部 / 职责：全部）
- Native window template decoration frames no longer intercept clicks meant for tabs and content

## 1.5.15

- Overview: removed the Average iLvl and Role distribution rows
- Characters list: removed the search box (filters and sorting remain)
- New Professions module: Fishing, Cooking and Archaeology are sub-tabs of one Professions tab, ordered fishing → cooking → archaeology (plugin tabs declare subOf = "professions"); `/wm fish|cook|arch` and `/wm tab fishing|cooking|archaeology` route there

## 1.5.14

- Layout now follows a 12-column grid (948px): default left/right splits are 1:1 (Overview, Characters, Profile, Fishing tab), menu list+detail pages are 1:3 (Names joins Macros at 228/708px)
- Character details no longer show or edit weekly tasks; weekly tracking lives only on the Activities page

## 1.5.13

- Character stats panel: top edge now aligns with the action bar top (falling back to bottom alignment when the bar is too low for the panel height), and the gap on its right side widened from 18px to 36px; saved panel position resets once so the new default applies

## 1.5.12

- Main window now uses Blizzard's native PortraitFrameTemplate chrome (portrait medallion, centered title, built-in close button, stone border) instead of the custom flat backdrop; automatically falls back to the previous custom frame if the template is unavailable. Window opacity now fades the whole frame on the native path

## 1.5.11

- Overview, Characters and Names merged into the Character module as sub-tabs （总览 / 角色列表 / 命名推荐）, defaulting to Overview; `/wm tab overview|list|names` routes to the matching sub-tab
- Activities split into official categories （地下堡 / 世界任务 / 地下城 / 团队副本 / 每周宝库）, each listing every character with item level, weekly checkboxes, vault progress, reward item level, claimable state and lockout summaries

## 1.5.10

- Overview: fixed stat and class-count values sitting half a panel too low (center "RIGHT" anchor used with a y offset; now top-right anchored like their labels)
- Overview: race/class matrix narrowed (race labels 120→92px, class cells 32→26px) so the right column fits the viewport

## 1.5.9

- Chat notifications now use the short `<WM>` prefix instead of the full WarbandMate name everywhere (host and module messages)

## 1.5.8

- Tabs and ESC settings pages are now grouped in official order — Interface, Character, Quests, Professions, Other, Settings — with matching tooltips and page ordering; see AGENTS.md "Settings and tab organization"
- Removed the Enhance tab: feature switches (Chat, Quests, Tooltip, Interface) now live on each module's own ESC settings page, grouped per feature; `/wm enhance` opens the settings root
- ESC pages are deferred and flushed in group order instead of addon load order; the root page is split into Interface / General sections
- Fishing is grouped under Professions as a submodule tab; no code merged into the host

## 1.5.7

- Every filter row is now a dropdown with a scrolling pick list (Names theme/faction/culture/class, Characters faction/class/role/sort, Macros category/class/spec) instead of cycle or state buttons; new shared `UI:CreateDropdown`
- Chat timestamps and loot parsing skip protected ("secret") chat strings, so gold and loot lines in the 综合 tab are no longer swallowed when the client hides the text
- Character stats labels shortened to 装等 / 移速 (`iLvl` / `Speed`) so they fit the panel
- Fishing settings page is titled 钓鱼 like the other module pages, and its non-working "edit stats panel" action is gone
- Characters: fixed the race/class/spec line overlapping the name line (34px row rhythm, name-only first line, 10 rows per page)
- Character details are now module blocks in a scroll area: aligned overview stat grid, one aligned row per profession (2 primary + secondaries line up), notes, lockouts, weekly tasks
- Sync: Import is the primary action on the left; "overwrite same-name characters" moved behind it, result line below

## 1.5.6

- Settings restructure: `ESC > AddOns > WarbandMate` is now the single home for persistent options; module pages open directly from each tab's "Settings" button instead of the root page
- Layout actions (edit mode, reset layout) and the error log moved to their own "Diagnostics" page so the general page stays short
- Tab strip measures its labels and reflows dynamically: no more truncated tab titles or tabs running past the window edge; hover shows the full name
- Overview: fixed stat values being anchored past the left column and hidden behind the race/class matrix; added a column divider
- Activities: "next up" line is anchored to the bottom and no longer overlaps the last roster row
- Macros and Names tabs fit the 514px content viewport again: list, detail panel and page buttons no longer extend past the window
- Error notifications no longer spam the chat frame; at most one line per session, and settings-page failures stay in `/wm errors`

## 1.5.5

- Fixed Blizzard settings-page assertions: pass the required `addSearchTags` argument to `CreateSettingsButtonInitializer` on the root page and every module page
- Applies to the settings pages for fishing, cooking, archaeology, macros, gold, teleport and the host root

## 1.5.4

- Release page error reports can now include a screenshot by file upload or clipboard paste
- Screenshots are compressed in the browser and stored beside the report JSON
- Added thumbnail preview and remove-image control

## 1.5.3

- Character stats HUD no longer errors or blanks in combat: secret values are guarded and the last readable values are cached
- Character stats labels now use full 物品等级 / 移动速度 and the panel is wide enough to show them
- Removed SavedVariables/chat-log exports; the error log keeps window, copy and clear only
- Release page now accepts error reports: choose a version, paste the copied log and submit
- Added a local report endpoint storing submissions under WarbandMate/error-reports

## 1.5.2

- Added `/wm errors export` to store diagnostics in SavedVariables
- Added `/wm errors log` to write diagnostics through Blizzard's chat log
- Added `/wm errors path` and settings buttons showing local diagnostic file locations
- Error log window now has an export button

## 1.5.1

- `/wm errors` now opens a dedicated error-log window instead of only printing to chat
- Added `/wm diag` alias and a settings-page Error log button
- Error log window supports copying, clearing and position persistence

## 1.5.0

- Restored the AddOns settings menu and kept every module as a child of WarbandMate
- Retired the Gaps tab; the overview race/class matrix already covers it
- Renamed 体验增强 to 增强 and 宏库 to 宏
- Removed the inventory tab and its settings page; inventory remains a background data provider
- Added main window opacity and scale controls, plus a minimap icon toggle
- Fixed overlapping overview, character-filter and sync import controls
- Throttled repeated import/export and prevented duplicate popups
- Teleport now skips passive Path spells that caused compatibility errors

## 1.4.6

- Character stats HUD uses full labels: 物品等级 and 移动速度
- Fishing stats HUD now matches the character stats HUD typography, 16px row spacing, label/value colors and text shadows

## 1.4.5

- Teleport module now includes collected teleport toys
- Mythic+ dungeon portals named "Path of ..." (Challenger's Path) are now detected
- Added more teleport keyword coverage for toys, transporters, rifts and Chinese names
- Teleport list labels spells, toys and items separately

## 1.4.4

- Fixed overlapping loot-tab checkboxes by using fixed two-column positions

## 1.4.3

- Fixed the AddOns settings tree so every module appears as a submenu of WarbandMate
- Subcategories are no longer registered as top-level addon categories
- The top-level category is registered after its controls and pending module pages exist
- Fishing settings is a normal submenu and never creates a separate top-level category when the host is present

## 1.4.2

- Vendor tab no longer exposes manual repair/sell buttons
- Repair and junk selling are automatic when a merchant opens, configured in the official settings page
- Vendor tab now shows automatic status, last service result, repair cost and a junk preview
- Added a shortcut to the automatic vendor settings page
- Merchant auto-service runs once per merchant open and reports idle results

## 1.4.1

- Settings submenu names now use one language consistently (all localized module names)
- Character list now uses aligned columns with headers: character, level, item level, gold, last seen, zone
- Gold history, inventory and coverage-gap lists gained aligned column headers
- Gold total/current values now share one column
- Repeated clicks are throttled for repair, junk selling, scanning, gold refresh, session end/reset and export/import
- Duplicate merchant confirmations and macro overwrite popups are prevented
- ESC now exits HUD layout edit mode
- Macro creation refreshes the library list immediately

## 1.4.0

- Added a unified panel registry for HUD panels, tool windows and toasts
- Fishing stats and character stats now share `/wm edit`, drag/resize/scale and saved geometry
- Added `/wm panel <fishing|stats>` and `/wm resetlayout`
- Fishing and loot toasts now stack without overlapping
- Copy window and macro editor share window geometry persistence
- Lure priority input now uses the official StaticPopup edit box
- Main window tab pages now scroll when their content is taller than the viewport
- All module settings remain under the official WarbandMate settings pages

## 1.3.0

- Vendor: automatic repair (guild funds first) and automatic junk selling when a merchant opens
- UI: minimap coordinates and realm clock, toggleable per element
- Chat: optional timestamps and whisper sound alerts
- Quest: pulsing gold glow around the quest tracker while in combat
- All new QoL options appear under the official WarbandMate settings pages

## 1.2.0

- Added a toggleable character stats panel (`/wm stats`), shown under the player portrait by default
- Stats panel is movable and remembers its position; toggle from the settings page too
- Plugin and feature-module settings now use the official Settings vertical layout controls
- Inventory, Loot and Fishing settings moved into the WarbandMate settings tree
- Long-generated strings now scroll inside a fixed viewport instead of stretching the page
- Settings submodule pages are official, scrollable and deduplicated

## 1.1.4

- Every plugin and feature module now registers a page under WarbandMate in ESC > Settings > Add-ons
- Deduplicated settings pages so a plugin's own page is never replaced by a generic page
- Settings pages registered after login are retried so all sub-addons appear
- Fishing options page is scrollable and no longer runs past the settings window
- Fixed the Fishing tab's stat columns so values stay inside the window

## 1.1.3

- Brightened the app and minimap icon so it reads better at small sizes
- Simplified the shield to a flat silhouette with a single gold rim
- Removed the four corner bracket decorations
- Regenerated the shared icon for every suite add-on

## 1.1.2

- Copy actions no longer call the protected `CopyToClipboard` API; text opens in a selectable window (press Ctrl+C)
- Added a shared copy window with automatic selection
- Minimap button now uses the stock minimap-button frame and icon layout
- Settings register nested subcategories under ESC > Settings > Add-ons, one page per plugin/module
- Fishing HUD can be shown as a transparent, click-through overlay
- Fishing settings page now lives inside the WarbandMate settings tree

## 1.1.1

- Tab bar now wraps to multiple rows so all core and plugin tabs stay inside the window
- Main panel uses an opaque dark backdrop and a gold accent border
- Added a minimap button with saved position
- Updated the host and module icons
- Tab commands now toggle: opening an already visible tab closes the panel

## 1.1.0

- Added the feature module registry and a host “Experience Enhancements” page (`/wm enhance`; `/wm modules` kept as alias)
- Added independent module add-ons:
  - `WarbandMate_UI` / UIMate: move interface frames, hide talking heads, skip cinematics
  - `WarbandMate_Quest` / QuestMate: auto accept/turn in with safe defaults
  - `WarbandMate_Chat` / ChatMate: copy chat and chat-menu entries
- Every module has its own TOC and SavedVariables and registers through `WarbandMateAPI:CreateFeatureModule`
- Split the macro library and macro UI into `WarbandMate_Macros` / MacroMate, including a larger editor, character counter, highlighted preview, and snippet buttons
- Bumped plugin API to v3
- Added DataHub, shared services, and host event bus access to the public API

## 1.0.0

- Unified the addon identity as WarbandMate
- All localization keys now use the `WM_` prefix
- All commands now use `/wm`; the previous command alias is removed
- SavedVariables renamed to `WarbandMateDB`
- Global functions and frame names now use the WarbandMate prefix
- Added the `WarbandMateAPI` global entry point for plug-ins
- Added plugin registry lifecycle, tab contribution, `/wm <name>` command routing, and shared ErrorLog
- FishingMate now registers a Fishing tab and `/wm fish` command

## 0.5.0

- Character dashboard 2.0: faction/class/role filters, seven sort modes, favorites, and max-level filter
- Character detail split into Details and Snapshot pages
- New `Snapshot.lua` captures equipped slots, average item level, lowest slots, tier pieces, missing gems, currencies, Great Vault, renown, Mythic+ score, and PvP ratings
- Coverage now tracks specialization and role coverage in addition to race/class coverage
- Gaps tab supports Race x Class and Spec x Role modes
- Overview adds total gold, average item level, vault-ready count, and role distribution
- DB schema v4 initializes per-character favorites and persists the character view

## 0.2.0

- Command shortened to `/wm`; `/warbandmate` remains an alias
- Added command registry: `/wm show|hide|options|tab|scan|export|import|errors|debug|version|help`
- Added WarbandMate Settings category (`/wm options`)
- Added ErrorLog, SafeCall, `/wm errors`, diagnostics, and blocked-action logging
- Main window and tab contents now load lazily
- Added DB schema v2 with a one-time settings/character backup
- Added gradient addon icon, AddonCompartment entry, and window icon
- Preserved the name recommendation tab and cross-account roster sync
