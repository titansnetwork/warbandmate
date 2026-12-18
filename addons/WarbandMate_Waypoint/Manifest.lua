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
    features = {
        {
            id = "waypoint.nativePin",
            name = L.WM_WP_FEATURE_PIN,
            description = L.WM_WP_FEATURE_PIN_DESC,
            default = true,
            order = 10,
            keywords = { "导航", "pin", "waypoint", "地图" },
            activate = function(ctx)
                Views.ActivateNativePin(ctx)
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
