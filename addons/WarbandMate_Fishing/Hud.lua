local addonName, ns = ...
local L = ns.L
local UI = WarbandMateAPI and WarbandMateAPI:GetUI() or ns.UI

local PANEL_WIDTH = 180
local PANEL_MIN_WIDTH = 120
local PANEL_MAX_WIDTH = 280
local PAD_X = 10
local TOP_PAD = 8
local ROW_PITCH = 16
local LABEL_WIDTH = 46
local VALUE_WIDTH = 104

local HUD_ROWS = {
    { key = "casts", option = "showCasts", labelKey = "HUD_CASTS" },
    { key = "catches", option = "showCatches", labelKey = "HUD_CATCHES" },
    { key = "rate", option = "showRate", labelKey = "HUD_RATE" },
    { key = "time", option = "showTime", labelKey = "HUD_TIME" },
    { key = "best", option = "showBest", labelKey = "HUD_BEST" },
    { key = "zone", option = "showZone", labelKey = "HUD_ZONE" },
}

local hudState = { frame = nil, rows = nil, ctx = nil, module = nil }

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, a, b, c = pcall(fn, ...)
    if not ok then
        return nil
    end
    return a, b, c
end

local function HudOption(ctx, key, default)
    if ctx and type(ctx.GetOption) == "function" then
        local ok, value = pcall(ctx.GetOption, ctx, key)
        if ok and value ~= nil then
            return value
        end
    end
    return default
end

local function PanelOption(key, default)
    local ctx = hudState.ctx
    if not ctx then
        return default
    end
    return HudOption(ctx, key, default)
end

local function NumberOption(ctx, key, default, minimum, maximum)
    local value = tonumber(HudOption(ctx, key, default)) or default
    if minimum and value < minimum then
        value = minimum
    end
    if maximum and value > maximum then
        value = maximum
    end
    return value
end

local function ApplyBackgroundOpacity(frame, ctx)
    local factor = NumberOption(ctx, "backgroundOpacity", 0, 0, 1)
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

local function GetPosition(module)
    local data = module and type(ns.EnsureData) == "function" and ns.EnsureData(module) or nil
    local hud = data and data.hud
    if type(hud) == "table" then
        local x = tonumber(hud.x)
        local y = tonumber(hud.y)
        if x and y then
            return math.floor(x + 0.5), math.floor(y + 0.5)
        end
    end
    return 24, -280
end

local function ApplyPosition(frame, x, y)
    if type(frame.ClearAllPoints) == "function" then
        pcall(frame.ClearAllPoints, frame)
    end
    if type(frame.SetPoint) == "function" and UIParent then
        pcall(frame.SetPoint, frame, "TOPLEFT", UIParent, "TOPLEFT", x, y)
    end
end

local function SavePosition(frame, module)
    if not frame or type(frame.GetPoint) ~= "function" then
        return
    end
    local ok, _, _, x, y = pcall(frame.GetPoint, frame, 1)
    if not ok or type(x) ~= "number" or type(y) ~= "number" then
        return
    end
    local data = module and type(ns.EnsureData) == "function" and ns.EnsureData(module) or nil
    if data then
        data.hud = { x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
    end
end

local function EnsureHud(ctx)
    if hudState.frame and hudState.rows then
        return hudState.frame
    end
    if not UI or type(UI.CreatePanel) ~= "function" or type(UI.CreateLabel) ~= "function" then
        return nil
    end
    local module = ctx and ctx.module or hudState.module
    local x, y = GetPosition(module)
    local okCreate, frame = pcall(UI.CreatePanel, UI, UIParent, {
        name = "WarbandMateFishingHUDFrame",
        width = PANEL_WIDTH,
        height = 60,
        point = "TOPLEFT",
        relativeTo = UIParent,
        relativePoint = "TOPLEFT",
        x = x,
        y = y,
        variant = "panel",
    })
    if not okCreate or not frame then
        return nil
    end
    SafeCall(frame.SetFrameStrata, frame, "MEDIUM")
    if type(UI.EnablePanelDrag) == "function" then
        UI:EnablePanelDrag(frame, {
            canMove = function()
                return PanelOption("allowMove", true) and true or false
            end,
            getModifier = function()
                return PanelOption("moveModifier", "shift")
            end,
            onDragStop = function(panel)
                local target = hudState.module or module
                SavePosition(panel, target)
                local px, py = GetPosition(target)
                ApplyPosition(panel, px, py)
            end,
        })
    end

    local rows = {}
    local rowY = -TOP_PAD
    for _, def in ipairs(HUD_ROWS) do
        local okLabel, label = pcall(UI.CreateLabel, UI, frame, {
            kind = "label",
            text = L[def.labelKey] or def.key,
            point = "TOPLEFT",
            x = PAD_X,
            y = rowY,
            width = LABEL_WIDTH,
            color = "label",
            wrap = false,
        })
        local okValue, value = pcall(UI.CreateLabel, UI, frame, {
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
        rows[def.key] = {
            label = okLabel and label or nil,
            value = okValue and value or nil,
            def = def,
        }
        rowY = rowY - ROW_PITCH
    end
    frame.rows = rows
    hudState.frame = frame
    hudState.rows = rows
    hudState.module = module
    ApplyPosition(frame, x, y)
    return frame
end

local function RowText(key, session)
    session = type(session) == "table" and session or nil
    if key == "casts" then
        return tostring(math.max(0, math.floor(tonumber(session and session.casts) or 0)))
    elseif key == "catches" then
        return tostring(math.max(0, math.floor(tonumber(session and session.catches) or 0)))
    elseif key == "rate" then
        local casts = tonumber(session and session.casts) or 0
        local catches = tonumber(session and session.catches) or 0
        if casts <= 0 then
            return nil
        end
        return string.format("%.1f%%", math.max(0, math.min(100, catches / casts * 100)))
    elseif key == "time" then
        if not session then
            return nil
        end
        local started = tonumber(session.startedAt)
        if not started or started <= 0 then
            return nil
        end
        local now = type(ns.Now) == "function" and ns.Now() or 0
        local elapsed = math.max(0, now - started)
        if type(ns.FormatDuration) == "function" then
            return ns.FormatDuration(elapsed)
        end
        return string.format("%d:%02d", math.floor(elapsed / 60), math.floor(elapsed % 60))
    elseif key == "best" then
        local best = session and session.best
        if type(best) == "table" and type(best.name) == "string" and best.name ~= "" then
            return best.name
        elseif type(best) == "string" and best ~= "" then
            return best
        end
        return nil
    elseif key == "zone" then
        if session and type(session.zone) == "string" and session.zone ~= "" then
            return session.zone
        end
        if type(ns.GetCurrentZone) == "function" then
            local zone = ns.GetCurrentZone()
            if type(zone) == "string" and zone ~= "" then
                return zone
            end
        end
        return nil
    end
    return nil
end

local function Refresh()
    local frame = hudState.frame
    local rows = hudState.rows
    local ctx = hudState.ctx
    if not frame or not rows or not ctx then
        return
    end
    local module = hudState.module or ctx.module
    local data = type(ns.EnsureData) == "function" and ns.EnsureData(module) or nil
    local session = data and data.session or nil
    local width = NumberOption(ctx, "panelWidth", PANEL_WIDTH, PANEL_MIN_WIDTH, PANEL_MAX_WIDTH)
    local rowSpacing = NumberOption(ctx, "rowSpacing", ROW_PITCH, 10, 32)
    local horizontalPadding = NumberOption(ctx, "horizontalPadding", PAD_X, 4, 20)
    local verticalPadding = NumberOption(ctx, "verticalPadding", TOP_PAD, 2, 20)
    local opacity = NumberOption(ctx, "opacity", 1, 0.3, 1)
    local innerWidth = math.max(24, width - horizontalPadding * 2)
    local labelWidth = math.min(LABEL_WIDTH, math.max(24, math.floor(innerWidth * 0.35)))
    local valueWidth = math.max(24, innerWidth - labelWidth - 4)
    local y = -verticalPadding
    for _, def in ipairs(HUD_ROWS) do
        local row = rows[def.key]
        local allowed = HudOption(ctx, def.option, true) and true or false
        local text = allowed and RowText(def.key, session) or nil
        local shown = text ~= nil and text ~= "" and text ~= "--"
        if row then
            if shown then
                if row.label and type(row.label.ClearAllPoints) == "function" then
                    pcall(row.label.ClearAllPoints, row.label)
                    pcall(row.label.SetPoint, row.label, "TOPLEFT", horizontalPadding, y)
                    SafeCall(row.label.SetWidth, row.label, labelWidth)
                end
                if row.value and type(row.value.ClearAllPoints) == "function" then
                    pcall(row.value.ClearAllPoints, row.value)
                    pcall(row.value.SetPoint, row.value, "TOPRIGHT", -horizontalPadding, y)
                    SafeCall(row.value.SetWidth, row.value, valueWidth)
                end
                if row.value and type(row.value.SetText) == "function" then
                    pcall(row.value.SetText, row.value, text)
                end
                y = y - rowSpacing
            end
            if row.label and type(row.label.SetShown) == "function" then
                pcall(row.label.SetShown, row.label, shown)
            end
            if row.value and type(row.value.SetShown) == "function" then
                pcall(row.value.SetShown, row.value, shown)
            end
        end
    end
    SafeCall(frame.SetWidth, frame, width)
    SafeCall(frame.SetHeight, frame, math.max(30, -y + verticalPadding - 3))
    SafeCall(frame.SetAlpha, frame, opacity)
    ApplyBackgroundOpacity(frame, ctx)
end

function ns.ActivateHud(ctx)
    if type(ctx) ~= "table" then
        return
    end
    hudState.ctx = ctx
    hudState.module = ctx.module
    EnsureHud(ctx)
    if hudState.frame and type(hudState.frame.Show) == "function" then
        pcall(hudState.frame.Show, hudState.frame)
    end
    Refresh()
    if type(ctx.RegisterEvent) == "function" then
        ctx:RegisterEvent("LOOT_OPENED", Refresh)
        ctx:RegisterEvent("UNIT_SPELLCAST_START", Refresh)
        ctx:RegisterEvent("ZONE_CHANGED_NEW_AREA", Refresh)
        ctx:RegisterEvent("PLAYER_ENTERING_WORLD", Refresh)
    end
    if type(ctx.NewTicker) == "function" then
        ctx:NewTicker(1, Refresh)
    end
    if type(ctx.AddCleanup) == "function" then
        ctx:AddCleanup(function()
            if hudState.ctx == ctx then
                if hudState.frame and type(hudState.frame.Hide) == "function" then
                    pcall(hudState.frame.Hide, hudState.frame)
                end
                hudState.ctx = nil
            end
        end)
    end
end
