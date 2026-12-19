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

    WM_WP_FEATURE_PIN = "In-Game Navigation Waypoint",
    WM_WP_FEATURE_PIN_DESC = "Sets the native map waypoint and shows the in-world waypoint marker for saved waypoints, and also displays WaypointUI-style markers for supertracked quests, world quests and map pins.",
    WM_WP_DISTANCE_FMT = "%d yd",
    WM_WP_OPT_MARKER = "In-world marker",
    WM_WP_OPT_MARKER_DESC = "Show a custom in-world waypoint icon, beam and info for saved waypoints and supertracked quests/map pins, even when the native arrow is invisible or disabled.",
    WM_WP_OPT_BEAM = "Show beam",
    WM_WP_OPT_BEAM_DESC = "Show the vertical light beam below the waypoint marker.",
    WM_WP_OPT_INFO = "Show name and distance",
    WM_WP_OPT_INFO_DESC = "Show the waypoint name and live distance under the marker.",
    WM_WP_OPT_HIDE_NATIVE = "Hide native navigation arrow",
    WM_WP_OPT_HIDE_NATIVE_DESC = "Use the custom WaypointUI-style marker and hide Blizzard's native navigation arrow. When off, the native arrow stays visible and the custom beam moves behind it without duplicating the icon or text. Off-screen targets fall back to Blizzard's native edge arrow in either mode.",
    WM_WP_OPT_SCALE = "Marker scale",
    WM_WP_OPT_SCALE_DESC = "Scale of the custom in-world waypoint marker.",
    WM_WP_OPT_ALPHA = "Marker opacity",
    WM_WP_OPT_ALPHA_DESC = "Overall opacity of the custom in-world waypoint marker.",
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
    WM_WP_FEATURE_PIN_DESC = "追踪路径点时同时在游戏地图上设置原生路径点，并在世界内显示自定义导航标记；点击地图世界任务或任务栏任务触发追踪时也会显示 WaypointUI 风格的路径标记。",
    WM_WP_DISTANCE_FMT = "%d 码",
    WM_WP_OPT_MARKER = "世界内导航标记",
    WM_WP_OPT_MARKER_DESC = "即使原生导航箭头不可见或未启用，也在世界内为已保存的路径点以及追踪中的任务、世界任务和地图图钉显示自定义 WaypointUI 风格标记、光柱与信息。",
    WM_WP_OPT_BEAM = "显示光柱",
    WM_WP_OPT_BEAM_DESC = "在路径点标记图标下方显示垂直光柱。",
    WM_WP_OPT_INFO = "显示名称与距离",
    WM_WP_OPT_INFO_DESC = "在路径点标记下方显示路径点名称与实时距离。",
    WM_WP_OPT_HIDE_NATIVE = "隐藏原生导航箭头",
    WM_WP_OPT_HIDE_NATIVE_DESC = "启用时使用自定义 WaypointUI 风格路径点标记并隐藏暴雪原生导航箭头；关闭时保留原生箭头，并让自定义光柱绘制在原生箭头后方，不重复显示自定义图标与文字。目标在屏幕外时两种模式都会回退显示暴雪的屏幕边缘导航箭头。",
    WM_WP_OPT_SCALE = "标记缩放",
    WM_WP_OPT_SCALE_DESC = "自定义世界内路径点标记的缩放比例。",
    WM_WP_OPT_ALPHA = "标记不透明度",
    WM_WP_OPT_ALPHA_DESC = "自定义世界内路径点标记的整体不透明度。",
}

ns.isZh = isZh
ns.L = isZh and zh or en
