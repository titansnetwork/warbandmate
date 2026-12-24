# WarbandMate v2 Standard UI Component Library

This catalog is the public contract of the host-owned **WarbandMate internal GUI
library** (`ns.UI`, shared with companions through `WarbandMateAPI:GetUI()`).
All UI is composed through this library: modules and companions own data and
callbacks; the library owns frames, visual style, layout helpers, focus/popup
coordination, reusable state tables and cleanup conventions.

Visual language: one unified, restrained native-adjacent dark style. Small
controls (buttons, top/sub tabs, checkboxes, inputs, dropdowns, scrollbars,
sliders, panels, cards, badges, tooltips) are self-drawn lightweight components
built on the host `UI:ApplySurface` layer stack: 2-4 px antialiased 9-slice
rounded masks, flat fills on all large/static surfaces (window panel, panels,
cards, inset areas, tiles, menus, tooltips, scrollbars, row states), flat 1 px
solid borders, and only a crisp 1 px top inner highlight or inset shadow line.
Vertical micro-gradients are reserved for compact controls/fills only
(buttons, checkbox fill, slider track/fill, progress fill, active tab). All
button variants share one official-WoW-like beveled main face; hover, pressed
(1 px content travel), selected and disabled are states of that same face,
with primary/destructive only tinting text. No gradient
borders, outer drop shadows or glow layers are rendered; hover/focus/selected
states use flat 1 px border and surface color shifts. Lists/settings rows remain
flat with hairline separators. The surface layer stack tints 9-slice white masks
with `UI.Style` tokens, so no component hard-codes colors or creates backdrop
shells manually. Native templates are allowed only for large window shells
(`PortraitFrameTemplate`, `BasicFrameTemplateWithInset`) and the outer frame's
bottom category tab strip (`PanelTabButtonTemplate` in `UI/Window.lua`),
never for small control details. `UI:CreateMinimapButton` provides the native
circular minimap button (24 px minimap background, 18 px default circularly
masked icon, 50 px tracking-border overlay). `SuiteSetup` positions it around
the minimap rim with `MINIMAP_EDGE_OFFSET = 0` (draggable, persisted
`settings.minimapAngle`, default 45° upper-right) so the button center sits
exactly on the minimap rim line and the disc overlaps inside/outside evenly,
and handles square minimaps and display/scale changes. The shared add-on icon
(`addons/WarbandMate/media/icon.tga`, 128×128 32-bit TGA with transparency) is a
flat warm-charcoal medallion: a 100 px solid gold circle (6.5 px rim) overlapping
an 84×84 px gold square block so only four small right-angle corners peek out,
with no divider line at the merge; the gold `WM` serif monogram is fitted to
78×36 px inside the 87 px dark interior. Circular contexts use dedicated
pre-composed assets so the **complete emblem** (circle plus four corner tabs)
stays visible inside the circle:
- `addons/WarbandMate/media/icon_portrait.tga` (128×128 32-bit TGA): the complete
  emblem scaled to 0.88 and centered at y=59.871 (native 58 px `CircleMask`
  inside the 62 px portrait texture is shifted 2 px upward), leaving about 3.7 px
  margin inside the portrait circle; `UI/Window.lua` samples it with full
  `0..1` texture coordinates.
- `addons/WarbandMate/media/icon_minimap.tga` (64×64 32-bit TGA): complete
  emblem with 27 px gold circle rim, 22 px warm-charcoal interior, 42.7 px
  square block whose corners reach radius 30.2 px, and bold 37×23 px `WM`;
  `SuiteSetup` uses it at `iconSize = 22` with `iconTexCoord = { 0, 1, 0, 1 }`
  so the whole badge including corner tabs stays inside the circular mask while
  remaining legible. Do not hard-code colors/fonts/
sizes or create raw `CreateFrame`/`CreateFontString` in module or companion code.
Rounded mask assets live under `addons/WarbandMate/media/ui_round_*.tga`.

- **Popups**: `UI:CreatePopupWindow` (confirm dialogs, copy/viewer, search)
  creates a top-level `FULLSCREEN_DIALOG` frame at frame level 100; confirmation
  dialogs also call `Raise()` after `Show()`. This keeps reset/reload
  confirmations above the `DIALOG`-strata main window instead of letting them
  drop behind it. Reset actions use `Settings:ResetModuleToDefaults` for a single
  page or `Settings:ResetAllToDefaults` from the main suite-settings page.

Every factory uses an options table: `UI:CreateX(parent, opts)` and returns a
native frame/handle with consistent methods. The library never embeds
user-visible strings (except neutral symbols such as `×`), localization belongs
to callers (`ns.T(en, zh)` / companion `ns.L`).

## Base widget and data helper index

The host exports these widget/helper families through `UI` (all backed by
`UI/Components.lua` and styled with `UI.Style` tokens):

- Layout/panel primitives: `CreatePanel`, `CreateLabel` (with `bare = true` for
  deferred low-level DataTable row labels), `CreateHeading`, `CreateDivider`,
  `CreateSectionBar`, `CreateSubTabBar`/`CreateSubTabButton`, `CreateTabs`/
  `CreateTabButton`, `CreateToolbar`, `CreateEmptyState`, `CreateCloseButton`.
- Inputs/controls: `CreateButton`, `CreateIconButton`, `CreateCheckbox`,
  `CreateInput`, `CreateSearchBox`, `CreateTextArea`, `CreateSlider`,
  `CreateDropdown`, `CreateSettingRow`, `CreateSettingDivider`.
- Lists/tables/grids: `CreateScrollFrame`, `CreateList`, `CreateTable`,
  `CreateDataTable`, `CreateIconGrid`/`CreateIconTile`, `CreateCardGrid`,
  `CreateMatrixGrid` (legacy), `CreateGroupedActionGrid`, `CreateColorCell`.
- Dialogs/overlays: `ShowConfirmDialog`, `ShowViewerWindow`, `ShowCopyDialog`,
  `CreateWorldMarker`, `CreateMoveHandle`/`ReleaseMoveHandle`.
- Media/display: `CreateIcon`, `CreateItemIcon`, `CreateItemButton`,
  `CreateCircleBadge`, `CreateArtworkCard`, `CreateDressUpModel`,
  `CreateSectionHeader`, `CreateProgressStat`, `CreateSubHeader`.
- Business/data helpers: `UI/Business.lua` (`CreateCharacterRow`,
  `CreateCollectionRow`, `CreateItemRow`, `CreateSpellRow`, `CreateToyRow`,
  `CreateMountRow`, `CreatePetRow`, `CreateTransmogRow`, `CreateMoneyFrame`,
  `CreateProfessionRow`, `CreateRecipeRow`, `CreateLevelingBar`,
  `CreateGearPreviewPanel`) and `UI/Data.lua` (`ItemProfile`, `Item`, `Spell`,
  `Toy`, `Mount`, `Pet`, `Transmog`, `ExpansionName`, `ClassInfo`,
  `QualityColor`, `Recipe`, `Currency`, `FormatMoney`, `FormatNumber`,
  `FormatDuration`, `FormatPercent`, `FormatDateTime`, `FormatRelativeTime`).
- Overlay controllers: `UI.ItemLevel`, `UI.CollectionStatus`, `UI.ItemUtility`,
  `UI.ItemUtilityOverlay`, `UI.VisualState` and `UI.RecipeOverlay` (merchant/AH/
  Black Market recipe border coloring).

## Tokens (`UI.Style`)

- `Style.colors`: `text`, `label`, `value`, `muted`, `section`, `header`,
  `good`, `warn`, `bad`, `accent`, `accentText`, `windowSurface`,
  `windowEdge`, `windowEdgeHighlight`, `tabIdleTop/Bottom`,
  `tabHoverTop/Bottom`, `tabActiveTop/Bottom`, `tabHover`, `tabText`,
  `progressFill`, `progressTrack`, `levelingFillStart/End`, `levelingSheen`,
  `levelingCompleted`, `levelingCompletedStart/End`, `levelingPending`,
  `levelingRested`, `levelingRestedStart/End`, `sliderTrack`,
  `sliderFill`, `sliderThumb`, `sliderThumbHover`, `scrollTrack`, `scrollThumb`,
  `scrollThumbHover`, `surface`, `surfacePanel`, `surfaceInset`, `surfaceHover`,
  `surfaceSelected`, `surfaceDanger`, `surfaceDangerPressed`, `tile`,
  `tileHover`, `border`, `borderStrong`, `borderFocus`, `rowEven`, `rowOdd`,
  `rowHover`, `rowSelected`, plus micro-gradient pairs reserved for compact
  controls (`button*` main face and interaction states, `progressFillTop/Bottom`, `sliderTrackTop/Bottom`,
  `sliderFillTop/Bottom`, `accentTop/Bottom`, `accentHoverTop/Bottom`,
  `accentPressedTop/Bottom`, `dangerTop/Bottom`). Large surfaces are flat;
  borders are always flat single colors. `Style.colors.lockoutRule` holds the
  official lockout cadence hues (`none`, `daily`, `weekly`, `once`) used by
  `UI:CreateDifficultyButton` to derive same-hue base/border/fill colors.
- `Style.fonts`: `pageTitle`, `sectionTitle`, `columnHeader`, `label`, `body`,
  `bodyStrong`, `value`, `secondary`, `emptyState`, `edit`, `button`, `tab`,
  `levelingTitle`, `levelingText`.
- `Style.textFlags`: outline flags for host-owned outlined text
  (`levelingTitle = "THICKOUTLINE"`, `levelingText = "OUTLINE"`).
- `Style.radii`: `xs=2`, `sm=2`, `md=2`, `lg=3`, `xl=4`, `control=2`,
  `inset=2`, `card=4`, `tab=3`, `panel=3` (bordered data rows/cards use the
  4 px card mask; compact controls/insets stay 2 px; tabs/panels 3 px).
- `Style.effects`: `highlight` and `insetShadow` (1 px top highlight / inset
  shadow line alpha; legacy shadow/glow entries are zeroed and not rendered).
- `Style.surfaceAssets`: 9-slice mask/border paths (`rounded` 2/3/4 px,
- `Style.icons` / `Style.iconPolicy`: unified icon/texture registry with official Atlas first and minimal registered custom TGA art; query through `UI:GetStyleIcon(name)` (validated/fallback copy) or `UI:GetStyleTexture(name)` (texture path). See `docs/v2/ICON_STYLE.md`.
  `topRounded`, `roundedBorder`, `topBorder` for attached tabs matching the
  content panel's 1 px edge).
- `Style.sizes`: compact controls stay native-adjacent (`buttonHeight=22`,
  `inputHeight=22`, `sliderHeight=24`, `sliderButtonSize=20`, `sliderGap=4`,
  `sliderValueWidth=30`, `sliderArrowWidth=5`, `sliderArrowHeight=8`), while
  bordered data rows use roomier tokens (`rowHeightSingle=32`,
  `rowPitchSingle=36`, `rowHeightDouble=42`, `rowPitchDouble=46`) and
  dropdown menus use `dropdownArrowWidth=10`, `dropdownArrowHeight=7`,
  `dropdownRowHeight=28`. Settings rows use `settingHeaderHeight=30`,
  `settingRowHeight=30`, `settingRowCompact=28`, `settingRowSlider=34`;
  card/tile/progress/leveling defaults are `cardWidth=288`, `cardHeight=48`,
  `tile=40`, `progressPillHeight=18`, `levelingBarWidth=450`,
  `levelingBarHeight=12`, `levelingHeight=64`.
- `Style.spacing`: `contentWidth=948`, `windowTabTop=54`, `windowTabOverlap=1`,
  `windowPanelLeft=16`, `windowPanelRight=16`, `windowPanelTop=86`,
  `windowPanelBottom=16`, `windowContentPaddingX=20`,
  `windowContentPaddingTop=20`, `windowContentPaddingBottom=20`,
  `pageHeaderHeight=50`, `subtabOffset=50`,
  `subtabContentOffset=90`, `midGutter=24`, `scrollBarGutter=20`, `tileSize=40`,
  `tileGapX=25`, `tileGapY=20`, `sectionHeaderHeight=36`, `sectionHeroHeight=48`,
  `progressPillHeight=18`, `levelingBarTop=24`, `levelingTopTextOverlap=3`,
  `levelingBottomGap=8`, `levelingLeftInset=4`, `levelingRightInset=6`,
  `levelingBottomInset=6`, `levelingBottomRightInset=4`, `levelingStatGap=10`,
  `levelingLabelGap=5`, `levelingDefaultTop=24`, `scrollBarWidth=4`,
  `xs/sm/md/lg/xl/xxl`.

## Entity icons and Method-style cards

- WoW-style entity iconography is a restrained **icon + text** layer, never
  icon-only replacement for labels, filters, actions, numeric values or empty
  states. Keep one leading identity icon per 32 px row; place secondary entity
  icons in detail hero cards, headers or tooltips.
- `UI.Data` owns icon resolution: `ClassInfo/ClassIconTexture` (class icons),
  `RaceIcon` (validated `raceicon128-*` atlases with `Scourge→undead` etc.
  aliases), `FactionIcon` (`FactionIcon-Alliance/Horde`, fallback
  `PlusManz-*`), `SpecIcon` (`GetSpecializationInfoByID` icon),
  `ExpansionIcon` / `ExpansionArt` / `ExpansionLevel` (official
  `GetExpansionDisplayInfo`: `ExpansionIcon` uses `logo` fileID then `banner`
  atlas; wide `ExpansionArt` and Dungeon rail cards prefer the validated
  `banner` texture atlas, then `logo`, and never pass raw
  `highResBackgroundID` fileIDs to `SetTexture` because they can render as green
  missing-texture placeholders in the live client; keys `classic`/`tbc`/`wotlk`/`cata`/
  `mop`/`wod`/`legion`/`bfa`/`shadowlands`/`dragonflight`/`tww`/`midnight`
  and numeric 0..12) and `IsAtlasAvailable` / `NormalizeIcon`. Atlas specs are
  only rendered when `C_Texture.GetAtlasInfo` returns positive width/height;
  missing icons hide and leave the text intact (never show a question mark for
  a missing entity icon).
- `UI:CreateIcon(parent, opts)` is the host-owned non-interactive icon region
  (`SetIcon(spec)`, `GetIconSpec()`, `SetItemQuality(quality)` / alias
  `SetQuality`); `UI:SetIconTexture` applies atlas/texture
  specs; `UI:IconMarkup(spec, size)` emits `|A:atlas:size:size|a` or
  `|Ttexture:size:size:0:0|t` for compact inline labels (macro tags/class
  lists). Optional `mask` accepts a mask texture path (applied through a
  `MaskTexture` + `AddMaskTexture` with `SetMaskTexture` fallback) for
  corner-fade watermarks. `opts.crop = false` (or explicit `opts.iconOpts`)
  passes through to `UI:SetIconTexture` so full-bleed monochrome glyphs such as
  the 14 px inline setting markers (`ui_marker_panel.tga` /
  `ui_marker_reload.tga`) are not 8% cropped. Modules must not create raw
  textures for icons.
- **Item icon quality borders (mandatory)**: `UI:CreateItemIcon(parent, opts)`
  wraps `CreateIcon` and always applies a quality-colored rounded border
  overlay (`_wmQualityBorder`), defaulting to common white when no
  `quality`/`qualityColor` is supplied; callers rebind recycled rows with
  `icon:SetItemQuality(quality)` on every bind. `UI:ApplyItemQualityBorder(frame,
  quality, opts)` resolves colors through `UI.Data.QualityColor` (0 gray, 1
  white, 2 green, 3 blue, 4 purple, 5 orange, 6 artifact gold, 7 heirloom cyan;
  unknown -> white) and accepts `opts.color`/`opts.qualityColor`,
  `opts.radius` and `opts.alpha`. `CreateItemButton`, `CreateToyButton`,
  `CreateTransmogButton` and `CreateCollectionCard` apply the same quality
  tokens to their border surfaces. Never use a bare `UI:CreateIcon` for an item;
  non-item icons stay uncolored. See `UI_STANDARD.md` for the full rule.
- **Artwork backgrounds (non-icon imagery)**: wide/scene/banner art is never an
  icon. `UI:SetArtworkTexture(region, spec, opts)` applies textures/atlases as
  aspect-preserving cover backgrounds (`targetWidth/targetHeight`,
  `sourceAspect` or atlas metadata, optional `baseTexCoord`, `alignX/alignY`)
  with `SetTexCoord` cropping instead of stretching.
  `UI:ApplyTextureMask(ownerFrame, texture, path, opts)` attaches one plain mask
  texture (explicit `CLAMPTOBLACKADDITIVE` wrap and post-`SetTexture` reattach;
  no sliced masks or multi-mask combinations for artwork fills).
  `UI:ApplySurfaceBorderOverlay(frame, radius)` draws a
  border-ring overlay above flush artwork and `_wmBorderOverlay` is recolored
  with the frame state. `UI:CreateArtworkCard(parent, opts)` builds a rounded
  card (default 196×54) with flush, right-anchored, cover-cropped artwork
  (default 112×54 area, single pre-baked diagonal + rounded `ui_art_fade.tga`
  mask), a matching background-colored diagonal `ui_art_scrim.tga` overlay
  texture (recolored per card state) so the artwork fuses into the surface, a
  lowered artwork opacity (0.58 normal / 0.64 hover / 0.72 selected / dimmed),
  warm tint, border overlay, and a stable single-line header
  with `titleLabel` top-left primary name and `metaLabel` top-right secondary
  ordinal/code; it provides `SetArtwork(spec)`, `SetContent(title, meta)`,
  `GetArtworkSpec()`, `SetState(normal/hover/selected/dim)` and keeps header
  alignment stable when art is missing. `UI.Style.artwork` holds the shared mask
  asset paths (`fadeDiagonal`, `scrimDiagonal`, `fadeRight`/`fadeLeft`/`fadeEdges`,
  `watermarkFade`/`watermarkScrim`, `artFade`/`artScrim`,
  `catalogFade`/`catalogScrim`, round masks).
- `UI:CreateCardWatermark(parent, opts)` creates a caller-sized square card
  background watermark anchored flush top-right (`opts.size`; class and
  profession cards use 250% of the 20 px leading icon = 50 px), using one
  pre-baked `ui_watermark_fade.tga` mask (bottom-left
  transparent → top-right opaque with rounded corners baked in), a warm-tinted
  icon and a `ui_watermark_scrim.tga` surface-colored diagonal scrim texture
  overlay so the icon blends into the card background.
  `watermark:SetWatermarkAlpha(alpha)` adjusts icon opacity while keeping the
  scrim slightly stronger, exposing `maskTexture`, `scrim` and `texture` for
  inspection.
- `UI:CreateDropdown` items accept `icon` (texture path/fileID or icon spec),
  `atlas` or `iconAtlas`; the selected value and menu rows show a 16 px leading
  icon and shift the label inset, while text always remains visible. Use
  `dropdown:SetIcon(spec)` when setting an initial/cleared icon programmatically;
  `SetValue` without an explicit icon automatically syncs the icon from the
  matching item in `items` (or clears when no item matches).
- `UI:CreateBadge` accepts optional `icon`/`atlas` and `badge:SetIcon(spec)`.
- `UI:CreateSectionBar(parent, opts)` is the standard tertiary sub-region
  header bar: fixed `sectionBarHeight=24` frame (default 948 px width) anchored
  at `x/y` with left vertically-centered `title` and live `stat` labels
  (`SetTitle`, `SetStat(text, color)`) and right-aligned `AddControl(control,
  gap)` slots for search boxes, dropdowns and action buttons (`AddToolbarControl`
  anchors right-to-left on the bar center line). Callees pass optional
  `search`/dropdown/button controls without x/y offsets; content below starts at
  `y = -(barHeight + sectionBarGap)`. Sub-region bars omit inline descriptions
  (use hover tooltips) and keep title+stat left / search+filter right.
- `UI:AddPageHeader(parent, opts)` owns the page title/description toolbar block
  with spacing tokens `pageHeaderTitleOffset=4`,
  `pageHeaderDescriptionOffset=28`, `pageHeaderToolbarOffset=4` and
  `pageHeaderHeight=50`.
- `UI:CreateDifficultyButton(parent, opts)` is the compact single-line
  difficulty control shared by dungeon catalog rows and the detail/toolbar
  views (fixed default 80×22 matching `Style.sizes.buttonHeight`, unified size
  everywhere). Its face exposes only `nameLabel`; `ruleLabel`/`valueLabel`/`bar`
  are absent. Lockout cadence picks the hue from `Style.colors.lockoutRule`
  (`none` / `daily` / `weekly` / `once` for official `无/每日/每周/单次`),
  deriving a dark base, darker border and a same-hue vertical-gradient
  `progressFill` texture. `SetDifficultyData({ key, label, ruleKey, ruleText,
  collected, total, stateKind, selected, statusText, collectionText, tooltip,
  width })` computes `fillStage` 0..4 and `fillFraction` 0/0.25/0.5/0.75/1 from
  `collected/total` (threshold-only, never continuous), sizes the fill to the
  current stage, and exposes `GetDifficultyData()` including `ruleKey`,
  `fillStage` and `fillFraction`. Tooltips carry state, official lockout rule,
  total unique collection progress (no per-kind breakdown) and the click hint.
- `UI:CreateIconValueChip(parent, opts)` is a compact 44×28px flat inset chip
  with a 20px icon, right-aligned value and hover/dim states
  (`SetChipData({ icon, value, dim })`); use it for dense icon+count rows such
  as the overview specialization counts.
- `UI:CreateInlineProgress(parent, opts)` is the global inline progress base
  component: a transparent 22 px-tall (button-row height) frame holding a
  fixed-width progress track on the left (default 120 px) and a right-aligned
  value label after an 8 px gap (default 54 px, e.g. `75/100`), composed from
  `UI:CreateProgressBar` (`variant` defaults to `"skill"`, `barHeight` 8 for
  skill / 4 for pill, 4 px radius, mint `skillProgress*` tokens). Exposes
  `bar`, `track`, `fill`, `label`/`valueLabel`, `variant`, `rounded`,
  `SetValue(current, maximum[, displayText])`/`SetProgress` and
  `GetValueText()`. It enables mouse for a hover explanation tooltip (default
  localized `Skill Progress` title/description plus current value; `opts.tooltip`
  overrides it) and forwards `OnMouseUp` to its clickable parent so rows stay
  clickable through the bar. Use it inline in skill/recipe rows, overview cards,
  detail skill cards and companion profession panels instead of stretching a bar
  across the bottom of a whole row.
- `UI:CreateIconStatCard(parent, opts)` is the compact Method-inspired class
  card resolver retained for metric/entity cards; `SetCardData({ title, count,
  total, icon, color, fullName })` updates it and dims empty cards. Roster
  `overview` is the single `职业分布 / Class Distribution` page: a 4-column ×
  4-row grid of 228×92px class cards with white bold class name, 50 px
  diagonal-fade class watermark anchored flush to the top-right border (250% of
  the 20 px leading icon, `UI:CreateCardWatermark` using the pre-baked
  `media/ui_watermark_fade.tga` fade+rounded mask from bottom-left to top-right
  and a background-colored `ui_watermark_scrim.tga` blending scrim texture,
  opacity 0.24 active / 0.10 empty), right-aligned class count and a row of
  icon+count specialization chips (4 max; zero spec counts dim inside the chip
  without changing card state). Roster `matrix` is the `种族分布 / Race
  Distribution` page and keeps the race × class heatmap table: a floating
  header row (fixed above the scroll viewport, separated by a hairline) pairs
  14-16 px class icons with class names, race rows pair 16 px race + text
  labels, occupied cells use class-color fills (darker with higher counts),
  valid empty cells show a subtle tint + `·`, invalid combos are blank, and
  clicking a cell jumps to the roster filtered to that race/class combination.
- `UI:CreateGuideCard(parent, opts)` is the simple Method.gg guide-list card:
  flat rounded `CreateCard` surface with a leading 20-28 px icon, bold title,
  optional one-line muted meta/subtitle, optional arrow, selected/hover states,
  click handling and tooltip; when `meta`/`subtitle` are omitted the meta label
  is hidden and the title is vertically centered. `SetGuideData({ icon, title,
  meta, subtitle, selected, dim })` updates it in place. Use it for icon-card
  hubs/selectors such as the profession hub (single-column compact 216×34 px
  profession rail with 4 px gaps and no character-count meta line + skills /
  recipes / records workspace) and other compact navigation/guide entries.
- Macros (`WarbandMate_Macros`) uses two page tabs, both in a left:right 1:2
  split (312 px left pane + 12 px gap + 624 px right editor): `通用宏 / General
  Macros` (current account-wide game macros read from slots 1–120 via
  `GetMacroInfo`) and `常用宏 / Common Macros` (the common template catalog).
  Each left header is simplified to the title + count (`通用宏（N）` /
  `常用宏（N）`) plus one control: a name/body search box for General or a class
  filter dropdown for Common (no filter popover, refresh button or only-mine
  checkbox). Rows are compact 52 px-pitch cards (288×44 surface card with class
  state colors) displaying only the resolved macro icon (26 px) and the macro
  name; the old body/category description previews are removed. Each tab owns
  a right-side editor (name input, 596×146 body text area, metadata/notes line)
  with a Quick Commands section: `对象 / Targets`, `条件 / Conditions` and
  `命令 / Commands` tabs over a 3×4 grid of 196×22 px snippet buttons (target
  selectors such as `[@mouseover]`/`[@focus]`/`[@party1]`, condition blocks and
  line commands such as `/stopcasting`). Clicking a snippet inserts it at the
  editor cursor when focused, otherwise appends it with smart spacing/newline
  separation for macro editing. The General tab offers Save/New/Delete/Copy
  (direct `EditMacro` saving, `DeleteMacro` only for general macros); the
  Common tab offers Import/Copy, where Import creates an account-wide general
  macro with the template's name, body and icon, asking before overwriting an
  existing macro with the same name.
- Character details use a hero card (36 px class icon, class-colored name,
  race/faction/class subtitle, level badge) above compact stored stat rows;
  Leveling › 升级记录 renders each level-up record as a standard
  `UI:CreateCharacterRow` card (class icon, class-colored character name, muted
  class · level · time · zone meta line, right-aligned duration) with a tooltip
  listing class/realm/level/time/duration/zone; new level-ups persist
  `charKey/charName/realm/classToken/classID/className`, and legacy records
  without character data fall back to “未知角色 / Unknown character”;
  Leveling › 当前进度 uses two-column compact stat tiles (219×56px) plus a
  summary card with the XP progress bar (no duplicate inner heading).
  name suggestions put faction/race icons before detail values and inline
  class icons in the suggested-class list; the profession hub and companion
  profession headers show profession icons; archaeology race rows show the
  race texture returned by the API. Expansion art via `ExpansionArt` (banner
  atlas first, logo fallback) fills the dungeon and Collection catalog left
  expansion rails as `UI:CreateArtworkCard` backgrounds: 196×54 cards with
  112×54 right-anchored flush banner artwork cover-cropped and clipped to the
  rounded card, fading diagonally from bottom-left to top-right through the
  pre-baked `ui_art_fade.tga` mask with a matching surface-colored
  `ui_art_scrim.tga` overlay at lowered opacity (0.58 normal / 0.72 selected);
  the expansion name is
  top-left primary text and the ordinal/patch code is top-right secondary muted
  metadata with shadow. Rails use `rowWidth = 196` and the standard 24 px right
  gutter (`rightInset = 24`) so the scrollbar sits 15 px clear of cards instead
  of overlapping; no `All expansions` row, no counts, selected card uses the
  warm selected surface + focus border and clicking a selected row toggles back
  to all. Teleport grouped-grid section headers use `section.art`/`section.meta`
  (160×20 cover-cropped edge-faded banner strip + right-aligned patch code; home
  and favorites have none); Tooltip expansion detail rows are text-only
  (`name · code`, no 12 px inline logo). `UI:CreateGroupedActionGrid` keeps
  `section.icon` for true square icons and adds `headerArts`, `headerArtMasks`
  and `headerMetas` state. Collection catalog and wishlist use a virtualized
  `UI:CreateCardGrid` beside a 220 px category rail instead of rows: cards are
  wide horizontal 216×76 (`UI:CreateCollectionCard`, 3 columns) with a strong
  outer border, compact 40 px icon and 2-line name hover zones (no card meta
  line), quality colors and collected check glyphs; uncollected cards
  dim/desaturate icons and mute names, pinned wishlist cards show a `♥` corner
  glyph. The right header is reduced to search, collection progress and the
  official Collections Journal button; special collection groups sit in the
  same 220 px rail beneath the main kinds.
- Dungeon catalog rows use an 84 px pitch / 78 px card with uniform 12 px
  padding. Full-bleed artwork (220×78) from the `EJ` `buttonImage1` official
  174×96 art region (`baseTexCoord = {0, 0.68359375, 0, 0.7421875}`), cover-cropped
  to 220:78 with no distortion, clipped and faded by the single pre-baked
  `media/ui_catalog_fade.tga` mask (right edge fully opaque) with a matching
  surface-colored `media/ui_catalog_scrim.tga` scrim texture that reaches zero
  on the right edge, eliminating the right-side gap before the
  `ui_round_4_border.tga` overlay. Fallback `bgImage`/`loreImage` square art is
  also cover-cropped (sourceAspect 1). The title row has the 20 px type icon at
  x=12 (fallback localized type text at x=12, title shifts to x=78), shadowed
  page-title name at `y=-12`, and far-right dungeon collection progress `n/m`
  (`Dungeon:GetInstanceCollectionStats`) at top-right x=-12. The bottom row
  places the difficulty button group bottom-left at x=12 and the boss portrait
  group bottom-right at x=-12, both 12 px above the bottom edge and vertically
  centered. Difficulty buttons use `UI:CreateDifficultyButton` at fixed shared
  80×22 px (matching common button height, 4 px gap, up to four); boss portraits
  are up to ten 24 px `WarbandMate_Dungeon/BossAvatar.lua` circular avatars
  (24 px outer, 22 px dark plate, 20 px portrait, `TempPortraitAlphaMask`, 4 px
  gap) in a transparent right-aligned container with no shared dark inset bar.
  Instances with more than ten bosses append an overflow pseudo avatar at the
  right end: a matching circular plate/rim with the boss portrait and kill slash
  hidden and a centered `+` label; its tooltip states how many bosses remain and
  clicking it still opens instance detail. Each button
  shows only the difficulty name; official lockout rules (`无/每日/每周/单次` =
  None / Daily / Weekly / Once) choose distinct same-hue button
  base/border/fill colors, with a darker border and a five-stage
  (0/25/50/75/100%) fill sweep driven by total unique collection progress (not
  per-kind). Hovering a button (child forwarding clicks to instance detail)
  shows a structured tooltip with state wording, remaining lockout, official
  lockout rule, total unique collection progress and click hint, while hovering
  the row lists all statuses — progressive disclosure, not flat repeated status
  text. Bosses beyond ten use the right-end `+` overflow pseudo avatar instead
  of a text chip. The same
  component is used by the route detail boss rows (24 px outer), target panel
  boss avatar (28 px outer) and route map pins (32 px outer, boss portrait rather
  than the former skull placeholder). `BossAvatar.Create(parent, opts)` returns
  a frame with `ring`, `background`, `iconTexture`, `iconMask`, `killMark`,
  `SetIcon(spec)` / `GetIconSpec()`, `SetKilled`, `SetSelected`, `SetHovered`,
  `SetState({ killed, selected, hovered })` and `IsKilled/IsSelected`. Alive
  avatars use a `surfaceInset` plate, `border` rim, saturated portrait and no
  slash; killed avatars use `surfaceDangerPressed`, a muted `bad` rim, a
  desaturated portrait at 0.42 alpha (0.64 when hovered/selected) and a 2 px
  `bad` diagonal slash. Hover uses `borderStrong`, selected uses `borderFocus`
  (map pins also scale 1.12); hover tooltips prefix the status line
  `WM_DG_BOSS_STATE_FMT` with `Defeated`/`Not defeated`. Catalog boss kills
  resolve selected difficulty lockout/manual marks first and otherwise fall
  back to the highest locked difficulty with kills; detail rows, target panel
  and map pins reuse the selected-difficulty `killSummary` (live + manual).
  Boss portrait frames enable mouse for structured hover tooltips (`title` +
  `description` from `Dungeon:GetBossMedia`, falling back to
  `WM_DG_BOSS_NO_INTRO`), forward clicks to instance detail, and highlight the
  parent card state on hover.
  `Dungeon:GetBossMedia` caches `EJ_GetCreatureInfo` `name`/`description` fields
  alongside icon/display info; `UI:CreateList` accepts `rowBackground = false`
  so artwork card rows can draw their own rounded surface and hover/selected
  styling without the default row tint.
- Dungeon route map and native world map integration (`Views.lua`,
  `Delves.lua`): `RenderMapArt` uses `C_Map.GetMapArtLayers(floorMapID)` and
  `C_Map.GetMapArtLayerTextures(floorMapID, 1)` at `BACKGROUND` sublevel 3
  (above the inset surface fill at sublevel 2), computes a centered cover-fit
  `panel.mapRect` from the layer dimensions/tile sizes (enlarged 440×300
  canvas; 346 px map panel + 42 px action bar), clips tiles by visible rect +
  cropped `SetTexCoord` and overlays a rounded border texture so the artwork
  fills the custom map border without overflow. Pins, route segments,
  animation marker/trail and fallback lines map through `MapPoint`. Route lines
  are Chaikin-smoothed, overlapped by one stroke width and drawn over a dark
  underlay (`SmoothRoutePoints` / `DrawMapRoutePath`); animation trails use
  the same path. `Dungeon:GetDifficultyLoot` retains `C_EncounterJournal`
  item `name` (colour codes stripped), `icon` and `link` hints; `GetItemInfo`
  rejects client `Item #0`/`物品 #0` placeholder names, falls back to journal
  names/item links and uses localized `未知物品` instead of raw number labels;
  transmog collection state uses exact source/appearance checks
  (`GetAppearanceSourceInfo`/`GetSourceInfo`/
  `PlayerHasTransmogItemModifiedAppearance` and `GetAllAppearanceSources`
  iterated sparsely) so misleading `GetAppearanceSources` flags cannot flip
  collected/uncollected status; detail panel `GetItem` is a real method so loot
  rows, Ctrl+click previews and tooltips resolve the same cached item.
  The route header uses a top-aligned two-column layout: the left 468 px column
  has a 30 px title row (instance icon/name + sync/reset/entrance actions) and
  a 22 px difficulty row at `y = -35` with a clear title spacing gap, while the
  right 456 px boss/loot panel starts at `y = 0` aligned with the title row.
  `Toolbar.Create({ inline = true, ... })` embeds the shared single-line
  difficulty buttons (fixed 80×22 px size; four raid difficulties fit the left
  column) showing only the difficulty name with official lockout-rule hues and
  the five-stage same-hue fill sweep; sync and reset stay in the title row with
  entrance on the right. Tooltips carry state, remaining lockout, official
  lockout rule, total unique collection progress (no per-kind breakdown) and
  click hint. Kill stats, clear marks, CD label and separate collection progress
  widget are removed. Chinese UI uses `首领`
  instead of Boss and `战利品` for the loot tab/list. The top-right route map gear button/menu (`WarbandMateDungeonMapConfigButton`
  / `WarbandMateDungeonMapConfigMenu`) is mirrored in the official world map
  gear menu (`routeMapPins/Numbers/Route/Animation` filter keys) and stays
  synced with detail-map toggles; the official floor-map overlay also honors
  pins/numbers/route/animation, and world-map navigation routes draw a
  smoothed outlined path with arrow chevrons and a start marker. The map footer
  holds the floor list, optional variant dropdown and world-map button. The
  42 px single-row action bar keeps the selected boss avatar/name on the left
  and the mark/undo plus navigate-to-boss buttons on the right; boss selection
  comes from the map pin or right-side boss list. Boss list rows use avatar
  kill/selected state and row selection instead of status text/dots, with
  collected/total loot aligned right; single-click selects a boss and
  double-click toggles its kill mark. Custom map boss pins render the shared
  circular avatar (`BossAvatar.Create` anchors its frame even for explicit
  `point` calls without x/y).
  `dungeon.worldMap` registers `dungeon.entrances` and `delves.entrances`
  sources on the shared `mapPins` service; `BuildDelveNativeDescriptors` uses
  `Delves:GetEntranceMarkersForMap`, clusters markers, and exposes hover
  tooltips plus click-to-open/right-click waypoint actions. The map filter
  button (`WarbandMateWorldMapConfigButton`, anchored to the world map canvas
  TOPRIGHT at -50/-12 with DIALOG strata) and menu
  (`WarbandMateWorldMapConfigMenu`) are host `UI:CreateButton` /
  `UI:CreatePanel` / `UI:CreateCheckbox` controls backed by
  `dungeon.mapPins.*` settings values and refreshed through
  `Views.RefreshWorldMapPins()`.
  `dungeon.mapControls` (default on) owns the persistent world/dungeon map
  gear button via `Views.ActivateMapControls`/`DeactivateMapControls`; its
  menu includes a master marker toggle that calls
  `WarbandMateAPI:SetFeatureEnabled("dungeon", "dungeon.worldMap", ...)`.
  `Views.CreateRoute` builds a matching top-right gear button on `mapPanel`
  (`WarbandMateDungeonMapConfigButton`) and menu
  (`WarbandMateDungeonMapConfigMenu`) backed by `dungeon.routeMap.pins`,
  `.numbers`, `.route` and `.animation`; `RenderPins` honors those settings
  when drawing pins, number labels, route lines and animation.
  `Catalog.lua` also exposes `GetFloorRouteSegments(instance, variant, mapID)`
  and `GetInstancesForFloorMap(mapID)`; route pins show numbered labels and
  RenderPins paints defeated steps dimmed and the next alive step gold.
  `dungeon.worldMap` additionally registers `dungeon.floorBosses` for boss pins
  on instance floor maps (`BuildBossNativeDescriptors`: official map already
  has avatars so descriptors set `hideIcon = true`, `labelStyle = "badge"` and
  render only a rounded order-number badge at the avatar's top-left; status
  tooltip, click to focus, right-click waypoint), and `WorldMapFrame`'s
  overlay resolves navigation plan routes, explicit route-view legs and
  automatic floor routes (falling back to connected boss-pin legs when floor
  route segments are absent) with a cached map/state key; map-pin source
  queries notify the overlay to refresh on official map switches. Shared
  `UI/MapPins.lua` descriptors support `hideIcon` and `labelStyle="badge"`
  badge frames.
- Dungeon navigation planner (`Navigation.lua` + `NavigationView.lua`):
  `Navigation:SearchTargets` merges imported dungeon/raid entrances,
  `Delves:GetAllDelves`, MapNotes search results and custom coordinates;
  `Navigation:PlanTarget` builds per-map steps using `C_Map` parent chains and
  `GetWorldPosFromMapPos`/`GetMapPosFromWorldPos` projection, degrading to a
  target-map step when player position is unavailable (#noinstance).
  `Navigation:SetTarget` persists the target/plan under
  `DungeonDB.data.navigation`, applies the native Waypoint service (or native
  user waypoint fallback), registers the `dungeon.navigation` `mapPins` source
  for the destination pin and schedules overlay refreshes; area-change events
  recalculate at most once per lifecycle event. `dungeon.navigation` options:
  `showWorldRoute`, `useWaypoint`, `autoRecalculate`; `/wbm dungeon nav` supports
  `[map:<id>] x y [name]` and `clear`. `UI/MapPins.lua` gates refresh/acquire
  behind `InCombatLockdown()` with a pending retry on `PLAYER_REGEN_ENABLED`.
- `WarbandMate_Dungeon` progress tracker (`TrackerData.lua` + `Tracker.lua` +
  `ProgressView.lua`): account snapshots live in
  `WarbandMate_DungeonDB.data.tracker.characters[characterKey]` across realms and
  factions; `Tracker:RecordCurrent()` records read-only lockouts, currencies,
  quests, holiday LFG rewards, profession cooldowns and account instance-hour
  history on events or view refresh. `GetLockoutRows(showExpired)` merges live
  rows, retained expired rows and favorite shopping rows; `BuildAccountTooltip`
  lists all characters; `BuildLockoutTooltip` provides boss details, remaining
  time and chat link; `InsertChatLink` uses `ChatEdit_InsertLink` with copy
  fallback. `GetCurrencyRows` formats money/currencies with weekly progress and
  respects `SetCurrencyVisible`; `GetWeeklyRows(showBonusRolls)` builds the
  world boss, holiday, LFR, daily/weekly, Tanaan, garrison, Darkmoon, Timeless
  Isle, Thunder Isle, cooldown, hourly-limit and optional bonus-roll rows with
  hover details. The progress view uses host tabs/labels/buttons/checkboxes/
  virtual list and popup for currency configuration; a dedicated utility strip
  under the tabs holds the account summary, tab-specific checkbox/configuration
  controls and a manual refresh button with tooltips. Every tracker call runs
  through a protected helper so missing or failing tracker methods render an
  empty state rather than aborting view creation. The instance tab preserves
  the original stat cards, dropdowns and boss/achievement/reputation rows.
  Settings controls `dungeon.tracker.showExpired` and
  `dungeon.tracker.showBonusRolls` default `false`.
- `WarbandMate_Dungeon` delves (`Delves.lua` + `DelvesView.lua`): `dungeon.delves`
  is a two-column page (468 left list + 456 right overview). The left list scans
  `C_AreaPoiInfo.GetDelvesForMap`/`GetAreaPOIInfo` across the world-map chain,
  dedupes parent/child duplicates by name/ancestor chain, sorts bountiful first
  and renders 24 px icons, name, zone and `丰裕 / 当前` badges plus a
  `仅显示丰裕` checkbox and refresh button. The right panel shows the selected
  delve (waypoint through `Dungeon:NavigateToPosition`), current delve status
  (name, tier, lives/deaths, Leave Delve), companion level/XP progress bar and
  role/trait/curio setup, weekly resources (Restored Coffer Keys, Coffer Key
  Shards earned/max/owned, Gilded Stashes, Trovehunter's Bounty, Nemesis Lure),
  Great Vault world activities and Open Great Vault action, and a formatted
  reminders block. The `dungeon.delveHelper` feature (default off) drives a
  compact top HUD shown only inside delves (delve name, tier/lives,
  optional companion progress bar, reminder badges, Leave Delve button),
  entering reminders via chat, and off-by-default Speed Run tier selection with
  target tier 1–11.

## Drag overlay helper: `UI:CreateMoveHandle(parent, opts)` / `UI:ReleaseMoveHandle(handle)`

Host-owned transparent overlay frame (`PanelDragBarTemplate` when available,
plain `Frame` fallback) anchored to a Blizzard window with mouse propagation
enabled and frame level `+ opts.levelOffset` (default 1). Modules hook drag/wheel
behavior on the handle or set its scripts and must release it with
`UI:ReleaseMoveHandle`, which clears scripts, hides, clears anchors and detaches
the overlay. Keeps raw frame creation inside the UI library for window-move
features.

## World marker component: `UI:CreateWorldMarker(parent, opts)`

Self-drawn world-space marker frame used by the waypoint companion. It uses no
copied WaypointUI BLPs or other custom static media; every effect is built from
standard WoW primitives, generated textures and built-in textures/atlases:

- **Beam**: legacy-inspired layered additive light pillar built from generated
  textures (inspired by the pre-refactor waypoint beacon, no copied assets):
  - `addons/WarbandMate/media/waypoint_beam.tga` (128x512 soft tapered beam,
    broad feathered gradient tapering slightly upward and fading smoothly to
    alpha 0 at the top) drives two additive layers on the 500 px beam (bottom
    `-25`): 128 px outer glow @ 0.36 and 80 px pillar @ 0.30.
  - `addons/WarbandMate/media/waypoint_core.tga` (64x512 soft-edged warm core,
    regenerated with `(1-u^2)^2.2` falloff) drives the 30 px core @ 0.18.
  - No full-height non-fading or vertically tiled/`REPEAT` wave layer is used.
    TGA textures are bottom-up (desc=8): the bottom row is stored first and
    the top row must have alpha 0 (tested directly on raw rows).
  - `addons/WarbandMate/media/waypoint_flare.tga` (128x128 circular soft-glow
    with zero-alpha edges) renders a 78x36 bloom centered near the diamond
    base (21 px above the beam bottom, marker y = -4) @ 0.07 with gentle pulse
    so it no longer extends into the footer text.
  - Two faint wide warm wisps using `waypoint_flare.tga` (32 px `beamPulse`
    @ 0.14 and 18 px `beamSpark` @ 0.09, beam tinted, not white-core) travel
    upward inside the visible part of the pillar (`12..372 px`) over 4.2 s
    with a `sin^1.6` fade to 0 at both ends, resetting with `ClearAllPoints`
    before each `SetPoint`, so they blend into the beam rather than looking
    like discrete bright orbs.
  `SetBeamColor("#RRGGBB"|{r,g,b})` recolors beam layers, flare, moving wisps
  and icon halos/plate together (core/plate lightened).
- **Icon**: compact 46 px root with a simplified diamond: two centered
  elliptical flare halo layers on the `BACKGROUND` draw layer (52/34 px
  @ 0.03/0.04 using generated `waypoint_flare.tga`) so they never wash out the
  opaque fill, a compact rotated 26 px dark outline, rotated 24 px deep dark
  `surfaceInset` fill at 97% opacity, and a 40 px additive beveled diamond
  rim/plate using generated `waypoint_plate.tga` @ 0.32 with a shortened
  outer bloom (rim at radius 0.85, glow sigma 0.04, edge alpha 0). The plate
  texture's interior and all edges are alpha 0 (rim only), so the dark diamond fill and
  center icon stay readable at long range. The context icon sits centered on
  the `OVERLAY` layer (created after the ARTWORK rim plate; do not use
  `HIGHLIGHT`, which did not render on this plain frame) at its compact size
  (default 20 x 20 shipped texture
  `Interface\AddOns\WarbandMate\media\waypoint_marker.tga`, or an atlas icon
  passed via `SetContextIcon`). Atlas context icons are kept intact, including
  the `UI-QuestPoi-QuestBangTurnIn` question mark for completed quests
  (`WOW-058`). `SetAtlas` is used when `C_Texture.GetAtlasInfo` returns a valid
  table with positive width/height; only invalid/missing atlas specs fall back
  to the shipped marker texture. Explicit `kind = "texture"` paths are sampled
  directly. On
  `PLAYER_ENTERING_WORLD`, the saved waypoint is not forced over an active
  supertracked scenario task / world quest / map pin (`ApplyTrackedPin`
  returns `false, "supertracked"` so map scenario tracking is preserved).
- **Distance modes (waypoint companion)**: WaypointUI-aligned thresholds
  `pinpointDistance` (default 325 yd, range 50-500) and `hideDistance`
  (default 25 yd, range 1-100). Above `pinpointDistance` the marker uses beam
  waypoint mode (beam + icon + name/distance, no detail). Between the two
  thresholds it uses pinpoint mode: the beam is hidden and the marker icon is
  shown with the name/distance and detail line, with no extra square target
  border. At or below `hideDistance` the custom marker hides and Blizzard's
  native arrow is restored. Existing saved `pinpointDistance = 30` from the
  old v2 default migrates once to 325.
- **Footer**: anchored 4 px below the diamond, dynamically expands from
  100 to 360 px based on measured title/distance/detail width; compact 10 px
  title and distance plus optional 9 px detail line (map/coordinates/note or
  tracked target description) shown in pinpoint mode; footer height is 32 px
  for two lines and 44 px with detail; 1,-1 black shadow, waypoint tint, and
  `SetIgnoreParentScale(true)` so `markerScale` never shrinks the text.

- **Options**: `name`, `point`/`relativeTo`/`relativePoint`/`x`/`y`, `strata`,
  `title`, `showBeam`, `showIcon`, `showInfo`, `beamColor`.
- **Fields**: `frame.container`, `frame.animation`, `frame.beam`,
  `frame.beamBackground`, `frame.beamGlow`, `frame.beamOuter`, `frame.beamCore`,
  `frame.beamFX`, `frame.beamFlare`, `frame.beamPulse`, `frame.beamSpark`,
  `frame.pulse` (beam FX alias), `frame.icon`,
  `frame.iconGlow`, `frame.iconGlowLayers`, `frame.iconPlate`, `frame.iconBorder`,
  `frame.iconBackground`, `frame.iconFill`, `frame.iconImage`,
  `frame.glow` (icon alias), `frame.info` (footer), `frame.title`,
  `frame.distance`, `frame.detail`, `frame.beamColor`,
  `frame.contextIcon`/`frame.contextIconKey`.
- **Methods**: `SetTitle(text)`, `SetDistance(text)`, `SetDetail(text)` (skip
  unchanged text and re-measure footer width/height), `SetBeamColor(value)`,
  `SetContextIcon({ kind = "atlas"|"texture", path = ..., recolor = bool })`,
  `SetBeamShown(shown)`, `SetIconShown(shown)`, `SetInfoShown(shown)`,
  `AnchorTo(region)`,
  `SetMarkerScale(0.5..2)`, `SetMarkerAlpha(0.2..1)`,
  `SetNativeArrowMode(enabled, nativeFrame)`. The beam always keeps its 500 px
  height and `-25` bottom offset. When the native `SuperTrackedFrame` arrow is
  visible, the caller hides the custom icon/info/target frame and enables
  native arrow mode: all marker frames drop below the native frame level so the
  beam renders behind the native path-type icon without changing its height.
  `OnShow` replays a self-drawn fade/beam/icon pop intro; `OnUpdate` moves the
  pulse wisps upward and gently pulses the base flare and icon halo by
  modulating `SetVertexColor(..., baseAlpha * pulse)` instead of calling
  `Texture:SetAlpha` (the latter overrides the tint alpha in the client and
  made every pulse layer render near full opacity).

## Content component: `UI:CreateColorCell(parent, opts)`

Flat data cell used by colored matrices and compact status grids. Creates a
frame with a solid background texture and a centered label using
`Style.fonts`/`Style.colors` tokens; callers pass data colors (for example class
colors) instead of hard-coded style colors.

- **Options**: `width` (24), `height` (20), `x`/`y` (or `point`/`relativeTo`/
  `relativePoint`), `color` token or `{ r, g, b, a }` table, `alpha`, `text`,
  `kind`.
- **Methods/fields**: `cell:SetColor(color, alpha)`, `cell:SetText(text, kind)`,
  `cell:SetTextColor(color)`; exposes `cell.background`, `cell.label` and
  `_color`/`_alpha`/`_text`. Alpha is clamped to `0..1`. When `onClick` is
  passed the cell is created as a `Button` (never attach `OnClick` to a plain
  `Frame`); Collection uses non-clickable cells as thin color markers.

## Business component: `UI:CreateLevelingBar(parent, opts)`

The floating leveling HUD is a host-owned business component modeled on the
reference XP panel: transparent frame, 12 px layered bar, generous top padding
with the large outlined level label and centroid XP text overlapping only the
top 3 px of the bar, plus a compact ETA/XP/hour line and colored
completed/rested stats below.

- **Geometry tokens**: default 450 × 64 frame (`Style.sizes.levelingBarWidth`,
  `levelingBarHeight=12`, `levelingHeight=64`), bar top `24` (reserved top
  inset), `levelingTopTextOverlap=3`, `levelingBottomGap=8` and text/stat offsets
  from `Style.spacing.leveling*`. All text uses `UI:StyleOutlinedText` with
  `levelingTitle` (`GameFontNormalHuge`) and `levelingText` (`GameFontNormal`);
  the level uses the warm `value` token, top XP/percent use `text`, and bottom
  labels use softer `label` while values use accent colors.
- **Layers**: `track` (`progressTrack`), `restedFill`
  (`levelingRestedStart → levelingRestedEnd`), `pendingFill` (`levelingPending`),
  `completedFill` (`levelingCompletedStart → levelingCompletedEnd`) and
  `currentFill` (`levelingFillStart → levelingFillEnd`). The three main fills use
  restrained horizontal micro-gradients; `currentSheen` adds a 1 px top
  highlight over the current XP fill. Rested covers from current XP to the
  rested pool, completed quest XP overlays the next segment, pending quest XP
  follows completed (all clipped to 100%). The current fill draws on top.
- **Options**: `showLevel`, `showXp`, `showCompleted`, `showPending`,
  `showRested`, `showRate`; `movable = false` disables drag, while `onDragStart`,
  `onDragStop`, `onRightClick` and `tooltip` hooks are optional.
- **Methods**: `bar:SetOptions(options)` merges toggle flags and relayouts bottom
  stats (`Completed:` / `Rested:` chain from the right edge with a 10 px group
  gap); `bar:SetData(data)` updates texts and fractions `progress`, `completed`,
  `pending`, `rested`. Data fields: `levelText`, `xpText`, `percentText`,
  `etaText`, `completedLabel`, `completedText`, `restedLabel`, `restedText`.
  Callers own localization, formatting and default placement (the Leveling HUD
  opens centered at the top with a 24 px inset, and saves clamped normalized
  top-left offsets after dragging); the component never embeds user-visible
  strings.

## Business component: `UI:CreateGearPreviewPanel(parent, opts)`

Host-owned visual shell for the character / inspect character preview panel.
Creates a hidden dark panel (`surfacePanel` surface with `borderStrong` edge),
circular class-colored masked portrait with dark inner ring, class icon
fallback; a level-number badge is overlaid directly on the portrait (the only
level display), the subtitle shows specialization/class without the level
prefix, and the top-right header shows only the numeric average item level
aligned with the name (width-aware so it is never clipped, hidden when item
level is disabled),
hairline divider and 16 pooled slot rows. Each row has a centered slot badge,
fixed-width right-aligned item level column with an 8 px gap before the
quality-colored item name, pooled enchant/gem status buttons with structured
tooltips and optional inspect comparison text; hover highlights the row and
invokes caller callbacks. All frames, textures, masks, fonts, atlases and
`UI.Style` tokens stay inside the UI library; the component embeds no
user-visible strings.

- **Options**: `name`, `rowCount` (16), optional initial `width`/`height`.
  Callbacks: `panel.onRowEnter(row, entry, panel)` and
  `panel.onRowLeave(row, entry, panel)`.
- **`panel:SetData(header, rows, availableHeight)`**: lays out header/rows to
  match the available anchor height (minimum 280 px), adaptive panel width
  200–520 px, row height clamped to 10–28 px (default 424 px height yields
  ~20 px rows), 16 px bottom padding and persistent pooled status buttons.
  - Header fields: `name`, `subtitle` (spec/class without level), `levelText`,
    `levelColor`, `nameColor`, `subtitleColor`, `accentColor` (token or
    `{r,g,b}` class color), `portraitUnit`, `portraitIcon`, `itemLevelText`
    (numeric value only), `itemLevelColor`.
  - Row fields: `slotID`, `slotLabel`, `unit`, `itemLink`, `itemName`,
    `itemColor` (quality color), `levelText`, `levelColor` (item level tier or
    quality color), `statuses` (`{ kind = "enchant"|"gem", active, atlas,
    tooltip }` entries), `compare` (`{ text, color }` for inspect
    self-comparison) and `empty = true` for dimmed empty slots.
- **Behavior**: `SetPortraitTexture(texture, portraitUnit)` is used when
  available with the class icon fallback; the portrait ring/background/texture
  use `TempPortraitAlphaMask` via host-created mask textures so the avatar and
  its border are circular; status buttons use `SetAtlas` with `good`/`bad`
  token fallback when an atlas is unavailable; row hover reveals the
  `rowHover` tinted background and status button tooltips read the current
  status tooltip. Slot labels are centered horizontally and vertically inside
  their badge and use full Chinese slot names (`脚部`, `腕部`, `手部`, `手指`,
  `手指`, `饰品`, `饰品`). Exposed fields: `titleText`, `subtitleText`,
  `levelText`, `levelBadge`, `itemLevelText`, `portrait`, `portraitTexture`,
  `headerBg`, `headerDivider`, `rows` and each row's `slotText`, `levelText`,
  `itemText`, `compareText`, `statusButtons`, `entry`, `itemLink`, `slotID`,
  `unit`.

## Overlay helper: `UI.ItemLevel`

Shared item level resolver, color resolver and badge engine used by the
`gearlv.slotOverlay`, `itemoverlay.itemLevel`, `itemoverlay.collection` and
`itemoverlay.utility` features.
The `itemoverlay` module owns the shared icon display scope controls
(`itemoverlay.showBags/showBank/showMerchant/showAuction/showOther/showFlyout`)
so item level and collection badges stay consistent and no longer duplicate
scope settings.

- **Resolution/color**: `Resolve(itemOrLink, extra)`, `GetRoundedLevel(link,
  location)`, `GetColor(item, level, quality)`, `ShouldDisplay(item,
  equipLoc)`. Equippable items are limited to `DISPLAY_EQUIP_LOC` slots and
  exclude cosmetic/decor items; numeric item levels are rounded from
  `GetCurrentItemLevel(location)` / `GetDetailedItemLevelInfo(link)`.
  Colors come from `C_Item.GetItemUpgradeInfo` track colors/names, then
  season track thresholds, then the item quality color via `Data.QualityColor`.
- **Badges**: `CreateBadge(target, opts)`, `UpdateBadge(label, target, level,
  link, quality, opts)`, `HideBadge(label)`, `SetBadgePosition(...)`.
  Positions are limited to `topLeft`, `topCenter`, `topRight`; native badges
  use 11 px outlined text with a 3 px top/side inset and compact host item
  buttons use 9 px (or 8 px for tiny icons) with 1–2 px insets so digits stay
  inside the icon border and clear of bottom stack counts.
- **Host item buttons**: `CreateItemButton:SetItem` automatically tracks the
  button and overlays the item level on equippable items while
  `itemoverlay.itemLevel` is enabled; non-equippable items and disabled features
  hide the badge.
- **Native Blizzard buttons**: `ConfigureOverlay(opts)` installs guarded
  `hooksecurefunc` hooks and refreshes bags/containers, banks, merchants,
  auction house, mail/vault roots, guild bank and equipment flyouts; paper doll
  slots are explicitly excluded (owned by `gearlv.slotOverlay`). Hooks skip
  all mutations during combat and refresh again on `PLAYER_REGEN_ENABLED`.
  `RefreshNativeOverlay()`, `RefreshCustomButtons()`, `GetNativeLabel(button)`
  and `GetCustomLabel(button)` support runtime refresh and tests.
- **Recycled-button freshness**: cached item ids are never used as a fallback
  when a button exposes a live accessor; missing links clear cached id and
  quality, `SetItemButton*` texture/vertex/de-serialize hooks and
  merchant page/tab/wheel hooks re-enqueue the button, and window events request
  a forced category refresh. This prevents bag/merchant slots that change item
  or become empty from keeping the previous item's badge.

## Collection reminder resolver: `UI.CollectionStatus`

Read-only shared resolver and badge/tooltip state provider used by
`collection.itemOverlay` and `tooltip.collections`:

- **`Resolve(itemOrLink, opts)`**: returns `category` (`transmog`, `mount`,
  `pet`, `toy`, `decor`, `ensemble`, `untransmoggable` or `other`), `status`
  (`known`, `known_other`, `known_unusable`, `known_other_unusable`, `unknown`,
  `collected`, `uncollected`, `partial`, `untransmoggable`), `bindType`
  (`soulbound`, `boe`, `warbound`, `consumable`, `unknown`), `known`,
  `knownFromItem`, `usable`, `canLearn`, `canCatalyze` and appearance/ensemble
  metadata. Results are cached per item id and invalidated on collection/item
  events. `opts` accepts `location`, `bag`/`slot` and `link`; stale or missing
  APIs degrade to no reminder without errors.
- **`GetOverlaySpec(state)` / `GetTooltipLines(state, opts)`**: maps state to
  host-owned glyphs `media/collection_*.tga` (check, double check, lock,
  question, slash, half-disc) with bind colors, or localized tooltip lines
  (12 px icon prefix + status, bind and catalyze lines). Option keys
  `transmog`, `bindType` and `catalyze` default true. `CanCatalyze(location)`
  guards `C_Item.DoesItemExist` / `C_Item.IsItemConvertibleAndValidForPlayer`.
- **Overlay integration (`UI.ItemLevel.ConfigureCollectionOverlay(opts)`)**:
  shares the native/custom scan with item level badges, creates one texture
  badge per button anchored at `topLeft` (default), `topRight` or `bottomLeft`,
  and exposes `GetCollectionBadge(button)`, `GetCustomCollectionBadge(button)`,
  `GetCollectionState(button)` and `IsCollectionOverlayEnabled()`. Options:
  `position`, `hideKnown`, `showBags`, `showBank`, `showMerchant`,
  `showAuction`, `showOther`, `showFlyout`. Toggling the item level overlay no
  longer clears collection badges and vice versa.

## Visual state helper: `UI.VisualState` (`UI/VisualState.lua`)

Shared helper for dimming/restoring non-component textures (native item icons,
map markers, boss portraits):

- `Capture(region)` stores `{ region, desaturated, color }` using guarded
  `GetDesaturated`/`IsDesaturated` and `GetVertexColor`.
- `Restore(state)` restores the exact captured values (falling back to
  `false`/`1,1,1,1`); `SetDimmed(region, true)` applies desaturation +
  `0.55` vertex color; `SetDesaturated(region, value)` toggles only
  desaturation.
- `VisualState` also exposes `UI:CreateTextureRegion(parent, name, layer,
  template, sublevel)` for specialized map/avatar/bag textures; direct
  `:CreateTexture(` calls are forbidden outside the host `UI/` library
  (enforced by `scripts/check_v2.py`).
- Business modules and companions must call this helper instead of invoking
  `.SetDesaturated` directly (enforced by `scripts/check_v2.py`).

## Item data resolver: `UI.Data.ItemProfile`

Single source of truth for item metadata (`UI/Data.lua`):

- `Data.ItemProfile(value, opts)` parses item IDs or links, reads
  `C_Item.GetItemInfo`/`GetItemInfoInstant` once with secret-safe helpers, and
  returns a fresh copy with `id/itemID/name/link/quality/qualityColor/icon/
  itemLevel/displayItemLevel/detailedItemLevel/maxStack/equipLoc/itemType/
  itemSubType/classID/subClassID/bindType/expansionID/sellPrice/resolved`.
  `opts.detailedLevel` enables `GetDetailedItemLevelInfo` fallback; unresolved
  data stays retryable until a name is resolved. `Data.ResetItemCache(itemID)`
  invalidates one or all entries.
- `Data.Item(itemID, extra)` is a compatibility adapter over `ItemProfile`.
- `Data.ExpansionName(expansion, fallback)` is the shared localized
  `EXPANSION_NAME<level>` resolver.

## Item utility overlay controller (`UI/ItemUtilityOverlay`)

Focused controller split out of `UI/ItemLevel`:

- `Configure(opts)` activates/deactivates and stores `showMerchant`/`showAuction`;
  disabling restores every tracked icon through `UI.VisualState`.
- `Apply(button, link, location, category)` evaluates `UI.ItemUtility` with
  `source = "merchant" | "auction"`, finds the button icon texture (button
  fields, `_G` name suffix, normal texture), captures original state once and
  applies dim via `UI.VisualState.SetDimmed`.
- `Restore(button)`, `RestoreAll()`, `IsEnabled()`, `IsCategoryEnabled(category)`
  and `IsDimmed(button)` expose the state used by the native scan engine.
- `UI:CreateTextureRegion(parent, name, layer, template, sublevel)` (defined in
  `UI/VisualState.lua`) is the only allowed raw texture factory outside host
  `UI/`; companion specialized textures (boss avatars, loot status dot, route
  markers, bag skin) call it instead of `frame:CreateTexture`.

## Item utility evaluation: `UI.ItemUtility`

Shared read-only item usefulness evaluator used by `itemoverlay.utility` and
tooltip collection resolution:

- **`Evaluate(itemOrID, opts)`**: resolves the item through
  `UI.CollectionStatus.Resolve`, returning `{ itemID, source, level, reasons,
  reasonCodes, primaryReason, collection }`. Levels are `unknown`, `maybe`,
  `needed`, `unusable` and `duplicate`; collection categories map learned
  appearances, collected mounts/pets/toys/decor and full ensembles to
  `duplicate`, missing learnable appearances/collectibles to `needed`, and
  unusable/untransmoggable entries to `unusable`. `opts` accepts `source`,
  `location`, `bag`/`slot` and `link`; string links parse numeric IDs before
  comparison and all optional services degrade cleanly.
- **`ShouldDim(result)`**: dims only `duplicate` results (owned appearance or
  collectible). Unused multi-layer helper APIs are intentionally not part of the
  contract.
- **Overlay integration (`UI.ItemLevel.ConfigureUtilityOverlay(opts)`)**:
  delegates active state/options/texture capture-restore/evaluation to
  `UI.ItemUtilityOverlay` (`Configure`, `Apply`, `Restore`, `RestoreAll`,
  `IsEnabled`, `IsDimmed`). `ItemLevel` keeps scanner lifecycle and calls
  `UI.ItemUtilityOverlay.Apply(button, link, location, category)` for merchant,
  auction and Black Market Auction House buttons. Options `enabled`,
  `showMerchant` and `showAuction` (defaults true); `ItemLevel` exposes
  `IsUtilityOverlayEnabled()` and `IsUtilityDimmed(button)`. Combat lockdown
  skips mutations and resumes on refresh.

- **DataTable cells**: text cells are direct row `FontString` labels (no
  per-cell holder frame) created through `UI:CreateLabel(..., { bare = true })`
  and painted on first bind; icons anchor directly to the row using the column's
  grid X. Visibility, label anchor/width/alignment, text, style, color and icon
  visibility/anchor are cached per cell and skipped when unchanged; hidden/group
  rows reset those caches so pooled rows can switch between text, icon and group
  content safely. Virtual lists also cache row background state and only
  re-anchor rows whose bound entry changed. Dense currency/reputation/achievement
  matrices pass `overscan = 0`. This keeps `SetData` within the perf budget and
  avoids allocating hundreds of wrapper frames or redundant engine calls.

- Reusable warband data table built from host primitives: outer rounded border
  (`ApplySurfaceBorderOverlay`, dim `border` token, elevated frame level),
  pinned 26 px header, pinned 26 px footer summary row (matching header height),
  1 px header/footer dividers (children of the border frame so rows cannot cover
  them), virtualized body (`UI:CreateList`) inside a horizontal scroll frame and
  a compact toolbar. Default layout: `width=948` (100% of the content area,
  clamped by optional table-level `minWidth`/`maxWidth`), `rowWidth=928`,
  `topOffset=-32`, `bottomOffset`, `toolbarY=0`, `headerHeight=26`,
  `footerHeight=26`, `rowHeight=28`, `align="left"` default column alignment.
  Column widths resolve `width` then clamp by `minWidth`/`maxWidth`; when the
  sum of visible column widths exceeds the viewport (`rowWidth`), a 6 px
  horizontal scrollbar with draggable thumb appears above the footer and
  header/body/footer scroll together via synchronized ScrollFrames; otherwise
  the table fills 100% and the bar stays hidden.
  Table headers default to light yellow (`value` color), table content uses a
  narrower left inset (4 px leading icon/toggle, 24 px text/header indent), and
  the global slim scrollbar is 4 px wide with dimmer track/thumb tokens.
- **Compact toolbar**: right-aligned at top; order left→right is search input
  (default 190 px), `筛选`/Filters button (76 px, grouped checkbox popover),
  `刷新`/Refresh button (70 px), `列配置`/Columns button (82 px), 6 px gaps;
  Filters and Columns buttons render a 6×5 px `sort_down.tga` dropdown triangle
  indicator at their right edge (`button.dropdownIndicator`, muted tint).
  Filter/column popovers live on `UIParent` (`FULLSCREEN_DIALOG`) with a
  fullscreen close blocker and internal scroll frame for long option/column
  lists.
- **Columns**: `key`, `title`/`label`, `configLabel`, `width`, `minWidth`,
  `maxWidth`, `padding` (default 4), `headerIndent`, `align`
  (`left`/`right`/`center`, falls back to table `opts.align`), `kind`, `color`,
  `headerColor` (defaults light yellow `value`), `footerColor`, optional `icon`
  (icon-only header), `iconSize`, `iconType="item"` (quality-bordered item cell
  icons), `required` (cannot hide), `configurable=false` (excluded from column
  config), `sortable`, `sortDir` (`asc`/`desc`/nil), `onClick`, `tooltip`, and
  aggregate metadata (`aggregate`/`dataType`/`aggregateHint`, `aggregateValue`,
  `aggregateFormat`, `aggregateTitle`, `aggregateDescription`,
  `aggregateTooltip`, `emptyAggregateText`, or `aggregate` function).
- **Sorting/formats**: header buttons show labels or icons; text sortable
  columns show stacked 7×5 px `sort_up.tga`/`sort_down.tga` arrows (active
  accent, other muted); icon-only sortable columns show a small accent
  direction arrow at the top-right only when active. Modules own sort
  direction state and callbacks. `getCell(entry, column, index)` returns
  `{ text, color, kind, icon, quality, iconType, iconSize }`; icon+text uses
  prefix layout (icon at left, text from column/header indent), icon-only is
  centered. Optional `cellTooltip(entry, column, index)` attaches to icons and
  enables icon mouse only while shown.
- **Footer summary aggregation**: `footerRows` are aggregated separately from
  display rows (default rows). Auto recommendation maps `dataType` (text/
  string/name → count; money/duration/number/quantity/count → sum; average/
  itemlevel/percent/rate → avg; max/min explicitly) when `aggregate="auto"` or
  `dataType` is supplied; explicit `count`/`sum`/`avg`/`min`/`max`/`none` and
  custom function are supported. `aggregateValue(entry, column)` extracts a
  value (non-nil counts for `count`; nil values skip sum/avg); `aggregateFormat`
  formats the footer value. Footer cells render only the formatted value (never
  labels), aligned to their column; row-count aggregates without
  `aggregateValue` use the `共 %d 项` / `%d items` structure, other aggregates use
  numeric defaults, and every aggregated cell has a mouse-enabled structured
  tooltip with calculation name, subject, result and sample count
  (`aggregateTooltip` can override). No aggregate → no footer cell.
- **Rows/grouping**: `getRowKind(entry)` returns `data`, `group` or `subtotal`.
  `groupHeader(entry)` returns `{ label, color, rightText, rightColor, rows,
  count, showCount, toggle = { text, onClick } }`; group toggle uses an 18 px
  bordered default button with centered glyph and optional `-`/`+` label. When
  aggregate rows are available (`spec.rows` or `entry.members`), the group label
  automatically appends `（共 %d 项）`/` (%d items)` (unless `showCount=false`) and
  columns from the second onward render footer-style aggregates from the same
  `ComputeAggregate`/`FormatAggregate` logic over those member rows; aggregate
  cells are exposed at `row._dtGroup.cells[column.key] = { holder, label, text,
  meta, empty, column, tooltip }`, columns without an aggregate stay hidden, and
  the label expands until the first aggregate column so it does not collide.
  The legacy `rightText` remains supported; explicit subtotal rows can still use
  normal cells via `getCell`, though warband tables now aggregate on group rows.
- **Interactions/hooks**: `rowTooltip(entry, index)`,
  `onRowClick(entry,row,index)`, `onRowDoubleClick(entry,row,index)` (0.35 s
  threshold), `onRowContextMenu(entry,row,index)` (right-button OnMouseUp
  hook), `onGroupClick`, `onRefresh(table)`, `column.onClick(column)` and
  toolbar search/filter callbacks. Filters are declared as groups:
  - single-select: `{ key, title, options=function() ... end,
    getValue=function() ... end, onSelect(value, option) }`; options render as
    checkboxes in the scrollable popover and rebuild selected states after
    changes (no synthetic `All` option — clearing is `onSelect("")`);
  - toggle: same with `mode = "toggle"` where checked/unchecked maps to the
    option value / `""`;
  - multi-select: `{ key, title, multiple=true, options=function() ... end,
    getSelected=function() ... end, onChange=selectedSet, changedValue, checked }`;
    child checkboxes toggle independently, and the group header gets a
    right-aligned master checkbox (`filterControls["master:"..key]`) labelled
    `全选`/Select all or `取消全选`/Clear all depending on whether every option
    is selected; checking/unchecking it fills/clears the whole selected set.
- **Column configuration**: popover lists every column with
  `configurable ~= false` and `required ~= true`; checkboxes toggle
  `table:SetColumnVisible(key, visible)` / `ToggleColumn(key)` (returns false
  for required columns), immediately relayouting header/body/footer. Visibility
  is stored per key in `opts.hiddenColumns` (shared table survives column
  rebuilds); `table:IsColumnVisible(key)` queries state.
- **API fields/methods**: `header`, `list`, `scroll`, `footer`, `toolbar`,
  `border`, `borderOverlay`, `headerDivider`, `footerDivider`,
  `headerScroll`/`headerContent`, `footerScroll`/`footerContent`,
  `horizontalScrollBar`/`horizontalThumb`, `horizontalOffset`, `contentWidth`,
  `viewportWidth`, `hasHorizontalOverflow`, `searchInput`, `filterButton`,
  `filterPopup`, `filterControls`, `refreshButton`, `columnsButton`,
  `columnsPopup`, `configControls`, `visibleColumns`, `footerCells`
  (`key → { holder, label, text, tooltip, meta, empty, column }`), `rows`,
  `footerRows`, `SetColumns(columns)`, `SetData(rows, footerRows)`, `SetRows`,
  `Update(columns, rows, footerRows)`, `Refresh()`, `SetColumnVisible(key,
  visible)`, `ToggleColumn(key)`, `IsColumnVisible(key)`, `GetVisibleColumns()`,
  `GetFooterCell(key)`, `SetHorizontalScroll(offset)`, `GetHorizontalScroll()`,
  `GetHorizontalScrollRange()`, `HasHorizontalOverflow()`, `Close`/`ClosePopups`.
- The older `UI:CreateMatrixGrid` helper remains available for legacy callers
  but Summary/Grids use `UI:CreateDataTable`.

## Content component: `UI:CreateGroupedActionGrid(parent, opts)`

A sectioned action grid modeled on the EnhanceQoL teleport compendium and native
journal grids. Sections are passed as
`grid:SetSections({{ key, title, items = { entry, ... } }, ... })` and render a
section header followed by pooled `SecureActionButtonTemplate` buttons. Pooled
buttons/headers are reused, unused buttons are hidden, scroll ratio is restored,
and `emptyText` is shown when no entries remain.

- **Variants**: `variant = "row"` (default; compact icon+label row, 2 columns
  by default) and `variant = "card"` (native collection-journal-style icon tile:
  42 px framed icon, wrapping name label, kind subtitle, favorite star and full
  availability visual states). Card buttons expose `icon`, `iconFrame`,
  `label`, `subtitle`, `favorite`, `SetAvailable`, `SetSubtitle`,
  `SetDisplay`, `SetFavorite`, `SetTooltip`/`GetTooltip` and `_available`.
  Unavailable cards use a desaturated, dimmed icon, muted name/subtitle and dim
  surface/border; available cards use a full-color icon, warm name, semantic
  colored subtitle and stronger border. Availability is expressed through
  color/desaturation styling rather than repeating status text in the subtitle.
  Entry fields consumed by card mode: `name`/`label`, `icon`, `kind`,
  `id`/`actionID`, `subtitle`, `subtitleKind`, `available` (default true),
  `favorite`, `tooltip`.
- **Actions**: entries with `kind = "spell"` set `type1 = "spell"`,
  `spell1 = id`, `unit = "player"` and `checkselfcast = true`; all other entries
  (items/toys) set `type1 = "macro"` with `macrotext1 = "/use item:<id>"`.
  Entries with `available == false` clear these protected attributes. Buttons
  register `AnyUp` and `AnyDown` so casting works with either
  `ActionButtonUseKeyDown` setting. Right-click attributes (`type2` /
  `macrotext2`) stay nil; `PostClick` invokes `opts.onRightClick(button, entry)`
  once on right-button release for favorite toggles; `opts.onUnavailableClick`
  runs on left-click of an unavailable card for localized feedback.
- **Layout opts**: `variant="row"`, `columns=2`, `rowHeight=32`, `gapX=8`,
  `gapY=6`, `headerHeight=28`, `sectionGap=12`, `leftPadding=0`,
  `rightPadding=4`, `topPadding=4`, `width=900`, `emptyText`, `onBind`,
  `onRightClick`, `onUnavailableClick`. For a full-width 3-column icon card
  grid pass `variant="card", width=924, columns=3, rowHeight=58, gapX=12`,
  `gapY=10`, optional `artWidth=160` for header artwork strips.
  `grid:GetEntryCount()`, `grid:ResetScroll()`, `grid.headers`,
  `grid.headerIcons`, `grid.headerArts`, `grid.headerArtMasks`,
  `grid.headerMetas`, `grid.buttons`, `grid.variant` and `grid.sections` expose
  state for callers/tests. Section records accept `art` (cover-cropped,
  edge-faded expansion banner background) and `meta` (right-aligned dimension
  code) in addition to `icon` for true square icons; expansion sections use
  `art`/`meta` rather than squeezing banner art into an inline icon.
- **Secure action row helper**: `UI:CreateSecureActionRow(parent, opts)` also
  registers both press/release clicks and supports `SetSpell`, `SetItem`,
  `SetToy` (`/use item:<id>` macro), `ClearAction` and `ClearSpell`.

## Virtualized lists (`UI:CreateList` with `virtual = true`)

- Regular `CreateList` creates one row frame per entry and is intended for small
  lists. Large catalogs (thousands of rows, e.g. transmog appearances) must pass
  `virtual = true` (optional `overscan`, default `2`) so only the visible
  viewport rows plus overscan are pooled and rebound on scroll via
  `UpdateVirtualRows(force)`; `SetData` updates content height and window rows
  without creating O(n) frames.
- Virtual lists keep the same `SetData`, `GetEntryCount`, `ResetScroll`,
  `Select`, `rows`, `scroll`, `status`, `onBind` and `rowBackground = false`
  (suppress the default alternating/hover row tint when an `onBind` row draws
  its own card surface) contracts; `rows` is the pool and each row's `.index`
  is the current entry index. The viewport updates
  on `OnVerticalScroll` / `OnSizeChanged` and after filtering or resizing. Use virtual
  mode whenever entry count can reach hundreds or more; this prevents client
  freezes from creating tens of thousands of row frames. Current large lists
  using virtual mode include `collection.recent`, `collection.targets` and
  `inventory.search`; the main collection grids use the 2-D
  `UI:CreateCardGrid` component below.

## Virtualized card grid (`UI:CreateCardGrid`) and collection card

- `UI:CreateCardGrid(parent, opts)` is the 2-D counterpart to virtualized
  `CreateList`: fixed `cardWidth`/`cardHeight` (default 216×76 for collection
  cards; generic default 128×118), `gapX`, `gapY`, `width = 680`,
  `rightInset = 24`, `overscanRows = 2`, optional
  `emptyText`, `createCard`, `onBind(card, entry, index)` and
  `onClick(card, entry, index, mouseButton, down)`. Cards are pooled by visible
  rows plus overscan (`poolRows` also capped by total rows) and rebound on
  `OnVerticalScroll`/`OnSizeChanged`; `SetData` preserves scroll ratio and
  selection key, `grid.cards`/`grid.rows`, `grid.entries`, `grid.scroll`,
  `GetColumns()`, `GetEntryCount()`, `ResetScroll()` and diagnostics
  `AfterListSetData` mirror `CreateList`. Used by `collection.catalog` and
  `collection.wishlist` (3 columns × 216×76 cards at the standard 704 px right
  pane, 16 px column gap, 12 px row gap).
- `UI:CreateCollectionCard(parent, opts)` builds a wide horizontal `CreateCard`
  surface with a strong outer border (`collection`/`collectionDim` states in
  `Style.cardStates`, `borderStrong` at rest and `borderFocus` on hover) with:
  - an `iconButton`/`iconFrame` zone on the left (compact 40 px icon with
    quality-colored border from `Data.QualityColor`, common white fallback,
    collected `✓` / unobtainable `×` / new `★` status
    glyph) using `UI:AttachTooltip` for immediate native `GameTooltip`
    previews;
  - a `textButton` zone on the right over a vertically centered 2-line
    `nameLabel` (no card meta line; source/type details stay in tooltips),
    attached to the extended structured tooltip;
  - a `favoriteLabel` heart glyph and `card:SetData({ entry, name, icon,
    iconAtlas, qualityColor, collected, unobtainable, isNew, favorite,
    iconTooltip, detailTooltip })` plus `SetFavorite`, `SetClickHandler`,
    `SetEntry`/`GetEntry` and tooltip getters. Uncollected cards switch to the
    `collectionDim` card surface, desaturate the icon and use 0.42 alpha
    (0.68 on hover); all three regions forward clicks to the same handler so
    shortcut modifiers work anywhere on the card. `UI:CreateButton` labels
    explicitly disable word wrap for localized button text.

## Native preview tooltips (`UI:AttachTooltip` / `UI:ShowNativeTooltip`)

- `UI:AttachTooltip(frame, tooltip)` accepts structured specs (settings/status
  panels with `title`/`description`/`status`/`fields`/`cost`/`badges`/`preview`/
  `footer`) or native GameTooltip specs. Native specs are either
  `{ native = { kind = ..., id = ..., ... } }` or direct
  `{ kind = ..., id = ..., name = ... }` tables, where `kind` is one of
  `item`, `toy`, `mount`, `pet`, `spell`, `transmog`, `recipe`.
- Native specs show immediately on hover (an explicit `delay` overrides this)
  and use Blizzard's `GameTooltip` instead of the custom structured panel:
  - `item` / `transmog`: `SetItemByID(itemID)` then `SetHyperlink(link)`.
  - `toy`: `SetToyByItemID(itemID)` then native item/link fallback.
  - `spell`: `SetSpellByID(spellID)` then spell/item link fallback.
  - `mount`: `SetMountBySpellID(spellID)` (spellID from the descriptor,
    `C_MountJournal.GetMountInfoByID`, or `UI.Data.Mount`) then spell/item
    fallback.
  - `pet`: `SetCompanionPet(petGUID)` when a GUID is supplied or resolved from
    `C_PetJournal.GetPetInfoByIndex` for an owned species, then pet item
    fallback, then a guarded native `SetText`/`AddLine` fallback using journal
    name/source/description.
  - `recipe`: `SetRecipeResultItem(recipeID)` then spell/item fallback.
  - When no native setter is available or succeeds, the host falls back to a
    guarded `GameTooltip:SetText` (plus pet source/description when present)
    so a native tooltip still appears instead of a custom panel.
- Ownership and cleanup: `SetOwner(owner, "ANCHOR_RIGHT")` anchors the native
  tooltip; `OnLeave`/`OnHide` hide it only if it is still owned by that frame,
  so moving between adjacent buttons never hides the newer hover. Keep
  structured specs for settings hover descriptions and non-entity status
  tooltips.
- Business components automatically bind native previews from resolved data:
  `CreateItemButton`, `CreateSpellButton`, `CreateToyButton`,
  `CreateMountButton`, `CreatePetButton`, `CreateTransmogButton`,
  `CreateRecipeRow` (`SetRecipe` accepts `recipeID`/`spellID`/`itemID`) and
  `CreateCollectionRow` (delegating to the kind-specific button). Buttons keep
  getters (`GetItem`, `GetSpell`, `GetToy`, `GetMount`, `GetPet`,
  `GetTransmog`), `_tooltipText` fallback and expose `_nativeTooltip`; explicit
  `opts.tooltip` still overrides them. Teleport cards set direct native specs
  `{ kind = entry.kind, id = entry.id, name = entry.name }` so item/toy/spell
  cards show the same native previews as bag/spellbook entries.
