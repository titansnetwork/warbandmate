-- Localization key convention: WM_TP_<AREA>_<KEY>
local addonName, ns = ...

local locale = GetLocale()

local enUS = {
    WM_TP_CORE_ADDON_NAME = "TeleportMate",
    WM_TP_CORE_ADDON_TITLE = "TeleportMate · Teleports",
    WM_TP_TITLE = "Teleports",
    WM_TP_TAB = "Teleports",
    WM_TP_SUMMARY = "%d teleports available",
    WM_TP_SCAN = "Rescan",
    WM_TP_EMPTY = "No teleport spells, toys or items found.",
    WM_TP_SPELL = "Spell",
    WM_TP_ITEM = "Item",
    WM_TP_TOY = "Toy",
    WM_TP_CLICK = "Click to use",
    WM_TP_COMMANDS_OPEN = "Open the teleport tab",
    WM_TP_COMMANDS_SCAN = "Rescan teleport spells, toys and items",
    WM_TP_COMBAT = "Cannot teleport in combat.",
    WM_TP_FAILED = "Could not use that teleport.",
}

local zhCN = {
    WM_TP_CORE_ADDON_NAME = "TeleportMate",
    WM_TP_CORE_ADDON_TITLE = "TeleportMate · 传送助手",
    WM_TP_TITLE = "传送",
    WM_TP_TAB = "传送",
    WM_TP_SUMMARY = "可用传送 %d 个",
    WM_TP_SCAN = "重新扫描",
    WM_TP_EMPTY = "没有找到传送法术、玩具或物品。",
    WM_TP_SPELL = "法术",
    WM_TP_ITEM = "物品",
    WM_TP_TOY = "玩具",
    WM_TP_CLICK = "点击使用",
    WM_TP_COMMANDS_OPEN = "打开传送标签页",
    WM_TP_COMMANDS_SCAN = "重新扫描传送法术、玩具与物品",
    WM_TP_COMBAT = "战斗中不能传送。",
    WM_TP_FAILED = "无法使用该传送。",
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
