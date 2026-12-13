-- Localization key convention: WM_TIP_<AREA>_<KEY>
local addonName, ns = ...

local locale = GetLocale()

local enUS = {
    WM_TIP_CORE_ADDON_NAME = "TipMate",
    WM_TIP_CORE_ADDON_TITLE = "TipMate · Tooltips",
    WM_TIP_FEATURE_INVENTORY = "Inventory on item tooltips",
    WM_TIP_FEATURE_INVENTORY_DESC = "Show the account-wide item count from InventoryMate on item tooltips.",
    WM_TIP_FEATURE_ITEM_ID = "Item ID on tooltips",
    WM_TIP_FEATURE_ITEM_ID_DESC = "Append the numeric item ID to item tooltips.",
    WM_TIP_INVENTORY = "Warband: %d",
    WM_TIP_INVENTORY_CHARS = "%d characters",
    WM_TIP_ITEM_ID = "Item ID: %d",
    WM_TIP_COMMANDS_OPEN = "Open the tooltip settings",
}

local zhCN = {
    WM_TIP_CORE_ADDON_NAME = "TipMate",
    WM_TIP_CORE_ADDON_TITLE = "TipMate · 提示助手",
    WM_TIP_FEATURE_INVENTORY = "物品提示显示库存",
    WM_TIP_FEATURE_INVENTORY_DESC = "在物品 Tooltip 中显示 InventoryMate 统计的账号总数。",
    WM_TIP_FEATURE_ITEM_ID = "物品提示显示 ID",
    WM_TIP_FEATURE_ITEM_ID_DESC = "在物品 Tooltip 末尾追加数字物品 ID。",
    WM_TIP_INVENTORY = "战团：%d",
    WM_TIP_INVENTORY_CHARS = "%d 个角色",
    WM_TIP_ITEM_ID = "物品 ID：%d",
    WM_TIP_COMMANDS_OPEN = "打开提示设置",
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
