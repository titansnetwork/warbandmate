local addonName, ns = ...
local L = ns.L
local Views = ns.Views

local manifest = {
    id = "macros",
    api = 1,
    addon = addonName,
    title = L.WM_MAC_TITLE,
    description = L.WM_MAC_DESC,
    category = "character",
    order = 80,
    keywords = { "宏", "macros", "macro", "library", "editor" },
    savedVariable = "WarbandMate_MacrosDB",
    hasSettings = false,
    views = {
        {
            id = "macros.list",
            title = L.WM_MAC_VIEW_LIST,
            keywords = { "宏列表", "macro list", "macros" },
            create = Views.CreateMacroList,
            refresh = Views.RefreshMacroList,
        },
        {
            id = "macros.catalog",
            title = L.WM_MAC_VIEW_CATALOG,
            keywords = { "宏目录", "macro catalog", "built-in macros", "templates", "模板" },
            create = ns.CatalogView.Create,
            refresh = ns.CatalogView.Refresh,
        },
        {
            id = "macros.editor",
            title = L.WM_MAC_VIEW_EDITOR,
            keywords = { "编辑器", "editor", "macro editor" },
            create = Views.CreateMacroEditor,
            refresh = Views.RefreshMacroEditor,
        },
    },
}

local ok, err = WarbandMateAPI:DefineModule(manifest)
if not ok and WarbandMateAPI and WarbandMateAPI.Print then
    WarbandMateAPI:Print("WarbandMate_Macros: " .. tostring(err))
end
