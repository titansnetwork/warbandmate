local addonName, ns = ...

local DEFAULTS = {
    debug = false,
    showOnLogin = false,
    showMinimapButton = true,
    minimapAngle = 45,
    windowAlpha = 0.94,
    windowScale = 1,
}

local function GetSettingsTable(create)
    local db = ns.db
    if type(db) ~= "table" then
        return nil
    end
    if type(db.settings) ~= "table" then
        if not create then
            return nil
        end
        db.settings = {}
    end
    return db.settings
end

local function GetValue(key)
    local settings = GetSettingsTable(false)
    if not settings then
        return DEFAULTS[key]
    end
    local value = settings[key]
    if value == nil then
        return DEFAULTS[key]
    end
    return value
end

local function RequestUIRefresh()
    if ns.UI and ns.UI.RequestRefresh then
        ns.UI:RequestRefresh()
    end
end

local function ApplyWindowStyle()
    if ns.SuiteSetup and type(ns.SuiteSetup.ApplyWindowStyle) == "function" then
        local ok, err = pcall(ns.SuiteSetup.ApplyWindowStyle, ns.SuiteSetup)
        if not ok then
            ns:Debug("SuiteSettings:ApplyWindowStyle failed: " .. tostring(err))
        end
    end
end

local function Clamp(value, minValue, maxValue, fallback)
    local number = tonumber(value)
    if not number or number ~= number then
        return fallback
    end
    if number < minValue then
        return minValue
    end
    if number > maxValue then
        return maxValue
    end
    return number
end

local function SetBoolean(key, value)
    local settings = GetSettingsTable(true)
    value = value and true or false
    if settings then
        settings[key] = value
        if key == "debug" then
            settings.debug = value
        end
    end
    if key == "showMinimapButton" and ns.SuiteSetup and type(ns.SuiteSetup.RefreshVisibility) == "function" then
        pcall(ns.SuiteSetup.RefreshVisibility, ns.SuiteSetup)
    end
    if key == "minimapAngle" and ns.SuiteSetup and type(ns.SuiteSetup.UpdateMinimapButtonPosition) == "function" then
        pcall(ns.SuiteSetup.UpdateMinimapButtonPosition, ns.SuiteSetup)
    end
    RequestUIRefresh()
end

local function SetNumber(key, value, minValue, maxValue, fallback)
    local settings = GetSettingsTable(true)
    local number = Clamp(value, minValue, maxValue, fallback)
    if settings then
        settings[key] = number
    end
    ApplyWindowStyle()
    RequestUIRefresh()
end

local manifest = {
    id = "suitesettings",
    api = 1,
    title = ns.T("Suite Settings", "WarbandMate 设置"),
    description = ns.T("Window appearance, login behavior, minimap button and debugging.",
        "窗口外观、登录行为、小地图按钮与调试选项。"),
    category = "settings",
    order = 20,
    keywords = { "设置", "settings", "window", "窗口", "透明度", "alpha", "缩放", "scale", "调试", "debug" },
    controls = {
        {
            type = "header",
            name = ns.T("Window", "窗口"),
        },
        {
            type = "slider",
            key = "suitesettings.windowAlpha",
            name = ns.T("Window Opacity", "窗口透明度"),
            description = ns.T("Overall opacity of the main WarbandMate window.",
                "主窗口的整体不透明度。"),
            min = 0.35,
            max = 1,
            step = 0.05,
            default = DEFAULTS.windowAlpha,
            formatter = function(value)
                return string.format("%.0f%%", (tonumber(value) or 0) * 100)
            end,
            get = function()
                return tonumber(GetValue("windowAlpha")) or DEFAULTS.windowAlpha
            end,
            set = function(_, value)
                SetNumber("windowAlpha", value, 0.35, 1, DEFAULTS.windowAlpha)
            end,
        },
        {
            type = "slider",
            key = "suitesettings.windowScale",
            name = ns.T("Window Scale", "窗口缩放"),
            description = ns.T("Scale factor applied to the main WarbandMate window.",
                "主窗口的缩放比例。"),
            min = 0.8,
            max = 1.3,
            step = 0.05,
            default = DEFAULTS.windowScale,
            formatter = function(value)
                return string.format("%.2f", tonumber(value) or 1)
            end,
            get = function()
                return tonumber(GetValue("windowScale")) or DEFAULTS.windowScale
            end,
            set = function(_, value)
                SetNumber("windowScale", value, 0.8, 1.3, DEFAULTS.windowScale)
            end,
        },
        {
            type = "header",
            name = ns.T("General", "通用"),
        },
        {
            type = "boolean",
            key = "suitesettings.showOnLogin",
            name = ns.T("Show Window on Login", "登录时显示窗口"),
            description = ns.T("Open the main window automatically after logging in.",
                "登录游戏后自动打开主窗口。"),
            default = DEFAULTS.showOnLogin,
            get = function()
                return GetValue("showOnLogin") and true or false
            end,
            set = function(_, value)
                SetBoolean("showOnLogin", value)
            end,
        },
        {
            type = "header",
            name = ns.T("Minimap Button", "小地图按钮"),
        },
        {
            type = "boolean",
            key = "suitesettings.showMinimapButton",
            name = ns.T("Show Minimap Button", "显示小地图按钮"),
            description = ns.T("Show the round WarbandMate button on the minimap. Drag it to move it around the rim.",
                "在小地图边缘显示圆形 WarbandMate 按钮，可直接拖动调整位置。"),
            default = DEFAULTS.showMinimapButton,
            get = function()
                return GetValue("showMinimapButton") and true or false
            end,
            set = function(_, value)
                SetBoolean("showMinimapButton", value)
            end,
        },
        {
            type = "slider",
            key = "suitesettings.minimapAngle",
            parent = "suitesettings.showMinimapButton",
            name = ns.T("Minimap Button Angle", "小地图按钮角度"),
            description = ns.T("Angle of the minimap button around the minimap rim (0-360 degrees). Dragging the button updates this value.",
                "小地图按钮围绕小地图边缘的角度（0-360 度），直接拖动按钮也会同步更新。"),
            min = 0,
            max = 360,
            step = 5,
            default = DEFAULTS.minimapAngle,
            formatter = function(value)
                return string.format("%.0f°", tonumber(value) or 0)
            end,
            get = function()
                return tonumber(GetValue("minimapAngle")) or DEFAULTS.minimapAngle
            end,
            set = function(_, value)
                SetNumber("minimapAngle", value, 0, 360, DEFAULTS.minimapAngle)
            end,
        },
        {
            type = "button",
            key = "suitesettings.resetMinimapPosition",
            name = ns.T("Reset Minimap Button Position", "重置小地图按钮位置"),
            label = ns.T("Reset", "重置"),
            description = ns.T("Move the minimap button back to the default upper-right position.",
                "将小地图按钮恢复到默认的右上方位置。"),
            onClick = function()
                if ns.SuiteSetup and type(ns.SuiteSetup.ResetMinimapButtonPosition) == "function" then
                    pcall(ns.SuiteSetup.ResetMinimapButtonPosition, ns.SuiteSetup)
                end
                RequestUIRefresh()
            end,
        },
        {
            type = "header",
            name = ns.T("Debug", "调试"),
        },
        {
            type = "boolean",
            key = "suitesettings.debug",
            name = ns.T("Debug Messages", "调试输出"),
            description = ns.T("Print additional diagnostic messages to the chat frame.",
                "在聊天框中输出额外的诊断信息。"),
            default = DEFAULTS.debug,
            get = function()
                return GetValue("debug") and true or false
            end,
            set = function(_, value)
                SetBoolean("debug", value)
            end,
        },
    },
    OnSettingsChanged = function(module)
        ApplyWindowStyle()
        RequestUIRefresh()
    end,
}

WarbandMateAPI:DefineModule(manifest)
