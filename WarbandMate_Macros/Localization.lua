-- Localization key convention: WM_MACROS_<KEY>
local addonName, ns = ...

local locale = GetLocale()
local hostL = WarbandMateAPI and WarbandMateAPI.L

local enUS = {
    WM_MACROS_TAB = "Macros",
    WM_MACROS_TITLE = "Common macro library",
    WM_MACROS_SUBTITLE = "Filter by class / spec / race, copy the body, or create it as a game macro. Verify spells before use.",
    WM_MACROS_ONLY_CURRENT = "Only show usable on this character",
    WM_MACROS_CATEGORY = "Category",
    WM_MACROS_CURRENT_CLASS = "Class: current (%s)",
    WM_MACROS_CURRENT_SPEC = "Spec: current (%s)",
    WM_MACROS_RESULTS = "%d macros",
    WM_MACROS_SELECT = "Pick a macro to preview.",
    WM_MACROS_BODY_LABEL = "Macro body",
    WM_MACROS_NOTES_LABEL = "Notes",
    WM_MACROS_COPY = "Copy macro",
    WM_MACROS_CREATE = "Create macro",
    WM_MACROS_COPIED = "Macro opened in the copy window. Press Ctrl+C to copy.",
    WM_MACROS_CREATED = "Macro \"%s\" created.",
    WM_MACROS_UPDATED = "Macro \"%s\" updated.",
    WM_MACROS_CREATE_FAILED = "Could not create macro: %s",
    WM_MACROS_OVERWRITE = "Macro \"%s\" already exists. Overwrite it?",
    WM_MACROS_CLASS = "Class: %s",
    WM_MACROS_SPEC = "Spec: %s",
    WM_MACROS_RACE = "Race: %s",
    WM_MACROS_COMBAT = "Macros cannot be created in combat.",
    WM_MACROS_INVALID = "Invalid macro data.",
    WM_MACROS_NAME_TOO_LONG = "Macro name is too long.",
    WM_MACROS_BODY_TOO_LONG = "Macro body exceeds 255 characters.",
    WM_MACROS_EXISTS = "The macro already exists.",

    WM_MACROS_COMMAND = "Open the macro library",
    WM_MACROS_EDIT = "Open editor",
    WM_MACROS_EDITOR_TITLE = "Macro editor",
    WM_MACROS_EDITOR_NAME = "Macro name",
    WM_MACROS_EDITOR_BODY = "Macro body",
    WM_MACROS_EDITOR_PREVIEW = "Highlighted preview",
    WM_MACROS_EDITOR_COUNT = "%d / 255",
    WM_MACROS_EDITOR_TOO_LONG = "Over 255 characters",
    WM_MACROS_EDITOR_EMPTY = "The macro body is empty.",
    WM_MACROS_EDITOR_SNIPPETS = "Insert snippet",
    WM_MACROS_EDITOR_CLOSE = "Close",
}

local zhCN = {
    WM_MACROS_TAB = "宏",
    WM_MACROS_TITLE = "常用宏库",
    WM_MACROS_SUBTITLE = "按职业 / 专精 / 种族筛选，复制宏内容或直接创建游戏内宏；使用前请确认技能已学会。",
    WM_MACROS_ONLY_CURRENT = "仅显示当前角色可用",
    WM_MACROS_CATEGORY = "分类",
    WM_MACROS_CURRENT_CLASS = "职业：当前（%s）",
    WM_MACROS_CURRENT_SPEC = "专精：当前（%s）",
    WM_MACROS_RESULTS = "%d 个宏",
    WM_MACROS_SELECT = "从左侧选择一个宏查看内容。",
    WM_MACROS_BODY_LABEL = "宏内容",
    WM_MACROS_NOTES_LABEL = "说明",
    WM_MACROS_COPY = "复制宏",
    WM_MACROS_CREATE = "创建宏",
    WM_MACROS_COPIED = "宏内容已打开在复制窗口，按 Ctrl+C 复制。",
    WM_MACROS_CREATED = "宏“%s”已创建。",
    WM_MACROS_UPDATED = "宏“%s”已更新。",
    WM_MACROS_CREATE_FAILED = "创建宏失败：%s",
    WM_MACROS_OVERWRITE = "宏“%s”已存在，覆盖它？",
    WM_MACROS_CLASS = "职业：%s",
    WM_MACROS_SPEC = "专精：%s",
    WM_MACROS_RACE = "种族：%s",
    WM_MACROS_COMBAT = "战斗中不能创建宏。",
    WM_MACROS_INVALID = "宏数据无效。",
    WM_MACROS_NAME_TOO_LONG = "宏名称过长。",
    WM_MACROS_BODY_TOO_LONG = "宏内容超过 255 个字符。",
    WM_MACROS_EXISTS = "该宏已存在。",

    WM_MACROS_COMMAND = "打开宏库",
    WM_MACROS_EDIT = "放大编辑",
    WM_MACROS_EDITOR_TITLE = "宏编辑器",
    WM_MACROS_EDITOR_NAME = "宏名称",
    WM_MACROS_EDITOR_BODY = "宏内容",
    WM_MACROS_EDITOR_PREVIEW = "高亮预览",
    WM_MACROS_EDITOR_COUNT = "%d / 255",
    WM_MACROS_EDITOR_TOO_LONG = "超过 255 个字符",
    WM_MACROS_EDITOR_EMPTY = "宏内容为空。",
    WM_MACROS_EDITOR_SNIPPETS = "插入片段",
    WM_MACROS_EDITOR_CLOSE = "关闭",
}

ns.L = zhCN
if locale ~= "zhCN" and locale ~= "zhTW" then
    ns.L = enUS
end

setmetatable(ns.L, {
    __index = function(_, key)
        return (hostL and hostL[key]) or enUS[key] or key
    end,
})
