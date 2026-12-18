local addonName, ns = ...

local L = ns.L

local manifest = {
    id = "cooking",
    api = 1,
    addon = addonName,
    title = L.TITLE,
    description = L.DESCRIPTION,
    category = "profession",
    order = 11,
    savedVariable = "WarbandMate_CookingDB",
    keywords = { "烹饪", "cooking", "配方", "recipe", "专业", "profession" },
    views = {
        {
            id = "cooking.overview",
            title = L.VIEW_OVERVIEW,
            keywords = { "烹饪", "cooking", "总览", "overview", "技能", "skill", "配方", "recipe" },
            create = ns.Views.CreateOverview,
            refresh = ns.Views.RefreshOverview,
        },
        {
            id = "cooking.recipes",
            title = L.VIEW_RECIPES,
            keywords = { "烹饪", "cooking", "配方", "recipes", "技能提升", "skill-up" },
            create = ns.Views.CreateRecipes,
            refresh = ns.Views.RefreshRecipes,
        },
    },
    hasSettings = false,
}

if type(WarbandMateAPI) == "table" and type(WarbandMateAPI.DefineModule) == "function" then
    pcall(WarbandMateAPI.DefineModule, WarbandMateAPI, manifest)
end
