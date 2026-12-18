local addonName, ns = ...

local L = ns.L

local manifest = {
    id = "archaeology",
    api = 1,
    addon = addonName,
    title = L.TITLE,
    description = L.DESCRIPTION,
    category = "profession",
    order = 12,
    savedVariable = "WarbandMate_ArchaeologyDB",
    keywords = { "考古学", "archaeology", "碎片", "fragments", "神器", "artifacts", "专业", "profession" },
    views = {
        {
            id = "archaeology.overview",
            title = L.VIEW_OVERVIEW,
            keywords = { "考古学", "archaeology", "总览", "overview", "技能", "skill", "挖掘场", "dig sites" },
            create = ns.Views.CreateOverview,
            refresh = ns.Views.RefreshOverview,
        },
        {
            id = "archaeology.progress",
            title = L.VIEW_PROGRESS,
            keywords = { "考古学", "archaeology", "进度", "progress", "种族", "races", "碎片", "fragments", "神器", "artifacts" },
            create = ns.Views.CreateProgress,
            refresh = ns.Views.RefreshProgress,
        },
    },
    hasSettings = false,
}

if type(WarbandMateAPI) == "table" and type(WarbandMateAPI.DefineModule) == "function" then
    pcall(WarbandMateAPI.DefineModule, WarbandMateAPI, manifest)
end
