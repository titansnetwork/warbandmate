local addonName, ns = ...

local L = ns.L

local FISHING_SPELL_IDS = {
    [7620] = true,
    [131474] = true,
    [131476] = true,
    [131490] = true,
}

local function IsFishingSpell(spellID)
    if type(spellID) ~= "number" then
        return false
    end
    if FISHING_SPELL_IDS[spellID] then
        return true
    end
    local spellAPI = C_Spell
    if type(spellAPI) == "table" and type(spellAPI.GetSpellInfo) == "function" then
        local ok, info = pcall(spellAPI.GetSpellInfo, spellID)
        if ok and type(info) == "table" and type(info.name) == "string" then
            return info.name == L.SKILL_NAME or info.name == "Fishing" or info.name == "钓鱼"
        end
    end
    return false
end

local function IsFishingLootEvent(recentCastAt)
    if type(IsFishingLoot) == "function" then
        local ok, result = pcall(IsFishingLoot)
        if ok and result ~= nil then
            return result and true or false
        end
    end
    if type(recentCastAt) == "number" then
        return (ns.Now() - recentCastAt) <= 180
    end
    return false
end

local trackerFeature = {
    id = "fishing.tracker",
    name = L.FEATURE_TRACKER_NAME,
    description = L.FEATURE_TRACKER_DESC,
    group = L.GROUP_FISHING,
    default = true,
    order = 10,
    keywords = { "钓鱼", "fishing", "统计", "stats", "session", "会话" },
    options = {
        {
            key = "keepHistory",
            type = "boolean",
            default = true,
            name = L.OPTION_KEEP_HISTORY_NAME,
            description = L.OPTION_KEEP_HISTORY_DESC,
            keywords = { "钓鱼", "fishing", "历史", "history" },
        },
    },
    activate = function(first, second)
        local ctx = second or first
        if type(ctx) ~= "table" or type(ctx.RegisterEvent) ~= "function" then
            return
        end
        local data = ns.EnsureData(ctx.module, ctx)
        if type(data) ~= "table" then
            return
        end

        local lastCastGUID
        local recentCastAt

        local function EnsureSession()
            local now = ns.Now()
            local session = data.session
            if type(session) ~= "table" then
                local zone = ns.GetCurrentZone() or L.VALUE_UNKNOWN
                session = {
                    casts = 0,
                    catches = 0,
                    startedAt = now,
                    updatedAt = now,
                    zone = zone,
                }
                data.session = session
            else
                session.casts = tonumber(session.casts) or 0
                session.catches = tonumber(session.catches) or 0
                session.startedAt = tonumber(session.startedAt) or now
                session.updatedAt = tonumber(session.updatedAt) or session.startedAt
                if type(session.zone) ~= "string" or session.zone == "" then
                    session.zone = ns.GetCurrentZone() or L.VALUE_UNKNOWN
                end
            end
            return session
        end

        local function NotifyRefresh()
            if type(WarbandMateAPI) == "table" and type(WarbandMateAPI.RequestRefresh) == "function" then
                pcall(WarbandMateAPI.RequestRefresh, WarbandMateAPI)
            end
        end

        local function OnCastStart(_, unit, castGUID, spellID)
            if unit ~= "player" or not IsFishingSpell(spellID) then
                return
            end
            local now = ns.Now()
            if type(castGUID) == "string" and castGUID ~= "" then
                if castGUID == lastCastGUID then
                    return
                end
                lastCastGUID = castGUID
            elseif recentCastAt and (now - recentCastAt) < 1.5 then
                return
            end
            recentCastAt = now
            local session = EnsureSession()
            session.casts = (tonumber(session.casts) or 0) + 1
            session.updatedAt = now
            local zone = ns.GetCurrentZone()
            if zone then
                session.zone = zone
            end
            NotifyRefresh()
        end

        local function OnLootOpened()
            if not IsFishingLootEvent(recentCastAt) then
                return
            end
            local session = EnsureSession()
            local total = 0
            local bestName
            local bestQuality = -1
            local count = 0
            if type(GetNumLootItems) == "function" then
                local ok, value = pcall(GetNumLootItems)
                if ok and type(value) == "number" then
                    count = value
                end
            end
            if type(GetLootSlotInfo) == "function" then
                for index = 1, count do
                    local ok, icon, name, quantity, currencyID, quality = pcall(GetLootSlotInfo, index)
                    if ok and type(name) == "string" and name ~= "" then
                        local amount = tonumber(quantity) or 1
                        if amount < 1 then
                            amount = 1
                        end
                        total = total + amount
                        local itemQuality = tonumber(quality) or 0
                        if bestName == nil or itemQuality > bestQuality then
                            bestName = name
                            bestQuality = itemQuality
                        end
                    end
                end
            end
            if total <= 0 then
                total = 1
            end
            session.catches = (tonumber(session.catches) or 0) + total
            if bestName then
                local currentBest = session.best
                local currentQuality = type(currentBest) == "table" and tonumber(currentBest.quality) or -1
                if type(currentBest) ~= "table" or bestQuality > currentQuality then
                    session.best = { name = bestName, quality = bestQuality }
                end
            end
            session.updatedAt = ns.Now()
            local zone = ns.GetCurrentZone()
            if zone then
                session.zone = zone
            end
            recentCastAt = nil
            NotifyRefresh()
        end

        ctx:RegisterEvent("UNIT_SPELLCAST_START", OnCastStart)
        ctx:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", OnCastStart)
        ctx:RegisterEvent("LOOT_OPENED", OnLootOpened)
    end,
}

local hudFeature = {
    id = "fishing.hud",
    name = L.HUD_FEATURE_NAME,
    description = L.HUD_FEATURE_DESC,
    group = L.GROUP_FISHING,
    default = false,
    order = 20,
    keywords = { "钓鱼", "fishing", "hud", "panel", "float", "面板" },
    options = {
        {
            key = "showCasts",
            type = "boolean",
            default = true,
            name = L.HUD_OPT_CASTS,
            description = L.HUD_OPT_CASTS_DESC,
        },
        {
            key = "showCatches",
            type = "boolean",
            default = true,
            name = L.HUD_OPT_CATCHES,
            description = L.HUD_OPT_CATCHES_DESC,
        },
        {
            key = "showRate",
            type = "boolean",
            default = true,
            name = L.HUD_OPT_RATE,
            description = L.HUD_OPT_RATE_DESC,
        },
        {
            key = "showTime",
            type = "boolean",
            default = true,
            name = L.HUD_OPT_TIME,
            description = L.HUD_OPT_TIME_DESC,
        },
        {
            key = "showBest",
            type = "boolean",
            default = true,
            name = L.HUD_OPT_BEST,
            description = L.HUD_OPT_BEST_DESC,
        },
        {
            key = "showZone",
            type = "boolean",
            default = true,
            name = L.HUD_OPT_ZONE,
            description = L.HUD_OPT_ZONE_DESC,
        },
        {
            key = "allowMove",
            type = "boolean",
            default = true,
            name = L.HUD_OPT_ALLOW_MOVE,
            description = L.HUD_OPT_ALLOW_MOVE_DESC,
        },
        {
            key = "moveModifier",
            type = "select",
            default = "shift",
            name = L.HUD_OPT_MOVE_MODIFIER,
            description = L.HUD_OPT_MOVE_MODIFIER_DESC,
            choices = {
                { value = "shift", label = "Shift" },
                { value = "ctrl", label = "Ctrl" },
                { value = "alt", label = "Alt" },
            },
        },
        {
            key = "panelWidth",
            type = "slider",
            default = 180,
            min = 120,
            max = 280,
            step = 10,
            name = L.HUD_OPT_PANEL_WIDTH,
            description = L.HUD_OPT_PANEL_WIDTH_DESC,
            keywords = { "width", "panel", "size", "宽度", "面板" },
            formatter = function(value)
                return string.format("%d px", math.floor((tonumber(value) or 180) + 0.5))
            end,
        },
        {
            key = "opacity",
            type = "slider",
            default = 1,
            min = 0.3,
            max = 1,
            step = 0.05,
            name = L.HUD_OPT_OPACITY,
            description = L.HUD_OPT_OPACITY_DESC,
            keywords = { "opacity", "alpha", "fade", "transparent", "不透明度", "透明", "整体" },
            formatter = function(value)
                return string.format("%d%%", math.floor((tonumber(value) or 1) * 100 + 0.5))
            end,
        },
        {
            key = "backgroundOpacity",
            type = "slider",
            default = 0,
            min = 0,
            max = 1,
            step = 0.05,
            name = L.HUD_OPT_BACKGROUND_OPACITY,
            description = L.HUD_OPT_BACKGROUND_OPACITY_DESC,
            keywords = { "background", "opacity", "alpha", "transparent", "背景", "不透明度", "透明" },
            formatter = function(value)
                return string.format("%d%%", math.floor((tonumber(value) or 0) * 100 + 0.5))
            end,
        },
        {
            key = "rowSpacing",
            type = "slider",
            default = 16,
            min = 10,
            max = 32,
            step = 1,
            name = L.HUD_OPT_ROW_SPACING,
            description = L.HUD_OPT_ROW_SPACING_DESC,
            keywords = { "row", "spacing", "pitch", "gap", "行距", "间距", "高度" },
            formatter = function(value)
                return string.format("%d px", math.floor((tonumber(value) or 16) + 0.5))
            end,
        },
        {
            key = "horizontalPadding",
            type = "slider",
            default = 10,
            min = 4,
            max = 20,
            step = 1,
            name = L.HUD_OPT_HORIZONTAL_PADDING,
            description = L.HUD_OPT_HORIZONTAL_PADDING_DESC,
            keywords = { "padding", "horizontal", "inset", "内边距", "水平" },
            formatter = function(value)
                return string.format("%d px", math.floor((tonumber(value) or 10) + 0.5))
            end,
        },
        {
            key = "verticalPadding",
            type = "slider",
            default = 8,
            min = 2,
            max = 20,
            step = 1,
            name = L.HUD_OPT_VERTICAL_PADDING,
            description = L.HUD_OPT_VERTICAL_PADDING_DESC,
            keywords = { "padding", "vertical", "inset", "内边距", "垂直" },
            formatter = function(value)
                return string.format("%d px", math.floor((tonumber(value) or 8) + 0.5))
            end,
        },
    },
    activate = ns.ActivateHud,
}

local manifest = {
    id = "fishing",
    api = 1,
    addon = addonName,
    title = L.TITLE,
    description = L.DESCRIPTION,
    category = "profession",
    order = 10,
    savedVariable = "WarbandMate_FishingDB",
    keywords = { "钓鱼", "fishing", "技能", "skill", "会话", "session", "统计", "stats" },
    views = {
        {
            id = "fishing.profession",
            title = L.VIEW_PROFESSION,
            keywords = { "钓鱼", "fishing", "专业", "profession", "技能", "skill" },
            create = ns.Views.CreateProfession,
            refresh = ns.Views.RefreshProfession,
        },
        {
            id = "fishing.stats",
            title = L.VIEW_STATS,
            keywords = { "钓鱼", "fishing", "统计", "stats", "会话", "session", "历史", "history" },
            create = ns.Views.CreateStats,
            refresh = ns.Views.RefreshStats,
        },
    },
    hasSettings = true,
    features = { trackerFeature, hudFeature },
}

if type(WarbandMateAPI) == "table" and type(WarbandMateAPI.DefineModule) == "function" then
    pcall(WarbandMateAPI.DefineModule, WarbandMateAPI, manifest)
end
