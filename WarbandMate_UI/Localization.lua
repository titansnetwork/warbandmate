-- Localization key convention: WM_UI_<KEY>
local addonName, ns = ...

local locale = GetLocale()

local enUS = {
    WM_UI_MODULE_NAME = "Interface Enhancements",
    WM_UI_MODULE_DESC = "Small improvements to the default interface, including movable windows, talking heads, and cinematics.",
    WM_UI_FEATURE_FRAME_MOVER = "Move interface frames",
    WM_UI_FEATURE_FRAME_MOVER_DESC = "Shift-drag supported Blizzard windows to move them. Positions are remembered; protected frames are skipped.",
    WM_UI_OPT_FRAME_MOVER_SHIFT = "Require Shift",
    WM_UI_OPT_FRAME_MOVER_SHIFT_DESC = "Only start moving a frame while Shift is held. Frames that already support dragging keep their normal behavior.",
    WM_UI_FEATURE_TALKING_HEAD = "Hide talking heads",
    WM_UI_FEATURE_TALKING_HEAD_DESC = "Hide the small portrait popups that appear during voiced dialogue.",
    WM_UI_FEATURE_MINIMAP = "Minimap coordinates and clock",
    WM_UI_FEATURE_MINIMAP_DESC = "Shows the player coordinates and realm time below the minimap.",
    WM_UI_OPT_MINIMAP_COORDS = "Show coordinates",
    WM_UI_OPT_MINIMAP_COORDS_DESC = "Display the current map position as X, Y.",
    WM_UI_OPT_MINIMAP_CLOCK = "Show clock",
    WM_UI_OPT_MINIMAP_CLOCK_DESC = "Display realm time next to the coordinates.",
    WM_UI_FEATURE_CINEMATIC = "Skip cinematics",
    WM_UI_FEATURE_CINEMATIC_DESC = "Automatically stop a real cinematic. Non-cancellable scene sequences are left alone.",
    WM_UI_OPT_CINEMATIC_SHIFT = "Hold Shift to watch",
    WM_UI_OPT_CINEMATIC_SHIFT_DESC = "When enabled, cinematics play normally while Shift is held.",
    WM_UI_RESET_COMMAND = "Reset moved interface positions",
    WM_UI_RESET_DONE = "Interface positions reset.",
    WM_UI_COMMAND = "Open the interface module",
}

local zhCN = {
    WM_UI_MODULE_NAME = "界面增强",
    WM_UI_MODULE_DESC = "对默认界面的改进：窗口移动、对话头像、过场动画。",
    WM_UI_FEATURE_FRAME_MOVER = "界面移动",
    WM_UI_FEATURE_FRAME_MOVER_DESC = "按住 Shift 拖动支持的暴雪窗口；位置会被记住，受保护框架会自动跳过。",
    WM_UI_OPT_FRAME_MOVER_SHIFT = "需要按住 Shift",
    WM_UI_OPT_FRAME_MOVER_SHIFT_DESC = "只在按住 Shift 时开始移动。原本就能拖动的窗口保持原有行为。",
    WM_UI_FEATURE_TALKING_HEAD = "隐藏对话头像",
    WM_UI_FEATURE_TALKING_HEAD_DESC = "隐藏语音对话时出现的小头像弹窗。",
    WM_UI_FEATURE_MINIMAP = "小地图坐标与时钟",
    WM_UI_FEATURE_MINIMAP_DESC = "在小地图下方显示角色坐标和服务器时间。",
    WM_UI_OPT_MINIMAP_COORDS = "显示坐标",
    WM_UI_OPT_MINIMAP_COORDS_DESC = "以 X, Y 形式显示当前地图位置。",
    WM_UI_OPT_MINIMAP_CLOCK = "显示时钟",
    WM_UI_OPT_MINIMAP_CLOCK_DESC = "在坐标旁显示服务器时间。",
    WM_UI_FEATURE_CINEMATIC = "跳过过场动画",
    WM_UI_FEATURE_CINEMATIC_DESC = "自动停止真正的过场动画；不可取消的场景序列保持原样。",
    WM_UI_OPT_CINEMATIC_SHIFT = "按住 Shift 时观看",
    WM_UI_OPT_CINEMATIC_SHIFT_DESC = "启用后，按住 Shift 时过场动画会正常播放。",
    WM_UI_RESET_COMMAND = "重置已移动的界面位置",
    WM_UI_RESET_DONE = "界面位置已重置。",
    WM_UI_COMMAND = "打开界面模块",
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
