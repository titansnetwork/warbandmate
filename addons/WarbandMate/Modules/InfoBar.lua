local addonName, ns = ...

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

-- Performance readout (independent Info Bar module) --------------------------

local FEATURE_ID = "infobar.performance"
local DEFAULT_INTERVAL = 1

local function ApplyLegacyPerformanceMigration(module)
    local settings = module and module.settings
    if type(settings) ~= "table" then
        return false
    end
    if type(settings.migrations) == "table" and settings.migrations.statspanelPerformance then
        return false
    end
    local registry = ns.Registry
    local oldModule = registry and type(registry.GetModule) == "function"
        and registry:GetModule("statspanel") or nil
    if oldModule and type(registry.Prepare) == "function" then
        pcall(registry.Prepare, registry, oldModule)
    end
    local old = oldModule and oldModule.settings
    if type(old) ~= "table" then
        return false
    end
    local oldEnabled = type(old.enabled) == "table" and old.enabled["statspanel.performance"] or nil
    if oldEnabled ~= nil then
        settings.enabled = type(settings.enabled) == "table" and settings.enabled or {}
        settings.enabled[FEATURE_ID] = oldEnabled and true or false
    end
    local oldOptions = type(old.options) == "table" and old.options["statspanel.performance"] or nil
    if type(oldOptions) == "table" then
        local newOptions = type(settings.options) == "table" and settings.options[FEATURE_ID] or nil
        if type(newOptions) == "table" then
            for _, key in ipairs({ "showFps", "showPing", "showDurability", "updateInterval" }) do
                if oldOptions[key] ~= nil then
                    newOptions[key] = oldOptions[key]
                end
            end
        end
    end
    return true
end

local function MigrateLegacyPerformance(module)
    local db = module and (module.db or ns.db) or ns.db
    if ns.Migrations and type(ns.Migrations.Run) == "function" then
        return ns.Migrations:Run(db, "infobar.performance.legacy", function()
            return ApplyLegacyPerformanceMigration(module)
        end, { token = 1 })
    end
    return ApplyLegacyPerformanceMigration(module)
end

-- Performance readout --------------------------------------------------------

local performanceState = {
    frame = nil,
    container = nil,
    ticker = nil,
    ctx = nil,
    module = nil,
    last = {},
}

local function ReadPerformanceOption(ctx, module, key, default)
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

local function PerformanceColorHex(token)
    local UI = ns.UI
    local color
    if UI and type(UI.GetColor) == "function" then
        local ok, value = pcall(UI.GetColor, UI, token)
        if ok and type(value) == "table" then
            color = value
        end
    end
    if type(color) ~= "table" then
        if token == "good" then
            color = { 0.45, 0.86, 0.55 }
        elseif token == "warn" then
            color = { 0.96, 0.78, 0.32 }
        elseif token == "bad" then
            color = { 0.95, 0.42, 0.42 }
        else
            color = { 0.58, 0.61, 0.66 }
        end
    end
    local function channel(value)
        local number = math.max(0, math.min(1, tonumber(value) or 0))
        return math.floor(number * 255 + 0.5)
    end
    return string.format("ff%02x%02x%02x", channel(color[1]), channel(color[2]), channel(color[3]))
end

local function ColorPerformanceText(text, token)
    return "|c" .. PerformanceColorHex(token or "text") .. tostring(text) .. "|r"
end

local function IsFrameVisible(frame)
    if not frame or type(frame.GetObjectType) ~= "function" then
        return false
    end
    local shown = true
    if type(frame.IsVisible) == "function" then
        local ok, value = pcall(frame.IsVisible, frame)
        shown = ok and value == true
    elseif type(frame.IsShown) == "function" then
        local ok, value = pcall(frame.IsShown, frame)
        shown = ok and value == true
    end
    return shown
end

local function ResolvePerformanceAnchor()
    -- Prefer the bag bar/container above the micro menu so the readout sits
    -- above the bags instead of being covered by them. MicroMenu keeps a
    -- higher fallback offset for layouts that do not expose BagsBar.
    local candidates = {
        { name = "BagsBar", y = 8 },
        { name = "MicroMenuContainer", y = 8 },
        { name = "MicroMenu", y = 34 },
        { name = "MainMenuBar", y = 8 },
    }
    for _, candidate in ipairs(candidates) do
        local frame = rawget(_G, candidate.name)
        if IsFrameVisible(frame) then
            return frame, "TOPRIGHT", -4, candidate.y
        end
    end
    if UIParent then
        return UIParent, "BOTTOMRIGHT", -14, 84
    end
    return nil, "TOPLEFT", 0, 0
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

local function GetSavedPerformancePosition(module)
    local values = GetModuleValues(module)
    if not values then
        return nil, nil
    end
    local x = ReadNumber(values.infoBarX)
    local y = ReadNumber(values.infoBarY)
    if x and y then
        return x, y
    end
    return nil, nil
end

local function ApplyPerformancePosition(container, module)
    if not container or type(container.SetPoint) ~= "function" then
        return
    end
    if type(container.IsMoving) == "function" then
        local okMoving, moving = pcall(container.IsMoving, container)
        if okMoving and moving then
            return
        end
    end
    if type(container.ClearAllPoints) == "function" then
        pcall(container.ClearAllPoints, container)
    end
    local x, y = GetSavedPerformancePosition(module)
    if x and y and UIParent then
        pcall(container.SetPoint, container, "TOPLEFT", UIParent, "TOPLEFT", x, y)
        return
    end
    local anchor, relativePoint, ax, ay = ResolvePerformanceAnchor()
    pcall(container.SetPoint, container, "BOTTOMRIGHT", anchor or UIParent,
        relativePoint or "BOTTOMRIGHT", ax, ay)
end

local function SavePerformancePosition(container, module)
    if not container or type(container.GetPoint) ~= "function" then
        return
    end
    local x, y
    if type(container.GetLeft) == "function" and type(container.GetTop) == "function"
        and UIParent and type(UIParent.GetTop) == "function" then
        local okLeft, left = pcall(container.GetLeft, container)
        local okTop, top = pcall(container.GetTop, container)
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
    if type(x) ~= "number" or type(y) ~= "number" then
        local ok, _, relativeTo, _, px, py = pcall(container.GetPoint, container, 1)
        if ok and relativeTo == UIParent and type(px) == "number" and type(py) == "number" then
            x, y = px, py
        end
    end
    if type(x) ~= "number" or type(y) ~= "number" then
        return
    end
    local values = GetModuleValues(module)
    if values then
        values.infoBarX = x
        values.infoBarY = y
    end
end

local function UpdatePerformanceContainerWidth(container, label)
    if not container or type(container.SetWidth) ~= "function" then
        return
    end
    local width = 280
    if label and type(label.GetStringWidth) == "function" then
        local ok, measured = pcall(label.GetStringWidth, label)
        if ok and type(measured) == "number" and measured > 0 then
            width = math.max(80, math.ceil(measured) + 6)
        end
    end
    pcall(container.SetWidth, container, width)
end

local function EnsurePerformanceLabel(module)
    if performanceState.frame then
        return performanceState.frame
    end
    local UI = ns.UI
    if not UI or type(UI.CreateLabel) ~= "function" then
        return nil
    end
    local okFrame, container = pcall(CreateFrame, "Frame", "WarbandMatePerformanceBarFrame", UIParent)
    if not okFrame or not container then
        return nil
    end
    container:SetSize(280, 22)
    if type(container.SetFrameStrata) == "function" then
        pcall(container.SetFrameStrata, container, "MEDIUM")
    end
    if type(UI.EnablePanelDrag) == "function" then
        pcall(UI.EnablePanelDrag, UI, container, {
            canMove = function()
                local shiftMove = ReadPerformanceOption(performanceState.ctx, performanceState.module,
                    "shiftMove", true)
                return shiftMove == true
            end,
            modifier = "shift",
            onDragStop = function(panel)
                SavePerformancePosition(panel, performanceState.module)
                ApplyPerformancePosition(panel, performanceState.module)
            end,
        })
    end
    local ok, label = pcall(UI.CreateLabel, UI, container, {
        name = "WarbandMatePerformanceBar",
        kind = "levelingText",
        text = "",
        point = "RIGHT",
        relativePoint = "RIGHT",
        x = 0,
        y = 0,
        wrap = false,
        align = "right",
        layer = "OVERLAY",
        color = "text",
    })
    if not ok or not label then
        if type(container.Hide) == "function" then
            pcall(container.Hide, container)
        end
        return nil
    end
    if type(UI.StyleOutlinedText) == "function" then
        pcall(UI.StyleOutlinedText, UI, label, "levelingText", "OUTLINE")
    end
    if type(label.SetJustifyH) == "function" then
        pcall(label.SetJustifyH, label, "RIGHT")
    end
    if type(label.SetShadowColor) == "function" then
        pcall(label.SetShadowColor, label, 0, 0, 0, 1)
    end
    if type(label.SetShadowOffset) == "function" then
        pcall(label.SetShadowOffset, label, 1, -1)
    end
    ApplyPerformancePosition(container, module)
    performanceState.container = container
    performanceState.frame = label
    return label
end

local function ReadPerformanceDurability()
    if type(GetInventoryItemDurability) ~= "function" then
        return nil
    end
    local currentTotal, maxTotal = 0, 0
    for slot = 1, 19 do
        if slot ~= 4 then
            local ok, current, maximum = pcall(GetInventoryItemDurability, slot)
            if ok then
                current, maximum = ReadNumber(current), ReadNumber(maximum)
                if current and maximum and maximum > 0 then
                    currentTotal = currentTotal + current
                    maxTotal = maxTotal + maximum
                end
            end
        end
    end
    if maxTotal <= 0 then
        return nil
    end
    return currentTotal / maxTotal
end

local function ReadPerformanceFps()
    local fn = rawget(_G, "GetFramerate")
    if type(fn) ~= "function" then
        return nil
    end
    local ok, value = pcall(fn)
    if not ok then
        return nil
    end
    return ReadNumber(value)
end

local function ReadPerformancePing()
    local fn = rawget(_G, "GetNetStats")
    if type(fn) ~= "function" then
        return nil
    end
    local ok, _, _, home, world = pcall(fn)
    if not ok then
        return nil
    end
    local worldNumber, homeNumber = ReadNumber(world), ReadNumber(home)
    if worldNumber and worldNumber > 0 then
        return worldNumber
    end
    return homeNumber
end

local function UpdatePerformanceBar(ctx, module)
    ctx = ctx or performanceState.ctx
    module = module or performanceState.module
    if not ctx or performanceState.ctx ~= ctx then
        return
    end
    local label = EnsurePerformanceLabel(module)
    if not label then
        return
    end
    local showFps = ReadPerformanceOption(ctx, module, "showFps", true) ~= false
    local showPing = ReadPerformanceOption(ctx, module, "showPing", true) ~= false
    local showDurability = ReadPerformanceOption(ctx, module, "showDurability", true) ~= false
    local parts = {}
    local last = {}
    if showFps then
        local fps = ReadPerformanceFps()
        if fps and fps >= 0 then
            local token = fps <= 30 and "bad" or (fps <= 60 and "warn" or "good")
            local text = string.format("%s %d", ns.T("FPS", "帧率"), math.floor(fps))
            parts[#parts + 1] = ColorPerformanceText(text, token)
            last.fps = math.floor(fps)
            last.fpsKind = token
        end
    end
    if showPing then
        local ping = ReadPerformancePing()
        if ping and ping >= 0 then
            local token = ping <= 50 and "good" or (ping <= 200 and "warn" or "bad")
            local text = string.format("%s %d ms", ns.T("Ping", "延迟"), math.floor(ping))
            parts[#parts + 1] = ColorPerformanceText(text, token)
            last.ping = math.floor(ping)
            last.pingKind = token
        end
    end
    if showDurability then
        local durability = ReadPerformanceDurability()
        if durability then
            local token = durability <= 0.4 and "bad" or (durability <= 0.7 and "warn" or "good")
            local text = string.format("%s %d%%", ns.T("Durability", "耐久"),
                math.floor(durability * 100 + 0.5))
            parts[#parts + 1] = ColorPerformanceText(text, token)
            last.durability = math.floor(durability * 100 + 0.5)
            last.durabilityKind = token
        end
    end
    last.parts = #parts
    performanceState.last = last
    if module then
        module._performanceState = performanceState
    end
    if #parts == 0 then
        if type(label.SetText) == "function" then
            pcall(label.SetText, label, "")
        end
        SetShown(label, false)
        SetShown(performanceState.container, false)
        return
    end
    ApplyPerformancePosition(performanceState.container, module)
    local separator = ColorPerformanceText("  |  ", "muted")
    local message = table.concat(parts, separator)
    if type(label.SetText) == "function" then
        pcall(label.SetText, label, message)
    end
    UpdatePerformanceContainerWidth(performanceState.container, label)
    SetShown(performanceState.container, true)
    SetShown(label, true)
end

local function StartPerformanceTicker(ctx, module)
    if performanceState.ticker and type(performanceState.ticker.Cancel) == "function" then
        pcall(performanceState.ticker.Cancel, performanceState.ticker)
    end
    performanceState.ticker = nil
    if not ctx or type(ctx.NewTicker) ~= "function" then
        return
    end
    local interval = ReadNumber(ReadPerformanceOption(ctx, module, "updateInterval",
        DEFAULT_INTERVAL)) or DEFAULT_INTERVAL
    if interval < 0.5 then
        interval = 0.5
    elseif interval > 5 then
        interval = 5
    end
    performanceState.ticker = ctx:NewTicker(interval, function()
        UpdatePerformanceBar(ctx, module)
    end)
end

if WarbandMateAPI and WarbandMateAPI.DefineModule then
    WarbandMateAPI:DefineModule({
        id = "infobar",
        api = 1,
        title = ns.T("Info Bar", "信息栏"),
        description = ns.T(
            "Compact FPS, latency and equipment durability readout above the bottom-right bags and toolbar; hold Shift while dragging to reposition it.",
            "在右下角背包栏与工具栏上方显示紧凑的帧率、延迟与装备耐久信息；按住 Shift 拖动可调整位置。"),
        category = "interface",
        order = 75,
        keywords = {
            "infobar", "info bar", "performance", "fps", "framerate", "frame rate", "ping",
            "latency", "durability", "repair", "hud",
            "信息栏", "性能", "帧率", "延迟", "耐久", "右下角",
        },
        hasSettings = true,
        OnEnable = MigrateLegacyPerformance,
        features = {
            {
                id = FEATURE_ID,
                name = ns.T("FPS, Ping & Durability Bar", "帧率、延迟与耐久信息栏"),
                description = ns.T("Show a compact outlined readout above the bottom-right toolbar with FPS, latency (Ping) and equipment durability, colored by healthy/warning/bad thresholds.",
                    "在右下角工具栏上方显示紧凑描边信息：帧率（FPS）、延迟（Ping）与装备耐久，并按良好/警告/危险阈值着色。"),
                default = false,
                panel = true,
                order = 20,
                group = ns.T("Performance", "性能信息"),
                keywords = { "fps", "framerate", "frame rate", "ping", "latency", "ms", "durability", "repair", "hud",
                    "帧率", "延迟", "耐久", "微菜单", "右下角", "信息栏" },
                options = {
                    {
                        key = "showFps",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show FPS", "显示帧率（FPS）"),
                        description = ns.T("Display the current client frame rate above the bottom-right toolbar.",
                            "在右下角工具栏上方显示当前客户端帧率。"),
                        keywords = { "fps", "framerate", "frame rate", "帧率" },
                    },
                    {
                        key = "showPing",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show latency (Ping)", "显示延迟（Ping）"),
                        description = ns.T("Display the current world latency in milliseconds.",
                            "以毫秒显示当前世界延迟。"),
                        keywords = { "ping", "latency", "ms", "延迟" },
                    },
                    {
                        key = "showDurability",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show equipment durability", "显示装备耐久"),
                        description = ns.T("Display the average durability percentage of equipped equipment.",
                            "显示当前已装备装备的平均耐久百分比。"),
                        keywords = { "durability", "repair", "equipment", "耐久", "装备", "修理" },
                    },
                    {
                        key = "updateInterval",
                        type = "slider",
                        default = DEFAULT_INTERVAL,
                        min = 0.5,
                        max = 5,
                        step = 0.5,
                        name = ns.T("Update interval", "刷新间隔"),
                        description = ns.T("How often the FPS, latency and durability readout refreshes, in seconds.",
                            "帧率、延迟与耐久信息栏的刷新间隔（秒）。"),
                        keywords = { "interval", "refresh", "update", "刷新", "间隔" },
                        formatter = function(value)
                            return string.format(ns.T("%.1f s", "%.1f 秒"), tonumber(value) or DEFAULT_INTERVAL)
                        end,
                    },
                    {
                        key = "shiftMove",
                        type = "boolean",
                        default = true,
                        name = ns.T("Shift-drag to move", "按住 Shift 拖动移动"),
                        description = ns.T("Hold Shift while dragging the info bar to reposition it; uncheck to disable dragging.",
                            "按住 Shift 拖动信息栏可调整位置；取消勾选后无法拖动。"),
                        keywords = { "shift", "move", "drag", "position", "modifier", "移动", "拖动", "位置", "修饰键" },
                    },
                },
                activate = function(ctx)
                    local module = ctx.module
                    if not module and type(WarbandMateAPI) == "table"
                        and type(WarbandMateAPI.GetModule) == "function" then
                        local ok, resolved = pcall(WarbandMateAPI.GetModule, WarbandMateAPI, "infobar")
                        if ok then
                            module = resolved
                        end
                    end
                    performanceState.ctx = ctx
                    performanceState.module = module
                    if module then
                        module._performanceState = performanceState
                    end
                    local label = EnsurePerformanceLabel(module)
                    if not label then
                        if type(ctx.LogError) == "function" then
                            ctx:LogError("failed to create performance bar")
                        end
                        return
                    end
                    local function cleanup()
                        if performanceState.ctx == ctx then
                            performanceState.ctx = nil
                        end
                        if performanceState.ticker and type(performanceState.ticker.Cancel) == "function" then
                            pcall(performanceState.ticker.Cancel, performanceState.ticker)
                        end
                        performanceState.ticker = nil
                        if type(label.Hide) == "function" then
                            pcall(label.Hide, label)
                        end
                        if performanceState.container and type(performanceState.container.Hide) == "function" then
                            pcall(performanceState.container.Hide, performanceState.container)
                        end
                    end
                    if type(ctx.AddCleanup) == "function" then
                        ctx:AddCleanup(cleanup)
                    end
                    if type(ctx.RegisterEvent) == "function" then
                        ctx:RegisterEvent("PLAYER_ENTERING_WORLD", function()
                            UpdatePerformanceBar(ctx, module)
                        end)
                        ctx:RegisterEvent("PLAYER_REGEN_ENABLED", function()
                            UpdatePerformanceBar(ctx, module)
                        end)
                        ctx:RegisterEvent("UPDATE_INVENTORY_DURABILITY", function()
                            UpdatePerformanceBar(ctx, module)
                        end)
                        ctx:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function()
                            UpdatePerformanceBar(ctx, module)
                        end)
                    end
                    StartPerformanceTicker(ctx, module)
                    UpdatePerformanceBar(ctx, module)
                end,
                deactivate = function(ctx)
                    if performanceState.ctx == ctx then
                        performanceState.ctx = nil
                    end
                    if performanceState.ticker and type(performanceState.ticker.Cancel) == "function" then
                        pcall(performanceState.ticker.Cancel, performanceState.ticker)
                    end
                    performanceState.ticker = nil
                    if performanceState.frame and type(performanceState.frame.Hide) == "function" then
                        pcall(performanceState.frame.Hide, performanceState.frame)
                    end
                    if performanceState.container and type(performanceState.container.Hide) == "function" then
                        pcall(performanceState.container.Hide, performanceState.container)
                    end
                end,
                applyOption = function(ctx, key, value)
                    if performanceState.ctx ~= ctx then
                        return
                    end
                    if key == "updateInterval" then
                        StartPerformanceTicker(ctx, performanceState.module)
                    end
                    UpdatePerformanceBar(ctx, performanceState.module)
                end,
            },
        },
    })
end
