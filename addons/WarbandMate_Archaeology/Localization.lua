local addonName, ns = ...

local locale = "enUS"
if type(GetLocale) == "function" then
    local ok, value = pcall(GetLocale)
    if ok and type(value) == "string" then
        locale = value
    end
end

local enUS = {
    TITLE = "Archaeology",
    DESCRIPTION = "Archaeology skill, race fragments and artifacts.",
    VIEW_OVERVIEW = "Overview",
    VIEW_PROGRESS = "Progress",
    SKILL_NAME = "Archaeology",

    SECTION_SKILL = "Archaeology skill",
    SECTION_RACES = "Races & artifacts",
    LABEL_SKILL = "Current skill",
    LABEL_SKILL_BONUS = "Skill bonus",
    LABEL_DIG_SITES = "Dig sites here",
    LABEL_RACES = "Races with fragments",
    LABEL_ARTIFACTS = "Artifacts recorded",

    VALUE_NONE = "None",
    VALUE_UNKNOWN = "Unknown",
    VALUE_NOT_LEARNED = "Not learned or unavailable",
    VALUE_NOT_AVAILABLE = "No data",

    SKILL_FORMAT = "%d / %d",
    BONUS_FORMAT = "+%d",
    RACES_FORMAT = "%d / %d",
    OVERVIEW_UNAVAILABLE = "No archaeology data. Learn Archaeology and open the profession window.",

    BUTTON_REFRESH = "Refresh",
    PROGRESS_SUMMARY_FORMAT = "%d races",
    COLUMN_RACE = "Race",
    COLUMN_FRAGMENTS = "Fragments",
    COLUMN_ARTIFACTS = "Artifacts",
    FRAGMENTS_FORMAT = "%d / %d (max %d)",
    EMPTY_PROGRESS = "No archaeology race data yet. Learn Archaeology or open the Archaeology profession window first.",
}

local zhCN = {
    TITLE = "考古学",
    DESCRIPTION = "考古学技能、种族碎片与神器进度。",
    VIEW_OVERVIEW = "总览",
    VIEW_PROGRESS = "进度",
    SKILL_NAME = "考古学",

    SECTION_SKILL = "考古学技能",
    SECTION_RACES = "种族与神器",
    LABEL_SKILL = "当前技能",
    LABEL_SKILL_BONUS = "技能加成",
    LABEL_DIG_SITES = "当前区域挖掘场",
    LABEL_RACES = "已收集碎片的种族",
    LABEL_ARTIFACTS = "已记录神器",

    VALUE_NONE = "无",
    VALUE_UNKNOWN = "未知",
    VALUE_NOT_LEARNED = "未学习或暂无数据",
    VALUE_NOT_AVAILABLE = "暂无数据",

    SKILL_FORMAT = "%d / %d",
    BONUS_FORMAT = "+%d",
    RACES_FORMAT = "%d / %d",
    OVERVIEW_UNAVAILABLE = "暂无考古学数据。请学习考古学并打开专业窗口。",

    BUTTON_REFRESH = "刷新",
    PROGRESS_SUMMARY_FORMAT = "%d 个种族",
    COLUMN_RACE = "种族",
    COLUMN_FRAGMENTS = "碎片",
    COLUMN_ARTIFACTS = "神器",
    FRAGMENTS_FORMAT = "%d / %d（上限 %d）",
    EMPTY_PROGRESS = "暂无考古学种族数据。请先学习考古学或打开考古学专业窗口。",
}

ns.L = (locale == "zhCN" or locale == "zhTW") and zhCN or enUS
setmetatable(ns.L, {
    __index = function(_, key)
        return enUS[key] or key
    end,
})
