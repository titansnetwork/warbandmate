# Changelog

## 1.2.11

- Tab title uses the standard section-title style

## 1.2.10

- Settings registration uses the host native settings API only; canvas/legacy ESC registration fallbacks removed (standalone window unchanged)

## 1.2.9

- Panel/toast text aligned to the host UI standard tokens (label/value colors, strong toast title)

## 1.2.8

- Stats/history columns widened to a 24px mid gutter around the divider

## 1.2.7

- Tab is now a sub-tab of the host Professions module (钓鱼 first); `/wm fish` opens it there. The addon itself is unchanged

## 1.2.6

- Tab columns snapped to the host 12-column grid (stats 6 columns, history 6 columns)

## 1.2.5

- Chat notifications now use the shared short `<WM>` prefix instead of "FishingMate"

## 1.2.4

- Tab is now declared in the Professions group, so it sits with Cooking and Archaeology in both the tab strip and the ESC page list

## 1.2.3

- Settings page is now titled 钓鱼 (Fishing) to match the other module pages
- Removed the "edit stats panel" button: it opened the shared edit mode but never moved the fishing panel, so only the toggle remains
- Tab layout: session stats in the left column, saved sessions in a right column that scrolls through all 20 history entries
- New "Hide NPC nameplates while fishing" option (off by default), borrowing BetterFishing's CVar set: friendly/interactive names and nameplates are hidden during a cast, hostile names stay, everything is restored afterwards; automatically skipped while BetterFishing itself is loaded

## 1.2.2

- The tab's "Settings" button now opens the FishingMate page in `ESC > AddOns` instead of the WarbandMate root page

## 1.2.1

- Fixed the loot toast erroring every catch on retail 12.x: item quality color now uses `C_Item.GetItemQualityColor` with a guarded fallback

## 1.2.0

- Fishing stats panel joins the unified HUD system: `/wm edit`, resize, scale and saved geometry
- Fishing toast participates in the shared toast stack
- Lure priority uses the Blizzard StaticPopup input instead of a custom dialog

## 1.1.0

- Fishing settings now use the official Settings vertical layout inside WarbandMate
- Added a stats-panel edit mode: drag to move and resize from the lower-right corner
- Panel size and position are saved; `/wm fish edit` toggles edit mode
- Lure priority is edited from a dedicated dialog

## 1.0.3

- Fishing options page scrolls inside the Settings window instead of overflowing
- Fixed stat column alignment in the WarbandMate fishing tab

## 1.0.2

- Transparent, click-through fishing HUD mode (no backdrop, border, title, or buttons)
- Settings moved into the WarbandMate settings tree when the host is present

## 1.0.1

- Fishing stats panel now shows on login, anchored to the left side by default
- Added a separate Reel / Interact key binding
- Added nearby-NPC blocking and a 12-yard interaction range for soft targeting
- Added the Block nearby NPCs option

## 1.0.0

- Renamed the addon to FishingMate and folder to `WarbandMate_Fishing`
- Added `## Dependencies: WarbandMate`
- Registered a Fishing tab and `/wm fish` command through `WarbandMateAPI`
- Uses the host ErrorLog instead of a duplicate implementation
- SavedVariables renamed to `WarbandMate_FishingDB`
- Localization keys renamed to `WM_FISH_*`

## 0.2.0

- Added ErrorLog, SafeCall, `/fm errors`, `/fm errors copy`, `/fm errors clear`
- Added command registry: `/fm options`, `/fm panel`, `/fm session end|reset|status`, `/fm debug on|off|toggle`, `/fm version`, `/fm help`
- Kept legacy `/fm end`, `/fm reset`, `/fm debug`, `/fm panel`
- Added DB schema v2 with a one-time settings/history backup
- Session panel and catch toast now create lazily
- Added `GetMouseFoci` compatibility fallback
- Added gradient addon icon, AddonCompartment entry, and window icon
- Added `ADDON_ACTION_BLOCKED` / `ADDON_ACTION_FORBIDDEN` logging
