local addonName, ns = ...
local L = ns.L
local API = WarbandMateAPI

if not API or not API.CreateFeatureModule then
    return
end

local MODULE_ID = "chat"
local FEATURE_ID = "chat.copy"
local FEATURE_TIMESTAMP = "chat.timestamps"
local FEATURE_WHISPER = "chat.whisper"
local MAX_LINES = 500

local ChatCopy = {}
ns.ChatCopy = ChatCopy

local function IsEnabled()
    return API:IsFeatureEnabled(MODULE_ID, FEATURE_ID)
end

local function Clean(text)
    if type(text) ~= "string" or text == "" then
        return nil
    end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
    text = text:gsub("|r", "")
    text = text:gsub("|T.-|t", "")
    text = text:gsub("|A.-|a", "")
    text = text:gsub("|H[^|]-|h(.-)|h", "%1")
    text = text:gsub("||", "|")
    return text
end

local function SafeClean(value)
    if type(value) ~= "string" then
        return nil
    end
    if issecretvalue and issecretvalue(value) then
        return nil
    end
    if canaccessvalue and not canaccessvalue(value) then
        return nil
    end
    return Clean(value)
end

local function MessageText(info)
    if type(info) == "string" then
        return info
    end
    if type(info) == "table" then
        return info.message
    end
    return nil
end

function ChatCopy:Collect(chatFrame, maxLines)
    if not chatFrame then
        return "", 0
    end

    local lines = {}
    local max = maxLines or MAX_LINES

    local visible = chatFrame.visibleLines
    if type(visible) == "table" and #visible > 0 then
        for index = 1, math.min(#visible, max) do
            local line = visible[index]
            local text = SafeClean(MessageText(line and line.messageInfo))
            if text and text ~= "" then
                lines[#lines + 1] = text
            end
        end
    else
        local count = chatFrame.GetNumMessages and chatFrame:GetNumMessages() or 0
        local start = math.max(1, count - max + 1)
        for index = start, count do
            local ok, info = pcall(chatFrame.GetMessageInfo, chatFrame, index)
            if ok then
                local text = SafeClean(MessageText(info))
                if text and text ~= "" then
                    lines[#lines + 1] = text
                end
            end
        end
    end

    return table.concat(lines, "\n"), #lines
end

function ChatCopy:GetActiveFrame()
    return _G.SELECTED_CHAT_FRAME or _G.DEFAULT_CHAT_FRAME or _G.ChatFrame1
end

function ChatCopy:CollectAll(maxLines)
    local parts = {}
    local limit = NUM_CHAT_WINDOWS or 10
    for index = 1, limit do
        local frame = _G["ChatFrame" .. index]
        if frame and frame:IsShown() then
            local text = self:Collect(frame, maxLines)
            if text ~= "" then
                parts[#parts + 1] = string.format("[%s]\n%s", frame:GetName() or ("ChatFrame" .. index), text)
            end
        end
    end
    return table.concat(parts, "\n\n")
end

function ChatCopy:CopyText(text, lineCount)
    if not text or text == "" then
        API:Print(L.WM_CHAT_EMPTY)
        return false
    end

    if not API:CopyText(text) then
        API:Print(L.WM_CHAT_COPY_FAILED)
        return false
    end

    if lineCount and lineCount > 0 then
        API:Print(string.format(L.WM_CHAT_COPIED_LINES, lineCount))
    else
        API:Print(L.WM_CHAT_COPIED)
    end
    return true
end

function ChatCopy:CopyFrame(chatFrame)
    local text, count = self:Collect(chatFrame)
    return self:CopyText(text, count)
end

function ChatCopy:CopyAll()
    local text = self:CollectAll()
    return self:CopyText(text)
end

function ChatCopy:EnsureMenu()
    if self.menuRegistered or not Menu or not Menu.ModifyMenu then
        return
    end

    local ok = pcall(function()
        Menu.ModifyMenu("MENU_CHAT_SHORTCUTS", function(_, rootDescription)
            if not IsEnabled() or not rootDescription then
                return
            end
            rootDescription:CreateDivider()
            rootDescription:CreateButton(L.WM_CHAT_COPY, function()
                local okCopy, err = pcall(ChatCopy.CopyFrame, ChatCopy, ChatCopy:GetActiveFrame())
                if not okCopy then API:Print(tostring(err)) end
            end)
            rootDescription:CreateButton(L.WM_CHAT_COPY_ALL, function()
                local okCopy, err = pcall(ChatCopy.CopyAll, ChatCopy)
                if not okCopy then API:Print(tostring(err)) end
            end)
        end)

    end)
    if ok then
        self.menuRegistered = true
    end
end

local timestampHooked = false
local whisperEntries = {}
local TIMESTAMP_EVENTS = {
    "CHAT_MSG_SAY",
    "CHAT_MSG_YELL",
    "CHAT_MSG_EMOTE",
    "CHAT_MSG_TEXT_EMOTE",
    "CHAT_MSG_PARTY",
    "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID",
    "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_RAID_WARNING",
    "CHAT_MSG_INSTANCE_CHAT",
    "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_GUILD",
    "CHAT_MSG_OFFICER",
    "CHAT_MSG_WHISPER",
    "CHAT_MSG_BN_WHISPER",
    "CHAT_MSG_CHANNEL",
    "CHAT_MSG_SYSTEM",
    "CHAT_MSG_LOOT",
    "CHAT_MSG_MONEY",
    "CHAT_MSG_CURRENCY",
    "CHAT_MSG_SKILL",
    "CHAT_MSG_TRADESKILL",
    "CHAT_MSG_OPENING",
    "CHAT_MSG_ACHIEVEMENT",
}

-- Retail 11.x+ can hand addons protected ("secret") strings. Touching one
-- raises, and an error inside a chat filter aborts Blizzard's handler for that
-- line: money/loot notifications would silently disappear.
local function IsReadableString(value)
    if type(value) ~= "string" then
        return false
    end
    if issecretvalue and issecretvalue(value) then
        return false
    end
    if canaccessvalue and not canaccessvalue(value) then
        return false
    end
    return true
end

local function TimestampFilter(_, _, message)
    if not IsReadableString(message) then
        return false
    end
    if not API:IsFeatureEnabled(MODULE_ID, FEATURE_TIMESTAMP) then
        return false
    end
    local stamp = date and date("%H:%M") or ""
    if stamp == "" then
        return false
    end
    local ok, stamped = pcall(function()
        return "|cff9a9a9a[" .. stamp .. "]|r " .. message
    end)
    if not ok then
        return false
    end
    return false, stamped
end

local function EnsureTimestampFilters()
    if timestampHooked then
        return
    end
    local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if not addFilter then
        return
    end
    timestampHooked = true
    for _, event in ipairs(TIMESTAMP_EVENTS) do
        pcall(addFilter, event, TimestampFilter)
    end
end

local function OnWhisper()
    if not API:IsFeatureEnabled(MODULE_ID, FEATURE_WHISPER) then
        return
    end
    local sound = (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081
    pcall(PlaySound, sound)
end

local function RegisterWhisperAlert()
    if #whisperEntries > 0 then
        return
    end
    whisperEntries[#whisperEntries + 1] = API:RegisterEvent("CHAT_MSG_WHISPER", OnWhisper)
    whisperEntries[#whisperEntries + 1] = API:RegisterEvent("CHAT_MSG_BN_WHISPER", OnWhisper)
end

local function UnregisterWhisperAlert()
    for _, entry in ipairs(whisperEntries) do
        API:UnregisterEvent(entry)
    end
    whisperEntries = {}
end

local function RunCommand(rest)
    if not IsEnabled() then
        API:Print(L.WM_CHAT_DISABLED)
        return
    end

    local argument = strtrim(rest or ""):lower()
    if argument == "" then
        ChatCopy:CopyFrame(ChatCopy:GetActiveFrame())
    elseif argument == "all" then
        ChatCopy:CopyAll()
    elseif argument == "show" then
        local text = ChatCopy:CollectAll()
        if text ~= "" then
            API:CopyText(text)
        else
            API:Print(L.WM_CHAT_EMPTY)
        end
    else
        local index = tonumber(argument)
        local frame = index and _G["ChatFrame" .. index]
        if frame then
            ChatCopy:CopyFrame(frame)
        else
            API:Print(L.WM_CHAT_USAGE)
        end
    end
end

API:CreateFeatureModule({
    addonName = addonName,
    id = MODULE_ID,
    name = L.WM_CHAT_MODULE_NAME,
    description = L.WM_CHAT_MODULE_DESC,
    order = 30,
    savedVariable = "WarbandMate_ChatDB",
    defaults = {
        schemaVersion = 1,
        settings = {
            enabled = {},
            options = {},
        },
    },
    features = {
        {
            id = FEATURE_ID,
            name = L.WM_CHAT_FEATURE_NAME,
            description = L.WM_CHAT_FEATURE_DESC,
            default = true,
        },
        {
            id = FEATURE_TIMESTAMP,
            name = L.WM_CHAT_FEATURE_TIMESTAMP,
            description = L.WM_CHAT_FEATURE_TIMESTAMP_DESC,
            default = true,
        },
        {
            id = FEATURE_WHISPER,
            name = L.WM_CHAT_FEATURE_WHISPER,
            description = L.WM_CHAT_FEATURE_WHISPER_DESC,
            default = true,
        },
    },
    OnFeatureChanged = function(_, featureID, enabled)
        if featureID == FEATURE_ID and enabled then
            ChatCopy:EnsureMenu()
        elseif featureID == FEATURE_TIMESTAMP and enabled then
            EnsureTimestampFilters()
        elseif featureID == FEATURE_WHISPER then
            if enabled then
                RegisterWhisperAlert()
            else
                UnregisterWhisperAlert()
            end
        end
    end,
})

API:RegisterCommand("chat", {
    usage = "/wm chat [all|show|1-10]",
    help = L.WM_CHAT_COMMAND,
    run = RunCommand,
})

function WarbandMate_Chat_OnAddonCompartmentClick()
    if WarbandMateAPI and WarbandMateAPI.OpenSettingsPage then
        WarbandMateAPI:OpenSettingsPage("module:chat")
    elseif WarbandMateAPI then
        WarbandMateAPI:ToggleEnhancements()
    end
end
