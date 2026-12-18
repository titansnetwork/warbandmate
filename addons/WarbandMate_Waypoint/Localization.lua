local addonName, ns = ...

local locale = (type(GetLocale) == "function" and GetLocale()) or "enUS"
local isZh = locale == "zhCN"

local en = {
    WM_WP_TITLE = "Waypoints",
    WM_WP_DESC = "Save locations as waypoints, track them and show the tracked location on the map.",
    WM_WP_VIEW_LIST = "Waypoints",
    WM_WP_VIEW_NAV = "Navigation",

    WM_WP_SECTION_NAV = "Current Navigation",

    WM_WP_NAME_PLACEHOLDER = "Waypoint name (optional)",
    WM_WP_BTN_ADD = "Add Current Location",
    WM_WP_BTN_TRACK = "Track",
    WM_WP_BTN_DELETE = "Delete",
    WM_WP_BTN_CLEAR = "Clear Tracking",

    WM_WP_CURRENT_COORDS = "Current: %s (%.2f, %.2f)",
    WM_WP_COORDS_FMT = "(%.2f, %.2f)",
    WM_WP_DEFAULT_NAME = "Waypoint #%d",
    WM_WP_MAP_FALLBACK = "Map #%d",
    WM_WP_MAP_UNKNOWN = "Unknown Map",
    WM_WP_NONE = "—",

    WM_WP_TITLE_FIELD = "Name",
    WM_WP_MAP_FIELD = "Map",
    WM_WP_COORDS_FIELD = "Coordinates",
    WM_WP_NOTE_FIELD = "Note",
    WM_WP_CREATED_FIELD = "Created",
    WM_WP_STATUS_FIELD = "Status",
    WM_WP_STATUS_PINNED = "Tracking (in-game pin set)",
    WM_WP_STATUS_TRACKED = "Tracking",

    WM_WP_NAV_EMPTY = "No waypoint is being tracked. Select a waypoint in the Waypoints list to track it.",
    WM_WP_NAV_HINT = "Tip: Click a row or its Track button to set the current navigation. When In-Game Navigation Pin is enabled, the native map waypoint is set as well.",
    WM_WP_EMPTY = "No saved waypoints yet. Click Add Current Location to save your position.",

    WM_WP_ADDED = "Saved waypoint: %s",
    WM_WP_DELETED = "Deleted waypoint: %s",
    WM_WP_TRACKING = "Tracking: %s",
    WM_WP_CLEARED = "Cleared current tracking.",
    WM_WP_COMBAT = "Cannot set the in-game navigation waypoint in combat.",
    WM_WP_ERR_NO_MAP = "Cannot set the in-game navigation waypoint: no valid map.",
    WM_WP_ERR_MAP = "Cannot set the in-game navigation waypoint on this map.",
    WM_WP_ERR_UNSUPPORTED = "This client does not support user map waypoints.",
    WM_WP_ERR_FAILED = "Failed to set the in-game navigation waypoint.",
    WM_WP_TIME_DATE = "%Y-%m-%d %H:%M",

    WM_WP_FEATURE_PIN = "In-Game Navigation Pin",
    WM_WP_FEATURE_PIN_DESC = "Also sets the native map waypoint in the game when tracking a waypoint.",
}

local zh = {
    WM_WP_TITLE = "路径点",
    WM_WP_DESC = "将位置保存为路径点、追踪路径点并在地图上显示追踪位置。",
    WM_WP_VIEW_LIST = "路径点",
    WM_WP_VIEW_NAV = "当前导航",

    WM_WP_SECTION_NAV = "当前导航",

    WM_WP_NAME_PLACEHOLDER = "路径点名称（可选）",
    WM_WP_BTN_ADD = "添加当前位置",
    WM_WP_BTN_TRACK = "追踪",
    WM_WP_BTN_DELETE = "删除",
    WM_WP_BTN_CLEAR = "清除当前追踪",

    WM_WP_CURRENT_COORDS = "当前位置：%s (%.2f, %.2f)",
    WM_WP_COORDS_FMT = "(%.2f, %.2f)",
    WM_WP_DEFAULT_NAME = "路径点 #%d",
    WM_WP_MAP_FALLBACK = "地图 #%d",
    WM_WP_MAP_UNKNOWN = "未知地图",
    WM_WP_NONE = "—",

    WM_WP_TITLE_FIELD = "名称",
    WM_WP_MAP_FIELD = "地图",
    WM_WP_COORDS_FIELD = "坐标",
    WM_WP_NOTE_FIELD = "备注",
    WM_WP_CREATED_FIELD = "创建时间",
    WM_WP_STATUS_FIELD = "状态",
    WM_WP_STATUS_PINNED = "追踪中（已设置游戏内路径点）",
    WM_WP_STATUS_TRACKED = "追踪中",

    WM_WP_NAV_EMPTY = "当前没有追踪的路径点。请在“路径点”列表中选择一个路径点进行追踪。",
    WM_WP_NAV_HINT = "提示：点击行或“追踪”按钮可设为当前导航；启用“游戏内导航路径点”后会同时设置游戏地图上的原生路径点。",
    WM_WP_EMPTY = "还没有保存的路径点。点击“添加当前位置”保存当前位置。",

    WM_WP_ADDED = "已保存路径点：%s",
    WM_WP_DELETED = "已删除路径点：%s",
    WM_WP_TRACKING = "正在追踪：%s",
    WM_WP_CLEARED = "已清除当前追踪。",
    WM_WP_COMBAT = "战斗中无法设置游戏内导航路径点。",
    WM_WP_ERR_NO_MAP = "无法设置游戏内导航路径点：当前没有有效地图。",
    WM_WP_ERR_MAP = "当前地图无法设置游戏内导航路径点。",
    WM_WP_ERR_UNSUPPORTED = "当前客户端不支持游戏内导航路径点。",
    WM_WP_ERR_FAILED = "设置游戏内导航路径点失败。",
    WM_WP_TIME_DATE = "%Y-%m-%d %H:%M",

    WM_WP_FEATURE_PIN = "游戏内导航路径点",
    WM_WP_FEATURE_PIN_DESC = "追踪路径点时同时在游戏地图上设置原生导航路径点。",
}

ns.isZh = isZh
ns.L = isZh and zh or en
