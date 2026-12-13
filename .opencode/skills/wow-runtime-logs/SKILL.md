---
name: WarbandMate Runtime Logs (project)
description: Read WarbandMate runtime errors from WoW SavedVariables while working in this repository. Use when debugging addon errors or checking the latest in-game log.
---

# WarbandMate runtime logs

Run from the repository root:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\Get-WarbandMateLog.ps1 -Last 20
```

Flags: `-Full` (full stacks), `-Json`, `-Since 60`, `-GamePath`, `-SavedVariables`.

## Notes

- Source of truth: `WarbandMateDB.errors` in
  `…\_retail_\WTF\Account\<account>\SavedVariables\WarbandMate.lua`.
- WoW flushes that file only on `/reload` or logout. If it is stale, ask for a `/reload`.
- Report entries exactly as printed; do not guess.
- Deploy changes with `tools\deploy.ps1`, then `/reload` in game.
- Update from GitHub with `tools\update.ps1` (keeps `tools\`, `.opencode\`, `backups\`).
