local addonName, ns = ...

local UI = ns.UI or {}
ns.UI = UI

-- Design tokens: the single source of truth for colors, fonts, metrics and
-- component states. Business code must not hard-code colors or font objects.
UI.Style = {
    colors = {
        -- Text semantics (single dark, restrained palette)
        section = { 0.84, 0.69, 0.38 },
        header = { 0.66, 0.61, 0.52 },
        label = { 0.86, 0.87, 0.89 },
        value = { 0.96, 0.90, 0.78 },
        text = { 0.96, 0.97, 0.98 },
        muted = { 0.58, 0.61, 0.66 },
        fieldLabel = { 0.58, 0.61, 0.66 },
        fieldValue = { 0.92, 0.93, 0.95 },
        good = { 0.45, 0.86, 0.55 },
        warn = { 0.96, 0.78, 0.32 },
        bad = { 0.95, 0.42, 0.42 },
        info = { 0.55, 0.74, 0.95 },
        accent = { 0.94, 0.74, 0.36 },
        waypoint = { 1.0, 0.945098, 0.705882, 1.0 },
        accentText = { 0.09, 0.08, 0.05 },
        progressFill = { 0.42, 0.86, 0.46 },
        progressTrack = { 0.040, 0.044, 0.054, 0.96 },
        skillProgressFill = { 0.62, 0.91, 0.78 },
        skillProgressTrack = { 0.044, 0.052, 0.058, 0.98 },
        skillProgressTrackBorder = { 0.52, 0.68, 0.62, 0.24 },

        -- Leveling HUD overlays (quest completion projections + rested pool) and
        -- the calm horizontal micro-gradients used for the bar segments.
        levelingFillStart = { 0.32, 0.67, 0.40, 1.00 },
        levelingFillEnd = { 0.56, 0.89, 0.59, 1.00 },
        levelingSheen = { 1.00, 1.00, 1.00, 0.16 },
        levelingCompleted = { 0.95, 0.60, 0.20, 1.00 },
        levelingCompletedStart = { 0.91, 0.53, 0.15, 1.00 },
        levelingCompletedEnd = { 0.99, 0.69, 0.27, 1.00 },
        levelingPending = { 0.95, 0.82, 0.34, 1.00 },
        levelingRested = { 0.45, 0.68, 0.94, 1.00 },
        levelingRestedStart = { 0.38, 0.60, 0.88, 1.00 },
        levelingRestedEnd = { 0.58, 0.79, 0.99, 1.00 },

        -- Form control tracks/thumbs (visible against near-black surfaces)
        sliderTrack = { 0.15, 0.165, 0.20, 0.96 },
        sliderFill = { 0.66, 0.52, 0.27, 0.97 },
        sliderThumb = { 0.94, 0.74, 0.36, 1.00 },
        sliderThumbHover = { 1.00, 0.86, 0.54, 1.00 },
        scrollTrack = { 0.085, 0.095, 0.115, 0.95 },
        scrollThumb = { 0.42, 0.365, 0.27, 0.94 },
        scrollThumbHover = { 0.72, 0.59, 0.35, 0.97 },

        -- Flat surfaces and borders (used by all large/static areas)
        surface = { 0.052, 0.050, 0.056, 0.97 },
        surfacePanel = { 0.078, 0.074, 0.078, 0.96 },
        surfaceInset = { 0.042, 0.041, 0.047, 0.97 },
        surfaceHover = { 0.105, 0.097, 0.090, 0.97 },
        surfaceSelected = { 0.135, 0.110, 0.068, 0.97 },
        surfaceDanger = { 0.160, 0.072, 0.068, 0.96 },
        surfaceDangerPressed = { 0.118, 0.051, 0.048, 0.96 },
        tile = { 0.070, 0.067, 0.072, 0.96 },
        tileHover = { 0.112, 0.103, 0.096, 0.97 },
        border = { 0.78, 0.72, 0.62, 0.18 },
        borderStrong = { 0.88, 0.80, 0.66, 0.36 },
        borderFocus = { 0.94, 0.74, 0.36, 0.92 },

        -- Official-WoW-like main button face: one restrained beveled style in
        -- normal/hover/pressed/selected/disabled interaction states.
        buttonTop = { 0.132, 0.121, 0.110, 0.98 },
        buttonBottom = { 0.084, 0.077, 0.072, 0.98 },
        buttonHoverTop = { 0.162, 0.146, 0.128, 0.99 },
        buttonHoverBottom = { 0.106, 0.096, 0.085, 0.99 },
        buttonPressedTop = { 0.068, 0.063, 0.060, 0.98 },
        buttonPressedBottom = { 0.058, 0.054, 0.053, 0.98 },
        buttonSelectedTop = { 0.152, 0.128, 0.090, 0.99 },
        buttonSelectedBottom = { 0.100, 0.083, 0.060, 0.99 },
        buttonDisabledTop = { 0.070, 0.066, 0.066, 0.97 },
        buttonDisabledBottom = { 0.056, 0.053, 0.054, 0.97 },
        buttonEdge = { 0.50, 0.44, 0.36, 0.52 },
        buttonEdgeHover = { 0.88, 0.75, 0.48, 0.78 },
        buttonEdgePressed = { 0.30, 0.26, 0.21, 0.82 },
        buttonEdgeDisabled = { 0.40, 0.37, 0.33, 0.26 },

        -- Micro-gradients are reserved for compact controls only (buttons,
        -- slider tracks/fills, checkbox fill, progress fill, active tab).
        progressFillTop = { 0.500, 0.820, 0.540, 1.00 },
        progressFillBottom = { 0.390, 0.710, 0.430, 0.98 },
        skillProgressFillTop = { 0.700, 0.945, 0.835, 1.00 },
        skillProgressFillBottom = { 0.500, 0.845, 0.705, 0.98 },
        sliderTrackTop = { 0.130, 0.143, 0.172, 0.96 },
        sliderTrackBottom = { 0.164, 0.180, 0.214, 0.96 },
        sliderFillTop = { 0.740, 0.590, 0.330, 0.98 },
        sliderFillBottom = { 0.600, 0.470, 0.240, 0.97 },
        accentTop = { 0.760, 0.600, 0.320, 1.00 },
        accentBottom = { 0.630, 0.480, 0.240, 0.99 },
        accentHoverTop = { 0.840, 0.680, 0.380, 1.00 },
        accentHoverBottom = { 0.710, 0.550, 0.290, 1.00 },
        accentPressedTop = { 0.540, 0.410, 0.210, 0.99 },
        accentPressedBottom = { 0.460, 0.340, 0.170, 0.99 },
        dangerTop = { 0.650, 0.260, 0.240, 0.98 },
        dangerBottom = { 0.500, 0.185, 0.170, 0.97 },

        -- Window, page panel and tab surfaces. Every tab state ends at the same
        -- opaque windowSurface color so the tab merges into the content panel.
        windowSurface = { 0.060, 0.056, 0.058, 0.97 },
        -- Compatibility alias; the page panel is now a flat surface.
        windowSurfaceTop = { 0.060, 0.056, 0.058, 0.97 },
        windowEdge = { 0.62, 0.52, 0.36, 0.42 },
        windowEdgeHighlight = { 1.00, 0.92, 0.78, 0.05 },
        tabIdleTop = { 0.082, 0.075, 0.070, 1.00 },
        tabIdleBottom = { 0.060, 0.056, 0.058, 1.00 },
        tabHoverTop = { 0.108, 0.096, 0.083, 1.00 },
        tabHoverBottom = { 0.060, 0.056, 0.058, 1.00 },
        tabActiveTop = { 0.138, 0.114, 0.084, 1.00 },
        -- Matches the flat windowSurface and is opaque at the seam so the
        -- attached tab fully covers the page panel's 1 px top border.
        tabActiveBottom = { 0.060, 0.056, 0.058, 1.00 },
        tabHover = { 1.00, 0.92, 0.78, 0.045 },
        tabText = { 0.74, 0.69, 0.61 },
        rowEven = { 1, 1, 1, 0.020 },
        rowOdd = { 1, 1, 1, 0.045 },
        rowHover = { 1, 1, 1, 0.075 },
        rowSelected = { 0.94, 0.74, 0.36, 0.14 },

        -- Semantic aliases used by status helpers
        status = {
            good = { 0.45, 0.86, 0.55 },
            warn = { 0.96, 0.78, 0.32 },
            bad = { 0.95, 0.42, 0.42 },
            info = { 0.55, 0.74, 0.95 },
        },
        -- Official lockout cadence hues (None / Daily / Weekly / Once).
        -- Compact difficulty buttons derive fill + darker border from these
        -- base hues instead of ad-hoc status colors.
        lockoutRule = {
            none = { 0.46, 0.82, 0.56 },
            daily = { 0.42, 0.72, 0.98 },
            weekly = { 0.95, 0.76, 0.38 },
            once = { 0.78, 0.58, 0.96 },
        },
    },
    fonts = {
        pageTitle = "GameFontNormalLarge",
        sectionTitle = "GameFontNormalSmall",
        columnHeader = "GameFontNormalSmall",
        label = "GameFontNormalSmall",
        body = "GameFontHighlightSmall",
        bodyStrong = "GameFontHighlight",
        value = "GameFontHighlightSmall",
        secondary = "GameFontDisableSmall",
        emptyState = "GameFontDisable",
        edit = "ChatFontNormal",
        button = "GameFontNormal",
        tab = "GameFontNormal",
        levelingTitle = "GameFontNormalHuge",
        levelingText = "GameFontNormal",
        itemLevelBadge = "GameFontNormalSmall",
    },
    -- Explicit glyph outline flags for native-style outlined HUD text.
    textFlags = {
        levelingTitle = "THICKOUTLINE",
        levelingText = "OUTLINE",
        itemLevelBadge = "OUTLINE",
    },
    -- Compact item level badge over item icons. Insets keep the outlined
    -- digits inside the icon border; only top positions are supported so the
    -- bottom stack count stays clear.
    itemLevelBadge = {
        fontSize = 13,
        compactFontSize = 11,
        tinyFontSize = 10,
        minFontSize = 6,
        flags = "OUTLINE",
        insetX = 3,
        insetTop = 3,
        compactInsetX = 1,
        compactInsetTop = 2,
        drawLayer = "OVERLAY",
        drawSubLevel = 7,
        positions = {
            topLeft = { "TOPLEFT", "TOPLEFT", "LEFT" },
            topCenter = { "TOP", "TOP", "CENTER" },
            topRight = { "TOPRIGHT", "TOPRIGHT", "RIGHT" },
        },
    },
    spacing = {
        contentWidth = 948,
        pageHeaderHeight = 50,
        pageHeaderTitleOffset = 4,
        pageHeaderDescriptionOffset = 28,
        pageHeaderToolbarOffset = 4,
        subtabOffset = 50,
        subtabContentOffset = 90,
        sectionBarHeight = 24,
        sectionBarGap = 8,
        windowTabTop = 54,
        windowTabOverlap = 1,
        windowPanelLeft = 16,
        windowPanelRight = 16,
        windowPanelTop = 86,
        windowPanelBottom = 16,
        windowContentPaddingX = 20,
        windowContentPaddingTop = 20,
        windowContentPaddingBottom = 20,
        windowContentLeft = 36,
        windowContentRight = 36,
        windowContentTop = 106,
        windowContentBottom = 36,
        windowBackdropInset = 0,
        midGutter = 24,
        scrollBarGutter = 20,
        listRowHeight = 32,
        listRowPitch = 36,
        listRowHeightDouble = 42,
        listRowPitchDouble = 46,
        optionHeaderHeight = 24,
        optionIndent = 24,
        optionLineHeight = 15,
        optionRowGap = 6,
        textKeyWidth = 96,
        xs = 4,
        sm = 8,
        md = 12,
        lg = 16,
        xl = 24,
        xxl = 32,
        tileSize = 40,
        tileGapX = 25,
        tileGapY = 20,
        sectionHeaderHeight = 36,
        sectionHeroHeight = 48,
        progressPillHeight = 18,
        levelingBarTop = 24,
        levelingTopTextOverlap = 3,
        levelingBottomGap = 8,
        levelingLeftInset = 4,
        levelingRightInset = 6,
        levelingBottomInset = 6,
        levelingBottomRightInset = 4,
        levelingStatGap = 10,
        levelingLabelGap = 5,
        levelingDefaultTop = 24,
        scrollBarWidth = 4,
        motionFast = 0.12,
    },
    sizes = {
        buttonHeight = 22,
        buttonHeightSmall = 18,
        buttonHeightLarge = 24,
        inputHeight = 22,
        inputHeightLarge = 24,
        sliderHeight = 24,
        sliderButtonSize = 20,
        sliderGap = 4,
        sliderValueWidth = 30,
        sliderArrowWidth = 5,
        sliderArrowHeight = 8,
        iconSm = 16,
        iconMd = 20,
        iconLg = 32,
        iconXl = 40,
        tabHeight = 32,
        tabMinWidth = 76,
        tabMaxWidth = 190,
        controlWidthSm = 90,
        controlWidthMd = 120,
        controlWidthLg = 180,
        dropdownArrowWidth = 10,
        dropdownArrowHeight = 7,
        dropdownRowHeight = 28,
        searchWidth = 220,
        rowHeightSingle = 32,
        rowPitchSingle = 36,
        rowHeightDouble = 42,
        rowPitchDouble = 46,
        cardWidth = 288,
        cardHeight = 48,
        cardIcon = 32,
        cardGap = 4,
        scrollGutter = 20,
        scrollBarWidth = 4,
        scrollBarMinThumb = 24,
        settingHeaderHeight = 30,
        settingRowHeight = 30,
        settingRowCompact = 28,
        settingRowSlider = 34,
        tile = 40,
        tileGapX = 25,
        tileGapY = 20,
        tileIcon = 36,
        progressPillWidth = 180,
        progressPillHeight = 18,
        levelingBarWidth = 450,
        levelingBarHeight = 12,
        levelingHeight = 64,
    },
    -- Restrained radii: panels/tabs 3 px, bordered data rows/cards 4 px,
    -- compact controls/insets 2 px.
    radii = {
        xs = 2,
        sm = 2,
        md = 2,
        lg = 3,
        xl = 4,
        control = 2,
        inset = 2,
        card = 4,
        tab = 3,
        panel = 3,
    },
    effects = {
        -- 1 px top inner highlight / top inset shadow lines (no gradient wash).
        highlight = { 1.00, 0.95, 0.88, 0.050 },
        insetShadow = { 0.00, 0.00, 0.00, 0.20 },
        shadow = { 0.00, 0.00, 0.00, 0.00 },
        hoverGlow = { 1.00, 0.86, 0.48, 0.00 },
        focusGlow = { 1.00, 0.84, 0.44, 0.00 },
        selectedGlow = { 1.00, 0.82, 0.40, 0.00 },
    },
    surfaceAssets = {
        rounded = "Interface\\AddOns\\WarbandMate\\media\\ui_round_<r>.tga",
        round3 = "Interface\\AddOns\\WarbandMate\\media\\ui_round_3.tga",
        topRounded = "Interface\\AddOns\\WarbandMate\\media\\ui_round_top_3.tga",
        roundedBorder = "Interface\\AddOns\\WarbandMate\\media\\ui_round_3_border.tga",
        topBorder = "Interface\\AddOns\\WarbandMate\\media\\ui_round_top_3_border.tga",
    },
    -- Non-icon artwork masks. Artwork/scenes/key art always sit behind text
    -- as backgrounds and fade through these alpha masks instead of appearing
    -- as standalone thumbnails. The diagonal pair fades bottom-left ->
    -- top-right and adds a surface-colored scrim to blend into the card.
    artwork = {
        fadeRight = "Interface\\AddOns\\WarbandMate\\media\\ui_fade_right.tga",
        fadeLeft = "Interface\\AddOns\\WarbandMate\\media\\ui_fade_left.tga",
        fadeEdges = "Interface\\AddOns\\WarbandMate\\media\\ui_fade_edges.tga",
        fadeDiagonal = "Interface\\AddOns\\WarbandMate\\media\\ui_fade_diag_bl_tr.tga",
        scrimDiagonal = "Interface\\AddOns\\WarbandMate\\media\\ui_scrim_diag_bl_tr.tga",
        fadeDiagonalCard = "Interface\\AddOns\\WarbandMate\\media\\ui_fade_diag_bl_tr_card.tga",
        scrimDiagonalCard = "Interface\\AddOns\\WarbandMate\\media\\ui_scrim_diag_bl_tr_card.tga",
        circleMask = "Interface\\CharacterFrame\\TempPortraitAlphaMask",
        roundMask = "Interface\\AddOns\\WarbandMate\\media\\ui_round_4.tga",
        roundMaskSlice = 5,
        -- Combined single-pass masks (diagonal fade + rounded corners baked
        -- into one TGA) for watermark/artwork/catalog surfaces. Applying one
        -- plain mask instead of multiple/sliced masks avoids corrupt mask
        -- sampling in the retail client.
        watermarkFade = "Interface\\AddOns\\WarbandMate\\media\\ui_watermark_fade.tga",
        watermarkScrim = "Interface\\AddOns\\WarbandMate\\media\\ui_watermark_scrim.tga",
        artFade = "Interface\\AddOns\\WarbandMate\\media\\ui_art_fade.tga",
        artScrim = "Interface\\AddOns\\WarbandMate\\media\\ui_art_scrim.tga",
        catalogFade = "Interface\\AddOns\\WarbandMate\\media\\ui_catalog_fade.tga",
        catalogScrim = "Interface\\AddOns\\WarbandMate\\media\\ui_catalog_scrim.tga",
    },
    -- Unified icon/texture registry (see docs/v2/ICON_STYLE.md).
    -- Official Blizzard atlas/file assets are referenced by name at runtime and
    -- validated through UI.Data.IsAtlasAvailable; custom TGAs are the minimal
    -- host-owned set under media/. Never add extracted Blizzard art here.
    icons = {
        brand = {
            app = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\icon.tga" },
            minimap = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\icon_minimap.tga" },
            portrait = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\icon_portrait.tga" },
        },
        glyph = {
            arrowLeft = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\ui_arrow_left.tga" },
            arrowRight = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\ui_arrow_right.tga" },
            dropdown = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\ui_dropdown_arrow.tga" },
            sortUp = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\sort_up.tga" },
            sortDown = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\sort_down.tga" },
            markerPanel = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\ui_marker_panel.tga" },
            markerReload = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\ui_marker_reload.tga" },
        },
        status = {
            collectionKnown = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\collection_known.tga" },
            collectionKnownOther = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\collection_known_other.tga" },
            collectionPartial = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\collection_partial.tga" },
            collectionUnusable = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\collection_unusable.tga" },
            collectionUnknown = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\collection_unknown.tga" },
            collectionUntransmoggable = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\collection_untransmoggable.tga" },
        },
        marker = {
            waypointBeam = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\waypoint_beam.tga" },
            waypointCore = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\waypoint_core.tga" },
            waypointFlare = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\waypoint_flare.tga" },
            waypointGlow = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\waypoint_glow.tga" },
            waypointMarker = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\waypoint_marker.tga" },
            waypointPlate = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\waypoint_plate.tga" },
            routeNavArrow = { kind = "texture", path = "Interface\\AddOns\\WarbandMate\\media\\route_nav_arrow.tga" },
        },
        -- Shared official defaults/fallbacks. Prefer an atlas when one exists;
        -- texture entries are stock client file paths, never bundled copies.
        official = {
            white = { kind = "texture", path = "Interface\\Buttons\\WHITE8X8" },
            optionsButton = { kind = "texture", path = "Interface\\Buttons\\UI-OptionsButton" },
            refreshButton = { kind = "texture", path = "Interface\\Buttons\\UI-RefreshButton" },
            defaultItemIcon = { kind = "texture", path = "Interface\\Icons\\INV_Misc_QuestionMark" },
            defaultBossPortrait = { kind = "texture", path = "Interface\\EncounterJournal\\UI-EJ-BOSS-Default" },
            mapDungeon = { kind = "texture", path = "Interface\\MINIMAP\\Dungeon" },
            mapRaid = { kind = "texture", path = "Interface\\MINIMAP\\Raid" },
            mapPin = { kind = "texture", path = "Interface\\Icons\\INV_Misc_Map_01" },
            mapBountiful = { kind = "texture", path = "Interface\\Icons\\INV_Misc_Gem_01" },
            mapNote = { kind = "texture", path = "Interface\\Icons\\INV_Misc_Note_01" },
            currencyGold = { kind = "texture", path = "Interface\\MoneyFrame\\UI-GoldIcon" },
            currencySilver = { kind = "texture", path = "Interface\\MoneyFrame\\UI-SilverIcon" },
            currencyCopper = { kind = "texture", path = "Interface\\MoneyFrame\\UI-CopperIcon" },
            minimapBackground = { kind = "texture", path = "Interface\\Minimap\\UI-Minimap-Background" },
            minimapBorder = { kind = "texture", path = "Interface\\Minimap\\MiniMap-TrackingBorder" },
            minimapHighlight = { kind = "texture", path = "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight" },
            factionAlliance = {
                kind = "atlas",
                path = "FactionIcon-Alliance",
                fallback = { kind = "texture", path = "Interface\\FriendsFrame\\PlusManz-Alliance" },
            },
            factionHorde = {
                kind = "atlas",
                path = "FactionIcon-Horde",
                fallback = { kind = "texture", path = "Interface\\FriendsFrame\\PlusManz-Horde" },
            },
            questCompleted = { kind = "atlas", path = "UI-QuestPoi-QuestBangTurnIn" },
            questActive = { kind = "atlas", path = "Quest-In-Progress-Icon-yellow" },
            questTracked = { kind = "atlas", path = "Navigation-Tracked-Icon" },
            corpseMarker = { kind = "atlas", path = "Navigation-Tombstone-Icon" },
            worldQuest = { kind = "atlas", path = "worldquest-icon" },
            vignetteKill = { kind = "atlas", path = "VignetteKill" },
        },
    },
    -- Machine-readable icon style policy enforced by scripts/check_v2.py and
    -- covered by the host icon registry tests.
    iconPolicy = {
        strategy = "official-atlas-first-plus-minimal-custom-tga",
        officialAtlasFirst = true,
        bundleExtractedBlizzardAssets = false,
        customMediaDir = "media",
        previewDir = "assets",
        allowedCustomExtensions = { ".tga" },
        categories = {
            brand = { role = "application branding", tintable = false },
            glyph = { role = "UI control glyph", tintable = true },
            status = { role = "collection status badge", tintable = true },
            marker = { role = "map/waypoint marker or fx", tintable = true },
            surface = { role = "9-slice surface or mask", tintable = true },
            artwork = { role = "fade or scrim artwork mask", tintable = false },
        },
    },
    backdrop = {
        flat = {
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            tile = false,
            edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        },
        inset = {
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            tile = true,
            tileSize = 16,
            edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        },
        card = {
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            tile = false,
            edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        },
    },
    cardStates = {
        normal = { bg = "surfacePanel", border = "border" },
        hover = { bg = "surfaceHover", border = "borderStrong" },
        selected = { bg = "surfaceSelected", border = "borderFocus" },
        dim = { bg = "surfaceInset", border = "border" },
        dimHover = { bg = "surfaceHover", border = "border" },
        collection = { bg = "surfacePanel", border = "borderStrong" },
        collectionHover = { bg = "surfaceHover", border = "borderFocus" },
        collectionDim = { bg = "surfaceInset", border = "borderStrong" },
        collectionDimHover = { bg = "surfaceHover", border = "borderStrong" },
    },
    tileStates = {
        normal = { border = "border", iconAlpha = 1 },
        owned = { border = "border", iconAlpha = 1 },
        missing = { border = "border", iconAlpha = 0.30 },
        unavailable = { border = "border", iconAlpha = 0.20 },
        selected = { border = "borderFocus", iconAlpha = 1 },
    },
    -- Optional version/expansion background textures keyed by module or
    -- expansion id. Example:
    --   { texture = "Interface\\AddOns\\WarbandMate\\media\\bg_midnight.blp",
    --     alpha = 0.18, tint = { 0.7, 0.7, 0.7 }, align = "right" }
    backgrounds = {},
    motion = {
        fast = 0.12,
        progress = 0.45,
    },
    popupAlpha = 0.96,
    disabledAlpha = 0.45,
}

local function ResolveStyleIconSpec(spec)
    if type(spec) ~= "table" then
        return nil
    end
    if spec.kind == "atlas" or spec.atlas then
        local atlas = spec.atlas or spec.path
        if type(atlas) ~= "string" or atlas == "" then
            return nil
        end
        local available = true
        local ui = ns.UI
        if ui and type(ui.Data) == "table"
            and type(ui.Data.IsAtlasAvailable) == "function" then
            local ok, value = pcall(ui.Data.IsAtlasAvailable, atlas)
            available = ok and value == true
        end
        if available then
            return { kind = "atlas", path = atlas }
        end
        return ResolveStyleIconSpec(spec.fallback)
    end
    local texture = spec.texture or (spec.kind == "texture" and spec.path) or spec.path
    if type(texture) == "string" and texture ~= "" then
        return { kind = "texture", path = texture }
    end
    return nil
end

-- Central registry lookup for shared official and custom icons. Returns a new
-- normalized spec table so callers can never mutate UI.Style.icons.
function UI:GetStyleIcon(name)
    if type(name) ~= "string" or name == "" then
        return nil
    end
    local node = self.Style and self.Style.icons or nil
    for part in name:gmatch("[^%.]+") do
        if type(node) ~= "table" then
            return nil
        end
        node = node[part]
    end
    return ResolveStyleIconSpec(node)
end

function UI:GetStyleTexture(name)
    local spec = self:GetStyleIcon(name)
    if spec and spec.kind == "texture" then
        return spec.path
    end
    return nil
end

local STYLE_KIND_COLORS = {
    sectionTitle = "section",
    columnHeader = "header",
    label = "label",
    fieldLabel = "fieldLabel",
    fieldValue = "fieldValue",
    value = "value",
    body = "text",
    bodyStrong = "text",
    secondary = "muted",
    emptyState = "muted",
    edit = "text",
    button = "text",
    tab = "text",
    muted = "muted",
    good = "good",
    warn = "warn",
    bad = "bad",
    info = "info",
    accent = "accent",
    title = "section",
}

function UI:GetColor(name, fallback)
    if type(name) == "table" then
        return name
    end
    local colors = self.Style.colors
    local color = colors[name]
    if type(color) == "table" and color[1] then
        return color
    end
    if fallback then
        return fallback
    end
    return colors.text
end

function UI:StyleText(fontString, kind)
    if not fontString then
        return fontString
    end
    local colorKey = STYLE_KIND_COLORS[kind] or kind
    if colorKey and self.Style.colors[colorKey] and type(self.Style.colors[colorKey]) == "table"
        and self.Style.colors[colorKey][1] then
        local color = self.Style.colors[colorKey]
        if fontString.SetTextColor then
            fontString:SetTextColor(color[1], color[2], color[3])
        end
    end
    return fontString
end

function UI:SetTextColor(fontString, color)
    if not fontString or not fontString.SetTextColor then
        return fontString
    end
    local c = self:GetColor(color or "text")
    fontString:SetTextColor(c[1], c[2], c[3])
    return fontString
end

-- Native-style outlined text: keep the localized FontObject's font face and
-- size, but add a crisp glyph outline suitable over the world and bar fills.
function UI:StyleOutlinedText(fontString, kind, flags)
    if not fontString then
        return fontString
    end
    local fontKey = kind or "levelingText"
    local font = self.Style.fonts[fontKey] or self.Style.fonts.body
    if fontString.SetFontObject then
        pcall(fontString.SetFontObject, fontString, font)
    end
    if fontString.SetFont and fontString.GetFont then
        local ok, path, size = pcall(fontString.GetFont, fontString)
        if ok and type(path) == "string" and path ~= "" then
            local outline = flags
                or (self.Style.textFlags and self.Style.textFlags[fontKey])
                or "OUTLINE"
            pcall(fontString.SetFont, fontString, path, size or 12, outline)
        end
    end
    if fontString.SetShadowColor then
        pcall(fontString.SetShadowColor, fontString, 0, 0, 0, 1)
    end
    if fontString.SetShadowOffset then
        pcall(fontString.SetShadowOffset, fontString, 0, 0)
    end
    return fontString
end

-- Rounded 9-slice assets: white antialiased masks tinted by surface colors.
-- `margin` is the 9-slice corner size in source pixels.
local ROUND_ASSETS = {
    [2] = { file = "Interface\\AddOns\\WarbandMate\\media\\ui_round_2.tga", margin = 2 },
    [3] = { file = "Interface\\AddOns\\WarbandMate\\media\\ui_round_3.tga", margin = 4 },
    [4] = { file = "Interface\\AddOns\\WarbandMate\\media\\ui_round_4.tga", margin = 5 },
}
local TOP_ROUND_ASSET = {
    file = "Interface\\AddOns\\WarbandMate\\media\\ui_round_top_3.tga",
    margin = 4,
}
local ROUND_BORDER_ASSETS = {
    [3] = { file = "Interface\\AddOns\\WarbandMate\\media\\ui_round_3_border.tga", margin = 4 },
    [4] = { file = "Interface\\AddOns\\WarbandMate\\media\\ui_round_4_border.tga", margin = 5 },
}
local TOP_ROUND_BORDER_ASSET = {
    file = "Interface\\AddOns\\WarbandMate\\media\\ui_round_top_3_border.tga",
    margin = 4,
}

-- Gradient policy: only compact controls may use a vertical micro-gradient.
-- Large/static surfaces (panels, cards, lists, menus, tooltips, scrollbars,
-- window/page body) are flat fills to avoid visible color shifts over area.
local SURFACE_GRADIENTS = {
    button = { "buttonTop", "buttonBottom" },
    buttonHover = { "buttonHoverTop", "buttonHoverBottom" },
    buttonPressed = { "buttonPressedTop", "buttonPressedBottom" },
    buttonSelected = { "buttonSelectedTop", "buttonSelectedBottom" },
    buttonDisabled = { "buttonDisabledTop", "buttonDisabledBottom" },
    progressFill = { "progressFillTop", "progressFillBottom" },
    sliderTrack = { "sliderTrackTop", "sliderTrackBottom" },
    sliderFill = { "sliderFillTop", "sliderFillBottom" },
    accent = { "accentTop", "accentBottom" },
    accentHover = { "accentHoverTop", "accentHoverBottom" },
    accentPressed = { "accentPressedTop", "accentPressedBottom" },
    danger = { "dangerTop", "dangerBottom" },
}

local function Clamp01(value)
    value = tonumber(value) or 0
    if value < 0 then
        return 0
    elseif value > 1 then
        return 1
    end
    return value
end

local function ResolveRadiusToken(radius)
    radius = tonumber(radius) or 3
    if radius <= 2.5 then
        return 2
    elseif radius <= 3.5 then
        return 3
    end
    return 4
end

local function ResolveRoundedAsset(radius, topOnly)
    if topOnly then
        return TOP_ROUND_ASSET
    end
    return ROUND_ASSETS[ResolveRadiusToken(radius)] or ROUND_ASSETS[3]
end

local function AnchorInset(texture, frame, inset)
    if not texture then
        return
    end
    texture:ClearAllPoints()
    texture:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
    texture:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
end

-- Apply a vertical/horizontal gradient to a texture (uses the native
-- SetGradient when available, tinting the existing mask otherwise).
function UI:SetTextureGradient(texture, orientation, minColor, maxColor)
    if not texture then
        return
    end
    local c1 = self:GetColor(minColor)
    local c2 = self:GetColor(maxColor)
    if type(CreateColor) == "function" and type(texture.SetGradient) == "function" then
        local ok = pcall(texture.SetGradient, texture, orientation or "VERTICAL",
            CreateColor(c1[1], c1[2], c1[3], c1[4] or 1),
            CreateColor(c2[1], c2[2], c2[3], c2[4] or 1))
        if ok then
            return
        end
    end
    local r = ((c1[1] or 0) + (c2[1] or 0)) * 0.5
    local g = ((c1[2] or 0) + (c2[2] or 0)) * 0.5
    local b = ((c1[3] or 0) + (c2[3] or 0)) * 0.5
    local a = ((c1[4] or 1) + (c2[4] or 1)) * 0.5
    if texture.SetVertexColor then
        pcall(texture.SetVertexColor, texture, r, g, b, a)
    elseif texture.SetColorTexture then
        texture:SetColorTexture(r, g, b, a)
    end
end

function UI:SetTextureColor(texture, color)
    if not texture then
        return
    end
    local c = self:GetColor(color or "text")
    if texture.SetVertexColor then
        pcall(texture.SetVertexColor, texture, c[1] or 1, c[2] or 1, c[3] or 1, c[4] or 1)
    elseif texture.SetColorTexture then
        texture:SetColorTexture(c[1] or 1, c[2] or 1, c[3] or 1, c[4] or 1)
    end
end

function UI:SetupRoundedTexture(texture, radius, topOnly)
    if not texture then
        return nil
    end
    local spec = ResolveRoundedAsset(radius, topOnly)
    if texture.SetTexture then
        texture:SetTexture(spec.file)
    end
    if texture.SetTextureSliceMargins then
        pcall(texture.SetTextureSliceMargins, texture, spec.margin, spec.margin, spec.margin, spec.margin)
    end
    if texture.SetTextureSliceMode then
        local sliceEnum = Enum and Enum.UITextureSliceMode
        local mode = type(sliceEnum) == "table" and sliceEnum.Stretched or nil
        if mode ~= nil then
            pcall(texture.SetTextureSliceMode, texture, mode)
        end
    end
    if texture.SetTexelSnappingBias then
        pcall(texture.SetTexelSnappingBias, texture, 0)
    end
    if texture.SetSnapToPixelGrid then
        pcall(texture.SetSnapToPixelGrid, texture, false)
    end
    return spec
end

function UI:SetupRoundedBorderTexture(texture, topOnly, radius)
    if not texture then
        return nil
    end
    local borderRadius = tonumber(radius) or 3
    local spec = topOnly and TOP_ROUND_BORDER_ASSET
        or (borderRadius >= 3.5 and ROUND_BORDER_ASSETS[4] or ROUND_BORDER_ASSETS[3])
    if texture.SetTexture then
        texture:SetTexture(spec.file)
    end
    if texture.SetTextureSliceMargins then
        pcall(texture.SetTextureSliceMargins, texture, spec.margin, spec.margin, spec.margin, spec.margin)
    end
    if texture.SetTextureSliceMode then
        local sliceEnum = Enum and Enum.UITextureSliceMode
        local mode = type(sliceEnum) == "table" and sliceEnum.Stretched or nil
        if mode ~= nil then
            pcall(texture.SetTextureSliceMode, texture, mode)
        end
    end
    if texture.SetTexelSnappingBias then
        pcall(texture.SetTexelSnappingBias, texture, 0)
    end
    if texture.SetSnapToPixelGrid then
        pcall(texture.SetSnapToPixelGrid, texture, false)
    end
    return spec
end

local function DefaultSurfaceRadius(bgKey)
    if bgKey == "scrollTrack" or bgKey == "scrollThumb" or bgKey == "scrollThumbHover"
        or bgKey == "sliderTrack" or bgKey == "sliderFill"
        or bgKey == "surfaceInset" or bgKey == "progressTrack" or bgKey == "progressFill" then
        return 2
    end
    return 3
end

local function IsInsetSurface(bgKey)
    return bgKey == "surfaceInset" or bgKey == "progressTrack" or bgKey == "progressFill"
        or bgKey == "sliderTrack" or bgKey == "scrollTrack"
end

function UI:SetSurfaceSheen(frame, mode, strength)
    local surface = frame and frame._wmSurface
    if not surface or not surface.sheen then
        return
    end
    if mode == nil or strength == false then
        surface.sheen:Hide()
        return
    end
    strength = strength == true and 1 or (tonumber(strength) or 0)
    if strength <= 0 then
        surface.sheen:Hide()
        return
    end
    local effects = self.Style.effects or {}
    local c
    if mode == "insetShadow" then
        c = effects.insetShadow or { 0, 0, 0, 0.20 }
    else
        c = effects.highlight or { 1, 0.95, 0.88, 0.05 }
    end
    local alpha = Clamp01((c[4] or 0.05) * strength)
    surface.sheen:SetColorTexture(c[1] or 0, c[2] or 0, c[3] or 0, alpha)
    surface.sheen:Show()
    surface.sheenMode = mode
    surface.sheenStrength = strength
end

-- Reserved compatibility hook: the restrained style communicates state with
-- 1 px border/color changes instead of outer glow.
function UI:SetGlow(frame, color, alpha)
    return frame
end

-- Unified restrained surface: 1 px flat border, flat fill for large surfaces
-- (or a micro-gradient for compact controls), and a crisp 1 px top inner
-- highlight / inset shadow line.
function UI:ApplySurface(frame, opts)
    opts = opts or {}
    if not frame or not frame.CreateTexture then
        return frame
    end
    local surface = frame._wmSurface
    if not surface then
        surface = {
            border = frame:CreateTexture(nil, "BACKGROUND", nil, 1),
            fill = frame:CreateTexture(nil, "BACKGROUND", nil, 2),
            sheen = frame:CreateTexture(nil, "BORDER", nil, 0),
        }
        frame._wmSurface = surface
    end
    local radius = opts.radius or self.Style.radii.lg or 3
    local topOnly = opts.topOnly and true or false
    self:SetupRoundedTexture(surface.fill, radius, topOnly)
    self:SetupRoundedTexture(surface.border, radius, topOnly)
    local hasBorder = opts.border ~= false
    local borderSize = hasBorder and (tonumber(opts.borderSize) or 1) or 0
    surface.radius = radius
    surface.hasBorder = hasBorder
    surface.borderSize = borderSize
    AnchorInset(surface.border, frame, 0)
    AnchorInset(surface.fill, frame, borderSize)
    surface.sheen:ClearAllPoints()
    surface.sheen:SetPoint("TOPLEFT", frame, "TOPLEFT", radius, -1)
    surface.sheen:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -radius, -1)
    surface.sheen:SetHeight(1)
    if hasBorder then
        surface.border:Show()
    else
        surface.border:Hide()
    end
    self:SetBackdropColors(frame, opts.bg or "surfacePanel",
        hasBorder and (opts.border or "border") or false)
    if opts.innerShadow then
        local strength = opts.innerShadow == true and 1 or (tonumber(opts.innerShadow) or 1)
        self:SetSurfaceSheen(frame, "insetShadow", strength)
    else
        local highlight = opts.highlight
        if highlight == nil then
            highlight = 1
        end
        self:SetSurfaceSheen(frame, "highlight", highlight)
    end
    return frame
end

-- Border ring overlay for frames whose fill/background is covered by artwork
-- (flush edge-to-edge images). Sits above the artwork and is recolored with the
-- frame's surface border state whenever the card state changes.
function UI:ApplySurfaceBorderOverlay(frame, radius)
    if not frame or not frame.CreateTexture then
        return nil
    end
    local overlay = frame._wmBorderOverlay
    if not overlay then
        overlay = frame:CreateTexture(nil, "BORDER", nil, 2)
        overlay:SetAllPoints(frame)
        frame._wmBorderOverlay = overlay
    end
    self:SetupRoundedBorderTexture(overlay, false, radius or self.Style.radii.card or 4)
    overlay:Show()
    return overlay
end

-- Item icon quality border rule (UI_STANDARD): every item icon must show a
-- quality-colored border driven by UI.Data.QualityColor (poor gray, common white,
-- uncommon green, rare blue, epic purple, legendary orange, artifact gold,
-- heirloom cyan). Raw UI:CreateIcon holders call SetItemQuality(quality) or
-- UI:ApplyItemQualityBorder(frame, quality); item/collection buttons and cards
-- use the same Data.QualityColor tokens through their own border surfaces.
function UI:ApplyItemQualityBorder(frame, quality, opts)
    if not frame then
        return nil
    end
    opts = opts or {}
    local color = opts.color or opts.qualityColor
    if type(color) ~= "table" then
        local q = tonumber(quality)
        if q == nil then
            q = 1
        end
        local data = self.Data
        if data and type(data.QualityColor) == "function" then
            local ok, resolved = pcall(data.QualityColor, q)
            if ok and type(resolved) == "table" then
                color = resolved
            end
        end
    end
    if type(color) ~= "table" then
        if frame._wmQualityBorder then
            pcall(frame._wmQualityBorder.Hide, frame._wmQualityBorder)
        end
        frame._itemQualityColor = nil
        return nil
    end
    local radius = tonumber(opts.radius) or (self.Style.radii.card or 4)
    local overlay = frame._wmQualityBorder
    if not overlay then
        overlay = frame:CreateTexture(nil, "OVERLAY", nil, 3)
        frame._wmQualityBorder = overlay
    end
    self:SetupRoundedBorderTexture(overlay, false, radius)
    if overlay.ClearAllPoints then
        pcall(overlay.ClearAllPoints, overlay)
    end
    if overlay.SetAllPoints then
        pcall(overlay.SetAllPoints, overlay, frame)
    else
        pcall(overlay.SetPoint, overlay, "TOPLEFT", frame, "TOPLEFT", 0, 0)
        pcall(overlay.SetPoint, overlay, "BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    end
    local alpha = tonumber(opts.alpha) or tonumber(color[4]) or 0.95
    if overlay.SetVertexColor then
        pcall(overlay.SetVertexColor, overlay, color[1] or 1, color[2] or 1, color[3] or 1, alpha)
    elseif overlay.SetColorTexture then
        pcall(overlay.SetColorTexture, overlay, color[1] or 1, color[2] or 1, color[3] or 1, alpha)
    end
    if overlay.Show then
        pcall(overlay.Show, overlay)
    end
    frame._itemQualityColor = color
    return color
end

function UI:StyleWindowPanel(frame)
    if not frame then
        return frame
    end
    self:ApplySurface(frame, {
        radius = self.Style.radii.panel or 3,
        bg = "windowSurface",
        border = "windowEdge",
        -- No 1 px top highlight wash across the top edge: attached tabs cover
        -- that row, so the gradient must meet the flat panel fill seamlessly.
        highlight = 0,
    })
    return frame
end

function UI:ApplyBackdrop(frame, bgKey, borderKey, edgeSize, opts)
    if not frame then
        return frame
    end
    opts = opts or {}
    local surfaceOpts = {
        radius = opts.radius or DefaultSurfaceRadius(bgKey),
        bg = bgKey,
        border = borderKey,
        borderSize = opts.borderSize or edgeSize or 1,
        highlight = opts.highlight,
        innerShadow = opts.innerShadow,
        topOnly = opts.topOnly,
    }
    if surfaceOpts.highlight == nil and surfaceOpts.innerShadow == nil then
        if IsInsetSurface(bgKey) then
            surfaceOpts.innerShadow = 1
        else
            surfaceOpts.highlight = 1
        end
    end
    return self:ApplySurface(frame, surfaceOpts)
end

function UI:SetBackdropColors(frame, bgColor, borderColor)
    if not frame then
        return
    end
    local surface = frame._wmSurface
    if surface then
        if bgColor then
            local pair = type(bgColor) == "string" and SURFACE_GRADIENTS[bgColor]
            if pair then
                self:SetTextureGradient(surface.fill, "VERTICAL", pair[2], pair[1])
                surface.gradientActive = true
            elseif surface.gradientActive then
                -- Clear an earlier gradient state on the same layer with a
                -- same-color gradient (visually flat).
                self:SetTextureGradient(surface.fill, "VERTICAL", bgColor, bgColor)
            else
                self:SetTextureColor(surface.fill, bgColor)
            end
            surface.bg = bgColor
        end
        if borderColor ~= nil then
            if borderColor == false or not surface.hasBorder then
                surface.border:Hide()
            else
                self:SetTextureColor(surface.border, borderColor)
                surface.border:Show()
            end
            surface.borderColor = borderColor
        end
        return
    end
    if bgColor and frame.SetBackdropColor then
        local bg = self:GetColor(bgColor)
        frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    end
    if borderColor and frame.SetBackdropBorderColor then
        local border = self:GetColor(borderColor)
        frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
    end
end

function UI:ApplyCardState(frame, state)
    if not frame then
        return
    end
    local spec = self.Style.cardStates[state] or self.Style.cardStates.normal
    self:SetBackdropColors(frame, spec.bg, spec.border)
end

function UI:EstimateTextLines(text, width)
    if not text or text == "" then
        return 0
    end
    local widthUnits = math.max(8, (tonumber(width) or 860) / 6.5)
    local lines = 0
    local length = 0
    local str = tostring(text)
    local index = 1
    while index <= #str do
        local byte = str:byte(index)
        local step = 1
        local weight = 0.85
        if byte >= 240 then
            step = 4
            weight = 2.2
        elseif byte >= 224 then
            step = 3
            weight = 1.85
        elseif byte >= 192 then
            step = 2
            weight = 1.0
        end
        length = length + weight
        if length >= widthUnits then
            lines = lines + 1
            length = 0
        end
        index = index + step
    end
    if length > 0 then
        lines = lines + 1
    end
    return math.max(1, lines)
end
