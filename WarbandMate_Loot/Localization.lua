-- Localization key convention: WM_LOOT_<AREA>_<KEY>
local addonName, ns = ...

local locale = GetLocale()

local enUS = {
    WM_LOOT_CORE_ADDON_NAME = "LootMate",
    WM_LOOT_CORE_ADDON_TITLE = "LootMate · Loot",
    WM_LOOT_TITLE = "Loot",
    WM_LOOT_TAB = "Loot",
    WM_LOOT_SUMMARY = "%d recent items",
    WM_LOOT_RECENT = "Recent loot",
    WM_LOOT_EMPTY = "No loot recorded yet.",
    WM_LOOT_QUICK = "Quick loot",
    WM_LOOT_TOAST = "Custom loot toast",
    WM_LOOT_MOUNTS = "Include mounts",
    WM_LOOT_PETS = "Include pets",
    WM_LOOT_MIN_QUALITY = "Minimum quality: %s",
    WM_LOOT_QUALITY_0 = "Poor",
    WM_LOOT_QUALITY_1 = "Common",
    WM_LOOT_QUALITY_2 = "Uncommon",
    WM_LOOT_QUALITY_3 = "Rare",
    WM_LOOT_QUALITY_4 = "Epic",
    WM_LOOT_QUALITY_5 = "Legendary",
    WM_LOOT_CLEAR = "Clear history",
    WM_LOOT_COMMANDS_OPEN = "Open the loot tab",
    WM_LOOT_TOAST_FORMAT = "%s x%d",
    WM_LOOT_UNKNOWN = "Unknown item",
}

local zhCN = {
    WM_LOOT_CORE_ADDON_NAME = "LootMate",
    WM_LOOT_CORE_ADDON_TITLE = "LootMate · 战利品助手",
    WM_LOOT_TITLE = "战利品",
    WM_LOOT_TAB = "战利品",
    WM_LOOT_SUMMARY = "最近 %d 件物品",
    WM_LOOT_RECENT = "最近战利品",
    WM_LOOT_EMPTY = "还没有记录拾取。",
    WM_LOOT_QUICK = "快速拾取",
    WM_LOOT_TOAST = "自定义拾取提示",
    WM_LOOT_MOUNTS = "包含坐骑",
    WM_LOOT_PETS = "包含宠物",
    WM_LOOT_MIN_QUALITY = "最低品质：%s",
    WM_LOOT_QUALITY_0 = "粗糙",
    WM_LOOT_QUALITY_1 = "普通",
    WM_LOOT_QUALITY_2 = "优秀",
    WM_LOOT_QUALITY_3 = "精良",
    WM_LOOT_QUALITY_4 = "史诗",
    WM_LOOT_QUALITY_5 = "传说",
    WM_LOOT_CLEAR = "清空记录",
    WM_LOOT_COMMANDS_OPEN = "打开战利品标签页",
    WM_LOOT_TOAST_FORMAT = "%s x%d",
    WM_LOOT_UNKNOWN = "未知物品",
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
