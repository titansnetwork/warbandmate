-- Localization key convention: WM_GOLD_<AREA>_<KEY>
local addonName, ns = ...

local locale = GetLocale()

local enUS = {
    WM_GOLD_CORE_ADDON_NAME = "GoldMate",
    WM_GOLD_CORE_ADDON_TITLE = "GoldMate · Gold",
    WM_GOLD_COL_TIME = "Time",
    WM_GOLD_COL_CHARACTER = "Character",
    WM_GOLD_COL_DELTA = "Change",
    WM_GOLD_COL_TOTAL = "Total",
    WM_GOLD_TITLE = "Warband gold",
    WM_GOLD_TAB = "Gold",
    WM_GOLD_TOTAL = "Total gold",
    WM_GOLD_CURRENT = "Current character",
    WM_GOLD_SUMMARY = "%d characters tracked · %d entries",
    WM_GOLD_HISTORY = "Recent changes",
    WM_GOLD_EMPTY = "No gold changes recorded yet.",
    WM_GOLD_UNKNOWN = "Unknown",
    WM_GOLD_COMMANDS_OPEN = "Open the gold tab",
    WM_GOLD_COMMANDS_REFRESH = "Refresh the gold ledger",
    WM_GOLD_DELTA = "%+d",
}

local zhCN = {
    WM_GOLD_CORE_ADDON_NAME = "GoldMate",
    WM_GOLD_CORE_ADDON_TITLE = "GoldMate · 金币助手",
    WM_GOLD_COL_TIME = "时间",
    WM_GOLD_COL_CHARACTER = "角色",
    WM_GOLD_COL_DELTA = "变化",
    WM_GOLD_COL_TOTAL = "总额",
    WM_GOLD_TITLE = "战团金币",
    WM_GOLD_TAB = "金币",
    WM_GOLD_TOTAL = "总金币",
    WM_GOLD_CURRENT = "当前角色",
    WM_GOLD_SUMMARY = "已记录 %d 个角色 · %d 条变化",
    WM_GOLD_HISTORY = "最近变化",
    WM_GOLD_EMPTY = "还没有记录金币变化。",
    WM_GOLD_UNKNOWN = "未知",
    WM_GOLD_COMMANDS_OPEN = "打开金币标签页",
    WM_GOLD_COMMANDS_REFRESH = "刷新金币账本",
    WM_GOLD_DELTA = "%+d",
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
