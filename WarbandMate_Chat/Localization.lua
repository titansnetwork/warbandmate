-- Localization key convention: WM_CHAT_<KEY>
local addonName, ns = ...

local locale = GetLocale()

local enUS = {
    WM_CHAT_MODULE_NAME = "Chat & Social",
    WM_CHAT_MODULE_DESC = "Copy chat windows and add copy entries to the chat menu.",
    WM_CHAT_FEATURE_TIMESTAMP = "Chat timestamps",
    WM_CHAT_FEATURE_TIMESTAMP_DESC = "Prefix chat messages with the local time.",
    WM_CHAT_FEATURE_WHISPER = "Whisper alert",
    WM_CHAT_FEATURE_WHISPER_DESC = "Play the whisper sound when a whisper arrives.",
    WM_CHAT_FEATURE_NAME = "Copy chat",
    WM_CHAT_FEATURE_DESC = "Copy the current chat window, all chat windows, or open a selectable copy window. Adds entries to the chat menu.",
    WM_CHAT_COPY = "Copy chat",
    WM_CHAT_COPY_ALL = "Copy all chat windows",
    WM_CHAT_COPIED = "Chat opened in the copy window. Press Ctrl+C to copy.",
    WM_CHAT_COPIED_LINES = "%d chat lines opened in the copy window. Press Ctrl+C to copy.",
    WM_CHAT_COPY_FAILED = "Could not open the copy window. Try /wm chat again.",
    WM_CHAT_EMPTY = "There is no chat text to copy.",
    WM_CHAT_DISABLED = "Copy chat is disabled. Enable it under /wm enhance.",
    WM_CHAT_USAGE = "Usage: /wm chat [all|show|1-10]",
    WM_CHAT_WINDOW_TITLE = "ChatMate - Copy chat",
    WM_CHAT_SELECT_ALL = "Select all",
    WM_CHAT_CLOSE = "Close",
    WM_CHAT_COMMAND = "Copy chat (all|show|1-10)",
}

local zhCN = {
    WM_CHAT_MODULE_NAME = "聊天与社交",
    WM_CHAT_MODULE_DESC = "复制聊天窗口，并在聊天菜单添加入口。",
    WM_CHAT_FEATURE_TIMESTAMP = "聊天时间戳",
    WM_CHAT_FEATURE_TIMESTAMP_DESC = "在聊天消息前显示本地时间。",
    WM_CHAT_FEATURE_WHISPER = "密语提醒",
    WM_CHAT_FEATURE_WHISPER_DESC = "收到密语时播放提示音。",
    WM_CHAT_FEATURE_NAME = "复制聊天",
    WM_CHAT_FEATURE_DESC = "复制当前聊天窗口、全部聊天窗口，或打开可选择文本的复制窗口；同时在聊天菜单添加入口。",
    WM_CHAT_COPY = "复制聊天",
    WM_CHAT_COPY_ALL = "复制全部聊天窗口",
    WM_CHAT_COPIED = "聊天内容已打开在复制窗口，按 Ctrl+C 复制。",
    WM_CHAT_COPIED_LINES = "已把 %d 行聊天内容打开在复制窗口，按 Ctrl+C 复制。",
    WM_CHAT_COPY_FAILED = "无法打开复制窗口，请重新输入 /wm chat。",
    WM_CHAT_EMPTY = "没有可复制的聊天内容。",
    WM_CHAT_DISABLED = "复制聊天已关闭。可在 /wm enhance 中启用。",
    WM_CHAT_USAGE = "用法：/wm chat [all|show|1-10]",
    WM_CHAT_WINDOW_TITLE = "ChatMate - 复制聊天",
    WM_CHAT_SELECT_ALL = "全选",
    WM_CHAT_CLOSE = "关闭",
    WM_CHAT_COMMAND = "复制聊天（all|show|1-10）",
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
