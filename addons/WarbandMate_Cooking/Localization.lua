local addonName, ns = ...

local locale = "enUS"
if type(GetLocale) == "function" then
    local ok, value = pcall(GetLocale)
    if ok and type(value) == "string" then
        locale = value
    end
end

local enUS = {
    TITLE = "Cooking",
    DESCRIPTION = "Cooking skill overview and recipe list.",
    VIEW_OVERVIEW = "Overview",
    VIEW_RECIPES = "Recipes",
    SKILL_NAME = "Cooking",

    SECTION_SKILL = "Cooking skill",
    SECTION_RECIPES = "Recipe summary",
    LABEL_SKILL = "Current skill",
    LABEL_SKILL_BONUS = "Skill bonus",
    LABEL_STATUS = "Status",
    LABEL_TOTAL = "Recipes found",
    LABEL_LEARNED = "Learned recipes",
    LABEL_SKILLUP = "Can skill up",
    LABEL_SAMPLE = "Sample recipes",

    VALUE_NONE = "None",
    VALUE_UNKNOWN = "Unknown",
    VALUE_NOT_LEARNED = "Not learned or unavailable",
    VALUE_NOT_AVAILABLE = "No data",

    SKILL_FORMAT = "%d / %d",
    BONUS_FORMAT = "+%d",
    LIST_SEPARATOR = ", ",
    RECIPES_UNAVAILABLE = "Open the Cooking profession window to load recipes, then click Refresh.",

    SEARCH_PLACEHOLDER = "Search recipes…",
    BUTTON_REFRESH = "Refresh",
    COUNT_FORMAT = "Showing %d of %d recipes",
    COLUMN_RECIPE = "Recipe",
    COLUMN_SKILLUP = "Skill-up",
    EMPTY_NO_DATA = "No recipe data. Open the Cooking profession window, then click Refresh.",
    EMPTY_NO_MATCH = "No recipes match the search.",
    SKILLUP_YES = "Can skill up",
    LEARNED = "Learned",
    UNLEARNED = "Not learned",
}

local zhCN = {
    TITLE = "烹饪",
    DESCRIPTION = "烹饪技能概览与配方列表。",
    VIEW_OVERVIEW = "总览",
    VIEW_RECIPES = "配方",
    SKILL_NAME = "烹饪",

    SECTION_SKILL = "烹饪技能",
    SECTION_RECIPES = "配方概况",
    LABEL_SKILL = "当前技能",
    LABEL_SKILL_BONUS = "技能加成",
    LABEL_STATUS = "状态",
    LABEL_TOTAL = "已找到配方",
    LABEL_LEARNED = "已学配方",
    LABEL_SKILLUP = "可提升技能",
    LABEL_SAMPLE = "配方示例",

    VALUE_NONE = "无",
    VALUE_UNKNOWN = "未知",
    VALUE_NOT_LEARNED = "未学习或暂无数据",
    VALUE_NOT_AVAILABLE = "暂无数据",

    SKILL_FORMAT = "%d / %d",
    BONUS_FORMAT = "+%d",
    LIST_SEPARATOR = "、",
    RECIPES_UNAVAILABLE = "请打开烹饪专业窗口以载入配方，然后点击刷新。",

    SEARCH_PLACEHOLDER = "搜索配方…",
    BUTTON_REFRESH = "刷新",
    COUNT_FORMAT = "显示 %d / %d 个配方",
    COLUMN_RECIPE = "配方",
    COLUMN_SKILLUP = "技能提升",
    EMPTY_NO_DATA = "没有配方数据。请打开烹饪专业窗口后点击刷新。",
    EMPTY_NO_MATCH = "没有符合搜索条件的配方。",
    SKILLUP_YES = "可提升技能",
    LEARNED = "已学会",
    UNLEARNED = "未学会",
}

ns.L = (locale == "zhCN" or locale == "zhTW") and zhCN or enUS
setmetatable(ns.L, {
    __index = function(_, key)
        return enUS[key] or key
    end,
})
