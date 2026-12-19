local addonName, ns = ...
local L = ns.L
local Views = ns.Views

local manifest = {
    id = "teleport",
    api = 1,
    addon = addonName,
    title = L.WM_TP_TITLE,
    description = L.WM_TP_DESC,
    category = "gameplay",
    group = "navigation",
    order = 40,
    keywords = { "传送", "teleport", "portal", "hearthstone", "炉石", "可用", "收藏", "favorites" },
    savedVariable = "WarbandMate_TeleportDB",
    hasSettings = false,
    views = {
        {
            id = "teleport.list",
            title = L.WM_TP_VIEW_LIST,
            keywords = { "传送", "teleports", "teleport list", "可用", "收藏", "favorites" },
            create = Views.CreateList,
            refresh = Views.RefreshList,
        },
    },
}

local ok, err = WarbandMateAPI:DefineModule(manifest)
if not ok and WarbandMateAPI and WarbandMateAPI.Print then
    WarbandMateAPI:Print("WarbandMate_Teleport: " .. tostring(err))
end
