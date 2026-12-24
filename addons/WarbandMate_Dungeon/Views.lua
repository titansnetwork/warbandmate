local addonName, ns = ...

local L = ns.L
local Dungeon = ns.Dungeon
local UI = WarbandMateAPI and WarbandMateAPI:GetUI() or ns.UI
local Preview = ns.Preview
local BossAvatar = ns.BossAvatar

local Views = {}
ns.Views = Views

local ReadNumber = Dungeon.ReadNumber
local ReadText = Dungeon.ReadText
local Call = Dungeon.Call

local LEFT_WIDTH = 220
local RIGHT_X = 244
local RIGHT_WIDTH = 704
local EXPANSION_CARD_WIDTH = 196
local EXPANSION_CARD_HEIGHT = 54
local EXPANSION_ROW_HEIGHT = 58
local EXPANSION_ART_WIDTH = 112
local CONTENT_WIDTH = 948
local DETAIL_MAP_WIDTH = 462
local DETAIL_SIDE_WIDTH = 231
local DETAIL_COL_GAP = 12
local DETAIL_MIDDLE_X = DETAIL_MAP_WIDTH + DETAIL_COL_GAP
local DETAIL_RIGHT_X = DETAIL_MIDDLE_X + DETAIL_SIDE_WIDTH + DETAIL_COL_GAP
local DETAIL_BOSS_RIGHT_INSET = CONTENT_WIDTH - DETAIL_MIDDLE_X - DETAIL_SIDE_WIDTH
local DETAIL_LIST_ROW_WIDTH = DETAIL_SIDE_WIDTH - 12
local MAP_AREA_WIDTH = DETAIL_MAP_WIDTH
local MAP_DEFAULT_HEIGHT = 240
local MAP_FOOTER_GAP = 6
local MAP_FOOTER_HEIGHT = 22
local MAP_PANEL_BOTTOM_PAD = 8
local MAP_FOOTER_OVERLAY_THRESHOLD = 420
local MAP_FOOTER_INSET = 8
local MAP_WORLD_BUTTON_WIDTH = 96
local ACTION_PANEL_HEIGHT = 42
local HEADER_TOOLBAR_HEIGHT = 36
local HEADER_CONTENT_TOP = 44
local DETAIL_HEADER_BUTTONS_X = 356
local DETAIL_HEADER_SYNC_X = 716
local BOSS_PIN_SIZE = 32
local function StyleTexture(name)
    if UI and type(UI.GetStyleTexture) == "function" then
        return UI:GetStyleTexture(name)
    end
    return nil
end

local DEFAULT_ITEM_ICON = StyleTexture("official.defaultItemIcon")

local ROUTE = {
    markerTexture = StyleTexture("marker.routeNavArrow"),
    startTexture = StyleTexture("marker.waypointGlow"),
    markerSize = 16,
    startSize = 10,
    arrowSize = 13,
    trailLength = 12,
    trailWidth = 2.4,
    trailSegments = 4,
    animSpeed = 90,
    lineWidth = 2.4,
    activeWidth = 3,
    dimWidth = 1.8,
    outline = 1.6,
    outlineAlpha = 0.62,
    stepColors = {
        { 0.16, 0.72, 1.00 },
        { 0.78, 0.44, 1.00 },
        { 1.00, 0.40, 0.32 },
        { 1.00, 0.76, 0.20 },
        { 0.30, 0.92, 0.60 },
        { 1.00, 0.52, 0.78 },
        { 0.05, 0.62, 0.42 },
        { 0.95, 0.50, 0.12 },
        { 0.22, 0.42, 0.95 },
        { 0.90, 0.20, 0.65 },
        { 0.72, 0.90, 0.22 },
        { 0.10, 0.82, 0.78 },
    },
}

local function HsvRouteColor(hue, saturation, value)
    hue = (hue % 1) * 6
    local chroma = value * saturation
    local x = chroma * (1 - math.abs((hue % 2) - 1))
    local m = value - chroma
    local r, g, b = 0, 0, 0
    if hue < 1 then
        r, g, b = chroma, x, 0
    elseif hue < 2 then
        r, g, b = x, chroma, 0
    elseif hue < 3 then
        r, g, b = 0, chroma, x
    elseif hue < 4 then
        r, g, b = 0, x, chroma
    elseif hue < 5 then
        r, g, b = x, 0, chroma
    else
        r, g, b = chroma, 0, x
    end
    return r + m, g + m, b + m
end

local function RouteStepColor(index)
    local numeric = math.max(1, math.floor(tonumber(index) or 1))
    local colors = ROUTE.stepColors
    if numeric <= #colors then
        local color = colors[numeric]
        return color[1], color[2], color[3]
    end
    -- Spread extra bosses beyond the fixed 12-color wheel by golden angle and
    -- alternate saturation so later steps never clone the first wheel exactly.
    local extra = numeric - #colors
    local hue = (0.56 + (extra - 1) * 0.61803398875) % 1
    local saturation = (extra % 2 == 1) and 0.78 or 0.66
    local value = (extra % 2 == 1) and 0.98 or 0.90
    return HsvRouteColor(hue, saturation, value)
end

Views.GetRouteStepColor = RouteStepColor

local function MapRect(panel)
    local rect = panel and panel.mapRect
    if type(rect) == "table" and type(rect.width) == "number" and type(rect.height) == "number"
        and rect.width > 0 and rect.height > 0 then
        return rect
    end
    return { x = 0, y = 0, width = MAP_AREA_WIDTH, height = MAP_DEFAULT_HEIGHT }
end

local function MapPoint(panel, x, y)
    local rect = MapRect(panel)
    return rect.x + x * rect.width, -(rect.y + y * rect.height)
end
local function ExpansionArtSpec(expansion)
    local Data = UI and UI.Data
    if not Data then
        return nil
    end
    local candidates = {}
    if type(expansion) == "table" then
        local tier = tonumber(expansion.tier or expansion.key)
        if tier then
            candidates[#candidates + 1] = math.max(0, tier - 1)
        end
        if type(expansion.name) == "string" and expansion.name ~= "" then
            candidates[#candidates + 1] = expansion.name
        end
    elseif type(expansion) == "number" or type(expansion) == "string" then
        candidates[1] = expansion
    end
    for _, candidate in ipairs(candidates) do
        if type(Data.ExpansionArt) == "function" then
            local ok, icon = pcall(Data.ExpansionArt, candidate)
            if ok and icon then
                return icon
            end
        end
        if type(Data.ExpansionIcon) == "function" then
            local ok, icon = pcall(Data.ExpansionIcon, candidate)
            if ok and icon then
                return icon
            end
        end
    end
    return nil
end

local function Atan2(y, x)
    if type(math.atan2) == "function" then
        return math.atan2(y, x)
    end
    if x > 0 then
        return math.atan(y / x)
    elseif x < 0 and y >= 0 then
        return math.atan(y / x) + math.pi
    elseif x < 0 and y < 0 then
        return math.atan(y / x) - math.pi
    elseif x == 0 and y > 0 then
        return math.pi / 2
    elseif x == 0 and y < 0 then
        return -math.pi / 2
    end
    return 0
end

local function SetText(label, text)
    if label and type(label.SetText) == "function" then
        pcall(label.SetText, label, tostring(text or ""))
    end
end

local function SetShown(frame, shown)
    if not frame then
        return
    end
    if type(frame.SetShown) == "function" then
        pcall(frame.SetShown, frame, shown and true or false)
    elseif shown and type(frame.Show) == "function" then
        pcall(frame.Show, frame)
    elseif not shown and type(frame.Hide) == "function" then
        pcall(frame.Hide, frame)
    end
end

local function IsNativeRouteLine(line)
    return line and type(line.SetStartPoint) == "function"
        and type(line.SetEndPoint) == "function"
        and type(line.SetThickness) == "function"
end

local function CreateRouteLineObject(parent, layer, sublevel)
    if parent and type(parent.CreateLine) == "function" then
        local ok, line = pcall(parent.CreateLine, parent, nil, layer or "OVERLAY", nil, sublevel or 0)
        if ok and IsNativeRouteLine(line) then
            if type(line.SetHitRectThickness) == "function" then
                pcall(line.SetHitRectThickness, line, 0)
            end
            return line, true
        end
    end
    if parent and type(parent.CreateTexture) == "function" then
        local ok, texture = pcall(parent.CreateTexture, parent, nil, layer or "OVERLAY", nil, sublevel or 0)
        if ok and texture then
            return texture, false
        end
    end
    return nil, false
end

local function SetRouteLineColor(line, red, green, blue, alpha)
    if not line then
        return
    end
    if type(line.SetColorTexture) == "function" then
        pcall(line.SetColorTexture, line, red, green, blue, alpha)
    elseif type(line.SetVertexColor) == "function" then
        pcall(line.SetVertexColor, line, red, green, blue, alpha)
    end
end

local function DrawNativeRouteLine(line, parent, x1, y1, x2, y2,
    width, red, green, blue, alpha)
    if not IsNativeRouteLine(line) or not parent then
        return false
    end
    if type(line.ClearAllPoints) == "function" then
        pcall(line.ClearAllPoints, line)
    end
    pcall(line.SetThickness, line, math.max(0.5, tonumber(width) or 2))
    if type(line.SetHitRectThickness) == "function" then
        pcall(line.SetHitRectThickness, line, 0)
    end
    SetRouteLineColor(line, red, green, blue, alpha)
    local okStart = pcall(line.SetStartPoint, line, "TOPLEFT", parent, x1, y1)
    local okEnd = pcall(line.SetEndPoint, line, "TOPLEFT", parent, x2, y2)
    if not okStart or not okEnd then
        return false
    end
    SetShown(line, true)
    return true
end

local function DrawTextureRouteLine(texture, parent, x1, y1, x2, y2,
    width, red, green, blue, alpha)
    if not texture or not parent then
        return false
    end
    local dx, dy = x2 - x1, y2 - y1
    local length = math.sqrt(dx * dx + dy * dy)
    if length <= 0.5 then
        return false
    end
    width = tonumber(width) or 2
    if type(texture.ClearAllPoints) == "function" then
        pcall(texture.ClearAllPoints, texture)
    end
    pcall(texture.SetSize, texture, length + width, width)
    SetRouteLineColor(texture, red, green, blue, alpha)
    pcall(texture.SetPoint, texture, "CENTER", parent, "TOPLEFT",
        (x1 + x2) * 0.5, (y1 + y2) * 0.5)
    if type(texture.SetRotation) == "function" then
        pcall(texture.SetRotation, texture, Atan2(dy, dx))
    end
    SetShown(texture, true)
    return true
end

local function StyleText(UIObject, label, kind)
    if UIObject and type(UIObject.StyleText) == "function" then
        pcall(UIObject.StyleText, UIObject, label, kind)
    end
end

local function GetColor(kind, fallback)
    if UI and type(UI.GetColor) == "function" then
        local ok, color = pcall(UI.GetColor, UI, kind)
        if ok and type(color) == "table" and color[1] then
            return color
        end
    end
    return fallback or { 0.8, 0.8, 0.8, 1 }
end

local function BossIconSpec(boss)
    return BossAvatar.GetBossIconSpec(boss)
end

local function InstanceIconSpec(instance)
    local media = instance and Dungeon:GetInstanceMedia(instance) or nil
    local icon = media and (media.button or media.lore or media.background) or nil
    if type(icon) == "number" and icon > 0 then
        return { kind = "texture", path = icon }
    elseif type(icon) == "string" and icon ~= "" then
        return { kind = "texture", path = icon }
    end
    return nil
end

local CATALOG_ARTWORK = (UI and UI.Style and UI.Style.artwork) or {}
local CATALOG_FADE_MASK = CATALOG_ARTWORK.catalogFade
    or CATALOG_ARTWORK.fadeDiagonalCard
    or CATALOG_ARTWORK.fadeDiagonal
local CATALOG_SCRIM_MASK = CATALOG_ARTWORK.catalogScrim
    or CATALOG_ARTWORK.scrimDiagonalCard
    or CATALOG_ARTWORK.scrimDiagonal
local CATALOG_ROW_HEIGHT = 84
local CATALOG_CARD_WIDTH = 680
local CATALOG_CARD_HEIGHT = 78
local CATALOG_CARD_PAD = 12
local CATALOG_CARD_Y = -3
local CATALOG_ART_WIDTH = 220
local CATALOG_ART_HEIGHT = CATALOG_CARD_HEIGHT
local CATALOG_TEXT_X_ART = 36
local CATALOG_TYPE_ICON_X = CATALOG_CARD_PAD
local CATALOG_TYPE_ICON_SIZE = 20
local CATALOG_TYPE_FALLBACK_X = 78
local CATALOG_TITLE_Y = -12
local CATALOG_TYPE_ICON_Y = -12
local CATALOG_TYPE_LABEL_Y = -12
local CATALOG_COLLECTION_WIDTH = 90
local CATALOG_COLLECTION_Y = -12
local CATALOG_DIFF_WIDTH = Dungeon.DIFFICULTY_BUTTON_WIDTH or 80
local CATALOG_DIFF_HEIGHT = Dungeon.DIFFICULTY_BUTTON_HEIGHT or 22
local CATALOG_DIFF_GAP = Dungeon.DIFFICULTY_BUTTON_GAP or 4
local CATALOG_BOSS_BAR_RIGHT = -CATALOG_CARD_PAD
local CATALOG_BOSS_BAR_BOTTOM = CATALOG_CARD_PAD
local CATALOG_BOSS_BAR_HEIGHT = 24
local CATALOG_DIFF_BOTTOM = CATALOG_BOSS_BAR_BOTTOM
    + math.floor((CATALOG_BOSS_BAR_HEIGHT - CATALOG_DIFF_HEIGHT) / 2 + 0.5)
local CATALOG_BOSS_BAR_PAD_X = 0
local CATALOG_BOSS_SLOT = 24
local CATALOG_BOSS_GAP = 4
local CATALOG_BOSS_MAX_VISIBLE = 10
local CATALOG_BOSS_OVERFLOW_SLOT = CATALOG_BOSS_MAX_VISIBLE + 1
-- EJ buttonImage1 is a 2:1 sheet (256x128 or 512x256) whose usable artwork
-- sits in the top-left 174x96 region (Blizzard's EncounterInstanceButtonTemplate
-- texcoords). The normalized region aspect is 0.68359375 * 2 / 0.7421875.
local CATALOG_BUTTON_ART_CROP = { 0, 0.68359375, 0, 0.7421875 }
local CATALOG_BUTTON_ART_ASPECT = (0.68359375 * 2) / 0.7421875

local function RequestRefresh()
    if WarbandMateAPI and type(WarbandMateAPI.RequestRefresh) == "function" then
        pcall(WarbandMateAPI.RequestRefresh, WarbandMateAPI)
    end
end

local function OpenSubtab(ctx, key)
    local module = ctx and ctx.module
    local ready = module and module._subtabFrames and module._subtabFrames[key]
    if not ready and module and UI and type(UI.OpenTab) == "function" then
        pcall(UI.OpenTab, UI, module.id)
        ready = module._subtabFrames and module._subtabFrames[key]
    end
    if UI and type(UI.ShowModuleSubtab) == "function" and module and ready then
        pcall(UI.ShowModuleSubtab, UI, module, key)
        return true
    end
    if UI and type(UI.OpenSubtab) == "function" then
        pcall(UI.OpenSubtab, UI, key)
        return true
    end
    RequestRefresh()
    return false
end

Views.OpenSubtab = OpenSubtab

local function FormatReset(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    if seconds <= 0 then
        return ""
    end
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    if days > 0 then
        if ns.isZh then
            return string.format("%d天 %d小时", days, hours)
        end
        return string.format("%dd %dh", days, hours)
    elseif hours > 0 then
        if ns.isZh then
            return string.format("%d小时 %d分钟", hours, minutes)
        end
        return string.format("%dh %dm", hours, minutes)
    elseif minutes > 0 then
        return ns.isZh and string.format("%d分钟", minutes) or string.format("%dm", minutes)
    end
    return ns.isZh and string.format("%d秒", seconds) or string.format("%ds", seconds)
end

local function KindLabel(instance)
    if instance and instance.isRaid then
        return L.WM_DG_KIND_RAID
    elseif instance and instance.kind == "delve" then
        return L.WM_DG_KIND_DELVE
    end
    return L.WM_DG_KIND_DUNGEON
end

local function FloorList(instance)
    if type(instance) ~= "table" or type(instance.floors) ~= "table" then
        return {}
    end
    return instance.floors
end

local function FindFloor(instance, mapID)
    for _, floor in ipairs(FloorList(instance)) do
        if floor.mapID == mapID then
            return floor
        end
    end
    return nil
end

local function GetFocusBoss(instance, focus)
    if type(instance) ~= "table" or type(instance.bosses) ~= "table" then
        return nil
    end
    return instance.bosses[focus]
end

-- Catalog browser -------------------------------------------------------------

function Views.CreateCatalog(page, ctx)
    Dungeon:EnsureCatalog()
    local instances = Dungeon:GetInstances() or {}
    local expansions = Dungeon:GetExpansions() or {}
    local panel = {
        ctx = ctx,
        searchText = "",
        expansionFilter = "all",
        lockouts = {},
    }
    Dungeon:RequestLockoutRefresh()

    local selectedInstance = Dungeon:GetSelectedInstance(ctx.module)
    if selectedInstance and selectedInstance.expansionKey then
        panel.expansionFilter = selectedInstance.expansionKey
    elseif expansions[1] then
        panel.expansionFilter = expansions[1].key
    end

    local expansionTitle = UI:CreateLabel(page, {
        kind = "muted",
        text = L.WM_DG_EXPANSIONS_TITLE,
        x = 0,
        y = -6,
        width = LEFT_WIDTH,
        wrap = false,
    })
    panel.expansionTitle = expansionTitle

    panel.leftPanel = UI:CreatePanel(page, {
        variant = "transparent",
        width = LEFT_WIDTH,
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 0, -32 },
            { "BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0 },
        },
    })

    local search = UI:CreateSearchBox(page, {
        x = 624,
        y = 0,
        width = 300,
        height = 24,
        placeholder = L.WM_DG_SEARCH_PLACEHOLDER,
        onChange = function(text)
            panel.searchText = text or ""
            panel:Refresh()
        end,
    })
    panel.search = search

    panel.countLabel = UI:CreateLabel(page, {
        kind = "muted",
        text = "",
        x = RIGHT_X,
        y = -6,
        width = 360,
        wrap = false,
    })

    local function InstanceMatches(instance, expansionKey, search)
        -- Search is intentionally global across expansions; the expansion rail
        -- only scopes browsing when the search box is empty.
        if search == "" and expansionKey ~= "all" and instance.expansionKey ~= expansionKey then
            return false
        end
        if search ~= "" then
            local haystack = string.lower((instance.name or "") .. " " .. (instance.expansion or ""))
            if not haystack:find(search, 1, true) then
                return false
            end
        end
        return true
    end

    local function ExpansionCounts()
        local counts, total = {}, 0
        for _, instance in ipairs(instances) do
            total = total + 1
            local key = instance.expansionKey or "all"
            counts[key] = (counts[key] or 0) + 1
        end
        return counts, total
    end

    function panel:OpenInstance(instance, difficultyKey)
        if not instance then
            return
        end
        if difficultyKey and type(Dungeon.SetSelectedDifficulty) == "function" then
            Dungeon:SetSelectedDifficulty(ctx.module, instance, difficultyKey)
        end
        Dungeon:SetSelectedInstance(ctx.module, instance.id)
        local opener = Views.OpenSubtab or OpenSubtab
        opener(ctx, "dungeon.route")
        RequestRefresh()
    end

    local function StyleExpansionRow(row, selected)
        row._wmSelected = selected and true or false
        if row.card then
            row.card:SetState(row._wmSelected and "selected"
                or (row._wmHovered and "hover" or "normal"))
        end
    end

    panel.expansionList = UI:CreateList(panel.leftPanel, {
        rowHeight = EXPANSION_ROW_HEIGHT,
        rowWidth = EXPANSION_CARD_WIDTH,
        rightInset = 24,
        rowBackground = false,
        name = "dungeonExpansionList",
        onSelect = function(entry)
            if panel.syncingSelection or not entry then
                return
            end
            local value = entry.value or "all"
            if panel.expansionFilter == value then
                panel.expansionFilter = "all"
            else
                panel.expansionFilter = value
            end
            panel:Refresh()
        end,
        onBind = function(row, entry)
            if not row.card then
                row.card = UI:CreateArtworkCard(row, {
                    width = EXPANSION_CARD_WIDTH,
                    height = EXPANSION_CARD_HEIGHT,
                    x = 0,
                    y = -2,
                    artPoint = "RIGHT",
                    artWidth = EXPANSION_ART_WIDTH,
                    titleX = 12,
                    rightPadding = 10,
                    metaWidth = 24,
                    metaGap = 4,
                })
                row:HookScript("OnEnter", function(activeRow)
                    activeRow._wmHovered = true
                    StyleExpansionRow(activeRow, activeRow._wmSelected)
                end)
                row:HookScript("OnLeave", function(activeRow)
                    activeRow._wmHovered = false
                    StyleExpansionRow(activeRow, activeRow._wmSelected)
                end)
            end
            row.entry = entry
            local selected = entry and panel.expansionFilter == entry.value
            StyleExpansionRow(row, selected)
            row.card:SetArtwork(entry and entry.icon or nil)
            row.card:SetContent(entry and entry.text or "", entry and entry.ordinal or "")
        end,
    })

    panel.listPanel = UI:CreatePanel(page, {
        variant = "transparent",
        width = RIGHT_WIDTH,
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", RIGHT_X, -32 },
            { "BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0 },
        },
    })

    local function RefreshCardState(row)
        local card = row and row.card
        if not card then
            return
        end
        local hovered = row._wmRowHovered or row._wmAvatarHovered or row._wmBadgeHovered
        local bgKey = hovered and "surfaceHover" or "surfacePanel"
        local borderKey = hovered and "borderStrong" or "border"
        UI:SetBackdropColors(card, bgKey, borderKey)
        if row.cardBorder then
            UI:SetTextureColor(row.cardBorder, borderKey)
        end
        if row.photoScrim then
            UI:SetTextureColor(row.photoScrim, bgKey)
        end
    end

    local function MeasureBadgeText(text)
        if UI and type(UI.MeasureText) == "function" then
            local ok, width = pcall(UI.MeasureText, UI, text, "label")
            if ok and type(width) == "number" and width > 0 then
                return width
            end
        end
        return math.max(20, #tostring(text or "") * 6)
    end

    local function BuildDifficultyTooltip(status, collectionText, ruleText)
        if not status then
            return nil
        end
        local stateText
        if status.locked then
            stateText = status.resetSeconds and string.format(
                L.WM_DG_TOOLBAR_DIFF_STATUS_LOCKED_FMT, FormatReset(status.resetSeconds))
                or L.WM_DG_DIFF_STATE_LOCKED
        elseif status.repeatable then
            stateText = L.WM_DG_DIFF_STATE_REPEAT
        else
            stateText = L.WM_DG_DIFF_STATE_OPEN
        end
        local lines = { stateText }
        if type(ruleText) == "string" and ruleText ~= "" then
            lines[#lines + 1] = string.format(L.WM_DG_CD_RULE_FMT, ruleText)
        end
        if type(collectionText) == "string" and collectionText ~= "" then
            lines[#lines + 1] = collectionText
        end
        return {
            title = tostring(status.label or status.key or ""),
            description = table.concat(lines, "\n"),
            footer = L.WM_DG_BADGE_CLICK_HINT,
            width = 260,
        }
    end

    local function EnsureDifficultyBadge(row, index)
        row.difficultyBadges = row.difficultyBadges or {}
        local badge = row.difficultyBadges[index]
        if badge then
            return badge
        end
        badge = UI:CreateDifficultyButton(row.card, {
            width = CATALOG_DIFF_WIDTH,
            height = CATALOG_DIFF_HEIGHT,
            point = "BOTTOMLEFT",
            relativePoint = "BOTTOMLEFT",
            x = CATALOG_CARD_PAD,
            y = CATALOG_DIFF_BOTTOM,
            onClick = function(clicked)
                local activeRow = clicked._row
                local entry = activeRow and activeRow.entry
                if entry and entry.instance then
                    panel:OpenInstance(entry.instance, clicked._difficultyKey)
                end
            end,
        })
        badge._row = row
        badge:HookScript("OnEnter", function(clicked)
            local activeRow = clicked._row
            if activeRow then
                activeRow._wmBadgeHovered = true
                RefreshCardState(activeRow)
            end
        end)
        badge:HookScript("OnLeave", function(clicked)
            local activeRow = clicked._row
            if activeRow then
                activeRow._wmBadgeHovered = false
                RefreshCardState(activeRow)
            end
        end)
        row.difficultyBadges[index] = badge
        return badge
    end

    local function EnsureBossSlot(row, index)
        row.bossSlots = row.bossSlots or {}
        local slot = row.bossSlots[index]
        if slot then
            return slot
        end
        slot = UI:CreatePanel(row.bossBar, {
            variant = "transparent",
            plain = true,
            width = CATALOG_BOSS_SLOT,
            height = CATALOG_BOSS_SLOT,
        })
        slot._row = row
        slot._hovered = false
        slot.avatar = BossAvatar.Create(slot, {
            size = CATALOG_BOSS_SLOT,
            point = "CENTER",
            relativePoint = "CENTER",
        })
        -- Backwards-compatible aliases for callers/tests that inspected the
        -- previous flat slot textures.
        slot.ring = slot.avatar.ring
        slot.ringMask = slot.avatar.ringMask
        slot.background = slot.avatar.background
        slot.backgroundMask = slot.avatar.backgroundMask
        slot.iconTexture = slot.avatar.iconTexture
        slot.iconMask = slot.avatar.iconMask
        slot.killMark = slot.avatar.killMark
        slot.overflowLabel = UI:CreateLabel(slot.avatar, {
            kind = "bodyStrong",
            text = "+",
            point = "CENTER",
            relativePoint = "CENTER",
            width = CATALOG_BOSS_SLOT,
            align = "center",
            wrap = false,
            layer = "OVERLAY",
            color = "value",
        })
        if slot.overflowLabel.SetJustifyV then
            pcall(slot.overflowLabel.SetJustifyV, slot.overflowLabel, "MIDDLE")
        end
        SetShown(slot.overflowLabel, false)
        if slot.EnableMouse then
            pcall(slot.EnableMouse, slot, true)
        end
        slot:SetScript("OnMouseUp", function(clicked, button)
            if button and button ~= "LeftButton" then
                return
            end
            local activeRow = clicked._row
            local entry = activeRow and activeRow.entry
            if entry and entry.instance then
                panel:OpenInstance(entry.instance)
            end
        end)
        slot:HookScript("OnEnter", function(clicked)
            clicked._hovered = true
            if clicked.avatar then
                clicked.avatar:SetHovered(true)
            end
            local activeRow = clicked._row
            if activeRow then
                activeRow._wmAvatarHovered = true
                RefreshCardState(activeRow)
            end
        end)
        slot:HookScript("OnLeave", function(clicked)
            clicked._hovered = false
            if clicked.avatar then
                clicked.avatar:SetHovered(false)
            end
            local activeRow = clicked._row
            if activeRow then
                activeRow._wmAvatarHovered = false
                RefreshCardState(activeRow)
            end
        end)
        if UI and type(UI.AttachTooltip) == "function" then
            pcall(UI.AttachTooltip, UI, slot, function()
                if slot._overflow then
                    local remaining = tonumber(slot._overflowCount) or 0
                    return {
                        title = tostring(L.WM_DG_BOSS_OVERFLOW_TITLE or ""),
                        description = string.format(L.WM_DG_BOSS_OVERFLOW_FMT or "%d", remaining),
                        width = 260,
                    }
                end
                local boss = slot._boss
                if not boss then
                    return nil
                end
                local media = Dungeon:GetBossMedia(boss)
                local description = media and media.description
                if type(description) ~= "string" or description == "" then
                    description = L.WM_DG_BOSS_NO_INTRO
                end
                local title = boss.name
                if (type(title) ~= "string" or title == "") and media then
                    title = media.name
                end
                local stateText = slot._killed and L.WM_DG_STATUS_KILLED
                    or L.WM_DG_STATUS_NOT_DEFEATED
                return {
                    title = tostring(title or ""),
                    description = string.format(L.WM_DG_BOSS_STATE_FMT, stateText) .. "\n" .. description,
                    width = 340,
                }
            end)
        end
        row.bossSlots[index] = slot
        return slot
    end

    panel.listView = UI:CreateList(panel.listPanel, {
        virtual = true,
        overscan = 0,
        rowHeight = CATALOG_ROW_HEIGHT,
        rowWidth = CATALOG_CARD_WIDTH,
        rightInset = 24,
        rowBackground = false,
        emptyText = L.WM_DG_EMPTY_FILTER,
        name = "dungeonInstanceList",
        onSelect = function(entry)
            if entry and entry.instance then
                panel:OpenInstance(entry.instance)
            end
        end,
        onBind = function(row, entry)
            if not row.card then
                row.card = UI:CreatePanel(row, {
                    variant = "card",
                    width = CATALOG_CARD_WIDTH,
                    height = CATALOG_CARD_HEIGHT,
                    x = 0,
                    y = CATALOG_CARD_Y,
                })
                -- Full-bleed artwork background on the right, flush to the card
                -- edges, cover-cropped (no deformation), rounded-card clip and
                -- diagonal bottom-left -> top-right opacity fade with a
                -- background-colored scrim so the art blends into the surface.
                row.photo = UI:CreateTextureRegion(row.card, nil, "BORDER", nil, 1)
                row.photo:SetPoint("TOPRIGHT", row.card, "TOPRIGHT", 0, 0)
                row.photo:SetSize(CATALOG_ART_WIDTH, CATALOG_ART_HEIGHT)
                row.photoMask = UI:ApplyTextureMask(row.card, row.photo, CATALOG_FADE_MASK)
                if type(row.photo.SetVertexColor) == "function" then
                    pcall(row.photo.SetVertexColor, row.photo, 0.92, 0.88, 0.82, 1)
                end
                row.photoScrim = UI:CreateTextureRegion(row.card, nil, "BORDER", nil, 2)
                row.photoScrim:SetPoint("TOPRIGHT", row.card, "TOPRIGHT", 0, 0)
                row.photoScrim:SetSize(CATALOG_ART_WIDTH, CATALOG_ART_HEIGHT)
                if CATALOG_SCRIM_MASK and type(row.photoScrim.SetTexture) == "function" then
                    pcall(row.photoScrim.SetTexture, row.photoScrim, CATALOG_SCRIM_MASK)
                end
                UI:SetTextureColor(row.photoScrim, "surfacePanel")
                row.cardBorder = UI:ApplySurfaceBorderOverlay(row.card, UI.Style.radii.card or 4)
                if row.cardBorder then
                    UI:SetTextureColor(row.cardBorder, "border")
                end
                row.bossBar = UI:CreatePanel(row.card, {
                    variant = "transparent",
                    plain = true,
                    width = 10,
                    height = CATALOG_BOSS_BAR_HEIGHT,
                    point = "BOTTOMRIGHT",
                    relativePoint = "BOTTOMRIGHT",
                    x = CATALOG_BOSS_BAR_RIGHT,
                    y = CATALOG_BOSS_BAR_BOTTOM,
                })
                row.typeIcon = UI:CreateIcon(row.card, {
                    size = CATALOG_TYPE_ICON_SIZE,
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = CATALOG_TYPE_ICON_X,
                    y = CATALOG_TYPE_ICON_Y,
                })
                row.typeLabel = UI:CreateLabel(row.card, {
                    kind = "body",
                    color = "muted",
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = CATALOG_TYPE_ICON_X,
                    y = CATALOG_TYPE_LABEL_Y,
                    width = 58,
                    wrap = false,
                })
                SetShown(row.typeLabel, false)
                if UI and type(UI.AttachTooltip) == "function" then
                    pcall(UI.AttachTooltip, UI, row.typeIcon, function()
                        local active = row.entry
                        if not active or not active.instance then
                            return nil
                        end
                        return {
                            title = KindLabel(active.instance),
                            description = "",
                            width = 200,
                        }
                    end)
                end
                row.nameLabel = UI:CreateLabel(row.card, {
                    kind = "pageTitle",
                    color = "text",
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = CATALOG_TEXT_X_ART,
                    y = CATALOG_TITLE_Y,
                    width = 300,
                    wrap = false,
                })
                if row.nameLabel.SetShadowColor then
                    pcall(row.nameLabel.SetShadowColor, row.nameLabel, 0, 0, 0, 0.85)
                end
                if row.nameLabel.SetShadowOffset then
                    pcall(row.nameLabel.SetShadowOffset, row.nameLabel, 1, -1)
                end
                row.collectionLabel = UI:CreateLabel(row.card, {
                    kind = "value",
                    color = "muted",
                    text = "",
                    point = "TOPRIGHT",
                    relativePoint = "TOPRIGHT",
                    x = -CATALOG_CARD_PAD,
                    y = CATALOG_COLLECTION_Y,
                    width = CATALOG_COLLECTION_WIDTH,
                    align = "right",
                    wrap = false,
                })
                SetShown(row.collectionLabel, false)
                if row.HookScript then
                    row:HookScript("OnEnter", function(clicked)
                        clicked._wmRowHovered = true
                        RefreshCardState(clicked)
                    end)
                    row:HookScript("OnLeave", function(clicked)
                        clicked._wmRowHovered = false
                        RefreshCardState(clicked)
                    end)
                end
                if UI and type(UI.AttachTooltip) == "function" then
                    pcall(UI.AttachTooltip, UI, row, function()
                        local active = row.entry
                        if not active or not active.instance then
                            return nil
                        end
                        local snapshot = active.lockout
                            or Dungeon:GetInstanceLockoutSnapshot(active.instance, panel.lockouts)
                        local lines = {}
                        for _, status in ipairs(snapshot and snapshot.statuses or {}) do
                            local text
                            if status.locked then
                                text = status.resetSeconds and string.format(
                                    L.WM_DG_TOOLBAR_DIFF_STATUS_LOCKED_FMT,
                                    FormatReset(status.resetSeconds)) or L.WM_DG_LOCKED_SHORT
                            elseif status.repeatable then
                                text = L.WM_DG_TOOLBAR_DIFF_STATUS_REPEAT
                            else
                                text = L.WM_DG_TOOLBAR_DIFF_STATUS_OPEN
                            end
                            lines[#lines + 1] = string.format(
                                L.WM_DG_DIFF_LINE_FMT, status.label or status.key or "", text)
                        end
                        local tooltip = {
                            title = active.instance.name or "",
                            description = table.concat(lines, "\n"),
                        }
                        local media = Dungeon:GetInstanceMedia(active.instance)
                        if media and media.button then
                            tooltip.preview = { icon = media.button, size = 30 }
                        end
                        return tooltip
                    end)
                end
            end
            row.entry = entry
            row._wmRowHovered = false
            row._wmAvatarHovered = false
            row._wmBadgeHovered = false
            RefreshCardState(row)
            local entryInstance = entry and entry.instance
            if not entryInstance then
                UI:SetArtworkTexture(row.photo, nil)
                SetShown(row.photo, false)
                SetShown(row.photoScrim, false)
                SetShown(row.bossBar, false)
                SetShown(row.typeIcon, false)
                SetShown(row.typeLabel, false)
                SetText(row.nameLabel, "")
                SetText(row.collectionLabel, "")
                SetShown(row.collectionLabel, false)
                row.collectionCollected, row.collectionTotal = 0, 0
                for index = 1, #(row.difficultyBadges or {}) do
                    row.difficultyBadges[index]._status = nil
                    SetShown(row.difficultyBadges[index], false)
                end
                for index = 1, #(row.bossSlots or {}) do
                    row.bossSlots[index]._boss = nil
                    SetShown(row.bossSlots[index], false)
                end
                return
            end
            local instance = entryInstance
            local media = Dungeon:GetInstanceMedia(instance)
            local artSpec, artOpts
            if media and media.button then
                -- EJ buttonImage1 sheet: crop the official 174x96 art region,
                -- then cover-fit so the aspect ratio never distorts.
                artSpec = media.button
                artOpts = {
                    sourceAspect = CATALOG_BUTTON_ART_ASPECT,
                    baseTexCoord = CATALOG_BUTTON_ART_CROP,
                    targetWidth = CATALOG_ART_WIDTH,
                    targetHeight = CATALOG_ART_HEIGHT,
                }
            elseif media and (media.background or media.lore) then
                artSpec = media.background or media.lore
                artOpts = {
                    sourceAspect = 1,
                    targetWidth = CATALOG_ART_WIDTH,
                    targetHeight = CATALOG_ART_HEIGHT,
                }
            end
            local artShown = false
            if artSpec then
                artShown = UI:SetArtworkTexture(row.photo, artSpec, artOpts) and true or false
            else
                UI:SetArtworkTexture(row.photo, nil)
            end
            SetShown(row.photo, artShown)
            SetShown(row.photoScrim, artShown)

            local collectionCollected, collectionTotal = 0, 0
            if type(Dungeon.GetInstanceCollectionStats) == "function" then
                local okCollection, valueCollected, valueTotal = pcall(
                    Dungeon.GetInstanceCollectionStats, Dungeon, instance)
                if okCollection then
                    collectionCollected = tonumber(valueCollected) or 0
                    collectionTotal = tonumber(valueTotal) or 0
                end
            end
            row.collectionCollected, row.collectionTotal = collectionCollected, collectionTotal
            if collectionTotal > 0 then
                SetText(row.collectionLabel,
                    string.format("%d/%d", collectionCollected, collectionTotal))
                UI:SetTextColor(row.collectionLabel,
                    collectionCollected >= collectionTotal and "good" or "muted")
            else
                SetText(row.collectionLabel, string.format("%d/%d", math.max(0, collectionCollected), 0))
                UI:SetTextColor(row.collectionLabel, "muted")
            end
            SetShown(row.collectionLabel, true)

            local kindPath = instance.isRaid and StyleTexture("official.mapRaid")
                or StyleTexture("official.mapDungeon")
            local typeIconShown = row.typeIcon:SetIcon({ kind = "texture", path = kindPath }) and true or false
            SetShown(row.typeIcon, typeIconShown)
            SetText(row.typeLabel, KindLabel(instance))
            SetShown(row.typeLabel, not typeIconShown)
            local contentX = typeIconShown and CATALOG_TEXT_X_ART or CATALOG_TYPE_FALLBACK_X

            local bossList = instance.bosses or {}
            if entry.killSummary == nil and #bossList > 0 and ctx and ctx.module then
                entry.killSummary = Dungeon:GetCatalogBossKillSummary(ctx.module, instance,
                    panel.lockouts)
            end
            local visibleBosses = math.min(#bossList, CATALOG_BOSS_MAX_VISIBLE)
            local overflowCount = math.max(0, #bossList - visibleBosses)
            local hasOverflow = visibleBosses > 0 and overflowCount > 0
            local bossBarShown = visibleBosses > 0
            local bossBarWidth = 0
            if bossBarShown then
                local slotCount = visibleBosses + (hasOverflow and 1 or 0)
                bossBarWidth = CATALOG_BOSS_BAR_PAD_X * 2 + slotCount * CATALOG_BOSS_SLOT
                    + math.max(0, slotCount - 1) * CATALOG_BOSS_GAP
            end
            SetShown(row.bossBar, bossBarShown)
            if row.bossBar.ClearAllPoints then
                pcall(row.bossBar.ClearAllPoints, row.bossBar)
            end
            if row.bossBar.SetPoint then
                pcall(row.bossBar.SetPoint, row.bossBar, "BOTTOMRIGHT", row.card, "BOTTOMRIGHT",
                    CATALOG_BOSS_BAR_RIGHT, CATALOG_BOSS_BAR_BOTTOM)
            end
            if bossBarShown then
                row.bossBar:SetSize(bossBarWidth, CATALOG_BOSS_BAR_HEIGHT)
                for index = 1, CATALOG_BOSS_MAX_VISIBLE do
                    if index <= visibleBosses then
                        local slot = EnsureBossSlot(row, index)
                        local boss = bossList[index]
                        local killSummary = entry.killSummary
                        slot._boss = boss
                        slot._overflow = false
                        slot._overflowCount = nil
                        slot._killed = killSummary ~= nil
                            and type(killSummary.defeated) == "table"
                            and killSummary.defeated[index] ~= nil or false
                        slot._hovered = false
                        SetShown(slot.overflowLabel, false)
                        SetShown(slot.avatar.iconTexture, true)
                        slot:ClearAllPoints()
                        slot:SetPoint("LEFT", row.bossBar, "LEFT",
                            CATALOG_BOSS_BAR_PAD_X
                                + (index - 1) * (CATALOG_BOSS_SLOT + CATALOG_BOSS_GAP),
                            0)
                        slot.avatar:SetIcon(BossIconSpec(boss))
                        slot.avatar:SetState({
                            killed = slot._killed,
                            selected = false,
                            hovered = false,
                        })
                        slot:Show()
                    elseif row.bossSlots and row.bossSlots[index] then
                        local slot = row.bossSlots[index]
                        slot._boss = nil
                        slot._killed = false
                        slot._overflow = false
                        slot._overflowCount = nil
                        SetShown(slot.overflowLabel, false)
                        SetShown(slot.avatar.killMark, false)
                        SetShown(slot, false)
                    end
                end
                local overflowSlot = row.bossSlots and row.bossSlots[CATALOG_BOSS_OVERFLOW_SLOT]
                if hasOverflow then
                    overflowSlot = EnsureBossSlot(row, CATALOG_BOSS_OVERFLOW_SLOT)
                    overflowSlot._boss = nil
                    overflowSlot._killed = false
                    overflowSlot._overflow = true
                    overflowSlot._overflowCount = overflowCount
                    overflowSlot._hovered = false
                    overflowSlot:ClearAllPoints()
                    overflowSlot:SetPoint("LEFT", row.bossBar, "LEFT",
                        CATALOG_BOSS_BAR_PAD_X
                            + CATALOG_BOSS_MAX_VISIBLE * (CATALOG_BOSS_SLOT + CATALOG_BOSS_GAP),
                        0)
                    SetShown(overflowSlot.avatar.iconTexture, false)
                    overflowSlot.avatar:SetState({
                        killed = false,
                        selected = false,
                        hovered = false,
                    })
                    SetShown(overflowSlot.avatar.killMark, false)
                    SetShown(overflowSlot.overflowLabel, true)
                    overflowSlot:Show()
                elseif overflowSlot then
                    overflowSlot._boss = nil
                    overflowSlot._killed = false
                    overflowSlot._overflow = false
                    overflowSlot._overflowCount = nil
                    SetShown(overflowSlot.overflowLabel, false)
                    SetShown(overflowSlot.avatar.killMark, false)
                    SetShown(overflowSlot, false)
                end
            elseif row.bossSlots then
                for index = 1, #row.bossSlots do
                    local slot = row.bossSlots[index]
                    if slot then
                        slot._boss = nil
                        slot._killed = false
                        slot._overflow = false
                        slot._overflowCount = nil
                        SetShown(slot.overflowLabel, false)
                        SetShown(slot.avatar.killMark, false)
                        SetShown(slot, false)
                    end
                end
            end

            local textX = contentX
            local textWidth = math.max(140, CATALOG_CARD_WIDTH - textX
                - CATALOG_CARD_PAD * 2 - CATALOG_COLLECTION_WIDTH - 8)
            row.nameLabel:ClearAllPoints()
            row.nameLabel:SetPoint("TOPLEFT", row.card, "TOPLEFT", textX, CATALOG_TITLE_Y)
            row.nameLabel:SetWidth(textWidth)
            SetText(row.nameLabel, instance.name or "")

            local snapshot = entry.lockout
                or Dungeon:GetInstanceLockoutSnapshot(instance, panel.lockouts)
            local badges = row.difficultyBadges or {}
            local statuses = snapshot.statuses or {}
            local badgeIndex, rowWidth = 0, 0
            local diffGap = CATALOG_DIFF_GAP
            local badgeWidth = CATALOG_DIFF_WIDTH
            for _, status in ipairs(statuses) do
                local kind
                if status.locked then
                    kind = "bad"
                elseif status.repeatable then
                    kind = "good"
                else
                    kind = "accent"
                end
                local label = tostring(status.label or status.key or "")
                local collected, total = 0, 0
                if type(Dungeon.GetDifficultyCollectionStats) == "function" then
                    local okStats, valueCollected, valueTotal = pcall(
                        Dungeon.GetDifficultyCollectionStats, Dungeon, instance, status.key)
                    if okStats then
                        collected = tonumber(valueCollected) or 0
                        total = tonumber(valueTotal) or 0
                    end
                end
                local ruleKey = status.cdRule
                    or (type(Dungeon.GetDifficultyCDRule) == "function"
                        and Dungeon:GetDifficultyCDRule(instance, status.key) or "none")
                local ruleText = type(Dungeon.GetDifficultyRuleLabel) == "function"
                    and Dungeon:GetDifficultyRuleLabel(instance, status.key)
                    or L.WM_DG_CD_RULE_NONE
                local collectionText = ""
                if total > 0 then
                    collectionText = string.format(L.WM_DG_BADGE_COLLECTION_FMT, collected, total)
                end
                local tooltip = BuildDifficultyTooltip(status, collectionText, ruleText)
                badgeIndex = badgeIndex + 1
                local badge = EnsureDifficultyBadge(row, badgeIndex)
                badge._status = status
                badge._collectionText = collectionText
                badge._difficultyKey = status.key
                badge:ClearAllPoints()
                badge:SetPoint("BOTTOMLEFT", row.card, "BOTTOMLEFT",
                    CATALOG_CARD_PAD + rowWidth, CATALOG_DIFF_BOTTOM)
                badge:SetDifficultyData({
                    label = label,
                    key = status.key,
                    ruleKey = ruleKey,
                    ruleText = ruleText,
                    collected = collected,
                    total = total,
                    stateKind = kind,
                    width = badgeWidth,
                    statusText = tooltip and tooltip.description or "",
                    collectionText = collectionText,
                    tooltip = tooltip,
                })
                if badge.SetHeight then
                    pcall(badge.SetHeight, badge, CATALOG_DIFF_HEIGHT)
                end
                badge:Show()
                rowWidth = rowWidth + badgeWidth + diffGap
            end
            for index = badgeIndex + 1, #badges do
                badges[index]._status = nil
                SetShown(badges[index], false)
            end
        end,
    })

    function panel:Refresh()
        self.lockouts = Dungeon:GetSavedLockouts()
        local counts, total = ExpansionCounts()
        local expansionEntries = {}
        local selectedIndex
        for index, expansion in ipairs(expansions) do
            local count = counts[expansion.key] or 0
            local ordinalIndex = tonumber(expansion.tier) or index
            local art = ExpansionArtSpec(expansion)
            expansionEntries[#expansionEntries + 1] = {
                value = expansion.key,
                text = expansion.name,
                count = count,
                ordinal = string.format(L.WM_DG_EXPANSION_ORDINAL_FMT, ordinalIndex),
                icon = art,
                iconOpts = art and { crop = false } or nil,
            }
            if expansion.key == self.expansionFilter then
                selectedIndex = #expansionEntries
            end
        end
        self.syncingSelection = true
        self.expansionList:SetData(expansionEntries)
        if type(self.expansionList.Select) == "function" then
            pcall(self.expansionList.Select, self.expansionList, selectedIndex)
        end
        self.syncingSelection = false

        local search = string.lower(self.searchText or "")
        local entries = {}
        for _, instance in ipairs(instances) do
            if InstanceMatches(instance, self.expansionFilter, search) then
                entries[#entries + 1] = {
                    key = "instance:" .. tostring(instance.id),
                    instance = instance,
                    lockout = Dungeon:GetInstanceLockoutSnapshot(instance, self.lockouts),
                }
            end
        end
        local expansionTotal = self.expansionFilter == "all" and total
            or (counts[self.expansionFilter] or 0)
        if #instances == 0 then
            SetText(self.countLabel, L.WM_DG_EMPTY_CATALOG)
        elseif search ~= "" then
            SetText(self.countLabel, string.format(L.WM_DG_COUNT_SEARCH_FMT or L.WM_DG_COUNT_FILTERED_FMT,
                #entries, total))
        else
            SetText(self.countLabel, string.format(L.WM_DG_COUNT_FMT, expansionTotal))
        end
        self.listView:SetData(entries)
    end

    page.__wmRefresh = function()
        panel:Refresh()
    end
    panel:Refresh()
    return panel
end

function Views.RefreshCatalog(page, ctx)
    if page and page.__wmRefresh then
        page.__wmRefresh()
    end
end

-- Detail / route view ---------------------------------------------------------

local function HidePins(panel)
    for _, pin in ipairs(panel.pinPool or {}) do
        SetShown(pin, false)
    end
    for _, line in ipairs(panel.linePool or {}) do
        SetShown(line, false)
    end
end

local function BuildAnimationPath(panel, segments)
    local path, total = {}, 0
    local rect = MapRect(panel)
    for _, points in ipairs(segments or {}) do
        for index = 2, #points do
            local first, second = points[index - 1], points[index]
            local dx = (second[1] - first[1]) * rect.width
            local dy = (second[2] - first[2]) * rect.height
            local length = math.sqrt(dx * dx + dy * dy)
            if length > 0.5 then
                path[#path + 1] = {
                    x1 = first[1], y1 = first[2],
                    x2 = second[1], y2 = second[2],
                    length = length,
                }
                total = total + length
            end
        end
    end
    return path, total
end

local function SampleAnimationPath(path, total, distance)
    if type(path) ~= "table" or #path == 0 then
        return nil, nil
    end
    total = tonumber(total) or 0
    if total <= 0 then
        return nil, nil
    end
    distance = tonumber(distance) or 0
    distance = distance % total
    if distance < 0 then
        distance = distance + total
    end
    local remaining = distance
    for index = 1, #path do
        local leg = path[index]
        local length = tonumber(leg.length) or 0
        if length > 0 and (remaining <= length or index == #path) then
            local ratio = remaining / length
            if ratio < 0 then
                ratio = 0
            elseif ratio > 1 then
                ratio = 1
            end
            return leg.x1 + (leg.x2 - leg.x1) * ratio,
                leg.y1 + (leg.y2 - leg.y1) * ratio,
                leg.x2 - leg.x1, leg.y2 - leg.y1
        end
        remaining = remaining - length
    end
    local leg = path[#path]
    return leg.x2, leg.y2, leg.x2 - leg.x1, leg.y2 - leg.y1
end

local function HideTrailLines(lines)
    for _, line in ipairs(lines or {}) do
        SetShown(line, false)
    end
end

local function EnsureTrailLines(owner, key, parent)
    owner[key] = owner[key] or {}
    local lines = owner[key]
    for index = 1, ROUTE.trailSegments do
        if not lines[index] then
            lines[index] = CreateRouteLineObject(parent, "OVERLAY", 3)
        end
    end
    return lines
end

local function DrawTrailLines(lines, path, total, distance, trailLength,
    project, parent, width, red, green, blue, alpha)
    if type(lines) ~= "table" or #lines == 0 or type(path) ~= "table"
        or #path == 0 or (tonumber(total) or 0) <= 0 then
        HideTrailLines(lines)
        return false
    end
    local totalLength = tonumber(total) or 0
    local trailLen = math.min(tonumber(trailLength) or ROUTE.trailLength, totalLength)
    -- Never sample the trail across the loop seam: on restart the trail must
    -- grow forward from the route start instead of wrapping end -> start.
    local activeTrail = math.min(trailLen, math.max(0, tonumber(distance) or 0))
    if activeTrail <= 0.01 then
        HideTrailLines(lines)
        return false
    end
    local startDistance = math.max(0, (tonumber(distance) or 0) - activeTrail)
    local count = #lines
    local drew = false
    for index = 1, count do
        local line = lines[index]
        local fromFrac = (index - 1) / count
        local toFrac = index / count
        local x1, y1 = SampleAnimationPath(path, totalLength,
            startDistance + activeTrail * fromFrac)
        local x2, y2 = SampleAnimationPath(path, totalLength,
            startDistance + activeTrail * toFrac)
        if line and x1 and y1 and x2 and y2 then
            local px1, py1 = project(x1, y1)
            local px2, py2 = project(x2, y2)
            local segAlpha = alpha * (0.18 + 0.82 * toFrac)
            local ok
            if IsNativeRouteLine(line) then
                ok = DrawNativeRouteLine(line, parent, px1, py1, px2, py2,
                    width, red, green, blue, segAlpha)
            else
                ok = DrawTextureRouteLine(line, parent, px1, py1, px2, py2,
                    width, red, green, blue, segAlpha)
            end
            if ok then
                drew = true
            else
                SetShown(line, false)
            end
        elseif line then
            SetShown(line, false)
        end
    end
    return drew
end

local UpdateRouteAnimation

local function SetRouteAnimation(panel, segments, overviewSegments)
    local path, total = BuildAnimationPath(panel, segments)
    panel.animPath = path
    panel.animTotal = total
    if overviewSegments then
        panel.overviewPath, panel.overviewTotal = BuildAnimationPath(panel, overviewSegments)
    else
        panel.overviewPath, panel.overviewTotal = path, total
    end
    panel.animDistance = math.min(total, ROUTE.trailLength)
    panel.animClock = 0
    local marker = panel.animMarker
    if not marker then
        marker = UI:CreateTextureRegion(panel.mapArea, nil, "OVERLAY", nil, 6)
        panel.animMarker = marker
    end
    if marker.SetSize then
        pcall(marker.SetSize, marker, ROUTE.markerSize, ROUTE.markerSize)
    end
    if marker.SetTexture then
        pcall(marker.SetTexture, marker, ROUTE.markerTexture)
    end
    if marker.Hide then
        pcall(marker.Hide, marker)
    end
    local trailLines = EnsureTrailLines(panel, "animTrailLines", panel.mapArea)
    panel.animTrail = trailLines[1]
    if total <= 0 then
        if marker.Hide then marker:Hide() end
        HideTrailLines(trailLines)
        return
    end
    UpdateRouteAnimation(panel, 0)
end

UpdateRouteAnimation = function(panel, elapsed)
    local marker = panel.animMarker
    local trailLines = panel.animTrailLines
    local trail = panel.animTrail
    local path = panel.animPath
    if not marker then
        return
    end
    if panel.animationEnabled == false
        or type(path) ~= "table" or #path == 0 or (panel.animTotal or 0) <= 0 then
        if marker.IsShown and marker:IsShown() then
            marker:Hide()
        end
        HideTrailLines(trailLines)
        if trail and trail.IsShown and trail:IsShown() then
            trail:Hide()
        end
        return
    end
    elapsed = math.max(0, math.min(tonumber(elapsed) or 0, 0.1))
    local total = panel.animTotal
    local distance = (panel.animDistance or 0) + elapsed * ROUTE.animSpeed
    if distance >= total then
        distance = distance % total
    end
    panel.animDistance = distance
    panel.animClock = (panel.animClock or 0) + elapsed
    local pulse = 0.88 + 0.12 * math.sin((panel.animClock or 0) * 6)
    local x, y, dirX, dirY = SampleAnimationPath(path, total, distance)
    if not x or not y then
        if marker.Hide then marker:Hide() end
        HideTrailLines(trailLines)
        return
    end
    local px, py = MapPoint(panel, x, y)
    if marker.ClearAllPoints then
        pcall(marker.ClearAllPoints, marker)
    end
    if marker.SetPoint then
        pcall(marker.SetPoint, marker, "CENTER", panel.mapArea, "TOPLEFT", px, py)
    end
    if dirX and dirY and marker.SetRotation then
        local rect = MapRect(panel)
        local dx, dy = dirX * rect.width, dirY * rect.height
        if math.abs(dx) + math.abs(dy) > 0.0001 then
            pcall(marker.SetRotation, marker, Atan2(-dy, dx))
        end
    end
    if marker.SetVertexColor then
        pcall(marker.SetVertexColor, marker, 0.95, 0.99, 1, pulse)
    end
    DrawTrailLines(trailLines, path, total, distance, ROUTE.trailLength,
        function(nx, ny) return MapPoint(panel, nx, ny) end,
        panel.mapArea, ROUTE.trailWidth, 0.62, 0.90, 1, pulse * 0.75)
    if marker.Show then
        marker:Show()
    end
end

local function GetPin(panel)
    panel.pinPool = panel.pinPool or {}
    panel.pinUsed = (panel.pinUsed or 0) + 1
    local index = panel.pinUsed
    local pin = panel.pinPool[index]
    if not pin then
        pin = UI:CreateButton(panel.mapArea, {
            width = BOSS_PIN_SIZE,
            height = BOSS_PIN_SIZE,
            text = "",
            variant = "link",
            onClick = function(clicked)
                local view = clicked._dungeonView
                local bossIndex = clicked._bossIndex
                if view and bossIndex then
                    view:ToggleBossSelection(bossIndex)
                end
            end,
        })
        pin._dungeonView = panel
        pin._tooltip = { title = "", description = "" }
        pin._hovered = false
        pin.avatar = BossAvatar.Create(pin, {
            size = BOSS_PIN_SIZE,
            point = "CENTER",
            relativePoint = "CENTER",
        })
        local badge
        if UI and type(UI.CreateCircleBadge) == "function" then
            badge = UI:CreateCircleBadge(pin, {
                size = 18,
                point = "CENTER",
                relativeTo = pin,
                relativePoint = "TOPLEFT",
                x = 7,
                y = -7,
                borderWidth = 2,
                borderColor = "borderFocus",
                bgColor = "surfacePanel",
            })
        end
        pin.indexBadge = badge
        pin.indexLabel = badge and badge.label or UI:CreateLabel(pin, {
            kind = "value",
            point = "CENTER",
            relativePoint = "TOPLEFT",
            x = 7,
            y = -7,
            width = 18,
            align = "center",
            wrap = false,
        })
        if pin.indexLabel and not badge then
            if pin.indexLabel.SetShadowColor then
                pcall(pin.indexLabel.SetShadowColor, pin.indexLabel, 0, 0, 0, 0.9)
            end
            if pin.indexLabel.SetShadowOffset then
                pcall(pin.indexLabel.SetShadowOffset, pin.indexLabel, 1, -1)
            end
        end
        if UI and type(UI.AttachTooltip) == "function" then
            pcall(UI.AttachTooltip, UI, pin, pin._tooltip)
        end
        pin:HookScript("OnEnter", function(clicked)
            clicked._hovered = true
            if clicked.avatar then
                clicked.avatar:SetHovered(true)
            end
        end)
        pin:HookScript("OnLeave", function(clicked)
            clicked._hovered = false
            if clicked.avatar then
                clicked.avatar:SetHovered(false)
            end
        end)
        panel.pinPool[index] = pin
    end
    return pin
end

local function GetLine(panel, sublevel)
    panel.linePool = panel.linePool or {}
    panel.lineUsed = (panel.lineUsed or 0) + 1
    local index = panel.lineUsed
    local line = panel.linePool[index]
    if not line then
        line = CreateRouteLineObject(panel.mapArea, "OVERLAY", sublevel or 2)
        panel.linePool[index] = line
    end
    return line
end

local function SmoothRoutePoints(points, iterations)
    if type(points) ~= "table" then
        return {}
    end
    local current = {}
    for index = 1, #points do
        local point = points[index]
        if type(point) == "table" then
            local px, py = ReadNumber(point[1]), ReadNumber(point[2])
            if px and py then
                current[#current + 1] = { px, py }
            end
        end
    end
    if #current < 3 then
        return current
    end
    iterations = tonumber(iterations) or (#current <= 64 and 2 or 1)
    for _ = 1, math.max(1, math.floor(iterations)) do
        local nextPoints = { current[1] }
        for index = 1, #current - 1 do
            local first, second = current[index], current[index + 1]
            nextPoints[#nextPoints + 1] = {
                first[1] * 0.75 + second[1] * 0.25,
                first[2] * 0.75 + second[2] * 0.25,
            }
            nextPoints[#nextPoints + 1] = {
                first[1] * 0.25 + second[1] * 0.75,
                first[2] * 0.25 + second[2] * 0.75,
            }
        end
        nextPoints[#nextPoints + 1] = current[#current]
        current = nextPoints
    end
    return current
end

local function DrawMapLine(panel, x1, y1, x2, y2, red, green, blue, alpha, width, sublevel)
    local startX, startY = MapPoint(panel, x1, y1)
    local endX, endY = MapPoint(panel, x2, y2)
    local dx, dy = endX - startX, endY - startY
    local length = math.sqrt(dx * dx + dy * dy)
    if length <= 0.5 then
        return false
    end
    width = width or 2
    local line = GetLine(panel, sublevel)
    if not line then
        return false
    end
    if IsNativeRouteLine(line) then
        return DrawNativeRouteLine(line, panel.mapArea,
            startX, startY, endX, endY, width, red, green, blue, alpha)
    end
    return DrawTextureRouteLine(line, panel.mapArea,
        startX, startY, endX, endY, width, red, green, blue, alpha)
end

local function DrawMapPolyline(panel, points, red, green, blue, alpha, width, sublevel)
    if type(points) ~= "table" or #points < 2 then
        return false
    end
    local drew = false
    for index = 2, #points do
        local first, second = points[index - 1], points[index]
        if DrawMapLine(panel, first[1], first[2], second[1], second[2],
            red, green, blue, alpha, width, sublevel)
        then
            drew = true
        end
    end
    return drew
end

local function DrawMapRoutePath(panel, points, red, green, blue, alpha, width)
    width = tonumber(width) or ROUTE.lineWidth
    local drew = DrawMapPolyline(panel, points, 0.02, 0.03, 0.05,
        alpha * ROUTE.outlineAlpha, width + ROUTE.outline, 2)
    if DrawMapPolyline(panel, points, red, green, blue, alpha, width, 3) then
        drew = true
    end
    return drew
end

local WORLD_MAP_PIN_SIZE = 22
local WORLD_MAP_PIN_DUNGEON_ICON = StyleTexture("official.mapDungeon")
local WORLD_MAP_PIN_RAID_ICON = StyleTexture("official.mapRaid")
local WORLD_MAP_PIN_DELVE_STANDARD_ICON = StyleTexture("official.mapPin")
local WORLD_MAP_PIN_DELVE_BOUNTIFUL_ICON = StyleTexture("official.mapBountiful")
local WORLD_MAP_PIN_CLUSTER_DISTANCE = 0.022
local WORLD_MAP_SOURCE_ID = "dungeon.entrances"
local DELVE_WORLD_MAP_SOURCE_ID = "delves.entrances"
local BOSS_WORLD_MAP_SOURCE_ID = "dungeon.floorBosses"
local MAP_FILTER_KEYS = {
    dungeons = "dungeon.mapPins.dungeons",
    raids = "dungeon.mapPins.raids",
    delves = "dungeon.mapPins.delves",
    bountifulOnly = "dungeon.mapPins.bountifulOnly",
    bosses = "dungeon.mapPins.bosses",
    route = "dungeon.mapPins.route",
    routeMapPins = "dungeon.routeMap.pins",
    routeMapNumbers = "dungeon.routeMap.numbers",
    routeMapRoute = "dungeon.routeMap.route",
    routeMapAnimation = "dungeon.routeMap.animation",
}
local MAP_FILTER_DEFAULTS = {
    dungeons = true,
    raids = true,
    delves = true,
    bountifulOnly = false,
    bosses = true,
    route = true,
    routeMapPins = true,
    routeMapNumbers = true,
    routeMapRoute = true,
    routeMapAnimation = true,
}
local ROUTE_MAP_FILTER_SETTING = {
    routeMapPins = "pins",
    routeMapNumbers = "numbers",
    routeMapRoute = "route",
    routeMapAnimation = "animation",
}

local worldMapOverlay = {
    frame = nil,
    canvas = nil,
    lines = {},
    arrows = {},
    startMarker = nil,
    paths = {},
    animLegs = nil,
    marker = nil,
    trail = nil,
    trailLines = {},
    animTotal = 0,
    route = nil,
    width = 0,
    height = 0,
    dirty = true,
    distance = 0,
    clock = 0,
    resolvedRoute = nil,
    routeKey = nil,
    resolvedMapID = nil,
    forceResolve = true,
    resolveClock = 0,
}

local worldMapPinsState = {
    active = false,
    ctx = nil,
    clusters = {},
    delveClusters = {},
    bossPins = {},
}

local navigationOverlayState = {
    active = false,
    ctx = nil,
}

local mapControlsState = {
    active = false,
    ctx = nil,
    canvasHooks = setmetatable({}, { __mode = "k" }),
    mapChangedHooks = setmetatable({}, { __mode = "k" }),
}

local ROUTE_MAP_SETTING_KEYS = {
    pins = "dungeon.routeMap.pins",
    numbers = "dungeon.routeMap.numbers",
    route = "dungeon.routeMap.route",
    animation = "dungeon.routeMap.animation",
}

local worldMapControls = {
    frame = nil,
    button = nil,
    menu = nil,
    checkboxes = {},
    enabled = true,
    buttonSize = 32,
    slotPitch = 32,
    xOffset = -4,
    yOffset = -2,
    anchorCanvas = nil,
    anchorPoint = nil,
    anchorX = nil,
    anchorY = nil,
}

local worldMapHooked = setmetatable({}, { __mode = "k" })

local EnsureWorldMapOverlay
local UpdateWorldMapOverlay
local IsWorldMapShown
local RefreshWorldMapPins
local EnsureWorldMapControls
local RefreshAuxiliaryMapOverlays

local AuxiliaryMapOverlays = {
    zoneOverlays = setmetatable({}, { __mode = "k" }),
    zoneFramesHooked = setmetatable({}, { __mode = "k" }),
    minimapFramesHooked = setmetatable({}, { __mode = "k" }),
    eventHooked = false,
    frameNames = { "BattlefieldMapFrame", "AreaMapFrame" },
    minimap = {
        frame = nil,
        parent = nil,
        lines = {},
        arrows = {},
        trailLines = {},
        marker = nil,
        trail = nil,
        segments = {},
        total = 0,
        distance = 0,
        clock = 0,
        geometryClock = 0,
        resolveClock = 0,
        route = nil,
        routeKey = nil,
        mapID = nil,
        width = 0,
        height = 0,
        forceResolve = true,
    },
}

local function WorldMapModule()
    if worldMapPinsState.ctx and worldMapPinsState.ctx.module then
        return worldMapPinsState.ctx.module
    end
    if WarbandMateAPI and type(WarbandMateAPI.GetModule) == "function" then
        local ok, module = pcall(WarbandMateAPI.GetModule, WarbandMateAPI, "dungeon")
        if ok then
            return module
        end
    end
    return nil
end

local function IsWorldMapFeatureEnabled(module)
    local enabled = module and module.settings and module.settings.enabled
    return type(enabled) == "table" and enabled["dungeon.worldMap"] == true
end

local function GetWorldMapFilter(name)
    local default = MAP_FILTER_DEFAULTS[name] == true
    local mapKey = MAP_FILTER_KEYS[name]
    local module = WorldMapModule()
    if name == "enabled" then
        return IsWorldMapFeatureEnabled(module)
    end
    local values = module and module.settings and module.settings.values
    if type(values) == "table" and mapKey and values[mapKey] ~= nil then
        return values[mapKey] == true
    end
    return default
end

local function SetWorldMapFilter(name, value)
    local module = WorldMapModule()
    if name == "enabled" then
        if WarbandMateAPI and type(WarbandMateAPI.SetFeatureEnabled) == "function" then
            local ok, result = pcall(WarbandMateAPI.SetFeatureEnabled, WarbandMateAPI,
                "dungeon", "dungeon.worldMap", value and true or false)
            return ok and result == true
        end
        return false
    end
    local key = MAP_FILTER_KEYS[name]
    if type(module) ~= "table" or not key then
        return false
    end
    module.settings = module.settings or {}
    module.settings.values = module.settings.values or {}
    module.settings.values[key] = value and true or false
    return true
end

local function GetRouteMapSetting(module, name, default)
    local key = ROUTE_MAP_SETTING_KEYS[name]
    local values = type(module) == "table" and module.settings and module.settings.values
    if type(values) == "table" and key and values[key] ~= nil then
        return values[key] == true
    end
    return default ~= false
end

local function SetRouteMapSetting(module, name, value)
    local key = ROUTE_MAP_SETTING_KEYS[name]
    if type(module) ~= "table" or not key then
        return false
    end
    module.settings = module.settings or {}
    module.settings.values = module.settings.values or {}
    module.settings.values[key] = value and true or false
    return true
end

worldMapControls.GetCanvas = function(worldMap)
    worldMap = worldMap or worldMapControls.frame or rawget(_G, "WorldMapFrame")
    if not worldMap then
        return nil
    end
    if type(worldMap.GetCanvasContainer) == "function" then
        local ok, canvas = pcall(worldMap.GetCanvasContainer, worldMap)
        if ok and canvas then
            return canvas
        end
    end
    if type(worldMap.GetCanvas) == "function" then
        local ok, canvas = pcall(worldMap.GetCanvas, worldMap)
        if ok and canvas then
            return canvas
        end
    end
    return nil
end

-- Retail keeps Blizzard's map buttons stacked vertically from the top-right
-- corner (tracking options, then map pin). Scan visible Button rectangles in
-- the same containers HandyNotes_MapNotes uses and place ours in the next free
-- 32 px slot so it stays the third button after Blizzard's two defaults.
worldMapControls.UpdatePosition = function(force)
    local button = worldMapControls.button
    local worldMap = worldMapControls.frame or rawget(_G, "WorldMapFrame")
    if not button or not worldMap then
        return false
    end
    local anchorTo = worldMapControls.GetCanvas(worldMap) or worldMap
    local size = math.max(8, tonumber(worldMapControls.buttonSize) or 32)
    local pitch = math.max(size, tonumber(worldMapControls.slotPitch) or size)
    local baseX = tonumber(worldMapControls.xOffset) or -4
    local baseY = tonumber(worldMapControls.yOffset) or -2
    local selectedX, selectedY = baseX, baseY

    local function IsButtonFrame(frame)
        if not frame or frame == button then
            return false
        end
        if type(frame.IsObjectType) == "function" then
            local ok, isButton = pcall(frame.IsObjectType, frame, "Button")
            if ok and isButton then
                return true
            end
        end
        if type(frame.GetObjectType) == "function" then
            local ok, kind = pcall(frame.GetObjectType, frame)
            return ok and kind == "Button"
        end
        return false
    end

    local left, bottom, width, height
    if type(anchorTo.GetRect) == "function" then
        local ok, rawLeft, rawBottom, rawWidth, rawHeight = pcall(anchorTo.GetRect, anchorTo)
        if ok then
            left = tonumber(rawLeft)
            bottom = tonumber(rawBottom)
            width = tonumber(rawWidth)
            height = tonumber(rawHeight)
        end
    end

    if left and bottom and width and height and width > 0 and height > 0 then
        local canvasScale = 1
        if type(anchorTo.GetEffectiveScale) == "function" then
            local ok, scale = pcall(anchorTo.GetEffectiveScale, anchorTo)
            if ok and tonumber(scale) and tonumber(scale) ~= 0 then
                canvasScale = tonumber(scale)
            end
        end
        local occupied, seen = {}, {}
        local function AddOccupied(frame)
            if not IsButtonFrame(frame) then
                return
            end
            if type(frame.IsForbidden) == "function" then
                local ok, forbidden = pcall(frame.IsForbidden, frame)
                if ok and forbidden then
                    return
                end
            end
            if type(frame.IsShown) == "function" then
                local ok, shown = pcall(frame.IsShown, frame)
                if not ok or not shown then
                    return
                end
            end
            if type(frame.GetRect) ~= "function" then
                return
            end
            local ok, rawLeft, rawBottom, rawWidth, rawHeight = pcall(frame.GetRect, frame)
            if not ok then
                return
            end
            rawLeft = tonumber(rawLeft)
            rawBottom = tonumber(rawBottom)
            rawWidth = tonumber(rawWidth)
            rawHeight = tonumber(rawHeight)
            if not rawLeft or not rawBottom or not rawWidth or not rawHeight
                or rawWidth < 8 or rawWidth > 80 or rawHeight < 8 or rawHeight > 80 then
                return
            end
            local frameScale = 1
            if type(frame.GetEffectiveScale) == "function" then
                local okScale, scale = pcall(frame.GetEffectiveScale, frame)
                if okScale and tonumber(scale) and tonumber(scale) ~= 0 then
                    frameScale = tonumber(scale)
                end
            end
            local factor = frameScale / canvasScale
            occupied[#occupied + 1] = {
                rawLeft * factor,
                rawBottom * factor,
                (rawLeft + rawWidth) * factor,
                (rawBottom + rawHeight) * factor,
            }
        end
        local function AddChildren(parent)
            if not parent or seen[parent] then
                return
            end
            seen[parent] = true
            if type(parent.GetChildren) ~= "function" then
                return
            end
            local results = { pcall(parent.GetChildren, parent) }
            if not results[1] then
                return
            end
            for index = 2, #results do
                AddOccupied(results[index])
            end
        end
        AddChildren(worldMap)
        AddChildren(anchorTo)
        if worldMap.BorderFrame then
            AddChildren(worldMap.BorderFrame)
        end
        for _, overlay in pairs(worldMap.overlayFrames or {}) do
            AddOccupied(overlay)
        end

        local startX = left + width + baseX - size
        local startY = bottom + height + baseY - size
        local x1, y1 = startX, startY
        local found = false
        for _ = 1, 128 do
            local nextX, nextY = x1, y1
            local free = true
            for _, rect in ipairs(occupied) do
                if x1 < rect[3] - 0.01 and x1 + size > rect[1] + 0.01
                    and y1 < rect[4] - 0.01 and y1 + size > rect[2] + 0.01 then
                    free = false
                    nextY = math.min(nextY, rect[2] - pitch)
                end
            end
            if free then
                selectedX = x1 + size - left - width
                selectedY = y1 + size - bottom - height
                found = true
                break
            end
            x1, y1 = nextX, nextY
            if y1 < bottom then
                x1 = x1 - pitch
                y1 = startY
            end
            if x1 < left - 0.01 or x1 + size > left + width + 0.01 or y1 < bottom - 0.01 then
                break
            end
        end
        if not found then
            selectedX, selectedY = baseX, baseY
        end
    else
        local offsetCount = 0
        for _, overlay in pairs(worldMap.overlayFrames or {}) do
            if overlay ~= button and IsButtonFrame(overlay) then
                local shown = true
                if type(overlay.IsShown) == "function" then
                    local ok, value = pcall(overlay.IsShown, overlay)
                    shown = ok and value == true
                end
                if shown then
                    offsetCount = offsetCount + 1
                end
            end
        end
        selectedY = baseY - offsetCount * pitch
    end

    local anchorPoint = "TOPRIGHT"
    local unchanged = worldMapControls.anchorCanvas == anchorTo
        and worldMapControls.anchorPoint == anchorPoint
        and worldMapControls.anchorX ~= nil and worldMapControls.anchorY ~= nil
        and math.abs(worldMapControls.anchorX - selectedX) < 0.01
        and math.abs(worldMapControls.anchorY - selectedY) < 0.01
    if not force and unchanged then
        return false
    end
    worldMapControls.anchorCanvas = anchorTo
    worldMapControls.anchorPoint = anchorPoint
    worldMapControls.anchorX = selectedX
    worldMapControls.anchorY = selectedY
    if type(button.ClearAllPoints) == "function" then
        pcall(button.ClearAllPoints, button)
    end
    if type(button.SetPoint) == "function" then
        pcall(button.SetPoint, button, anchorPoint, anchorTo, anchorPoint, selectedX, selectedY)
    end
    if type(button.SetFrameStrata) == "function" then
        pcall(button.SetFrameStrata, button, "DIALOG")
    end
    local level = type(anchorTo.GetFrameLevel) == "function"
        and tonumber(anchorTo:GetFrameLevel()) or 1
    if type(button.SetFrameLevel) == "function" then
        pcall(button.SetFrameLevel, button, (level or 1) + 24)
    end
    if type(button.Raise) == "function" then
        pcall(button.Raise, button)
    end
    if type(button.SetAlpha) == "function" then
        pcall(button.SetAlpha, button, 1)
    end
    return true
end

worldMapControls.HookCanvas = function(canvas)
    if not canvas or mapControlsState.canvasHooks[canvas] then
        return false
    end
    mapControlsState.canvasHooks[canvas] = true
    if type(canvas.HookScript) == "function" then
        pcall(canvas.HookScript, canvas, "OnSizeChanged", function()
            if mapControlsState.active then
                worldMapControls.UpdatePosition()
            end
        end)
    end
    return true
end

worldMapControls.RefreshButtonState = function()
    local button = worldMapControls.button
    local enabled = GetWorldMapFilter("enabled")
    worldMapControls.enabled = enabled
    if not button then
        return enabled
    end
    if button.icon then
        if UI and type(UI.SetTextureColor) == "function" then
            pcall(UI.SetTextureColor, UI, button.icon, enabled and "text" or "muted")
        end
        if type(button.icon.SetAlpha) == "function" then
            pcall(button.icon.SetAlpha, button.icon, enabled and 1 or 0.45)
        end
    end
    if button.bg and type(button.bg.SetAlpha) == "function" then
        pcall(button.bg.SetAlpha, button.bg, enabled and 1 or 0.5)
    end
    if button.border and type(button.border.SetAlpha) == "function" then
        pcall(button.border.SetAlpha, button.border, enabled and 1 or 0.45)
    end
    return enabled
end

local function HideCanvasMapOverlay(overlay)
    if not overlay then
        return
    end
    for _, line in ipairs(overlay.lines or {}) do
        SetShown(line, false)
    end
    for _, arrow in ipairs(overlay.arrows or {}) do
        SetShown(arrow, false)
    end
    SetShown(overlay.startMarker, false)
    SetShown(overlay.marker, false)
    SetShown(overlay.trail, false)
    HideTrailLines(overlay.trailLines)
    overlay.dirty = true
end

local function HideWorldMapOverlay()
    HideCanvasMapOverlay(worldMapOverlay)
end

local function WorldMapPinKindLabel(marker)
    if marker and marker.isRaid then
        return L.WM_DG_KIND_RAID
    end
    return L.WM_DG_KIND_DUNGEON
end

local function MarkerIsLocked(marker)
    local instance = marker and marker.instance
    if not instance or type(Dungeon.GetInstanceLockoutSnapshot) ~= "function" then
        return false
    end
    local ok, snapshot = pcall(Dungeon.GetInstanceLockoutSnapshot, Dungeon, instance)
    return ok and type(snapshot) == "table" and (tonumber(snapshot.lockedCount) or 0) > 0
end

local function MarkerCollectionStats(marker)
    local instance = marker and marker.instance
    if not instance or type(Dungeon.GetInstanceCollectionStats) ~= "function" then
        return nil, 0
    end
    local ok, collected, total = pcall(Dungeon.GetInstanceCollectionStats, Dungeon, instance)
    collected = ok and tonumber(collected) or nil
    total = ok and tonumber(total) or nil
    if not collected or not total or total <= 0 then
        return nil, 0
    end
    return collected, total
end

local function CollectionText(marker)
    local collected, total = MarkerCollectionStats(marker)
    if not collected or not total or total <= 0 then
        return nil
    end
    return string.format(L.WM_DG_WORLDMAP_COLLECTION_FMT, collected, total)
end

local function BuildWorldMapPinTooltip(cluster)
    local markers = cluster and cluster.markers or {}
    if #markers == 0 then
        return nil
    end
    if #markers == 1 then
        local marker = markers[1]
        local description = WorldMapPinKindLabel(marker)
        if MarkerIsLocked(marker) then
            description = description .. " · " .. tostring(L.WM_DG_WORLDMAP_LOCKED_TAG or L.WM_DG_LOCKED_SHORT)
        end
        local collection = CollectionText(marker)
        if collection then
            description = description .. "\n" .. collection
        end
        return {
            title = marker.name or "",
            description = description,
            footer = L.WM_DG_WORLDMAP_ENTRANCE_HINT,
            width = 320,
        }
    end
    local lines = {}
    for _, marker in ipairs(markers) do
        local line = string.format("%s · %s",
            marker.name or "", WorldMapPinKindLabel(marker))
        if MarkerIsLocked(marker) then
            line = line .. " (" .. tostring(L.WM_DG_WORLDMAP_LOCKED_TAG or L.WM_DG_LOCKED_SHORT) .. ")"
        end
        local collection = CollectionText(marker)
        if collection then
            line = line .. " · " .. collection
        end
        lines[#lines + 1] = line
    end
    return {
        title = string.format(L.WM_DG_WORLDMAP_CLUSTER_TITLE_FMT, #markers),
        description = table.concat(lines, "\n"),
        footer = L.WM_DG_WORLDMAP_ENTRANCE_HINT,
        width = 320,
    }
end

local function OpenInstanceFromWorldMap(instance)
    if type(instance) ~= "table" then
        return false
    end
    local module = WarbandMateAPI and type(WarbandMateAPI.GetModule) == "function"
        and WarbandMateAPI:GetModule("dungeon") or nil
    if module then
        Dungeon:SetSelectedInstance(module, instance.id)
        Dungeon:SetSelectedBossIndex(module, instance, nil)
    end
    if UI and type(UI.OpenTab) == "function" then
        pcall(UI.OpenTab, UI, "dungeon")
    end
    if module and UI and type(UI.ShowModuleSubtab) == "function" then
        pcall(UI.ShowModuleSubtab, UI, module, "dungeon.route")
    end
    RequestRefresh()
    return true
end

local function ClusterEntranceMarkers(markers)
    local clusters = {}
    local threshold = WORLD_MAP_PIN_CLUSTER_DISTANCE
    local thresholdSq = threshold * threshold
    for _, marker in ipairs(markers or {}) do
        local found
        for _, cluster in ipairs(clusters) do
            local dx = cluster.x - marker.x
            local dy = cluster.y - marker.y
            if dx * dx + dy * dy <= thresholdSq then
                found = cluster
                break
            end
        end
        if not found then
            found = { x = marker.x, y = marker.y, markers = {} }
            clusters[#clusters + 1] = found
        end
        local count = #found.markers
        found.x = (found.x * count + marker.x) / (count + 1)
        found.y = (found.y * count + marker.y) / (count + 1)
        found.markers[#found.markers + 1] = marker
        if marker.isRaid then
            found.hasRaid = true
        else
            found.hasDungeon = true
        end
    end
    for _, cluster in ipairs(clusters) do
        table.sort(cluster.markers, function(a, b)
            return tostring(a.name) < tostring(b.name)
        end)
    end
    table.sort(clusters, function(a, b)
        if a.y ~= b.y then
            return a.y < b.y
        end
        if a.x ~= b.x then
            return a.x < b.x
        end
        local an = (a.markers[1] and a.markers[1].name) or ""
        local bn = (b.markers[1] and b.markers[1].name) or ""
        return tostring(an) < tostring(bn)
    end)
    return clusters
end

local function GetMapPinsService()
    if WarbandMateAPI and type(WarbandMateAPI.GetService) == "function" then
        return WarbandMateAPI:GetService("mapPins")
    end
    return nil
end

local function SetEntranceWaypoint(cluster)
    local marker = cluster and cluster.markers and cluster.markers[1]
    local instance = marker and marker.instance
    if not instance then
        return false
    end
    local entrance = marker.entrance or instance.entrance
    local title = marker.name or instance.name or ""
    local service = WarbandMateAPI and type(WarbandMateAPI.GetService) == "function"
        and WarbandMateAPI:GetService("waypoint") or nil
    if service and type(service.SetWaypoint) == "function" and type(entrance) == "table" then
        local ok = service:SetWaypoint(entrance.mapID, entrance.x, entrance.y, title, nil)
        if ok then
            return true
        end
    end
    if worldMapPinsState.ctx and type(Dungeon.NavigateToEntrance) == "function" then
        return Dungeon:NavigateToEntrance(worldMapPinsState.ctx, instance)
    end
    return false
end

local function BuildNativeDescriptors(mapID)
    local sourceMarkers = Dungeon:GetEntranceMarkersForMap(mapID)
    local showDungeons, showRaids = GetWorldMapFilter("dungeons"), GetWorldMapFilter("raids")
    local markers = {}
    for _, marker in ipairs(sourceMarkers or {}) do
        if marker.isRaid then
            if showRaids then
                markers[#markers + 1] = marker
            end
        elseif showDungeons then
            markers[#markers + 1] = marker
        end
    end
    local clusters = ClusterEntranceMarkers(markers)
    local descriptors = {}
    for index, cluster in ipairs(clusters) do
        local first = cluster.markers[1]
        local locked = #cluster.markers > 0
        for _, marker in ipairs(cluster.markers) do
            if not MarkerIsLocked(marker) then
                locked = false
                break
            end
        end
        local color = locked and { 0.55, 0.55, 0.55, 1 } or nil
        descriptors[index] = {
            key = "dungeon.entrance:" .. tostring(mapID) .. ":" .. tostring(index)
                .. ":" .. tostring(first and first.instanceID or 0),
            x = cluster.x,
            y = cluster.y,
            icon = cluster.hasRaid and WORLD_MAP_PIN_RAID_ICON or WORLD_MAP_PIN_DUNGEON_ICON,
            size = WORLD_MAP_PIN_SIZE,
            order = 10,
            color = color,
            markers = cluster.markers,
            cluster = cluster,
            tooltip = function()
                return BuildWorldMapPinTooltip(cluster)
            end,
            onClick = function()
                local marker = cluster.markers[1]
                if marker and marker.instance then
                    OpenInstanceFromWorldMap(marker.instance)
                end
            end,
            onRightClick = function()
                SetEntranceWaypoint(cluster)
            end,
        }
    end
    return descriptors
end

local function BuildDelveWorldMapPinTooltip(cluster)
    local markers = cluster and cluster.markers or {}
    if #markers == 0 then
        return nil
    end
    if #markers == 1 then
        local marker = markers[1]
        local kind = marker.isBountiful and L.WM_DG_DELVES_KIND_BOUNTIFUL or L.WM_DG_DELVES_KIND_STANDARD
        local description = kind
        if type(marker.zoneName) == "string" and marker.zoneName ~= "" then
            description = marker.zoneName .. "\n" .. description
        end
        return {
            title = marker.name or "",
            description = description,
            footer = L.WM_DG_WORLDMAP_DELVE_HINT,
            width = 320,
        }
    end
    local lines = {}
    for _, marker in ipairs(markers) do
        local kind = marker.isBountiful and L.WM_DG_DELVES_KIND_BOUNTIFUL or L.WM_DG_DELVES_KIND_STANDARD
        lines[#lines + 1] = string.format("%s · %s · %s",
            marker.name or "", kind, marker.zoneName or "")
    end
    return {
        title = string.format(L.WM_DG_WORLDMAP_DELVE_COUNT_FMT, #markers),
        description = table.concat(lines, "\n"),
        footer = L.WM_DG_WORLDMAP_DELVE_HINT,
        width = 340,
    }
end

local function OpenDelvesFromWorldMap(delve)
    if not delve then
        return false
    end
    local Delves = rawget(ns, "Delves")
    if Delves and type(Delves.SelectDelve) == "function" then
        Delves:SelectDelve(delve)
    end
    local module = WorldMapModule()
    if UI and type(UI.OpenTab) == "function" then
        pcall(UI.OpenTab, UI, "dungeon")
    end
    if module and UI and type(UI.ShowModuleSubtab) == "function" then
        pcall(UI.ShowModuleSubtab, UI, module, "dungeon.delves")
    end
    RequestRefresh()
    return true
end

local function SetDelveWaypoint(cluster)
    local marker = cluster and cluster.markers and cluster.markers[1]
    local delve = marker and marker.delve
    if not delve then
        return false
    end
    local title = marker.name or delve.name or ""
    local service = WarbandMateAPI and type(WarbandMateAPI.GetService) == "function"
        and WarbandMateAPI:GetService("waypoint") or nil
    if service and type(service.SetWaypoint) == "function" then
        local ok = service:SetWaypoint(marker.sourceMapID or delve.zoneID,
            marker.sourceX or delve.x, marker.sourceY or delve.y, title, nil)
        if ok then
            return true
        end
    end
    local Delves = rawget(ns, "Delves")
    if Delves and type(Delves.NavigateTo) == "function" then
        return Delves:NavigateTo(worldMapPinsState.ctx, delve)
    end
    return false
end

local function BuildDelveNativeDescriptors(mapID)
    local Delves = rawget(ns, "Delves")
    if not Delves or type(Delves.GetEntranceMarkersForMap) ~= "function" then
        return {}
    end
    local markers = {}
    if GetWorldMapFilter("delves") then
        local onlyBountiful = GetWorldMapFilter("bountifulOnly")
        for _, marker in ipairs(Delves:GetEntranceMarkersForMap(mapID) or {}) do
            if not onlyBountiful or marker.isBountiful then
                markers[#markers + 1] = marker
            end
        end
    end
    local clusters = ClusterEntranceMarkers(markers)
    local descriptors = {}
    for index, cluster in ipairs(clusters) do
        local first = cluster.markers[1]
        local bountiful = false
        for _, marker in ipairs(cluster.markers) do
            if marker.isBountiful then
                bountiful = true
                break
            end
        end
        descriptors[index] = {
            key = "delves.entrance:" .. tostring(mapID) .. ":" .. tostring(index)
                .. ":" .. tostring(first and first.areaPoiID or 0),
            x = cluster.x,
            y = cluster.y,
            icon = bountiful and WORLD_MAP_PIN_DELVE_BOUNTIFUL_ICON or WORLD_MAP_PIN_DELVE_STANDARD_ICON,
            size = WORLD_MAP_PIN_SIZE,
            order = 20,
            markers = cluster.markers,
            cluster = cluster,
            tooltip = function()
                return BuildDelveWorldMapPinTooltip(cluster)
            end,
            onClick = function()
                local marker = cluster.markers[1]
                if marker and marker.delve then
                    OpenDelvesFromWorldMap(marker.delve)
                end
            end,
            onRightClick = function()
                SetDelveWaypoint(cluster)
            end,
        }
    end
    return descriptors
end

local function BossPinIcon(boss)
    local ok, media = pcall(Dungeon.GetBossMedia, Dungeon, boss)
    local icon = ok and type(media) == "table" and media.icon or nil
    if type(icon) == "number" and icon > 0 then
        return icon
    elseif type(icon) == "string" and icon ~= "" then
        return icon
    end
    return StyleTexture("official.defaultBossPortrait")
end

local function OpenBossFromWorldMap(instance, bossIndex)
    if type(instance) ~= "table" or not bossIndex then
        return false
    end
    local module = WorldMapModule()
    if module then
        Dungeon:SetSelectedInstance(module, instance.id)
        Dungeon:SetSelectedBossIndex(module, instance, bossIndex)
        if type(Dungeon.SetFocusIndex) == "function" then
            pcall(Dungeon.SetFocusIndex, Dungeon, module, instance, bossIndex)
        end
    end
    if UI and type(UI.OpenTab) == "function" then
        pcall(UI.OpenTab, UI, "dungeon")
    end
    if module and UI and type(UI.ShowModuleSubtab) == "function" then
        pcall(UI.ShowModuleSubtab, UI, module, "dungeon.route")
    end
    RequestRefresh()
    return true
end

local function BuildBossNativeDescriptors(mapID)
    if not GetWorldMapFilter("bosses") then
        return {}
    end
    mapID = ReadNumber(mapID)
    if not mapID or mapID <= 0 then
        return {}
    end
    mapID = math.floor(mapID)
    local module = WorldMapModule()
    local showPins = GetRouteMapSetting(module, "pins", true)
    if not showPins then
        return {}
    end
    local showNumbers = GetRouteMapSetting(module, "numbers", true)
    if not showPins or not showNumbers then
        return {}
    end
    local instances = Dungeon:GetInstancesForFloorMap(mapID)
    if #instances == 0 then
        return {}
    end
    local selectedInstance = module and type(Dungeon.GetSelectedInstance) == "function"
        and Dungeon:GetSelectedInstance(module) or nil
    local instance
    if selectedInstance then
        for _, candidate in ipairs(instances) do
            if candidate == selectedInstance or candidate.id == selectedInstance.id then
                instance = candidate
                break
            end
        end
    end
    instance = instance or instances[1]
    if not instance then
        return {}
    end
    local variantKey = "full"
    local difficultyKey
    if module and type(Dungeon.GetSelectedDifficultyKey) == "function" then
        local ok, value = pcall(Dungeon.GetSelectedDifficultyKey, Dungeon, module, instance)
        if ok then
            difficultyKey = value
        end
    end
    local lockouts = {}
    if type(Dungeon.GetSavedLockouts) == "function" then
        local ok, value = pcall(Dungeon.GetSavedLockouts, Dungeon)
        if ok and type(value) == "table" then
            lockouts = value
        end
    end
    local killSummary = { defeated = {}, killedCount = 0, total = 0 }
    if type(Dungeon.GetDifficultyKillSummary) == "function" then
        local ok, value = pcall(Dungeon.GetDifficultyKillSummary, Dungeon,
            module, instance, difficultyKey, lockouts)
        if ok and type(value) == "table" then
            killSummary = value
        end
    end
    local selectedBoss
    if module and type(Dungeon.GetSelectedBossIndex) == "function" then
        local ok, value = pcall(Dungeon.GetSelectedBossIndex, Dungeon, module, instance)
        if ok then
            selectedBoss = value
        end
    end
    local order = Dungeon:GetVariantBossIndexes(instance, variantKey)
    local nextAlive
    for _, bossIndex in ipairs(order or {}) do
        local defeated = type(killSummary.defeated) == "table"
            and killSummary.defeated[bossIndex] ~= nil
        if not defeated then
            nextAlive = bossIndex
            break
        end
    end
    local descriptors = {}
    for _, bossIndex in ipairs(order or {}) do
        local boss = instance.bosses and instance.bosses[bossIndex]
        local pin = boss and boss.pin
        if boss and pin and pin.mapID == mapID then
            local killed = type(killSummary.defeated) == "table"
                and killSummary.defeated[bossIndex] ~= nil
            local selected = bossIndex == selectedBoss
            local isNext = not killed and not selected and bossIndex == nextAlive
            local color
            if killed then
                color = { 0.62, 0.62, 0.62, 0.85 }
            elseif selected then
                color = { 1, 0.84, 0.44, 1 }
            elseif isNext then
                color = { 1, 0.88, 0.50, 1 }
            end
            local note = Dungeon:GetStepNote(instance, bossIndex, mapID, variantKey)
            descriptors[#descriptors + 1] = {
                key = "dungeon.boss:" .. tostring(instance.id) .. ":"
                    .. tostring(bossIndex) .. ":" .. tostring(mapID),
                x = pin.x,
                y = pin.y,
                icon = BossPinIcon(boss),
                size = 28,
                hideIcon = true,
                labelStyle = "badge",
                order = 15,
                color = color,
                label = tostring(bossIndex),
                instance = instance,
                boss = boss,
                bossIndex = bossIndex,
                tooltip = function()
                    local status = killed and L.WM_DG_STATUS_KILLED
                        or (selected and L.WM_DG_STATUS_CURRENT
                            or (isNext and L.WM_DG_BOSS_PIN_NEXT or L.WM_DG_STATUS_PENDING))
                    local lines = { string.format(L.WM_DG_BOSS_STATE_FMT, status) }
                    if type(note) == "string" and note ~= "" then
                        lines[#lines + 1] = note
                    end
                    return {
                        title = string.format(L.WM_DG_TARGET_FMT, bossIndex, boss.name or ""),
                        description = table.concat(lines, "\n"),
                        footer = L.WM_DG_NAV_BOSS_PIN_HINT,
                        width = 340,
                    }
                end,
                onClick = function()
                    OpenBossFromWorldMap(instance, bossIndex)
                end,
                onRightClick = function()
                    if worldMapPinsState.ctx and type(Dungeon.NavigateToBoss) == "function" then
                        Dungeon:NavigateToBoss(worldMapPinsState.ctx, instance, bossIndex)
                    end
                end,
            }
        end
    end
    return descriptors
end

local function RefreshWorldMapMenu()
    for name, checkbox in pairs(worldMapControls.checkboxes) do
        if checkbox and type(checkbox.SetChecked) == "function" then
            pcall(checkbox.SetChecked, checkbox, GetWorldMapFilter(name))
        end
    end
    worldMapControls.RefreshButtonState()
end

local function ToggleWorldMapMenu(force)
    local menu = worldMapControls.menu
    if not menu then
        return
    end
    local show = force
    if show == nil then
        local ok, shown = pcall(menu.IsShown, menu)
        show = not (ok and shown)
    end
    if show then
        RefreshWorldMapMenu()
        if type(menu.Show) == "function" then
            pcall(menu.Show, menu)
        end
    elseif type(menu.Hide) == "function" then
        pcall(menu.Hide, menu)
    end
end

local function RefreshWorldMapRouteDisplay()
    if worldMapPinsState.active then
        RefreshWorldMapPins()
    else
        worldMapOverlay.forceResolve = true
        worldMapOverlay.routeKey = nil
        worldMapOverlay.dirty = true
        if worldMapOverlay.frame then
            UpdateWorldMapOverlay(0)
        elseif IsWorldMapShown and IsWorldMapShown() then
            EnsureWorldMapOverlay()
            UpdateWorldMapOverlay(0)
        end
    end
    RefreshWorldMapMenu()
    RequestRefresh()
end

local function OnWorldMapFilterChanged(name, checked)
    if name == "enabled" then
        local target = checked and true or false
        if GetWorldMapFilter("enabled") ~= target then
            SetWorldMapFilter("enabled", target)
        end
        RefreshWorldMapMenu()
        if worldMapPinsState.active then
            RefreshWorldMapPins()
        end
        worldMapOverlay.forceResolve = true
        worldMapOverlay.routeKey = nil
        if worldMapOverlay.frame then
            worldMapOverlay.dirty = true
            UpdateWorldMapOverlay(0)
        end
        return
    end
    local routeMapSetting = ROUTE_MAP_FILTER_SETTING[name]
    if not routeMapSetting then
        if checked and not GetWorldMapFilter("enabled") then
            SetWorldMapFilter("enabled", true)
            RefreshWorldMapMenu()
        end
        if not SetWorldMapFilter(name, checked) then
            return
        end
        RefreshWorldMapPins()
        worldMapOverlay.forceResolve = true
        worldMapOverlay.routeKey = nil
        if worldMapOverlay.frame then
            worldMapOverlay.dirty = true
            UpdateWorldMapOverlay(0)
        end
        return
    end
    if not SetWorldMapFilter(name, checked) then
        return
    end
    -- The dungeon-map display switches are shared with the detail map menu;
    -- keep both surfaces and any open route panel in sync without toggling
    -- the unrelated world-map marker master switch.
    RefreshWorldMapRouteDisplay()
end

EnsureWorldMapControls = function()
    if not mapControlsState.active then
        return nil
    end
    local worldMap = rawget(_G, "WorldMapFrame")
    if not worldMap or not UI or type(UI.CreatePanel) ~= "function" then
        return nil
    end
    local canvas = worldMapControls.GetCanvas(worldMap)
    if canvas then
        worldMapControls.HookCanvas(canvas)
    end
    if worldMapControls.frame == worldMap and worldMapControls.button and worldMapControls.menu then
        worldMapControls.UpdatePosition()
        worldMapControls.RefreshButtonState()
        if type(worldMapControls.button.Show) == "function" then
            pcall(worldMapControls.button.Show, worldMapControls.button)
        end
        return worldMapControls
    end
    if worldMapControls.button and type(worldMapControls.button.Hide) == "function" then
        pcall(worldMapControls.button.Hide, worldMapControls.button)
    end
    if worldMapControls.menu and type(worldMapControls.menu.Hide) == "function" then
        pcall(worldMapControls.menu.Hide, worldMapControls.menu)
    end
    local okButton, button = pcall(UI.CreateButton, UI, worldMap, {
        name = "WarbandMateWorldMapConfigButton",
        width = worldMapControls.buttonSize,
        height = worldMapControls.buttonSize,
        variant = "link",
        onClick = function(clicked, mouseButton)
            if mouseButton == "RightButton" then
                ToggleWorldMapMenu(false)
                local enabled = GetWorldMapFilter("enabled")
                OnWorldMapFilterChanged("enabled", not enabled)
                return
            end
            ToggleWorldMapMenu()
        end,
    })
    if not okButton or not button then
        return nil
    end
    if type(button.RegisterForClicks) == "function" then
        pcall(button.RegisterForClicks, button, "LeftButtonUp", "RightButtonUp")
    end
    function button:_Layout()
        if self.icon then
            self.icon:ClearAllPoints()
            local pressY = (self._pressed and not self._disabled) and -2 or 0
            if self.bg then
                -- Center the gear on the visible circular background instead
                -- of the asymmetric 32 px button slot.
                self.icon:SetPoint("CENTER", self.bg, "CENTER", 0, pressY)
            else
                self.icon:SetPoint("CENTER", self, "CENTER", 0, pressY)
            end
        end
    end
    -- Match Blizzard's two default world-map buttons: 32 px slot, 25 px
    -- circular disc, 20 px glyph and 54 px tracking border (HandyNotes layout).
    local bg = UI:CreateTextureRegion(button, nil, "BACKGROUND")
    if bg then
        bg:SetTexture(UI:GetStyleTexture("official.minimapBackground"))
        bg:SetSize(25, 25)
        bg:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -4)
        button.bg = bg
    end
    local icon = UI:CreateTextureRegion(button, nil, "ARTWORK")
    if icon then
        icon:SetTexture(UI:GetStyleTexture("official.optionsButton"))
        icon:SetSize(20, 20)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        button.icon = icon
    end
    local border = UI:CreateTextureRegion(button, nil, "OVERLAY", nil, 1)
    if border then
        border:SetTexture(UI:GetStyleTexture("official.minimapBorder"))
        border:SetSize(54, 54)
        border:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
        button.border = border
    end
    button:_Layout()
    if type(button.SetHighlightTexture) == "function" then
        pcall(button.SetHighlightTexture, button,
            UI:GetStyleTexture("official.minimapHighlight"), "ADD")
    end
    if type(button.HookScript) == "function" then
        button:HookScript("OnUpdate", function(self, elapsed)
            self._anchorClock = (self._anchorClock or 0) + (tonumber(elapsed) or 0)
            if self._anchorClock >= 0.5 then
                self._anchorClock = 0
                if mapControlsState.active then
                    worldMapControls.UpdatePosition()
                end
            end
        end)
        button:HookScript("OnShow", function()
            if mapControlsState.active then
                worldMapControls.UpdatePosition(true)
            end
        end)
    end
    if UI and type(UI.AttachTooltip) == "function" then
        pcall(UI.AttachTooltip, UI, button, function()
            local enabled = GetWorldMapFilter("enabled")
            return {
                title = L.WM_DG_MAP_FILTER_BUTTON_TITLE,
                description = L.WM_DG_MAP_FILTER_BUTTON_DESC .. "\n"
                    .. L.WM_DG_MAP_FILTER_BUTTON_HINT .. "\n"
                    .. (enabled and L.WM_DG_MAP_FILTER_BUTTON_STATE_ON
                        or L.WM_DG_MAP_FILTER_BUTTON_STATE_OFF),
                width = 320,
            }
        end)
    end
    local rows = {
        { key = "enabled", text = L.WM_DG_MAP_FILTER_ENABLED },
        { key = "dungeons", text = L.WM_DG_MAP_FILTER_DUNGEONS },
        { key = "raids", text = L.WM_DG_MAP_FILTER_RAIDS },
        { key = "delves", text = L.WM_DG_MAP_FILTER_DELVES },
        { key = "bountifulOnly", text = L.WM_DG_MAP_FILTER_BOUNTIFUL_ONLY },
        { key = "bosses", text = L.WM_DG_MAP_FILTER_BOSSES },
        { key = "route", text = L.WM_DG_MAP_FILTER_ROUTE },
    }
    local routeRows = {
        { key = "routeMapPins", text = L.WM_DG_ROUTE_MAP_PINS },
        { key = "routeMapNumbers", text = L.WM_DG_ROUTE_MAP_NUMBERS },
        { key = "routeMapRoute", text = L.WM_DG_ROUTE_MAP_ROUTE },
        { key = "routeMapAnimation", text = L.WM_DG_ROUTE_MAP_ANIMATION },
    }
    local sectionY = -34 - #rows * 25 - 2
    local routeStartY = sectionY - 19
    local menuHeight = (-routeStartY) + (#routeRows - 1) * 25 + 28
    local okMenu, menu = pcall(UI.CreatePanel, UI, worldMap, {
        name = "WarbandMateWorldMapConfigMenu",
        variant = "panel",
        width = 224,
        height = menuHeight,
        point = "TOPRIGHT",
        relativeTo = button,
        relativePoint = "BOTTOMRIGHT",
        x = 0,
        y = -4,
    })
    if not okMenu or not menu then
        if type(button.Hide) == "function" then
            pcall(button.Hide, button)
        end
        return nil
    end
    if type(menu.SetFrameLevel) == "function" then
        local baseLevel = type(button.GetFrameLevel) == "function" and tonumber(button:GetFrameLevel()) or 1
        pcall(menu.SetFrameLevel, menu, (baseLevel or 1) + 8)
    end
    if type(menu.SetFrameStrata) == "function" then
        pcall(menu.SetFrameStrata, menu, "DIALOG")
    end
    UI:CreateLabel(menu, {
        kind = "muted",
        color = "muted",
        text = L.WM_DG_MAP_FILTER_TITLE,
        x = 12,
        y = -9,
        width = 196,
        wrap = false,
    })
    local checkboxes = {}
    for index, row in ipairs(rows) do
        checkboxes[row.key] = UI:CreateCheckbox(menu, {
            size = 18,
            text = row.text,
            labelWidth = 166,
            x = 12,
            y = -34 - (index - 1) * 25,
            checked = GetWorldMapFilter(row.key),
            onChange = function(checked)
                OnWorldMapFilterChanged(row.key, checked and true or false)
            end,
        })
    end
    UI:CreateLabel(menu, {
        kind = "muted",
        color = "muted",
        text = L.WM_DG_ROUTE_MAP_SETTINGS_TITLE,
        x = 12,
        y = sectionY,
        width = 196,
        wrap = false,
    })
    for index, row in ipairs(routeRows) do
        checkboxes[row.key] = UI:CreateCheckbox(menu, {
            size = 18,
            text = row.text,
            labelWidth = 166,
            x = 12,
            y = routeStartY - (index - 1) * 25,
            checked = GetWorldMapFilter(row.key),
            onChange = function(checked)
                OnWorldMapFilterChanged(row.key, checked and true or false)
            end,
        })
    end
    if type(menu.Hide) == "function" then
        pcall(menu.Hide, menu)
    end
    worldMapControls.frame = worldMap
    worldMapControls.button = button
    worldMapControls.menu = menu
    worldMapControls.checkboxes = checkboxes
    worldMapControls.anchorCanvas = nil
    worldMapControls.anchorPoint = nil
    worldMapControls.anchorX = nil
    worldMapControls.anchorY = nil
    worldMapControls.UpdatePosition(true)
    worldMapControls.RefreshButtonState()
    if type(button.Show) == "function" then
        pcall(button.Show, button)
    end
    return worldMapControls
end
RefreshWorldMapPins = function()
    if not worldMapPinsState.active then
        if RefreshAuxiliaryMapOverlays then
            pcall(RefreshAuxiliaryMapOverlays)
        end
        return false
    end
    local mapID
    local worldMap = rawget(_G, "WorldMapFrame")
    if worldMap and type(worldMap.GetMapID) == "function" then
        local ok, current = pcall(worldMap.GetMapID, worldMap)
        mapID = ok and ReadNumber(current) or nil
    end
    if mapID and mapID > 0 then
        worldMapPinsState.clusters = BuildNativeDescriptors(mapID)
        worldMapPinsState.delveClusters = BuildDelveNativeDescriptors(mapID)
        worldMapPinsState.bossPins = BuildBossNativeDescriptors(mapID)
    else
        worldMapPinsState.clusters = {}
        worldMapPinsState.delveClusters = {}
        worldMapPinsState.bossPins = {}
    end
    worldMapOverlay.forceResolve = true
    worldMapOverlay.routeKey = nil
    if mapControlsState.active then
        local controls = EnsureWorldMapControls()
        if controls and controls.button and type(controls.button.Show) == "function" then
            pcall(controls.button.Show, controls.button)
        end
    end
    local service = GetMapPinsService()
    if service and type(service.RefreshSource) == "function" then
        pcall(service.RefreshSource, service, WORLD_MAP_SOURCE_ID)
        pcall(service.RefreshSource, service, BOSS_WORLD_MAP_SOURCE_ID)
    end
    if worldMapOverlay.frame then
        UpdateWorldMapOverlay(0)
    elseif worldMap and IsWorldMapShown and IsWorldMapShown() then
        EnsureWorldMapOverlay()
    end
    if RefreshAuxiliaryMapOverlays then
        pcall(RefreshAuxiliaryMapOverlays)
    end
    return true
end

local function InstallWorldMapHooks()
    local worldMap = rawget(_G, "WorldMapFrame")
    if not worldMap or worldMapHooked[worldMap] then
        return false
    end
    if type(worldMap.HookScript) ~= "function" then
        return false
    end
    worldMapHooked[worldMap] = true
    if not mapControlsState.mapChangedHooks[worldMap]
        and type(worldMap.OnMapChanged) == "function"
        and type(hooksecurefunc) == "function" then
        mapControlsState.mapChangedHooks[worldMap] = true
        pcall(hooksecurefunc, worldMap, "OnMapChanged", function()
            if mapControlsState.active then
                worldMapControls.UpdatePosition()
            end
        end)
    end
    worldMap:HookScript("OnShow", function()
        if mapControlsState.active then
            EnsureWorldMapControls()
        end
        if worldMapPinsState.active then
            EnsureWorldMapControls()
            RefreshWorldMapPins()
        end
        if worldMapPinsState.active or navigationOverlayState.active
            or worldMapOverlay.route then
            EnsureWorldMapOverlay()
            worldMapOverlay.forceResolve = true
            UpdateWorldMapOverlay(0)
        end
    end)
    worldMap:HookScript("OnHide", function()
        HideWorldMapOverlay()
        ToggleWorldMapMenu(false)
    end)
    return true
end

IsWorldMapShown = function()
    local worldMap = rawget(_G, "WorldMapFrame")
    if not worldMap then
        return false
    end
    if type(worldMap.IsShown) == "function" then
        local ok, shown = pcall(worldMap.IsShown, worldMap)
        return ok and shown == true
    end
    return true
end

local function NoteWorldMapPinsQueried(mapID)
    if not IsWorldMapShown() then
        return
    end
    if not (worldMapPinsState.active or navigationOverlayState.active
        or mapControlsState.active or worldMapOverlay.route)
    then
        return
    end
    mapID = ReadNumber(mapID)
    if mapID and mapID > 0 then
        worldMapPinsState.lastMapID = mapID
    end
    worldMapOverlay.forceResolve = true
    worldMapOverlay.routeKey = nil
    if not worldMapOverlay.frame then
        EnsureWorldMapOverlay()
    end
    if worldMapOverlay.frame then
        worldMapOverlay.dirty = true
        UpdateWorldMapOverlay(0)
    end
end

local function RegisteredPinsForMap(builder, mapID)
    return function(_, queryMapID)
        local targetMapID = queryMapID or mapID
        pcall(NoteWorldMapPinsQueried, targetMapID)
        return builder(targetMapID)
    end
end

function Views.ActivateWorldMapPins(ctx)
    worldMapPinsState.active = true
    worldMapPinsState.ctx = ctx
    worldMapControls.RefreshButtonState()
    local service = GetMapPinsService()
    if service and type(service.RegisterSource) == "function" then
        pcall(service.RegisterSource, service, WORLD_MAP_SOURCE_ID, {
            order = 10,
            GetPins = RegisteredPinsForMap(BuildNativeDescriptors),
        })
        pcall(service.RegisterSource, service, DELVE_WORLD_MAP_SOURCE_ID, {
            order = 20,
            GetPins = RegisteredPinsForMap(BuildDelveNativeDescriptors),
        })
        pcall(service.RegisterSource, service, BOSS_WORLD_MAP_SOURCE_ID, {
            order = 15,
            GetPins = RegisteredPinsForMap(BuildBossNativeDescriptors),
        })
    end
    InstallWorldMapHooks()
    if mapControlsState.active then
        EnsureWorldMapControls()
    end
    if ctx and type(ctx.RegisterEvent) == "function" then
        ctx:RegisterEvent("ADDON_LOADED", function()
            if InstallWorldMapHooks() and worldMapPinsState.active and IsWorldMapShown() then
                RefreshWorldMapPins()
            end
        end)
        ctx:RegisterEvent("PLAYER_LOGIN", function()
            if InstallWorldMapHooks() and worldMapPinsState.active and IsWorldMapShown() then
                RefreshWorldMapPins()
            end
        end)
        ctx:RegisterEvent("PLAYER_ENTERING_WORLD", function()
            if worldMapPinsState.active and IsWorldMapShown() then
                RefreshWorldMapPins()
            end
        end)
    end
    if IsWorldMapShown() then
        RefreshWorldMapPins()
    end
end

function Views.DeactivateWorldMapPins(ctx)
    worldMapPinsState.active = false
    worldMapPinsState.ctx = nil
    worldMapControls.RefreshButtonState()
    worldMapPinsState.clusters = {}
    worldMapPinsState.delveClusters = {}
    worldMapPinsState.bossPins = {}
    local service = GetMapPinsService()
    if service and type(service.UnregisterSource) == "function" then
        pcall(service.UnregisterSource, service, WORLD_MAP_SOURCE_ID)
        pcall(service.UnregisterSource, service, DELVE_WORLD_MAP_SOURCE_ID)
        pcall(service.UnregisterSource, service, BOSS_WORLD_MAP_SOURCE_ID)
    end
    if worldMapControls.menu and type(worldMapControls.menu.Hide) == "function" then
        pcall(worldMapControls.menu.Hide, worldMapControls.menu)
    end
    if not mapControlsState.active and worldMapControls.button
        and type(worldMapControls.button.Hide) == "function" then
        pcall(worldMapControls.button.Hide, worldMapControls.button)
    end
    HideWorldMapOverlay()
end

function Views.ActivateMapControls(ctx)
    mapControlsState.active = true
    mapControlsState.ctx = ctx
    InstallWorldMapHooks()
    EnsureWorldMapControls()
    if ctx and type(ctx.RegisterEvent) == "function" then
        local function refreshControls()
            if not mapControlsState.active then
                return
            end
            InstallWorldMapHooks()
            EnsureWorldMapControls()
        end
        ctx:RegisterEvent("ADDON_LOADED", refreshControls)
        ctx:RegisterEvent("PLAYER_LOGIN", refreshControls)
        ctx:RegisterEvent("PLAYER_ENTERING_WORLD", refreshControls)
    end
    if IsWorldMapShown() and worldMapPinsState.active then
        RefreshWorldMapPins()
    end
    return true
end

function Views.DeactivateMapControls(ctx)
    mapControlsState.active = false
    mapControlsState.ctx = nil
    if worldMapControls.menu and type(worldMapControls.menu.Hide) == "function" then
        pcall(worldMapControls.menu.Hide, worldMapControls.menu)
    end
    if worldMapControls.button and type(worldMapControls.button.Hide) == "function" then
        pcall(worldMapControls.button.Hide, worldMapControls.button)
    end
    return true
end

function Views.RefreshWorldMapPins()
    return RefreshWorldMapPins()
end

function Views.ActivateNavigationOverlay(ctx)
    navigationOverlayState.active = true
    navigationOverlayState.ctx = ctx
    if InstallWorldMapHooks() and IsWorldMapShown() then
        EnsureWorldMapOverlay()
    end
    worldMapOverlay.forceResolve = true
    worldMapOverlay.routeKey = nil
    if worldMapOverlay.frame then
        UpdateWorldMapOverlay(0)
    end
    if RefreshAuxiliaryMapOverlays then
        pcall(RefreshAuxiliaryMapOverlays)
    end
    return true
end

function Views.DeactivateNavigationOverlay(ctx)
    navigationOverlayState.active = false
    navigationOverlayState.ctx = nil
    worldMapOverlay.forceResolve = true
    worldMapOverlay.routeKey = nil
    local worldMap = rawget(_G, "WorldMapFrame")
    if worldMapOverlay.frame and worldMap and IsWorldMapShown() then
        UpdateWorldMapOverlay(0)
    elseif not worldMapOverlay.route then
        HideWorldMapOverlay()
    end
    if RefreshAuxiliaryMapOverlays then
        pcall(RefreshAuxiliaryMapOverlays)
    end
    return true
end

function Views.RefreshNavigationOverlay()
    worldMapOverlay.forceResolve = true
    worldMapOverlay.routeKey = nil
    local worldMap = rawget(_G, "WorldMapFrame")
    if navigationOverlayState.active and worldMap and IsWorldMapShown() then
        if not worldMapOverlay.frame then
            EnsureWorldMapOverlay()
        end
        if worldMapOverlay.frame then
            UpdateWorldMapOverlay(0)
        end
    elseif worldMapOverlay.frame then
        UpdateWorldMapOverlay(0)
    end
    if RefreshAuxiliaryMapOverlays then
        pcall(RefreshAuxiliaryMapOverlays)
    end
    return true
end

function Views.GetWorldMapOverlay()
    return worldMapOverlay
end

function Views.GetZoneMapOverlay(frame)
    return AuxiliaryMapOverlays.zoneOverlays[frame or rawget(_G, "BattlefieldMapFrame")]
end

function Views.GetMinimapOverlay()
    return AuxiliaryMapOverlays.minimap
end

function Views.GetWorldMapPins()
    return worldMapPinsState.clusters or {}
end

function Views.GetWorldMapControls()
    if mapControlsState.active then
        EnsureWorldMapControls()
    end
    return worldMapControls
end

function Views.GetDelveWorldMapPins()
    return worldMapPinsState.delveClusters or {}
end

function Views.GetWorldMapBossPins()
    return worldMapPinsState.bossPins or {}
end

local function BuildDungeonWorldRoute(module, mapID)
    if not module or type(Dungeon.GetInstancesForFloorMap) ~= "function" then
        return nil
    end
    local instances = Dungeon:GetInstancesForFloorMap(mapID)
    if #instances == 0 then
        return nil
    end
    local selectedInstance = type(Dungeon.GetSelectedInstance) == "function"
        and Dungeon:GetSelectedInstance(module) or nil
    local instance
    if selectedInstance then
        for _, candidate in ipairs(instances) do
            if candidate == selectedInstance or candidate.id == selectedInstance.id then
                instance = candidate
                break
            end
        end
    end
    instance = instance or instances[1]
    if not instance then
        return nil
    end
    local variantKey = "full"
    local difficultyKey
    if type(Dungeon.GetSelectedDifficultyKey) == "function" then
        local ok, value = pcall(Dungeon.GetSelectedDifficultyKey, Dungeon, module, instance)
        if ok then
            difficultyKey = value
        end
    end
    local lockouts = {}
    if type(Dungeon.GetSavedLockouts) == "function" then
        local ok, value = pcall(Dungeon.GetSavedLockouts, Dungeon)
        if ok and type(value) == "table" then
            lockouts = value
        end
    end
    local killSummary = { defeated = {}, killedCount = 0, total = 0 }
    if type(Dungeon.GetDifficultyKillSummary) == "function" then
        local ok, value = pcall(Dungeon.GetDifficultyKillSummary, Dungeon,
            module, instance, difficultyKey, lockouts)
        if ok and type(value) == "table" then
            killSummary = value
        end
    end
    local selectedBoss
    if type(Dungeon.GetSelectedBossIndex) == "function" then
        local ok, value = pcall(Dungeon.GetSelectedBossIndex, Dungeon, module, instance)
        if ok then
            selectedBoss = value
        end
    end
    local order = Dungeon:GetVariantBossIndexes(instance, variantKey)
    local nextAlive
    local killedParts = {}
    for _, bossIndex in ipairs(order or {}) do
        local defeated = type(killSummary.defeated) == "table"
            and killSummary.defeated[bossIndex] ~= nil
        if defeated then
            killedParts[#killedParts + 1] = tostring(bossIndex)
        elseif not nextAlive then
            nextAlive = bossIndex
        end
    end
    local segments = type(Dungeon.GetFloorRouteSegments) == "function"
        and Dungeon:GetFloorRouteSegments(instance, variantKey, mapID) or {}
    local legs = {}
    for segmentIndex, segment in ipairs(segments) do
        local bossIndex = segment.bossIndex
        local killed = bossIndex ~= nil and type(killSummary.defeated) == "table"
            and killSummary.defeated[bossIndex] ~= nil
        local red, green, blue = RouteStepColor(bossIndex or segmentIndex)
        local color, width
        if bossIndex ~= nil and bossIndex == selectedBoss then
            color, width = { red, green, blue, 1 }, ROUTE.activeWidth
        elseif killed then
            color, width = { 0.62, 0.66, 0.74, 0.36 }, ROUTE.dimWidth
        elseif selectedBoss then
            color, width = { red, green, blue, 0.72 }, ROUTE.lineWidth
        elseif bossIndex ~= nil and bossIndex == nextAlive then
            color, width = { red, green, blue, 0.98 }, ROUTE.activeWidth - 0.1
        else
            color, width = { red, green, blue, 0.92 }, ROUTE.lineWidth
        end
        local points = segment.points or {}
        for index = 2, #points do
            local first, second = points[index - 1], points[index]
            local dx = second[1] - first[1]
            local dy = second[2] - first[2]
            if math.abs(dx) + math.abs(dy) > 0.0001 then
                legs[#legs + 1] = {
                    x1 = first[1], y1 = first[2],
                    x2 = second[1], y2 = second[2],
                    color = color,
                    width = width,
                }
            end
        end
    end
    if #legs == 0 then
        -- Some clients/routes have pins but no map-specific route segments
        -- (or the segments target another floor mapID). Keep the custom map's
        -- connected boss-to-boss fallback so the official world map overlay
        -- still shows the route line instead of going blank.
        local previous
        for _, bossIndex in ipairs(order or {}) do
            local boss = instance.bosses and instance.bosses[bossIndex]
            local pin = boss and boss.pin
            if boss and pin and pin.mapID == mapID then
                local killed = type(killSummary.defeated) == "table"
                    and killSummary.defeated[bossIndex] ~= nil
                local selected = bossIndex == selectedBoss
                local isNext = not killed and not selected and bossIndex == nextAlive
                if previous then
                    local fr, fg, fb = RouteStepColor(bossIndex)
                    local color, width
                    if selected then
                        color, width = { fr, fg, fb, 1 }, ROUTE.activeWidth
                    elseif killed then
                        color, width = { 0.62, 0.66, 0.74, 0.36 }, ROUTE.dimWidth
                    elseif selectedBoss then
                        color, width = { fr, fg, fb, 0.72 }, ROUTE.lineWidth
                    elseif isNext then
                        color, width = { fr, fg, fb, 0.98 }, ROUTE.activeWidth - 0.1
                    else
                        color, width = { fr, fg, fb, 0.92 }, ROUTE.lineWidth
                    end
                    legs[#legs + 1] = {
                        x1 = previous.x, y1 = previous.y,
                        x2 = pin.x, y2 = pin.y,
                        color = color,
                        width = width,
                    }
                end
                previous = pin
            end
        end
    end
    if #legs == 0 then
        return nil
    end
    local key = table.concat({
        tostring(instance.id or 0),
        tostring(mapID),
        tostring(selectedBoss or 0),
        tostring(difficultyKey or ""),
        table.concat(killedParts, ","),
    }, ":")
    return legs, key
end

local function ResolveWorldMapRoute(mapID)
    if not GetWorldMapFilter("route") then
        return nil
    end
    local module = WorldMapModule()
    if not GetRouteMapSetting(module, "route", true) then
        return nil
    end
    local Navigation = rawget(ns, "Navigation")
    if navigationOverlayState.active and Navigation
        and type(Navigation.GetRouteLegsForMap) == "function" then
        local enabled = module and module.settings and module.settings.enabled
            and module.settings.enabled["dungeon.navigation"] == true
        if enabled then
            local ok, legs, key = pcall(Navigation.GetRouteLegsForMap, Navigation, module, mapID)
            if ok and type(legs) == "table" and #legs > 0 then
                return {
                    mapID = mapID,
                    legs = legs,
                    owner = "navigation",
                    key = "navigation:" .. tostring(key),
                }
            end
        end
    end
    if worldMapOverlay.route and worldMapOverlay.route.mapID == mapID then
        local explicit = worldMapOverlay.route
        return {
            mapID = mapID,
            legs = explicit.legs,
            owner = explicit.owner,
            key = "explicit:" .. tostring(explicit.owner or "") .. ":" .. tostring(mapID),
        }
    end
    local worldEnabled = module and module.settings and module.settings.enabled
        and module.settings.enabled["dungeon.worldMap"] == true
    if worldEnabled then
        local legs, key = BuildDungeonWorldRoute(module, mapID)
        if type(legs) == "table" and #legs > 0 then
            return {
                mapID = mapID,
                legs = legs,
                owner = "dungeonAuto",
                key = "auto:" .. tostring(key),
            }
        end
    end
    return nil
end

local OVERLAY_NAV_ARROW_TEXTURE = ROUTE.markerTexture

local function OverlayLegStyle(leg)
    local color = type(leg.color) == "table" and leg.color or nil
    return {
        r = color and ReadNumber(color[1]) or 0.16,
        g = color and ReadNumber(color[2]) or 0.72,
        b = color and ReadNumber(color[3]) or 1,
        a = color and ReadNumber(color[4]) or 0.95,
        w = ReadNumber(leg.width) or ROUTE.lineWidth,
    }
end

local function SameOverlayStyle(first, second)
    return math.abs(first.r - second.r) < 0.01
        and math.abs(first.g - second.g) < 0.01
        and math.abs(first.b - second.b) < 0.01
        and math.abs(first.a - second.a) < 0.01
        and math.abs(first.w - second.w) < 0.01
end

local function NearlySamePoint(x1, y1, x2, y2)
    return math.abs(x1 - x2) < 0.0001 and math.abs(y1 - y2) < 0.0001
end

local function BuildOverlayPaths(legs)
    local paths = {}
    local current = nil
    for _, leg in ipairs(legs or {}) do
        local x1, y1 = ReadNumber(leg.x1), ReadNumber(leg.y1)
        local x2, y2 = ReadNumber(leg.x2), ReadNumber(leg.y2)
        if x1 and y1 and x2 and y2 then
            local style = OverlayLegStyle(leg)
            if current and NearlySamePoint(current.lastX, current.lastY, x1, y1)
                and SameOverlayStyle(current.style, style)
            then
                current.points[#current.points + 1] = { x2, y2 }
                current.lastX, current.lastY = x2, y2
            else
                current = {
                    points = { { x1, y1 }, { x2, y2 } },
                    style = style,
                    lastX = x2,
                    lastY = y2,
                }
                paths[#paths + 1] = current
            end
        end
    end
    for _, path in ipairs(paths) do
        path.smooth = SmoothRoutePoints(path.points, #path.points <= 64 and 2 or 1)
    end
    return paths
end

local function EnsureOverlayLine(overlay, index, sublevel)
    local line = overlay.lines[index]
    if not line then
        line = CreateRouteLineObject(overlay.frame, "OVERLAY", sublevel or 1)
        overlay.lines[index] = line
    end
    return line
end

local function DrawOverlaySegment(overlay, index, x1, y1, x2, y2,
    canvasWidth, canvasHeight, width, red, green, blue, alpha, sublevel)
    local startX, startY = x1 * canvasWidth, -y1 * canvasHeight
    local endX, endY = x2 * canvasWidth, -y2 * canvasHeight
    local dx, dy = endX - startX, endY - startY
    local length = math.sqrt(dx * dx + dy * dy)
    if length <= 0.5 then
        return false
    end
    width = ReadNumber(width) or 2
    local line = EnsureOverlayLine(overlay, index, sublevel)
    if not line then
        return false
    end
    if IsNativeRouteLine(line) then
        return DrawNativeRouteLine(line, overlay.frame,
            startX, startY, endX, endY, width, red, green, blue, alpha)
    end
    return DrawTextureRouteLine(line, overlay.frame,
        startX, startY, endX, endY, width, red, green, blue, alpha)
end

UpdateCanvasMapOverlay = function(overlay, elapsed, targetFrame)
    overlay = overlay or worldMapOverlay
    if not overlay.frame then
        return
    end
    local worldMap = targetFrame or rawget(_G, "WorldMapFrame")
    if not worldMap then
        HideCanvasMapOverlay(overlay)
        return
    end
    if type(worldMap.IsShown) == "function" then
        local okShown, shown = pcall(worldMap.IsShown, worldMap)
        if okShown and not shown then
            HideCanvasMapOverlay(overlay)
            return
        end
    end
    local mapID
    if type(worldMap.GetMapID) == "function" then
        local okMap, current = pcall(worldMap.GetMapID, worldMap)
        if okMap then
            mapID = current
        end
    end
    local canvas = overlay.canvas
    if not canvas then
        return
    end
    local width = (type(canvas.GetWidth) == "function" and tonumber(canvas:GetWidth())) or 0
    local height = (type(canvas.GetHeight) == "function" and tonumber(canvas:GetHeight())) or 0
    if width <= 0 or height <= 0 then
        HideCanvasMapOverlay(overlay)
        return
    end
    local stepElapsed = math.max(0, math.min(tonumber(elapsed) or 0, 0.1))
    overlay.resolveClock = (overlay.resolveClock or 0) + stepElapsed
    if overlay.forceResolve or overlay.resolvedMapID ~= mapID
        or (overlay.resolveClock or 0) >= 0.5 then
        overlay.resolveClock = 0
        overlay.forceResolve = false
        overlay.resolvedMapID = mapID
        local okResolve, resolved = pcall(ResolveWorldMapRoute, mapID)
        overlay.resolvedRoute = okResolve and resolved or nil
    end
    local route = overlay.resolvedRoute
    if not route or type(route.legs) ~= "table" or #route.legs == 0
        or mapID ~= route.mapID then
        overlay.routeKey = nil
        HideCanvasMapOverlay(overlay)
        return
    end
    local activeKey = (route.key or ("route:" .. tostring(mapID)))
        .. ":" .. tostring(mapID)
    if overlay.routeKey ~= activeKey then
        overlay.routeKey = activeKey
        overlay.dirty = true
        overlay.distance = 0
        overlay.clock = 0
    end
    if overlay.width ~= width or overlay.height ~= height or overlay.dirty then
        overlay.width = width
        overlay.height = height
        overlay.dirty = false
        local paths = BuildOverlayPaths(route.legs)
        overlay.paths = paths
        local isNavigation = route.owner == "navigation"
        local lineIndex, arrowIndex = 0, 0
        local animLegs = {}
        local animTotal = 0
        local firstPoint = nil
        for _, path in ipairs(paths) do
            local smooth = path.smooth or {}
            local style = path.style
            for index = 2, #smooth do
                local first, second = smooth[index - 1], smooth[index]
                local dx = (second[1] - first[1]) * width
                local dy = (second[2] - first[2]) * height
                local length = math.sqrt(dx * dx + dy * dy)
                if length > 0.5 then
                    lineIndex = lineIndex + 1
                    DrawOverlaySegment(overlay, lineIndex,
                        first[1], first[2], second[1], second[2],
                        width, height, style.w + ROUTE.outline,
                        0.02, 0.03, 0.05, style.a * ROUTE.outlineAlpha, 2)
                    lineIndex = lineIndex + 1
                    DrawOverlaySegment(overlay, lineIndex,
                        first[1], first[2], second[1], second[2],
                        width, height, style.w,
                        style.r, style.g, style.b, style.a, 3)
                    animLegs[#animLegs + 1] = {
                        x1 = first[1], y1 = first[2],
                        x2 = second[1], y2 = second[2],
                        length = length,
                    }
                    animTotal = animTotal + length
                    if not firstPoint then
                        firstPoint = { first[1], first[2] }
                    end
                end
            end
            if isNavigation and #smooth >= 2 then
                local spacing = 72
                local nextArrow = 34
                local traversed = 0
                for index = 2, #smooth do
                    local first, second = smooth[index - 1], smooth[index]
                    local dx = (second[1] - first[1]) * width
                    local dy = (second[2] - first[2]) * height
                    local length = math.sqrt(dx * dx + dy * dy)
                    if length > 0.5 then
                        while nextArrow <= traversed + length do
                            local ratio = (nextArrow - traversed) / length
                            local ax = first[1] + (second[1] - first[1]) * ratio
                            local ay = first[2] + (second[2] - first[2]) * ratio
                            arrowIndex = arrowIndex + 1
                            local arrow = overlay.arrows[arrowIndex]
                            if not arrow then
                                arrow = UI:CreateTextureRegion(overlay.frame, nil, "OVERLAY", nil, 5)
                                overlay.arrows[arrowIndex] = arrow
                            end
                            if arrow.SetTexture then
                                pcall(arrow.SetTexture, arrow, OVERLAY_NAV_ARROW_TEXTURE)
                            end
                            if arrow.SetSize then
                                pcall(arrow.SetSize, arrow, ROUTE.arrowSize, ROUTE.arrowSize)
                            end
                            if arrow.SetTexCoord then
                                pcall(arrow.SetTexCoord, arrow, 0, 1, 0, 1)
                            end
                            if arrow.ClearAllPoints then pcall(arrow.ClearAllPoints, arrow) end
                            if arrow.SetPoint then
                                pcall(arrow.SetPoint, arrow, "CENTER", overlay.frame, "TOPLEFT",
                                    ax * width, -ay * height)
                            end
                            if arrow.SetRotation then
                                pcall(arrow.SetRotation, arrow, Atan2(-dy, dx))
                            end
                            if arrow.SetVertexColor then
                                pcall(arrow.SetVertexColor, arrow,
                                    style.r, style.g, style.b, 0.98)
                            end
                            SetShown(arrow, true)
                            nextArrow = nextArrow + spacing
                        end
                        traversed = traversed + length
                    end
                end
            end
        end
        for index = lineIndex + 1, #overlay.lines do
            SetShown(overlay.lines[index], false)
        end
        for index = arrowIndex + 1, #overlay.arrows do
            SetShown(overlay.arrows[index], false)
        end
        overlay.animLegs = animLegs
        overlay.animTotal = animTotal
        if isNavigation and firstPoint then
            local startMarker = overlay.startMarker
            if not startMarker then
                startMarker = UI:CreateTextureRegion(overlay.frame, nil, "OVERLAY", nil, 6)
                overlay.startMarker = startMarker
            end
            if startMarker.SetTexture then
                pcall(startMarker.SetTexture, startMarker, ROUTE.startTexture)
            end
            if startMarker.SetSize then
                pcall(startMarker.SetSize, startMarker, ROUTE.startSize, ROUTE.startSize)
            end
            if startMarker.SetBlendMode then
                pcall(startMarker.SetBlendMode, startMarker, "ADD")
            end
            if startMarker.ClearAllPoints then pcall(startMarker.ClearAllPoints, startMarker) end
            if startMarker.SetPoint then
                pcall(startMarker.SetPoint, startMarker, "CENTER", overlay.frame, "TOPLEFT",
                    firstPoint[1] * width, -firstPoint[2] * height)
            end
            if startMarker.SetVertexColor then
                pcall(startMarker.SetVertexColor, startMarker, 0.16, 0.72, 1, 0.85)
            end
            SetShown(startMarker, true)
        elseif overlay.startMarker then
            SetShown(overlay.startMarker, false)
        end
    end
    local marker = overlay.marker
    if not marker then
        marker = UI:CreateTextureRegion(overlay.frame, nil, "OVERLAY", nil, 6)
        overlay.marker = marker
    end
    if marker.SetTexture then
        pcall(marker.SetTexture, marker, ROUTE.markerTexture)
    end
    if marker.SetSize then
        pcall(marker.SetSize, marker, ROUTE.markerSize, ROUTE.markerSize)
    end
    local trailLines = EnsureTrailLines(overlay, "trailLines", overlay.frame)
    overlay.trail = trailLines[1]
    local showAnimation = GetRouteMapSetting(WorldMapModule(), "animation", true)
    if not showAnimation then
        SetShown(marker, false)
        HideTrailLines(trailLines)
        return
    end
    local animLegs = overlay.animLegs or route.legs
    local total = tonumber(overlay.animTotal) or 0
    if total <= 0 then
        for _, leg in ipairs(animLegs) do
            local dx = (leg.x2 - leg.x1) * width
            local dy = (leg.y2 - leg.y1) * height
            total = total + math.sqrt(dx * dx + dy * dy)
        end
    end
    if total <= 0 then
        SetShown(marker, false)
        HideTrailLines(trailLines)
        return
    end
    elapsed = math.max(0, math.min(tonumber(elapsed) or 0, 0.1))
    overlay.distance = ((overlay.distance or 0) + elapsed * ROUTE.animSpeed) % total
    overlay.clock = (overlay.clock or 0) + elapsed
    local x, y, dirX, dirY = SampleAnimationPath(animLegs, total, overlay.distance)
    if not x or not y then
        SetShown(marker, false)
        HideTrailLines(trailLines)
        return
    end
    local px, py = x * width, -y * height
    if marker.ClearAllPoints then pcall(marker.ClearAllPoints, marker) end
    if marker.SetPoint then
        pcall(marker.SetPoint, marker, "CENTER", overlay.frame, "TOPLEFT", px, py)
    end
    if dirX and dirY and marker.SetRotation then
        local dx, dy = dirX * width, dirY * height
        if math.abs(dx) + math.abs(dy) > 0.0001 then
            pcall(marker.SetRotation, marker, Atan2(-dy, dx))
        end
    end
    local pulse = 0.88 + 0.12 * math.sin((overlay.clock or 0) * 6)
    if marker.SetVertexColor then
        pcall(marker.SetVertexColor, marker, 0.95, 0.99, 1, pulse)
    end
    DrawTrailLines(trailLines, animLegs, total, overlay.distance, ROUTE.trailLength,
        function(nx, ny) return nx * width, -ny * height end,
        overlay.frame, ROUTE.trailWidth, 0.62, 0.90, 1, pulse * 0.75)
    SetShown(marker, true)
end

UpdateWorldMapOverlay = function(elapsed)
    return UpdateCanvasMapOverlay(worldMapOverlay, elapsed, rawget(_G, "WorldMapFrame"))
end

local function EnsureCanvasMapOverlay(overlay, targetFrame)
    if not overlay or not targetFrame or type(targetFrame.GetCanvas) ~= "function" then
        return nil
    end
    local ok, canvas = pcall(targetFrame.GetCanvas, targetFrame)
    if not ok or not canvas then
        return nil
    end
    if overlay.frame and overlay.canvas == canvas then
        return overlay
    end
    if overlay.frame and type(overlay.frame.Hide) == "function" then
        pcall(overlay.frame.Hide, overlay.frame)
    end
    local frame = UI:CreatePanel(canvas, {
        variant = "transparent",
        width = 100,
        height = 100,
    })
    if not frame then
        return nil
    end
    if type(frame.SetAllPoints) == "function" then
        pcall(frame.SetAllPoints, frame, canvas)
    end
    if type(frame.EnableMouse) == "function" then
        pcall(frame.EnableMouse, frame, false)
    end
    if type(frame.SetFrameLevel) == "function" then
        local level = (type(canvas.GetFrameLevel) == "function" and tonumber(canvas:GetFrameLevel())) or 1
        pcall(frame.SetFrameLevel, frame, level + 2)
    end
    if type(frame.SetScript) == "function" then
        frame:SetScript("OnUpdate", function(_, elapsed)
            UpdateCanvasMapOverlay(overlay, elapsed, targetFrame)
        end)
    end
    overlay.frame = frame
    overlay.canvas = canvas
    overlay.lines = {}
    overlay.arrows = {}
    overlay.startMarker = nil
    overlay.paths = {}
    overlay.animLegs = nil
    overlay.animTotal = 0
    overlay.marker = nil
    overlay.trail = nil
    overlay.trailLines = {}
    overlay.width = 0
    overlay.height = 0
    overlay.dirty = true
    overlay.resolvedRoute = nil
    overlay.routeKey = nil
    overlay.resolvedMapID = nil
    overlay.forceResolve = true
    overlay.resolveClock = 0
    return overlay
end

function EnsureWorldMapOverlay()
    return EnsureCanvasMapOverlay(worldMapOverlay, rawget(_G, "WorldMapFrame"))
end

function AuxiliaryMapOverlays.ReadVectorXY(value)
    if type(value) ~= "table" and type(value) ~= "userdata" then
        return nil
    end
    if type(value.GetXY) == "function" then
        local ok, x, y = pcall(value.GetXY, value)
        x, y = ReadNumber(x), ReadNumber(y)
        if ok and x and y then
            return x, y
        end
    end
    if type(value) == "table" then
        local x = ReadNumber(value.x or value[1])
        local y = ReadNumber(value.y or value[2])
        if x and y then
            return x, y
        end
    end
    return nil
end

function AuxiliaryMapOverlays.ReadMapPosition(position)
    return AuxiliaryMapOverlays.ReadVectorXY(position)
end

function AuxiliaryMapOverlays.ToWorldPosition(mapID, x, y)
    if not (C_Map and type(C_Map.GetWorldPosFromMapPos) == "function"
        and type(_G.CreateVector2D) == "function") then
        return nil
    end
    local okVec, vec = pcall(_G.CreateVector2D, x, y)
    if not okVec or not vec then
        return nil
    end
    local ok, continentID, worldPos = pcall(C_Map.GetWorldPosFromMapPos, mapID, vec)
    if not ok or not worldPos then
        return nil
    end
    local wx, wy = AuxiliaryMapOverlays.ReadVectorXY(worldPos)
    if not wx or not wy then
        return nil
    end
    return wx, wy, continentID
end

function AuxiliaryMapOverlays.FrameIsShown(frame)
    if not frame then
        return false
    end
    if type(frame.IsShown) == "function" then
        local ok, shown = pcall(frame.IsShown, frame)
        return ok and shown == true
    end
    return true
end

function AuxiliaryMapOverlays.GetMinimapMapID()
    local mapID
    if C_Minimap and type(C_Minimap.GetUiMapID) == "function" then
        local ok, value = pcall(C_Minimap.GetUiMapID)
        mapID = ok and ReadNumber(value) or nil
    end
    if (not mapID or mapID <= 0) and C_Map and type(C_Map.GetBestMapForUnit) == "function" then
        local ok, value = pcall(C_Map.GetBestMapForUnit, "player")
        mapID = ok and ReadNumber(value) or mapID
    end
    if not mapID or mapID <= 0 then
        return nil
    end
    return math.floor(mapID)
end

function AuxiliaryMapOverlays.GetMinimapContext()
    local mapID = AuxiliaryMapOverlays.GetMinimapMapID()
    if not mapID then
        return nil
    end
    if not (C_Map and type(C_Map.GetPlayerMapPosition) == "function") then
        return nil
    end
    local ok, position = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
    if not ok then
        return nil
    end
    local px, py = AuxiliaryMapOverlays.ReadMapPosition(position)
    if not px or not py then
        return nil
    end
    return mapID, px, py
end

function AuxiliaryMapOverlays.ClipSegmentToCircle(x1, y1, x2, y2, radius)
    local dx, dy = x2 - x1, y2 - y1
    local a = dx * dx + dy * dy
    local radiusSq = radius * radius
    if a < 1e-6 then
        if x1 * x1 + y1 * y1 <= radiusSq then
            return x1, y1, x2, y2
        end
        return nil
    end
    local b = 2 * (x1 * dx + y1 * dy)
    local c = x1 * x1 + y1 * y1 - radiusSq
    local disc = b * b - 4 * a * c
    if disc < 0 then
        return nil
    end
    local root = math.sqrt(disc)
    local t1 = (-b - root) / (2 * a)
    local t2 = (-b + root) / (2 * a)
    local t0 = math.max(0, t1)
    local t3 = math.min(1, t2)
    if t0 >= t3 then
        return nil
    end
    return x1 + dx * t0, y1 + dy * t0, x1 + dx * t3, y1 + dy * t3
end

function AuxiliaryMapOverlays.DrawMinimapSegment(overlay, index, x1, y1, x2, y2,
    width, red, green, blue, alpha, sublevel)
    local line = EnsureOverlayLine(overlay, index, sublevel)
    if not line then
        return false
    end
    if IsNativeRouteLine(line) then
        return DrawNativeRouteLine(line, overlay.frame, x1, y1, x2, y2,
            width, red, green, blue, alpha)
    end
    return DrawTextureRouteLine(line, overlay.frame, x1, y1, x2, y2,
        width, red, green, blue, alpha)
end

function AuxiliaryMapOverlays.HideMinimapElements(overlay)
    if not overlay then
        return
    end
    for _, line in ipairs(overlay.lines or {}) do
        SetShown(line, false)
    end
    for _, arrow in ipairs(overlay.arrows or {}) do
        SetShown(arrow, false)
    end
    HideTrailLines(overlay.trailLines)
    SetShown(overlay.marker, false)
    SetShown(overlay.trail, false)
    overlay.segments = {}
    overlay.total = 0
end

function AuxiliaryMapOverlays.MinimapScreenPoint(mapID, x, y, playerWorldX, playerWorldY,
    radius, width, height, rotated, c, s)
    local wx, wy = AuxiliaryMapOverlays.ToWorldPosition(mapID, x, y)
    if not wx or not wy then
        return nil
    end
    local ox = (wx - playerWorldX) / radius
    local oy = (wy - playerWorldY) / radius
    if rotated then
        local rx = ox * c + oy * s
        local ry = oy * c - ox * s
        ox, oy = rx, ry
    end
    return ox * width * 0.5, oy * height * 0.5
end

function AuxiliaryMapOverlays.BuildMinimapGeometry(overlay, route, mapID, px, py, width, height)
    local playerWorldX, playerWorldY = AuxiliaryMapOverlays.ToWorldPosition(mapID, px, py)
    if not playerWorldX or not playerWorldY then
        AuxiliaryMapOverlays.HideMinimapElements(overlay)
        return false, 0
    end
    local radius = 100
    if C_Minimap and type(C_Minimap.GetViewRadius) == "function" then
        local ok, value = pcall(C_Minimap.GetViewRadius)
        local number = ok and ReadNumber(value) or nil
        if number and number > 0 then
            radius = number
        end
    end
    local rotated = false
    if type(GetCVar) == "function" then
        local ok, value = pcall(GetCVar, "rotateMinimap")
        rotated = ok and (value == "1" or value == 1 or value == true)
    end
    local facing = 0
    if rotated and type(GetPlayerFacing) == "function" then
        local ok, value = pcall(GetPlayerFacing)
        facing = ok and ReadNumber(value) or 0
    end
    local c, s = math.cos(facing), math.sin(facing)
    local maxR = math.max(4, math.min(width, height) * 0.5 - 3)
    local halfW, halfH = width * 0.5, height * 0.5
    local paths = BuildOverlayPaths(route.legs)
    local lineIndex, arrowIndex = 0, 0
    local segments, total = {}, 0
    for _, path in ipairs(paths) do
        local smooth = path.smooth or {}
        local style = path.style
        local previousX, previousY
        for index = 1, #smooth do
            local point = smooth[index]
            local sx, sy = AuxiliaryMapOverlays.MinimapScreenPoint(mapID, point[1], point[2],
                playerWorldX, playerWorldY, radius, width, height, rotated, c, s)
            if sx and sy then
                if previousX and previousY then
                    local cx1, cy1, cx2, cy2 = AuxiliaryMapOverlays.ClipSegmentToCircle(
                        previousX, previousY, sx, sy, maxR)
                    if cx1 and cy1 and cx2 and cy2 then
                        local tx1, ty1 = halfW + cx1, -halfH + cy1
                        local tx2, ty2 = halfW + cx2, -halfH + cy2
                        local dx, dy = tx2 - tx1, ty2 - ty1
                        local length = math.sqrt(dx * dx + dy * dy)
                        if length > 0.4 then
                            lineIndex = lineIndex + 1
                            AuxiliaryMapOverlays.DrawMinimapSegment(overlay, lineIndex, tx1, ty1, tx2, ty2,
                                style.w + ROUTE.outline, 0.02, 0.03, 0.05,
                                style.a * ROUTE.outlineAlpha, 2)
                            lineIndex = lineIndex + 1
                            AuxiliaryMapOverlays.DrawMinimapSegment(overlay, lineIndex, tx1, ty1, tx2, ty2,
                                style.w, style.r, style.g, style.b, style.a, 3)
                            segments[#segments + 1] = {
                                x1 = tx1, y1 = ty1,
                                x2 = tx2, y2 = ty2,
                                length = length,
                                style = style,
                            }
                            total = total + length
                        end
                    end
                end
                previousX, previousY = sx, sy
            else
                previousX, previousY = nil, nil
            end
        end
    end
    for index = lineIndex + 1, #overlay.lines do
        SetShown(overlay.lines[index], false)
    end
    local spacing = 64
    local nextArrow = 24
    local traversed = 0
    local arrowSize = math.max(10, ROUTE.arrowSize - 2)
    for _, segment in ipairs(segments) do
        local style = segment.style
        while nextArrow <= traversed + segment.length and arrowIndex < 40 do
            local ratio = (nextArrow - traversed) / segment.length
            local ax = segment.x1 + (segment.x2 - segment.x1) * ratio
            local ay = segment.y1 + (segment.y2 - segment.y1) * ratio
            arrowIndex = arrowIndex + 1
            local arrow = overlay.arrows[arrowIndex]
            if not arrow then
                arrow = UI:CreateTextureRegion(overlay.frame, nil, "OVERLAY", nil, 5)
                overlay.arrows[arrowIndex] = arrow
            end
            if arrow then
                if arrow.SetTexture then
                    pcall(arrow.SetTexture, arrow, ROUTE.markerTexture)
                end
                if arrow.SetSize then
                    pcall(arrow.SetSize, arrow, arrowSize, arrowSize)
                end
                if arrow.SetTexCoord then
                    pcall(arrow.SetTexCoord, arrow, 0, 1, 0, 1)
                end
                if arrow.ClearAllPoints then pcall(arrow.ClearAllPoints, arrow) end
                if arrow.SetPoint then
                    pcall(arrow.SetPoint, arrow, "CENTER", overlay.frame, "TOPLEFT", ax, ay)
                end
                if arrow.SetRotation then
                    pcall(arrow.SetRotation, arrow,
                        Atan2(segment.y2 - segment.y1, segment.x2 - segment.x1))
                end
                if arrow.SetVertexColor then
                    pcall(arrow.SetVertexColor, arrow, style.r, style.g, style.b, 0.98)
                end
                SetShown(arrow, true)
            end
            nextArrow = nextArrow + spacing
        end
        traversed = traversed + segment.length
    end
    for index = arrowIndex + 1, #overlay.arrows do
        SetShown(overlay.arrows[index], false)
    end
    overlay.segments = segments
    overlay.total = total
    overlay.animStyle = segments[1] and segments[1].style or nil
    if total <= 0 then
        AuxiliaryMapOverlays.HideMinimapElements(overlay)
        return false, 0
    end
    return true, total
end

function AuxiliaryMapOverlays.EnsureMinimapLayer(minimap)
    minimap = minimap or rawget(_G, "Minimap")
    if not minimap then
        return nil
    end
    local overlay = AuxiliaryMapOverlays.minimap
    local width = (type(minimap.GetWidth) == "function" and ReadNumber(minimap:GetWidth())) or 140
    local height = (type(minimap.GetHeight) == "function" and ReadNumber(minimap:GetHeight())) or width
    if width <= 0 then width = 140 end
    if height <= 0 then height = width end
    if overlay.frame and overlay.parent == minimap then
        if overlay.width ~= width or overlay.height ~= height then
            overlay.width, overlay.height = width, height
            if type(overlay.frame.SetSize) == "function" then
                pcall(overlay.frame.SetSize, overlay.frame, width, height)
            end
        end
        return overlay
    end
    if overlay.frame and type(overlay.frame.Hide) == "function" then
        pcall(overlay.frame.Hide, overlay.frame)
    end
    local layer = UI:CreatePanel(minimap, {
        variant = "transparent",
        width = width,
        height = height,
        point = "CENTER",
        relativeTo = minimap,
        relativePoint = "CENTER",
    })
    if not layer then
        return nil
    end
    if type(layer.EnableMouse) == "function" then
        pcall(layer.EnableMouse, layer, false)
    end
    if type(layer.SetFrameLevel) == "function" and type(minimap.GetFrameLevel) == "function" then
        local level = ReadNumber(minimap:GetFrameLevel()) or 1
        pcall(layer.SetFrameLevel, layer, level + 5)
    end
    local marker = UI:CreateTextureRegion(layer, nil, "OVERLAY", nil, 6)
    if marker then
        if marker.SetTexture then pcall(marker.SetTexture, marker, ROUTE.markerTexture) end
        if marker.SetSize then pcall(marker.SetSize, marker, ROUTE.markerSize, ROUTE.markerSize) end
        SetShown(marker, false)
    end
    if type(layer.SetScript) == "function" then
        layer:SetScript("OnUpdate", function(_, elapsed)
            AuxiliaryMapOverlays.UpdateMinimap(elapsed)
        end)
    end
    overlay.frame = layer
    overlay.parent = minimap
    overlay.lines = {}
    overlay.arrows = {}
    overlay.trailLines = {}
    overlay.marker = marker
    overlay.trail = nil
    overlay.segments = {}
    overlay.total = 0
    overlay.distance = 0
    overlay.clock = 0
    overlay.geometryClock = 0
    overlay.resolveClock = 0
    overlay.route = nil
    overlay.routeKey = nil
    overlay.mapID = nil
    overlay.width, overlay.height = width, height
    overlay.forceResolve = true
    EnsureTrailLines(overlay, "trailLines", layer)
    overlay.trail = overlay.trailLines[1]
    return overlay
end

AuxiliaryMapOverlays.HideMinimap = function()
    local overlay = AuxiliaryMapOverlays.minimap
    AuxiliaryMapOverlays.HideMinimapElements(overlay)
    if overlay.frame and type(overlay.frame.Hide) == "function" then
        pcall(overlay.frame.Hide, overlay.frame)
    end
    overlay.route = nil
    overlay.routeKey = nil
    overlay.mapID = nil
    overlay.forceResolve = true
    overlay.resolveClock = 0
end

AuxiliaryMapOverlays.UpdateMinimap = function(elapsed)
    local overlay = AuxiliaryMapOverlays.minimap
    if not overlay.frame then
        return
    end
    local minimap = rawget(_G, "Minimap")
    if not minimap or not AuxiliaryMapOverlays.FrameIsShown(minimap) then
        AuxiliaryMapOverlays.HideMinimap()
        return
    end
    elapsed = math.max(0, math.min(tonumber(elapsed) or 0, 0.1))
    local width = (type(minimap.GetWidth) == "function" and ReadNumber(minimap:GetWidth())) or 140
    local height = (type(minimap.GetHeight) == "function" and ReadNumber(minimap:GetHeight())) or width
    if width <= 0 or height <= 0 then
        AuxiliaryMapOverlays.HideMinimap()
        return
    end
    if overlay.width ~= width or overlay.height ~= height then
        overlay.width, overlay.height = width, height
        if type(overlay.frame.SetSize) == "function" then
            pcall(overlay.frame.SetSize, overlay.frame, width, height)
        end
    end
    overlay.resolveClock = (overlay.resolveClock or 0) + elapsed
    local needResolve = overlay.forceResolve or not overlay.route or overlay.resolveClock >= 0.25
    if needResolve then
        overlay.forceResolve = false
        overlay.resolveClock = 0
        local mapID, px, py = AuxiliaryMapOverlays.GetMinimapContext()
        local route = mapID and ResolveWorldMapRoute(mapID) or nil
        if not route or type(route.legs) ~= "table" or #route.legs == 0 then
            AuxiliaryMapOverlays.HideMinimap()
            return
        end
        overlay.route = route
        overlay.mapID = mapID
        local key = route.key or ("route:" .. tostring(mapID))
        if overlay.routeKey ~= key then
            overlay.routeKey = key
            overlay.distance = 0
            overlay.clock = 0
        end
        if not px or not py then
            AuxiliaryMapOverlays.HideMinimapElements(overlay)
            return
        end
        local built = AuxiliaryMapOverlays.BuildMinimapGeometry(overlay, route, mapID, px, py, width, height)
        overlay.geometryClock = 0
        if not built then
            return
        end
    else
        overlay.geometryClock = (overlay.geometryClock or 0) + elapsed
        if overlay.geometryClock >= 0.1 then
            overlay.geometryClock = 0
            local mapID, px, py = AuxiliaryMapOverlays.GetMinimapContext()
            if not mapID or not px or not py then
                AuxiliaryMapOverlays.HideMinimapElements(overlay)
            elseif mapID ~= overlay.mapID then
                overlay.forceResolve = true
                AuxiliaryMapOverlays.HideMinimapElements(overlay)
            elseif overlay.route then
                AuxiliaryMapOverlays.BuildMinimapGeometry(overlay, overlay.route, mapID, px, py, width, height)
            end
        end
    end
    local total = overlay.total or 0
    if total <= 0 or #(overlay.segments or {}) == 0 then
        SetShown(overlay.marker, false)
        HideTrailLines(overlay.trailLines)
        return
    end
    if not GetRouteMapSetting(WorldMapModule(), "animation", true) then
        SetShown(overlay.marker, false)
        HideTrailLines(overlay.trailLines)
        return
    end
    overlay.distance = ((overlay.distance or 0) + elapsed * ROUTE.animSpeed) % total
    overlay.clock = (overlay.clock or 0) + elapsed
    local pulse = 0.88 + 0.12 * math.sin((overlay.clock or 0) * 6)
    local x, y, dirX, dirY = SampleAnimationPath(overlay.segments, total, overlay.distance)
    local marker = overlay.marker
    if not x or not y or not marker then
        SetShown(marker, false)
        HideTrailLines(overlay.trailLines)
        return
    end
    if marker.ClearAllPoints then pcall(marker.ClearAllPoints, marker) end
    if marker.SetPoint then
        pcall(marker.SetPoint, marker, "CENTER", overlay.frame, "TOPLEFT", x, y)
    end
    if dirX and dirY and marker.SetRotation then
        if math.abs(dirX) + math.abs(dirY) > 0.0001 then
            pcall(marker.SetRotation, marker, Atan2(dirY, dirX))
        end
    end
    if marker.SetTexture then pcall(marker.SetTexture, marker, ROUTE.markerTexture) end
    if marker.SetSize then pcall(marker.SetSize, marker, ROUTE.markerSize, ROUTE.markerSize) end
    if marker.SetVertexColor then
        pcall(marker.SetVertexColor, marker, 0.95, 0.99, 1, pulse)
    end
    SetShown(marker, true)
    local style = overlay.animStyle or { r = 0.62, g = 0.90, b = 1 }
    DrawTrailLines(overlay.trailLines, overlay.segments, total, overlay.distance,
        ROUTE.trailLength, function(nx, ny) return nx, ny end, overlay.frame,
        ROUTE.trailWidth, style.r or 0.62, style.g or 0.90, style.b or 1,
        pulse * 0.75)
end

AuxiliaryMapOverlays.RefreshMinimap = function()
    local minimap = rawget(_G, "Minimap")
    if not minimap or not AuxiliaryMapOverlays.FrameIsShown(minimap) then
        AuxiliaryMapOverlays.HideMinimap()
        return false
    end
    local mapID = AuxiliaryMapOverlays.GetMinimapMapID()
    if not mapID then
        AuxiliaryMapOverlays.HideMinimap()
        return false
    end
    local route = ResolveWorldMapRoute(mapID)
    if not route or type(route.legs) ~= "table" or #route.legs == 0 then
        AuxiliaryMapOverlays.HideMinimap()
        return false
    end
    local overlay = AuxiliaryMapOverlays.EnsureMinimapLayer(minimap)
    if not overlay then
        return false
    end
    if type(overlay.frame.Show) == "function" then
        pcall(overlay.frame.Show, overlay.frame)
    end
    overlay.forceResolve = true
    AuxiliaryMapOverlays.UpdateMinimap(0)
    return true
end

function AuxiliaryMapOverlays.NewCanvasOverlayState()
    return {
        frame = nil,
        canvas = nil,
        lines = {},
        arrows = {},
        paths = {},
        trailLines = {},
        animTotal = 0,
        width = 0,
        height = 0,
        dirty = true,
        distance = 0,
        clock = 0,
        forceResolve = true,
        resolveClock = 0,
    }
end

function AuxiliaryMapOverlays.GetZoneMapOverlay(frame)
    local overlay = AuxiliaryMapOverlays.zoneOverlays[frame]
    if not overlay then
        overlay = AuxiliaryMapOverlays.NewCanvasOverlayState()
        AuxiliaryMapOverlays.zoneOverlays[frame] = overlay
    end
    return overlay
end

function AuxiliaryMapOverlays.HookZoneMapFrame(frame)
    if not frame or AuxiliaryMapOverlays.zoneFramesHooked[frame] then
        return
    end
    AuxiliaryMapOverlays.zoneFramesHooked[frame] = true
    local overlay = AuxiliaryMapOverlays.GetZoneMapOverlay(frame)
    if type(frame.HookScript) == "function" then
        frame:HookScript("OnShow", function()
            if not AuxiliaryMapOverlays.FrameIsShown(frame) then
                return
            end
            if type(InCombatLockdown) == "function" then
                local ok, value = pcall(InCombatLockdown)
                if ok and value == true then
                    return
                end
            end
            if EnsureCanvasMapOverlay(overlay, frame) then
                overlay.forceResolve = true
                overlay.dirty = true
                UpdateCanvasMapOverlay(overlay, 0, frame)
            end
        end)
        frame:HookScript("OnHide", function()
            HideCanvasMapOverlay(overlay)
        end)
    end
end

function AuxiliaryMapOverlays.HookMinimapFrame(minimap)
    if not minimap or AuxiliaryMapOverlays.minimapFramesHooked[minimap] then
        return
    end
    AuxiliaryMapOverlays.minimapFramesHooked[minimap] = true
    if type(minimap.HookScript) == "function" then
        minimap:HookScript("OnShow", function()
            AuxiliaryMapOverlays.RefreshMinimap()
        end)
        minimap:HookScript("OnHide", function()
            AuxiliaryMapOverlays.HideMinimap()
        end)
    end
end

function AuxiliaryMapOverlays.InstallEventHook()
    if AuxiliaryMapOverlays.eventHooked then
        return
    end
    if ns.frame and type(ns.frame.HookScript) == "function" then
        AuxiliaryMapOverlays.eventHooked = true
        ns.frame:HookScript("OnEvent", function(_, event)
            if event == "ADDON_LOADED" or event == "PLAYER_LOGIN"
                or event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED"
                or event == "ZONE_CHANGED_NEW_AREA" or event == "ZONE_CHANGED_INDOORS"
                or event == "CVAR_UPDATE" or event == "PLAYER_REGEN_ENABLED" then
                if RefreshAuxiliaryMapOverlays then
                    RefreshAuxiliaryMapOverlays()
                end
            end
        end)
    end
end

AuxiliaryMapOverlays.InstallHooks = function()
    AuxiliaryMapOverlays.InstallEventHook()
    for _, name in ipairs(AuxiliaryMapOverlays.frameNames) do
        AuxiliaryMapOverlays.HookZoneMapFrame(rawget(_G, name))
    end
    AuxiliaryMapOverlays.HookMinimapFrame(rawget(_G, "Minimap"))
end

RefreshAuxiliaryMapOverlays = function()
    AuxiliaryMapOverlays.InstallHooks()
    local inCombat = false
    if type(InCombatLockdown) == "function" then
        local ok, value = pcall(InCombatLockdown)
        inCombat = ok and value == true
    end
    for _, name in ipairs(AuxiliaryMapOverlays.frameNames) do
        local frame = rawget(_G, name)
        if frame then
            local overlay = AuxiliaryMapOverlays.zoneOverlays[frame] or AuxiliaryMapOverlays.GetZoneMapOverlay(frame)
            if AuxiliaryMapOverlays.FrameIsShown(frame) then
                if overlay.frame then
                    overlay.forceResolve = true
                    overlay.dirty = true
                    UpdateCanvasMapOverlay(overlay, 0, frame)
                elseif not inCombat and EnsureCanvasMapOverlay(overlay, frame) then
                    overlay.forceResolve = true
                    overlay.dirty = true
                    UpdateCanvasMapOverlay(overlay, 0, frame)
                end
            else
                HideCanvasMapOverlay(overlay)
            end
        end
    end
    AuxiliaryMapOverlays.RefreshMinimap()
end

local function SetWorldMapRoute(mapID, legs, owner)
    local copy = {}
    for _, leg in ipairs(legs or {}) do
        if tonumber(leg.x1) and tonumber(leg.y1) and tonumber(leg.x2) and tonumber(leg.y2) then
            copy[#copy + 1] = {
                x1 = leg.x1, y1 = leg.y1,
                x2 = leg.x2, y2 = leg.y2,
                color = type(leg.color) == "table" and leg.color or nil,
                width = tonumber(leg.width),
            }
        end
    end
    if type(mapID) ~= "number" or #copy == 0 then
        worldMapOverlay.route = nil
        worldMapOverlay.forceResolve = true
        worldMapOverlay.routeKey = nil
        HideWorldMapOverlay()
        if RefreshAuxiliaryMapOverlays then
            pcall(RefreshAuxiliaryMapOverlays)
        end
        return false
    end
    local overlay = EnsureWorldMapOverlay()
    if not overlay then
        return false
    end
    overlay.route = {
        mapID = mapID,
        legs = copy,
        owner = owner,
    }
    overlay.distance = 0
    overlay.clock = 0
    overlay.dirty = true
    overlay.forceResolve = true
    overlay.routeKey = nil
    if RefreshAuxiliaryMapOverlays then
        pcall(RefreshAuxiliaryMapOverlays)
    end
    return true
end

local function ClearWorldMapRoute(owner)
    if owner and worldMapOverlay.route and worldMapOverlay.route.owner ~= owner then
        return
    end
    worldMapOverlay.route = nil
    worldMapOverlay.forceResolve = true
    worldMapOverlay.routeKey = nil
    HideWorldMapOverlay()
    if RefreshAuxiliaryMapOverlays then
        pcall(RefreshAuxiliaryMapOverlays)
    end
end

local function UpdateMapColumnLayout(panel, mapHeight)
    if not panel then
        return
    end
    mapHeight = tonumber(mapHeight) or MAP_DEFAULT_HEIGHT
    if mapHeight < 80 then
        mapHeight = 80
    end
    panel.mapAreaHeight = mapHeight
    if panel.mapArea then
        if type(panel.mapArea.SetWidth) == "function" then
            pcall(panel.mapArea.SetWidth, panel.mapArea, MAP_AREA_WIDTH)
        end
        if type(panel.mapArea.SetHeight) == "function" then
            pcall(panel.mapArea.SetHeight, panel.mapArea, mapHeight)
        end
    end
    local overlayFooter = mapHeight > MAP_FOOTER_OVERLAY_THRESHOLD
    local footerY
    local panelHeight
    if overlayFooter then
        footerY = -(mapHeight - 30)
        panelHeight = mapHeight
    else
        footerY = -(mapHeight + MAP_FOOTER_GAP)
        panelHeight = mapHeight + MAP_FOOTER_GAP + MAP_FOOTER_HEIGHT + MAP_PANEL_BOTTOM_PAD
    end
    panel.mapFooterY = footerY
    panel.mapPanelHeight = panelHeight
    panel.mapFooterOverlay = overlayFooter
    if panel.mapPanel then
        if type(panel.mapPanel.SetWidth) == "function" then
            pcall(panel.mapPanel.SetWidth, panel.mapPanel, MAP_AREA_WIDTH)
        end
        if type(panel.mapPanel.SetHeight) == "function" then
            pcall(panel.mapPanel.SetHeight, panel.mapPanel, panelHeight)
        end
    end
    local function place(frame, point, relativePoint, x, y)
        if not frame then
            return
        end
        if type(frame.ClearAllPoints) == "function" then
            pcall(frame.ClearAllPoints, frame)
        end
        if type(frame.SetPoint) == "function" and panel.mapPanel then
            pcall(frame.SetPoint, frame, point, panel.mapPanel, relativePoint, x, y)
        end
    end
    place(panel.floorDropdown, "TOPLEFT", "TOPLEFT", MAP_FOOTER_INSET, footerY)
    place(panel.variantDropdown, "TOPLEFT", "TOPLEFT", 180, footerY)
    place(panel.worldMapButton, "TOPRIGHT", "TOPRIGHT", -MAP_FOOTER_INSET, footerY)
    if panel.targetPanel and panel._page then
        if type(panel.targetPanel.ClearAllPoints) == "function" then
            pcall(panel.targetPanel.ClearAllPoints, panel.targetPanel)
        end
        if type(panel.targetPanel.SetPoint) == "function" then
            pcall(panel.targetPanel.SetPoint, panel.targetPanel, "TOPLEFT", panel._page, "TOPLEFT", 0,
                -(HEADER_CONTENT_TOP + panelHeight + 8))
        end
    end
end

local function RenderMapArt(panel, floorMapID)
    panel.mapUsed = 0
    for _, texture in ipairs(panel.mapTextures or {}) do
        SetShown(texture, false)
    end
    SetShown(panel.mapUnavailable, false)
    panel.hasMapArt = false
    UpdateMapColumnLayout(panel, MAP_DEFAULT_HEIGHT)
    panel.mapRect = { x = 0, y = 0, width = MAP_AREA_WIDTH, height = MAP_DEFAULT_HEIGHT }
    if not floorMapID or not (C_Map and type(C_Map.GetMapArtLayers) == "function") then
        SetShown(panel.mapUnavailable, true)
        return
    end
    local layers = Call(C_Map.GetMapArtLayers, floorMapID)
    local layer = type(layers) == "table" and layers[1] or nil
    local textures = type(C_Map.GetMapArtLayerTextures) == "function"
        and Call(C_Map.GetMapArtLayerTextures, floorMapID, 1) or nil
    if type(layer) ~= "table" or type(textures) ~= "table" or #textures == 0 then
        SetShown(panel.mapUnavailable, true)
        return
    end
    local layerWidth = ReadNumber(layer.layerWidth) or 0
    local layerHeight = ReadNumber(layer.layerHeight) or 0
    local tileWidth = ReadNumber(layer.tileWidth) or layerWidth
    local tileHeight = ReadNumber(layer.tileHeight) or layerHeight
    if layerWidth <= 0 or layerHeight <= 0 or tileWidth <= 0 or tileHeight <= 0 then
        SetShown(panel.mapUnavailable, true)
        return
    end
    local cols = math.max(1, math.ceil(layerWidth / tileWidth))
    local rows = math.max(1, math.ceil(layerHeight / tileHeight))
    if #textures < cols * rows then
        rows = math.max(1, math.floor(#textures / cols))
    end
    -- Width fills 100% of the 2:1:1 map column; height follows the map layer
    -- aspect ratio so the full map is visible without cropping or distortion.
    local scale = MAP_AREA_WIDTH / layerWidth
    local mapHeight = layerHeight * scale
    UpdateMapColumnLayout(panel, mapHeight)
    local drawWidth, drawHeight = MAP_AREA_WIDTH, mapHeight
    local originX, originY = 0, 0
    local tileDrawWidth, tileDrawHeight = tileWidth * scale, tileHeight * scale
    panel.mapRect = { x = originX, y = originY, width = drawWidth, height = drawHeight }
    panel.mapTextures = panel.mapTextures or {}
    local used = 0
    for index = 1, math.min(#textures, cols * rows) do
        local col = (index - 1) % cols
        local row = math.floor((index - 1) / cols)
        local tileX = originX + col * tileDrawWidth
        local tileY = originY + row * tileDrawHeight
        local clipLeft = math.max(0, tileX)
        local clipTop = math.max(0, tileY)
        local clipRight = math.min(drawWidth, tileX + tileDrawWidth)
        local clipBottom = math.min(drawHeight, tileY + tileDrawHeight)
        local clippedWidth = clipRight - clipLeft
        local clippedHeight = clipBottom - clipTop
        if clippedWidth > 0.01 and clippedHeight > 0.01 then
            local texture = panel.mapTextures[index]
            if not texture then
                -- Inset panels paint their surface fill on BACKGROUND sublevel 2;
                -- map tiles must sit above that (sublevel 3) or the map is hidden.
                texture = UI:CreateTextureRegion(panel.mapArea, nil, "BACKGROUND", nil, 3)
                panel.mapTextures[index] = texture
            end
            used = used + 1
            pcall(texture.ClearAllPoints, texture)
            pcall(texture.SetSize, texture, clippedWidth + 0.5, clippedHeight + 0.5)
            pcall(texture.SetPoint, texture, "TOPLEFT", panel.mapArea, "TOPLEFT",
                clipLeft, -clipTop)
            pcall(texture.SetTexture, texture, textures[index])
            if texture.SetTexCoord then
                local u0 = (clipLeft - tileX) / tileDrawWidth
                local u1 = (clipRight - tileX) / tileDrawWidth
                local v0 = (clipTop - tileY) / tileDrawHeight
                local v1 = (clipBottom - tileY) / tileDrawHeight
                pcall(texture.SetTexCoord, texture, u0, u1, v0, v1)
            end
            SetShown(texture, true)
        elseif panel.mapTextures[index] then
            SetShown(panel.mapTextures[index], false)
        end
    end
    panel.mapUsed = used
    panel.hasMapArt = used > 0
end

local function RenderPins(panel, instance, floorMapID, variantKey)
    panel.pinUsed = 0
    panel.lineUsed = 0
    HidePins(panel)
    local settingsModule = panel.ctx and panel.ctx.module or WorldMapModule()
    local showPins = GetRouteMapSetting(settingsModule, "pins", true)
    local showNumbers = GetRouteMapSetting(settingsModule, "numbers", true)
    local showRoute = GetRouteMapSetting(settingsModule, "route", true)
    local showAnimation = GetRouteMapSetting(settingsModule, "animation", true)
    panel.animationEnabled = showAnimation and showRoute
    if not instance or not floorMapID then
        SetRouteAnimation(panel, {})
        return
    end
    local focus = panel.selectedBoss
    local routing = Dungeon:GetActiveRouting(instance, variantKey)
    local currentStep = focus and Dungeon:GetStepForBoss(instance, focus, variantKey) or nil
    local primaryFloor = instance.floors and instance.floors[1] and instance.floors[1].mapID or nil
    local variantOrder = Dungeon:GetVariantBossIndexes(instance, variantKey)
    local killSummary = panel.killSummary
    local function StepDefeated(bossIndex)
        return bossIndex ~= nil and killSummary ~= nil
            and type(killSummary.defeated) == "table"
            and killSummary.defeated[bossIndex] ~= nil
    end
    local nextAlive
    for _, bossIndex in ipairs(variantOrder or {}) do
        if not StepDefeated(bossIndex) then
            nextAlive = bossIndex
            break
        end
    end
    panel.nextAlive = nextAlive
    local drewRoute = false
    local activeSegments = {}
    local allSegments = {}
    local fallbackSegments = {}

    if showRoute and type(routing) == "table" then
        local stepOrdinal = 0
        for _, step in ipairs(routing) do
            if type(step) == "table" and type(step.segments) == "table" then
                stepOrdinal = stepOrdinal + 1
                local current = currentStep ~= nil and step == currentStep
                local stepBoss = ReadNumber(step.bossIndex)
                local killedStep = StepDefeated(stepBoss)
                local red, green, blue = RouteStepColor(stepBoss or stepOrdinal)
                local alpha, width
                if current then
                    alpha, width = 1, ROUTE.activeWidth
                elseif killedStep then
                    red, green, blue = 0.62, 0.66, 0.74
                    alpha, width = 0.36, ROUTE.dimWidth
                elseif focus then
                    alpha, width = 0.72, ROUTE.lineWidth
                elseif stepBoss ~= nil and stepBoss == nextAlive then
                    alpha, width = 0.98, ROUTE.activeWidth - 0.1
                else
                    alpha, width = 0.92, ROUTE.lineWidth
                end
                for _, segment in ipairs(step.segments) do
                    if type(segment) == "table" and type(segment.points) == "table"
                        and #segment.points >= 2 then
                        local when = segment.when
                        local segMapID = type(when) == "table" and ReadNumber(when.mapID) or nil
                        local show
                        if segMapID then
                            show = segMapID == floorMapID
                        else
                            show = #(instance.floors or {}) <= 1 or floorMapID == primaryFloor
                        end
                        if show then
                            local points = {}
                            for pointIndex = 1, #segment.points do
                                local point = segment.points[pointIndex]
                                if type(point) == "table" then
                                    local px, py = ReadNumber(point[1]), ReadNumber(point[2])
                                    if px and py then
                                        points[#points + 1] = { px, py }
                                    end
                                end
                            end
                            if #points >= 2 then
                                local smooth = SmoothRoutePoints(points, #points <= 64 and 2 or 1)
                                if #smooth >= 2 then
                                    allSegments[#allSegments + 1] = smooth
                                    if current then
                                        activeSegments[#activeSegments + 1] = smooth
                                    end
                                    if DrawMapRoutePath(panel, smooth,
                                        red, green, blue, alpha, width)
                                    then
                                        drewRoute = true
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    local order = variantOrder
    local previous
    for _, index in ipairs(showPins and order or {}) do
        local boss = instance.bosses and instance.bosses[index]
        local pin = boss and boss.pin
        if pin and pin.mapID == floorMapID then
            local rendered = GetPin(panel)
            rendered._bossIndex = index
            pcall(rendered.ClearAllPoints, rendered)
            local pinX, pinY = MapPoint(panel, pin.x, pin.y)
            pcall(rendered.SetPoint, rendered, "CENTER", panel.mapArea, "TOPLEFT", pinX, pinY)
            local killed = panel.killSummary and panel.killSummary.defeated[index] ~= nil
            local selected = index == focus
            rendered._killed = killed and true or false
            rendered._selected = selected and true or false
            if rendered.indexBadge and type(rendered.indexBadge.SetBadgeColors) == "function" then
                local ringColor = killed and "bad" or "borderFocus"
                pcall(rendered.indexBadge.SetBadgeColors, rendered.indexBadge, ringColor, "surfacePanel")
            end
            if rendered.indexLabel then
                SetText(rendered.indexLabel, tostring(index))
                SetShown(rendered.indexLabel, showNumbers)
                if rendered.indexBadge then
                    SetShown(rendered.indexBadge, showNumbers)
                end
            end
            local tooltip = rendered._tooltip
            if tooltip then
                tooltip.title = string.format(L.WM_DG_TARGET_FMT, index, boss.name or "")
                local status = killed and L.WM_DG_STATUS_KILLED
                    or (selected and L.WM_DG_STATUS_CURRENT
                        or (index == nextAlive and L.WM_DG_BOSS_PIN_NEXT or L.WM_DG_STATUS_PENDING))
                if Dungeon:IsBossOptional(instance, index, variantKey) then
                    status = status .. " · " .. L.WM_DG_OPTIONAL
                end
                tooltip.description = status
                local note = Dungeon:GetStepNote(instance, index, floorMapID, variantKey)
                if type(note) == "string" and note ~= "" then
                    tooltip.description = tooltip.description .. "\n" .. note
                end
            end
            if type(rendered.SetSelected) == "function" then
                pcall(rendered.SetSelected, rendered, selected)
            end
            if type(rendered.SetScale) == "function" then
                pcall(rendered.SetScale, rendered, 1)
            end
            if rendered.avatar then
                rendered.avatar:SetIcon(BossIconSpec(boss))
                rendered.avatar:SetState({
                    killed = killed,
                    selected = selected,
                    hovered = rendered._hovered == true,
                })
                if type(rendered.avatar.SetScale) == "function" then
                    -- Scale the inner portrait only. Scaling the pin button itself
                    -- also multiplies its TOPLEFT anchor offsets, drifting away
                    -- from the selected boss as it moves away from the map origin.
                    pcall(rendered.avatar.SetScale, rendered.avatar, selected and 1.12 or 1)
                end
            end
            SetShown(rendered, true)
            if showRoute and not drewRoute and previous then
                local fallbackPoints = {
                    { previous.x, previous.y },
                    { pin.x, pin.y },
                }
                local fr, fg, fb = RouteStepColor(index)
                DrawMapRoutePath(panel, fallbackPoints, fr, fg, fb, 0.92, ROUTE.lineWidth)
                fallbackSegments[#fallbackSegments + 1] = fallbackPoints
            end
            previous = pin
        end
    end
    local overviewSegments = (showRoute and (#allSegments > 0 and allSegments or fallbackSegments)) or {}
    local animationSegments = (showRoute and focus)
        and (#activeSegments > 0 and activeSegments or fallbackSegments) or nil
    if not showAnimation or not showRoute then
        animationSegments = {}
    end
    SetRouteAnimation(panel, animationSegments or {}, overviewSegments)
    if not showAnimation or not showRoute then
        if panel.animMarker and panel.animMarker.Hide then
            pcall(panel.animMarker.Hide, panel.animMarker)
        end
        HideTrailLines(panel.animTrailLines)
        if panel.animTrail and panel.animTrail.Hide then
            pcall(panel.animTrail.Hide, panel.animTrail)
        end
        panel.animPath = {}
        panel.animTotal = 0
    end
    worldMapOverlay.forceResolve = true
    worldMapOverlay.routeKey = nil
end

function Views.CreateRoute(page, ctx)
    local panel = {
        ctx = ctx,
        floorMapID = nil,
        lastFocus = nil,
        lastInstanceID = nil,
        lastDifficultyKey = nil,
        variantKey = "full",
        onlyUncollected = true,
        dropScope = "all",
        difficultyButtons = {},
        itemCache = {},
        itemCacheCount = 0,
    }
    panel.toolbarVisible = not (ns.Toolbar and ns.Toolbar.IsEnabled
        and not ns.Toolbar.IsEnabled(ctx.module))

    local function GetCachedItem(itemID, hint)
        itemID = ReadNumber(itemID)
        if not itemID or itemID <= 0 then
            return nil
        end
        local cached = panel.itemCache[itemID]
        local fallbackName = string.format(L.WM_DG_ITEM_FALLBACK, itemID)
        if not cached then
            if (panel.itemCacheCount or 0) >= 1000 then
                panel.itemCache = {}
                panel.itemCacheCount = 0
            end
            cached = Dungeon:GetItemInfo(itemID, hint) or {
                itemID = itemID,
                name = fallbackName,
                icon = DEFAULT_ITEM_ICON,
                kind = "item",
                collected = false,
            }
            panel.itemCache[itemID] = cached
            panel.itemCacheCount = (panel.itemCacheCount or 0) + 1
        elseif type(hint) == "table" then
            -- A later list pass may carry the Encounter Journal item name/icon
            -- that was not available when this cache entry was first created.
            if (not cached.name or cached.name == "" or cached.name == fallbackName) then
                local hintName
                if type(Dungeon.ValidItemName) == "function" then
                    hintName = Dungeon.ValidItemName(hint.name or hint.itemName)
                else
                    hintName = ReadText(hint.name) or ReadText(hint.itemName)
                end
                if hintName and hintName ~= "" then
                    cached.name = hintName
                end
            end
            if (not cached.icon or cached.icon == DEFAULT_ITEM_ICON)
                and (hint.icon or hint.itemIcon) then
                cached.icon = hint.icon or hint.itemIcon
            end
            if not cached.link then
                cached.link = ReadText(hint.link) or ReadText(hint.itemLink)
            end
        end
        return cached
    end
    function panel:GetItem(itemID, hint)
        return GetCachedItem(itemID, hint)
    end

    if Preview and type(Preview.Create) == "function" then
        panel.preview = Preview.Create(page, ctx)
    end

    local function BuildItemTooltip(itemID, hint)
        if not itemID or tonumber(itemID) == nil or tonumber(itemID) <= 0 then
            return nil
        end
        local info = panel:GetItem(itemID, hint)
        if not info then
            return nil
        end
        local nativeKind = "item"
        if info.kind == "mount" then
            nativeKind = "mount"
        elseif info.kind == "toy" then
            nativeKind = "toy"
        elseif info.kind == "pet" then
            nativeKind = "pet"
        elseif info.kind == "transmog" then
            nativeKind = "transmog"
        end
        return {
            native = {
                kind = nativeKind,
                id = itemID,
                itemID = itemID,
                link = info.link,
                name = info.name,
            },
        }
    end

    panel.backButton = nil
    panel._page = page

    panel.instanceIcon = UI:CreateIcon(page, {
        size = 24,
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = 0,
        y = -6,
    })
    panel.nameLabel = UI:CreateLabel(page, {
        kind = "value",
        text = "",
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = 30,
        y = -10,
        width = DETAIL_HEADER_BUTTONS_X - 42,
        wrap = false,
    })

    panel.toolbar = ns.Toolbar.Create(page, ctx, {
        width = 948,
        inline = true,
        height = HEADER_TOOLBAR_HEIGHT,
        variant = "transparent",
        buttonsStartX = DETAIL_HEADER_BUTTONS_X,
        buttonsMaxRight = DETAIL_HEADER_BUTTONS_X + 4 * 80 + 3 * 4,
        buttonsY = -7,
        buttonHeight = Dungeon.DIFFICULTY_BUTTON_HEIGHT or 22,
        buttonGap = Dungeon.DIFFICULTY_BUTTON_GAP or 4,
        buttonMaxWidth = Dungeon.DIFFICULTY_BUTTON_WIDTH or 80,
        syncX = DETAIL_HEADER_SYNC_X,
        syncY = -9,
        syncSize = 18,
        syncText = L.WM_DG_TOOLBAR_SYNC_SHORT,
        syncLabelWidth = 46,
        resetWidth = 60,
        resetHeight = 24,
        resetRightInset = 90,
        resetY = -6,
        resetText = L.WM_DG_BTN_RESET_SHORT,
        onChanged = function()
            if panel.Refresh then
                panel:Refresh()
            end
        end,
    })
    panel.difficultyButtons = panel.toolbar.difficultyButtons

    panel.enterButton = UI:CreateButton(page, {
        text = L.WM_DG_BTN_ENTER,
        width = 72,
        height = 24,
        variant = "default",
        point = "TOPRIGHT",
        relativeTo = panel.toolbar.frame,
        relativePoint = "TOPRIGHT",
        x = -12,
        y = -6,
        onClick = function()
            if panel.instance then
                Dungeon:NavigateToEntrance(ctx, panel.instance)
            end
        end,
    })

    panel.resetButton = nil
    panel.killsTitle, panel.killsValue, panel.killsBar = nil, nil, nil
    -- Collection progress is shown inside each difficulty button (same format
    -- and colour semantics as the catalog list); no duplicate header widget.
    panel.dropsTitle, panel.dropsValue, panel.dropsBar = nil, nil, nil

    panel.emptyLabel = UI:CreateEmptyState(page, {
        text = L.WM_DG_EMPTY_ROUTE,
        x = 8,
        y = -(HEADER_CONTENT_TOP + 12),
        width = 600,
    })
    SetShown(panel.emptyLabel, false)

    panel.mapPanel = UI:CreatePanel(page, {
        variant = "transparent",
        width = MAP_AREA_WIDTH,
        height = MAP_DEFAULT_HEIGHT + MAP_FOOTER_GAP + MAP_FOOTER_HEIGHT + MAP_PANEL_BOTTOM_PAD,
        x = 0,
        y = -HEADER_CONTENT_TOP,
    })
    panel.mapArea = UI:CreatePanel(panel.mapPanel, {
        variant = "inset",
        width = MAP_AREA_WIDTH,
        height = MAP_DEFAULT_HEIGHT,
        x = 0,
        y = 0,
    })
    if UI and type(UI.ApplySurfaceBorderOverlay) == "function" then
        local overlay = UI:ApplySurfaceBorderOverlay(panel.mapArea, UI.Style.radii.inset or 4)
        if overlay and type(UI.SetTextureColor) == "function" then
            pcall(UI.SetTextureColor, UI, overlay, "border")
        end
    end
    panel.mapUnavailable = UI:CreateLabel(panel.mapArea, {
        kind = "muted",
        text = L.WM_DG_MAP_UNAVAILABLE,
        point = "CENTER",
        relativeTo = panel.mapArea,
        relativePoint = "CENTER",
        x = 0,
        y = 0,
        width = 260,
        align = "center",
    })
    SetShown(panel.mapUnavailable, false)
    panel.mapTextures = {}
    panel.pinPool = {}
    panel.linePool = {}
    panel.animPath = {}
    panel.animTotal = 0
    panel.animDistance = 0
    panel.animClock = 0
    panel.mapArea:SetScript("OnUpdate", function(_, elapsed)
        UpdateRouteAnimation(panel, elapsed)
    end)

    panel.floorDropdown = UI:CreateDropdown(panel.mapPanel, {
        width = 200,
        height = 22,
        x = MAP_FOOTER_INSET,
        y = -(MAP_DEFAULT_HEIGHT + MAP_FOOTER_GAP),
        items = function()
            return panel:GetFloorItems()
        end,
        onChange = function(value)
            local mapID = ReadNumber(value)
            if mapID then
                panel.floorMapID = mapID
                panel:Refresh()
            end
        end,
    })

    panel.variantDropdown = UI:CreateDropdown(panel.mapPanel, {
        width = 168,
        height = 22,
        x = 180,
        y = -(MAP_DEFAULT_HEIGHT + MAP_FOOTER_GAP),
        maxHeight = 240,
        items = function()
            return panel:GetVariantItems()
        end,
        onChange = function(value)
            panel.variantKey = value or "full"
            panel:Refresh()
        end,
    })

    panel.worldMapButton = UI:CreateButton(panel.mapPanel, {
        text = L.WM_DG_BTN_WORLD_MAP,
        width = MAP_WORLD_BUTTON_WIDTH,
        height = 22,
        variant = "default",
        point = "TOPRIGHT",
        relativeTo = panel.mapPanel,
        relativePoint = "TOPRIGHT",
        x = -MAP_FOOTER_INSET,
        y = -(MAP_DEFAULT_HEIGHT + MAP_FOOTER_GAP),
        onClick = function()
            panel:OpenWorldMap()
        end,
    })

    panel.mapConfigButton = UI:CreateButton(panel.mapPanel, {
        name = "WarbandMateDungeonMapConfigButton",
        width = 24,
        height = 24,
        variant = "ghost",
        icon = StyleTexture("official.optionsButton"),
        iconSize = 16,
        point = "TOPRIGHT",
        relativeTo = panel.mapPanel,
        relativePoint = "TOPRIGHT",
        x = -8,
        y = -8,
        onClick = function()
            panel:ToggleMapConfigMenu()
        end,
    })
    if UI and type(UI.AttachTooltip) == "function" then
        pcall(UI.AttachTooltip, UI, panel.mapConfigButton, {
            title = L.WM_DG_ROUTE_MAP_SETTINGS_TITLE,
            description = L.WM_DG_ROUTE_MAP_SETTINGS_DESC,
            width = 280,
        })
    end
    local routeMapRows = {
        { key = "pins", text = L.WM_DG_ROUTE_MAP_PINS },
        { key = "numbers", text = L.WM_DG_ROUTE_MAP_NUMBERS },
        { key = "route", text = L.WM_DG_ROUTE_MAP_ROUTE },
        { key = "animation", text = L.WM_DG_ROUTE_MAP_ANIMATION },
    }
    local routeMapMenuHeight = 34 + #routeMapRows * 25 + 8
    panel.mapConfigMenu = UI:CreatePanel(panel.mapPanel, {
        name = "WarbandMateDungeonMapConfigMenu",
        variant = "panel",
        width = 210,
        height = routeMapMenuHeight,
        point = "TOPRIGHT",
        relativeTo = panel.mapConfigButton,
        relativePoint = "BOTTOMRIGHT",
        x = 0,
        y = -4,
    })
    if panel.mapConfigMenu and type(panel.mapConfigMenu.SetFrameLevel) == "function"
        and type(panel.mapConfigButton.GetFrameLevel) == "function" then
        local okLevel, level = pcall(panel.mapConfigButton.GetFrameLevel, panel.mapConfigButton)
        if okLevel and tonumber(level) then
            pcall(panel.mapConfigMenu.SetFrameLevel, panel.mapConfigMenu, level + 6)
        end
    end
    UI:CreateLabel(panel.mapConfigMenu, {
        kind = "muted",
        color = "muted",
        text = L.WM_DG_ROUTE_MAP_SETTINGS_TITLE,
        x = 12,
        y = -9,
        width = 182,
        wrap = false,
    })
    panel.mapConfigCheckboxes = {}
    for index, row in ipairs(routeMapRows) do
        panel.mapConfigCheckboxes[row.key] = UI:CreateCheckbox(panel.mapConfigMenu, {
            size = 18,
            text = row.text,
            labelWidth = 154,
            x = 12,
            y = -34 - (index - 1) * 25,
            checked = GetRouteMapSetting(ctx.module, row.key, true),
            onChange = function(checked)
                panel:OnMapConfigChanged(row.key, checked and true or false)
            end,
        })
    end
    if type(panel.mapConfigMenu.Hide) == "function" then
        pcall(panel.mapConfigMenu.Hide, panel.mapConfigMenu)
    end

    function panel:RefreshMapConfigMenu()
        for name, checkbox in pairs(self.mapConfigCheckboxes or {}) do
            if checkbox and type(checkbox.SetChecked) == "function" then
                pcall(checkbox.SetChecked, checkbox, GetRouteMapSetting(ctx.module, name, true))
            end
        end
    end

    function panel:ToggleMapConfigMenu(force)
        local menu = self.mapConfigMenu
        if not menu then
            return
        end
        local show = force
        if show == nil then
            local ok, shown = pcall(menu.IsShown, menu)
            show = not (ok and shown)
        end
        if show then
            self:RefreshMapConfigMenu()
            if type(menu.Show) == "function" then
                pcall(menu.Show, menu)
            end
        elseif type(menu.Hide) == "function" then
            pcall(menu.Hide, menu)
        end
    end

    function panel:OnMapConfigChanged(name, checked)
        if SetRouteMapSetting(ctx.module, name, checked and true or false) then
            self:Refresh()
            RefreshWorldMapRouteDisplay()
        end
    end

    panel.targetPanel = UI:CreatePanel(page, {
        width = MAP_AREA_WIDTH,
        height = ACTION_PANEL_HEIGHT,
        x = 0,
        y = -(HEADER_CONTENT_TOP + MAP_DEFAULT_HEIGHT + MAP_FOOTER_GAP + MAP_FOOTER_HEIGHT
            + MAP_PANEL_BOTTOM_PAD + 8),
    })
    panel.targetIcon = UI:CreateIcon(panel.targetPanel, {
        size = 24,
        point = "LEFT",
        relativePoint = "LEFT",
        x = 12,
        y = 0,
    })
    panel.targetBossAvatar = BossAvatar.Create(panel.targetPanel, {
        size = 28,
        point = "LEFT",
        relativePoint = "LEFT",
        x = 12,
        y = 0,
    })
    SetShown(panel.targetBossAvatar, false)
    panel.targetAvatar = panel.targetBossAvatar
    panel.targetName = UI:CreateLabel(panel.targetPanel, {
        kind = "value",
        text = "",
        point = "LEFT",
        relativePoint = "LEFT",
        x = 46,
        y = 0,
        width = MAP_AREA_WIDTH - 46 - 132 - 108 - 8,
        wrap = false,
    })
    panel.markButton = UI:CreateButton(panel.targetPanel, {
        text = L.WM_DG_BTN_MARK,
        width = 108,
        height = 24,
        variant = "primary",
        point = "RIGHT",
        relativePoint = "RIGHT",
        x = -132,
        y = 0,
        onClick = function()
            panel:ToggleBoss()
        end,
    })
    panel.navTargetButton = UI:CreateButton(panel.targetPanel, {
        text = L.WM_DG_BTN_NAV_TARGET,
        width = 116,
        height = 24,
        variant = "default",
        point = "RIGHT",
        relativePoint = "RIGHT",
        x = -10,
        y = 0,
        onClick = function()
            if panel.instance and panel.focus then
                Dungeon:NavigateToBoss(ctx, panel.instance, panel.focus)
            end
        end,
    })

    panel.bossPanel = UI:CreatePanel(page, {
        variant = "transparent",
        width = DETAIL_SIDE_WIDTH,
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", DETAIL_MIDDLE_X, -HEADER_CONTENT_TOP },
            { "BOTTOMRIGHT", page, "BOTTOMRIGHT", -DETAIL_BOSS_RIGHT_INSET, 0 },
        },
    })
    panel.bossBar = UI:CreateSectionBar(panel.bossPanel, {
        title = L.WM_DG_DETAIL_TAB_BOSSES,
        width = DETAIL_SIDE_WIDTH,
        x = 0,
        y = 0,
    })

    panel.lootPanel = UI:CreatePanel(page, {
        variant = "transparent",
        width = DETAIL_SIDE_WIDTH,
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", DETAIL_RIGHT_X, -HEADER_CONTENT_TOP },
            { "BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0 },
        },
    })
    panel.lootBar = UI:CreateSectionBar(panel.lootPanel, {
        title = L.WM_DG_DETAIL_TAB_LOOT,
        width = DETAIL_SIDE_WIDTH,
        x = 0,
        y = 0,
    })

    panel.onlyUncollected = true
    panel.onlyUncollectedCheckbox = UI:CreateCheckbox(panel.lootPanel, {
        size = 16,
        text = L.WM_DG_DROP_ONLY_UNCOLLECTED,
        labelWidth = 86,
        point = "TOPRIGHT",
        relativeTo = panel.lootPanel,
        relativePoint = "TOPRIGHT",
        x = -(6 + 86 + 4),
        y = -4,
        checked = true,
        onChange = function(checked)
            panel.onlyUncollected = checked and true or false
            panel:Refresh()
        end,
    })

    local function BindDetailRow(row, entry)
        if not row.bossIndexLabel then
            row.bossAvatar = BossAvatar.Create(row, {
                size = 24,
                point = "LEFT",
                relativePoint = "LEFT",
                x = 2,
                y = 0,
            })
            row.bossIcon = row.bossAvatar
            row.bossIndexLabel = UI:CreateLabel(row, {
                kind = "muted",
                point = "LEFT",
                relativePoint = "LEFT",
                x = 28,
                y = 0,
                width = 14,
                wrap = false,
            })
            row.bossNameLabel = UI:CreateLabel(row, {
                kind = "value",
                point = "LEFT",
                relativePoint = "LEFT",
                x = 44,
                y = 0,
                width = 111,
                wrap = false,
            })
            row.bossMetaLabel = UI:CreateLabel(row, {
                kind = "muted",
                point = "RIGHT",
                relativePoint = "RIGHT",
                x = -4,
                y = 0,
                width = 56,
                align = "right",
                wrap = false,
            })
            row.itemIcon = UI:CreateItemIcon(row, {
                size = 24,
                point = "LEFT",
                relativePoint = "LEFT",
                x = 4,
                y = 0,
            })
            row.itemNameLabel = UI:CreateLabel(row, {
                kind = "value",
                point = "TOPLEFT",
                relativePoint = "TOPLEFT",
                x = 32,
                y = -5,
                width = DETAIL_LIST_ROW_WIDTH - 36,
                wrap = false,
            })
            row.itemMetaLabel = UI:CreateLabel(row, {
                kind = "muted",
                point = "TOPLEFT",
                relativePoint = "TOPLEFT",
                x = 32,
                y = -21,
                width = DETAIL_LIST_ROW_WIDTH - 36,
                wrap = false,
            })
            if UI and type(UI.AttachTooltip) == "function" then
                pcall(UI.AttachTooltip, UI, row, function()
                    local active = row.entry
                    if not active then
                        return nil
                    end
                    if active.kind == "boss" then
                        local kill = panel.killSummary
                            and panel.killSummary.defeated[active.index]
                        local stateText = kill and L.WM_DG_STATUS_KILLED
                            or L.WM_DG_STATUS_NOT_DEFEATED
                        return {
                            title = active.boss and active.boss.name or "",
                            description = string.format(L.WM_DG_BOSS_STATE_FMT, stateText)
                                .. "\n" .. L.WM_DG_BOSS_ROW_HINT,
                            width = 340,
                        }
                    end
                    local loot = active.loot
                    return loot and loot.itemID and BuildItemTooltip(loot.itemID, loot) or nil
                end)
            end
            if row.HookScript then
                row:HookScript("OnEnter", function(activeRow)
                    if activeRow.bossAvatar then
                        activeRow.bossAvatar:SetHovered(true)
                    end
                end)
                row:HookScript("OnLeave", function(activeRow)
                    if activeRow.bossAvatar then
                        activeRow.bossAvatar:SetHovered(false)
                    end
                end)
            end
            if panel.preview then
                panel.preview:BindTrigger(row, function()
                    local active = row.entry
                    if not active or active.kind ~= "drop" then
                        return nil
                    end
                    local itemID = active.loot and active.loot.itemID
                        or (active.info and active.info.itemID)
                    if not itemID then
                        return nil
                    end
                    return panel:GetItem(itemID, active.loot)
                end)
            end
        end
        row.entry = entry
        local function bossBoxShown(shown)
            SetShown(row.bossIcon, shown)
            SetShown(row.bossIndexLabel, shown)
            SetShown(row.bossNameLabel, shown)
            SetShown(row.bossMetaLabel, shown)
        end
        local function itemBoxShown(shown)
            SetShown(row.itemIcon, shown)
            SetShown(row.itemNameLabel, shown)
            SetShown(row.itemMetaLabel, shown)
        end
        if not entry then
            if panel.preview then
                panel.preview:RefreshRow(row)
            end
            return
        end
        if entry.kind == "boss" then
            bossBoxShown(true)
            itemBoxShown(false)
            row.bossAvatar:SetIcon(BossIconSpec(entry.boss))
            local kill = panel.killSummary and panel.killSummary.defeated[entry.index]
            local live = kill and kill.live
            local manual = kill and kill.manual
            row.bossAvatar:SetState({
                killed = (live or manual) == true,
                selected = entry.index == panel.focus,
                hovered = row._hovered == true,
            })
            SetText(row.bossIndexLabel, tostring(entry.index) .. ".")
            SetText(row.bossNameLabel, entry.boss and entry.boss.name or "")
            local dropStats = panel.bossDropStats and panel.bossDropStats[entry.index]
            local collected = dropStats and dropStats.collected or 0
            local total = dropStats and dropStats.total or 0
            SetText(row.bossMetaLabel, string.format("%d/%d", collected, total))
            if total > 0 and collected >= total then
                StyleText(UI, row.bossMetaLabel, "good")
            elseif collected > 0 then
                StyleText(UI, row.bossMetaLabel, "value")
            else
                StyleText(UI, row.bossMetaLabel, "muted")
            end
        else
            bossBoxShown(false)
            itemBoxShown(true)
            local info = entry.info
                or panel:GetItem(entry.loot and entry.loot.itemID or 0, entry.loot)
                or {
                    name = L.WM_DG_ITEM_FALLBACK and string.format(L.WM_DG_ITEM_FALLBACK, 0) or "",
                    icon = DEFAULT_ITEM_ICON,
                    kind = "item",
                    collected = false,
                }
            row.itemIcon:SetIcon(info.icon)
            row.itemIcon:SetItemQuality(info.quality)
            SetText(row.itemNameLabel, info.name or "")
            SetText(row.itemMetaLabel, Dungeon:GetItemTypeText(info))
            if info.collected then
                StyleText(UI, row.itemNameLabel, "muted")
                StyleText(UI, row.itemMetaLabel, "muted")
                if UI and UI.VisualState and type(UI.VisualState.SetDesaturated) == "function" then
                    UI.VisualState.SetDesaturated(row.itemIcon, true)
                end
                if type(row.itemIcon.SetAlpha) == "function" then
                    pcall(row.itemIcon.SetAlpha, row.itemIcon, 0.55)
                end
            else
                StyleText(UI, row.itemNameLabel, "value")
                StyleText(UI, row.itemMetaLabel, "muted")
                if UI and UI.VisualState and type(UI.VisualState.SetDesaturated) == "function" then
                    UI.VisualState.SetDesaturated(row.itemIcon, false)
                end
                if type(row.itemIcon.SetAlpha) == "function" then
                    pcall(row.itemIcon.SetAlpha, row.itemIcon, 1)
                end
            end
        end
        if panel.preview then
            panel.preview:RefreshRow(row)
        end
    end

    local function CreateDetailList(parent, name, rowHeight, emptyText, onSelect)
        local holder = UI:CreatePanel(parent, {
            variant = "transparent",
            anchor = {
                { "TOPLEFT", parent, "TOPLEFT", 0, -30 },
                { "BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0 },
            },
        })
        return UI:CreateList(holder, {
            virtual = true,
            rowHeight = rowHeight,
            rowWidth = DETAIL_LIST_ROW_WIDTH,
            rightInset = 12,
            name = name,
            emptyText = emptyText,
            emptyX = 4,
            emptyY = -12,
            emptyWidth = DETAIL_SIDE_WIDTH - 8,
            onSelect = onSelect,
            onBind = BindDetailRow,
        })
    end

    panel.bossListView = CreateDetailList(panel.bossPanel, "dungeonBossList", 38,
        L.WM_DG_EMPTY_ROUTE,
        function(entry)
            if not entry or entry.kind ~= "boss" or not entry.index then
                return
            end
            local now = type(GetTime) == "function" and (tonumber(GetTime()) or 0) or 0
            local lastIndex = panel._lastBossClickIndex
            local lastAt = tonumber(panel._lastBossClickAt) or -100
            local isDouble = lastIndex == entry.index and now > 0 and (now - lastAt) <= 0.35
            if isDouble then
                panel._lastBossClickIndex = nil
                panel._lastBossClickAt = nil
                panel:SelectBoss(entry.index)
                panel:ToggleBossKill(entry.index)
            else
                panel._lastBossClickIndex = entry.index
                panel._lastBossClickAt = now
                panel:ToggleBossSelection(entry.index)
            end
        end)
    panel.lootListView = CreateDetailList(panel.lootPanel, "dungeonLootList", 44,
        L.WM_DG_DROPS_EMPTY,
        function(entry)
            if entry and entry.kind == "drop" and entry.loot and entry.loot.bossIndex
                and entry.loot.bossIndex > 0 then
                panel:FocusBoss(entry.loot.bossIndex)
            end
        end)
    panel.listView = panel.bossListView

    function panel:ApplyToolbarLayout()
        SetShown(self.toolbar.frame, self.toolbarVisible)
        local function placeLeft(frame, x, y)
            if not frame then return end
            if frame.ClearAllPoints then pcall(frame.ClearAllPoints, frame) end
            if frame.SetPoint then pcall(frame.SetPoint, frame, "TOPLEFT", page, "TOPLEFT", x, y) end
        end
        placeLeft(self.mapPanel, 0, -HEADER_CONTENT_TOP)
        placeLeft(self.targetPanel, 0, -(HEADER_CONTENT_TOP + MAP_DEFAULT_HEIGHT + MAP_FOOTER_GAP
            + MAP_FOOTER_HEIGHT + MAP_PANEL_BOTTOM_PAD + 8))
        placeLeft(self.emptyLabel, 8, -(HEADER_CONTENT_TOP + 12))
        if self.bossPanel then
            if self.bossPanel.ClearAllPoints then pcall(self.bossPanel.ClearAllPoints, self.bossPanel) end
            if self.bossPanel.SetPoint then
                pcall(self.bossPanel.SetPoint, self.bossPanel, "TOPLEFT", page, "TOPLEFT", DETAIL_MIDDLE_X, -HEADER_CONTENT_TOP)
                pcall(self.bossPanel.SetPoint, self.bossPanel, "BOTTOMRIGHT", page, "BOTTOMRIGHT", -DETAIL_BOSS_RIGHT_INSET, 0)
            end
        end
        if self.lootPanel then
            if self.lootPanel.ClearAllPoints then pcall(self.lootPanel.ClearAllPoints, self.lootPanel) end
            if self.lootPanel.SetPoint then
                pcall(self.lootPanel.SetPoint, self.lootPanel, "TOPLEFT", page, "TOPLEFT", DETAIL_RIGHT_X, -HEADER_CONTENT_TOP)
                pcall(self.lootPanel.SetPoint, self.lootPanel, "BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
            end
        end
    end
    panel:ApplyToolbarLayout()

    function panel:OpenWorldMap()
        local instance = self.instance
        if not instance then
            return false
        end
        local mapID = self.floorMapID
            or (instance.entrance and instance.entrance.mapID)
            or instance.areaMapID
            or instance.gameMapID
        if not mapID then
            if ctx and type(ctx.Print) == "function" then
                ctx:Print(L.WM_DG_WORLD_MAP_UNAVAILABLE)
            end
            return false
        end
        local opened = false
        if C_Map and type(C_Map.OpenWorldMap) == "function" then
            opened = pcall(C_Map.OpenWorldMap, mapID)
        end
        if not opened then
            local worldMap = rawget(_G, "WorldMapFrame")
            if worldMap then
                if type(worldMap.SetMapID) == "function" then
                    pcall(worldMap.SetMapID, worldMap, mapID)
                end
                if type(worldMap.Show) == "function" then
                    pcall(worldMap.Show, worldMap)
                    opened = true
                end
            end
        end
        if not opened and ctx and type(ctx.Print) == "function" then
            ctx:Print(L.WM_DG_WORLD_MAP_UNAVAILABLE)
        end
        if opened then
            local legs = self.selectedBoss and self.animPath or self.overviewPath
            local setRoute = SetWorldMapRoute(mapID, legs, self)
            if not setRoute and C_Timer and type(C_Timer.After) == "function" then
                C_Timer.After(0.15, function()
                    if panel.instance then
                        local retryLegs = panel.selectedBoss and panel.animPath or panel.overviewPath
                        SetWorldMapRoute(mapID, retryLegs, panel)
                    end
                end)
            end
        end
        return opened
    end

    function panel:GetFloorItems()
        local instance = self.instance
        local floors = FloorList(instance)
        if #floors == 0 then
            return {
                { value = "none", text = L.WM_DG_MAP_UNAVAILABLE },
            }
        end
        local items = {}
        for _, floor in ipairs(floors) do
            items[#items + 1] = {
                value = tostring(floor.mapID),
                text = floor.name or tostring(floor.mapID),
            }
        end
        return items
    end

    function panel:GetVariantItems()
        if not self.instance then
            return { { value = "full", text = L.WM_DG_ROUTE_FULL } }
        end
        return Dungeon:GetRouteVariants(self.instance, self.difficultyKey)
    end

    function panel:SelectDifficulty(key)
        if self.toolbar then
            return self.toolbar:SelectDifficulty(key)
        end
        local instance = self.instance
        if not instance then
            return false
        end
        if not Dungeon:SetSelectedDifficulty(ctx.module, instance, key) then
            return false
        end
        self:Refresh()
        RequestRefresh()
        return true
    end

    function panel:SelectBoss(index)
        local instance = self.instance
        if not instance or not instance.bosses then
            return false
        end
        if index and not instance.bosses[index] then
            return false
        end
        Dungeon:SetSelectedBossIndex(ctx.module, instance, index)
        if index then
            Dungeon:SetFocusIndex(ctx.module, instance, index)
            self.selectedBoss = index
            self.dropScope = "focus"
        else
            self.selectedBoss = nil
            self.dropScope = "all"
        end
        self:Refresh()
        RequestRefresh()
        return true
    end

    function panel:ToggleBossSelection(index)
        if not index then
            return false
        end
        if self.selectedBoss == index then
            return self:SelectBoss(nil)
        end
        return self:SelectBoss(index)
    end

    function panel:FocusBoss(index)
        return self:SelectBoss(index)
    end

    function panel:StepFocus(delta)
        local instance = self.instance
        if not instance then
            return
        end
        local order = Dungeon:GetVariantBossIndexes(instance, self.variantKey)
        if #order == 0 then
            return
        end
        local focus = self.selectedBoss
        local nextPosition
        if not focus then
            nextPosition = (delta or 1) < 0 and #order or 1
        else
            local position = 1
            for index, bossIndex in ipairs(order) do
                if bossIndex == focus then
                    position = index
                    break
                end
            end
            nextPosition = ((position - 1 + (delta or 1)) % #order) + 1
        end
        self:SelectBoss(order[nextPosition])
    end

    function panel:ToggleBossKill(index)
        local instance = self.instance
        if not instance or not index then
            return false
        end
        local kill = self.killSummary and self.killSummary.defeated
            and self.killSummary.defeated[index]
        if kill and kill.live then
            return false
        end
        local manual = Dungeon:IsBossManuallyDefeated(ctx.module, instance, index, self.difficultyKey)
        Dungeon:MarkBoss(ctx.module, instance, index, not manual, self.difficultyKey)
        self:Refresh()
        RequestRefresh()
        return true
    end

    function panel:ToggleBoss()
        local focus = self.selectedBoss or self.focus
        return self:ToggleBossKill(focus)
    end

    local function SetMainShown(self, shown)
        SetShown(self.mapPanel, shown)
        SetShown(self.floorDropdown, shown)
        SetShown(self.variantDropdown, shown and self.variantShown == true)
        SetShown(self.targetPanel, shown)
        SetShown(self.bossPanel, shown)
        SetShown(self.lootPanel, shown)
        SetShown(self.enterButton, shown)
    end
    panel.SetMainShown = SetMainShown

    function panel:Refresh()
        Dungeon:EnsureCatalog()
        local toolbarEnabled = not (ns.Toolbar and ns.Toolbar.IsEnabled
            and not ns.Toolbar.IsEnabled(ctx.module))
        if toolbarEnabled ~= self.toolbarVisible then
            self.toolbarVisible = toolbarEnabled
            self:ApplyToolbarLayout()
        end
        if self.toolbar then
            self.toolbar:Refresh()
        end
        local instance = Dungeon:GetSelectedInstance(ctx.module)
        self.instance = instance
        if not instance or #(instance.bosses or {}) == 0 then
            self.instance = nil
            SetShown(self.emptyLabel, true)
            SetMainShown(self, false)
            if self.enterButton and type(self.enterButton.SetEnabled) == "function" then
                self.enterButton:SetEnabled(false)
            end
            SetText(self.nameLabel, "")
            if self.instanceIcon then
                self.instanceIcon:SetIcon(nil)
            end
            self.bossListView:SetData({})
            self.lootListView:SetData({})
            return
        end
        SetShown(self.emptyLabel, false)
        SetMainShown(self, true)
        SetText(self.nameLabel, instance.name or "")
        if self.instanceIcon then
            self.instanceIcon:SetIcon(InstanceIconSpec(instance))
        end

        local previousInstanceID = self.lastInstanceID
        local previousDifficultyKey = self.lastDifficultyKey
        local options = Dungeon:GetDifficultyOptions(instance)
        self.difficultyOptions = options
        local difficultyKey = Dungeon:GetSelectedDifficultyKey(ctx.module, instance)
        local option = Dungeon:GetDifficultyOption(instance, difficultyKey)
        self.difficultyKey = difficultyKey
        self.difficultyLabel = option and option.label or ""

        local variants = Dungeon:GetRouteVariants(instance, difficultyKey)
        local variantFound = false
        for _, variant in ipairs(variants) do
            if variant.value == self.variantKey then
                variantFound = true
                break
            end
        end
        if previousInstanceID ~= instance.id then
            self.variantKey = "full"
            variantFound = false
        end
        if previousDifficultyKey ~= difficultyKey then
            if difficultyKey == "lfr" then
                local hasWing = false
                for _, variant in ipairs(variants) do
                    if type(variant.value) == "string" and variant.value:match("^lfr:") then
                        self.variantKey = variant.value
                        hasWing = true
                        variantFound = true
                        break
                    end
                end
                if not hasWing then
                    self.variantKey = "full"
                    variantFound = false
                end
            elseif type(self.variantKey) == "string" and self.variantKey:match("^lfr:") then
                self.variantKey = "full"
                variantFound = false
            end
        end
        if not variantFound then
            self.variantKey = "full"
            for _, variant in ipairs(variants) do
                if variant.value == self.variantKey then
                    variantFound = true
                    break
                end
            end
        end
        if not variantFound and variants[1] then
            self.variantKey = variants[1].value
        end
        local variantLabel = L.WM_DG_ROUTE_FULL
        for _, variant in ipairs(variants) do
            if variant.value == self.variantKey then
                variantLabel = variant.text
                break
            end
        end
        self.variantDropdown:SetValue(self.variantKey, variantLabel)
        if type(self.variantDropdown.SetEnabled) == "function" then
            self.variantDropdown:SetEnabled(#variants > 1)
        end
        self.variantShown = #variants > 1
        SetShown(self.variantDropdown, self.variantShown)
        if type(self.floorDropdown.SetWidth) == "function" then
            pcall(self.floorDropdown.SetWidth, self.floorDropdown, self.variantShown and 168 or 200)
        end

        self.savedLockouts = Dungeon:GetSavedLockouts()
        local killSummary = Dungeon:GetDifficultyKillSummary(
            ctx.module, instance, difficultyKey, self.savedLockouts)
        self.killSummary = killSummary
        local lockout = killSummary.lockout

        local lootEntries, lootSource = Dungeon:GetDifficultyLoot(instance, difficultyKey)
        self.lootEntries = lootEntries or {}
        self.lootSource = lootSource
        local bossDropCounts = {}
        local bossDropStats = {}
        local collected, total = 0, #self.lootEntries
        for _, loot in ipairs(self.lootEntries) do
            local info = GetCachedItem(loot.itemID, loot) or {
                name = string.format(L.WM_DG_ITEM_FALLBACK, ReadNumber(loot.itemID) or 0),
                icon = DEFAULT_ITEM_ICON,
                kind = "item",
                collected = false,
            }
            local bossIndex = ReadNumber(loot.bossIndex) or 0
            if bossIndex > 0 then
                bossDropCounts[bossIndex] = (bossDropCounts[bossIndex] or 0) + 1
                local stats = bossDropStats[bossIndex] or { collected = 0, total = 0 }
                stats.total = stats.total + 1
                if info.collected then
                    stats.collected = stats.collected + 1
                end
                bossDropStats[bossIndex] = stats
            end
            if info.collected then
                collected = collected + 1
            end
        end
        self.bossDropCounts = bossDropCounts
        self.bossDropStats = bossDropStats
        self.lootCollected = collected
        self.lootTotal = total

        local floors = FloorList(instance)
        local order = Dungeon:GetVariantBossIndexes(instance, self.variantKey)
        local routeData = Dungeon:GetActiveRouting(instance, self.variantKey)
        local hasRoute = type(routeData) == "table" and #routeData > 0
        self.routeMapVisible = hasRoute
        SetMainShown(self, true)
        local orderSet = {}
        for _, bossIndex in ipairs(order) do
            orderSet[bossIndex] = true
        end
        local selectedBoss = Dungeon:GetSelectedBossIndex(ctx.module, instance)
        if selectedBoss and not orderSet[selectedBoss] then
            selectedBoss = nil
            Dungeon:SetSelectedBossIndex(ctx.module, instance, nil)
        end
        -- Loot scope follows boss selection: a selected boss shows only its
        -- loot, no selection shows every boss's loot.
        self.dropScope = selectedBoss and "focus" or "all"
        self.selectedBoss = selectedBoss
        local focus = selectedBoss
        if focus then
            Dungeon:SetFocusIndex(ctx.module, instance, focus)
        end
        self.focus = focus
        local boss = focus and GetFocusBoss(instance, focus) or nil
        local focusMapID = nil
        if boss then
            if boss.pin and boss.pin.mapID and FindFloor(instance, boss.pin.mapID) then
                focusMapID = boss.pin.mapID
            else
                focusMapID = Dungeon:GetStepMapID(instance, focus, self.variantKey)
            end
        end
        local floorMapID = self.floorMapID
        if previousInstanceID ~= instance.id then
            floorMapID = nil
        elseif self.lastFocus ~= focus and focusMapID then
            floorMapID = focusMapID
        end
        self.lastFocus = focus
        if not floorMapID or not FindFloor(instance, floorMapID) then
            if focusMapID and FindFloor(instance, focusMapID) then
                floorMapID = focusMapID
            elseif floors[1] then
                floorMapID = floors[1].mapID
            else
                floorMapID = nil
            end
        end
        self.floorMapID = floorMapID
        self.lastInstanceID = instance.id
        self.lastDifficultyKey = difficultyKey

        local floor = floorMapID and FindFloor(instance, floorMapID) or nil
        if floor then
            self.floorDropdown:SetValue(tostring(floor.mapID), floor.name or tostring(floor.mapID))
        else
            self.floorDropdown:SetValue("none", L.WM_DG_MAP_UNAVAILABLE)
        end
        if type(self.floorDropdown.SetEnabled) == "function" then
            self.floorDropdown:SetEnabled(#floors > 1)
        end

        RenderMapArt(self, floorMapID)
        RenderPins(self, instance, floorMapID, self.variantKey)
        if worldMapOverlay.route and worldMapOverlay.route.owner == self then
            local mapLegs = self.selectedBoss and self.animPath or self.overviewPath
            if hasRoute and floorMapID and mapLegs and #mapLegs > 0 then
                SetWorldMapRoute(floorMapID, mapLegs, self)
            else
                ClearWorldMapRoute(self)
            end
        end

        if self.enterButton and type(self.enterButton.SetEnabled) == "function" then
            self.enterButton:SetEnabled(instance.entrance ~= nil)
        end

        if boss then
            SetShown(self.markButton, true)
            SetShown(self.navTargetButton, true)
            local kill = killSummary.defeated[focus]
            local live = kill and kill.live or false
            local manual = kill and kill.manual or false
            self.focusLiveKilled = live
            local statusKind
            if live or manual then
                statusKind = "good"
            else
                statusKind = "value"
            end
            SetText(self.targetName, string.format(L.WM_DG_TARGET_FMT, focus, boss.name or ""))
            StyleText(UI, self.targetName, statusKind)
            if self.targetBossAvatar then
                self.targetBossAvatar:SetIcon(BossIconSpec(boss))
                self.targetBossAvatar:SetState({
                    killed = kill ~= nil,
                    selected = true,
                    hovered = false,
                })
                SetShown(self.targetBossAvatar, true)
            end
            if self.targetIcon then
                SetShown(self.targetIcon, false)
            end
            local markLabel = live and L.WM_DG_BTN_LOCKOUT_KILLED
                or (manual and L.WM_DG_BTN_UNDO or L.WM_DG_BTN_MARK)
            if type(self.markButton.SetLabel) == "function" then
                self.markButton:SetLabel(markLabel)
            else
                SetText(self.markButton.label, markLabel)
            end
            if type(self.markButton.SetEnabled) == "function" then
                self.markButton:SetEnabled(not live)
            end
            if type(self.navTargetButton.SetEnabled) == "function" then
                self.navTargetButton:SetEnabled(boss.pin ~= nil)
            end
        else
            self.focusLiveKilled = false
            SetShown(self.markButton, false)
            SetShown(self.navTargetButton, false)
            SetText(self.targetName, L.WM_DG_INSTANCE_LEVEL_HINT)
            StyleText(UI, self.targetName, "muted")
            if self.targetBossAvatar then
                if type(self.targetBossAvatar.SetState) == "function" then
                    self.targetBossAvatar:SetState({
                        killed = false,
                        selected = false,
                        hovered = false,
                    })
                end
                SetShown(self.targetBossAvatar, false)
            end
            if self.targetIcon then
                SetShown(self.targetIcon, true)
                self.targetIcon:SetIcon(InstanceIconSpec(instance))
            end
        end

        if self.onlyUncollectedCheckbox and type(self.onlyUncollectedCheckbox.SetChecked) == "function" then
            pcall(self.onlyUncollectedCheckbox.SetChecked, self.onlyUncollectedCheckbox, self.onlyUncollected == true)
        end

        local bossEntries, focusEntryIndex = {}, nil
        for _, index in ipairs(order) do
            local entryBoss = instance.bosses[index]
            if entryBoss then
                bossEntries[#bossEntries + 1] = {
                    key = "boss:" .. tostring(instance.id) .. ":" .. tostring(index),
                    kind = "boss",
                    boss = entryBoss,
                    index = index,
                }
                if index == focus then
                    focusEntryIndex = #bossEntries
                end
            end
        end
        self.bossListView:SetData(bossEntries)
        self.syncingSelection = true
        if type(self.bossListView.Select) == "function" then
            pcall(self.bossListView.Select, self.bossListView, focusEntryIndex)
        end
        self.syncingSelection = false

        local lootList = {}
        for _, loot in ipairs(self.lootEntries) do
            local info = GetCachedItem(loot.itemID, loot) or {
                name = string.format(L.WM_DG_ITEM_FALLBACK, ReadNumber(loot.itemID) or 0),
                icon = DEFAULT_ITEM_ICON,
                kind = "item",
                collected = false,
            }
            local inScope = self.dropScope ~= "focus"
                or (ReadNumber(loot.bossIndex) or 0) == focus
            local include = inScope and (not self.onlyUncollected or not info.collected)
            if include then
                lootList[#lootList + 1] = {
                    key = "drop:" .. tostring(instance.id) .. ":" .. tostring(loot.key or loot.itemID),
                    kind = "drop",
                    loot = loot,
                    info = info,
                }
            end
        end
        self.lootListView:SetData(lootList)
        if self.preview then
            self.preview:Refresh()
        end
    end

    page.__wmRefresh = function()
        panel:Refresh()
    end
    panel:Refresh()
    return panel
end

function Views.RefreshRoute(page, ctx)
    if page and page.__wmRefresh then
        page.__wmRefresh()
    end
    worldMapOverlay.forceResolve = true
    worldMapOverlay.routeKey = nil
    if worldMapPinsState.active and IsWorldMapShown()
        and type(RefreshWorldMapPins) == "function" then
        pcall(RefreshWorldMapPins)
    end
    if RefreshAuxiliaryMapOverlays then
        pcall(RefreshAuxiliaryMapOverlays)
    end
end

function Views.SetWorldMapRoute(mapID, legs, owner)
    return SetWorldMapRoute(mapID, legs, owner)
end

function Views.ClearWorldMapRoute(owner)
    ClearWorldMapRoute(owner)
end

if AuxiliaryMapOverlays and type(AuxiliaryMapOverlays.InstallHooks) == "function" then
    pcall(AuxiliaryMapOverlays.InstallHooks)
end

return Views
