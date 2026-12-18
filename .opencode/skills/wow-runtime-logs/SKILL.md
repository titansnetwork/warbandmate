---
name: WarbandMate Runtime Logs (project)
description: Read WarbandMate runtime errors from WoW SavedVariables while working in this repository. Use FIRST before every update/edit (mandatory project rule) and whenever debugging addon errors or checking the latest in-game log.
---

# WarbandMate runtime logs

## Mandatory first step for every update

Before changing any addon code or content, run from the repository root and inspect the newest entries:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\Get-WarbandMateLog.ps1 -Last 20 -Full
```

- Fix every current-version error / `blocked` / `forbidden` entry in the same update, even if the user asked for something else; do not ignore entries because the label is `blocked`.
- Do not finish an update while a current-version error remains unexplained; if the log is stale, ask for `/reload` and re-check.
- Mention the log check/fix in the touched addon's `CHANGELOG.md`.
- After deploy, ask the player to `/reload` and verify the new log after the next `/reload`/logout.

Flags: `-Full` (full stacks), `-Json`, `-Since 60`, `-GamePath`, `-SavedVariables`.

## Notes

- Source of truth: `WarbandMateDB.errors` in
  `…\_retail_\WTF\Account\<account>\SavedVariables\WarbandMate.lua`.
- WoW flushes that file only on `/reload` or logout. If it is stale, ask for a `/reload`.
- Report entries exactly as printed; do not guess.
- Deploy changes with `tools\deploy.ps1`, then `/reload` in game.
- Update from GitHub with `tools\update.ps1` (keeps `tools\`, `.opencode\`, `backups\`).
- `UNKNOWN() blocked` / `Frame:UnregisterEvent() blocked` are taint/protected-action reports: check for custom fields written on Blizzard frames, direct `SetScript`/`UnregisterEvent`/`RegisterEvent` calls on protected frames, and use weak-key tables plus `hooksecurefunc`/`HookScript` instead.
