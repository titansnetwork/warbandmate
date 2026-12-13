-- Localization key convention: WM_COOK_<AREA>_<KEY>
local addonName, ns = ...

local locale = GetLocale()

local enUS = {
    WM_COOK_CORE_ADDON_NAME = "CookingMate",
    WM_COOK_CORE_ADDON_TITLE = "CookingMate · Cooking",

    WM_COOK_TITLE = "Cooking",
    WM_COOK_TAB = "Cooking",
    WM_COOK_SUMMARY = "%s %d/%d · %d recipes",
    WM_COOK_SEARCH = "Search recipe",
    WM_COOK_SCAN = "Scan now",
    WM_COOK_SCANNED = "Cooking scanned: %d recipes.",
    WM_COOK_NO_DATA = "No cooking data yet. Open the Cooking profession, then scan.",
    WM_COOK_OPEN_PROFESSION = "Open the Cooking profession first.",
    WM_COOK_EMPTY = "No recipes match the current filter.",
    WM_COOK_ALL = "All",
    WM_COOK_LEARNED = "Learned",
    WM_COOK_UNLEARNED = "Unlearned",
    WM_COOK_CRAFTABLE = "Craftable",
    WM_COOK_MISSING = "Missing",
    WM_COOK_REAGENTS = "Reagents",
    WM_COOK_SKILL = "Skill",
    WM_COOK_LAST_SCAN = "Last scan: %s",
    WM_COOK_COMMANDS_OPEN = "Open the cooking tab",
    WM_COOK_COMMANDS_SCAN = "Rescan cooking recipes",
    WM_COOK_UNKNOWN = "Unknown recipe",
    WM_COOK_HAVE = "%s: %d/%d",
    WM_COOK_HAVE_SHORT = "%d/%d",
}

local zhCN = {
    WM_COOK_CORE_ADDON_NAME = "CookingMate",
    WM_COOK_CORE_ADDON_TITLE = "CookingMate · 烹饪助手",

    WM_COOK_TITLE = "烹饪",
    WM_COOK_TAB = "烹饪",
    WM_COOK_SUMMARY = "%s %d/%d · %d 个配方",
    WM_COOK_SEARCH = "搜索配方",
    WM_COOK_SCAN = "立即扫描",
    WM_COOK_SCANNED = "烹饪已扫描：%d 个配方。",
    WM_COOK_NO_DATA = "还没有烹饪数据。打开烹饪专业后点击扫描。",
    WM_COOK_OPEN_PROFESSION = "请先打开烹饪专业。",
    WM_COOK_EMPTY = "没有符合筛选条件的配方。",
    WM_COOK_ALL = "全部",
    WM_COOK_LEARNED = "已学",
    WM_COOK_UNLEARNED = "未学",
    WM_COOK_CRAFTABLE = "可制作",
    WM_COOK_MISSING = "缺少",
    WM_COOK_REAGENTS = "材料",
    WM_COOK_SKILL = "技能",
    WM_COOK_LAST_SCAN = "上次扫描：%s",
    WM_COOK_COMMANDS_OPEN = "打开烹饪标签页",
    WM_COOK_COMMANDS_SCAN = "重新扫描烹饪配方",
    WM_COOK_UNKNOWN = "未知配方",
    WM_COOK_HAVE = "%s：%d/%d",
    WM_COOK_HAVE_SHORT = "%d/%d",
}

ns.L = zhCN
if locale ~= "zhCN" and locale ~= "zhTW" then
    ns.L = enUS
end

setmetatable(ns.L, {
    __index = function(_, key)
        return enUS[key] or key
    end,
})
