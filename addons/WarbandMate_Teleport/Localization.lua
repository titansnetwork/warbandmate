local addonName, ns = ...

local locale = (type(GetLocale) == "function" and GetLocale()) or "enUS"
local isZh = locale == "zhCN"

local en = {
    WM_TP_TITLE = "Teleport",
    WM_TP_DESC = "Grouped teleport items, toys and spells with availability states, search and favorites.",
    WM_TP_VIEW_LIST = "Teleports",

    WM_TP_SEARCH_PLACEHOLDER = "Search name, type or expansion…",
    WM_TP_BTN_SCAN = "Refresh",
    WM_TP_COUNT = "%d options",
    WM_TP_COUNT_AVAILABLE = "%d options · %d available",
    WM_TP_SCANNED = "Refreshed %d teleport options (%d available).",
    WM_TP_EMPTY = "No matching teleport options.",

    WM_TP_KIND_ALL = "All types",
    WM_TP_KIND_ITEM = "Item",
    WM_TP_KIND_TOY = "Toy",
    WM_TP_KIND_SPELL = "Spell",
    WM_TP_FILTER_AVAILABLE = "Available only",
    WM_TP_STATUS_AVAILABLE = "Available",
    WM_TP_STATUS_UNKNOWN = "Checking…",
    WM_TP_STATUS_NOT_OWNED = "Not owned",
    WM_TP_STATUS_NOT_COLLECTED = "Not collected",
    WM_TP_STATUS_NOT_LEARNED = "Not learned",
    WM_TP_UNAVAILABLE_ITEM = "You do not own this item.",
    WM_TP_UNAVAILABLE_TOY = "This toy has not been collected yet.",
    WM_TP_UNAVAILABLE_SPELL = "This spell is not learned by the current character.",
    WM_TP_ITEM_FALLBACK = "Item #%d",
    WM_TP_SPELL_FALLBACK = "Spell #%d",

    WM_TP_SECTION_FAVORITES = "Favorites",
    WM_TP_SECTION_HOME = "Home",
    WM_TP_SECTION_ORDINAL_FMT = "%02d",
    WM_TP_SECTION_MIDNIGHT = "Midnight",
    WM_TP_SECTION_TWW = "The War Within",
    WM_TP_SECTION_DRAGONFLIGHT = "Dragonflight",
    WM_TP_SECTION_SHADOWLANDS = "Shadowlands",
    WM_TP_SECTION_BFA = "Battle for Azeroth",
    WM_TP_SECTION_LEGION = "Legion",
    WM_TP_SECTION_WOD = "Warlords of Draenor",
    WM_TP_SECTION_MOP = "Mists of Pandaria",
    WM_TP_SECTION_CATA = "Cataclysm",
    WM_TP_SECTION_WOTLK = "Wrath of the Lich King",
    WM_TP_SECTION_TBC = "The Burning Crusade",
    WM_TP_SECTION_CLASSIC = "Classic",

    WM_TP_TIP_USE = "Left-click to use",
    WM_TP_TIP_FAVORITE = "Right-click to favorite",
    WM_TP_TIP_UNFAVORITE = "Right-click to remove favorite",
}

local zh = {
    WM_TP_TITLE = "传送",
    WM_TP_DESC = "按资料片分组展示传送物品、玩具与法术，显示可用状态并支持搜索与收藏。",
    WM_TP_VIEW_LIST = "传送",

    WM_TP_SEARCH_PLACEHOLDER = "搜索名称、类型或资料片…",
    WM_TP_BTN_SCAN = "刷新状态",
    WM_TP_COUNT = "共 %d 项",
    WM_TP_COUNT_AVAILABLE = "共 %d 项 · 可用 %d 项",
    WM_TP_SCANNED = "已刷新 %d 个传送选项（可用 %d 个）。",
    WM_TP_EMPTY = "没有匹配的传送选项。",

    WM_TP_KIND_ALL = "全部类型",
    WM_TP_KIND_ITEM = "物品",
    WM_TP_KIND_TOY = "玩具",
    WM_TP_KIND_SPELL = "法术",
    WM_TP_FILTER_AVAILABLE = "仅可用",
    WM_TP_STATUS_AVAILABLE = "可用",
    WM_TP_STATUS_UNKNOWN = "检测中…",
    WM_TP_STATUS_NOT_OWNED = "未拥有",
    WM_TP_STATUS_NOT_COLLECTED = "未收集",
    WM_TP_STATUS_NOT_LEARNED = "未学会",
    WM_TP_UNAVAILABLE_ITEM = "你尚未拥有该物品。",
    WM_TP_UNAVAILABLE_TOY = "尚未收集该玩具。",
    WM_TP_UNAVAILABLE_SPELL = "当前角色尚未学会该法术。",
    WM_TP_ITEM_FALLBACK = "物品 #%d",
    WM_TP_SPELL_FALLBACK = "法术 #%d",

    WM_TP_SECTION_FAVORITES = "收藏",
    WM_TP_SECTION_HOME = "常用",
    WM_TP_SECTION_ORDINAL_FMT = "%02d",
    WM_TP_SECTION_MIDNIGHT = "至暗之夜",
    WM_TP_SECTION_TWW = "地心之战",
    WM_TP_SECTION_DRAGONFLIGHT = "巨龙时代",
    WM_TP_SECTION_SHADOWLANDS = "暗影国度",
    WM_TP_SECTION_BFA = "争霸艾泽拉斯",
    WM_TP_SECTION_LEGION = "军团再临",
    WM_TP_SECTION_WOD = "德拉诺之王",
    WM_TP_SECTION_MOP = "熊猫人之谜",
    WM_TP_SECTION_CATA = "大地的裂变",
    WM_TP_SECTION_WOTLK = "巫妖王之怒",
    WM_TP_SECTION_TBC = "燃烧的远征",
    WM_TP_SECTION_CLASSIC = "经典旧世",

    WM_TP_TIP_USE = "左键使用",
    WM_TP_TIP_FAVORITE = "右键收藏",
    WM_TP_TIP_UNFAVORITE = "右键取消收藏",
}

ns.isZh = isZh
ns.L = isZh and zh or en
