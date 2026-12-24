local addonName, ns = ...

local FEATURE_ID = "statspanel.show"
local PANEL_WIDTH = 180
local PANEL_MIN_WIDTH = 120
local PANEL_MAX_WIDTH = 280
local PAD_X = 10
local TOP_PAD = 8
local ROW_PITCH = 16
local GROUP_GAP = 2
local LABEL_WIDTH = 70
local VALUE_WIDTH = 100

-- Compact character stats panel: no title bar, focus on item level,
-- primary attributes and enhanced (secondary) attributes. Every label is a
-- concise two-character title.
local ROW_DEFS = {
    { key = "itemLevel", group = 1, option = "showItemLevel", default = true, labelEn = "iLvl", labelZh = "装" .. "等" },
    { key = "strength", group = 2, option = "showAttributes", default = true, labelEn = "Strength", labelZh = "力量" },
    { key = "agility", group = 2, option = "showAttributes", default = true, labelEn = "Agility", labelZh = "敏捷" },
    { key = "intellect", group = 2, option = "showAttributes", default = true, labelEn = "Intellect", labelZh = "智力" },
    { key = "stamina", group = 2, option = "showAttributes", default = true, labelEn = "Stamina", labelZh = "耐力" },
    { key = "armor", group = 2, option = "showAttributes", default = true, labelEn = "Armor", labelZh = "护甲" },
    { key = "crit", group = 3, option = "showSecondary", default = true, labelEn = "Crit", labelZh = "爆击" },
    { key = "haste", group = 3, option = "showSecondary", default = true, labelEn = "Haste", labelZh = "急速" },
    { key = "mastery", group = 3, option = "showSecondary", default = true, labelEn = "Mastery", labelZh = "精通" },
    { key = "versatility", group = 3, option = "showSecondary", default = true, labelEn = "Versatility", labelZh = "全能" },
    { key = "speed", group = 3, option = "showSecondary", default = true, labelEn = "Speed", labelZh = "移速" },
}

local PRIMARY_KEYS = { "strength", "agility", "intellect" }
local PRIMARY_BY_CLASS = {
    WARRIOR = "strength",
    PALADIN = "strength",
    DEATHKNIGHT = "strength",
    ROGUE = "agility",
    HUNTER = "agility",
    DEMONHUNTER = "agility",
    MONK = "agility",
    MAGE = "intellect",
    PRIEST = "intellect",
    WARLOCK = "intellect",
    EVOKER = "intellect",
    SHAMAN = "intellect",
    DRUID = "intellect",
}

local function IsSecretValue(value)
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if ok and secret then
            return true
        end
    end
    if type(canaccessvalue) == "function" then
        local ok, accessible = pcall(canaccessvalue, value)
        if ok and accessible == false then
            return true
        end
    end
    return false
end

local function ReadNumber(value)
    if type(value) ~= "number" then
        return nil
    end
    -- Secret numbers cannot be compared/format-converted safely; check before
    -- any NaN/infinity comparison.
    if IsSecretValue(value) then
        return nil
    end
    if value ~= value or value == math.huge or value == -math.huge then
        return nil
    end
    return value
end

local function CallNumber(func, ...)
    if type(func) ~= "function" then
        return nil, false
    end
    local ok, value = pcall(func, ...)
    if not ok then
        return nil, false
    end
    if IsSecretValue(value) then
        return nil, true
    end
    return ReadNumber(value), false
end

local function CallNumberResult(func, resultIndex, ...)
    if type(func) ~= "function" then
        return nil, false
    end
    local results = { pcall(func, ...) }
    if not results[1] then
        return nil, false
    end
    local raw = results[(resultIndex or 1) + 1]
    if IsSecretValue(raw) then
        return nil, true
    end
    return ReadNumber(raw), false
end

local function FormatPercent(value)
    value = ReadNumber(value)
    if not value then
        return nil
    end
    return string.format("%.1f%%", value)
end

local function CallMethod(object, method, ...)
    if not object or type(object[method]) ~= "function" then
        return false
    end
    local ok = pcall(object[method], object, ...)
    return ok
end

local function SetShown(region, shown)
    if not region then
        return
    end
    shown = shown and true or false
    if type(region.SetShown) == "function" then
        pcall(region.SetShown, region, shown)
    elseif shown then
        if type(region.Show) == "function" then
            pcall(region.Show, region)
        end
    elseif type(region.Hide) == "function" then
        pcall(region.Hide, region)
    end
end

local function SetText(fontString, text)
    if fontString and type(fontString.SetText) == "function" then
        pcall(fontString.SetText, fontString, text or "")
    end
end

local function FormatNumber(value)
    value = ReadNumber(value)
    if not value then
        return nil
    end
    local UI = ns.UI
    if UI and type(UI.FormatNumber) == "function" then
        local ok, text = pcall(UI.FormatNumber, UI, value)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    if math.abs(value) >= 1000000 then
        return string.format("%.1fM", value / 1000000)
    end
    if math.abs(value) >= 10000 then
        return string.format("%.1fK", value / 1000)
    end
    if value == math.floor(value) then
        return string.format("%d", math.floor(value))
    end
    return string.format("%.1f", value)
end

local function ReadOption(ctx, module, key, default)
    if ctx and type(ctx.GetOption) == "function" then
        local ok, value = pcall(ctx.GetOption, ctx, key)
        if ok and value ~= nil then
            return value
        end
    end
    local options = module and module.settings and module.settings.options
    local featureOptions = type(options) == "table" and options[FEATURE_ID] or nil
    if type(featureOptions) == "table" and featureOptions[key] ~= nil then
        return featureOptions[key]
    end
    return default
end

local function GetModuleValues(module)
    if type(module) ~= "table" then
        return nil
    end
    if type(module.settings) ~= "table" then
        module.settings = {}
    end
    if type(module.settings.values) ~= "table" then
        module.settings.values = {}
    end
    return module.settings.values
end

local function GetSavedPosition(module)
    local values = GetModuleValues(module)
    if not values then
        return 24, -160
    end
    local x = ReadNumber(values.statPanelX)
    local y = ReadNumber(values.statPanelY)
    if not x then
        x = 24
        values.statPanelX = x
    end
    if not y then
        y = -160
        values.statPanelY = y
    end
    return x, y
end

local function ApplyPosition(frame, x, y)
    if not frame then
        return
    end
    if type(frame.ClearAllPoints) == "function" then
        pcall(frame.ClearAllPoints, frame)
    end
    if type(frame.SetPoint) == "function" and UIParent then
        pcall(frame.SetPoint, frame, "TOPLEFT", UIParent, "TOPLEFT", x, y)
    end
end

local function SaveFramePosition(frame, module)
    if not frame then
        return
    end
    local x, y = nil, nil
    if type(frame.GetLeft) == "function" and type(frame.GetTop) == "function"
        and UIParent and type(UIParent.GetTop) == "function" then
        local okLeft, left = pcall(frame.GetLeft, frame)
        local okTop, top = pcall(frame.GetTop, frame)
        local okUITop, uiTop = pcall(UIParent.GetTop, UIParent)
        if okLeft and okTop and okUITop
            and type(left) == "number" and type(top) == "number" and type(uiTop) == "number" then
            local uiLeft = 0
            if type(UIParent.GetLeft) == "function" then
                local okUILeft, value = pcall(UIParent.GetLeft, UIParent)
                if okUILeft and type(value) == "number" then
                    uiLeft = value
                end
            end
            x = left - uiLeft
            y = top - uiTop
        end
    end
    if (type(x) ~= "number" or type(y) ~= "number") and type(frame.GetPoint) == "function" then
        local ok, _, _, _, px, py = pcall(frame.GetPoint, frame, 1)
        if ok and type(px) == "number" and type(py) == "number" then
            x, y = px, py
        end
    end
    if type(x) ~= "number" or type(y) ~= "number" then
        return
    end
    local values = GetModuleValues(module)
    if values then
        values.statPanelX = x
        values.statPanelY = y
    end
end

local panelState = {
    frame = nil,
    rows = nil,
    ctx = nil,
    module = nil,
}

local function PanelOption(key, default)
    local module = panelState.module or (panelState.ctx and panelState.ctx.module)
    return ReadOption(panelState.ctx, module, key, default)
end

local function EnsurePanel(module)
    if panelState.frame and panelState.rows then
        return panelState.frame, panelState.rows
    end
    local UI = ns.UI
    if not UI or type(UI.CreatePanel) ~= "function" or type(UI.CreateLabel) ~= "function" then
        return nil, nil
    end
    local okCreate, frame = pcall(UI.CreatePanel, UI, UIParent, {
        name = "WarbandMateStatsPanel",
        width = PANEL_WIDTH,
        height = 60,
        x = 24,
        y = -160,
        point = "TOPLEFT",
        relativeTo = UIParent,
        relativePoint = "TOPLEFT",
        variant = "panel",
    })
    if not okCreate or not frame then
        return nil, nil
    end

    CallMethod(frame, "SetFrameStrata", "MEDIUM")
    if type(UI.EnablePanelDrag) == "function" then
        UI:EnablePanelDrag(frame, {
            canMove = function()
                return PanelOption("allowMove", true) and true or false
            end,
            modifier = "shift",
            onDragStop = function(panel)
                local target = panelState.module or module
                SaveFramePosition(panel, target)
                local x, y = GetSavedPosition(target)
                ApplyPosition(panel, x, y)
            end,
        })
    end

    local rows = {}
    local rowY = -TOP_PAD
    for _, def in ipairs(ROW_DEFS) do
        local label = UI:CreateLabel(frame, {
            kind = "label",
            text = ns.T(def.labelEn, def.labelZh),
            point = "TOPLEFT",
            x = PAD_X,
            y = rowY,
            width = LABEL_WIDTH,
            align = "left",
            color = "label",
            wrap = false,
        })
        local value = UI:CreateLabel(frame, {
            kind = "value",
            text = "",
            point = "TOPRIGHT",
            x = -PAD_X,
            y = rowY,
            width = VALUE_WIDTH,
            align = "right",
            color = "value",
            wrap = false,
        })
        rows[def.key] = { label = label, value = value, def = def }
    end

    frame.rows = rows
    panelState.frame = frame
    panelState.rows = rows
    local x, savedY = GetSavedPosition(module)
    ApplyPosition(frame, x, savedY)
    return frame, rows
end

local function ReadUnitStat(index)
    local value, secret = CallNumberResult(UnitStat, 2, "player", index)
    if secret then
        return nil, true
    end
    if value ~= nil then
        return value, false
    end
    return CallNumberResult(UnitStat, 1, "player", index)
end

local function ReadItemLevel()
    if type(GetAverageItemLevel) ~= "function" then
        return nil, false
    end
    local ok, equipped, overall = pcall(GetAverageItemLevel)
    if not ok then
        return nil, false
    end
    if IsSecretValue(overall) or IsSecretValue(equipped) then
        return nil, true
    end
    local value = ReadNumber(overall) or ReadNumber(equipped)
    return value, false
end

local function ReadVersatility()
    local rating = rawget(_G, "CR_VERSATILITY_DAMAGE_DONE")
    if not rating then
        return nil, false
    end
    local value, secret = CallNumber(GetVersatilityBonus, rating)
    if secret then
        return nil, true
    end
    if value == nil then
        value, secret = CallNumber(GetCombatRatingBonus, rating)
        if secret then
            return nil, true
        end
    end
    return ReadNumber(value), false
end

local function ReadSpeedPercent()
    local speed, secret = CallNumber(GetUnitSpeed, "player")
    if secret then
        return nil, true
    end
    local value = ReadNumber(speed)
    if not value then
        return nil, false
    end
    return value / 7 * 100, false
end

-- Cache the last reliably readable stats so combat secret values keep the
-- panel populated instead of collapsing to only the item level row. The cache
-- is persisted in the host SavedVariables so reloading directly into combat
-- still has values to show until readable APIs return after combat.
local lastKnownStats = nil

local function EnsureLastKnownStats(module)
    if type(lastKnownStats) == "table" then
        return lastKnownStats
    end
    lastKnownStats = {}
    local saved
    if module then
        if type(module.slice) == "table" and type(module.slice.lastStats) == "table" then
            saved = module.slice.lastStats
        elseif type(module.db) == "table" and type(module.db.statPanelStats) == "table" then
            saved = module.db.statPanelStats
        end
    end
    if type(saved) == "table" then
        for key, value in pairs(saved) do
            local number = ReadNumber(value)
            if number ~= nil then
                lastKnownStats[key] = number
            end
        end
    end
    return lastKnownStats
end

local function PersistLastKnownStats(module)
    if type(lastKnownStats) ~= "table" or not module then
        return
    end
    if type(module.slice) == "table" then
        module.slice.lastStats = lastKnownStats
    elseif type(module.db) == "table" then
        module.db.statPanelStats = lastKnownStats
    end
end

local function CollectRawStats(module)
    local raw = {}
    local cache = EnsureLastKnownStats(module)
    local dirty = false
    local function setStat(key, value, secret)
        if secret then
            -- Secret combat numbers cannot be read; keep the last safe value.
            local cached = cache[key]
            if cached ~= nil then
                raw[key] = cached
            end
            return
        end
        raw[key] = value
        if value ~= nil then
            if cache[key] ~= value then
                cache[key] = value
                dirty = true
            end
        elseif cache[key] ~= nil then
            cache[key] = nil
            dirty = true
        end
    end

    local itemLevel, itemSecret = ReadItemLevel()
    setStat("itemLevel", itemLevel, itemSecret)
    local strength, strengthSecret = ReadUnitStat(1)
    setStat("strength", strength, strengthSecret)
    local agility, agilitySecret = ReadUnitStat(2)
    setStat("agility", agility, agilitySecret)
    local stamina, staminaSecret = ReadUnitStat(3)
    setStat("stamina", stamina, staminaSecret)
    local intellect, intellectSecret = ReadUnitStat(4)
    setStat("intellect", intellect, intellectSecret)
    local armor, armorSecret = CallNumberResult(UnitArmor, 2, "player")
    if armor == nil and not armorSecret then
        armor, armorSecret = CallNumberResult(UnitArmor, 1, "player")
    end
    setStat("armor", armor, armorSecret)
    local crit, critSecret = CallNumber(GetCritChance)
    if crit == nil and not critSecret then
        crit, critSecret = CallNumber(GetSpellCritChance, 1)
    end
    setStat("crit", crit, critSecret)
    local haste, hasteSecret = CallNumber(GetHaste)
    setStat("haste", haste, hasteSecret)
    local mastery, masterySecret = CallNumber(GetMasteryEffect)
    setStat("mastery", mastery, masterySecret)
    local versatility, versatilitySecret = ReadVersatility()
    setStat("versatility", versatility, versatilitySecret)
    local speed, speedSecret = ReadSpeedPercent()
    setStat("speed", speed, speedSecret)

    if dirty then
        PersistLastKnownStats(module)
    end
    return raw
end

local function PickPrimaryKey(raw)
    local bestKey, bestValue = nil, -1
    for _, key in ipairs(PRIMARY_KEYS) do
        local value = ReadNumber(raw[key])
        if value and value > bestValue then
            bestKey, bestValue = key, value
        end
    end
    if bestKey and bestValue and bestValue > 0 then
        return bestKey
    end
    if type(UnitClass) == "function" then
        local ok, _, classToken = pcall(UnitClass, "player")
        if ok and type(classToken) == "string" then
            return PRIMARY_BY_CLASS[classToken]
        end
    end
    return nil
end

local function BuildRowTexts(module)
    local raw = CollectRawStats(module)
    local primaryKey = PickPrimaryKey(raw)
    local texts = {}
    for _, def in ipairs(ROW_DEFS) do
        local key = def.key
        local text
        if key == "itemLevel" then
            if raw.itemLevel then
                text = string.format("%.1f", raw.itemLevel)
            end
        elseif key == "strength" or key == "agility" or key == "intellect" then
            if key == primaryKey then
                local value = ReadNumber(raw[key])
                if value and value > 0 then
                    text = FormatNumber(value)
                end
            end
        elseif key == "stamina" or key == "armor" then
            local value = ReadNumber(raw[key])
            if value and value > 0 then
                text = FormatNumber(value)
            end
        elseif key == "speed" then
            local value = ReadNumber(raw[key])
            if value and value > 0 then
                text = FormatPercent(value)
            end
        else
            text = FormatPercent(raw[key])
        end
        texts[key] = text
    end
    return texts
end

local function ReadNumberOption(ctx, module, key, default, minimum, maximum)
    local value = ReadNumber(ReadOption(ctx, module, key, default)) or default
    if minimum and value < minimum then
        value = minimum
    end
    if maximum and value > maximum then
        value = maximum
    end
    return value
end

local function ApplyBackgroundOpacity(frame, ctx, module)
    local UI = ns.UI
    if not frame or not UI then
        return
    end
    local factor = ReadNumberOption(ctx, module, "backgroundOpacity", 0, 0, 1)
    local fill = type(UI.GetColor) == "function" and UI:GetColor("surfacePanel")
        or { 0.078, 0.074, 0.078, 0.96 }
    local border = type(UI.GetColor) == "function" and UI:GetColor("border")
        or { 0.78, 0.72, 0.62, 0.18 }
    local fillColor = { fill[1], fill[2], fill[3], (fill[4] or 1) * factor }
    local borderColor
    if factor > 0 then
        borderColor = { border[1], border[2], border[3], (border[4] or 1) * factor }
    else
        borderColor = false
    end
    if type(UI.SetBackdropColors) == "function" then
        pcall(UI.SetBackdropColors, UI, frame, fillColor, borderColor)
    end
    if type(UI.SetSurfaceSheen) == "function" then
        if factor > 0 then
            pcall(UI.SetSurfaceSheen, UI, frame, "highlight", factor)
        else
            pcall(UI.SetSurfaceSheen, UI, frame, nil, false)
        end
    end
end

local function Refresh(moduleOverride)
    local frame = panelState.frame
    local rows = panelState.rows
    local ctx = panelState.ctx
    if not frame or not rows or not ctx then
        return
    end
    local module = moduleOverride or panelState.module or ctx.module
    local rowSpacing = ReadNumberOption(ctx, module, "rowSpacing", ROW_PITCH, 10, 32)
    local groupSpacing = ReadNumberOption(ctx, module, "groupSpacing", GROUP_GAP, 0, 16)
    local horizontalPadding = ReadNumberOption(ctx, module, "horizontalPadding", PAD_X, 4, 20)
    local verticalPadding = ReadNumberOption(ctx, module, "verticalPadding", TOP_PAD, 2, 20)
    local width = ReadNumberOption(ctx, module, "panelWidth", PANEL_WIDTH, PANEL_MIN_WIDTH, PANEL_MAX_WIDTH)
    local opacity = ReadNumberOption(ctx, module, "opacity", 1, 0.3, 1)
    local innerWidth = math.max(24, width - horizontalPadding * 2)
    local labelWidth = math.min(LABEL_WIDTH, math.max(24, math.floor(innerWidth * 0.42)))
    local valueWidth = math.max(24, innerWidth - labelWidth - 4)
    local texts = BuildRowTexts(module)
    local y = -verticalPadding
    local lastGroup = nil
    for _, def in ipairs(ROW_DEFS) do
        local row = rows[def.key]
        local enabled = ReadOption(ctx, module, def.option, def.default) and true or false
        local text = enabled and texts[def.key] or nil
        local shown = text ~= nil and text ~= ""
        if row then
            if shown then
                if lastGroup and def.group ~= lastGroup then
                    y = y - groupSpacing
                end
                if row.label then
                    if type(row.label.ClearAllPoints) == "function" then
                        pcall(row.label.ClearAllPoints, row.label)
                    end
                    if type(row.label.SetPoint) == "function" then
                        pcall(row.label.SetPoint, row.label, "TOPLEFT", horizontalPadding, y)
                    end
                    CallMethod(row.label, "SetWidth", labelWidth)
                end
                if row.value then
                    if type(row.value.ClearAllPoints) == "function" then
                        pcall(row.value.ClearAllPoints, row.value)
                    end
                    if type(row.value.SetPoint) == "function" then
                        pcall(row.value.SetPoint, row.value, "TOPRIGHT", -horizontalPadding, y)
                    end
                    CallMethod(row.value, "SetWidth", valueWidth)
                end
                SetText(row.value, text)
                y = y - rowSpacing
                lastGroup = def.group
            end
            SetShown(row.label, shown)
            SetShown(row.value, shown)
        end
    end
    local height = math.max(28, -y + verticalPadding - 3)
    CallMethod(frame, "SetHeight", height)
    CallMethod(frame, "SetWidth", width)
    if type(frame.SetAlpha) == "function" then
        pcall(frame.SetAlpha, frame, opacity)
    end
    ApplyBackgroundOpacity(frame, ctx, module)
end

local function OnStatEvent()
    Refresh()
end

local function OnUnitStatEvent(event, unit)
    if unit == nil or unit == "player" then
        Refresh()
    end
end

if WarbandMateAPI and WarbandMateAPI.DefineModule then
    WarbandMateAPI:DefineModule({
        id = "statspanel",
        api = 1,
        title = ns.T("Stats Panel", "属性面板"),
        description = ns.T("Shows a compact movable panel focused on item level, primary attributes and secondary attributes.",
            "显示紧凑可移动的角色属性面板，集中展示物品等级、属性与强化属性。"),
        category = "interface",
        group = "units",
        order = 80,
        keywords = { "stats", "panel", "hud", "attributes",
            "属性", "面板", "力量", "敏捷", "智力", "耐力", "护甲", "爆击", "急速", "精通", "全能", "移速",
            "item level", "物品等级" },
        features = {
            {
                id = FEATURE_ID,
                name = ns.T("Show Stats Panel", "显示属性面板"),
                description = ns.T("Enable the compact floating stats panel; choose which groups to show and configure dragging below.",
                    "启用紧凑悬浮属性面板；可在下方选择展示分组并配置拖动方式。"),
                default = false,
                panel = true,
                order = 10,
                group = ns.T("Display", "显示"),
                keywords = { "stats", "panel", "hud", "属性", "面板", "物品等级", "强化属性" },
                options = {
                    {
                        key = "showItemLevel",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show item level", "显示物品等级"),
                        description = ns.T("Show average equipped item level.", "显示当前平均装备物品等级。"),
                        keywords = { "item level", "ilvl", "物品等级" },
                    },
                    {
                        key = "showAttributes",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show attributes", "显示属性"),
                        description = ns.T("Show primary attribute, stamina and armor.", "显示主属性、耐力与护甲。"),
                        keywords = { "attributes", "strength", "agility", "intellect", "stamina", "armor", "属性", "力量", "敏捷", "智力", "耐力", "护甲" },
                    },
                    {
                        key = "showSecondary",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show enhanced attributes", "显示强化属性"),
                        description = ns.T("Show critical strike, haste, mastery, versatility and movement speed.",
                            "显示爆击、急速、精通、全能与移速。"),
                        keywords = { "secondary", "crit", "haste", "mastery", "versatility", "speed", "强化属性", "爆击", "急速", "精通", "全能", "移速" },
                    },
                    {
                        key = "allowMove",
                        type = "boolean",
                        default = true,
                        name = ns.T("Shift-drag to move", "按住 Shift 拖动移动"),
                        description = ns.T("Hold Shift while dragging the panel to reposition it; uncheck to disable dragging.",
                            "按住 Shift 拖动面板可调整位置；取消勾选后无法拖动。"),
                        keywords = { "shift", "move", "drag", "position", "移动", "拖动", "位置" },
                    },
                    {
                        key = "panelWidth",
                        type = "slider",
                        default = PANEL_WIDTH,
                        min = PANEL_MIN_WIDTH,
                        max = PANEL_MAX_WIDTH,
                        step = 10,
                        name = ns.T("Panel width", "面板宽度"),
                        description = ns.T("Width of the floating stats panel in pixels.", "悬浮属性面板的宽度（像素）。"),
                        formatter = function(value)
                            return string.format("%d", math.floor((tonumber(value) or PANEL_WIDTH) + 0.5))
                        end,
                    },
                    {
                        key = "opacity",
                        type = "slider",
                        default = 1,
                        min = 0.3,
                        max = 1,
                        step = 0.05,
                        name = ns.T("Overall opacity", "整体不透明度"),
                        description = ns.T("Opacity of the whole floating stats panel, including text and background.",
                            "悬浮属性面板整体（含文字与背景）的不透明度。"),
                        keywords = { "opacity", "alpha", "fade", "透明", "不透明度", "整体" },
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
                        name = ns.T("Background opacity", "背景不透明度"),
                        description = ns.T("Opacity of the panel background, border and highlight only; text stays solid. 0% is the default transparent look.",
                            "仅调整面板背景、边框与高光的不透明度，文字保持清晰；0% 为默认透明外观。"),
                        keywords = { "background", "opacity", "alpha", "transparent", "背景", "不透明度", "透明" },
                        formatter = function(value)
                            return string.format("%d%%", math.floor((tonumber(value) or 0) * 100 + 0.5))
                        end,
                    },
                    {
                        key = "rowSpacing",
                        hidden = true,
                        type = "slider",
                        default = ROW_PITCH,
                        min = 10,
                        max = 32,
                        step = 1,
                        name = ns.T("Row spacing", "行距"),
                        description = ns.T("Vertical distance in pixels between attribute rows.", "属性各行之间的垂直像素距离。"),
                        keywords = { "row", "spacing", "pitch", "gap", "行距", "间距", "高度" },
                        formatter = function(value)
                            return string.format("%d px", math.floor((tonumber(value) or ROW_PITCH) + 0.5))
                        end,
                    },
                    {
                        key = "groupSpacing",
                        hidden = true,
                        type = "slider",
                        default = GROUP_GAP,
                        min = 0,
                        max = 16,
                        step = 1,
                        name = ns.T("Group spacing", "分组间距"),
                        description = ns.T("Extra vertical gap between the item level, primary and secondary groups.",
                            "物品等级、主属性与强化属性分组之间的额外垂直间距。"),
                        keywords = { "group", "spacing", "gap", "分组", "间距" },
                        formatter = function(value)
                            return string.format("%d px", math.floor((tonumber(value) or GROUP_GAP) + 0.5))
                        end,
                    },
                    {
                        key = "horizontalPadding",
                        hidden = true,
                        type = "slider",
                        default = PAD_X,
                        min = 4,
                        max = 20,
                        step = 1,
                        name = ns.T("Horizontal padding", "水平内边距"),
                        description = ns.T("Left and right padding between panel edges and labels/values.",
                            "面板左右边缘与标签/数值之间的内边距。"),
                        keywords = { "padding", "horizontal", "inset", "内边距", "水平" },
                        formatter = function(value)
                            return string.format("%d px", math.floor((tonumber(value) or PAD_X) + 0.5))
                        end,
                    },
                    {
                        key = "verticalPadding",
                        hidden = true,
                        type = "slider",
                        default = TOP_PAD,
                        min = 2,
                        max = 20,
                        step = 1,
                        name = ns.T("Vertical padding", "垂直内边距"),
                        description = ns.T("Top and bottom padding inside the stats panel.",
                            "属性面板内部上下方向的内边距。"),
                        keywords = { "padding", "vertical", "inset", "内边距", "垂直" },
                        formatter = function(value)
                            return string.format("%d px", math.floor((tonumber(value) or TOP_PAD) + 0.5))
                        end,
                    },
                },
                activate = function(ctx)
                    local module = ctx.module
                    if not module and type(WarbandMateAPI) == "table" and type(WarbandMateAPI.GetModule) == "function" then
                        local ok, resolved = pcall(WarbandMateAPI.GetModule, WarbandMateAPI, "statspanel")
                        if ok then
                            module = resolved
                        end
                    end
                    panelState.ctx = ctx
                    panelState.module = module
                    local frame = EnsurePanel(module)
                    if not frame then
                        if type(ctx.LogError) == "function" then
                            ctx:LogError("failed to create stats panel frame")
                        end
                        return
                    end
                    local function cleanup()
                        if panelState.ctx == ctx then
                            panelState.ctx = nil
                        end
                        if type(frame.Hide) == "function" then
                            pcall(frame.Hide, frame)
                        end
                    end
                    if type(ctx.AddCleanup) == "function" then
                        ctx:AddCleanup(cleanup)
                    end
                    if type(ctx.RegisterEvent) == "function" then
                        ctx:RegisterEvent("PLAYER_ENTERING_WORLD", OnStatEvent)
                        ctx:RegisterEvent("PLAYER_REGEN_ENABLED", OnStatEvent)
                        ctx:RegisterEvent("PLAYER_LEVEL_UP", OnStatEvent)
                        ctx:RegisterEvent("UNIT_POWER_UPDATE", OnUnitStatEvent)
                        ctx:RegisterEvent("PLAYER_MONEY", OnStatEvent)
                        ctx:RegisterEvent("UNIT_HEALTH", OnUnitStatEvent)
                        ctx:RegisterEvent("UNIT_MAXHEALTH", OnUnitStatEvent)
                        ctx:RegisterEvent("UNIT_POWER_FREQUENT", OnUnitStatEvent)
                        ctx:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", OnStatEvent)
                    end
                    local x, y = GetSavedPosition(module)
                    ApplyPosition(frame, x, y)
                    if type(frame.Show) == "function" then
                        pcall(frame.Show, frame)
                    end
                    Refresh(module)
                end,
                deactivate = function(ctx)
                    if panelState.ctx == ctx then
                        panelState.ctx = nil
                    end
                    local frame = panelState.frame
                    if frame and type(frame.Hide) == "function" then
                        pcall(frame.Hide, frame)
                    end
                end,
                applyOption = function(ctx, key, value)
                    if panelState.ctx == ctx then
                        Refresh(panelState.module)
                    end
                end,
            },
        },
    })
end
