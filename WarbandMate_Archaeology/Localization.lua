-- Localization key convention: WM_ARCH_<AREA>_<KEY>
local addonName, ns = ...

local locale = GetLocale()

local enUS = {
    WM_ARCH_CORE_ADDON_NAME = "ArchaeologyMate",
    WM_ARCH_CORE_ADDON_TITLE = "ArchaeologyMate · Archaeology",

    WM_ARCH_TITLE = "Archaeology",
    WM_ARCH_TAB = "Archaeology",
    WM_ARCH_SUMMARY = "%s · %d dig sites · %d races",
    WM_ARCH_SCAN = "Scan now",
    WM_ARCH_SCANNED = "Archaeology scanned: %d dig sites.",
    WM_ARCH_NO_DATA = "No archaeology data. Open the Archaeology profession or move to a dig-site zone.",
    WM_ARCH_UNAVAILABLE = "Archaeology is not available on this character.",
    WM_ARCH_SITES = "Dig sites",
    WM_ARCH_RACES = "Races",
    WM_ARCH_FRAGMENTS = "%d/%d fragments",
    WM_ARCH_LAST_SCAN = "Last scan: %s",
    WM_ARCH_COMMANDS_OPEN = "Open the archaeology tab",
    WM_ARCH_COMMANDS_SCAN = "Rescan archaeology data",
    WM_ARCH_LEGACY = "Retail archaeology is legacy content; old-world digs and achievements still work.",
}

local zhCN = {
    WM_ARCH_CORE_ADDON_NAME = "ArchaeologyMate",
    WM_ARCH_CORE_ADDON_TITLE = "ArchaeologyMate · 考古助手",

    WM_ARCH_TITLE = "考古",
    WM_ARCH_TAB = "考古学",
    WM_ARCH_SUMMARY = "%s · %d 个挖掘点 · %d 个种族",
    WM_ARCH_SCAN = "立即扫描",
    WM_ARCH_SCANNED = "考古已扫描：%d 个挖掘点。",
    WM_ARCH_NO_DATA = "还没有考古数据。打开考古专业或前往有挖掘点的区域。",
    WM_ARCH_UNAVAILABLE = "当前角色无法使用考古。",
    WM_ARCH_SITES = "挖掘点",
    WM_ARCH_RACES = "种族",
    WM_ARCH_FRAGMENTS = "%d/%d 碎片",
    WM_ARCH_LAST_SCAN = "上次扫描：%s",
    WM_ARCH_COMMANDS_OPEN = "打开考古标签页",
    WM_ARCH_COMMANDS_SCAN = "重新扫描考古数据",
    WM_ARCH_LEGACY = "正式服考古是遗留内容；旧世界挖掘与成就可以继续使用。",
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
