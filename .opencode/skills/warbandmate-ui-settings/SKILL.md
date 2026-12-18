---
name: WarbandMate UI & Settings Conventions (project)
description: Apply WarbandMate v2 UI, terminology, page-type and settings conventions when editing addon pages or settings.
---

# WarbandMate v2 UI & Settings Conventions

Normative sources: `docs/v2/CONTRACT.md`, `docs/v2/ARCHITECTURE.md`,
`docs/v2/TERMINOLOGY.md`, `docs/v2/UI_STANDARD.md`.

## Page model

- One module = one top-level tab. Two page types only:
  - **view** (`views`): real data/operations/editors, built with host UI helpers; never
    embed persistent settings controls in a view.
  - **config**: no views; settings auto-rendered from `features`/`controls` schema. Do not
    write custom page frames for config modules.
- A module with views + settings gets an automatic final `设置 / Settings` subtab. Never
  hide settings in another subtab or a side column.
- Single-page categories hide duplicate top page tab.

## UI helpers

Use only host helpers: `UI:MakeLabel`, `UI:AddSectionTitle`, `UI:AddTextPair`,
`UI:AddAlignedStatPair`, `UI:CreateButton`, `UI:CreateCheckbox`, `UI:CreateInput`,
`UI:CreateDropdown`, `UI:CreateListView`, `UI:CreateScrollFrame`, `UI:CreateEmptyState`,
`UI:ShowViewerWindow`, `UI:ShowCopyDialog`, `UI:FormatMoney`, `UI:FormatNumber`,
`UI:Trim`. Never call `UI:AddPageHeader` inside a view. Width is 948px; two columns are
468px left and 456px right at x=492. Lists use `CreateListView` (no pagination), with
empty states and row bind guards.

## Settings

- Declare `features` (independent toggle + options) and/or `controls` (header, boolean,
  slider, select, input, button, info) in the manifest. Stable IDs
  `<module>.<feature>[.<option>]`.
- Every control/page needs localized `name`/`description` (host `ns.T(en, zh)`, companions
  `ns.L`) and concise search `keywords`.
- Persistent state lives in `module.settings` / module DB; UI controls must not mirror
  status as read-only rows.
- Feature callbacks use `ctx`: `RegisterEvent`, `NewTimer`, `NewTicker`, `HookGlobal`,
  `HookScript`, `AddCleanup`, `GetOption`, `Print`, `LogError`, `Copy`, `IsCombat`,
  `DeferOutOfCombat`. Register events/hooks only in `activate`; fully undo in `deactivate`.
- Write/automation actions default `false`; never write custom fields on Blizzard frames
  (weak-key tables), guard optional APIs and secret values, defer protected changes out of
  combat.

## Terminology

Use approved page/term names from `docs/v2/TERMINOLOGY.md`: 提示信息/Tooltips, 动作条/
Action Bars, 单位框架/Unit Frames, 资源条/Resource Bars, 姓名板/Nameplates, 小地图/
Minimap, 世界地图/World Map, 装备与物品等级/Gear & Item Level, 属性面板/Stats Panel,
镜头与画面/Camera & Display, 界面元素/UI Elements, 拾取/Loot, 商人/Vendor, 自动交互/
Auto Interaction, 传送/Teleport, 路径点/Waypoints, 背包与物品/Bags & Inventory, 金币/
Gold, 每周进度/Weekly Progress, 配置方案/Profiles, 升级/Leveling, 宏/Macros. Banned:
界面增强, 界面精简, 任务自动化, 每周活动, 战利品(page), 路标(page), 角色配置, 库存助手,
拾取助手, 配置档, 套件, Prompts, Clean/Enhance as page names, 装等, 团本, M+, AH,
考古/工程/炼金 (use 考古学/工程学/炼金术). Run `python scripts/check_v2.py`.
