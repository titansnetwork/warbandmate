# WarbandMate v2 UI Standard

This standard matches `docs/v2/CONTRACT.md` and the shared host helpers. Keep
style choices in code tokens (`UI.Style`), not ad-hoc values in pages.

## Window and layout

- One main window (`WarbandMateFrame`), default size 1020 × 698, opening
  centered; it is the only surface for pages and settings.
- Top: grouped page tab strip for the active category (`navHolder`, height 32,
  top `54`, left aligned with the content column at `36`, width **948**).
  Sparse categories keep one tab per module; dense `interface` / `gameplay`
  categories follow official-style simplified groups:
  界面：提示信息 · 动作条 · 单位与姓名板 · 背包与物品 · 地图 · 画面与界面；
  游戏：拾取与商人 · 自动交互 · 导航。 Never add sibling page tabs or
  switchers after the page title; page headers only hold the
  title/description and contextual actions (reset/reload) on the right.
  Modules in a group share one tab/page: config-only modules merge their
  settings into one scroll grouped by module/feature section headers (one
  logical settings page, not a separate tab per tiny module); modules with
  views expose their views as the page's normal sub-tabs plus one merged
  `设置` sub-tab. Reset on a merged page resets every module in the group.
  Group/page tabs are self-drawn downward tabs on the top edge of the page
  panel with three visible states
  (idle `tabIdleTop/Bottom`, hover `tabHoverTop/Bottom`, active
  `tabActiveTop/Bottom`); no state is fully transparent. Every state ends at
  the same opaque `windowSurface` color and extends 1 px below the tab row
  (`windowTabOverlap=1`) to cover and replace the panel's top border pixel, so
  each tab merges seamlessly into the content panel. Top/left/right edges use a
  dedicated rounded border mask tinted with the same flat `windowEdge` color as
  the content panel; active tabs show a 1 px top highlight. Sub-tabs reuse the
  same three-state language and full rounded border without a baseline divider.
- Bottom: category tab strip (`categoryHolder`, height 26), ordered by the
  category taxonomy (角色 · 专业 · 界面 · 游戏 · 社交 · 任务 · 设置). Native
  tabs hang below the frame bottom edge; content must never render behind them.
- Middle: fixed content viewport inside the frame: left `36` / right `36` /
  top `106` / bottom `36` above the frame bottom, content width **948**
  (1020 − 36 − 36). It is inset inside a refined page panel
  (`contentBackdrop`: left `16` / right `16` / top `86` / bottom `16`) with
  symmetric left/right/bottom frame margins and uniform `20` px padding on all
  four sides, so the view keeps its 948 px coordinate system while the page
  body has balanced breathing room.
  The panel uses `UI:StyleWindowPanel`: restrained 3 px corners, a **flat**
  warm charcoal fill (`windowSurface`, no gradient across the large area) and a
  flat 1 px muted bronze edge (`windowEdge`). Its top edge intentionally has no
  extra highlight row so attached tabs (which cover that 1 px border row and
  end at the exact `windowSurface` color) merge without a horizontal seam. No
  outer shadow or glow is used. Pages have a fixed height and never get a
  page-level scrollbar; only lists/editors inside a page scroll, and scroll
  frames clip to this viewport.
- Two-column content uses 1:1 columns **468 + 24 gutter + 456** (right column
  at `x = 492`). Lists/detail layouts use 1:2 (`308 + 616`) where specified in
  the contract; do not use three-column layouts except the profession
  workspace and the Teleport full-width icon card grid (three 300 px cards with
  12 px gutters filling 924 px). No page exceeds three columns.
- Reserve the scrollbar gutter on lists (`Style.spacing.scrollBarGutter`) and
  keep shared 1px column dividers in the gutter; do not draw per-page dividers.

## Style tokens (`UI/Style.lua`)

Use `ns.UI.Style` and helper functions (`UI:StyleText(fs, kind)`,
`UI:MakeLabel(parent, kind, x, y)`) instead of hard-coded fonts/colors.

| Token group | Keys |
|---|---|
| `Style.colors` | semantic text/status colors, `accent`, `accentText`, flat surface/border/fill tokens (`surface`, `surfacePanel`, `surfaceInset`, `surfaceHover`, `surfaceSelected`, `surfaceDanger`, `surfaceDangerPressed`, `tile`, `tileHover`, `border`, `borderStrong`, `borderFocus`, `windowEdge`, `windowSurface`, `progressTrack`, `levelingFillStart/End`, `levelingSheen`, `levelingCompleted`, `levelingCompletedStart/End`, `levelingPending`, `levelingRested`, `levelingRestedStart/End`, `scrollTrack`, `scrollThumb`, `scrollThumbHover`), three tab-state pairs (`tabIdle*`, `tabHover*`, `tabActive*`) all ending at `windowSurface`, one main button face with interaction pairs (`buttonTop/Bottom`, `buttonHover*`, `buttonPressed*`, `buttonSelected*`, `buttonDisabled*`, `buttonEdge*`), plus micro-gradient pairs reserved for compact indicators/fills (`sliderTrack`, `sliderFill`, `progressFill`, checkbox accent) |
| `Style.fonts` | `pageTitle`, `sectionTitle`, `columnHeader`, `label`, `body`, `bodyStrong`, `value`, `secondary`, `emptyState`, `edit`, `levelingTitle`, `levelingText`; `Style.textFlags` holds outline flags (`levelingTitle`, `levelingText`) applied by `UI:StyleOutlinedText` |
| `Style.spacing` | `contentWidth=948`, `windowTabTop=54`, `windowTabOverlap=1`, `windowPanelLeft=16`, `windowPanelRight=16`, `windowPanelTop=86`, `windowPanelBottom=16`, `windowContentPaddingX=20`, `windowContentPaddingTop=20`, `windowContentPaddingBottom=20`, `windowContentLeft=36`, `windowContentRight=36`, `windowContentTop=106`, `windowContentBottom=36`, `pageHeaderHeight=50`, `subtabOffset=50`, `subtabContentOffset=90`, `midGutter=24`, `scrollBarGutter=20`, `listRowHeight=32`, `listRowPitch=36`, `listRowHeightDouble=42`, `listRowPitchDouble=46`, `optionIndent=24`, `optionRowGap=6`, `levelingBarTop=24`, `levelingTopTextOverlap=3`, `levelingBottomGap=8`, `levelingStatGap=10`, `levelingDefaultTop=24`, ... |
| `Style.radii` | `xs=2`, `sm=2`, `md=2`, `lg=3`, `xl=4`, `control=2`, `inset=2`, `card=4`, `tab=3`, `panel=3` |
| `Style.sizes` | `scrollBarWidth=5`, `scrollBarMinThumb=24`, `settingHeaderHeight=30`, `settingRowHeight=30`, `settingRowCompact=28`, `settingRowSlider=34`, `tabHeight=32`, `buttonHeight=22`, `inputHeight=22`, `sliderHeight=24`, `sliderButtonSize=20`, `sliderGap=4`, `sliderValueWidth=30`, `sliderArrowWidth=5`, `sliderArrowHeight=8`, `rowHeightSingle=32`, `rowPitchSingle=36`, `rowHeightDouble=42`, `rowPitchDouble=46`, `dropdownArrowWidth=10`, `dropdownArrowHeight=7`, `dropdownRowHeight=28`, `tile=40`, `levelingBarWidth=450`, `levelingBarHeight=12`, `levelingHeight=64` |
| `Style.effects` | `highlight` (1 px top inner highlight line), `insetShadow` (1 px recessed top shadow line); legacy glow/shadow entries remain zeroed for compatibility and are not rendered |
| `Style.surfaceAssets` | restrained 9-slice mask/border templates (`ui_round_2/3/4.tga`, `ui_round_top_3.tga`, `ui_round_3_border.tga`, `ui_round_top_3_border.tga`) |
| `Style.popupAlpha` | `0.96` |

Semantic text kinds for `StyleText`/`MakeLabel`: `pageTitle`, `sectionTitle`,
`columnHeader`, `label`, `body`, `bodyStrong`, `value`, `muted`, `good`,
`warn`, `bad`, `fieldLabel`, `fieldValue`. Kinds map explicitly to text color
tokens (`body`/`bodyStrong` → `text`, `secondary`/`emptyState` → `muted`) so
labels never depend on font-object defaults.

## Components (`UI/Components.lua`, `UI/Business.lua`, `UI/Data.lua`)

The complete standard catalog and opts-table API is in
[`docs/v2/COMPONENTS.md`](COMPONENTS.md). Companions reach it through
`WarbandMateAPI:GetUI()`; built-in modules use `ns.UI`.

- All factories use opts tables: `UI:CreatePanel`, `CreateLabel`, `CreateHeading`,
  `CreateDivider`, `CreateButton`, `CreateIconButton`, `CreateCheckbox`,
  `CreateInput`, `CreateSearchBox`, `CreateTextArea`, `CreateSlider`,
  `CreateDropdown`, `CreateTabs`, `CreateToolbar`, `CreateList`, `CreateTable`,
  `CreateGroupedActionGrid`, `CreateSecureActionRow`,
  `CreateCard`, `CreateProgressBar`, `CreateBadge`, `CreateColorCell`, `CreateEmptyState`,
  `ShowConfirmDialog`, `ShowViewerWindow`, `ShowCopyDialog`, `AttachTooltip`.
- Business components: `CreateCharacterRow` (single-line or `twoLine`),
  `CreateCollectionRow` + `CreateItemRow`/`CreateSpellRow`/`CreateToyRow`/
  `CreateMountRow`/`CreatePetRow`/`CreateTransmogRow`, icon buttons
  `CreateItemButton`/`CreateSpellButton`/`CreateToyButton`/`CreateMountButton`/
  `CreatePetButton`/`CreateTransmogButton`, `CreateMoneyFrame`,
  `CreateProfessionRow`, `CreateRecipeRow`, `CreateLevelingBar`,
  `CreateGearPreviewPanel`; data resolvers/formatters live in
  `UI.Data` and `UI:Format*`; item level badges/colors and native/custom item
  overlay resolution live in `UI.ItemLevel`. Entity lists (characters, items, spells, toys,
  mounts, pets, transmog, recipes) must reuse these rows instead of name-only
  labels.
- Host UI owns raw `CreateFrame`/`CreateFontString` and `UI.Style` token access;
  module and companion code must use the library (enforced by
  `scripts/check_v2.py`). `UI:AddPageHeader` is host-owned and must not be called
  inside a module view.
- Lists use recycled rows with hover/selection styling by default; pass
  `rowWidth` matching the column width, `emptyText`, `onBind`/`onSelect`; no
  pagination anywhere. Tables use column descriptors (`key,title,width,align,
  sortable,formatter`) built on the same list.

Elements created in loops should be bounded and reused; avoid rebuilding
frames on every refresh when `SetText`/`SetData` suffices.

## Settings rendering

- Settings are rendered inline in the module's own page by
  `Settings/Renderer.lua` (`ns.Settings:RenderModule(container, module)`).
  There are no overlay settings panels, no Back buttons, and no per-module ESC
  option categories.
- A module with `views` gets a final `设置` sub-tab when it declares
  `hasSettings = true` (implied when features/controls exist). A module with no
  `views` is `configOnly` and shows its settings directly; it still owns one
  internal settings sub-page so `UI:OpenSettings(id)` can switch to it.
- Descriptor control types: `header`, `info`, `boolean`, `slider`, `select`,
  `input`, `button`; features generate `feature` toggles followed by indented
  `option` controls. Every non-header/info control needs a `name` and a
  `description`; custom `controls` use `type = "header"` to group long lists.
- Option dependency: set `parent = "<parent control/feature key>"` on dependent
  controls. The renderer disables/dims them while the parent is off and ignores
  callbacks until the parent is re-enabled.
- Compact system-setting rows (default): every row is a single-line
  `CreateSettingRow` (feature 30, option 28, slider 34, group header 30) with a
  subtle bottom hairline (`UI:CreateSettingDivider`) and `rowHover` highlight.
  Group headers add the same hairline at their bottom boundary so following
  rows read as separated both above and below, with symmetric 7 px text
  padding inside the header. **Descriptions are never
  rendered inline**; hovering the label area or the control shows a structured
  tooltip with the setting title + description (`title` + `description`). Info
  controls remain inline text; page-level reset/reload actions live in the page
  header toolbar instead of the settings scroll body.
- Toggle placement is contextual: top-level features and standalone custom
  booleans put the checkbox **before** the title (leading edge); nested boolean
  options put it **after** the title, right-aligned to the control column.
  Optional `toggleSide = "before" | "after"` on a feature/option/control
  overrides the default.
- Hierarchy and sync: feature titles start at the leading checkbox column;
  option labels (boolean and value controls) share the same `optionIndent = 24`
  step under the feature title. Value controls use a fixed right-hand column
  (width 260, right padding 12). Every `Sync()` reads the
  control/feature/option getter and writes the live value back into checkboxes,
  dropdown labels, sliders (numeric readout and fill), inputs and buttons —
  never sync from the control's default.
- Values: features persist to `settings.enabled[feature.id]`, options to
  `settings.options[feature.id][key]`, custom controls to
  `settings.values[key]` unless `get`/`set` are supplied. Page-header actions on
  the right of the module title/description are conditional: `恢复默认` appears
  only when that page's settings differ from defaults (`Storage:IsModuleDefault`
  / `HasNonDefaultModuleSettings`), and `重载界面` appears only when
  `ns.Reload:IsPending()`. On modules with views + settings these actions show
  only on the `设置` subtab. `Settings:ResetModuleToDefaults(module)` restores
  defaults, custom setters and feature lifecycle state. The main
  `WarbandMate 设置` page uses `恢复全部默认` (`ResetAllToDefaults`) to restore
  every module and suite setting item while preserving collected data.
- **Popups** (`CreatePopupWindow`: confirm, viewer, search) use top-level
  `FULLSCREEN_DIALOG` strata with a high frame level and raise on show, so they
  always stay above the `DIALOG` main window and its content panels.
- Platform/Blizzard frames are hooked read-only. Never store custom fields on
  Blizzard-created frames or regions; keep module state in weak-key tables and
  clean up hooks/events on deactivate.

## Text and localization

- Every user-facing string must be localized (`ns.T(en, zh)` in the host,
  `Localization.lua` tables in companions). English and Chinese strings should
  be clear and concise; use approved page titles and terminology from
  `docs/v2/TERMINOLOGY.md`.
- Descriptions explain what a setting does in one short sentence; avoid
  technical jargon/API names in player-facing text.
- Search keywords (`keywords`) include both English and Chinese terms so
  `/wm search` works in either language.

## Unified single-style revision (internal GUI library)

- **One style only**: no alternate skins/skin switch. The interface is a single
  simplified dark style combining official interaction/font hierarchy with a
  restrained custom visual layer. The library is the host-owned internal GUI
  library (`ns.UI`, shared via `WarbandMateAPI:GetUI()`); all pages, settings and
  companions consume it and own only data/callbacks.
- **Self-drawn small controls**: buttons, top page/sub tabs, checkboxes, inputs,
  search boxes, text areas, dropdowns, sliders, scrollbars, progress bars,
  badges, panels, cards and tooltips are host-drawn controls built on the
  restrained `UI:ApplySurface` layer stack: antialiased 9-slice rounded masks
  (2-4 px radii via `SetTextureSliceMargins`), flat fills for all large/static
  surfaces (window panel, panels, cards, inset areas, tiles, menus, tooltips,
  scrollbars, row states), flat 1 px solid borders, and a crisp 1 px top inner
  highlight or inset shadow line. Vertical micro-gradients are reserved for
  compact controls only (buttons, checkbox fill, slider track/fill, progress
  fill, active tab) and never span large panels or list areas. Buttons use one
  official-WoW-like main face (`buttonTop/Bottom` subtle bevel gradient + 1 px
  flat edge + 1 px top highlight) across all variants; normal/hover/pressed/
  selected/disabled are interaction states of that same face and pressed
  content travels down 1 px. Primary/destructive variants only tint text. No
  gradient borders, outer drop shadows or outer glows are rendered. Lists and
  settings rows stay flat with 1 px hairline separators and subtle row-state
  colors like native WoW panels. Native templates are allowed only for large
  window shells (`PortraitFrameTemplate` for the main window,
  `BasicFrameTemplateWithInset` for dialogs/viewers) and the bottom category tab
  strip (`PanelTabButtonTemplate`) since it is part of the outer frame structure.
- **Tokens**: `UI.Style.colors` uses warm charcoal/gunmetal flat layered surfaces
  (`surface`, `surfacePanel`, `surfaceInset`, `tile`, `tileHover`,
  `windowSurface`), semantic text colors, `accent`/`accentText`,
  `progressFill`/`progressTrack`, visible form track/thumb tokens
  (`sliderTrack`/`sliderFill`/`sliderThumb`/`sliderThumbHover`,
  `scrollTrack`/`scrollThumb`/`scrollThumbHover`), flat
  `border`/`borderStrong`/`borderFocus`/`windowEdge` tokens, and row/surface
  state colors. Only compact control tokens have paired `*Top`/`*Bottom`
  micro-gradient values (`accent*`, `danger*`, `sliderTrack*`, `sliderFill*`,
  `progressFill*`). `UI.Style.radii` owns restrained corner radii,
  `UI.Style.effects` owns the 1 px highlight/inset-shadow line alpha tokens, and
  `UI.Style.surfaceAssets` lists the rounded 9-slice mask assets.
  `UI.Style.tileStates` defines tile border/icon-alpha states; `UI.Style.motion`
  holds `fast` and `progress` timings. Window content geometry lives in shared
  `spacing` tokens (`windowContentLeft/Right/Top/Bottom`, `windowBackdropInset`)
  and `sizes` (`scrollBarWidth=5`, `scrollBarMinThumb=24`); never put geometry in
  content/view state. Main-window content is fully inside the frame and clipped
  above the hanging category tabs.
- **Content components**: high-density icon grid (`CreateIconGrid`), section
  headers with capsule progress (`CreateSectionHeader`, `CreateProgressStat`,
  `CreateSubHeader`), structured tooltip specs (`AttachTooltip`), and optional
  version background textures (`RegisterVersionBackground` /
  `ApplyVersionBackground`, low-alpha right-anchored with plain fallback).
- **Interaction & state**:
  - one focus/popup manager (`UI:SetFocus/ClearFocus/SetActivePopup/
    CloseActivePopup`) shared by inputs, dropdowns and window tab switching;
  - optional `status` tables passed to scroll frames/lists/grids persist
    normalized scroll and selected keys (`module.viewState.settings` for the
    settings page); `SetData` preserves scroll/selection and clears stale pooled
    rows/tiles;
  - scrollbar updates are deferred/synchronized after layout;
  - inputs/text areas/search boxes guard programmatic `SetText` re-entrancy,
    support `acceptLinks` drag-in item/spell/macro links and honor disabled
    semantics (clear focus, block input, dim);
  - dropdowns support max-height scrolling, disabled items, row cleanup and
    active-popup coordination; sliders are simplified single-row controls with
    left `-` / right `+` step buttons that each advance one `step` (committing),
    no min/max labels and no manual input box, plus a borderless right-aligned
    read-only numeric value (unit stripped from formatter output), wheel
    stepping, snapping, `onCommit` and sync guards;
  - secure action rows/grids (`CreateSecureActionRow`, `CreateGroupedActionGrid`)
    use `SecureActionButtonTemplate`, register `AnyUp`/`AnyDown` so they work
    under either `ActionButtonUseKeyDown` CVar state, cast spells with
    `type1/spell1` and use items/toys through `/use item:<id>` macros; leave
    right-click attributes unset so right click can toggle favorites;
  - structured tooltips cap height with internal scrolling, auto-flip/clamp,
    auto-size compact text-only widths (160-322 px), use 10/12/8 px padding,
    measure actual wrapped line heights, reset the whole pooled field set on
    every show so stale rows never overlap, and hide with their owner.
  - native item/toy/mount/pet/spell/transmog/recipe previews must use Blizzard's
    `GameTooltip` via `UI:AttachTooltip` native specs/standard business buttons
    (`SetItemByID`, `SetToyByItemID`, `SetMountBySpellID`, `SetSpellByID`,
    `SetCompanionPet`, `SetRecipeResultItem`, `SetHyperlink`) rather than the
    custom structured panel; only settings/status tooltips use structured specs.
- **Window & tabs**: the main window persists its position in
  `WandbandMateDB.settings.windowPosition` (clamped to `UIParent`, saved with
  `custom = true`), restores it on creation and saves on drag stop; missing or
  legacy bare `{0, 0}` values open centered. Category/group/module/sub-tab widths are measured
  via `UI:MeasureText` and auto-fitted to a single row instead of byte-length
  estimates or upward-wrapping rows.
- **Settings schema predicates**: controls may set `hidden = true|function`,
  `disabled = true|function`, `confirm` (buttons) and `validate` (inputs);
  `hidden` is evaluated when the page is built, `disabled` is re-evaluated on
  every `Sync()`.
- **Visual polish baseline**: single-line labels in rows/dropdowns disable word
  wrap (`CharacterRow`, dropdown value, feature/option titles); row meta widths
  are derived from remaining space so they cannot collide with or wrap into the
  right-hand label. Bordered data rows/cards share the 4 px rounded mask
  (`radii.card=4`) with roomier single/two-line heights (32/42 px, list pitch
  36/46 px), and grouped action-grid rows also default to 32 px with 6 px row
  gaps, 28 px section headers and 12 px section gaps so embedded card rows are
  no longer cramped. Page headers use a 26 px title-to-description offset
  (`pageHeaderHeight=50`, `subtabOffset=50`, `subtabContentOffset=90`) so the
  description no longer crowds the page title. Checkboxes default to 20 px with
  a restrained 2 px inset body, 2 px accent fill, checkmark and 6 px label gap;
  inputs/search boxes use aligned 8 px text insets and flat inset surfaces.
  Sliders expose a 20 px left-arrow button, a 4 px gradient track/fill with
  10×16 thumb (hover-brightened), a 20 px right-arrow button (5×8 arrow textures
  with press travel), and a tightened 30 px borderless numeric readout with no
  unit (`sliderGap=4`); inputs/dropdowns use 2 px flat inset surfaces with a
  1 px top inset shadow line and a flat 1 px gold focus border (no glow). Slim
  scrollbars are 5 px wide with 2 px rounded flat track/thumb, a 24 px minimum
  thumb, subtle hover/drag colors, and are anchored to the scroll frame's own
  vertical bounds so they follow re-anchored lists/pages. Dropdowns show an
  explicit value label inset 10 px plus a legible 10×7 px triangle texture arrow
  (down/up flip, muted → text → accent) with a 3 px gap before the arrow; menus
  use 3 px corners, 4 px inner padding, 28 px rows and a flat strong border
  without shadow/glow. Buttons use 10 px label padding, cards/rows use 4 px
  radii, compact controls/panels/tiles/badges/tooltips keep restrained 2-3 px
  radii, flat 1 px borders and 1 px highlight/inset-shadow lines. The About
  “last error” block is wrapped in an inset card instead of raw colored text.
- **Profiles integration**: profile operations emit observable hooks via
  `ns.ProfileHooks` (`saved`, `applied`, `copied`, `deleted`, `backupCreated`,
  `backupRestored`, `backupDeleted`, `imported`, `reset`); automatic backup
  follows the existing `autoBackup` setting (including before imports); export
  text uses `WARBANDMATE_PROFILES_V2` with a checksum while import still accepts
  V1 text.
