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
