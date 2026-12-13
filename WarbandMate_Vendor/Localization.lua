-- Localization key convention: WM_VENDOR_<AREA>_<KEY>
local addonName, ns = ...

local locale = GetLocale()

local enUS = {
    WM_VENDOR_CORE_ADDON_NAME = "VendorMate",
    WM_VENDOR_CORE_ADDON_TITLE = "VendorMate · Vendor",
    WM_VENDOR_TITLE = "Vendor",
    WM_VENDOR_ON = "on",
    WM_VENDOR_OFF = "off",
    WM_VENDOR_AUTO_STATUS = "Auto repair: %s    Auto sell junk: %s",
    WM_VENDOR_AUTO_HINT = "Repair and junk selling run automatically when a merchant opens. Configure them in the WarbandMate settings page.",
    WM_VENDOR_LAST_NONE = "No automatic service yet this session.",
    WM_VENDOR_LAST_IDLE = "Last automatic check: no repairs needed and no junk to sell.",
    WM_VENDOR_LAST_SERVICE = "Last automatic service: repaired %s    sold %d items",
    WM_VENDOR_OPEN_SETTINGS = "Open automatic settings",
    WM_VENDOR_COL_ITEM = "Item",
    WM_VENDOR_COL_COUNT = "Count",
    WM_VENDOR_AUTO_REPAIR = "Auto repair",
    WM_VENDOR_AUTO_REPAIR_DESC = "Repair all equipment when a merchant window opens.",
    WM_VENDOR_USE_GUILD = "Use guild funds",
    WM_VENDOR_USE_GUILD_DESC = "Prefer guild bank funds for automatic repairs when available.",
    WM_VENDOR_AUTO_SELL = "Auto sell junk",
    WM_VENDOR_AUTO_SELL_DESC = "Sell gray quality items automatically when a merchant window opens.",
    WM_VENDOR_VERBOSE = "Chat summary",
    WM_VENDOR_VERBOSE_DESC = "Print a short summary after automatic repairs and sales.",
    WM_VENDOR_AUTO_REPAIRED = "Auto repair: %s",
    WM_VENDOR_AUTO_SOLD = "Auto sold junk: %d items",
    WM_VENDOR_TAB = "Vendor",
    WM_VENDOR_SUMMARY = "%s · repair %s · %d junk items",
    WM_VENDOR_NO_MERCHANT = "No merchant open",
    WM_VENDOR_MERCHANT = "Merchant open",
    WM_VENDOR_REPAIR = "Repair all",
    WM_VENDOR_REPAIR_COST = "Repair cost: %s",
    WM_VENDOR_CANNOT_REPAIR = "This merchant cannot repair.",
    WM_VENDOR_SELL_JUNK = "Sell junk",
    WM_VENDOR_SELL_CONFIRM = "Sell %d gray items to the merchant?",
    WM_VENDOR_SOLD = "Sold %d junk items.",
    WM_VENDOR_REPAIRED = "Repaired all items.",
    WM_VENDOR_JUNK_TITLE = "Gray items",
    WM_VENDOR_JUNK_EMPTY = "No gray items in your bags.",
    WM_VENDOR_COMMANDS_OPEN = "Open the vendor tab",
    WM_VENDOR_COMMANDS_REPAIR = "Repair all items at the merchant",
    WM_VENDOR_COMMANDS_SELL = "Sell gray items at the merchant",
    WM_VENDOR_UNKNOWN = "Unknown item",
    WM_VENDOR_COMBAT = "Cannot do that in combat.",
}

local zhCN = {
    WM_VENDOR_CORE_ADDON_NAME = "VendorMate",
    WM_VENDOR_CORE_ADDON_TITLE = "VendorMate · 商人助手",
    WM_VENDOR_TITLE = "商人",
    WM_VENDOR_ON = "开",
    WM_VENDOR_OFF = "关",
    WM_VENDOR_AUTO_STATUS = "自动修理：%s    自动出售垃圾：%s",
    WM_VENDOR_AUTO_HINT = "商人打开时会自动修理并出售垃圾；可在 WarbandMate 设置页调整。",
    WM_VENDOR_LAST_NONE = "本次登录尚未执行自动服务。",
    WM_VENDOR_LAST_IDLE = "上次自动检查：无需修理，也没有垃圾可卖。",
    WM_VENDOR_LAST_SERVICE = "上次自动服务：修理 %s    出售 %d 件",
    WM_VENDOR_OPEN_SETTINGS = "打开自动设置",
    WM_VENDOR_COL_ITEM = "物品",
    WM_VENDOR_COL_COUNT = "数量",
    WM_VENDOR_AUTO_REPAIR = "自动修理",
    WM_VENDOR_AUTO_REPAIR_DESC = "打开商人窗口时自动修理全部装备。",
    WM_VENDOR_USE_GUILD = "使用公会资金",
    WM_VENDOR_USE_GUILD_DESC = "可用时优先使用公会银行资金自动修理。",
    WM_VENDOR_AUTO_SELL = "自动出售垃圾",
    WM_VENDOR_AUTO_SELL_DESC = "打开商人窗口时自动出售灰色品质物品。",
    WM_VENDOR_VERBOSE = "聊天摘要",
    WM_VENDOR_VERBOSE_DESC = "自动修理/出售后在聊天框输出简短摘要。",
    WM_VENDOR_AUTO_REPAIRED = "自动修理：%s",
    WM_VENDOR_AUTO_SOLD = "自动出售垃圾：%d 件",
    WM_VENDOR_TAB = "商人",
    WM_VENDOR_SUMMARY = "%s · 修理 %s · %d 件灰色物品",
    WM_VENDOR_NO_MERCHANT = "没有打开商人",
    WM_VENDOR_MERCHANT = "商人已打开",
    WM_VENDOR_REPAIR = "全部修理",
    WM_VENDOR_REPAIR_COST = "修理费用：%s",
    WM_VENDOR_CANNOT_REPAIR = "该商人不能修理。",
    WM_VENDOR_SELL_JUNK = "出售垃圾",
    WM_VENDOR_SELL_CONFIRM = "向商人出售 %d 件灰色物品？",
    WM_VENDOR_SOLD = "已出售 %d 件垃圾。",
    WM_VENDOR_REPAIRED = "已修理全部装备。",
    WM_VENDOR_JUNK_TITLE = "灰色物品",
    WM_VENDOR_JUNK_EMPTY = "背包里没有灰色物品。",
    WM_VENDOR_COMMANDS_OPEN = "打开商人标签页",
    WM_VENDOR_COMMANDS_REPAIR = "在商人处修理全部装备",
    WM_VENDOR_COMMANDS_SELL = "在商人处出售灰色物品",
    WM_VENDOR_UNKNOWN = "未知物品",
    WM_VENDOR_COMBAT = "战斗中不能执行该操作。",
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
