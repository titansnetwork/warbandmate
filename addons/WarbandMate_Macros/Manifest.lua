local addonName, ns = ...
local L = ns.L
local Views = ns.Views

local manifest = {
    id = "macros",
    api = 1,
    addon = addonName,
    title = L.WM_MAC_TITLE,
    description = L.WM_MAC_DESC,
    category = "macros",
    order = 90,
    keywords = { "宏", "macros", "macro", "library", "editor", "import", "quick commands", "快速命令" },
    savedVariable = "WarbandMate_MacrosDB",
    hasSettings = false,
    views = {
        {
            id = "macros.general",
            title = L.WM_MAC_VIEW_LIST,
            keywords = { "宏", "通用宏", "macros", "general macros", "editor", "quick commands", "快速命令" },
            create = Views.CreateGeneral,
            refresh = Views.RefreshGeneral,
        },
        {
            id = "macros.common",
            title = L.WM_MAC_VIEW_CATALOG,
            keywords = { "宏", "常用宏", "导入", "macros", "common macros", "import", "templates", "quick commands", "快速命令" },
            create = Views.CreateCommon,
            refresh = Views.RefreshCommon,
        },
    },
}

local ok, err = WarbandMateAPI:DefineModule(manifest)
if not ok and WarbandMateAPI and WarbandMateAPI.Print then
    WarbandMateAPI:Print("WarbandMate_Macros: " .. tostring(err))
end
