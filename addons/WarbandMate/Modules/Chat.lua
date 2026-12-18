local addonName, ns = ...

local unpack = unpack or table.unpack

local function IsSecretValue(value)
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if ok and secret then
            return true
        end
    end
    if type(canaccessvalue) == "function" then
        local ok, accessible = pcall(canaccessvalue, value)
        if ok and accessible == false then
            return true
        end
    end
    return false
end

local function SafeString(value)
    if type(value) ~= "string" or value == "" then
        return nil
    end
    if IsSecretValue(value) then
        return nil
    end
    return value
end

local function Now()
    if type(GetServerTime) == "function" then
        local ok, value = pcall(GetServerTime)
        if ok and tonumber(value) then
            return tonumber(value)
        end
    end
    if type(time) == "function" then
        local ok, value = pcall(time)
        if ok and tonumber(value) then
            return tonumber(value)
        end
    end
    return 0
end

local function GetChatData()
    local db = ns.db
    if not db then
        return nil
    end
    db.data = db.data or {}
    db.data.chat = db.data.chat or {}
    return db.data.chat
end

local function GetModule()
    if ns.Registry and type(ns.Registry.GetModule) == "function" then
        return ns.Registry:GetModule("chat")
    end
    return nil
end

local function GetChatOption(featureID, key, default)
    local module = GetModule()
    if module and module.settings and type(module.settings.options) == "table" then
        local values = module.settings.options[featureID]
        if type(values) == "table" and values[key] ~= nil then
            return values[key]
        end
    end
    return default
end

local function GetCVarSafe(name)
    if type(GetCVar) ~= "function" then
        return nil
    end
    local ok, value = pcall(GetCVar, name)
    if ok then
        return value
    end
    return nil
end

local function SetCVarSafe(name, value)
    if type(SetCVar) ~= "function" then
        return false
    end
    local ok = pcall(SetCVar, name, value)
    return ok
end

local function SetTimestampsValue(value)
    SetCVarSafe("showTimestamps", value)
end

local function ApplyTimestampsOptions(ctx)
    local format = ctx:GetOption("format") or "default"
    if format ~= "default" and format ~= "" then
        SetTimestampsValue(format)
        return
    end
    local mode = ctx:GetOption("mode") or "all"
    if mode == "current" then
        SetTimestampsValue("current")
    else
        SetTimestampsValue("all")
    end
end

local CHAT_EVENTS = {
    "CHAT_MSG_SAY",
    "CHAT_MSG_YELL",
    "CHAT_MSG_WHISPER",
    "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_CHANNEL",
    "CHAT_MSG_PARTY",
    "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID",
    "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_INSTANCE_CHAT",
    "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_GUILD",
    "CHAT_MSG_OFFICER",
    "CHAT_MSG_SYSTEM",
    "CHAT_MSG_BN_WHISPER",
    "CHAT_MSG_BN_WHISPER_INFORM",
}

local ALL_CHAT_FILTER_EVENTS = {
    "CHAT_MSG_SAY",
    "CHAT_MSG_YELL",
    "CHAT_MSG_WHISPER",
    "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_BN_WHISPER",
    "CHAT_MSG_BN_WHISPER_INFORM",
    "CHAT_MSG_CHANNEL",
    "CHAT_MSG_PARTY",
    "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID",
    "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_INSTANCE_CHAT",
    "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_GUILD",
    "CHAT_MSG_OFFICER",
    "CHAT_MSG_MONSTER_SAY",
    "CHAT_MSG_MONSTER_YELL",
    "CHAT_MSG_MONSTER_WHISPER",
    "CHAT_MSG_LOOT",
    "CHAT_MSG_MONEY",
    "CHAT_MSG_CURRENCY",
    "CHAT_MSG_COMBAT_XP_GAIN",
    "CHAT_MSG_SYSTEM",
    "CHAT_MSG_ACHIEVEMENT",
    "CHAT_MSG_GUILD_ACHIEVEMENT",
    "CHAT_MSG_SKILL",
    "CHAT_MSG_COMBAT_HONOR_GAIN",
}

local function CleanChatText(text)
    local raw = SafeString(text)
    if not raw then
        return "???"
    end
    local ok, cleaned = pcall(function()
        local value = raw
        value = value:gsub("|K.-|k", "???")
        value = value:gsub("|W.-|w", "???")
        value = value:gsub("|T.-|t", "???")
        value = value:gsub("|A.-|a", "???")
        value = value:gsub("|H.-|h(.-)|h", "%1")
        value = value:gsub("|c%x%x%x%x%x%x%x%x", "")
        value = value:gsub("|r", "")
        return value
    end)
    if ok and type(cleaned) == "string" then
        return cleaned
    end
    return raw
end

local function AppendChatLine(listKey, maxEntries, text, sender, channelName)
    local raw = SafeString(text)
    if not raw then
        return
    end
    local data = GetChatData()
    if not data then
        return
    end
    local list = data[listKey]
    if type(list) ~= "table" then
        list = {}
        data[listKey] = list
    end
    local line = raw
    local safeSender = SafeString(sender)
    if safeSender then
        line = safeSender .. ": " .. line
    end
    local safeChannel = SafeString(channelName)
    if safeChannel then
        line = "[" .. safeChannel .. "] " .. line
    end
    list[#list + 1] = { t = Now(), text = line }
    while #list > maxEntries do
        table.remove(list, 1)
    end
end

local function RegisterChatRecorder(ctx, listKey, maxEntries)
    local handler = function(_, text, sender, _, channelName)
        AppendChatLine(listKey, maxEntries, text, sender, channelName)
    end
    for _, event in ipairs(CHAT_EVENTS) do
        ctx:RegisterEvent(event, handler)
    end
end

local function FormatRecordedLine(entry, includeTimestamps)
    local timestamp, text
    if type(entry) == "table" then
        timestamp = tonumber(entry.t)
        text = CleanChatText(entry.text)
    else
        text = CleanChatText(entry)
    end
    if includeTimestamps and timestamp and timestamp > 0 and type(date) == "function" then
        local ok, formatted = pcall(date, "%H:%M", timestamp)
        if ok and type(formatted) == "string" and formatted ~= "" then
            return "[" .. formatted .. "] " .. text
        end
    end
    return text
end

local function BuildChatText(listKey, limit, includeTimestamps)
    local data = GetChatData()
    local list = data and data[listKey]
    if type(list) ~= "table" or #list == 0 then
        return nil
    end
    local first = 1
    limit = tonumber(limit)
    if limit and limit > 0 and #list > limit then
        first = #list - limit + 1
    end
    local lines = {}
    for index = first, #list do
        lines[#lines + 1] = FormatRecordedLine(list[index], includeTimestamps)
    end
    return table.concat(lines, "\n")
end

local function CopyChatLog()
    local count = tonumber(GetChatOption("chat.copy", "count", 50)) or 50
    local timestamps = GetChatOption("chat.copy", "timestamps", true) ~= false
    local text = BuildChatText("chatLog", count, timestamps)
    if not text then
        ns:Print(ns.T("No chat messages recorded yet. Enable Copy Recent Chat first.",
            "暂无聊天记录，请先开启“复制最近聊天”功能。"))
        return
    end
    ns.API:CopyText(text)
end

local function CopyChatHistory()
    local text = BuildChatText("history", 100, true)
    if not text then
        ns:Print(ns.T("No chat history saved yet. Enable Save Chat History first.",
            "暂无已保存的聊天记录，请先开启“保存聊天记录”功能。"))
        return
    end
    ns.API:CopyText(text)
end

-- Chat edit box command history ------------------------------------------------
local commandHistoryState = {
    ctx = nil,
    lines = nil,
    charKey = nil,
    index = 1,
    top = nil,
}
local commandHistoryHooksInstalled = false

local function GetCurrentChatInput(editBox)
    if not editBox or type(editBox.GetAttribute) ~= "function" then
        return ""
    end
    local chatType = editBox:GetAttribute("chatType")
    local text = ""
    if type(chatType) == "string" then
        local header = _G["SLASH_" .. chatType .. "1"]
        if type(header) == "string" then
            text = header
        end
        if chatType == "WHISPER" then
            local target = SafeString(editBox:GetAttribute("tellTarget"))
            if target then
                text = text .. " " .. target
            end
        elseif chatType == "CHANNEL" then
            local channelTarget = editBox:GetAttribute("channelTarget")
            if channelTarget ~= nil and type(ChatEdit_GetChannelTarget) == "function" then
                local ok, channel = pcall(ChatEdit_GetChannelTarget, editBox)
                if ok and channel ~= nil then
                    text = text .. "/" .. tostring(channel)
                else
                    text = text .. "/" .. tostring(channelTarget)
                end
            end
        end
    end
    local editText = type(editBox.GetText) == "function" and editBox:GetText() or ""
    if type(editText) == "string" and not IsSecretValue(editText) and editText ~= "" then
        text = text .. " " .. editText
    else
        text = text .. " "
    end
    if IsSecretValue(text) then
        return ""
    end
    return text
end

local function IsInChatLockdown()
    if C_ChatInfo and type(C_ChatInfo.InChatMessagingLockdown) == "function" then
        local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
        if ok and locked then
            return true
        end
    end
    return false
end

local function EnsureCommandHistoryHooks()
    if commandHistoryHooksInstalled then
        return
    end
    local editBox = _G.ChatFrame1EditBox
    if not editBox or type(editBox.HookScript) ~= "function" then
        return
    end
    commandHistoryHooksInstalled = true

    editBox:HookScript("AddHistoryLine", function(_, text)
        local state = commandHistoryState
        if not state.ctx or not state.ctx:IsActive() or not state.lines then
            return
        end
        local raw = SafeString(text)
        if not raw then
            return
        end
        local command = raw:match("(/[^ ]+)")
        if command then
            if type(IsSecureCmd) == "function" then
                local ok, secure = pcall(IsSecureCmd, command)
                if ok and secure then
                    return
                end
            end
            if command == "/tm" or command == "/targetmarker" then
                return
            end
        end
        local chatRaw = GetCurrentChatInput(editBox)
        local line = raw
        if chatRaw ~= "" and not command then
            local tail = chatRaw:sub(-#raw)
            if tail == raw then
                line = chatRaw
            end
        end
        local lines = state.lines
        if lines[#lines] ~= line then
            lines[#lines + 1] = line
            local limit = tonumber(state.ctx:GetOption("limit")) or 200
            while #lines > limit do
                table.remove(lines, 1)
            end
            state.index = #lines + 1
        end
    end)

    editBox:HookScript("OnKeyDown", function(self, key)
        local state = commandHistoryState
        if not state.ctx or not state.ctx:IsActive() or not state.lines then
            return
        end
        if IsInChatLockdown() then
            return
        end
        local lines = state.lines
        if #lines == 0 then
            return
        end
        if key == "UP" then
            if state.index > #lines then
                state.top = GetCurrentChatInput(self)
            end
            state.index = state.index - 1
            if state.index >= 1 then
                if self.SetText then
                    self:SetText(lines[state.index])
                end
            elseif state.top then
                if self.SetText then
                    self:SetText(state.top)
                end
                state.top = nil
                state.index = 0
            else
                state.top = GetCurrentChatInput(self)
                state.index = #lines
                if self.SetText then
                    self:SetText(lines[state.index])
                end
            end
        elseif key == "DOWN" then
            state.index = math.min(#lines + 1, state.index + 1)
            if state.index <= #lines then
                if self.SetText then
                    self:SetText(lines[state.index])
                end
            elseif state.top then
                if self.SetText then
                    self:SetText(state.top)
                end
                state.top = nil
            else
                state.top = GetCurrentChatInput(self)
                state.index = 1
                if self.SetText then
                    self:SetText(lines[state.index])
                end
            end
        end
    end)

    editBox:HookScript("OnHide", function()
        local state = commandHistoryState
        state.top = nil
        state.index = state.lines and (#state.lines + 1) or 1
    end)
end

-- Chat message filters ---------------------------------------------------------
local function GetFilterAPI()
    if type(ChatFrame_AddMessageEventFilter) == "function" then
        return ChatFrame_AddMessageEventFilter, ChatFrame_RemoveMessageEventFilter
    end
    if ChatFrameUtil then
        if type(ChatFrameUtil.AddMessageEventFilter) == "function" then
            return ChatFrameUtil.AddMessageEventFilter, ChatFrameUtil.RemoveMessageEventFilter
        end
    end
    return nil, nil
end

local function RegisterChatFilter(ctx, events, transform)
    local add, remove = GetFilterAPI()
    if type(add) ~= "function" then
        return false
    end
    local filter = function(frame, event, ...)
        if not ctx:IsActive() then
            return false, ...
        end
        local text = ...
        if type(text) ~= "string" or IsSecretValue(text) then
            return false, ...
        end
        local ok, newText = pcall(transform, text, event, frame)
        if not ok or type(newText) ~= "string" or newText == text then
            return false, ...
        end
        return false, newText, select(2, ...)
    end
    local registered = {}
    for _, event in ipairs(events) do
        local ok = pcall(add, event, filter)
        if ok then
            registered[#registered + 1] = event
        end
    end
    ctx:AddCleanup(function()
        if type(remove) ~= "function" then
            return
        end
        for _, event in ipairs(registered) do
            pcall(remove, event, filter)
        end
    end)
    return #registered > 0
end

local function HookMethod(ctx, target, name, callback)
    if type(target) ~= "table" or type(target[name]) ~= "function" then
        return
    end
    if type(hooksecurefunc) ~= "function" then
        return
    end
    pcall(hooksecurefunc, target, name, function(...)
        if ctx:IsActive() then
            pcall(callback, ...)
        end
    end)
end

-- Shorten channel prefixes -----------------------------------------------------
local SHORT_TAGS = {
    GUILD = ns.T("G", "会"),
    OFFICER = ns.T("O", "官"),
    PARTY = ns.T("P", "队"),
    RAID = ns.T("R", "团"),
    INSTANCE_CHAT = ns.T("I", "副"),
    CHANNEL = {
        [1] = ns.T("W", "世"),
        [2] = ns.T("T", "贸"),
        [22] = ns.T("LD", "防"),
        [23] = ns.T("WD", "防世"),
        [26] = ns.T("LFG", "组"),
        [32] = ns.T("NC", "新"),
        [42] = ns.T("S", "服"),
    },
}

local function ShortenChannelsTransform(text)
    text = text:gsub("(|Hchannel:channel:(%d+)|h)[^|]*(|h)", function(prefix, id, tail)
        local tag = SHORT_TAGS.CHANNEL[tonumber(id)] or tostring(id)
        return prefix .. "[" .. tag .. "]" .. tail
    end)
    local channelTags = {
        GUILD = SHORT_TAGS.GUILD,
        OFFICER = SHORT_TAGS.OFFICER,
        PARTY = SHORT_TAGS.PARTY,
        RAID = SHORT_TAGS.RAID,
        INSTANCE_CHAT = SHORT_TAGS.INSTANCE_CHAT,
    }
    for channelType, tag in pairs(channelTags) do
        local prefixPattern = "(|Hchannel:" .. channelType .. "|h)[^|]*(|h)"
        text = text:gsub(prefixPattern, function(prefix, tail)
            return prefix .. "[" .. tag .. "]" .. tail
        end)
    end
    return text
end

-- Compact system messages ------------------------------------------------------
local function CompileChatFormat(fmt)
    if type(fmt) ~= "string" or fmt == "" then
        return nil
    end
    local out = { "^" }
    local index = 1
    while index <= #fmt do
        local c = fmt:sub(index, index)
        if c == "%" then
            local nextChar = fmt:sub(index + 1, index + 1)
            if nextChar == "s" then
                out[#out + 1] = "(.-)"
            elseif nextChar == "d" then
                out[#out + 1] = "(%d+)"
            elseif nextChar == "%" then
                out[#out + 1] = "%%"
            else
                out[#out + 1] = "%" .. nextChar
            end
            index = index + 2
        else
            if c:match("[%^%$%(%)%.%[%]%*%+%-%?]") then
                out[#out + 1] = "%" .. c
            else
                out[#out + 1] = c
            end
            index = index + 1
        end
    end
    return table.concat(out)
end

local function FormatCompactTemplate(template, ...)
    local args = { ... }
    local count = select("#", ...)
    local ok, result = pcall(function()
        return (template:gsub("%%(%d)", function(indexText)
            local index = tonumber(indexText)
            if index and index >= 1 and index <= count then
                return tostring(args[index] or "")
            end
            return ""
        end))
    end)
    if ok and type(result) == "string" then
        return result
    end
    return template
end

local function BuildCompactRules()
    local rulesByEvent = {}
    local function AddRule(event, globalKey, templateEn, templateZh, option)
        local fmt = _G[globalKey]
        local pattern = CompileChatFormat(fmt)
        if not pattern then
            return
        end
        rulesByEvent[event] = rulesByEvent[event] or {}
        rulesByEvent[event][#rulesByEvent[event] + 1] = {
            pattern = pattern,
            template = ns.T(templateEn, templateZh),
            option = option,
        }
    end

    AddRule("CHAT_MSG_LOOT", "LOOT_ITEM_PUSHED_SELF", "Loot: %1", "拾取：%1", "loot")
    AddRule("CHAT_MSG_LOOT", "LOOT_ITEM_SELF", "Loot: %1", "拾取：%1", "loot")
    AddRule("CHAT_MSG_LOOT", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "Loot: %1x%2", "拾取：%1x%2", "loot")
    AddRule("CHAT_MSG_LOOT", "LOOT_ITEM_SELF_MULTIPLE", "Loot: %1x%2", "拾取：%1x%2", "loot")
    AddRule("CHAT_MSG_LOOT", "CHANGED_OWN_ITEM", "Changed: %1 -> %2", "变更：%1 → %2", "loot")
    AddRule("CHAT_MSG_LOOT", "LOOT_ITEM", "%1 looted: %2", "%1 拾取了：%2", "loot")
    AddRule("CHAT_MSG_LOOT", "LOOT_ITEM_MULTIPLE", "%1 looted: %2x%3", "%1 拾取了：%2x%3", "loot")
    AddRule("CHAT_MSG_MONEY", "YOU_LOOT_MONEY", "Loot: %1", "拾取：%1", "currency")
    AddRule("CHAT_MSG_CURRENCY", "CURRENCY_GAINED", "Loot: %1", "拾取：%1", "currency")
    AddRule("CHAT_MSG_CURRENCY", "CURRENCY_GAINED_MULTIPLE", "Loot: %1x%2", "拾取：%1x%2", "currency")
    AddRule("CHAT_MSG_COMBAT_XP_GAIN", "COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED", "XP: %1", "经验：%1", "xp")
    AddRule("CHAT_MSG_COMBAT_XP_GAIN", "COMBATLOG_XPGAIN_FIRSTPERSON", "XP: %2 from %1", "经验：%2（来自 %1）", "xp")
    AddRule("CHAT_MSG_COMBAT_XP_GAIN", "COMBATLOG_XPGAIN_EXHAUSTION1", "XP: %2 (%3), from %1",
        "经验：%2（%3，来自 %1）", "xp")
    AddRule("CHAT_MSG_COMBAT_XP_GAIN", "COMBATLOG_XPGAIN_QUEST", "XP: %1%2 (%3)", "经验：%1%2（%3）", "xp")
    AddRule("CHAT_MSG_SYSTEM", "ERR_QUEST_REWARD_EXP_I", "XP: %1", "经验：%1", "xp")
    AddRule("CHAT_MSG_SYSTEM", "ERR_QUEST_REWARD_MONEY_S", "Loot: %1", "拾取：%1", "currency")
    AddRule("CHAT_MSG_ACHIEVEMENT", "ACHIEVEMENT_BROADCAST", "%1 earned %2", "%1 获得了成就：%2", "achievement")
    AddRule("CHAT_MSG_GUILD_ACHIEVEMENT", "ACHIEVEMENT_BROADCAST", "%1 earned %2", "%1 获得了成就：%2", "achievement")
    AddRule("CHAT_MSG_WHISPER_INFORM", "CHAT_WHISPER_INFORM_GET", "To %1: ", "对 %1：", "whisper")
    AddRule("CHAT_MSG_BN_WHISPER_INFORM", "CHAT_BN_WHISPER_INFORM_GET", "To %1: ", "对 %1：", "whisper")
    return rulesByEvent
end

local function CreateCompactTransform(ctx)
    local rulesByEvent = BuildCompactRules()
    return function(text, event)
        local rules = rulesByEvent[event]
        if not rules then
            return text
        end
        for _, rule in ipairs(rules) do
            if ctx:GetOption(rule.option) ~= false then
                local captures = { string.match(text, rule.pattern) }
                if captures[1] ~= nil then
                    local replacement = FormatCompactTemplate(rule.template, unpack(captures))
                    local count
                    text, count = text:gsub(rule.pattern, function()
                        return replacement
                    end, 1)
                    if count and count > 0 then
                        return text
                    end
                end
            end
        end
        return text
    end
end

-- Class-colored player names ---------------------------------------------------
local function ClassColorHex(classToken)
    local token = type(classToken) == "string" and string.upper(classToken) or nil
    if not token or token == "" then
        return nil
    end
    local info = RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
    if info then
        if type(info.colorStr) == "string" and #info.colorStr == 8 then
            return info.colorStr
        end
        local r = info.r or info[1]
        local g = info.g or info[2]
        local b = info.b or info[3]
        if type(r) == "number" and type(g) == "number" and type(b) == "number" then
            return string.format("ff%02x%02x%02x",
                math.floor(math.max(0, math.min(1, r)) * 255 + 0.5),
                math.floor(math.max(0, math.min(1, g)) * 255 + 0.5),
                math.floor(math.max(0, math.min(1, b)) * 255 + 0.5))
        end
    end
    if C_ClassColor and type(C_ClassColor.GetClassColor) == "function" then
        local ok, color = pcall(C_ClassColor.GetClassColor, token)
        if ok and type(color) == "table" then
            local r = color.r or color[1]
            local g = color.g or color[2]
            local b = color.b or color[3]
            if type(r) == "number" and type(g) == "number" and type(b) == "number" then
                return string.format("ff%02x%02x%02x",
                    math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
            end
        end
    end
    return nil
end

local function BuildClassMap()
    local map = {}
    local function AddUnit(unit)
        if type(unit) ~= "string" then
            return
        end
        local okExists, exists = pcall(UnitExists, unit)
        if not okExists or not exists then
            return
        end
        local okName, name = pcall(UnitName, unit)
        if not okName then
            return
        end
        name = SafeString(name)
        if not name then
            return
        end
        local r = { pcall(UnitClass, unit) }
        local token = r[1] and (r[3] or r[2]) or nil
        local hex = ClassColorHex(token)
        if hex then
            map[string.lower(name)] = hex
        end
    end
    AddUnit("player")
    AddUnit("target")
    local numMembers = 0
    if type(GetNumGroupMembers) == "function" then
        local ok, value = pcall(GetNumGroupMembers)
        if ok then
            numMembers = tonumber(value) or 0
        end
    end
    if numMembers > 0 then
        local isRaid = false
        if type(IsInRaid) == "function" then
            local ok, value = pcall(IsInRaid)
            isRaid = ok and value and true or false
        end
        local prefix = isRaid and "raid" or "party"
        for index = 1, math.min(numMembers, 40) do
            AddUnit(prefix .. index)
        end
    end
    return map
end

local function CreateClassColorTransform(ctx)
    local classMap = BuildClassMap()
    local function RefreshMap()
        classMap = BuildClassMap()
    end
    ctx:RegisterEvent("PLAYER_ENTERING_WORLD", RefreshMap)
    ctx:RegisterEvent("GROUP_ROSTER_UPDATE", RefreshMap)
    ctx:RegisterEvent("PLAYER_TARGET_CHANGED", RefreshMap)
    return function(text)
        text = text:gsub("(|Hplayer:([^|]+)|h)%[([^%[%]]-)%]|h", function(header, payload, displayName)
            local rawName = payload:match("^([^:]+)") or payload
            local shortName = rawName:match("^([^%-]+)") or rawName
            local hex = classMap[string.lower(shortName)] or classMap[string.lower(rawName)]
            if not hex then
                return header .. "[" .. displayName .. "]|h"
            end
            return header .. "[|c" .. hex .. displayName .. "|r]|h"
        end)
        return text
    end
end

-- Item icons in chat -----------------------------------------------------------
local function GetItemIconID(link)
    if C_Item and type(C_Item.GetItemInfoInstant) == "function" then
        local r = { pcall(C_Item.GetItemInfoInstant, link) }
        if r[1] then
            if type(r[2]) == "table" then
                local info = r[2]
                if type(info.icon) == "number" or type(info.icon) == "string" then
                    return info.icon
                end
            end
            local icon = r[6]
            if type(icon) == "number" or type(icon) == "string" then
                return icon
            end
        end
    end
    return nil
end

local function ItemIconsTransform(text)
    text = text:gsub("(|Hitem:[^|]+|h%[[^|]+%]|h)", function(link)
        local icon = GetItemIconID(link)
        if not icon or (type(icon) == "string" and IsSecretValue(icon)) then
            return link
        end
        return "|T" .. tostring(icon) .. ":TextHeight-1:TextHeight-1:0:-1:64:64:5:59:5:59|t" .. link
    end)
    return text
end

-- Clickable URLs ---------------------------------------------------------------
local URL_PATTERNS = {
    "%f[%S]([\"']?)(%a[%w+.-]+://[^%s\"']+)",
    "%f[%S]([\"']?)(www%.[-%w_%%]+%.(%a%a+)/[^%s\"']+)",
    "%f[%S]([\"']?)(www%.[-%w_%%]+%.(%a%a+))",
}

local function URLsTransform(text)
    if not text:find("%swww%.") and not text:find("://") then
        return text
    end
    for _, pattern in ipairs(URL_PATTERNS) do
        text = text:gsub(pattern, function(quote, url)
            if type(url) ~= "string" or url == "" or url:find("[%|%]]") then
                return nil
            end
            return quote .. "|cff149bfd|Haddon:warbandmateurl:" .. url .. "|h[" .. url .. "]|h|r"
        end)
    end
    return text
end

local function RegisterChatBlockFilter(ctx, events, predicate)
    local add, remove = GetFilterAPI()
    if type(add) ~= "function" then
        return false
    end
    local filter = function(frame, event, ...)
        if not ctx:IsActive() then
            return false
        end
        local text = ...
        if type(text) ~= "string" or IsSecretValue(text) then
            return false
        end
        local ok, block = pcall(predicate, text, event, frame)
        if ok and block then
            return true
        end
        return false, ...
    end
    local registered = {}
    for _, event in ipairs(events) do
        local ok = pcall(add, event, filter)
        if ok then
            registered[#registered + 1] = event
        end
    end
    ctx:AddCleanup(function()
        if type(remove) ~= "function" then
            return
        end
        for _, event in ipairs(registered) do
            pcall(remove, event, filter)
        end
    end)
    return #registered > 0
end

local function EscapePattern(text)
    return (tostring(text or ""):gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"))
end

local function MatchesDuelTemplate(message, template, firstPattern, secondPattern)
    local pattern = template:gsub("%%1%$s", function() return firstPattern end)
    pattern = pattern:gsub("%%2%$s", function() return secondPattern end)
    local ok, matched = pcall(string.match, message, pattern)
    return ok and matched ~= nil
end

local function DuelMessageAboutPlayer(message, template, charName, fullName)
    for _, value in ipairs({ charName, fullName }) do
        if type(value) == "string" and value ~= "" then
            local escaped = EscapePattern(value)
            if MatchesDuelTemplate(message, template, escaped, ".+")
                or MatchesDuelTemplate(message, template, ".+", escaped) then
                return true
            end
        end
    end
    return false
end

local function CreateSocialShieldHandlers(ctx)
    local function Hidden(which)
        if type(StaticPopup_Hide) == "function" then
            pcall(StaticPopup_Hide, which)
        end
    end
    local function OnDuelRequested()
        if not ctx:GetOption("blockDuels") then
            return
        end
        if type(CancelDuel) == "function" then
            pcall(CancelDuel)
        end
        Hidden("DUEL_REQUESTED")
    end
    local function OnPetDuelRequested()
        if not ctx:GetOption("blockPetDuels") then
            return
        end
        if C_PetBattles and type(C_PetBattles.CancelPVPDuel) == "function" then
            pcall(C_PetBattles.CancelPVPDuel)
        end
        Hidden("PET_BATTLE_PVP_DUEL_REQUESTED")
    end
    local function OnPartyInviteRequested()
        if not ctx:GetOption("blockPartyInvites") then
            return
        end
        if type(DeclineGroup) == "function" then
            pcall(DeclineGroup)
        elseif C_PartyInfo and type(C_PartyInfo.DeclineInvite) == "function" then
            pcall(C_PartyInfo.DeclineInvite)
        end
        Hidden("PARTY_INVITE")
        Hidden("PARTY_INVITE_XREALM")
        if _G.LFGInvitePopup and type(StaticPopupSpecial_Hide) == "function" then
            pcall(StaticPopupSpecial_Hide, _G.LFGInvitePopup)
        end
    end
    local function OnGroupInviteConfirmation()
        if not ctx:GetOption("blockRequestedInvites") then
            return
        end
        if not (type(StaticPopup_FindVisible) == "function" and type(RespondToInviteConfirmation) == "function") then
            return
        end
        local popup = StaticPopup_FindVisible("GROUP_INVITE_CONFIRMATION")
        if not (popup and popup.data) then
            return
        end
        if canaccessvalue and not canaccessvalue(popup.data) then
            return
        end
        pcall(RespondToInviteConfirmation, popup.data, false)
        Hidden("GROUP_INVITE_CONFIRMATION")
    end
    local function DeclineFriendRequests()
        if not ctx:GetOption("blockFriendRequests") then
            return
        end
        if not (type(BNGetNumFriendInvites) == "function" and C_BattleNet
            and type(C_BattleNet.GetFriendInviteInfo) == "function"
            and type(BNDeclineFriendInvite) == "function") then
            return
        end
        local okCount, count = pcall(BNGetNumFriendInvites)
        if not okCount or type(count) ~= "number" then
            return
        end
        for index = count, 1, -1 do
            local okInfo, info = pcall(C_BattleNet.GetFriendInviteInfo, index)
            if okInfo and type(info) == "table" and info.inviteID then
                pcall(BNDeclineFriendInvite, info.inviteID)
            end
        end
    end
    local function OnSharedQuest()
        if not ctx:GetOption("blockSharedQuests") then
            return
        end
        if not (type(DeclineQuest) == "function" and type(UnitName) == "function"
            and type(UnitIsPlayer) == "function") then
            return
        end
        local okName, npcName, npcRealm = pcall(UnitName, "questnpc")
        if not okName or type(npcName) ~= "string" or npcName == "" or IsSecretValue(npcName) then
            return
        end
        if npcRealm ~= nil and (type(npcRealm) ~= "string" or IsSecretValue(npcRealm)) then
            return
        end
        local fullName = (type(npcRealm) == "string" and npcRealm ~= "") and (npcName .. "-" .. npcRealm) or npcName
        local okPlayer, isPlayer = pcall(UnitIsPlayer, fullName)
        if not okPlayer or not isPlayer then
            return
        end
        pcall(DeclineQuest)
    end
    return OnDuelRequested, OnPetDuelRequested, OnPartyInviteRequested,
        OnGroupInviteConfirmation, DeclineFriendRequests, OnSharedQuest
end

local SPAM_FILTER_EVENTS = {
    "CHAT_MSG_SAY",
    "CHAT_MSG_PARTY",
    "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID",
    "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_INSTANCE_CHAT",
    "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_EMOTE",
    "CHAT_MSG_YELL",
    "CHAT_MSG_SYSTEM",
}

local function CreateSpamPredicate(ctx)
    return function(message, event)
        if event == "CHAT_MSG_SYSTEM" then
            if ctx:GetOption("blockDuelSpam") then
                local charName = (type(UnitName) == "function" and UnitName("player")) or ""
                local realm = (type(GetNormalizedRealmName) == "function" and GetNormalizedRealmName()) or ""
                local fullName = (charName ~= "" and realm ~= "") and (charName .. "-" .. realm) or charName
                for _, template in ipairs({
                    _G.DUEL_WINNER_KNOCKOUT or "",
                    _G.DUEL_WINNER_RETREAT or "",
                }) do
                    if type(template) == "string" and template ~= "" then
                        local generic = template:gsub("%%1%$s", function() return ".+" end)
                        generic = generic:gsub("%%2%$s", function() return ".+" end)
                        local ok, matched = pcall(string.match, message, generic)
                        if ok and matched ~= nil then
                            if not DuelMessageAboutPlayer(message, template, charName, fullName) then
                                return true
                            end
                        end
                    end
                end
            end
            if ctx:GetOption("blockDrunkenSpam") then
                for index = 1, 4 do
                    for _, prefix in ipairs({ "DRUNK_MESSAGE_ITEM_OTHER", "DRUNK_MESSAGE_OTHER" }) do
                        local template = _G[prefix .. index]
                        if type(template) == "string" and template ~= "" then
                            local pattern = template:gsub("%%s", function() return ".+" end)
                            local ok, matched = pcall(string.match, message, pattern)
                            if ok and matched ~= nil then
                                return true
                            end
                        end
                    end
                end
            end
            return false
        end
        if ctx:GetOption("blockSpellLinks") and type(UnitAffectingCombat) == "function" then
            local ok, inCombat = pcall(UnitAffectingCombat, "player")
            if ok and inCombat and message:find("|Hspell", 1, true) then
                return true
            end
        end
        return false
    end
end

WarbandMateAPI:DefineModule({
    id = "chat",
    api = 1,
    title = ns.T("Chat & Social", "聊天与社交"),
    description = ns.T("Chat timestamps, chat history, input history and message formatting tools.",
        "聊天时间戳、聊天记录、输入历史与消息美化工具。"),
    category = "social",
    order = 10,
    keywords = {
        "chat", "social", "timestamp", "history", "copy", "command", "url", "icon",
        "聊天", "社交", "时间戳", "记录", "复制", "历史", "频道", "美化",
    },
    owns = {},
    features = {
        {
            id = "chat.timestamps",
            group = ns.T("Chat", "聊天"),
            order = 10,
            name = ns.T("Chat Timestamps", "聊天时间戳"),
            description = ns.T("Show timestamps in chat and restore the previous game setting when disabled.",
                "在聊天消息前显示时间戳，关闭时恢复原来的游戏设置。"),
            default = false,
            keywords = { "chat", "timestamp", "time", "聊天", "时间戳" },
            options = {
                {
                    key = "mode",
                    type = "select",
                    default = "all",
                    name = ns.T("Display Scope", "显示范围"),
                    description = ns.T("Choose which chat windows show timestamps.", "选择为全部聊天窗口或当前聊天窗口显示时间戳。"),
                    choices = {
                        { value = "all", label = ns.T("All chat windows", "全部聊天窗口") },
                        { value = "current", label = ns.T("Current chat window", "当前聊天窗口") },
                    },
                },
                {
                    key = "format",
                    type = "select",
                    default = "default",
                    name = ns.T("Timestamp Format", "时间戳格式"),
                    description = ns.T("Choose the timestamp format. Game default follows the display scope setting.",
                        "选择时间戳格式；“游戏默认”使用时遵循显示范围设置。"),
                    choices = {
                        { value = "default", label = ns.T("Game default", "游戏默认") },
                        { value = "%H:%M", label = ns.T("24-hour (%H:%M)", "24 小时制（%H:%M）") },
                        { value = "%I:%M %p", label = ns.T("12-hour (%I:%M %p)", "12 小时制（%I:%M %p）") },
                        { value = "%H:%M:%S", label = ns.T("With seconds (%H:%M:%S)", "带秒（%H:%M:%S）") },
                    },
                },
            },
            activate = function(ctx)
                ctx._previousShowTimestamps = GetCVarSafe("showTimestamps")
                ApplyTimestampsOptions(ctx)
            end,
            applyOption = function(ctx, key, value)
                ApplyTimestampsOptions(ctx)
            end,
            deactivate = function(ctx)
                local previous = ctx._previousShowTimestamps
                if type(previous) ~= "string" or previous == "" then
                    previous = "none"
                end
                SetTimestampsValue(previous)
                ctx._previousShowTimestamps = nil
            end,
        },
        {
            id = "chat.copy",
            group = ns.T("Chat", "聊天"),
            order = 20,
            name = ns.T("Copy Recent Chat", "复制最近聊天"),
            description = ns.T("Record recent chat messages. Use /wm chatcopy to open a copy window.",
                "记录最近的聊天消息，可通过 /wm chatcopy 打开复制窗口。"),
            default = false,
            keywords = { "chat", "copy", "log", "聊天", "复制", "记录" },
            options = {
                {
                    key = "count",
                    type = "slider",
                    default = 50,
                    min = 20,
                    max = 200,
                    step = 10,
                    name = ns.T("Messages to Copy", "复制消息条数"),
                    description = ns.T("Number of recent messages included in the copy window.", "复制窗口中包含的最近消息条数。"),
                    formatter = function(value)
                        return string.format(ns.T("%d messages", "%d 条"), math.floor(tonumber(value) or 50))
                    end,
                },
                {
                    key = "timestamps",
                    type = "boolean",
                    default = true,
                    name = ns.T("Include Timestamps", "包含时间戳"),
                    description = ns.T("Add message times to copied chat text.", "在复制的聊天文本中包含消息时间。"),
                },
            },
            activate = function(ctx)
                RegisterChatRecorder(ctx, "chatLog", 200)
            end,
        },
        {
            id = "chat.restore",
            group = ns.T("Chat", "聊天"),
            order = 30,
            name = ns.T("Save Chat History", "保存聊天记录"),
            description = ns.T("Keep the last 100 chat messages in saved variables. Use /wm chathistory to view and copy them after a reload.",
                "在存档中保留最近 100 条聊天消息，重载后可通过 /wm chathistory 查看并复制。"),
            default = false,
            keywords = { "chat", "history", "restore", "聊天", "记录", "恢复" },
            activate = function(ctx)
                RegisterChatRecorder(ctx, "history", 100)
            end,
        },
        {
            id = "chat.commandHistory",
            group = ns.T("Chat", "聊天"),
            order = 40,
            name = ns.T("Chat Input History", "聊天输入历史"),
            description = ns.T("Browse previously sent chat messages with the Up and Down arrow keys in the chat edit box.",
                "在聊天输入框中按上下方向键浏览之前发送的聊天内容。"),
            default = false,
            keywords = { "chat", "history", "input", "arrow", "聊天", "输入", "历史", "命令" },
            options = {
                {
                    key = "limit",
                    type = "slider",
                    default = 200,
                    min = 20,
                    max = 300,
                    step = 10,
                    name = ns.T("History Limit", "历史条数上限"),
                    description = ns.T("Maximum number of chat inputs remembered per character.", "每个角色最多记住的聊天输入条数。"),
                    formatter = function(value)
                        return string.format(ns.T("%d entries", "%d 条"), math.floor(tonumber(value) or 200))
                    end,
                },
            },
            activate = function(ctx)
                local data = GetChatData()
                if not data then
                    return
                end
                data.commandHistory = type(data.commandHistory) == "table" and data.commandHistory or {}
                local charKey = ns:CurrentCharacterKey() or "player"
                local lines = data.commandHistory[charKey]
                if type(lines) ~= "table" then
                    lines = {}
                    data.commandHistory[charKey] = lines
                end
                local limit = tonumber(ctx:GetOption("limit")) or 200
                while #lines > limit do
                    table.remove(lines, 1)
                end
                commandHistoryState.ctx = ctx
                commandHistoryState.lines = lines
                commandHistoryState.charKey = charKey
                commandHistoryState.index = #lines + 1
                commandHistoryState.top = nil
                EnsureCommandHistoryHooks()
                ctx:AddCleanup(function()
                    local currentData = GetChatData()
                    if currentData and currentData.commandHistory and commandHistoryState.charKey then
                        currentData.commandHistory[commandHistoryState.charKey] = commandHistoryState.lines
                    end
                    if commandHistoryState.ctx == ctx then
                        commandHistoryState.ctx = nil
                        commandHistoryState.lines = nil
                        commandHistoryState.charKey = nil
                        commandHistoryState.top = nil
                    end
                end)
            end,
        },
        {
            id = "chat.keepEditBox",
            group = ns.T("Chat", "聊天"),
            order = 50,
            name = ns.T("Keep Edit Box Visible", "保持编辑框显示"),
            description = ns.T("Keep the chat input box visible after sending a message or closing it.",
                "发送消息或关闭聊天输入框后仍保持其显示。"),
            default = false,
            keywords = { "chat", "edit", "box", "input", "聊天", "输入框", "显示" },
            activate = function(ctx)
                local function KeepVisible(editBox)
                    if not ctx:IsActive() then
                        return
                    end
                    local target = editBox or _G.ChatFrame1EditBox
                    if target == nil then
                        target = _G.ChatFrame1EditBox
                    end
                    if target and target == _G.ChatFrame1EditBox then
                        if target.Show then
                            pcall(target.Show, target)
                        end
                        if target.SetAlpha then
                            pcall(target.SetAlpha, target, 1)
                        end
                    end
                end
                ctx:HookGlobal("ChatEdit_DeactivateChat", KeepVisible)
                HookMethod(ctx, ChatFrameUtil, "DeactivateChat", KeepVisible)
                local function ShowActive(editBox)
                    if not ctx:IsActive() then
                        return
                    end
                    local target = editBox or _G.ChatFrame1EditBox
                    if target and target.Show then
                        pcall(target.Show, target)
                    end
                end
                ctx:HookGlobal("ChatEdit_ActivateChat", ShowActive)
                HookMethod(ctx, ChatFrameUtil, "ActivateChat", ShowActive)
            end,
        },
        {
            id = "chat.shortChannels",
            group = ns.T("Messages", "消息"),
            order = 60,
            name = ns.T("Short Channel Tags", "精简频道前缀"),
            description = ns.T("Replace long channel prefixes with compact tags such as [G] or [P].",
                "把冗长的频道前缀替换为 [会]、[队] 等简短标记。"),
            default = false,
            keywords = { "chat", "channel", "short", "tag", "频道", "简称", "前缀" },
            activate = function(ctx)
                RegisterChatFilter(ctx, ALL_CHAT_FILTER_EVENTS, ShortenChannelsTransform)
            end,
        },
        {
            id = "chat.compactText",
            group = ns.T("Messages", "消息"),
            order = 70,
            name = ns.T("Compact System Messages", "精简提示文本"),
            description = ns.T("Shorten long loot, experience, achievement and whisper messages.",
                "将冗长的拾取、经验、成就与密语提示压缩为短句。"),
            default = false,
            keywords = { "chat", "compact", "loot", "xp", "whisper", "精简", "提示", "拾取", "经验" },
            options = {
                {
                    key = "loot",
                    type = "boolean",
                    default = true,
                    name = ns.T("Loot messages", "拾取消息"),
                    description = ns.T("Shorten loot messages.", "精简拾取提示。"),
                },
                {
                    key = "currency",
                    type = "boolean",
                    default = true,
                    name = ns.T("Currency messages", "货币消息"),
                    description = ns.T("Shorten money and currency messages.", "精简金币与货币提示。"),
                },
                {
                    key = "xp",
                    type = "boolean",
                    default = true,
                    name = ns.T("Experience messages", "经验消息"),
                    description = ns.T("Shorten experience gain messages.", "精简经验获取提示。"),
                },
                {
                    key = "whisper",
                    type = "boolean",
                    default = true,
                    name = ns.T("Whisper messages", "密语消息"),
                    description = ns.T("Shorten outgoing whisper prefixes.", "精简发送密语的前缀。"),
                },
                {
                    key = "achievement",
                    type = "boolean",
                    default = true,
                    name = ns.T("Achievement messages", "成就消息"),
                    description = ns.T("Shorten achievement broadcast messages.", "精简成就广播提示。"),
                },
            },
            activate = function(ctx)
                RegisterChatFilter(ctx, ALL_CHAT_FILTER_EVENTS, CreateCompactTransform(ctx))
            end,
        },
        {
            id = "chat.classColors",
            group = ns.T("Messages", "消息"),
            order = 80,
            name = ns.T("Class-Color Player Names", "玩家名职业着色"),
            description = ns.T("Color player name links with their class color for known players and group members.",
                "为已知玩家与队伍成员的玩家名链接按职业颜色着色。"),
            default = false,
            keywords = { "chat", "class", "color", "player", "聊天", "职业", "着色" },
            activate = function(ctx)
                RegisterChatFilter(ctx, ALL_CHAT_FILTER_EVENTS, CreateClassColorTransform(ctx))
            end,
        },
        {
            id = "chat.itemIcons",
            group = ns.T("Messages", "消息"),
            order = 90,
            name = ns.T("Item Icons in Chat", "消息物品图标"),
            description = ns.T("Show a small inline item icon before item links in chat messages.",
                "在聊天消息中的物品链接前显示一个小图标。"),
            default = false,
            keywords = { "chat", "item", "icon", "link", "聊天", "物品", "图标" },
            activate = function(ctx)
                RegisterChatFilter(ctx, ALL_CHAT_FILTER_EVENTS, ItemIconsTransform)
            end,
        },
        {
            id = "chat.linkUrls",
            group = ns.T("Messages", "消息"),
            order = 100,
            name = ns.T("Clickable URLs", "可点击网址"),
            description = ns.T("Turn web addresses in chat into links that open a copy dialog when clicked.",
                "将聊天中的网址转换为可点击链接，点击后打开复制窗口。"),
            default = false,
            keywords = { "chat", "url", "link", "copy", "聊天", "网址", "链接", "复制" },
            activate = function(ctx)
                RegisterChatFilter(ctx, ALL_CHAT_FILTER_EVENTS, URLsTransform)
                ctx:HookGlobal("SetItemRef", function(link)
                    local url = type(link) == "string" and link:match("^addon:warbandmateurl:(.+)$") or nil
                    if url and ns.UI and ns.UI.ShowCopyDialog then
                        ns.UI:ShowCopyDialog(url)
                    end
                end)
            end,
        },
        {
            id = "chat.whisper",
            group = ns.T("Chat", "聊天"),
            order = 110,
            name = ns.T("Whisper Alert", "密语提示音"),
            description = ns.T("Play the whisper sound when a whisper arrives.", "收到密语时播放提示音。"),
            default = false,
            keywords = { "chat", "whisper", "sound", "聊天", "密语", "提示音" },
            activate = function(ctx)
                local function OnWhisper()
                    if not ctx:IsActive() then
                        return
                    end
                    local sound = (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081
                    if type(PlaySound) == "function" then
                        pcall(PlaySound, sound)
                    end
                end
                ctx:RegisterEvent("CHAT_MSG_WHISPER", OnWhisper)
                ctx:RegisterEvent("CHAT_MSG_BN_WHISPER", OnWhisper)
            end,
        },
        {
            id = "chat.socialShield",
            group = ns.T("Filters", "过滤"),
            order = 120,
            name = ns.T("Block Unwanted Invitations", "拦截多余邀请"),
            description = ns.T("Automatically decline selected social requests such as duels, party invites and shared quests.", "自动拒绝所选的社交请求，例如决斗、队伍邀请与共享任务。"),
            default = false,
            keywords = { "chat", "social", "duel", "invite", "quest", "社交", "决斗", "邀请", "拒绝" },
            options = {
                {
                    key = "blockDuels",
                    type = "boolean",
                    default = true,
                    name = ns.T("Block Duels", "拦截决斗邀请"),
                    description = ns.T("Automatically decline incoming duel challenges.", "自动拒绝收到的决斗挑战。"),
                },
                {
                    key = "blockPetDuels",
                    type = "boolean",
                    default = true,
                    name = ns.T("Block Pet Battle Duels", "拦截宠物对战邀请"),
                    description = ns.T("Automatically decline incoming pet battle duel requests.", "自动拒绝收到的宠物对战决斗请求。"),
                },
                {
                    key = "blockPartyInvites",
                    type = "boolean",
                    default = true,
                    name = ns.T("Block Party Invites", "拦截队伍邀请"),
                    description = ns.T("Automatically decline party invitations.", "自动拒绝队伍邀请。"),
                },
                {
                    key = "blockRequestedInvites",
                    type = "boolean",
                    default = true,
                    name = ns.T("Block Invite Confirmations", "拦截确认式邀请"),
                    description = ns.T("Automatically decline group invite confirmation prompts.", "自动拒绝需要确认的队伍邀请提示。"),
                },
                {
                    key = "blockFriendRequests",
                    type = "boolean",
                    default = true,
                    name = ns.T("Decline Friend Requests", "自动拒绝好友请求"),
                    description = ns.T("Automatically decline Battle.net friend requests.", "自动拒绝战网好友请求。"),
                },
                {
                    key = "blockSharedQuests",
                    type = "boolean",
                    default = true,
                    name = ns.T("Block Shared Quests", "拦截共享任务"),
                    description = ns.T("Automatically decline quests shared by other players.", "自动拒绝其他玩家共享的任务。"),
                },
            },
            activate = function(ctx)
                local OnDuelRequested, OnPetDuelRequested, OnPartyInviteRequested,
                    OnGroupInviteConfirmation, DeclineFriendRequests, OnSharedQuest =
                    CreateSocialShieldHandlers(ctx)
                ctx:RegisterEvent("DUEL_REQUESTED", OnDuelRequested)
                ctx:RegisterEvent("PET_BATTLE_PVP_DUEL_REQUESTED", OnPetDuelRequested)
                ctx:RegisterEvent("PARTY_INVITE_REQUEST", OnPartyInviteRequested)
                ctx:RegisterEvent("GROUP_INVITE_CONFIRMATION", OnGroupInviteConfirmation)
                ctx:RegisterEvent("BN_FRIEND_INVITE_ADDED", DeclineFriendRequests)
                ctx:RegisterEvent("QUEST_DETAIL", OnSharedQuest)
                DeclineFriendRequests()
            end,
        },
        {
            id = "chat.spamFilter",
            group = ns.T("Filters", "过滤"),
            order = 130,
            name = ns.T("Chat Spam Filter", "聊天垃圾消息过滤"),
            description = ns.T("Filter noisy chat messages such as combat spell links, drunken text and duel results.", "过滤战斗中的法术链接、醉酒刷屏与决斗结果等杂项聊天消息。"),
            default = false,
            keywords = { "chat", "spam", "filter", "duel", "drunk", "过滤", "垃圾", "刷屏", "决斗" },
            options = {
                {
                    key = "blockSpellLinks",
                    type = "boolean",
                    default = true,
                    name = ns.T("Block Spell Links in Combat", "战斗中屏蔽法术链接"),
                    description = ns.T("Hide channel messages containing spell links while you are in combat.", "战斗中屏蔽包含法术链接的频道消息。"),
                },
                {
                    key = "blockDrunkenSpam",
                    type = "boolean",
                    default = true,
                    name = ns.T("Block Drunken Spam", "屏蔽醉酒刷屏"),
                    description = ns.T("Hide system messages about other characters being drunk.", "屏蔽其他角色醉酒相关的系统消息。"),
                },
                {
                    key = "blockDuelSpam",
                    type = "boolean",
                    default = true,
                    name = ns.T("Block Duel Spam", "屏蔽决斗刷屏"),
                    description = ns.T("Hide duel victory and retreat messages that do not involve your character.", "屏蔽与本角色无关的决斗胜利/撤退消息。"),
                },
            },
            activate = function(ctx)
                RegisterChatBlockFilter(ctx, SPAM_FILTER_EVENTS, CreateSpamPredicate(ctx))
            end,
        },
        {
            id = "chat.noFade",
            group = ns.T("Chat", "聊天"),
            order = 140,
            name = ns.T("Keep Chat Visible", "保持聊天可见"),
            description = ns.T("Disable chat fading so older messages stay fully visible.", "关闭聊天淡出，让较早的消息保持完全可见。"),
            default = false,
            keywords = { "chat", "fade", "visible", "聊天", "淡出", "可见" },
            activate = function(ctx)
                local previous = {}
                local function Apply()
                    for index = 1, 50 do
                        local frame = _G["ChatFrame" .. index]
                        if frame and type(frame.SetFading) == "function" then
                            if previous[frame] == nil then
                                local ok, value = pcall(frame.GetFading, frame)
                                if ok and type(value) == "boolean" then
                                    previous[frame] = value
                                end
                            end
                            pcall(frame.SetFading, frame, false)
                        end
                    end
                end
                Apply()
                ctx:HookGlobal("FCF_OpenTemporaryWindow", function()
                    if not ctx:IsActive() then
                        return
                    end
                    local frame = type(FCF_GetCurrentChatFrame) == "function" and FCF_GetCurrentChatFrame() or nil
                    if frame and type(frame.SetFading) == "function" then
                        pcall(frame.SetFading, frame, false)
                    end
                end)
                ctx:AddCleanup(function()
                    for frame, value in pairs(previous) do
                        if type(frame.SetFading) == "function" then
                            pcall(frame.SetFading, frame, value)
                        end
                    end
                end)
            end,
        },
        {
            id = "chat.arrowKeys",
            group = ns.T("Chat", "聊天"),
            order = 150,
            name = ns.T("Arrow Keys in Chat", "聊天方向键移动光标"),
            description = ns.T("Use the arrow keys to move the text cursor in chat without holding Alt.", "在聊天输入框中使用方向键移动光标，无需按住 Alt。"),
            default = false,
            keywords = { "chat", "arrow", "cursor", "input", "聊天", "方向键", "光标" },
            activate = function(ctx)
                local previous = {}
                local function ApplyToEdit(edit)
                    if edit and type(edit.SetAltArrowKeyMode) == "function" then
                        if previous[edit] == nil then
                            local ok, value = pcall(edit.GetAltArrowKeyMode, edit)
                            if ok and type(value) == "boolean" then
                                previous[edit] = value
                            end
                        end
                        pcall(edit.SetAltArrowKeyMode, edit, false)
                    end
                end
                local function Apply()
                    for index = 1, 50 do
                        ApplyToEdit(_G["ChatFrame" .. index .. "EditBox"])
                    end
                end
                Apply()
                ctx:HookGlobal("FCF_OpenTemporaryWindow", function()
                    if not ctx:IsActive() then
                        return
                    end
                    local frame = type(FCF_GetCurrentChatFrame) == "function" and FCF_GetCurrentChatFrame() or nil
                    local name = frame and type(frame.GetName) == "function" and frame:GetName() or nil
                    local edit = name and _G[name .. "EditBox"] or nil
                    ApplyToEdit(edit)
                end)
                ctx:AddCleanup(function()
                    for edit, value in pairs(previous) do
                        if type(edit.SetAltArrowKeyMode) == "function" then
                            pcall(edit.SetAltArrowKeyMode, edit, value)
                        end
                    end
                end)
            end,
        },
    },
    commands = {
        {
            id = "chatcopy",
            usage = "/wm chatcopy",
            help = ns.T("Open a copy window with recent recorded chat messages.", "打开最近聊天记录的复制窗口。"),
            run = function()
                CopyChatLog()
            end,
        },
        {
            id = "chathistory",
            usage = "/wm chathistory",
            help = ns.T("Open a copy window with saved chat history.", "打开已保存聊天记录的复制窗口。"),
            run = function()
                CopyChatHistory()
            end,
        },
    },
})
