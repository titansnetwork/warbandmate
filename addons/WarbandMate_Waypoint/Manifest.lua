local addonName, ns = ...
local L = ns.L
local Views = ns.Views

local function ValidateHexColor(_, value)
    if type(value) ~= "string" or not value:match("^%s*#?%x%x%x%x%x%x%s*$") then
        return false, L.WM_WP_COLOR_INVALID
    end
    return true
end

local manifest = {
    id = "waypoint",
    api = 1,
    addon = addonName,
    title = L.WM_WP_TITLE,
    description = L.WM_WP_DESC,
    category = "adventure",
    group = "travel",
    order = 80,
    keywords = { "路径点", "waypoint", "waypoints", "navigation", "map pin", "导航" },
    savedVariable = "WarbandMate_WaypointDB",
    hasSettings = true,
    views = {
        {
            id = "waypoint.list",
            title = L.WM_WP_VIEW_LIST,
            keywords = { "路径点", "waypoints", "list", "add" },
            create = Views.CreateList,
            refresh = Views.RefreshList,
        },
    },
    commands = {
        {
            id = "waypoint",
            aliases = { "way" },
            usage = "/wbm waypoint [x y [name] | map:<id> x y [name] | clear | export | import <data>]",
            help = L.WM_WP_CMD_HELP,
            run = function(rest)
                local text = tostring(rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
                if text == "" then
                    local ui = WarbandMateAPI and type(WarbandMateAPI.GetUI) == "function"
                        and WarbandMateAPI:GetUI() or nil
                    if ui and type(ui.OpenTab) == "function" then
                        pcall(ui.OpenTab, ui, "waypoint")
                        return true
                    end
                    return false
                end
                return Views.HandleWayCommand(rest)
            end,
        },
    },
    features = {
        {
            id = "waypoint.nativePin",
            name = L.WM_WP_FEATURE_PIN,
            description = L.WM_WP_FEATURE_PIN_DESC,
            default = true,
            order = 10,
            keywords = { "导航", "pin", "waypoint", "地图", "标记", "marker", "beam", "光柱" },
            options = {
                {
                    key = "showBeam",
                    type = "boolean",
                    default = true,
                    name = L.WM_WP_OPT_BEAM,
                    description = L.WM_WP_OPT_BEAM_DESC,
                    keywords = { "beam", "ray", "光柱", "光束" },
                },
                {
                    key = "showInfo",
                    type = "boolean",
                    default = true,
                    name = L.WM_WP_OPT_INFO,
                    description = L.WM_WP_OPT_INFO_DESC,
                    keywords = { "name", "distance", "hud", "info", "名称", "距离" },
                },
                {
                    key = "showPinpoint",
                    type = "boolean",
                    default = true,
                    name = L.WM_WP_OPT_PINPOINT,
                    description = L.WM_WP_OPT_PINPOINT_DESC,
                    keywords = { "pinpoint", "near", "target", "icon", "标记点", "近距离", "图标" },
                },
                {
                    key = "pinpointDistance",
                    parent = "waypoint.nativePin",
                    dependsOn = "showPinpoint",
                    hidden = true,
                    type = "slider",
                    default = 325,
                    min = 50,
                    max = 500,
                    step = 5,
                    name = L.WM_WP_OPT_PINPOINT_DISTANCE,
                    description = L.WM_WP_OPT_PINPOINT_DISTANCE_DESC,
                    formatter = function(value)
                        return string.format("%d", math.floor((tonumber(value) or 325) + 0.5))
                    end,
                    keywords = { "pinpoint", "distance", "threshold", "range", "标记点", "距离", "切换" },
                },
                {
                    key = "hideDistance",
                    parent = "waypoint.nativePin",
                    dependsOn = "showInfo",
                    hidden = true,
                    type = "slider",
                    default = 25,
                    min = 1,
                    max = 100,
                    step = 1,
                    name = L.WM_WP_OPT_HIDE_DISTANCE,
                    description = L.WM_WP_OPT_HIDE_DISTANCE_DESC,
                    formatter = function(value)
                        return string.format("%d", math.floor((tonumber(value) or 25) + 0.5))
                    end,
                    keywords = { "hide", "distance", "threshold", "native", "隐藏", "距离", "原生" },
                },
                {
                    key = "beamColor",
                    type = "input",
                    default = "#FFF1B4",
                    placeholder = "#FFF1B4",
                    name = L.WM_WP_OPT_BEAM_COLOR,
                    description = L.WM_WP_OPT_BEAM_COLOR_DESC,
                    validate = ValidateHexColor,
                    keywords = { "beam", "glow", "color", "colour", "hex", "光柱", "发光", "颜色", "配色" },
                },
                {
                    key = "hideNativeArrow",
                    type = "boolean",
                    default = true,
                    name = L.WM_WP_OPT_HIDE_NATIVE,
                    description = L.WM_WP_OPT_HIDE_NATIVE_DESC,
                    keywords = { "native", "arrow", "hide", "原生", "箭头", "隐藏" },
                },
                {
                    key = "markerScale",
                    hidden = true,
                    type = "slider",
                    default = 1.0,
                    min = 0.5,
                    max = 2.0,
                    step = 0.05,
                    name = L.WM_WP_OPT_SCALE,
                    description = L.WM_WP_OPT_SCALE_DESC,
                    formatter = function(value)
                        return string.format("%.2fx", tonumber(value) or 1)
                    end,
                    keywords = { "scale", "size", "marker", "缩放", "大小" },
                },
                {
                    key = "markerAlpha",
                    type = "slider",
                    default = 1.0,
                    min = 0.2,
                    max = 1.0,
                    step = 0.05,
                    name = L.WM_WP_OPT_ALPHA,
                    description = L.WM_WP_OPT_ALPHA_DESC,
                    formatter = function(value)
                        return string.format("%d%%", math.floor((tonumber(value) or 1) * 100 + 0.5))
                    end,
                    keywords = { "alpha", "opacity", "透明", "不透明度", "透明度" },
                },
            },
            activate = function(ctx)
                Views.ActivateNativePin(ctx)
            end,
            applyOption = function(ctx, key, value)
                Views.RefreshWorldMarker(ctx)
            end,
            deactivate = function(ctx)
                Views.DeactivateNativePin(ctx)
            end,
        },
    },
}

local ok, err = WarbandMateAPI:DefineModule(manifest)
if not ok and WarbandMateAPI and WarbandMateAPI.Print then
    WarbandMateAPI:Print("WarbandMate_Waypoint: " .. tostring(err))
end

if WarbandMateAPI and type(WarbandMateAPI.RegisterService) == "function" then
    pcall(WarbandMateAPI.RegisterService, WarbandMateAPI, "waypoint", 1, {
        SetWaypoint = function(_, mapID, x, y, title, note)
            local api = Views and Views.Waypoint
            if api and type(api.Track) == "function" then
                return api.Track(mapID, x, y, title, note)
            end
            return false, "unsupported"
        end,
        IsNativePinShown = function(_, waypoint)
            local api = Views and Views.Waypoint
            if api and type(api.IsNativePinShown) == "function" then
                return api.IsNativePinShown(waypoint) == true
            end
            return false
        end,
        ClearWaypoint = function(_, clearTracking)
            local api = Views and Views.Waypoint
            if api and type(api.Clear) == "function" then
                return api.Clear(clearTracking == true)
            end
            return false
        end,
    })
end
