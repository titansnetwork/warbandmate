---
description: Show the latest WarbandMate addon runtime errors from WoW SavedVariables
---

Latest WarbandMate runtime log entries:

!`powershell -NoProfile -ExecutionPolicy Bypass -File tools\Get-WarbandMateLog.ps1 -Last 20 -Full`

Summarize what failed, group repeated errors, map them to source files/lines in this
repository, and propose or apply fixes. If the log file is stale, ask the player to
`/reload` in game first. $ARGUMENTS
