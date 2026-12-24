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
    if type(value) ~= "string" then
        return nil
    end
    if IsSecretValue(value) then
        return nil
    end
    if value == "" then
        return nil
    end
    return value
end

local function SafeBoolCall(fn, ...)
    if type(fn) ~= "function" then
        return false
    end
    local ok, value = pcall(fn, ...)
    return ok and value == true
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

-- showTimestamps is a strftime format string or "none"; legacy all/current
-- values are not valid CVar values and render literally as a prefix.
local TIMESTAMP_FORMATS = {
    ["%H:%M"] = true,
    ["%I:%M %p"] = true,
    ["%H:%M:%S"] = true,
}

local function NormalizeTimestampFormat(value)
    if type(value) == "string" and TIMESTAMP_FORMATS[value] then
        return value
    end
    return "%H:%M"
end

local function NormalizePreviousTimestamp(value)
    if type(value) ~= "string" or value == "" then
        return "none"
    end
    if value == "all" or value == "current" or value == "default" then
        return "none"
    end
    return value
end

local function ApplyTimestampsOptions(ctx)
    SetTimestampsValue(NormalizeTimestampFormat(ctx:GetOption("format")))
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
        if IsInChatLockdown() then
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
        if SafeBoolCall(IsAltKeyDown) or SafeBoolCall(IsControlKeyDown)
            or SafeBoolCall(IsShiftKeyDown) then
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

-- Quick chat channel switching -----------------------------------------------

local QUICK_CHAT_ORDER = {
    "SAY", "PARTY", "RAID", "INSTANCE_CHAT", "GUILD", "OFFICER", "YELL", "WHISPER",
}

local quickModeState = {
    ctx = nil,
    hooked = setmetatable({}, { __mode = "k" }),
}

local function GetGuildOfficer()
    if C_GuildInfo and type(C_GuildInfo.IsGuildOfficer) == "function" then
        local ok, isOfficer = pcall(C_GuildInfo.IsGuildOfficer)
        if ok then
            return isOfficer == true
        end
    end
    return true
end

local function GetWhisperTargetName()
    if type(UnitExists) ~= "function" or type(UnitName) ~= "function" then
        return nil
    end
    if not SafeBoolCall(UnitExists, "target") then
        return nil
    end
    if type(UnitIsPlayer) == "function" and not SafeBoolCall(UnitIsPlayer, "target") then
        return nil
    end
    local ok, name = pcall(UnitName, "target")
    if not ok then
        return nil
    end
    name = SafeString(name)
    if not name or name == "" then
        return nil
    end
    return name
end

local function IsQuickModeAvailable(mode)
    if mode == "SAY" or mode == "YELL" then
        return true
    elseif mode == "PARTY" then
        local home = rawget(_G, "LE_PARTY_CATEGORY_HOME")
        if home ~= nil then
            return SafeBoolCall(IsInGroup, home) and not SafeBoolCall(IsInRaid, home)
        end
        return SafeBoolCall(IsInGroup) and not SafeBoolCall(IsInRaid)
    elseif mode == "RAID" then
        if type(IsInRaid) ~= "function" then
            return false
        end
        local home = rawget(_G, "LE_PARTY_CATEGORY_HOME")
        if home ~= nil then
            return SafeBoolCall(IsInRaid, home)
        end
        return SafeBoolCall(IsInRaid)
    elseif mode == "INSTANCE_CHAT" then
        local instanceCategory = rawget(_G, "LE_PARTY_CATEGORY_INSTANCE")
        if instanceCategory ~= nil then
            return SafeBoolCall(IsInGroup, instanceCategory)
        end
        return false
    elseif mode == "GUILD" then
        return SafeBoolCall(IsInGuild)
    elseif mode == "OFFICER" then
        return SafeBoolCall(IsInGuild) and GetGuildOfficer()
    elseif mode == "WHISPER" then
        return GetWhisperTargetName() ~= nil
    end
    return false
end

local function GetAvailableQuickModes()
    local modes = {}
    for _, mode in ipairs(QUICK_CHAT_ORDER) do
        if IsQuickModeAvailable(mode) then
            modes[#modes + 1] = mode
        end
    end
    return modes
end

local function GetEditChatType(editBox)
    if not editBox then
        return "SAY"
    end
    if type(editBox.GetChatType) == "function" then
        local ok, mode = pcall(editBox.GetChatType, editBox)
        if ok and type(mode) == "string" and mode ~= "" and not IsSecretValue(mode) then
            return mode
        end
    end
    if type(editBox.GetAttribute) == "function" then
        local ok, mode = pcall(editBox.GetAttribute, editBox, "chatType")
        if ok and type(mode) == "string" and mode ~= "" and not IsSecretValue(mode) then
            return mode
        end
    end
    return "SAY"
end

local function ApplyQuickMode(editBox, mode, whisperTarget)
    if mode == "WHISPER" then
        whisperTarget = whisperTarget or GetWhisperTargetName()
        if not whisperTarget then
            return false
        end
    else
        whisperTarget = nil
    end
    if type(editBox.SetTellTarget) == "function" then
        pcall(editBox.SetTellTarget, editBox, whisperTarget)
    elseif type(editBox.SetAttribute) == "function" then
        pcall(editBox.SetAttribute, editBox, "tellTarget", whisperTarget)
    end
    if type(editBox.SetChatType) == "function" then
        pcall(editBox.SetChatType, editBox, mode)
    elseif type(editBox.SetAttribute) == "function" then
        pcall(editBox.SetAttribute, editBox, "chatType", mode)
    end
    if type(editBox.SetStickyType) == "function" then
        pcall(editBox.SetStickyType, editBox, mode)
    elseif type(editBox.SetAttribute) == "function" then
        pcall(editBox.SetAttribute, editBox, "stickyType", mode)
    end
    if type(editBox.UpdateHeader) == "function" then
        pcall(editBox.UpdateHeader, editBox)
    elseif type(ChatEdit_UpdateHeader) == "function" then
        pcall(ChatEdit_UpdateHeader, editBox)
    end
    return true
end

local function CycleQuickMode(editBox, delta)
    local modes = GetAvailableQuickModes()
    if #modes == 0 then
        return false
    end
    local current = GetEditChatType(editBox)
    local index
    for position, mode in ipairs(modes) do
        if mode == current then
            index = position
            break
        end
    end
    if not index then
        index = delta > 0 and 0 or (#modes + 1)
    end
    local nextIndex = ((index - 1 + delta) % #modes) + 1
    return ApplyQuickMode(editBox, modes[nextIndex])
end

local function IsQuickModeModifierDown(modifier)
    if modifier == "ctrl" then
        return SafeBoolCall(IsControlKeyDown) or SafeBoolCall(IsRightControlKeyDown)
    elseif modifier == "shift" then
        return SafeBoolCall(IsShiftKeyDown) or SafeBoolCall(IsRightShiftKeyDown)
    end
    return SafeBoolCall(IsAltKeyDown) or SafeBoolCall(IsRightAltKeyDown)
end

local function EnsureQuickModeHooks(ctx)
    quickModeState.ctx = ctx
    local hooked = quickModeState.hooked
    local function HookEditBox(editBox)
        if not editBox or hooked[editBox] or type(editBox.HookScript) ~= "function" then
            return
        end
        hooked[editBox] = true
        editBox:HookScript("OnKeyDown", function(self, key)
            local state = quickModeState
            if not state.ctx or not state.ctx:IsActive() then
                return
            end
            if key ~= "UP" and key ~= "DOWN" then
                return
            end
            if IsInChatLockdown() then
                return
            end
            local modifier = state.ctx:GetOption("modifier") or "alt"
            if not IsQuickModeModifierDown(modifier) then
                return
            end
            CycleQuickMode(self, key == "UP" and 1 or -1)
        end)
    end

    for index = 1, 50 do
        HookEditBox(_G["ChatFrame" .. index .. "EditBox"])
    end
    if type(ctx.HookGlobal) == "function" then
        ctx:HookGlobal("FCF_OpenTemporaryWindow", function()
            if not ctx:IsActive() then
                return
            end
            local frame = type(FCF_GetCurrentChatFrame) == "function"
                and FCF_GetCurrentChatFrame() or nil
            local name = frame and type(frame.GetName) == "function" and frame:GetName() or nil
            HookEditBox(name and _G[name .. "EditBox"] or nil)
        end)
    end
    ctx:AddCleanup(function()
        if quickModeState.ctx == ctx then
            quickModeState.ctx = nil
        end
    end)
end

local GROUP_DISPLAY = ns.T("Display", "显示")
local GROUP_MESSAGES = ns.T("Message Enhancements", "消息增强")
local GROUP_INPUT = ns.T("Input & Quick Mode", "输入与快速频道")

local ok, err = WarbandMateAPI:DefineModule({
    id = "chat",
    api = 1,
    title = ns.T("Chat", "聊天"),
    description = ns.T("Quick channel switching, timestamps, chat log copy, input history and message enhancements.",
        "聊天频道快速切换、时间戳、聊天记录复制、输入历史与消息增强。"),
    category = "interface",
    group = "chat",
    order = 10,
    keywords = {
        "chat", "timestamp", "history", "copy", "quick", "channel", "input", "url", "icon",
        "聊天", "时间戳", "记录", "复制", "历史", "频道", "快速", "输入", "美化", "防护",
    },
    owns = {},
    features = {
        {
            id = "chat.timestamps",
            group = GROUP_DISPLAY,
            order = 10,
            name = ns.T("Chat Timestamps", "聊天时间戳"),
            description = ns.T("Show timestamps in chat and restore the previous game setting when disabled.",
                "在聊天消息前显示时间戳，关闭时恢复原来的游戏设置。"),
            default = false,
            keywords = { "chat", "timestamp", "time", "聊天", "时间戳" },
            options = {
                {
                    key = "format",
                    type = "select",
                    default = "%H:%M",
                    name = ns.T("Timestamp Format", "时间戳格式"),
                    description = ns.T("Choose the timestamp format shown before chat messages.",
                        "选择聊天消息前显示的时间戳格式。"),
                    choices = {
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
                SetTimestampsValue(NormalizePreviousTimestamp(ctx._previousShowTimestamps))
                ctx._previousShowTimestamps = nil
            end,
        },
        {
            id = "chat.classColors",
            group = GROUP_MESSAGES,
            order = 20,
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
            group = GROUP_MESSAGES,
            order = 30,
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
            group = GROUP_MESSAGES,
            order = 40,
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
            id = "chat.quickMode",
            group = GROUP_INPUT,
            order = 50,
            name = ns.T("Quick Chat Mode", "快速切换聊天频道"),
            description = ns.T("In the chat edit box, press the modifier with Up/Down to cycle available channels: Say, Party, Raid, Instance, Guild, Officer, Yell and Whisper.",
                "在聊天输入框中按住修饰键并按上/下方向键，在说、队、团、副、会、官、喊、密等可用频道之间切换。"),
            default = false,
            keywords = { "chat", "channel", "quick", "switch", "party", "raid", "instance", "guild", "whisper", "聊天", "频道", "快速", "切换", "队伍", "团队", "副本", "密语" },
            options = {
                {
                    key = "modifier",
                    type = "select",
                    default = "alt",
                    name = ns.T("Shortcut Modifier", "快捷键修饰键"),
                    description = ns.T("Hold this modifier with Up/Down in the chat edit box to switch channel.",
                        "在聊天输入框中按住此修饰键加上下方向键切换频道。"),
                    choices = {
                        { value = "alt", label = ns.T("Alt + Up/Down", "Alt + 上/下") },
                        { value = "ctrl", label = ns.T("Ctrl + Up/Down", "Ctrl + 上/下") },
                        { value = "shift", label = ns.T("Shift + Up/Down", "Shift + 上/下") },
                    },
                },
            },
            activate = function(ctx)
                EnsureQuickModeHooks(ctx)
            end,
        },
        {
            id = "chat.commandHistory",
            group = GROUP_INPUT,
            order = 60,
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
                    description = ns.T("Maximum number of chat inputs remembered per character.",
                        "每个角色最多记住的聊天输入条数。"),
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
            group = GROUP_INPUT,
            order = 70,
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
            id = "chat.copy",
            group = GROUP_INPUT,
            order = 80,
            name = ns.T("Chat Log & Copy", "聊天记录与复制"),
            description = ns.T("Record recent chat messages for /wbm chat copy. Recorded messages stay in saved variables while enabled and survive /reload.",
                "记录最近聊天消息，可通过 /wbm chat copy 复制；开启期间记录保存在存档中，重载后仍可查看。"),
            default = false,
            keywords = { "chat", "copy", "log", "history", "record", "聊天", "复制", "记录", "历史" },
            options = {
                {
                    key = "count",
                    type = "slider",
                    default = 50,
                    min = 20,
                    max = 200,
                    step = 10,
                    name = ns.T("Messages to Copy", "复制消息条数"),
                    description = ns.T("Number of recent messages included in the copy window.",
                        "复制窗口中包含的最近消息条数。"),
                    formatter = function(value)
                        return string.format(ns.T("%d messages", "%d 条"), math.floor(tonumber(value) or 50))
                    end,
                },
                {
                    key = "timestamps",
                    type = "boolean",
                    default = true,
                    name = ns.T("Include Timestamps", "包含时间戳"),
                    description = ns.T("Add message times to copied chat text.",
                        "在复制的聊天文本中包含消息时间。"),
                },
            },
            activate = function(ctx)
                RegisterChatRecorder(ctx, "chatLog", 200)
            end,
        },
    },
    commands = {
        {
            id = "chat",
            usage = "/wbm chat [copy]",
            help = ns.T("Open chat settings, or use copy to open the recent chat copy window.",
                "打开聊天设置，或使用 copy 打开最近聊天记录复制窗口。"),
            run = function(rest)
                local sub = tostring(rest or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
                if sub == "copy" then
                    CopyChatLog()
                    return true
                end
                if sub ~= "" then
                    if ns.Print then
                        ns:Print(ns.T("Usage: /wbm chat [copy]", "用法：/wbm chat [copy]"))
                    end
                    return false
                end
                if ns.UI and type(ns.UI.OpenTab) == "function" then
                    ns.UI:OpenTab("chat")
                    return true
                end
                return false
            end,
        },
        {
            id = "chatcopy",
            usage = "/wbm chatcopy",
            help = ns.T("Open a copy window with recent recorded chat messages.",
                "打开最近聊天记录的复制窗口。"),
            hidden = true,
            run = function()
                CopyChatLog()
            end,
        },
    },
})
if not ok and ns.Print and err then
    ns:Print(ns.T("WarbandMate chat module failed: ", "WarbandMate 聊天模块加载失败：") .. tostring(err))
end
