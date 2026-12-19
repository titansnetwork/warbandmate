local addonName, ns = ...
local L = ns.L
local Views = ns.Views

local manifest = {
    id = "waypoint",
    api = 1,
    addon = addonName,
    title = L.WM_WP_TITLE,
    description = L.WM_WP_DESC,
    category = "gameplay",
    group = "navigation",
    order = 50,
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
        {
            id = "waypoint.nav",
            title = L.WM_WP_VIEW_NAV,
            keywords = { "当前导航", "navigation", "track" },
            create = Views.CreateNav,
            refresh = Views.RefreshNav,
        },
    },
    commands = {
        {
            id = "way",
            usage = "/wm way x y [name] | /wm way clear | /wm way export | /wm way import <data>",
            help = L.WM_WP_CMD_HELP,
            run = function(rest)
                Views.HandleWayCommand(rest)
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
                    keywords = { "pinpoint", "near", "target", "rectangle", "??", "???", "??" },
                },
                {
                    key = "pinpointDistance",
                    type = "slider",
                    default = 30,
                    min = 5,
                    max = 100,
                    step = 1,
                    name = L.WM_WP_OPT_PINPOINT_DISTANCE,
                    description = L.WM_WP_OPT_PINPOINT_DISTANCE_DESC,
                    formatter = function(value)
                        return string.format("%d", math.floor((tonumber(value) or 30) + 0.5))
                    end,
                    keywords = { "pinpoint", "distance", "radius", "range", "??", "??", "??" },
                },
                {
                    key = "pinpointStyle",
                    type = "select",
                    default = "frame",
                    name = L.WM_WP_OPT_PINPOINT_STYLE,
                    description = L.WM_WP_OPT_PINPOINT_STYLE_DESC,
                    choices = {
                        { value = "frame", label = L.WM_WP_PINPOINT_STYLE_FRAME },
                        { value = "corners", label = L.WM_WP_PINPOINT_STYLE_CORNERS },
                    },
                    keywords = { "pinpoint", "style", "frame", "corners", "??", "??", "??", "??" },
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
