-- Localization key convention: WM_INV_<AREA>_<KEY>
local addonName, ns = ...

local locale = GetLocale()

local enUS = {
    WM_INV_CORE_ADDON_NAME = "InventoryMate",
    WM_INV_CORE_ADDON_TITLE = "InventoryMate · Inventory",

    WM_INV_COL_ITEM = "Item",
    WM_INV_COL_TOTAL = "Count",
    WM_INV_COL_BREAKDOWN = "Breakdown",
    WM_INV_TITLE = "Account inventory",
    WM_INV_TAB = "Inventory",
    WM_INV_SUMMARY = "%d characters · %d items",
    WM_INV_SEARCH = "Search item",
    WM_INV_SCAN = "Scan now",
    WM_INV_SCANNING = "Scanning...",
    WM_INV_SCANNED = "Inventory scanned: %d items.",
    WM_INV_NO_DATA = "No inventory data yet. Log in and scan, or open the tab again.",
    WM_INV_EMPTY = "Nothing found.",
    WM_INV_TOTAL = "Total",
    WM_INV_BAGS = "Bags",
    WM_INV_BANK = "Bank",
    WM_INV_WARBAND = "Warband",
    WM_INV_REAGENT = "Reagents",
    WM_INV_UNKNOWN = "Unknown item",
    WM_INV_LAST_SCAN = "Last scan: %s",
    WM_INV_COMMANDS_OPEN = "Open the inventory tab",
    WM_INV_COMMANDS_SCAN = "Rescan the current character",
    WM_INV_CHAR_FORMAT = "%s: %d",
    WM_INV_TOOLTIP_HINT = "Click to copy the item name",
}

local zhCN = {
    WM_INV_CORE_ADDON_NAME = "InventoryMate",
    WM_INV_CORE_ADDON_TITLE = "InventoryMate · 库存助手",

    WM_INV_COL_ITEM = "物品",
    WM_INV_COL_TOTAL = "数量",
    WM_INV_COL_BREAKDOWN = "分布",
    WM_INV_TITLE = "账号库存",
    WM_INV_TAB = "库存",
    WM_INV_SUMMARY = "%d 个角色 · %d 种物品",
    WM_INV_SEARCH = "搜索物品",
    WM_INV_SCAN = "立即扫描",
    WM_INV_SCANNING = "正在扫描...",
    WM_INV_SCANNED = "库存已扫描：%d 种物品。",
    WM_INV_NO_DATA = "还没有库存数据。登录后扫描，或重新打开库存页。",
    WM_INV_EMPTY = "没有找到物品。",
    WM_INV_TOTAL = "合计",
    WM_INV_BAGS = "背包",
    WM_INV_BANK = "银行",
    WM_INV_WARBAND = "战团银行",
    WM_INV_REAGENT = "材料袋",
    WM_INV_UNKNOWN = "未知物品",
    WM_INV_LAST_SCAN = "上次扫描：%s",
    WM_INV_COMMANDS_OPEN = "打开库存标签页",
    WM_INV_COMMANDS_SCAN = "重新扫描当前角色",
    WM_INV_CHAR_FORMAT = "%s：%d",
    WM_INV_TOOLTIP_HINT = "点击复制物品名称",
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
