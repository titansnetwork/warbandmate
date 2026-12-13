# WarbandMate workspace

World of Warcraft retail addon suite (`WarbandMate` host + `WarbandMate_*` modules).
Source synced from <https://github.com/titansnetwork/warbandmate> (branch `main`).
The upstream repository and the installed addon are the same Lua tree.

## Paths

| What | Where |
|---|---|
| Source (this folder) | `C:\Users\MOON\Desktop\warbrandmate` |
| Installed addons | `D:\Program\World of Warcraft\_retail_\Interface\AddOns\WarbandMate*` |
| SavedVariables | `D:\Program\World of Warcraft\_retail_\WTF\Account\<account>\SavedVariables\WarbandMate.lua` |
| Local tooling | `tools\` (not overwritten by updates) |
| Backups | `backups\` (zips of installed addons before deploy) |

## Common commands

```powershell
# Update source from GitHub (zip download; git is not installed) and deploy
powershell -NoProfile -ExecutionPolicy Bypass -File tools\update.ps1

# Deploy the current working tree to the game
powershell -NoProfile -ExecutionPolicy Bypass -File tools\deploy.ps1

# Read the latest runtime errors (newest first)
powershell -NoProfile -ExecutionPolicy Bypass -File tools\Get-WarbandMateLog.ps1 -Last 20
powershell -NoProfile -ExecutionPolicy Bypass -File tools\Get-WarbandMateLog.ps1 -Full
powershell -NoProfile -ExecutionPolicy Bypass -File tools\Get-WarbandMateLog.ps1 -Json
```

Use `/wowlog` (project command) for the log in one step. The same skill exists globally
as `wow-runtime-logs`.

## Runtime log facts

- The addon stores the last 50 errors in `WarbandMateDB.errors`; `/wm errors` shows the
  same data in game.
- WoW writes SavedVariables only on `/reload` or logout. If the log is stale, ask the
  player to `/reload` first.
- After `deploy.ps1`, the player must `/reload` (or restart WoW) before new Lua runs.
- Never hand-edit files under `WTF\`.

## Layout

- `WarbandMate/` — host: window, settings, roster, snapshots, plugin API, `ErrorLog.lua`.
- `WarbandMate_<Module>/` — companion addons depending on the host; each has its own `.toc`.
- `docs/` — design/API/engineering notes.
- `scripts/` — upstream bash/CI tooling (`check.sh`, `package.sh`, site build). Requires bash
  and is not used by the PowerShell workflow.
- `tests/` — headless Lua harness from upstream.

## Working rules

- Lua only, WoW retail API (Interface `120107` currently). Do not use APIs removed from
  retail; prefer `C_Item.*` / `C_*` namespaces and guard optional globals.
- Match surrounding style: 4-space indent, `ns` namespace table, localization keys in
  `Localization.lua` (`WM_*`), module metadata in `*.toc`.
- Keep `tools/` and `.opencode/` free of addon code; `update.ps1` preserves them.
- Version bumps belong in the relevant `*.toc` and `CHANGELOG.md`.
- There is no git executable on this machine; use `tools\update.ps1` for upstream sync.

## Settings and tab organization

- One taxonomy drives both surfaces — the main window tab strip and the
  `ESC > AddOns` page list — sorted by this priority (official WoW terms):
  **界面 Interface → 控制 Control → 角色 Character → 社交 Social →
  任务 Quests → 专业 Professions → 其他 Other → 设置 Settings**. Group
  keys: `interface`, `control`, `character`, `social`, `quest`,
  `profession`, `other`, `settings`. Full architecture:
  `docs/MODULE_ARCHITECTURE.md` (3 layers: official top category → group →
  module); new modules must be placed there first.
- Every tab declares its group: host tabs in `WarbandMate/UI.lua`
  (`TAB_GROUP_BY_ID`), plugin tabs via `group = "..."` in the tab spec
  passed to `RegisterPlugin`. Every ESC page owner declares its group in
  `WarbandMate/Options.lua` (`PAGE_GROUP_BY_OWNER`, keyed by plugin id or
  `module:<id>`). Undeclared modules land in `other` — declare one.
- Companion addons (`WarbandMate_*`) stay separate addons and act as
  submodules through the plugin API; do not merge their code into the host
  addon (keeps standalone commands, per-addon toggles and upstream sync).
- Persistent options live only on ESC settings pages built with the native
  vertical-layout API (`RegisterSettingsOptions` descriptors); in-window
  tabs hold actions, lists and live status. There is no catch-all
  "Enhance" page: feature toggles belong on their owning module's ESC page.
- When a page grows past ~6 controls, group them under native section
  headers (`CreateSettingsListSectionHeaderInitializer`, or a
  `{ type = "header" }` descriptor). Prefer official settings terminology
  (界面/角色/任务/专业/通用/启用…) over invented labels, and keep module
  page titles short and parallel (钓鱼, not 钓鱼设置).
- ESC page registration is deferred and flushed in group order — never rely
  on addon load order for page/tab position. See `docs/SETTINGS_UX.md` and
  `docs/PLUGIN_API.md` ("分组与排序").
- Layout uses a 12-column grid over the 948px content width (68px columns,
  12px gutters; `UI.GRID` / `UI:GridSpan()` in `UI.lua`). Default left/right
  splits are 1:1 (6+6 columns, 468px each); menu-style list+detail pages
  (Macros, Names) are 1:3 (3+9 columns, 228px / 708px). Full-width tables
  and single-column pages span all 12 columns. Weekly task tracking lives
  on the Activities page only — not in character details. Two-column pages
  use a wider 24px mid gutter so the divider breathes.
- Pagination is unified everywhere a list pages: Prev | Next | Page n/m |
  Total n/m items (`WM_SHARED_PREV/NEXT/PAGE_OF/TOTAL_OF`) on one row;
  sub-tab scroll offsets are per sub-page, never module-level.
- Visual standards (fonts, semantic colors, alignment, spacing, native vs
  custom components) live in `docs/UI_STANDARD.md`; code tokens are
  `UI.Style` in `UI.lua` — take new text styles from there, don't invent
  new color values or font objects ad hoc.

## Panel responsibilities

Two surfaces, two jobs — never mix them:

- **ESC > Settings > AddOns pages are the addon's settings panels**
  (the equivalent of Blizzard's own settings categories): persistent
  booleans/numbers/enums only, grouped per module in the taxonomy order
  above, built with the native vertical-layout API so Blizzard search,
  scaling and keybinding-style persistence come free. No live data, no
  action buttons with side effects, no lists.
- **The main window is the task panel**: browse/search/filter lists,
  tables, previews, copy/create/import actions and live status. Anything
  that reads current game state or triggers an action lives here, never
  on the ESC page. Module "Settings" buttons deep-link to the module's
  ESC page via `WarbandMateAPI:OpenSettingsPage(ownerId)`.
- Decision test for new controls: "Will this still make sense in a week
  with the window closed?" → ESC page. "Does it act on what I see now?"
  → main window. Full matrix in `docs/SETTINGS_UX.md`.

## Code standards

- Retail-only: use the native vertical settings API, `C_*` namespaces and
  guarded optional globals. No legacy fallbacks for clients we do not ship
  on (classic canvas panels, `InterfaceOptions_*`); when a native API is
  unavailable, log via ErrorLog (`settings:*` stays chat-silent) and stop.
- Native first, no fallbacks: prefer Blizzard templates/textures/fonts
  (`PortraitFrameTemplate`, `PanelTabButtonTemplate`,
  `UIPanelButtonTemplate`, `UIPanelScrollFrameTemplate`, `UIDropDownMenu`,
  DialogBox textures, `GameFont*`) and use them directly — delete fallback
  implementations instead of keeping them around; fix breakage in the
  native path itself. Custom widgets only where no public template exists,
  built from native pieces.
- One implementation per concern: shared helpers in `UI.lua`
  (`CreateButton/Checkbox/Dropdown`, `MakeLabel`, `AddSectionTitle`,
  `CreateViewerWindow`, `HighlightTabButton`, scroll-memory helpers) —
  do not copy-paste a second version into a page or companion addon;
  companion addons reach host helpers via `WarbandMateAPI:GetUI()`.
- Dead code is deleted, not parked: retired tabs/files and their loc keys
  go away together (toc + tests + docs updated in the same commit).
- Keep `ns` table, 4-space indent, `WM_*` loc keys in `Localization.lua`;
  bump `*.toc` + `CHANGELOG.md` for every touched addon.
