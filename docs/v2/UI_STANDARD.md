# WarbandMate v2 UI Standard

This standard matches `docs/v2/CONTRACT.md` and the shared host helpers. Keep
style choices in code tokens (`UI.Style`), not ad-hoc values in pages.

## Window and layout

- One main window (`WarbandMateFrame`), default size 1020 × 698, opening
  centered; it is the only surface for pages and settings.
- Top: grouped page tab strip for the active category (`navHolder`, height 32,
  top `54`, left aligned with the content column at `36`, width **948**).
  Sparse/groupped categories keep one tab per page group; top strip groups:
  角色 › 战团汇总 · 战团角色 · 命名建议 · 升级；物品 › 背包与物品 · 商人补货 · 拾取 · 金币与账本；
  探索 › 地下城与团队副本 · 地图与传送 · 任务 · 日程提醒；藏品 › 藏品；
  界面 › 提示信息 · 动作条 · 单位与姓名板 · 小地图与世界地图 · 聊天 · 自动交互 · 画面与窗口 · 信息栏；宏 › 宏；
  专业 › 专业总览 · 11 个专业页面 · 钓鱼 · 烹饪 · 考古学；设置 › 关于 · 配置方案 · WarbandMate 设置. Never add sibling page tabs or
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
  category taxonomy (角色 · 物品 · 探索 · 藏品 · 界面 · 宏 · 专业 · 设置). Native
  tabs hang below the frame bottom edge; content must never render behind them.
  `藏品` and `宏` are first-level category tabs with their own page; Collection
  and Macros no longer appear as second-level tabs under Explore/Interface.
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
- **Page header bar**: `UI:AddPageHeader` keeps a 50 px block (`pageHeaderHeight`,
  `subtabOffset=50`, `subtabContentOffset=90`) so page bodies stay uncompressed:
  title top offset `4`, description top offset `28` (muted, below the title),
  and right-side reset/reload toolbar top offset `4` aligned to the title row.
- **Section bar**: tertiary views use `UI:CreateSectionBar` (24 px high,
  `sectionBarHeight=24`, content gap `sectionBarGap=8`) for sub-region headers:
  left title + optional live stat (`SetStat`), right-aligned search/filter/action
  controls (`AddControl`, vertically centered). Sub-region headers do not render
  inline description text; put explanation on the title/bar tooltip, and keep
  stacked section content starting 32 px below the bar top. List/card section
  titles without a bar keep the same vertical centering and top/bottom rhythm.

## Style tokens (`UI/Style.lua`)

Use `ns.UI.Style` and helper functions (`UI:StyleText(fs, kind)`,
`UI:MakeLabel(parent, kind, x, y)`) instead of hard-coded fonts/colors.

| Token group | Keys |
|---|---|
| `Style.colors` | semantic text/status colors, `accent`, `accentText`, flat surface/border/fill tokens (`surface`, `surfacePanel`, `surfaceInset`, `surfaceHover`, `surfaceSelected`, `surfaceDanger`, `surfaceDangerPressed`, `tile`, `tileHover`, `border`, `borderStrong`, `borderFocus`, `windowEdge`, `windowSurface`, `progressTrack`, `levelingFillStart/End`, `levelingSheen`, `levelingCompleted`, `levelingCompletedStart/End`, `levelingPending`, `levelingRested`, `levelingRestedStart/End`, `scrollTrack`, `scrollThumb`, `scrollThumbHover`), three tab-state pairs (`tabIdle*`, `tabHover*`, `tabActive*`) all ending at `windowSurface`, one main button face with interaction pairs (`buttonTop/Bottom`, `buttonHover*`, `buttonPressed*`, `buttonSelected*`, `buttonDisabled*`, `buttonEdge*`), plus micro-gradient pairs reserved for compact indicators/fills (`sliderTrack`, `sliderFill`, `progressFill`, checkbox accent) |
| `Style.fonts` | `pageTitle`, `sectionTitle`, `columnHeader`, `label`, `body`, `bodyStrong`, `value`, `secondary`, `emptyState`, `edit`, `levelingTitle`, `levelingText`; `Style.textFlags` holds outline flags (`levelingTitle`, `levelingText`) applied by `UI:StyleOutlinedText` |
| `Style.spacing` | `contentWidth=948`, `windowTabTop=54`, `windowTabOverlap=1`, `windowPanelLeft=16`, `windowPanelRight=16`, `windowPanelTop=86`, `windowPanelBottom=16`, `windowContentPaddingX=20`, `windowContentPaddingTop=20`, `windowContentPaddingBottom=20`, `windowContentLeft=36`, `windowContentRight=36`, `windowContentTop=106`, `windowContentBottom=36`, `pageHeaderHeight=50`, `subtabOffset=50`, `subtabContentOffset=90`, `midGutter=24`, `scrollBarGutter=20`, `listRowHeight=32`, `listRowPitch=36`, `listRowHeightDouble=42`, `listRowPitchDouble=46`, `optionIndent=24`, `optionRowGap=6`, `levelingBarTop=24`, `levelingTopTextOverlap=3`, `levelingBottomGap=8`, `levelingStatGap=10`, `levelingDefaultTop=24`, ... |
| `Style.radii` | `xs=2`, `sm=2`, `md=2`, `lg=3`, `xl=4`, `control=2`, `inset=2`, `card=4`, `tab=3`, `panel=3` |
| `Style.sizes` | `scrollBarWidth=4`, `scrollBarMinThumb=24`, `settingHeaderHeight=30`, `settingRowHeight=30`, `settingRowCompact=28`, `settingRowSlider=34`, `tabHeight=32`, `buttonHeight=22`, `inputHeight=22`, `sliderHeight=24`, `sliderButtonSize=20`, `sliderGap=4`, `sliderValueWidth=30`, `sliderArrowWidth=5`, `sliderArrowHeight=8`, `rowHeightSingle=32`, `rowPitchSingle=36`, `rowHeightDouble=42`, `rowPitchDouble=46`, `dropdownArrowWidth=10`, `dropdownArrowHeight=7`, `dropdownRowHeight=28`, `tile=40`, `levelingBarWidth=450`, `levelingBarHeight=12`, `levelingHeight=64` |
| `Style.effects` | `highlight` (1 px top inner highlight line), `insetShadow` (1 px recessed top shadow line); legacy glow/shadow entries remain zeroed for compatibility and are not rendered |
| `Style.surfaceAssets` | restrained 9-slice mask/border templates (`ui_round_2/3/4.tga`, `ui_round_top_3.tga`, `ui_round_3_border.tga`, `ui_round_top_3_border.tga`) |
| `Style.popupAlpha` | `0.96` |
| `Style.icons` / `Style.iconPolicy` | unified icon registry (`brand.*`, `glyph.*`, `status.*`, `marker.*`, `official.*`) with official-atlas-first policy and `UI:GetStyleIcon` / `UI:GetStyleTexture` lookups; see `docs/v2/ICON_STYLE.md` |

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
  overlay resolution live in `UI.ItemLevel`, and collection reminder resolution
  (transmog/mount/pet/toy/decor/ensemble, bind type, catalyze) lives in
  `UI.CollectionStatus`. Entity lists (characters, items, spells, toys,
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
- **Settings hierarchy**: settings pages have exactly one classification layer.
  Grouped multi-module pages render only each module title as the section
  header (feature `group`/custom headers are suppressed); single-module pages
  render flat same-level group/custom headers, with same-group features kept
  contiguous so a group header never repeats.
- **Parent/child depth (max 2 levels)**: generated options indent under their
  owning feature. `parent = "<feature or full control key>"` is the visual
  parent; an option-to-option behavioral dependency is declared with
  `dependsOn = "<option key>"` on the option (or full control key on a custom
  control) while `parent` stays the feature/control, so the rendered tree never
  nests options more than two levels. The renderer disables/dims dependent
  controls while the parent or any `dependsOn` control is off and ignores
  callbacks until they are re-enabled.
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
- Setting row markers: rows whose control/feature/option declares `panel = true`
  (independent panel) append a 14 px `ui_marker_panel.tga` glyph immediately
  after the setting title; rows declaring `reload = true` / `requiresReload =
  true` (or options of a reload feature, or custom action buttons such as
  `windowmove.resetPositions` / `resetScales`) append a 14 px
  `ui_marker_reload.tga` glyph. Both flags render panel then reload with a 4 px
  gap, tinted `info` / `accent`, follow the disabled-row alpha, reserve label
  width so text never overlaps markers, and expose structured tooltips
  (`独立面板 / Independent Panel`, `需要重载界面 / Requires UI Reload`). Both
  marker TGAs are 32×32 bottom-left-origin 32-bit white-alpha glyphs rendered
  with `UI:CreateIcon` (`crop = false`).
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

## Iconography, artwork and card/chart readability

- **Two image classes — never mix their layout roles**:
  - **Entity icons** are square, glyph-like identity marks (item, spell, class,
    race, specialization, profession, achievement, mount, pet, toy, transmog,
    instance button, boss portrait). Render them with `UI:CreateIcon` / kind
    buttons at 16–40 px, inline with text, optionally circular-masked for
    portraits. Use WoW-style entity icons as a **hybrid** with text: icons speed
    scanning, text carries exact meaning, filter state, actions and numbers.
    Never replace filter values, action labels, settings, empty states or
    metrics with icons alone; no icon-only controls in custom pages.
  - **Artwork / key art / scenes / banners** are wide or illustrative images
    (expansion banners/logos, dungeon scene photos, instance key art, hero or
    map artwork; anything not authored as a square glyph). Never place artwork
    as a small standalone thumbnail beside text, never squeeze it into a square
    icon box, and never render it as a 12–16 px inline glyph. Use it as a
    **background surface**:
    1. **Flush & full-bleed**: artwork fills the card/header edge-to-edge on its
       anchored side (left/top/bottom or right) with no padding gap between the
       image and the border; draw a border-ring overlay above it so the border
       stays visible.
    2. **No deformation**: always cover-crop with `SetTexCoord` using the source
       aspect (`UI:SetArtworkTexture`, which resolves atlas metadata or uses an
       explicit `sourceAspect`/`baseTexCoord`); never stretch an image to fit
       the target rect.
    3. **Opacity fade + scrim**: blend the edge into the flat surface with a
       pre-baked single alpha mask (`media/ui_art_fade.tga` fades right-side
       background art diagonally from bottom-left transparent to top-right
       opaque with rounded right corners; `media/ui_art_scrim.tga` adds a
       matching background-colored scrim overlay that is strongest at
       bottom-left and vanishes top-right so artwork fuses into the card
       surface; `ui_watermark_fade.tga`/`ui_watermark_scrim.tga` for card
       watermarks; `ui_catalog_fade.tga`/`ui_catalog_scrim.tga` for 220×78
       catalog photos; `ui_fade_right.tga`/`ui_fade_left.tga` remain for
       edge-specific cases and `ui_fade_edges.tga` for floating header strips).
       Apply one plain mask per texture (never combine a diagonal mask with a
       sliced round mask); apply it after `SetTexture` and reattach masks when
       the texture is rebound. Keep the decorative area at high opacity (where
       no text sits) and let text areas fall on the low-opacity/faded tail or
       flat surface; lower the artwork itself to a restrained background opacity
       (e.g. 0.58 normal / 0.72 selected for expansion cards) and add a text
       shadow only when text still overlaps artwork. Clip circular avatars with
       `TempPortraitAlphaMask`; bake rounded corners into the same mask instead
       of applying a second sliced mask.
    4. **Foreground hierarchy**: show only the primary name plus dimension
       metadata (ordinal / expansion patch code, difficulty state, count) on the
       artwork card; put the localized name top-left as primary text and the
       compact ordinal/patch code top-right as secondary muted metadata; drop
       unknown/duplicate filler. Hover/selected states change the card surface
       and border-ring color (optional artwork alpha), never layout or image
       geometry.
    5. **Graceful absence**: when artwork is missing, keep the card surface and
       the stable title top-left / meta top-right header; never show a question
       mark or green missing-texture block, and never fall back to stretching
       another image.
    6. **Inline exceptions**: where no background surface can host artwork
       (single-line tooltip detail rows, search rows, compact metadata chips),
       use text only — show the expansion name with its patch code as text
       instead of squeezing artwork into an inline glyph.
- Reuse one icon source per entity through `UI.Data` (`ClassInfo`,
  `RaceIcon`, `FactionIcon`, `SpecIcon`) and the host components. Missing or
  unvalidated icons hide without showing question marks; unavailable/zero
  states dim icons and text instead. Artwork uses `Data.ExpansionArt` (validated
  banner atlas first, logo fallback) or `Dungeon:GetInstanceMedia`; raw
  `highResBackgroundID` fileIDs are never passed to `SetTexture`.
- Follow `docs/v2/ICON_STYLE.md`: **official Atlas first + minimal custom TGA**. Shared icons/defaults come from `UI.Style.icons` via `UI:GetStyleIcon` / `UI:GetStyleTexture`; custom TGAs live only in `addons/WarbandMate/media/` and must be registered in `UI/Style.lua` (enforced by `scripts/check_v2.py`). Never bundle extracted Blizzard art; vector previews stay in non-deployed `assets/`.
- Host artwork helpers own the layout stack: `UI:SetArtworkTexture` (aspect-
  preserving cover crop for textures/atlases), `UI:ApplyTextureMask` (single
  plain mask with explicit `CLAMPTOBLACKADDITIVE` wrap, reattached after
  `SetTexture`), `UI:ApplySurfaceBorderOverlay`
  (border ring above flush art), `UI:CreateCardWatermark` (square card
  watermark anchored flush top-right, sized by the caller, diagonal
  bottom-left→top-right fade with a background-colored diagonal scrim, rounded
  corners and warm tint) and `UI:CreateArtworkCard` (rounded card with right-anchored flush banner
  background fading diagonally from bottom-left to top-right, a matching
  surface-colored diagonal scrim, title top-left and secondary ordinal/patch
  code top-right, lowered artwork opacity, selected/hover/dim states and stable
  header layout when art is absent).
- Method-like card/chart patterns: 职业分布 uses a 4-column class card grid
  (class icon, bold name, right count, spec icon+count chips, 50 px diagonal-fade
  class watermark aligned to the top-right corner with blending scrim — 250% of
  the 20 px leading icon, not full card height); 专业总览 uses 3-column
  profession cards with the same 50 px top-right diagonal background watermark
  (second-line meta sits at y = -36 for clear top spacing);
  种族分布 keeps the race × class heatmap table with a floating
  class-icon header row, race-icon row labels and clickable cells that filter
  the roster; 升级 uses compact stat tiles and a summary card without a
  duplicate inner heading; character and name details use compact hero/field
  cards rather than denser text blocks.
- Dungeon expansion rails (`dungeon.catalog`) have no `All expansions` row
  (clicking a selected expansion deselects to all with no row highlight) and
  show no counts. Each row is a `UI:CreateArtworkCard` (196×54): the
  right-anchored 112×54 expansion banner fills the card edge-to-edge as a
  cover-cropped, rounded-clipped background that fades diagonally from
  bottom-left to top-right (`ui_art_fade.tga` single pre-baked mask) with a
  matching background-colored scrim texture (`ui_art_scrim.tga`) at a lowered
  opacity (0.58 normal / 0.72 selected);
  the localized expansion name is top-left primary text and the ordinal/patch
  code (e.g. `12`) is top-right secondary muted metadata, both with shadow.
  Selected rows use the warm selected surface + focus border; hover uses the
  hover surface + strong border. Rails reserve the standard 24 px right gutter
  (`rowWidth = 196`, `rightInset = 24`) so the scrollbar sits in the gutter with
  a 15 px gap from the cards and never overlaps them. Collection instead uses
  its left rail for collection category navigation (see below).
- Teleport expansion section headers use a 160×20 cover-cropped, edge-faded
  banner strip behind the header row with the patch code right-aligned; home
  and favorites have no artwork/code. `Tooltip` expansion detail rows are
  text-only (`Expansion name · code`). Teleport card availability is tri-state
  (`可用 / 未拥有·未收集·未学习 / 检测中`): confirmed available cards use good
  subtitle styling, unavailable cards are muted/desaturated, unknown rows stay
  visible in the Available-only view with `检测中` status, and spell/toy/item
  events refresh the panel automatically with a 0.2 s debounce (Refresh remains
  a manual fallback). Inventory-backed item availability distinguishes scanned
  zero counts from unknown state via `GetLastScan()`.
- Collection cards always show the item-quality inner border (`Data.QualityColor`,
  common white fallback) and encode ownership through brightness/name/glyphs:
  collected cards use a full-bright saturated icon, normal/quality-colored name
  and green `✓` corner glyph, while uncollected cards use the dim card surface,
  desaturate the icon (0.42 alpha), mute the name and leave the glyph empty
  (`×` for unobtainable, `★` for new); metadata is one concise source/expansion
  line fitted to the 112 px card text width, and a pinned wishlist card shows a
  `♥` corner glyph. Icons and titles are separate hover zones so the icon shows
  the native GameTooltip preview and the title shows the extended structured
  tooltip.
- Item collection reminders (`itemoverlay.collection` + `tooltip.collections`)
  use one shared `UI.CollectionStatus` resolver for transmog appearances,
  mounts, pets, toys, decor and ensembles. Native bag/bank/merchant/auction/mail
  buttons and host `CreateItemButton` icons show a compact corner glyph (14 px,
  10–12 px on small host buttons) whose **shape** encodes the state — check
  (learned from this item), double check (learned from another item), lock
  (learned but unusable by this character), question (not learned), slash
  (not transmoggable) or half-disc (ensemble partial) — while **color** encodes
  the bind type: soulbound blue, bind-on-equip gold, warbound pink, consumable
  green. It never relies on color alone; `hideKnown` can hide learned/collected
  reminders. Tooltips append the same state as a 12 px icon + colored line
  (`幻化已学会 / 幻化未学会 / 套装外观…`), a colored bind line
  (`绑定：灵魂绑定 / 装备后绑定 / 战团绑定`), collectible status lines
  (`已收集：坐骑` etc.) and a `可催化` reminder from the guarded bag/equipment
  tooltip hooks. Badges re-resolve the live item on every refresh and are
  force-revalidated on bag/bank/merchant/auction/mail/guild-bank events,
  merchant page/tab clicks and wheel scrolling, so recycled slots never keep
  the previous item's reminder.
- **Data first**: persisted state belongs to `ns.db` / SavedVariables and is exposed as snapshots; renderers derive labels/colors/dimming from the snapshot and never keep a second display-state source.
- **Read/write boundary**: service getters must return copies (`ns.CopyTable` or local equivalent); writes happen only through service methods which bump revisions/caches. Caches must have one explicit invalidation owner.
- **Copy rules**: outcome-driven short descriptions; one term per concept (`出售价格`, `账号`, `黑市拍卖行`, `藏品`, `账号共享`); no internal implementation names in user copy; no “Vendor price/商人售价” ambiguity.
- **Item utility dimming (`itemoverlay.utility`)**: `UI.ItemUtility` only maps collection state to `duplicate/needed/maybe/unusable`; only `duplicate` (owned appearance or collectible) dims an icon. Merchant, auction house and Black Market Auction House buttons are refreshed by the single overlay debounce scheduler; capture/restore goes through `UI.VisualState`, and unknown/needed items stay bright. Item tooltips show item level and `出售价格` on one compact line and expansion detail uses `UI.Data.ExpansionName`.
- **Recipe item coloring (`itemoverlay.recipe`, default off)**: merchant, auction house and Black Market recipe items get a controller-owned border overlay (green `good` when any warband character knows the recipe, amber `warn` when scanned as unlearned; unscanned recipes and non-recipe items stay unmarked). Borders are drawn on separate plain annotation frames and never write fields on Blizzard item buttons; merchant/auction scope options and the shared overlay debounce scheduler refresh marks on vendor/AH/Black Market/profession events.
- Dungeon route detail uses a full-width 36 px header row (`y = 0`, width 948)
  with the 24 px instance icon at far left, the instance name label spanning
  `x = 30..344`, the shared difficulty button row starting at `x = 356`
  (`y = -7`, 22 px tall matching the common button height), and sync/reset/
  entrance controls on the right (`syncX = 716`, reset right inset 90, entrance
  at top-right). Difficulty is no longer squeezed into a second row or limited
  to the left column. Below the header (`y = -44`) the detail body is a strict
  2:1:1 three-column layout: map column 462 px at `x = 0`, boss list column
  231 px at `x = 474`, loot list column 231 px at `x = 717` (12 px gutters).
  The left map column fills 100% of its 462 px width; the map canvas height
  follows the map layer aspect ratio (`height = 462 * layerHeight / layerWidth`)
  so the complete map is visible without cropping or distortion (contain-fit
  tiles at origin 0,0 with full UVs). A footer row holds the floor dropdown,
  optional variant dropdown and 96 px world-map button; maps taller than 420 px
  overlay the footer on the map bottom edge so the column stays inside the
  556 px viewport (e.g. a square 512×512 layer renders 462×462 with a 42 px
  target panel below at `y = -514`). The single-row 42 px target panel shows the
  boss avatar/name plus mark/navigate buttons. Both the boss list and loot list
  are visible at the same time without tabs: boss rows use 38 px pitch and loot
  rows use 44 px two-line pitch in 219 px rows. Selecting a boss filters the
  loot column to that boss's drops; clearing the selection shows all bosses'
  loot. The loot header has a default-checked `仅未收藏 / Uncollected only`
  checkbox (replacing the old filter dropdown): checked hides collected loot,
  unchecked shows all. Each difficulty button uses
  the shared fixed 80×22 px size (never resizes by difficulty count or label)
  and a single centered difficulty name; lockout cadence chooses the hue from
  `Style.colors.lockoutRule` (official rules: `无 / 每日 / 每周 / 单次` =
  None / Daily / Weekly / Once). The button base, border and sweep are one hue
  family: dark tinted base, darker border, and a collection fill that advances
  in five discrete stages (0 / 25 / 50 / 75 / 100%; a ratio reaches a stage only
  when it crosses the threshold, e.g. 8/13 fills 50%, never 100% until complete).
  Tooltips carry state wording, the official lockout rule, total unique loot
  progress (`collected/total` across all unique items, no per-kind breakdown)
  and the click hint. Kill stats, clear marks, the separate CD label and the
  trailing collection progress widget are removed — boss avatar state in the
  list/map already marks kills and each difficulty button carries its own
  collection progress. Chinese UI terminology uses official `首领` (never
  `Boss`) and the loot list uses `战利品` (never `掉落`). Boss rows
  use single-click to select and double-click (within 0.35 s) to toggle the kill
  mark, with the boss avatar kill/selected state and row selection only (no
  status text/dot); the right edge shows only the numeric `collected/total`
  loot progress (no repeated `战利品` word). Loot rows use two lines: item name
  plus the native item type below it (`Dungeon:GetItemTypeText`: mount / pet /
  toy labels, otherwise the client `itemSubType` / `itemType`, then the equip
  slot label or `装备 / 物品` fallback — never a blanket `幻化` fallback); they
  do not show the source boss name or collected/uncollected status text/dot
  because dimmed name/icon color already distinguishes collected entries.
  Collected state is resolved through the exact transmog source/appearance APIs
  (`C_TransmogCollection.GetAppearanceSourceInfo`, `GetSourceInfo`,
  `PlayerHasTransmogItemModifiedAppearance`, and
  `GetAllAppearanceSources` with authoritative per-source checks) rather than
  trusting stale flags on `GetAppearanceSources`; the same state drives row
  dimming, the `Uncollected only` filter, loot status dropdown and collection
  progress counts.
  Hovering a loot row/item icon opens the native Blizzard `GameTooltip` via
  `UI:AttachTooltip` native specs (`SetItemByID`, `SetToyByItemID`,
  `SetMountBySpellID`, `SetCompanionPet` with item-ID fallback). The optional
  `collection.lootPreview` try-on card stays hidden by default; Ctrl+clicking a
  loot row or the detail header toggles it on/off and the card stays open after
  leaving the row until toggled again or the page hides; item links are carried
  on `Dungeon:GetItemInfo`. The map
  footer holds the floor list on the left, optional route-variant dropdown and
  the world-map button on the right.
  Route geometry is drawn with native `Frame:CreateLine` line primitives
  (`SetThickness` / `SetStartPoint` / `SetEndPoint`, shadow at sublevel 2 and
  main stroke at sublevel 3) on both the detail floor map and the world-map
  overlay instead of rotated texture rectangles; the moving flow trail samples
  the same smoothed route polyline so it stays centered on the stroke, and its
  active length is clamped to `min(trailLength, distance)` so a loop restart
  never draws a wrap-around segment from route end back to route start. Boss pin
  number badges anchor at the top-left corner of the pin instead of the
  top-right, and selected pin emphasis scales only the inner 32 px portrait
  avatar (1.12) while the anchored pin frame stays at scale 1 so its anchor
  offsets never drift.
- Dungeon catalog rows use an 84 px pitch with a 78 px rounded card and uniform
  12 px padding on all four sides. The 220×78 artwork (from `EJ` `buttonImage1`'s
  official 174×96 art region, or a square fallback) sits flush on the right/top/
  bottom edges, cover-cropped without distortion, clipped and faded diagonally
  from bottom-left to top-right by the single pre-baked
  `ui_catalog_fade.tga` mask whose right edge stays fully opaque, with a
  matching surface-colored `ui_catalog_scrim.tga` scrim texture that reaches
  zero at the right edge so the artwork meets the border without a right-side
  gap; the `ui_round_4_border.tga` overlay sits above it. The title row has a 20 px type icon at x=12
  (`MINIMAP\Dungeon` / `Raid`; if the icon fails, localized type text shows at
  x=12 and the title shifts to x=78), a shadowed name at `y = -12`, and far-right
  dungeon collection progress `n/m` (`Dungeon:GetInstanceCollectionStats`) at
  top-right x=-12. The bottom row aligns the difficulty button group on the left
  at x=12 and the boss avatar group on the right at x=-12, both 12 px above the
  bottom edge and vertically centered: up to four compact single-line difficulty
  buttons (`80×22 px` matching common button height, 4 px gaps) and up to ten
  24 px circular boss avatars (4 px gaps). When an instance has more than ten
  bosses, the ten avatars are followed on the right by a matching circular
  pseudo avatar with a centered `+` glyph (tooltip states the remaining boss
  count) instead of hiding the extra bosses silently. Each single-line button shows only the
  difficulty name with the official lockout-rule hue and the five-stage same-hue
  sweep fill described above; its tooltip includes official state wording,
  lockout rule, total unique collection progress (no per-kind breakdown) and a
  click hint. Clicking a difficulty button sets that difficulty and opens the
  detail view directly; clicking the row opens detail at the current difficulty.
  Boss portraits use one shared circular `BossAvatar.Create` component in
  every surface instead of separate ad-hoc textures: catalog row avatars
  (24 px outer / 22 px plate / 20 px portrait), detail boss rows (24 / 22 / 20),
  the target panel boss avatar (28 / 26 / 24) and route map pins (32 / 30 / 28). Every avatar stacks a circular
  rim, a dark circular plate, the circular-cropped portrait (`TempPortraitAlphaMask`,
  0.08–0.92 crop) and an optional kill slash; all three concentric layers share
  one 24 px circular `MaskTexture` via `UI:ApplyTextureMask(..., { sharedMask })`
  to keep catalog/route frame creation bounded. The old square map-pin skull
  placeholder is gone and map pins show the same boss portrait as lists.
  Avatar states are explicit and never rely on color alone: **alive** uses the
  dark `surfaceInset` plate and subtle `border` rim with a saturated full-alpha
  portrait; **killed** uses the dark red `surfaceDangerPressed` plate, a muted
  `bad` rim (55% alpha), a desaturated portrait dimmed to 42% alpha (64% when
  hovered/selected) and a crisp 2 px `bad` diagonal kill slash (100% when
  active); hover uses `borderStrong`, selection uses `borderFocus`, and selected
  map pins keep their 1.12 emphasis scale on the inner avatar only. Hovering a boss avatar shows the journal
  introduction plus a localized `状态：已击杀 / 未击杀` line, clicking an avatar
  opens the instance detail, and bosses beyond ten collapse into the right-end
  `+` overflow pseudo avatar. In the catalog the
  killed state prefers the selected difficulty when it has a lockout or manual
  marks, otherwise the highest locked difficulty with recorded kills; the
  detail list, target panel and route map pins share the selected-difficulty
  live + manual kill summary. No trailing availability column, no standalone
  metadata/boss-count line and no Encounter Journal pseudo instance `1319`; keep
  large surfaces flat, use existing `Style` surface/radius/text tokens, and
  create catalog boss avatars, boss slots, boss bars and circular route-pin
  badges with plain frames (`UI:CreatePanel({ plain = true })`, no
  `BackdropTemplate` overlay) while `dungeonInstanceList` uses virtual
  `overscan = 0` to bound first-open card creation cost.
  reserve micro-gradients for compact controls/progress fills only.
- Collection module (`collection.catalog` + `collection.wishlist`): only two
  views are exposed; the Overview, Drops & Appearances and Special Collections
  tabs are removed, while the seven special collection groups are kept in the
  left category rail. `collection.catalog` opens directly on the catalog with
  `坐骑 / Mount` selected by default (no overview landing page). Left 220 px
  rail lists `坐骑 / 宠物 / 玩具 / 传家宝 / 外观 / 营区` and the seven
  special groups (dragonriding manuscripts, soulshapes, Delver's Dirigible,
  Pepe hats, druid forms, warlock demon skins, hunter skill books) with
  collected/total counts and a progress tooltip; selecting a special group
  queries `ns.CollectionExtras` and uses the same card grid/search/progress row.
  The right 704 px panel keeps a simplified header with only a 360 px search
  box, collection summary line + progress bar and `打开藏品 / Open Collection` journal button (no
  expansion/source/status/sort dropdowns or clear button), followed by a
  `UI:CreateCardGrid` virtualized grid of 3 columns × 216×76 cards at 680 px
  viewport (16 px column gap, 12 px row gap). Cards show a compact 40 px icon
  (always quality-colored inner border from `Data.QualityColor`, common white
  fallback) and a 2-line name on a strong outer-bordered
  card surface (`collection`/`collectionDim` states with `borderStrong`,
  `borderFocus` on hover); the card meta line is intentionally removed.
  Collected cards use a bright saturated icon and quality-colored name with a
  green `✓`; uncollected cards use `surfaceInset`/dim state, desaturated icon
  at 0.42 alpha and muted name; unobtainable entries show `×`, pinned wishlist
  cards show a `♥` corner glyph. Each card has an icon zone with native
  GameTooltip preview (`SetMountBySpellID` / `SetCompanionPet` /
  `SetToyByItemID` / `SetItemByID`) and a text zone with the extended
  structured tooltip. Shortcuts: left/Ctrl+ click previews (native `DressUp*`
  with official journal fallback), Shift+ click sends the item/spell link to
  chat, Shift+Ctrl+click toggles wishlist, Alt+click opens the official
  Collections Journal, right-click also toggles wishlist. Supports `heirloom`
  (`C_Heirloom`) and `housing` 营区装饰 (`C_HousingCatalog` searcher) as
  first-class kinds alongside mounts, pets, toys and appearances.
- Collection wishlist (`collection.wishlist`): reuses the same left category
  rail (main kinds and special groups with wishlist collected/total counts,
  defaulting to `坐骑 / Mount` with no all-categories entry), simplified
  search/progress/journal header and 3-column 216×76 card grid to list the
  selected category's wishlist entries, including special-collection targets.
  Search filters the current category; right-clicking a card removes it from
  the wishlist and updates the grid immediately. Empty state explains how to
  add an entry (right-click a collection card).
- Dungeon progress (`dungeon.progress`) opens on a SavedInstances-inspired
  account tracker with four 24 px tabs: `副本锁定 / Lockouts`,
  `货币与资源 / Currencies`, `周常与事件 / Weekly`, and `当前副本 / Current
  Instance` (the original boss/achievement/reputation checklist). The tabs sit
  directly below the shared dungeon toolbar when it is visible. On every tracker
  tab, a dedicated 24 px utility strip below the tabs keeps the account summary
  on the left and only that tab's controls right-aligned: a 72 px `刷新 /
  Refresh` button (record the current character again), plus `Favorite
  instance` (`148 px`), `Show expired` (off by default; includes expired
  lockouts retained from prior snapshots and never overrides live lockouts),
  `Configure currencies` (`158 px`), or `Show bonus rolls` as appropriate; all
  controls have tooltips and never overlap the tabs, summary or each other. The
  summary label owns a structured tooltip listing every character's lockouts,
  money, honor and conquest weekly caps. Lockout rows are read-only
  per-character+difficulty rows with name/meta/status (`240 + 408 + 150 px`)
  plus `Link` (inserts the lockout chat link), route (`60 px`) and favorite
  `☆/★` buttons with their own tooltips; hovering the row shows the secondary
  tooltip with character, lock status, remaining/expired time, killed/available
  bosses and chat link. Favorited instances always appear as a `关注 · 可击杀`
  shopping row when no active lockout exists. Currencies are configurable from
  a popup checklist and show all-character values with weekly earned/cap;
  weekly rows cover current expansion world bosses, holiday LFG bosses, LFR
  looted bosses, daily/weekly quests (hover lists completed quests), Tanaan oil
  bosses, garrison invasion rewards, Darkmoon monthly quests, Timeless Isle /
  Isle of Thunder special loot, profession cooldowns, account hourly instance
  limit (10), Mythic+ keystone (`+level map`), Mythic+ weekly best
  (`+level · mm:ss` with all dungeon bests in tooltip), Great Vault M+ slots
  (`unlocked/total` with `★` when rewards are ready and per-slot progress in
  tooltip) and optional bonus rolls (hidden by default). Weekly best and Great
  Vault rows hide stale entries after their recorded `weeklyResetAt` and show
  `·` with an expired-refresh tooltip while the owned keystone remains
  visible; missing snapshots/values show `·`. Optional tracker
  calls are error-protected so a missing helper degrades to the localized empty
  state instead of leaving the page blank; the instance tab preserves its
  dropdowns, four stat cards and list with localized empty states.
- Delves (`dungeon.delves`): a standard two-column 468 + 24 + 456 page. Left
  column fills its bounds with a 46 px two-line list (24 px map/gem icon, delve
  name, zone meta, right-aligned `丰裕 / 当前` status and a hover tooltip) under
  a compact section header whose title/count sit left of a 176 px right-aligned
  control strip: a 18 px bountiful-only checkbox with `仅显示丰裕` label and a
  62 px refresh button (no overlap between stat, checkbox label and button;
  both controls have tooltips; empty filter state says `当前没有丰裕地下堡。`).
  Right column stacks compact sections: selected delve + waypoint
  button (`112 px`, tooltip), current delve tier/lives/deaths + Leave Delve
  button (`112 px`, tooltip), companion name/level with right-aligned XP/status
  label + a slim 8 px pill progress bar (no inline text) + setup line, weekly
  resource lines (keys, shards, gilded stashes, bounty, lure; non-zero values
  highlighted, muted otherwise), Great Vault world activity line (green when
  rewards are ready) + Open Great Vault (`132 px`, `打开宏伟宝库`) button, and a
  wrapped reminders block. Opening the page or refreshing rescans delve data
  instead of showing a stale cache. The in-delve HUD uses a compact 330×96 host
  panel centered at the top, stays hidden outside delves, and never places raw
  controls or secure actions in the addon.

- Quest log (`quest.log`, inside `quest` module with auto settings subtab):
  top row has a 260 px section bar (title only) and the compact table toolbar
  (search quest title/ID/character name/realm; Filters popover with `仅可交付任务`/
  ready-only and `仅日常/周常/重复任务`/repeatable-only toggles; Refresh;
  Columns). The data table lists roster characters with recorded quest log
  snapshots as group rows (`Character · Realm（共 n 项）`), with quest rows
  under each group and fixed-width columns: 380 px required `任务 / Quest`
  (title), 64 px right-aligned level, 150 px `类型 / Type` (localized frequency
  or classification), 96 px `可交付 / Ready` (`可交付` good or `·`), and 132 px
  `更新时间 / Updated` snapshot timestamp. Header sorting sorts quest rows by
  title/level/type/ready/updated; footer shows `共 n 项` quest count and count
  of ready quests with tooltips (level/type/updated blank); group rows show
  `（共 n 项）` and ready-quest count aggregates. Row tooltips show character,
  quest ID, level, type, status, campaign ID and updated time; group tooltips
  show snapshot count/time. Column config hides optional columns while the
  quest column stays required; no pager or bottom hint.
- Info readout (`infobar.performance`, MiniMeter-inspired, independent info bar module): a compact host
  label group anchored above the bottom-right bags/toolbar (prefers `BagsBar`,
  then `MicroMenuContainer`, raised `MicroMenu` fallback and `UIParent`
  fallback at `y = 84` so it is never covered by bag slots), never raw font
  strings; the FontString lives inside a transparent mouse-enabled drag frame
  (`UI:EnablePanelDrag`) with the `Shift-drag to move / 按住 Shift 拖动移动`
  option default **on** (hold Shift to drag; uncheck to disable dragging
  completely) and persisted `infoBarX/infoBarY` settings values. All floating
  panels — Info Bar, Stats Panel, Fishing HUD and Leveling HUD — share this
  default-on Shift-drag behavior: holding Shift drags, unchecking blocks drag
  even with Shift held. FPS / world latency / average
  durability with semantic threshold colors (good/warn/bad), individually
  toggleable, hidden completely when all metrics are off, refreshed by a
  feature ticker (not per-frame work). Intrusive HUDs should stay off by default
  unless an explicit preset or migration opts the user in.
- World map pins and config menu (`dungeon.worldMap` + shared `mapPins` service):
  dungeon/raid/delve entrance markers flow through the shared pin registry; a
  host-drawn top-right option button on `WorldMapFrame` opens a checkbox menu
  backed by the same `dungeon.mapPins.*` settings and refreshes sources live.
  Pin artwork never becomes raw child frames on Blizzard map frames. Dungeon is the
  single authoritative world-map pin source (MapNotes world-map pins were removed;
  MapNotes keeps search and optional minimap sync); dependent pin toggles dim with
  their parent feature and option dependencies follow the same renderer chain.
  The shared provider never calls protected pin methods or acquires native pins
  during combat lockdown; it marks a pending refresh and resumes on
  `PLAYER_REGEN_ENABLED`. `WorldMapFrame` route overlay resolution keeps the
  active navigation plan on top of the explicit route-view line and the
  automatic current-floor dungeon route.
- Item icon overlays (`itemoverlay` module, bags group): `itemoverlay.itemLevel` and
  `itemoverlay.collection` share one set of scope toggles (bags/bank/merchant/
  auction/mail/other/flyout) while keeping per-badge position, fontSize and
  hideKnown options; `itemoverlay.utility` has its own merchant/auction-house
  scope toggles and dims owned appearance/collectible duplicates via one shared
  overlay debounce controller. `collection.lootPreview` owns the
  default-hidden Ctrl+click try-on preview for Dungeon loot rows and detail
  headers (toggling on a second Ctrl+click, cleared when the page or owner hides).
- Profession pages (`profession` category): `professions` is the overview module
  with the single view `professions.overview` — a 3-column grid of 14 compact
  226×78 cards (icon, name, character/recipe counts or selected-character skill)
  beside a left expansion card rail (`Midnight / The War Within / Dragonflight`,
  artwork + tier ordinal + count tooltip) and a shared right-header character
  dropdown. Clicking a craft card opens that top-level profession module
  directly; clicking fishing/cooking/archaeology opens that companion page. The
  11 craft professions are independent top-level modules (`blacksmithing`,
  `engineering`, `alchemy`, `enchanting`, `herbalism`, `mining`,
  `leatherworking`, `tailoring`, `jewelcrafting`, `inscription`, `skinning`;
  each single view `professions.<profId>`) alongside the three companion tabs;
  `/wbm <profId>` and short aliases open them directly, and MapNotes profession
  pins route to the matching module id. Every profession module uses a 220 px
  left expansion rail and a 704 px right column headed by the profession icon,
  `角色总览 / Character Overview`, live scope/stat text and the shared character
  dropdown. Two stacked lists follow: `熟练度角色 / Skill by Character` and
  `配方角色 / Recipes by Character`. Skill rows show class icon/name, an
  inline fixed-width skill progress component (`[mint bar] n/m`) vertically
  centered at the row's right edge, and conditionally concentration
  (`专注值 820/1000`, crafting professions only), profession tool and accessory
  names when present; recipe rows aggregate per-character recipe progress with
  the same inline component (`[bar] learned/total`) and show the same
  conditionally available role-level fields. Skill progress uses the global
  `UI:CreateInlineProgress(parent, opts)` base component composed from the
  shared mint pill style (`variant = "skill"`: dark rounded track
  `skillProgressTrack` / border `skillProgressTrackBorder`, mint vertical
  micro-gradient `skillProgressFillBottom → skillProgressFillTop`, full pill
  radius up to 4 px): fixed 120 px track + 8 px gap + 54 px right-aligned value
  label showing `n/m` after the bar, 22 px height matching common buttons,
  vertically centered in its row, mouse-enabled with a hover explanation
  tooltip (current value included). It is placed inline — skill rows at the
  right edge, overview cards (character filter only) replacing the duplicate
  count label, the level-3 detail skill card on the right of the `Skill` row
  and companion Fishing/Cooking/Archaeology skill rows — never as a full-width
  bar stretched beneath a whole row. Clicking any character row opens the
  level-3 detail page for that
  character and profession: Back button, character card, inline mint skill
  progress, concentration card (crafting only), profession tools/accessories
  slot lines, and a right-side recipe list for crafting professions or
  gathering records list for gathering professions. Intro/density/glass rules:
  default off for intrusive UI features; only passive tracking stays on for
  fresh installs.
- Macro tabs (`macros.general` / `macros.common`): two task-oriented page tabs
  in a left:right 1:2 split (312 px list pane + 12 px gap + 624 px editor).
  Both left headers are simplified to title + count (`通用宏（N）` /
  `常用宏（N）`) plus one inline control: a search box on General, a class
  filter dropdown on Common (no Filter popover, refresh button or only-mine
  checkbox). Macro rows are 288×44 cards on a 52 px pitch showing only the
  resolved 26 px macro icon and name; common templates are imported through an
  explicit Import action that is disabled until a template is selected and
  confirms overwriting an existing same-name macro. The right editor adds
  `快速命令 / Quick Commands` with `对象 / Targets`, `条件 / Conditions` and
  `命令 / Commands` category tabs and a 3×4 grid of 196×22 px snippet buttons
  (target selectors such as `[@focus]`, condition blocks and macro command
  lines). Clicking a snippet inserts it at the cursor when focused or appends
  it with spacing/newline rules, aiding macro code editing; rows/buttons use
  host `UI:CreateIcon`/`UI:CreateList`/`UI:CreateButton` components only.
- Global settings search (`Registry:Search`): indexes module pages, visible view
  titles/keywords (deep-linking to that view) and visible settings controls;
  hidden controls and hidden legacy modules are excluded. A page result opens
  the module's default view; only setting results jump into the settings subtab.

## Text and localization

- Every user-facing string must be localized (`ns.T(en, zh)` in the host,
  `Localization.lua` tables in companions). English and Chinese strings should
  be clear and concise; use approved page titles and terminology from
  `docs/v2/TERMINOLOGY.md`.
- Descriptions explain what a setting does in one short sentence; avoid
  technical jargon/API names in player-facing text.
- Search keywords (`keywords`) include both English and Chinese terms so
  `/wbm search` works in either language.
- Action buttons that open a native window or another page use the `打开**` /
  `Open ...` pattern (`打开地图`, `打开藏品`, `打开副本`, `打开传送`,
  `打开<专业名>` such as `打开工程学` / `打开钓鱼`, `打开宏伟宝库`, `打开日志`);
  do not use bare target nouns such as `世界地图`, `官方藏品` or `收藏图鉴` as
  action-button labels.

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
  `progressFill`/`progressTrack`, `skillProgressFill`/`skillProgressTrack`/
  `skillProgressTrackBorder`, visible form track/thumb tokens
  (`sliderTrack`/`sliderFill`/`sliderThumb`/`sliderThumbHover`,
  `scrollTrack`/`scrollThumb`/`scrollThumbHover`), flat
  `border`/`borderStrong`/`borderFocus`/`windowEdge` tokens, and row/surface
  state colors. Only compact control tokens have paired `*Top`/`*Bottom`
  micro-gradient values (`accent*`, `danger*`, `sliderTrack*`, `sliderFill*`,
  `progressFill*`, `skillProgressFill*`). `UI.Style.radii` owns restrained corner radii,
  `UI.Style.effects` owns the 1 px highlight/inset-shadow line alpha tokens, and
  `UI.Style.surfaceAssets` lists the rounded 9-slice mask assets.
  `UI.Style.tileStates` defines tile border/icon-alpha states; `UI.Style.motion`
  holds `fast` and `progress` timings. Window content geometry lives in shared
  `spacing` tokens (`windowContentLeft/Right/Top/Bottom`, `windowBackdropInset`)
  and `sizes` (`scrollBarWidth=4`, `scrollBarMinThumb=24`); never put geometry in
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
  - **Item icon quality borders (mandatory, no exceptions)**: every item icon
    (dungeon loot rows/detail/preview, collection cards/rows, bags/bank/vendor/
    ledger/merchant item buttons, any future item surface) must show a quality-
    colored border from `UI.Data.QualityColor(quality)` — `0` poor gray, `1`
    common white, `2` uncommon green, `3` rare blue, `4` epic purple, `5`
    legendary orange, `6` artifact gold, `7` heirloom cyan; unknown/missing
    quality falls back to common white. Raw item icons must use
    `UI:CreateItemIcon(parent, opts)` (always applies a border) or
    `UI:CreateIcon` followed by `icon:SetItemQuality(quality)` /
    `UI:ApplyItemQualityBorder(frame, quality)`; never render an item with a
    bare uncolored `UI:CreateIcon`. Reapply `SetItemQuality` on every recycled-
    row bind. `CreateItemButton`, `CreateToyButton`, `CreateTransmogButton` and
    `CreateCollectionCard` already use the same quality tokens on their border
    surfaces. Non-item icons (class, race, profession, expansion, map, delve,
    macro, currency, category, settings markers) keep neutral borders.
- **Window & tabs**: the main window persists its position in
  `WarbandMateDB.settings.windowPosition` (clamped to `UIParent`, saved with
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
  no longer cramped. Page headers use `pageHeaderTitleOffset=4`,
  `pageHeaderDescriptionOffset=28` and `pageHeaderToolbarOffset=4` inside the
  same `pageHeaderHeight=50` / `subtabOffset=50` / `subtabContentOffset=90`
  block so title, description and header actions align with balanced margins. Checkboxes default to 20 px with
  a restrained 2 px inset body, 2 px accent fill, checkmark and 6 px label gap;
  inputs/search boxes use aligned 8 px text insets and flat inset surfaces.
  Sliders expose a 20 px left-arrow button, a 4 px gradient track/fill with
  10×16 thumb (hover-brightened), a 20 px right-arrow button (5×8 arrow textures
  with press travel), and a tightened 30 px borderless numeric readout with no
  unit (`sliderGap=4`); inputs/dropdowns use 2 px flat inset surfaces with a
  1 px top inset shadow line and a flat 1 px gold focus border (no glow). Slim
  scrollbars are 4 px wide with 2 px rounded flat track/thumb, a 24 px minimum
  thumb, subtle hover/drag colors, and are anchored to the scroll frame's own
  vertical bounds so they follow re-anchored lists/pages. Dropdowns show an
  explicit value label inset 10 px plus a legible 10×7 px triangle texture arrow
  (down/up flip, muted → text → accent) with a 3 px gap before the arrow; menus
  use 3 px corners, 4 px inner padding, 28 px rows and a flat strong border
  without shadow/glow. Buttons use 10 px label padding, cards/rows use 4 px
  radii, compact controls/panels/tiles/badges/tooltips keep restrained 2-3 px
  radii, flat 1 px borders and 1 px highlight/inset-shadow lines. The About
  diagnostics page uses neutral log wording (no error-only labels; stats row
  `日志数量 / Log Entries`, recent block `最近日志 / Recent Log`, viewer title
  `WarbandMate 日志 / WarbandMate Log`) with four-character Chinese action
  buttons `打开日志 / 复制信息 / 清除日志` (all 140 px wide) and the recent log
  block wrapped in an inset card instead of raw colored text.
- **Profiles integration**: profile operations emit observable hooks via
  `ns.ProfileHooks` (`saved`, `applied`, `copied`, `deleted`, `backupCreated`,
  `backupRestored`, `backupDeleted`, `imported`, `reset`); automatic backup
  follows the existing `autoBackup` setting (including before imports); export
  text uses `WARBANDMATE_PROFILES_V2` with a checksum while import still accepts
  V1 text.
- **Business data table (`UI:CreateDataTable`, `UI/DataTable.lua`)**: reusable
  warband table shell used by Summary (account/activity), Grids (equipment,
  currencies, professions, mythic plus, reputations, quests), Achievements,
  Agenda reminders, Quest log and other business lists. It owns a rounded
  outer border (`border` dim overlay), a pinned 26 px header (same height as the
  26 px summary footer row), 1 px header/footer divider lines, a virtualized
  28 px-row body (`UI:CreateList`), and a compact right-aligned toolbar at
  `y = 0` while the table starts at `y = -32`. Column names default to light
  yellow (`value` color), independent of per-column data colors. Column widths
  resolve `width` then clamp by `minWidth`/`maxWidth`; columns without `align`
  use the table-level default `align`. Table width defaults to 100% of the
  content area (`width=948`); when the sum of visible column widths exceeds the
  100% viewport, a 6 px draggable horizontal scrollbar appears above the footer
  and header/body/footer scroll horizontally together, otherwise it stays
  hidden. Table content uses a narrower left inset (4 px leading icon/toggle,
  24 px text/header indent); the global slim scrollbar is 4 px wide with dimmer
  track/thumb colors (`scrollBarWidth=4`, darkened `scrollTrack`/`scrollThumb`).
  Table title bars show only the title (no stat/description text on the right).
  Every table toolbar is ordered left-to-right: 190 px search input component,
  76 px `筛选`/Filters button, 70 px `刷新`/Refresh button, 82 px `列配置`/Columns
  button (6 px gaps), so search and filters stay compact instead of occupying a
  full row. The Filters and Columns buttons show a small 6×5 px muted
  `sort_down.tga` triangle indicator at the right edge of the label so they read
  as dropdown triggers. Filter and column buttons open scrollable checkbox popovers on
  `UIParent` (`FULLSCREEN_DIALOG` above a fullscreen close blocker) with grouped
  filter titles and per-column show/hide toggles; multi-select filter groups no
  longer contain an `全部`/All option — instead each group header has a
  right-aligned checkbox after the title that toggles everything in the group
  (`全选`/Select all when partially/none selected, `取消全选`/Clear all when all
  options are selected), while child options are independent checkboxes.
  Single-choice and toggle filter groups keep their option controls without an
  extra All row. Required columns
  (character/name) cannot be hidden, optional columns keep visibility state in
  the table's shared `hiddenColumns` table, and hidden columns are removed from
  header, body and footer layout. Column config lists the current columns and
  updates automatically as views/columns change. Header cells are buttons with
  stacked 7×5 px `sort_up.tga`/`sort_down.tga` arrows for text columns (active
  direction accent, other muted) or a single accent direction arrow on active
  icon-only columns; header and icon tooltips are attached to the buttons.
  Footer aggregation auto-recommends a calculation from column attributes
  (`dataType`/`aggregate`: text → count, money/duration/number/count → sum,
  average/item level/percent → avg, max/min explicitly; `none`/false disables,
  function supports custom), computes over `footerRows` only (not group or
  subtotal rows), and renders only the formatted value in the footer cell with a
  mouse-enabled structured tooltip describing calculation, subject, result,
  samples and optional explanation. Row-count aggregates (no `aggregateValue`)
  use the `共 %d 项` / `%d items` structure (e.g. `共 14 项`); other aggregates render
  formatted numeric values only. DataTable also supports group header rows
  (`groupHeader` with label/rows/count/showCount/rightText/toggle); group rows
  with member rows append `（共 n 项）`/` (n items)` to the group label and render
  footer-style aggregates for aggregated columns in their own column positions
  (cells exposed at `row._dtGroup.cells[column.key]`; non-aggregated columns stay
  blank; toggle/label uses the space up to the first aggregate column). It also
  supports `getRowKind` (data/group/subtotal), `getCell` specs
  (text/color/kind/icon/quality/iconType/prefix layout), icon-only cells
  centered from the row `LEFT` edge so icons stay aligned under headers, preview/format
  callbacks, row tooltips, click/double-click callbacks, right-click
  `onRowContextMenu` hook, explicit `Refresh`/`Update`/`SetData`/`SetColumns`/
  `SetColumnVisible` methods and `cellTooltip` on item icons. Row cells are bare
  row-level FontStrings with cached visibility/text/geometry/style/color/icon
  state (text, icon and group row bindings share the same pooled rows without
  redundant Show/Hide/SetPoint calls); dense currency/reputation/achievement
  matrix grids set `overscan = 0` to bound first-bind cell creation cost.
- **Warband Summary (`summary.account`)**: top row has a 260 px section bar
  (profile title only) and the shared compact table toolbar on the right. The
  profile switcher and character filters (faction, class, race, favorites) live
  in the grouped filter popover; search matches character name/realm/class/race/
  guild. The data table lists realm group headers with a bordered `-`/`+`
  collapse toggle, group label followed by `（共 n 项）`, and footer-style
  aggregates in their column positions (gold sum, played sum, positive-only item
  level average, rest XP sum in the experience profile; non-aggregated columns
  stay blank), plus collapsible character rows; in-table realm `总计` rows are
  removed because the fixed footer is the total. The fixed footer summarizes all
  filtered characters (count in `共 n 项` structure, gold sum, played sum,
  average item level over positive values, rest XP sum in the experience
  profile) with hover tooltips; level/rest/zone/guild/last-seen columns stay
  blank. Header sort buttons sort each
  profile column (name default ascending; clicking selects ascending, clicking
  active toggles descending). Clicking a character row opens `characters`;
  missing fields show `·`.
- **Warband Activity Overview (`summary.activity`)**: second Summary view built
  on the shared data table, listing roster characters grouped by realm with
  collapsible `-`/`+` realm group headers showing inline footer-style subtotal
  aggregates, with columns: 132 px
  character (required), 44 px level, 68 px `邮件 / Mail` count, 112 px
  `邮件金币 / Mail Gold` attached money, 112 px `邮件到期 / Mail Expiry`
  earliest expiry, 68 px `拍卖 / Auctions` active count, 118 px
  `拍卖总额 / Auction Value` total buyout, 112 px `拍卖到期 / Auction Expiry`
  earliest expiry and 132 px `更新时间 / Updated` latest snapshot time. Data
  comes from the Inventory items service mailbox/auction metadata snapshots
  (`activity.mail` / `activity.auctions`): scanned-but-empty shows `0`, never
  scanned shows `·`, expired timestamps show `已过期 / Expired` in warn color;
  all headers sort; footer aggregates count (`共 n 项`), mail/auction counts,
  mail gold and auction buyout with tooltips (expiry/updated columns stay
  blank). Compact toolbar search matches character name/realm/class, and the
  filter popover has `仅显示有活动记录的角色` / Only characters with activity data
  toggle. Row tooltips list mail summary (count, unread/returned, money, COD,
  earliest expiry) plus up to 4 message lines (sender — subject with money/COD/
  attachments/expiry) and auction summary (active count, buyout, earliest
  expiry) plus up to 4 `item ×qty (bid · buyout · expiry)` lines; clicking a
  row opens `characters`. Right-clicking a row opens a confirmation dialog to
  clear that character's activity cache (`ClearActivity(key)`).
- **Missing-data placeholder**: unavailable or empty values in warband roster
  data (Summary fields, item-level averages, equipment slots, currency cells
  with missing snapshot/entry, profession cells with no recorded skill, Mythic+
  cells with missing/expired weekly data, reputation cells for characters
  without a recorded faction) render as `·` (middle dot), never
  `--`. Empty equipment slots, missing item levels, missing currency/profession
  /Mythic+/reputation data and missing snapshot fields all use `·` consistently; recorded
  zero currency amounts still render `0`.
- **Warband Grids (`grids.equipment`)**: top row has a 260 px section bar
  (title only) and the compact toolbar
  (search character, Filters popover for realm/faction/class/race/favorites,
  Refresh, Columns). Character rows are grouped by realm with collapsible
  `-`/`+` realm group headers showing inline footer-style slot subtotals. The
  data table columns are 128 px character (required,
  class icon + class-colored name), 46 px level, 70 px item level and 19 × 36 px
  equipment slot columns (total 928 px, optional slots hideable via Columns).
  Character/level/item-level headers are sortable with stacked arrows; level
  and item-level footers stay blank (level aggregate disabled), item-level
  footer shows only the positive-only average value, character footer shows the
  `共 n 项` count structure, and each slot footer shows the count of filtered
  characters with an item equipped in that slot (tooltip explains). Virtualized character rows
  show 22 px `UI:CreateItemIcon` quality-bordered icons or `·`; hovering an
  equipped icon opens the native item tooltip; clicking a row opens
  `characters`; no bottom description hint.
- **Warband Grids — Currencies (`grids.currencies`)**: top row has a 260 px
  section bar (title only) and the compact toolbar (search currency name/ID, Filters popover
  with multi-select Character/Account scope, `仅可战团转移`/transferable-only toggle,
  Refresh, Columns). Rows are roster characters grouped by realm: collapsible
  `-`/`+` realm group
  header rows labelled `Realm（共 n 项）` with footer-style per-column aggregates
  (per-character sums, account-wide max), class-icon/class-colored character rows
  with a 46 px level column; there are no bottom subtotal rows. Columns after
  the 128 px character
  column are unpaged currency columns with `minWidth=56`/`maxWidth=72` (enough
  for 5–7 digits; base width adapts within that range and many currencies
  trigger the table horizontal scrollbar), centered currency icon headers
  (hover tooltip shows name, ID, warband total, tracked count, account-wide and
  transferable tags plus click-to-sort); all columns are sortable (character,
  level, and every currency column; active icon columns show a small accent
  direction arrow). Character cells show recorded amounts (positive/zero `0`);
  missing snapshot/entry shows `·`; realm group aggregates follow the footer
  logic (sums for per-character currencies, max for account-wide). The fixed footer shows the
  `共 n 项` character count, per-character currency sums and account-wide currency
  max values with hover tooltips (no in-table grand total row); no pager
  controls and no bottom description hint. Row tooltips explain realm headers,
  aggregated group cells and characters; clicking a character row opens `characters`.
- **Warband Grids — Professions (`grids.professions`)**: top row has a 260 px
  section bar (title only) and the compact toolbar (search character or
  profession, Filters popover with expansion selector Midnight/The War Within/
  Dragonflight and `仅已学专业`/only-known toggle, Refresh, Columns). Rows are
  roster characters grouped by realm like currencies: collapsible `-`/`+`
  realm group headers
  labelled `Realm（共 n 项）` whose profession cells show coverage counts using
  the footer aggregate logic, class-icon/class-colored character rows with a
  46 px level column; there are no bottom subtotal rows. Columns after the 128 px character column are
  unpaged icon-only columns for all 14 professions with
  `minWidth=52`/`maxWidth=64` (enough for skill numbers, icons 18 px, icons
  hidden text labels), centered profession icon headers with hover tooltips
  showing name, selected expansion, tracked character count and click-to-sort;
  all columns sort (character, level, every profession; numeric skill sort with
  missing treated as 0, ties by name). Character cells show the current skill
  value for the selected expansion (`·` when no entry, maxed skills `good`);
  search matching any profession narrows profession columns, otherwise it
  filters characters by name/realm/class. Fixed footer shows `共 n 项` character
  count and per-profession coverage counts (characters with skill > 0) with
  hover tooltips; row tooltips list character level/class and learned
  `skill/max` values. Clicking a character row opens `characters`; no pager
  controls and no bottom hint.
- **Warband Grids — Mythic+ (`grids.mythicplus`)**: top row has a 260 px
  section bar (title only) and the compact toolbar (search character/realm/
  class or dungeon name/ID, Filters popover with `仅宝库可领取`/unlocked
  rewards only toggle, Refresh, Columns). Rows are roster characters grouped
  by realm: collapsible `-`/`+` realm group headers labelled `Realm（共 n 项）`
  with footer-style column aggregates, class-icon/class-colored character rows with level; there
  are no bottom subtotal rows. Columns are 128 px character (required),
  46 px level, 156 px `钥石 / Keystone` (`+10 Ara-Kara`), 110 px `宝库 / Vault`
  (`1/3 ★` when rewards available, otherwise `1/3`), and unpaged icon-only
  dungeon columns (`minWidth=52`/`maxWidth=64`, 18 px map icons from the
  season map table or snapshot; text labels hidden, map header tooltips show
  map name, ID, time limit and click-to-sort). Keystone and vault cells show
  `·` when missing; weekly best and vault data past `weeklyResetAt` show `·`
  while the keystone remains. All columns sort (character, level, keystone,
  vault unlocked slots, per-dungeon weekly best level); realm group cells follow
  the footer logic (max keystone/weekly best per column, count of characters
  with unlocked vault slots). The fixed
  footer shows the `共 n 项` character count, highest owned keystone level,
  count of characters with at least one unlocked vault slot, and highest
  weekly best per dungeon with hover tooltips. Row tooltips list level/class,
  keystone map/time limit, every weekly best as `Map +level (mm:ss)` and Great
  Vault slot progress; clicking a character row opens `characters`. No pager
  controls and no bottom hint.
- **Warband Grids – Reputations (`grids.reputations`)**: top row has a 260 px
  section bar (title only) and the compact toolbar (search faction name/ID,
  Filters popover with `仅账号共享阵营`/account-wide-only and `仅已关注阵营`/
  watched-only toggles, Refresh, Columns). Rows are warband reputation factions
  (union of shared account-wide entries and character-scope sparse snapshots,
  sorted by name, shared standing or character standing); columns are a 220 px
  required `阵营 / Faction` column, a 112 px `账号共享 / Shared` column for
  account-wide standing (required to be visible by default, footer counts
  tracked shared factions), plus one 96–132 px character column per roster
  character for character-scope standing (center-aligned reaction label, colored
  good/value/muted/warn for at-war, `·` when that character has no record or the
  faction is account-wide). Header sorting by faction name, shared column or
  any character column sorts rows by name or standing; footer per character
  column shows the count of tracked character-scope factions recorded for that
  character with tooltips. Row tooltips show shared tags (`账号共享`, `已关注`);
  account-wide rows show one `战团共享：反应（当前 / 下一阈值）… 由 X 更新` line,
  character-scope rows show per-character standing lines (`Name: Reaction
  (standing / next) [交战中 · 声望加成 · 已关注]`, missing as `·`); column config
  can hide optional columns while the faction column stays required. No group
  rows, pager or bottom hint.
- **Warband Grids — Quests (`grids.quests`)**: top row has a 260 px section bar
  (title only) and the compact toolbar (search character name/realm/class,
  Filters popover with `仅显示已记录任务日志的角色`/only characters with quest log
  data toggle, Refresh, Columns). Rows are roster characters grouped by realm
  (`Realm（共 n 项）` group headers with footer-style sums); columns are 160 px
  character (required), 46 px level and seven 72–112 px right-aligned metric
  columns: `任务总数 / Total`, `日常 / Daily`, `周常 / Weekly`, `大使 /
  Callings`, `战役 / Campaign`, `其他 / Other`, `可交付 / Ready`. Metric cells
  show recorded counts (`0` when the snapshot exists, `·` when the character has
  no quest log snapshot); category buckets are exclusive (Callings/Campaign by
  classification, then Weekly/Daily by frequency, remaining Other), Ready counts
  ready-to-turn-in quests. All columns sort; footer shows `共 n 项` character
  count plus sum of every metric with tooltips; row tooltips show level/class,
  category counts and snapshot time. Row click opens `characters`; column config
  can hide optional columns; no pager or bottom hint.
- **Inventory Search filters (`inventory.search`)**: keep the two-column
  468 + 24 + 456 list/detail layout. Below the existing search/action rows add
  compact filter rows (location, quality ≥, equipment slot, reset; min/max item
  level plus default-off Include recipes; expansion dropdown plus character/realm
  color toggles) using host `CreateDropdown`/`CreateInput`/`CreateCheckbox`/
  `CreateButton`. Filtered results remain virtualized and preserve the detail
  panel, transfer/sort actions and shopping-list button. A third filter row adds
  an expansion dropdown (`Any` plus expansions 0–12 labelled through
  `UI.Data.ExpansionName`), default-off `按角色着色 / Character colors` and
  `按服务器着色 / Realm colors` checkboxes; single-character results use the
  holder class color, single-realm results use a stable realm palette color,
  multi-character/multi-realm results fall back to quality color, and reset
  clears all filters including expansion/color toggles. Aggregated inventory
  rows carry `expansionID` from `UI.Data.ItemProfile`, the detail panel shows
  `资料片 / Expansion`, and `Inventory:Query` accepts `expansionID`. When Include
  recipes is checked and the search box is non-empty, learned recipes from
  `Professions:SearchRecipes` are appended as recipe rows (accent recipe name,
  profession in the location column, learned-character count in the count
  column, recipe/output icon) after matching items. Selecting a recipe row shows
  recipe ID, profession, output item name/ID, learned characters (up to six)
  and recorded reagents (up to five plus `+n`) in the right detail panel, and
  disables the shopping-list button. `/wbm search <text>` checks matching
  inventory items/learned recipes first and opens this view with the query
  prefilled (enabling Include recipes for recipe-only hits and hiding the
  page-search popup); when no item/recipe matches it falls back to the
  page/settings search popup. Tooltip inventory
  breakdown is an optional sub-option (`showBreakdown`) rendered as one
  muted-teal storage line under the total line.
- **Guild Banks view (`inventory.guild`)**: two-column 468 + 24 + 456 layout
  with the tracked multi-guild list on the left (name, item count, gold) and
  the selected guild detail on the right. The detail header shows item types,
  gold, tab count and last visit/snapshot time; a 160 px quality filter
  dropdown (`Any` / `Quality ≥ Uncommon/Rare/Epic/Legendary/Heirloom`) and a
  200 px guild-bank-tab dropdown (`全部页签 / All tabs` + each stored tab name
  or localized `页签 N / Tab N` fallback) filter the guild bank item list live,
  combining quality and tab filters, with an empty-state hint when no item
  matches, and the item list shows quality-colored item buttons, names and
  counts. Guild snapshots store per-tab metadata (`tabs`, `tabCount`) and
  per-item tab counts for service queries and the tab filter.
- **Profession recipe scanning & tooltip attribution**: opening a profession
  window scans the active variant's recipe list into compact per-character
  entries (`recipeID`, name, learned state, output item ID, optional icon and
  skill-up count), replacing only that character's entries in the current
  expansion bucket while preserving other characters. `Recipes by Character`
  and the crafting detail recipe list read the same snapshot. `tooltip.inventory`
  adds a default-off `showHearthstones` option that lists the recorded hearthstone
  binding count and up to four character binding locations when hovering item
  6948; `showRecipeStatus` (default off) adds a green learned/amber not-learned
  recipe status line for recipe-class items from scanned profession knowledge,
  and adds a default-off `showRecipes` option that appends up to three
  `配方：专业 · 配方 (已学角色)` / `Recipe: Profession · Recipe (Character)` lines
  for the hovered item (also when it has no inventory total), with up to three
  characters per line and realm suffix when needed. `showChars`, `showGuilds`,
  `showBankAlts` and `showHearthstones` share the `listLimit` select
  (`4`/`8`/`12` detail lines per section, default `4`). Guild bank lines can
  append up to three per-tab quantities through `showGuildTabs` (default off,
  dependent on `showGuilds`), e.g. `公会银行 Guild: 5 (Consumables 3, Materials
  2)`, with named tabs from the guild snapshot or a localized `Tab N / 页签 N`
  fallback and a localized `+N tabs / 另有 N 个页签` overflow marker. Crafting
  detail pages add
  a 280 px recipe name/ID search input and a `仅已学 / Known only` checkbox
  above the recipe list; rows show `已学/未学 · n 种材料` status, and a
  `配方材料 / Recipe Materials` card under the profession tools card shows the
  selected recipe's reagents (up to 5 lines plus `另有 n 种 / +n more`, tooltip
  lists all recorded reagents, missing data explains why). Clicking a recipe
  row selects it and refreshes the materials card.
- **Achievement Matrix (`achievements.matrix`)**: category × character table
  built on `UI:CreateDataTable` with the standard 948 px width, compact toolbar
  (190 px search for category name/ID, Filters popover with `仅显示已有进度的分类 /
  Only categories with progress`, Refresh to start a sharded snapshot scan, and
  Columns config), fixed footer (`共 n 项` category count + per-character sum of
  completed achievements with tooltips) and no pager or bottom hint. Category
  cells show the category name plus `（n 项成就）`; character cells show
  `completed/total` colored good (complete), accent (partial) or muted (zero),
  with `·` for characters without achievement snapshots. Row tooltips show total
  achievements/available points and per-character completed/points lines;
  character header tooltips show level/class, recorded points, account points
  and snapshot time. Row sorting supports category name and each character's
  completed count; character columns can be hidden via column config while the
  category column stays required.
- **Agenda Reminders (`agenda.reminders`)**: Explore top-level page using
  `UI:CreateDataTable` (`agendaReminderTable`, 948 px) with a 260 px section bar
  (`提醒列表 / Reminders`) and compact toolbar (190 px search for reminder
  title/type/character, Filters popover `仅显示需处理提醒 / Only actionable
  reminders`, Refresh, Columns). Columns: Type 104 (mail/auction/lockout/Great
  Vault/concentration/quest), Reminder 350 required (title; footer `共 n 项`
  reminder count), Character 150, Due 150 (localized date or `已就绪 / Ready`,
  `已过期 / Expired`), Status 100 (colored `已过期 / Expired` bad, `即将到期 /
  Soon` warn, `已就绪 / Ready` good, `即将到来 / Upcoming` muted). All columns
  sort; row tooltips list type, character, status, due time and remaining
  duration; row click opens the related module; optional columns can be hidden
  while Reminder stays required. No pager or bottom hint.
- **Agenda Calendar (`agenda.calendar`)**: second Agenda view; 260 px section
  bar with the month reminder count, month label plus `<` / `>` / `今天 /
  Today` buttons, a 660 px panel holding a Monday-first month grid of 42 fixed
  90×64 day buttons (weekday headers; out-of-month cells hidden; today accent,
  selected day value; reminder count colored bad/warn/good/accent; structured
  tooltip with up to six reminders), and a 264 px selected-day panel with date
  label, undated-reminder note and virtual `UI:CreateList`
  (`agendaCalendarList`, `overscan = 0`, 44 px rows) whose row click opens the
  related module.
- **Mail recipient suggestions (`auto.mailRecipients`, default off)**: the
  suggestion popup under `SendMailNameEditBox` uses host `UI:CreatePanel` +
  `UI:CreateButton` rows (no raw frames or Blizzard-frame custom fields), shows
  up to 8 current-realm roster name matches sorted prefix-first then
  alphabetically, highlights the selected row, completes via click or
  Up/Down + Tab/Enter, hides on exact match/focus loss/mail close/disable, and
  never blocks typing or writes to Blizzard edit-box scripts.
