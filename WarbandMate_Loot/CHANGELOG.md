# Changelog

## 1.0.7

- Recent loot list is now a native scrolling list

## 1.0.6

- Settings page registers through the native descriptor API only; canvas fallback page removed

## 1.0.5

- Renamed from 拾取 to 战利品 (official loot term) and moved to the Control > Basic group

## 1.0.4

- Toast item name uses the standard strong body style

## 1.0.3

- Tab declared in the Interface group for the grouped tab strip and ESC page order

## 1.0.2

- Chat parsing skips protected ("secret") strings instead of raising inside the loot handler on retail 12.x

## 1.0.1

- Loot toast quality color now uses `C_Item.GetItemQualityColor` with a guarded fallback for retail 12.x

## 1.0.0

- Initial LootMate plugin
- Custom loot toast and recent loot list
- Optional quick loot (off by default)
- Quality/mount/pet filters
- `loot.recent` DataHub stream and `loot` service
