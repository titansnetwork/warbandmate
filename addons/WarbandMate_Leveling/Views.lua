local addonName, ns = ...
local L = ns.L
local UI = WarbandMateAPI and WarbandMateAPI:GetUI() or ns.UI

local Views = {}
ns.Views = Views
local Features = {}
ns.Features = Features

local MAX_HISTORY = 2000

-- Helpers -------------------------------------------------------------------

local function IsSecret(value)
    if type(issecretvalue) == "function" then
        local ok, result = pcall(issecretvalue, value)
        if ok and result then
            return true
        end
    end
    return false
end

local function IsFiniteNumber(value)
    return type(value) == "number" and not IsSecret(value)
        and value == value and value ~= math.huge and value ~= -math.huge
end

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, a, b, c = pcall(fn, ...)
    if not ok then
        return nil
    end
    if IsSecret(a) then a = nil end
    if IsSecret(b) then b = nil end
    if IsSecret(c) then c = nil end
    return a, b, c
end

local function Now()
    local value = SafeCall(time)
    if IsFiniteNumber(value) then
        return value
    end
    return 0
end

local function GetPlayerLevel()
    local level = SafeCall(UnitLevel, "player")
    if IsFiniteNumber(level) and level > 0 then
        return math.floor(level)
    end
    return nil
end

local function GetPlayerXP()
    local xp = SafeCall(UnitXP, "player")
    local xpMax = SafeCall(UnitXPMax, "player")
    xp = IsFiniteNumber(xp) and math.floor(xp) or 0
    xpMax = IsFiniteNumber(xpMax) and math.floor(xpMax) or 0
    if xp < 0 then xp = 0 end
    if xpMax < 0 then xpMax = 0 end
    return xp, xpMax
end

local function GetRestedXP()
    local rested = SafeCall(GetXPExhaustion)
    if not IsFiniteNumber(rested) or rested < 0 then
        rested = 0
    end
    return math.floor(rested)
end

local function GetZone()
    local zone
    if C_Map and type(C_Map.GetBestMapForUnit) == "function" then
        local mapID = SafeCall(C_Map.GetBestMapForUnit, "player")
        if type(mapID) == "number" and C_Map.GetMapInfo then
            local info = SafeCall(C_Map.GetMapInfo, mapID)
            if type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
                zone = info.name
            end
        end
    end
    if not zone then
        zone = SafeCall(GetZoneText)
        if type(zone) ~= "string" then
            zone = ""
        end
    end
    return zone or ""
end

local function EnsureData(module)
    if type(module) ~= "table" then
        return nil
    end
    local db = module.db
    if type(db) ~= "table" then
        return nil
    end
    if type(db.data) ~= "table" then
        db.data = {}
    end
    local data = db.data
    if type(data.progress) ~= "table" then
        data.progress = {}
    end
    if type(data.history) ~= "table" then
        data.history = {}
    end
    if type(data.history.levels) ~= "table" then
        data.history.levels = {}
    end
    return data
end

local function FormatDuration(seconds)
    seconds = tonumber(seconds) or 0
    if seconds < 0 then
        seconds = 0
    end
    seconds = math.floor(seconds)
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    local secs = seconds % 60
    if hours > 0 then
        return string.format(L.WM_LVL_TIME_HMS, hours, minutes, secs)
    end
    if minutes > 0 then
        return string.format(L.WM_LVL_TIME_MS, minutes, secs)
    end
    return string.format(L.WM_LVL_TIME_S, secs)
end

local function FormatTimestamp(ts)
    ts = tonumber(ts)
    if not ts or ts <= 0 then
        return L.WM_LVL_NONE
    end
    local ok, text = pcall(date, L.WM_LVL_TIME_DATE, ts)
    if ok and type(text) == "string" then
        return text
    end
    return tostring(math.floor(ts))
end

local function FormatNumber(value)
    value = tonumber(value) or 0
    if UI and UI.FormatNumber then
        return UI:FormatNumber(value)
    end
    return tostring(math.floor(value))
end

local function RequestRefresh()
    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        WarbandMateAPI:RequestRefresh()
    end
end

-- Leveling HUD formatting and quest XP data ---------------------------------

local function TrimDecimal(text)
    text = tostring(text or "")
    return (text:gsub("%.0$", ""))
end

local function FormatHudPercent(percent)
    percent = IsFiniteNumber(percent) and percent or 0
    return TrimDecimal(string.format("%.1f", percent)) .. "%"
end

local function FormatHudInteger(value)
    value = IsFiniteNumber(value) and math.floor(value) or 0
    local sign = value < 0 and "-" or ""
    local digits = tostring(math.abs(value))
    local grouped = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
    return sign .. grouped
end

local function FormatHudCompact(value)
    value = IsFiniteNumber(value) and math.floor(value) or 0
    local absValue = math.abs(value)
    if ns.isZh and absValue >= 100000000 then
        return TrimDecimal(string.format("%.1f", value / 100000000))
            .. (L.WM_LVL_HUD_UNIT_LARGE or "")
    elseif absValue >= 10000 then
        local divisor = ns.isZh and 10000 or 1000
        return TrimDecimal(string.format("%.1f", value / divisor))
            .. (L.WM_LVL_HUD_UNIT_SMALL or "")
    end
    return FormatHudInteger(value)
end

local function FormatHudEta(seconds)
    seconds = IsFiniteNumber(seconds) and math.max(0, math.floor(seconds)) or 0
    if seconds < 60 then
        return string.format(L.WM_LVL_ETA_SEC_FMT or "%ds", seconds)
    elseif seconds < 3600 then
        return string.format(L.WM_LVL_ETA_MIN_FMT or "%dm", math.floor(seconds / 60))
    end
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    if minutes > 0 then
        return string.format(L.WM_LVL_ETA_HOUR_MIN_FMT or "%dh %dm", hours, minutes)
    end
    return string.format(L.WM_LVL_ETA_HOUR_FMT or "%dh", hours)
end

local function ReadQuestRewardXP(questID)
    if type(GetQuestLogRewardXP) ~= "function" then
        return 0
    end
    local xp = SafeCall(GetQuestLogRewardXP, questID)
    if IsFiniteNumber(xp) and xp > 0 then
        return math.floor(xp)
    end
    return 0
end

local function ScanQuestXP(module)
    local completedXP, pendingXP = 0, 0
    local log = C_QuestLog
    if type(log) == "table" or type(log) == "userdata" then
        if type(log.GetNumQuestLogEntries) == "function" and type(log.GetInfo) == "function" then
            local entries = SafeCall(log.GetNumQuestLogEntries)
            entries = IsFiniteNumber(entries) and math.floor(entries) or 0
            for index = 1, math.min(entries, 200) do
                local info = SafeCall(log.GetInfo, index)
                if type(info) == "table" and not info.isHeader then
                    local questID = tonumber(info.questID)
                    if questID and questID > 0 then
                        local failed = false
                        if type(log.IsFailed) == "function" then
                            local okFailed, isFailed = pcall(log.IsFailed, questID)
                            failed = okFailed and isFailed == true
                        end
                        local xp = failed and 0 or ReadQuestRewardXP(questID)
                        if xp > 0 then
                            local complete = false
                            if type(log.IsComplete) == "function" then
                                local okComplete, isComplete = pcall(log.IsComplete, questID)
                                complete = okComplete and isComplete == true
                            end
                            if not complete and type(log.ReadyForTurnIn) == "function" then
                                local okReady, ready = pcall(log.ReadyForTurnIn, questID)
                                complete = okReady and ready == true
                            end
                            if complete then
                                completedXP = completedXP + xp
                            else
                                pendingXP = pendingXP + xp
                            end
                        end
                    end
                end
            end
        end
    end
    local data = EnsureData(module)
    if data then
        local progress = data.progress
        progress.questCompletedXP = completedXP
        progress.questPendingXP = pendingXP
        progress.questUpdated = Now()
    end
    return completedXP, pendingXP
end

-- Tracking logic ------------------------------------------------------------

local function CurrentCharacterKey()
    if WarbandMateAPI and WarbandMateAPI.GetCurrentCharacterKey then
        local ok, key = pcall(WarbandMateAPI.GetCurrentCharacterKey, WarbandMateAPI)
        if ok and type(key) == "string" and key ~= "" then
            return key
        end
    end
    return nil
end

local function CurrentCharacterSnapshot()
    local info = {}
    local key = CurrentCharacterKey()
    info.charKey = key
    local char
    if key and WarbandMateAPI and type(WarbandMateAPI.GetCharacters) == "function" then
        local ok, chars = pcall(WarbandMateAPI.GetCharacters, WarbandMateAPI)
        if ok and type(chars) == "table" then
            char = chars[key]
        end
    end
    local name, realm = SafeCall(UnitName, "player")
    local className, classToken, classID = SafeCall(UnitClass, "player")
    local raceName, raceFile = SafeCall(UnitRace, "player")
    if not realm or realm == "" then
        realm = SafeCall(GetRealmName)
    end
    info.charName = (char and char.name) or name
    info.realm = (char and char.realm) or realm
    info.classToken = (char and char.classToken) or classToken
    info.classID = (char and char.classID) or classID
    info.className = (char and (char.class or char.className)) or className
    info.raceName = (char and char.raceName) or raceName
    info.raceFile = (char and char.raceFile) or raceFile
    return info
end

local function SyncProgress(module, countGain)
    local data = EnsureData(module)
    if not data then
        return
    end
    local progress = data.progress
    local now = Now()
    local level = GetPlayerLevel()
    if not level then
        return
    end
    local xp, xpMax = GetPlayerXP()
    local rested = GetRestedXP()
    local zone = GetZone()

    local charKey = CurrentCharacterKey()
    if charKey and progress.charKey and progress.charKey ~= charKey then
        progress.level = nil
        progress.levelStart = nil
        progress.sessionStart = now
        progress.sessionXP = 0
        progress.sessionLevels = 0
    end
    if charKey then
        progress.charKey = charKey
    end

    local prevLevel = tonumber(progress.level)
    local first = (not prevLevel) or prevLevel <= 0
    if first then
        progress.level = level
        progress.xp = xp
        progress.xpMax = xpMax
        progress.rested = rested
        progress.levelStart = tonumber(progress.levelStart) or now
        progress.lastUpdate = now
        progress.zone = zone
        if not tonumber(progress.sessionStart) then
            progress.sessionStart = now
        end
        if not tonumber(progress.sessionXP) then
            progress.sessionXP = 0
        end
        if not tonumber(progress.sessionLevels) then
            progress.sessionLevels = 0
        end
    else
        if countGain then
            local gained = 0
            if level > prevLevel then
                local prevXP = tonumber(progress.xp) or 0
                local prevMax = tonumber(progress.xpMax) or 0
                gained = math.max(0, prevMax - prevXP) + xp
            elseif level == prevLevel and xp >= (tonumber(progress.xp) or 0) then
                gained = xp - (tonumber(progress.xp) or 0)
            end
            progress.sessionXP = (tonumber(progress.sessionXP) or 0) + gained
        end
        progress.level = level
        progress.xp = xp
        progress.xpMax = xpMax
        progress.rested = rested
        progress.lastUpdate = now
        if zone ~= "" then
            progress.zone = zone
        end
    end

    local start = tonumber(progress.sessionStart) or now
    if not tonumber(progress.sessionStart) then
        progress.sessionStart = start
    end
    local elapsed = math.max(0, now - start)
    local sessionXP = math.max(0, tonumber(progress.sessionXP) or 0)
    progress.sessionXP = sessionXP
    progress.elapsed = elapsed
    progress.xpPerHour = elapsed > 0 and math.floor(sessionXP * 3600 / elapsed) or 0
    if xpMax > 0 then
        progress.xpPercent = math.min(100, math.max(0, (xp / xpMax) * 100))
    else
        progress.xpPercent = 0
    end
    progress.level = level
    progress.xp = xp
    progress.xpMax = xpMax
end

local function RecordLevelUp(module, newLevel)
    local data = EnsureData(module)
    if not data then
        return
    end
    local progress = data.progress
    local prevStart = tonumber(progress.levelStart) or Now()
    SyncProgress(module, true)
    local now = Now()
    local level = tonumber(newLevel) or GetPlayerLevel() or tonumber(progress.level) or 0
    level = math.floor(level)
    local duration = math.max(0, now - prevStart)
    local zone = type(progress.zone) == "string" and progress.zone or ""
    if zone == "" then
        zone = GetZone()
    end
    local levels = data.history.levels
    local character = CurrentCharacterSnapshot()
    levels[#levels + 1] = {
        level = level,
        time = now,
        duration = duration,
        zone = zone,
        charKey = character.charKey,
        charName = character.charName,
        realm = character.realm,
        classToken = character.classToken,
        classID = character.classID,
        className = character.className,
        raceName = character.raceName,
        raceFile = character.raceFile,
    }
    while #levels > MAX_HISTORY do
        table.remove(levels, 1)
    end
    progress.level = level
    progress.levelStart = now
    progress.lastUpdate = now
    progress.sessionLevels = (tonumber(progress.sessionLevels) or 0) + 1
end

function Features.ActivateTracking(ctx)
    local module = ctx.module
    local data = EnsureData(module)
    if data then
        local progress = data.progress
        local now = Now()
        progress.sessionStart = now
        progress.sessionXP = 0
        progress.elapsed = 0
        progress.xpPerHour = 0
        progress.sessionLevels = 0
        SyncProgress(module, false)
        if not tonumber(progress.levelStart) then
            progress.levelStart = now
        end
        progress.lastUpdate = now
        progress.sessionStart = now
    end
    ScanQuestXP(module)

    ctx:RegisterEvent("PLAYER_XP_UPDATE", function()
        SyncProgress(module, true)
        RequestRefresh()
    end)
    ctx:RegisterEvent("PLAYER_LEVEL_UP", function(event, newLevel)
        RecordLevelUp(module, newLevel)
        ScanQuestXP(module)
        RequestRefresh()
    end)
    ctx:RegisterEvent("PLAYER_ENTERING_WORLD", function()
        SyncProgress(module, false)
        ScanQuestXP(module)
        RequestRefresh()
    end)
    ctx:RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
        SyncProgress(module, false)
        RequestRefresh()
    end)
    for _, event in ipairs({
        "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED",
        "QUEST_LOG_UPDATE", "QUEST_DATA_LOAD_RESULT",
    }) do
        ctx:RegisterEvent(event, function()
            ScanQuestXP(module)
            RequestRefresh()
        end)
    end

    RequestRefresh()
end

local function CanSendYell()
    if type(InCombatLockdown) == "function" then
        local ok, combat = pcall(InCombatLockdown)
        if ok and combat == true then
            return false
        end
    end
    if type(IsInInstance) == "function" then
        local ok, inside = pcall(IsInInstance)
        if ok and inside == true then
            return false
        end
    end
    local chatInfo = rawget(_G, "C_ChatInfo")
    if type(chatInfo) == "table" and type(chatInfo.InChatMessagingLockdown) == "function" then
        local ok, locked = pcall(chatInfo.InChatMessagingLockdown)
        if ok and locked == true then
            return false
        end
    end
    if type(UnitIsDeadOrGhost) == "function" then
        local ok, dead = pcall(UnitIsDeadOrGhost, "player")
        if ok and dead == true then
            return false
        end
    end
    return true
end

local function SendYell(message)
    if not CanSendYell() then
        return false
    end
    local chatInfo = rawget(_G, "C_ChatInfo")
    local sender = chatInfo and rawget(chatInfo, "SendChatMessage") or nil
    if type(sender) ~= "function" then
        -- Never call the deprecated global SendChatMessage fallback: on
        -- protected/locked chat states it triggers ADDON_ACTION_BLOCKED.
        return false
    end
    local ok, allowed = pcall(sender, message, "YELL")
    return ok and allowed ~= false
end

function Features.ActivateAutoShout(ctx)
    ctx:RegisterEvent("PLAYER_LEVEL_UP", function()
        local message = ctx:GetOption("message")
        if type(message) ~= "string" or message:match("^%s*$") then
            message = L.WM_LVL_SHOUT_DEFAULT
        end
        SendYell(message)
    end)
end

function Features.ActivateAreaShout(ctx)
    if ns.Shout and type(ns.Shout.Activate) == "function" then
        ns.Shout:Activate(ctx)
    end
end

function Features.ActivateScreenshot(ctx)
    ctx:RegisterEvent("PLAYER_LEVEL_UP", function()
        local function capture()
            if not ctx:IsActive() then
                return
            end
            if type(Screenshot) == "function" then
                pcall(Screenshot)
            end
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0.8, capture)
        else
            capture()
        end
    end)
end

-- Floating HUD ---------------------------------------------------------------

local hudState = { frame = nil, ctx = nil, module = nil, visible = false }

local function HudOption(ctx, key, default)
    if ctx and type(ctx.GetOption) == "function" then
        local ok, value = pcall(ctx.GetOption, ctx, key)
        if ok and value ~= nil then
            return value
        end
    end
    return default
end

local HUD_DEFAULT_TOP = 24
local HUD_LEGACY_DEFAULT_X = 24
local HUD_LEGACY_DEFAULT_Y = -150

local function GetHudUiSize()
    local width = (UIParent and UIParent.GetWidth and tonumber(UIParent:GetWidth())) or 1920
    local height = (UIParent and UIParent.GetHeight and tonumber(UIParent:GetHeight())) or 1080
    return width, height
end

local function GetHudSavedPosition(module)
    local data = EnsureData(module)
    local hud = data and data.hud
    if type(hud) ~= "table" then
        return nil
    end
    local x = tonumber(hud.x)
    local y = tonumber(hud.y)
    if not x or not y then
        return nil
    end
    -- Old built-in default pinned the panel to the top-left; migrate it to
    -- the centered top placement instead of preserving a non-user position.
    if math.abs(x - HUD_LEGACY_DEFAULT_X) < 0.5 and math.abs(y - HUD_LEGACY_DEFAULT_Y) < 0.5 then
        data.hud = nil
        return nil
    end
    return math.floor(x + 0.5), math.floor(y + 0.5)
end

local function ApplyHudPosition(frame, x, y)
    if not frame then
        return
    end
    local uiWidth, uiHeight = GetHudUiSize()
    local width = (frame.GetWidth and tonumber(frame:GetWidth())) or 450
    local height = (frame.GetHeight and tonumber(frame:GetHeight())) or 56
    x = tonumber(x) or math.floor((uiWidth - width) / 2 + 0.5)
    y = tonumber(y) or -HUD_DEFAULT_TOP
    x = math.max(0, math.min(math.max(0, uiWidth - width), x))
    y = math.max(-math.max(0, uiHeight - height), math.min(0, y))
    if type(frame.ClearAllPoints) == "function" then
        pcall(frame.ClearAllPoints, frame)
    end
    if type(frame.SetPoint) == "function" and UIParent then
        pcall(frame.SetPoint, frame, "TOPLEFT", UIParent, "TOPLEFT", x, y)
    end
end

local function CenterHudTop(frame)
    if not frame then
        return
    end
    local uiWidth = GetHudUiSize()
    local width = (frame.GetWidth and tonumber(frame:GetWidth())) or 450
    ApplyHudPosition(frame, math.floor((uiWidth - width) / 2 + 0.5), -HUD_DEFAULT_TOP)
end

local function SaveHudPosition(frame, module)
    if not frame or type(frame.GetPoint) ~= "function" then
        return
    end
    local ok, point, _, relPoint, x, y = pcall(frame.GetPoint, frame, 1)
    x = tonumber(x)
    y = tonumber(y)
    if not ok or not x or not y then
        return
    end
    local uiWidth, uiHeight = GetHudUiSize()
    local width = (frame.GetWidth and tonumber(frame:GetWidth())) or 450
    local height = (frame.GetHeight and tonumber(frame:GetHeight())) or 56
    point = type(point) == "string" and point or "TOPLEFT"
    relPoint = type(relPoint) == "string" and relPoint or "TOPLEFT"
    -- Convert the frame's current anchor + UIParent relative point into a
    -- stable top-left offset (y is negative downward).
    local anchorLeft
    if relPoint:find("LEFT", 1, true) then
        anchorLeft = 0
    elseif relPoint:find("RIGHT", 1, true) then
        anchorLeft = uiWidth
    else
        anchorLeft = uiWidth / 2
    end
    local anchorTop
    if relPoint:find("TOP", 1, true) then
        anchorTop = 0
    elseif relPoint:find("BOTTOM", 1, true) then
        anchorTop = -uiHeight
    else
        anchorTop = -uiHeight / 2
    end
    local left
    if point:find("LEFT", 1, true) then
        left = anchorLeft + x
    elseif point:find("RIGHT", 1, true) then
        left = anchorLeft + x - width
    else
        left = anchorLeft + x - width / 2
    end
    local top
    if point:find("TOP", 1, true) then
        top = anchorTop + y
    elseif point:find("BOTTOM", 1, true) then
        top = anchorTop + y + height
    else
        top = anchorTop + y + height / 2
    end
    left = math.max(0, math.min(math.max(0, uiWidth - width), left))
    top = math.max(-math.max(0, uiHeight - height), math.min(0, top))
    local data = EnsureData(module)
    if data then
        data.hud = { x = math.floor(left + 0.5), y = math.floor(top + 0.5) }
    end
end

local function HudOptions(ctx)
    return {
        showLevel = HudOption(ctx, "showLevel", true) and true or false,
        showXp = HudOption(ctx, "showXp", true) and true or false,
        showCompleted = HudOption(ctx, "showCompleted", true) and true or false,
        showPending = HudOption(ctx, "showPending", true) and true or false,
        showRested = HudOption(ctx, "showRested", true) and true or false,
        showRate = HudOption(ctx, "showRate", true) and true or false,
    }
end

local function HudPayload(module)
    local data = EnsureData(module)
    local progress = data and data.progress or {}
    local level = tonumber(progress.level)
    if not level or level <= 0 then
        level = GetPlayerLevel()
    end
    local xp = tonumber(progress.xp) or 0
    local xpMax = tonumber(progress.xpMax) or 0
    if xpMax <= 0 then
        local liveXP, liveMax = GetPlayerXP()
        xp = liveXP or xp
        xpMax = liveMax or xpMax
    end
    if not IsFiniteNumber(xp) then xp = 0 end
    if not IsFiniteNumber(xpMax) then xpMax = 0 end
    local rested = tonumber(progress.rested)
    if rested == nil then
        rested = GetRestedXP()
    end
    if not IsFiniteNumber(rested) then rested = 0 end
    local completedXP = tonumber(progress.questCompletedXP) or 0
    local pendingXP = tonumber(progress.questPendingXP) or 0
    if not IsFiniteNumber(completedXP) then completedXP = 0 end
    if not IsFiniteNumber(pendingXP) then pendingXP = 0 end
    local xpPerHour = tonumber(progress.xpPerHour) or 0
    if not IsFiniteNumber(xpPerHour) then xpPerHour = 0 end
    xp = math.max(0, xp)
    xpMax = math.max(0, xpMax)
    rested = math.max(0, rested)
    completedXP = math.max(0, completedXP)
    pendingXP = math.max(0, pendingXP)
    xpPerHour = math.max(0, xpPerHour)

    local progressFraction = xpMax > 0 and math.min(1, xp / xpMax) or 0
    local completedFraction = xpMax > 0 and (completedXP / xpMax) or 0
    local pendingFraction = xpMax > 0 and (pendingXP / xpMax) or 0
    local restedFraction = xpMax > 0 and (rested / xpMax) or 0
    local currentPercent = progressFraction * 100
    local projectedPercent = math.min(100, currentPercent + completedFraction * 100)
    local percentText
    if completedXP > 0 then
        percentText = string.format(L.WM_LVL_HUD_PERCENT_DONE_FMT or "%.1f%% (%.0f%%)",
            currentPercent, projectedPercent)
    else
        percentText = string.format(L.WM_LVL_HUD_PERCENT_FMT or "%.1f%%", currentPercent)
    end
    local xpText = L.WM_LVL_NONE
    if xpMax > 0 then
        local remaining = math.max(0, xpMax - xp)
        xpText = string.format(L.WM_LVL_HUD_XP_FMT or "%s / %s (%s)",
            FormatHudCompact(xp), FormatHudCompact(xpMax), FormatHudCompact(remaining))
    end
    local rateText = FormatHudInteger(xpPerHour)
    local etaText, etaShortText
    if xpPerHour > 0 and xpMax > xp then
        local etaSeconds = (xpMax - xp) / xpPerHour * 3600
        local eta = FormatHudEta(etaSeconds)
        etaText = string.format(L.WM_LVL_HUD_ETA_FMT or "%s (%s)", eta, rateText)
        etaShortText = string.format(L.WM_LVL_HUD_ETA_SHORT_FMT or "%s", eta)
    else
        etaText = string.format(L.WM_LVL_HUD_ETA_NONE_FMT or "-- (%s)", rateText)
        etaShortText = L.WM_LVL_HUD_ETA_NONE_SHORT_FMT or "--"
    end
    return {
        levelText = level and string.format(L.WM_LVL_HUD_LEVEL_FMT or "%d", math.floor(level)) or "--",
        xpText = xpText,
        percentText = percentText,
        etaText = etaText,
        etaShortText = etaShortText,
        completedLabel = L.WM_LVL_HUD_COMPLETED_LABEL,
        completedText = FormatHudPercent(completedFraction * 100),
        restedLabel = L.WM_LVL_HUD_RESTED_LABEL,
        restedText = FormatHudPercent(restedFraction * 100),
        progress = progressFraction,
        completed = completedFraction,
        pending = pendingFraction,
        rested = restedFraction,
    }
end

local function HudAllowsMove()
    local current = hudState.ctx
    return current ~= nil and HudOption(current, "allowMove", true) and true or false
end

local function EnsureHud(ctx)
    local module = ctx and ctx.module or hudState.module
    if not UI or type(UI.CreateLevelingBar) ~= "function" then
        return nil
    end
    if hudState.frame then
        hudState.module = module
        return hudState.frame
    end
    local savedX, savedY = GetHudSavedPosition(module)
    local okCreate, frame = pcall(UI.CreateLevelingBar, UI, UIParent, {
        name = "WarbandMateLevelingHUDFrame",
        x = 0,
        y = -HUD_DEFAULT_TOP,
        point = "TOP",
        relativeTo = UIParent,
        relativePoint = "TOP",
        movable = false,
        onRightClick = function()
            if WarbandMateAPI and type(WarbandMateAPI.OpenSettings) == "function" then
                pcall(WarbandMateAPI.OpenSettings, WarbandMateAPI, "leveling")
            end
        end,
    })
    if not okCreate or not frame then
        return nil
    end
    SafeCall(frame.SetFrameStrata, frame, "MEDIUM")
    if type(UI.EnablePanelDrag) == "function" then
        UI:EnablePanelDrag(frame, {
            canMove = HudAllowsMove,
            modifier = "shift",
            onDragStop = function(bar)
                local target = hudState.module or module
                SaveHudPosition(bar, target)
                local px, py = GetHudSavedPosition(target)
                if px and py then
                    ApplyHudPosition(bar, px, py)
                else
                    CenterHudTop(bar)
                end
            end,
        })
    end
    hudState.frame = frame
    hudState.module = module
    if savedX and savedY then
        ApplyHudPosition(frame, savedX, savedY)
    else
        CenterHudTop(frame)
    end
    return frame
end

local function GetGameMaxLevel()
    if WarbandMateAPI and type(WarbandMateAPI.GetMaxPlayerLevel) == "function" then
        local ok, cap = pcall(WarbandMateAPI.GetMaxPlayerLevel, WarbandMateAPI)
        if ok and IsFiniteNumber(cap) and cap > 0 then
            return math.floor(cap)
        end
    end
    return nil
end

local function ShouldShowHud()
    local cap = GetGameMaxLevel()
    local level = GetPlayerLevel()
    if not cap or not level then
        return true
    end
    return level < cap
end

local function RefreshHud()
    local ctx = hudState.ctx
    if not ctx then
        return
    end
    local frame = hudState.frame
    if not ShouldShowHud() then
        if frame and type(frame.Hide) == "function" then
            pcall(frame.Hide, frame)
        end
        hudState.visible = false
        return
    end
    frame = EnsureHud(ctx)
    if not frame then
        return
    end
    if type(frame.Show) == "function" then
        pcall(frame.Show, frame)
    end
    local module = hudState.module or ctx.module
    if not hudState.visible then
        SyncProgress(module, false)
        ScanQuestXP(module)
    end
    hudState.visible = true
    if type(frame.SetOptions) == "function" then
        SafeCall(frame.SetOptions, frame, HudOptions(ctx))
    end
    if type(frame.SetData) == "function" then
        SafeCall(frame.SetData, frame, HudPayload(module))
    end
end

function Features.ActivateHUD(ctx)
    hudState.ctx = ctx
    hudState.module = ctx.module
    hudState.visible = false
    RefreshHud()
    if type(ctx.RegisterEvent) == "function" then
        ctx:RegisterEvent("PLAYER_XP_UPDATE", function()
            SyncProgress(ctx.module, true)
            RefreshHud()
        end)
        ctx:RegisterEvent("PLAYER_LEVEL_UP", function()
            SyncProgress(ctx.module, true)
            ScanQuestXP(ctx.module)
            RefreshHud()
        end)
        ctx:RegisterEvent("PLAYER_ENTERING_WORLD", function()
            SyncProgress(ctx.module, false)
            ScanQuestXP(ctx.module)
            RefreshHud()
        end)
        ctx:RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
            SyncProgress(ctx.module, false)
            RefreshHud()
        end)
        for _, event in ipairs({
            "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED",
            "QUEST_LOG_UPDATE", "QUEST_DATA_LOAD_RESULT",
        }) do
            ctx:RegisterEvent(event, function()
                ScanQuestXP(ctx.module)
                RefreshHud()
            end)
        end
        for _, event in ipairs({
            "PLAYER_MAX_LEVEL_UPDATE", "UPDATE_EXPANSION_LEVEL", "MAX_EXPANSION_LEVEL_UPDATED",
        }) do
            ctx:RegisterEvent(event, function()
                RefreshHud()
            end)
        end
    end
    if type(ctx.NewTicker) == "function" then
        ctx:NewTicker(1, function()
            if not hudState.visible then
                return
            end
            SyncProgress(ctx.module, false)
            RefreshHud()
        end)
    end
    if type(ctx.AddCleanup) == "function" then
        ctx:AddCleanup(function()
            if hudState.ctx == ctx then
                if hudState.frame and type(hudState.frame.Hide) == "function" then
                    pcall(hudState.frame.Hide, hudState.frame)
                end
                hudState.ctx = nil
                hudState.visible = false
            end
        end)
    end
end

-- Plan view -----------------------------------------------------------------

function Views.CreatePlan(page, ctx)
    local panel = { ctx = ctx, values = {} }

    local refreshButton = UI:CreateButton(page, {
        text = L.WM_LVL_BTN_REFRESH,
        width = 68,
        height = 22,
        variant = "ghost",
        point = "TOPRIGHT",
        relativeTo = page,
        relativePoint = "TOPRIGHT",
        x = -24,
        y = -2,
        onClick = function()
            if page.__wmRefresh then
                page.__wmRefresh()
            end
            RequestRefresh()
        end,
    })

    local function DoReset()
        local module = ctx.module
        local data = EnsureData(module)
        if data then
            local now = Now()
            data.progress = {
                sessionStart = now,
                sessionXP = 0,
                elapsed = 0,
                xpPerHour = 0,
                levelStart = now,
                sessionLevels = 0,
            }
            data.history = { levels = {} }
            SyncProgress(module, false)
            ScanQuestXP(module)
            local progress = data.progress
            progress.levelStart = now
            progress.sessionStart = now
            progress.sessionXP = 0
            progress.sessionLevels = 0
            progress.elapsed = 0
            progress.xpPerHour = 0
        end
        ctx:Print(L.WM_LVL_RESET_DONE)
        if page.__wmRefresh then
            page.__wmRefresh()
        end
        RequestRefresh()
    end

    UI:CreateButton(page, {
        text = L.WM_LVL_BTN_RESET,
        width = 88,
        height = 22,
        variant = "destructive",
        point = "TOPRIGHT",
        relativeTo = refreshButton,
        relativePoint = "TOPLEFT",
        x = -6,
        y = 0,
        onClick = function()
            UI:ShowConfirmDialog({
                message = L.WM_LVL_BTN_RESET,
                confirmText = L.WM_LVL_BTN_RESET,
                danger = true,
                onConfirm = DoReset,
            })
        end,
    })

    local statDefs = {
        { key = "level", label = L.WM_LVL_STAT_LEVEL },
        { key = "xp", label = L.WM_LVL_STAT_XP },
        { key = "rested", label = L.WM_LVL_STAT_RESTED },
        { key = "xph", label = L.WM_LVL_STAT_XPH },
        { key = "session", label = L.WM_LVL_STAT_SESSION },
        { key = "sessionXp", label = L.WM_LVL_STAT_SESSION_XP },
        { key = "zone", label = L.WM_LVL_STAT_ZONE },
        { key = "updated", label = L.WM_LVL_STAT_UPDATED },
    }
    local tileWidth, tileHeight, tileGapX, tileGapY = 219, 56, 18, 10
    for index, def in ipairs(statDefs) do
        local column = (index - 1) % 2
        local row = math.floor((index - 1) / 2)
        local tile = UI:CreatePanel(page, {
            variant = "card",
            width = tileWidth,
            height = tileHeight,
            x = column * (tileWidth + tileGapX),
            y = -38 - row * (tileHeight + tileGapY),
        })
        UI:CreateLabel(tile, {
            kind = "muted",
            text = def.label,
            x = 12,
            y = -8,
            width = tileWidth - 24,
            wrap = false,
        })
        panel.values[def.key] = UI:CreateLabel(tile, {
            kind = "bodyStrong",
            color = "text",
            text = L.WM_LVL_NONE,
            x = 12,
            y = -27,
            width = tileWidth - 24,
            wrap = false,
        })
    end

    local card = UI:CreatePanel(page, {
        variant = "card",
        width = 456,
        height = 254,
        x = 492,
        y = -38,
    })
    UI:CreateLabel(card, {
        kind = "sectionTitle",
        text = L.WM_LVL_SUMMARY_TITLE,
        x = 14,
        y = -12,
        width = 420,
    })
    panel.xpBar = UI:CreateProgressBar(card, {
        x = 14,
        y = -38,
        width = 428,
        height = 18,
        value = 0,
        text = L.WM_LVL_NONE,
        color = "accent",
    })

    local summaryDefs = {
        { key = "levelTime", label = L.WM_LVL_SUMMARY_LEVEL_TIME },
        { key = "sessionLevels", label = L.WM_LVL_SUMMARY_LEVELS },
        { key = "historyCount", label = L.WM_LVL_SUMMARY_HISTORY },
        { key = "last", label = L.WM_LVL_SUMMARY_LAST },
    }
    local sy = -76
    for _, def in ipairs(summaryDefs) do
        UI:CreateLabel(card, {
            kind = "label",
            text = def.label,
            x = 14,
            y = sy,
            width = 190,
        })
        panel.values[def.key] = UI:CreateLabel(card, {
            kind = "value",
            text = L.WM_LVL_NONE,
            x = 210,
            y = sy,
            width = 232,
            align = "right",
        })
        sy = sy - 34
    end

    function panel:Refresh()
        local module = ctx.module
        local data = EnsureData(module)
        local progress = data and data.progress or {}
        local history = data and data.history and data.history.levels or {}
        local now = Now()

        local level = tonumber(progress.level) or GetPlayerLevel()
        local xp = tonumber(progress.xp)
        local xpMax = tonumber(progress.xpMax)
        local xpPercent = tonumber(progress.xpPercent)
        if xp and xpMax and xpMax > 0 then
            xpPercent = math.min(100, math.max(0, (xp / xpMax) * 100))
        else
            xpPercent = 0
        end

        local sessionStart = tonumber(progress.sessionStart)
        local elapsed = tonumber(progress.elapsed) or 0
        if sessionStart and now > 0 then
            elapsed = math.max(0, now - sessionStart)
        end
        local sessionXP = tonumber(progress.sessionXP) or 0
        local xpPerHour = tonumber(progress.xpPerHour) or 0
        if elapsed > 0 then
            xpPerHour = math.floor(sessionXP * 3600 / elapsed)
        elseif sessionXP <= 0 then
            xpPerHour = 0
        end

        local levelStart = tonumber(progress.levelStart)
        local levelTime = 0
        if levelStart and now > 0 then
            levelTime = math.max(0, now - levelStart)
        end

        local lastRecord = history[#history]

        panel.values.level:SetText(level and tostring(math.floor(level)) or L.WM_LVL_NONE)
        local xpText
        if xp and xpMax and xpMax > 0 then
            xpText = string.format(L.WM_LVL_XP_FMT, math.floor(xp), math.floor(xpMax), xpPercent)
        else
            xpText = L.WM_LVL_NONE
        end
        panel.values.xp:SetText(xpText)
        panel.xpBar:SetValue(xpPercent / 100, xpText)
        if data and progress.rested ~= nil then
            panel.values.rested:SetText(FormatNumber(progress.rested))
        else
            panel.values.rested:SetText(L.WM_LVL_NONE)
        end
        if data then
            panel.values.xph:SetText(FormatNumber(xpPerHour))
        else
            panel.values.xph:SetText(L.WM_LVL_NONE)
        end
        if data then
            panel.values.session:SetText(FormatDuration(elapsed))
            panel.values.sessionXp:SetText(FormatNumber(sessionXP))
        else
            panel.values.session:SetText(L.WM_LVL_NONE)
            panel.values.sessionXp:SetText(L.WM_LVL_NONE)
        end
        local zone = type(progress.zone) == "string" and progress.zone or ""
        panel.values.zone:SetText(zone ~= "" and zone or L.WM_LVL_NONE)
        panel.values.updated:SetText(FormatTimestamp(progress.lastUpdate))

        panel.values.levelTime:SetText(levelStart and FormatDuration(levelTime) or L.WM_LVL_NONE)
        panel.values.sessionLevels:SetText(tostring(math.floor(tonumber(progress.sessionLevels) or 0)))
        panel.values.historyCount:SetText(tostring(#history))
        if lastRecord then
            panel.values.last:SetText(string.format(L.WM_LVL_LAST_FMT, math.floor(tonumber(lastRecord.level) or 0), FormatTimestamp(lastRecord.time)))
        else
            panel.values.last:SetText(L.WM_LVL_NONE)
        end
    end

    page.planPanel = panel
    page.__wmRefresh = function()
        panel:Refresh()
    end
    panel:Refresh()
end

function Views.RefreshPlan(page, ctx)
    if page and page.__wmRefresh then
        page.__wmRefresh()
    end
end

-- History view --------------------------------------------------------------

local function HistoryRecordClassInfo(record)
    local classInfo = UI.Data.ClassInfo(record.classToken or record.classFile, record.classID)
    if classInfo and classInfo.token and classInfo.token ~= "UNKNOWN" then
        return classInfo
    end
    local className = record.className or record.class
    if type(className) == "string" and className ~= "" then
        classInfo = UI.Data.ClassInfo(className)
        if classInfo and classInfo.token ~= "UNKNOWN" then
            return classInfo
        end
    end
    return {
        token = "UNKNOWN",
        name = record.className or record.class or L.WM_LVL_HISTORY_UNKNOWN_CLASS,
        icon = "Interface\\Icons\\INV_Misc_QuestionMark",
        color = { 0.62, 0.64, 0.68 },
    }
end

function Views.CreateHistory(page, ctx)
    local panel = { ctx = ctx }

    local historyBar = UI:CreateSectionBar(page, {
        title = string.format(L.WM_LVL_HISTORY_TITLE, 0),
        width = 924,
        x = 0,
        y = 0,
    })
    panel.titleBar = historyBar
    panel.title = historyBar.title
    if UI and type(UI.AttachTooltip) == "function" then
        pcall(UI.AttachTooltip, UI, historyBar, function()
            return {
                title = tostring(panel.title:GetText()),
                description = L.WM_LVL_HISTORY_HINT,
                width = 360,
            }
        end)
    end

    local listHolder = UI:CreatePanel(page, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 0, -32 },
            { "BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0 },
        },
    })

    local list = UI:CreateList(listHolder, {
        rowHeight = 46,
        rowWidth = 924,
        rightInset = 20,
        virtual = true,
        overscan = 3,
        name = "leveling.history.list",
        emptyText = L.WM_LVL_HISTORY_EMPTY,
        emptyX = 6,
        emptyY = -12,
        emptyWidth = 880,
        onBind = function(row, record)
            if not row.character then
                row.character = UI:CreateCharacterRow(row, {
                    width = 900,
                    height = 42,
                    x = 0,
                    y = -2,
                    twoLine = true,
                    showLevel = false,
                    showRealm = false,
                    showItemLevel = false,
                    showGold = false,
                    rightWidth = 160,
                })
                UI:AttachTooltip(row.character, function()
                    local entry = row.currentRecord
                    if type(entry) ~= "table" then
                        return nil
                    end
                    local classInfo = HistoryRecordClassInfo(entry)
                    local fields = {
                        { label = L.WM_LVL_HISTORY_CLASS, value = tostring(classInfo.name or "--") },
                        { label = L.WM_LVL_HISTORY_LEVEL, value = string.format(L.WM_LVL_LEVEL_FMT, math.floor(tonumber(entry.level) or 0)) },
                        { label = L.WM_LVL_HISTORY_TIME, value = FormatTimestamp(entry.time) },
                        { label = L.WM_LVL_HISTORY_DURATION, value = FormatDuration(entry.duration) },
                        { label = L.WM_LVL_HISTORY_ZONE, value = (type(entry.zone) == "string" and entry.zone ~= "" and entry.zone) or L.WM_LVL_NONE },
                    }
                    if type(entry.realm) == "string" and entry.realm ~= "" then
                        table.insert(fields, 2, { label = L.WM_LVL_HISTORY_REALM, value = entry.realm })
                    end
                    return {
                        title = tostring(entry.charName or L.WM_LVL_HISTORY_UNKNOWN_CHARACTER),
                        fields = fields,
                        width = 280,
                    }
                end)
            end
            row.currentRecord = record
            if type(record) == "table" then
                local classInfo = HistoryRecordClassInfo(record)
                local charName = record.charName
                if type(charName) ~= "string" or charName == "" then
                    if type(record.realm) == "string" and record.realm ~= "" then
                        charName = L.WM_LVL_HISTORY_UNKNOWN_CHARACTER .. "-" .. record.realm
                    else
                        charName = L.WM_LVL_HISTORY_UNKNOWN_CHARACTER
                    end
                end
                local zone = type(record.zone) == "string" and record.zone or ""
                local metaParts = {
                    tostring(classInfo.name or "--"),
                    string.format(L.WM_LVL_LEVEL_FMT, math.floor(tonumber(record.level) or 0)),
                    FormatTimestamp(record.time),
                }
                if zone ~= "" then
                    metaParts[#metaParts + 1] = zone
                end
                local durationText = FormatDuration(record.duration)
                row.character:SetCharacter({
                    name = tostring(charName),
                    classToken = record.classToken,
                    classFile = record.classToken,
                    classID = record.classID,
                    class = record.className,
                    meta = table.concat(metaParts, " · "),
                    rightText = string.format("%s %s", L.WM_LVL_HISTORY_DURATION, durationText),
                })
            else
                row.character:SetCharacter({ name = "", meta = "", rightText = "" })
            end
        end,
    })
    panel.list = list
    panel.table = list

    function panel:Refresh()
        local module = ctx.module
        local data = EnsureData(module)
        local levels = data and data.history and data.history.levels or {}
        local entries = {}
        for index = #levels, 1, -1 do
            local record = levels[index]
            if type(record) == "table" then
                entries[#entries + 1] = record
            end
        end
        panel.title:SetText(string.format(L.WM_LVL_HISTORY_TITLE, #levels))
        panel.list:SetData(entries)
    end

    page.__wmRefresh = function()
        panel:Refresh()
    end
    page.historyPanel = panel
    panel:Refresh()
end

function Views.RefreshHistory(page, ctx)
    if page and page.__wmRefresh then
        page.__wmRefresh()
    end
end
