# WarbandMate v2 workspace

World of Warcraft retail addon suite (host `WarbandMate` + 10 companion addons) rewritten
with a single Module Manifest registry, declarative settings registry/search, unified
lifecycle and native-focused UI components.

## Paths

| What | Where |
|---|---|
| v2 source | `addons/` (`WarbandMate` host, `WarbandMate_*` companions) |
| Contracts & docs | `docs/v2/` (`CONTRACT.md`, `ARCHITECTURE.md`, `TERMINOLOGY.md`, `UI_STANDARD.md`, `WOW_API_NOTES.md`) |
| Tests | `tests/v2/run.lua`, `tests/v2/stub.lua` |
| Checks / packaging | `scripts/check_v2.py`, `scripts/check.sh`, `scripts/package_v2.sh` |
| Deploy / runtime log tools | `tools/deploy.ps1`, `tools/Get-WarbandMateLog.ps1` |
| Installed addons | `D:\Program\World of Warcraft\_retail_\Interface\AddOns\WarbandMate*` |
| SavedVariables | `D:\Program\World of Warcraft\_retail_\WTF\Account\<account>\SavedVariables\WarbandMate*.lua` |

Legacy 1.x code, docs and harnesses are archived locally under `legacy/` (gitignored) and
are not part of v2; never reference or edit them for v2 work.

## Mandatory workflow

Before editing any addon code, read the latest runtime log first:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\Get-WarbandMateLog.ps1 -Last 20 -Full
```

- Fix every `blocked`/`forbidden`/error entry belonging to the installed version in the
  same update.
- After deploying, `/reload` in game to flush SavedVariables, then re-check the log.
- Record the log check and fixes in `CHANGELOG.md`.
- Before implementing a new WoW mechanic/API, event, CVar, secure action, hook or
  protected-frame behavior, read `docs/v2/WOW_API_NOTES.md` and verify the API in the
  client-generated docs / Blizzard UI source for the target `## Interface`. Plan the
  combat/secret/CVar/hook handling first.
- **One finding, one entry**: every newly discovered WoW mechanic/API pitfall must be
  recorded as a new `WOW-xxx` row in `docs/v2/WOW_API_NOTES.md` with the rule and
  regression test in the same change; do not leave one-off workarounds undocumented.

Checks before finishing:

```powershell
python scripts\check_v2.py
lua tests\v2\run.lua
# optional via Git Bash:
# & 'C:\Program Files\Git\bin\bash.exe' scripts/check.sh
# & 'C:\Program Files\Git\bin\bash.exe' scripts/package_v2.sh
```

Deploy:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\deploy.ps1
```

`deploy.ps1` mirrors `addons/WarbandMate*` to `Interface/AddOns`, writes a backup zip into
`backups/`, and removes stale/legacy `WarbandMate*` folders before copying.

## Engineering consistency rules

Full rules live in `docs/v2/ENGINEERING_RULES.md`. Before adding/changing code:

- Item metadata only via `UI.Data.ItemProfile` / `Data.Item`; expansion names via
  `UI.Data.ExpansionName`; money only via `UI:FormatMoney` (`GetMoneyString` is
  allowed only in `UI/Data.lua`).
- Item usefulness only via `UI.CollectionStatus` + `UI.ItemUtility`
  (`ShouldDim` = owned appearance/collectible duplicate only).
- Persisted state lives in `db`/services; service getters return snapshots
  (`ns.CopyTable` or companion-local deep copy), writers update revision.
- Overlay families share one debounce controller and one settings-sync path;
  feature `applyOption` must not duplicate `Sync*`.
- Persisted migrations only through `ns.Migrations:Run(db, key, ...)`; never
  write `settings.migrations.*`.
- Non-component dimming only via `UI.VisualState`; specialized raw textures only
  via `UI:CreateTextureRegion`; never call `.SetDesaturated` or
  `:CreateTexture(` directly outside host `UI/`.
- Terminology/copy: `出售价格`, `账号`, `黑市拍卖行`, `藏品`, `账号共享`;
  outcome-driven short descriptions. `scripts/check_v2.py` enforces the
  machine-checkable subset.

## Architecture rules

- Every addon registers itself exactly once via `WarbandMateAPI:DefineModule(manifest)`
  (companions too, with `addon = addonName` and `savedVariable`). Do not add legacy APIs
  (`RegisterPlugin`, `CreateFeatureModule`, `RegisterSettingsOptions`, `EmbedSettings`,
  `DataHub`, `TAB_META_BY_ID`).
- Every top-level tab is one module, except dense categories (`interface`, `gameplay`)
  whose manifests use `group` to bundle related module pages under a semantic group
  tab with a compact page-header sibling switcher; module ids, commands, storage and
  views remain single-module pages. Modules have `category` (`character`, `profession`,
  `interface`, `gameplay`, `social`, `quests`, `settings`), `title`, `description`,
  `keywords`, and either:
  - `views` (kind `view`, data/operation pages) with an automatic final `设置 / Settings`
    subtab when `hasSettings` is true; or
  - no views (config-only page rendered from `features`/`controls` schema).
- Never embed settings controls manually in a view; never write custom page shells for
  config-only modules.
- Features are independent: register events/timers/hooks only inside `activate(ctx)` via
  `ctx`, clean up everything in `deactivate` / returned cleanup, default write-actions to
  `false`, guard optional WoW APIs, never write custom fields on Blizzard frames (use weak
  tables), respect combat lockdown and secret values.
- Use host UI helpers (`UI:MakeLabel`, `AddSectionTitle`, `AddTextPair`,
  `AddAlignedStatPair`, `CreateButton`, `CreateCheckbox`, `CreateInput`, `CreateDropdown`,
  `CreateListView`, `CreateScrollFrame`, `CreateEmptyState`, `ShowViewerWindow`,
  `ShowCopyDialog`, `FormatMoney`, `FormatNumber`, `Trim`). Views receive `(panel, ctx)` and
  should not call `UI:AddPageHeader` (the host adds the module header).
- Services are versioned: `WarbandMateAPI:RegisterService(name, version, api)`,
  `GetService(name)`; manifest `requires` declares optional dependencies and feature code
  must degrade cleanly when a service is absent.
- Companion add-ons keep `Localization.lua` (`ns.L` en/zh), `Views.lua`, `Manifest.lua`
  and their `.toc` (Dependencies: WarbandMate, Category official Blizzard enum,
  Version matches `ns.version` in host).
- All user-facing text must be localized (host: `ns.T(en, zh)`; companion: `ns.L`).
  Follow `docs/v2/TERMINOLOGY.md` official terms; banned words are checked by
  `scripts/check_v2.py`.

- Secrets, combat lockdown, CVar scope/restore, native tooltip ownership and hook rules
  for WoW mechanics live in `docs/v2/WOW_API_NOTES.md` (`WOW-001` onward). Follow the
  pre-flight lookup order before coding; record every new mechanic/API finding there.

## Settings & UI conventions

- Stable IDs: `<moduleId>.<feature>[.<option>]`; custom controls keyed in manifest
  `controls`; defaults stored in `module.settings`.
- Single-column full-width declarative settings, grouped with headers, parent-dependency
  disable/indent, reset-to-defaults button, global search (`/wm search`, Ctrl+F via window
  popup) with bilingual keywords and deep links.
- Visual tokens live in `UI/Style.lua`; use native templates/fonts only.
- View pages use 948px width; two-column standard 468 + 24 + 456; lists use
  `CreateListView` (native ScrollFrame + rows, scroll memory), no pagination, empty states
  required.

## Versioning

- Current version: 2.1.0 (`WarbandMate.toc` + `addons/WarbandMate/Core/Init.lua`, companions
  share `2.1.0`). Bump relevant `.toc` (and host `ns.version`/CHANGELOG) for releases.
