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
  borders are always flat single colors.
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
  `_color`/`_alpha`/`_text`. Alpha is clamped to `0..1`. The matrix page uses
  strong class-color fills for occupied combinations (darker with higher
  counts), subtle tints + `·` for valid empty combinations, and neutral inset
  cells for invalid combinations.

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
`gearlv.slotOverlay` and `gearlv.itemOverlay` features.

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
  `gearlv.itemOverlay` is enabled; non-equippable items and disabled features
  hide the badge.
- **Native Blizzard buttons**: `ConfigureOverlay(opts)` installs guarded
  `hooksecurefunc` hooks and refreshes bags/containers, banks, merchants,
  auction house, mail/vault roots, guild bank and equipment flyouts; paper doll
  slots are explicitly excluded (owned by `gearlv.slotOverlay`). Hooks skip
  all mutations during combat and refresh again on `PLAYER_REGEN_ENABLED`.
  `RefreshNativeOverlay()`, `RefreshCustomButtons()`, `GetNativeLabel(button)`
  and `GetCustomLabel(button)` support runtime refresh and tests.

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
  `gapY=10`. `grid:GetEntryCount()`, `grid:ResetScroll()`, `grid.headers`,
  `grid.buttons`, `grid.variant` and `grid.sections` expose state for
  callers/tests.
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
  `Select`, `rows`, `scroll`, `status` and `onBind` contracts; `rows` is the
  pool and each row's `.index` is the current entry index. The viewport updates
  on `OnVerticalScroll` / `OnSizeChanged` and after filtering or resizing. Use virtual
  mode whenever entry count can reach hundreds or more; this prevents client
  freezes from creating tens of thousands of row frames. Current large lists
  using virtual mode include `collection.catalog`, `collection.recent`,
  `collection.targets` and `inventory.search`.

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
