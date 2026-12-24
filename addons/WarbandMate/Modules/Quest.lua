local addonName, ns = ...

local unpack = unpack or table.unpack

local function IsSecretValue(value)
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if ok and secret then
            return true
        end
    end
    return false
end

local function CleanNumber(value)
    if type(value) ~= "number" or IsSecretValue(value) then
        return nil
    end
    if value ~= value or value == math.huge or value == -math.huge then
        return nil
    end
    return value
end

local function CleanBool(value, default)
    if IsSecretValue(value) then
        return default
    end
    if value == nil then
        return default
    end
    return value and true or false
end

local function CallSingle(func, ...)
    if type(func) ~= "function" then
        return nil, false
    end
    local ok, value = pcall(func, ...)
    if not ok or IsSecretValue(value) then
        return nil, false
    end
    return value, true
end

local function ReadNumberFunc(func, default)
    if type(func) ~= "function" then
        return default, true
    end
    local value, ok = CallSingle(func)
    if not ok then
        return nil, false
    end
    if value == nil then
        return default, true
    end
    value = CleanNumber(value)
    if not value then
        return nil, false
    end
    return value, true
end

local function QuestID()
    local value = CallSingle(GetQuestID)
    return CleanNumber(value) or 0
end

local function QuestCall(func, questID)
    return CleanBool(CallSingle(func, questID), false)
end

local function IsRepeatable(questID)
    return QuestCall(C_QuestLog and C_QuestLog.IsRepeatableQuest, questID)
end

local function IsTrivial(questID)
    return QuestCall(C_QuestLog and C_QuestLog.IsQuestTrivial, questID)
end

local function IsAccountCompleted(questID)
    return QuestCall(C_QuestLog and C_QuestLog.IsQuestFlaggedCompletedOnAccount, questID)
end

local function IsShiftHeld()
    if type(IsShiftKeyDown) ~= "function" then
        return false
    end
    local ok, down = pcall(IsShiftKeyDown)
    return ok and down and true or false
end

local function GetQuestModule()
    if ns.Registry and type(ns.Registry.GetModule) == "function" then
        return ns.Registry:GetModule("quest")
    end
    return nil
end

local function ModuleFeatureEnabled(featureID)
    local module = GetQuestModule()
    local enabled = module and module.settings and module.settings.enabled
    return type(enabled) == "table" and enabled[featureID] == true
end

local function ShouldRun(ctx)
    if not ctx or not ctx:IsActive() then
        return false
    end
    if ctx:IsCombat() then
        return false
    end
    local pauseWithShift = ctx:GetOption("pauseWithShift")
    if pauseWithShift ~= false and IsShiftHeld() then
        return false
    end
    return true
end

local function ShouldAcceptQuest(ctx, questID, info)
    questID = CleanNumber(questID)
    if not questID or questID <= 0 then
        return false
    end
    local skipRepeatable = ctx:GetOption("skipRepeatable")
    local skipTrivial = ctx:GetOption("skipTrivial")
    local skipAccount = ctx:GetOption("skipAccountCompleted")

    local repeatable
    if type(info) == "table" then
        local frequency = CleanNumber(info.frequency) or 0
        local rowRepeatable = CleanBool(info.repeatable, nil)
        if rowRepeatable == true or frequency > 0 then
            repeatable = true
        end
    end
    if repeatable == nil then
        repeatable = IsRepeatable(questID)
    end
    if skipRepeatable and repeatable then
        return false
    end

    local trivial
    if type(info) == "table" and info.isTrivial ~= nil then
        trivial = CleanBool(info.isTrivial, false)
    else
        trivial = IsTrivial(questID)
    end
    if skipTrivial and trivial then
        return false
    end
    if skipAccount and not repeatable and IsAccountCompleted(questID) then
        return false
    end
    return true
end

local function AcceptCurrentQuest(ctx)
    if not ShouldRun(ctx) then
        return
    end
    local autoAccepted = false
    if type(QuestGetAutoAccept) == "function" then
        local value, ok = CallSingle(QuestGetAutoAccept)
        if not ok then
            return
        end
        autoAccepted = CleanBool(value, false)
    elseif _G.QuestFrame then
        autoAccepted = _G.QuestFrame.autoQuest and true or false
    end
    if autoAccepted then
        if type(AcknowledgeAutoAcceptQuest) == "function" then
            pcall(AcknowledgeAutoAcceptQuest)
        elseif type(CloseQuest) == "function" then
            pcall(CloseQuest)
        end
        return
    end
    local questID = QuestID()
    if not ShouldAcceptQuest(ctx, questID) then
        return
    end
    if type(QuestFlagsPVP) == "function" then
        local pvp, ok = CallSingle(QuestFlagsPVP)
        if not ok or CleanBool(pvp, false) then
            return
        end
    end
    if type(AcceptQuest) == "function" then
        pcall(AcceptQuest)
    end
end

local function ConfirmAccept(ctx, questID)
    if not ShouldRun(ctx) then
        return
    end
    local id = CleanNumber(questID)
    if not id or id <= 0 then
        id = QuestID()
    end
    if id and id > 0 and not ShouldAcceptQuest(ctx, id) then
        return
    end
    if type(ConfirmAcceptQuest) == "function" then
        pcall(ConfirmAcceptQuest)
    end
end

local function HasCompletedActiveQuest()
    if type(GetNumActiveQuests) ~= "function" then
        return false
    end
    local count, countOk = ReadNumberFunc(GetNumActiveQuests, 0)
    if not countOk or count <= 0 then
        return false
    end
    for index = 1, count do
        local ok, title, isComplete = pcall(GetActiveTitle, index)
        if ok and type(title) == "string" and not IsSecretValue(title)
            and CleanBool(isComplete, false) then
            return true
        end
    end
    return false
end

local function SelectCompletedActiveQuest(ctx)
    if not ShouldRun(ctx) or type(GetNumActiveQuests) ~= "function" then
        return false
    end
    local count, countOk = ReadNumberFunc(GetNumActiveQuests, 0)
    if not countOk or count <= 0 then
        return false
    end
    for index = 1, count do
        local ok, title, isComplete = pcall(GetActiveTitle, index)
        if ok and type(title) == "string" and not IsSecretValue(title)
            and CleanBool(isComplete, false) then
            if type(SelectActiveQuest) == "function" then
                pcall(SelectActiveQuest, index)
            end
            return true
        end
    end
    return false
end

local function AutoSelectAvailableQuest(ctx)
    if not ShouldRun(ctx) or type(GetNumAvailableQuests) ~= "function" then
        return false
    end
    local count, countOk = ReadNumberFunc(GetNumAvailableQuests, 0)
    if not countOk or count <= 0 then
        return false
    end
    for index = 1, count do
        local ok, isTrivial, frequency, repeatable, _, questID = pcall(GetAvailableQuestInfo, index)
        if ok then
            questID = CleanNumber(questID)
            local info = { isTrivial = isTrivial, frequency = frequency, repeatable = repeatable }
            if ShouldAcceptQuest(ctx, questID, info) then
                if type(SelectAvailableQuest) == "function" then
                    pcall(SelectAvailableQuest, index)
                end
                return true
            end
        end
    end
    return false
end

local function CompleteReward(ctx)
    if not ShouldRun(ctx) then
        return
    end
    local choices, choicesOk = ReadNumberFunc(GetNumQuestChoices, 0)
    if not choicesOk or choices > 1 then
        return
    end
    local money, moneyOk = ReadNumberFunc(GetQuestMoneyToGet, 0)
    if not moneyOk or money > 0 then
        return
    end
    local choice = choices == 1 and 1 or 0
    if _G.QuestInfoFrame then
        _G.QuestInfoFrame.itemChoice = choice
    end
    if type(GetQuestReward) == "function" then
        pcall(GetQuestReward, choice)
    end
end

local function CompleteProgress(ctx)
    if not ShouldRun(ctx) then
        return
    end
    local completable, completableOk = CallSingle(IsQuestCompletable)
    if not completableOk or not CleanBool(completable, false) then
        return
    end
    local money, moneyOk = ReadNumberFunc(GetQuestMoneyToGet, 0)
    if not moneyOk or money > 0 then
        return
    end
    if type(CompleteQuest) == "function" then
        pcall(CompleteQuest)
    end
end

local function SelectGossipActive(ctx)
    if not ShouldRun(ctx) then
        return false
    end
    local gossip = C_GossipInfo
    if not (gossip and gossip.GetActiveQuests and gossip.SelectActiveQuest) then
        return false
    end
    local ok, active = pcall(gossip.GetActiveQuests)
    if not ok or type(active) ~= "table" or IsSecretValue(active) then
        return false
    end
    for _, row in ipairs(active) do
        if type(row) == "table" and not IsSecretValue(row) then
            local questID = CleanNumber(row.questID)
            local isComplete = CleanBool(row.isComplete, false)
            if questID and questID > 0 and isComplete then
                pcall(gossip.SelectActiveQuest, questID)
                return true
            end
        end
    end
    return false
end

local function SelectGossipAvailable(ctx)
    if not ShouldRun(ctx) then
        return false
    end
    local gossip = C_GossipInfo
    if not (gossip and gossip.GetAvailableQuests and gossip.SelectAvailableQuest) then
        return false
    end
    local ok, available = pcall(gossip.GetAvailableQuests)
    if not ok or type(available) ~= "table" or IsSecretValue(available) then
        return false
    end
    for _, row in ipairs(available) do
        if type(row) == "table" and not IsSecretValue(row) then
            local questID = CleanNumber(row.questID)
            if questID and ShouldAcceptQuest(ctx, questID, row) then
                pcall(gossip.SelectAvailableQuest, questID)
                return true
            end
        end
    end
    return false
end

local function SelectSingleGossipOption(ctx)
    if not ShouldRun(ctx) then
        return false
    end
    local gossip = C_GossipInfo
    if not (gossip and gossip.GetOptions and gossip.SelectOption) then
        return false
    end
    local ok, options = pcall(gossip.GetOptions)
    if not ok or type(options) ~= "table" or IsSecretValue(options) or #options ~= 1 then
        return false
    end
    local option = options[1]
    if type(option) ~= "table" or IsSecretValue(option) then
        return false
    end
    local allowed = CleanBool(option.selectOptionWhenOnlyOption, false)
    local optionID = CleanNumber(option.gossipOptionID)
    if allowed and optionID then
        pcall(gossip.SelectOption, optionID)
        return true
    end
    return false
end

local function Delay(ctx, func)
    if ctx.NewTimer then
        ctx:NewTimer(0, func)
    else
        func()
    end
end

local function CreateQuestGlow(ctx)
    local tracker = _G.ObjectiveTrackerFrame
    if not tracker then
        return nil
    end
    local UI = ns.UI
    if not UI then
        return nil
    end
    local ok, frame = pcall(UI.CreatePanel, UI, tracker, {
        width = 100,
        height = 100,
        anchor = {
            { "TOPLEFT", tracker, "TOPLEFT", -8, 8 },
            { "BOTTOMRIGHT", tracker, "BOTTOMRIGHT", 8, -8 },
        },
        variant = "transparent",
    })
    if not ok or not frame then
        return nil
    end
    if frame.SetBackdrop then
        pcall(frame.SetBackdrop, frame, {
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 2,
        })
    end
    if frame.EnableMouse then
        pcall(frame.EnableMouse, frame, false)
    end
    if frame.SetFrameStrata and tracker.GetFrameStrata then
        pcall(frame.SetFrameStrata, frame, tracker:GetFrameStrata() or "LOW")
    end
    if frame.SetFrameLevel and tracker.GetFrameLevel then
        pcall(frame.SetFrameLevel, frame, (tonumber(tracker:GetFrameLevel()) or 1) + 1)
    end
    local accent = UI.GetColor and UI:GetColor("accent") or { 1, 0.82, 0.25 }
    local phase = 0
    if frame.SetScript then
        pcall(frame.SetScript, frame, "OnUpdate", function(self, delta)
            phase = (phase + (tonumber(delta) or 0) * 2.4) % (math.pi * 2)
            local alpha = 0.45 + 0.35 * math.sin(phase)
            if self.SetBackdropBorderColor then
                pcall(self.SetBackdropBorderColor, self, accent[1], accent[2], accent[3], alpha)
            end
            if self.SetBackdropColor then
                pcall(self.SetBackdropColor, self, accent[1], accent[2], accent[3], 0.02 + 0.03 * alpha)
            end
        end)
    end
    if frame.Hide then
        pcall(frame.Hide, frame)
    end
    return frame
end

local QUEST_FREQUENCY_LABELS = {
    [1] = { en = "Daily", zh = "日常" },
    [2] = { en = "Weekly", zh = "周常" },
    [3] = { en = "Scheduled", zh = "周期" },
}

local QUEST_CLASSIFICATION_LABELS = {
    [0] = { en = "Important", zh = "重要" },
    [1] = { en = "Legendary", zh = "传说" },
    [2] = { en = "Campaign", zh = "战役" },
    [3] = { en = "Calling", zh = "召唤" },
    [4] = { en = "Meta", zh = "综合" },
    [5] = { en = "Recurring", zh = "重复" },
    [6] = { en = "Questline", zh = "任务线" },
    [7] = { en = "Normal", zh = "普通" },
    [8] = { en = "Bonus Objective", zh = "额外目标" },
    [9] = { en = "Threat", zh = "威胁" },
    [10] = { en = "World Quest", zh = "世界任务" },
}

local function QuestLogTypeLabel(quest)
    if type(quest) ~= "table" then
        return ns.T("Quest", "任务")
    end
    local frequency = tonumber(quest.frequency) or 0
    local freqDef = QUEST_FREQUENCY_LABELS[frequency]
    if freqDef and frequency > 0 then
        return ns.T(freqDef.en, freqDef.zh)
    end
    local classification = tonumber(quest.classification)
    local classDef = classification and QUEST_CLASSIFICATION_LABELS[classification] or nil
    if classDef then
        return ns.T(classDef.en, classDef.zh)
    end
    return ns.T("Quest", "任务")
end

local function IsRepeatableQuest(quest)
    if type(quest) ~= "table" then
        return false
    end
    local frequency = tonumber(quest.frequency) or 0
    if frequency > 0 then
        return true
    end
    local classification = tonumber(quest.classification) or -1
    return classification == 3 or classification == 5 or classification == 10
end

local function QuestLogTimestamp(timestamp)
    timestamp = tonumber(timestamp)
    if not timestamp or timestamp <= 0 then
        return "·"
    end
    if type(date) == "function" then
        local ok, text = pcall(date, "%Y-%m-%d %H:%M", timestamp)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    return tostring(math.floor(timestamp))
end

local function GetRosterServiceForQuestLog()
    if type(ns.RosterService) == "table" then
        return ns.RosterService
    end
    if type(WarbandMateAPI) == "table" and type(WarbandMateAPI.GetService) == "function" then
        local ok, service = pcall(WarbandMateAPI.GetService, WarbandMateAPI, "roster")
        if ok and type(service) == "table" then
            return service
        end
    end
    return nil
end

local function BuildQuestLogView()
    local state = {
        panel = nil,
        ctx = nil,
        search = "",
        readyOnly = false,
        repeatableOnly = false,
        sortColumn = "quest",
        sortAscending = true,
        titles = {},
        entries = {},
        chars = {},
        rows = {},
        hiddenColumns = {},
        columns = {},
        table = nil,
    }

    local function GetEntries()
        local service = GetRosterServiceForQuestLog()
        if service and type(service.GetEntries) == "function" then
            local ok, entries = pcall(service.GetEntries, service)
            if ok and type(entries) == "table" then
                return entries
            end
        end
        return {}
    end

    local function GetTitles()
        local service = GetRosterServiceForQuestLog()
        if service and type(service.GetQuestTitles) == "function" then
            local ok, titles = pcall(service.GetQuestTitles, service)
            if ok and type(titles) == "table" then
                return titles
            end
        end
        return {}
    end

    local function QuestTitle(questID, fallback)
        local title = state.titles[questID] or state.titles[tostring(questID)]
        if type(title) == "string" and title ~= "" then
            return title
        end
        if type(fallback) == "string" and fallback ~= "" then
            return fallback
        end
        return string.format(ns.T("Quest #%d", "任务 #%d"), tonumber(questID) or 0)
    end

    local function QuestMatches(row)
        local quest = row.quest or {}
        if state.readyOnly and not quest.ready then
            return false
        end
        if state.repeatableOnly and not IsRepeatableQuest(quest) then
            return false
        end
        if state.search ~= "" then
            local needle = string.lower(state.search)
            local char = row.char or {}
            local haystack = string.lower(table.concat({
                tostring(row.title or ""),
                tostring(row.questID or ""),
                tostring(char.name or ""),
                tostring(char.realm or ""),
            }, " "))
            if not haystack:find(needle, 1, true) then
                return false
            end
        end
        return true
    end

    local function SortValue(entry, columnKey)
        local quest = entry.quest or {}
        if columnKey == "level" then
            return tonumber(quest.level) or 0
        elseif columnKey == "type" then
            return string.lower(QuestLogTypeLabel(quest))
        elseif columnKey == "ready" then
            return quest.ready and 1 or 0
        elseif columnKey == "updated" then
            return tonumber(entry.updatedAt) or 0
        end
        return string.lower(tostring(entry.title or ""))
    end

    local function CompareQuests(a, b)
        local columnKey = state.sortColumn or "quest"
        local va, vb = SortValue(a, columnKey), SortValue(b, columnKey)
        if type(va) == "number" and type(vb) == "number" then
            if va ~= vb then
                if state.sortAscending then
                    return va < vb
                end
                return va > vb
            end
        elseif va ~= vb then
            if state.sortAscending then
                return va < vb
            end
            return va > vb
        end
        return string.lower(tostring(a.title or "")) < string.lower(tostring(b.title or ""))
    end

    local Refresh

    local function SortByColumn(columnKey)
        if state.sortColumn == columnKey then
            state.sortAscending = not state.sortAscending
        else
            state.sortColumn = columnKey
            state.sortAscending = true
        end
        if Refresh then
            Refresh(state.panel, ns.UI)
        end
    end

    local function BuildFilterGroups(panel, UI)
        return {
            {
                key = "ready",
                title = ns.T("Turn-in", "交付"),
                mode = "toggle",
                options = function()
                    return {
                        { value = "only", text = ns.T("Ready to turn in only", "仅可交付任务") },
                    }
                end,
                getValue = function()
                    return state.readyOnly and "only" or ""
                end,
                onSelect = function(value)
                    state.readyOnly = value == "only"
                    Refresh(panel, UI)
                end,
            },
            {
                key = "repeatable",
                title = ns.T("Repeatable", "重复任务"),
                mode = "toggle",
                options = function()
                    return {
                        { value = "only", text = ns.T("Daily / weekly / recurring only", "仅日常/周常/重复任务") },
                    }
                end,
                getValue = function()
                    return state.repeatableOnly and "only" or ""
                end,
                onSelect = function(value)
                    state.repeatableOnly = value == "only"
                    Refresh(panel, UI)
                end,
            },
        }
    end

    local function BuildQuestLogColumns(UI)
        local dir = state.sortAscending and "asc" or "desc"
        local function SortDir(key)
            return state.sortColumn == key and dir or nil
        end
        local function OnClick(key)
            return function()
                SortByColumn(key)
            end
        end
        local function HeaderTooltip(title, text)
            return function()
                return {
                    title = title,
                    description = text,
                    width = 260,
                }
            end
        end
        return {
            {
                key = "quest",
                title = ns.T("Quest", "任务"),
                label = ns.T("Quest", "任务"),
                width = 380,
                minWidth = 240,
                maxWidth = 520,
                padding = 4,
                headerIndent = 4,
                align = "left",
                kind = "body",
                color = "value",
                required = true,
                configurable = false,
                sortable = true,
                sortDir = SortDir("quest"),
                onClick = OnClick("quest"),
                aggregate = "count",
                aggregateTitle = ns.T("Quest", "任务"),
                aggregateDescription = ns.T(
                    "Number of quests after filters are applied.",
                    "当前筛选后的任务数量。"),
                tooltip = HeaderTooltip(ns.T("Quest", "任务"),
                    ns.T("Quest log entries across characters. Click to sort by quest name.",
                        "跨角色任务日志条目。点击按任务名称排序。")),
            },
            {
                key = "level",
                title = ns.T("Level", "等级"),
                label = ns.T("Level", "等级"),
                width = 64,
                padding = 2,
                align = "right",
                color = "good",
                configurable = true,
                sortable = true,
                sortDir = SortDir("level"),
                onClick = OnClick("level"),
                aggregate = "none",
                tooltip = HeaderTooltip(ns.T("Level", "等级"),
                    ns.T("Quest level. Click to sort.", "任务等级。点击排序。")),
            },
            {
                key = "type",
                title = ns.T("Type", "类型"),
                label = ns.T("Type", "类型"),
                width = 150,
                padding = 4,
                align = "left",
                color = "value",
                configurable = true,
                sortable = true,
                sortDir = SortDir("type"),
                onClick = OnClick("type"),
                aggregate = "none",
                tooltip = HeaderTooltip(ns.T("Type", "类型"),
                    ns.T("Quest frequency or classification. Click to sort.",
                        "任务频率或分类。点击排序。")),
            },
            {
                key = "ready",
                title = ns.T("Ready", "可交付"),
                label = ns.T("Ready", "可交付"),
                width = 96,
                padding = 2,
                align = "center",
                color = "good",
                configurable = true,
                sortable = true,
                sortDir = SortDir("ready"),
                onClick = OnClick("ready"),
                aggregate = "count",
                aggregateValue = function(entry)
                    if type(entry) == "table" and type(entry.quest) == "table"
                        and entry.quest.ready then
                        return 1
                    end
                    return nil
                end,
                aggregateFormat = function(value)
                    return tostring(math.floor(tonumber(value) or 0))
                end,
                aggregateTitle = ns.T("Ready", "可交付"),
                aggregateDescription = ns.T(
                    "Number of ready-to-turn-in quests after filters are applied.",
                    "当前筛选后可交付任务的数量。"),
                tooltip = HeaderTooltip(ns.T("Ready", "可交付"),
                    ns.T("Quests ready to turn in. Click to sort.", "可交付的任务。点击排序。")),
            },
            {
                key = "updated",
                title = ns.T("Updated", "更新时间"),
                label = ns.T("Updated", "更新时间"),
                width = 132,
                padding = 4,
                align = "left",
                color = "muted",
                configurable = true,
                sortable = true,
                sortDir = SortDir("updated"),
                onClick = OnClick("updated"),
                aggregate = "none",
                tooltip = HeaderTooltip(ns.T("Updated", "更新时间"),
                    ns.T("Quest log snapshot time. Click to sort.", "任务日志快照时间。点击排序。")),
            },
        }
    end

    local function BuildQuestCell(row, column, UI)
        local quest = row.quest or {}
        if column.key == "quest" then
            return { text = row.title or "?", color = "value", kind = "body" }
        elseif column.key == "level" then
            return { text = tostring(tonumber(quest.level) or 0), color = "good" }
        elseif column.key == "type" then
            local color = "muted"
            local frequency = tonumber(quest.frequency) or 0
            local classification = tonumber(quest.classification) or -1
            if frequency > 0 then
                color = "value"
            elseif classification == 2 or classification == 3 or classification == 10 then
                color = "accent"
            elseif classification == 6 or classification == 1 then
                color = "value"
            end
            return { text = QuestLogTypeLabel(quest), color = color }
        elseif column.key == "ready" then
            if quest.ready then
                return { text = ns.T("Ready", "可交付"), color = "good" }
            end
            return { text = "·", color = "muted" }
        elseif column.key == "updated" then
            return { text = QuestLogTimestamp(row.updatedAt), color = "muted" }
        end
        return { text = "·", color = "muted" }
    end

    local function BuildQuestTooltip(row, UI)
        local char = row.char or {}
        local quest = row.quest or {}
        local lines = {}
        lines[#lines + 1] = string.format(ns.T("Character: %s · %s", "角色：%s · %s"),
            tostring(char.name or "?"), tostring(char.realm or "?"))
        lines[#lines + 1] = string.format(ns.T("Quest ID: %d", "任务 ID：%d"),
            tonumber(row.questID) or 0)
        local level = tonumber(quest.level) or 0
        if level > 0 then
            lines[#lines + 1] = string.format(ns.T("Level %d", "等级 %d"), level)
        end
        lines[#lines + 1] = string.format(ns.T("Type: %s", "类型：%s"), QuestLogTypeLabel(quest))
        lines[#lines + 1] = quest.ready
            and ns.T("Status: ready to turn in", "状态：可交付")
            or ns.T("Status: in progress", "状态：进行中")
        if tonumber(quest.campaignID) and tonumber(quest.campaignID) > 0 then
            lines[#lines + 1] = string.format(ns.T("Campaign ID: %d", "战役 ID：%d"),
                tonumber(quest.campaignID))
        end
        if tonumber(row.updatedAt) then
            lines[#lines + 1] = string.format(ns.T("Updated: %s", "更新时间：%s"),
                QuestLogTimestamp(row.updatedAt))
        end
        return {
            title = row.title or QuestTitle(row.questID),
            description = table.concat(lines, "\n"),
            width = 360,
        }
    end

    Refresh = function(panel, UI)
        if not panel then
            return
        end
        UI = UI or ns.UI
        if not UI then
            return
        end
        local entries = GetEntries()
        local titles = GetTitles()
        state.entries = entries
        state.titles = titles

        local charGroups = {}
        for _, entry in ipairs(entries) do
            local questLog = type(entry.questLog) == "table" and entry.questLog or nil
            local quests = questLog and type(questLog.quests) == "table" and questLog.quests or nil
            if quests then
                local charKey = entry.key or entry.name
                local questRows = {}
                for rawID, quest in pairs(quests) do
                    if type(quest) == "table" then
                        local questID = tonumber(rawID) or rawID
                        local row = {
                            type = "quest",
                            key = "quest:" .. tostring(charKey) .. ":" .. tostring(questID),
                            charKey = charKey,
                            char = entry,
                            questID = questID,
                            title = QuestTitle(questID),
                            quest = quest,
                            updatedAt = tonumber(questLog.updatedAt) or tonumber(entry.lastSeen) or 0,
                        }
                        if QuestMatches(row) then
                            questRows[#questRows + 1] = row
                        end
                    end
                end
                if #questRows > 0 then
                    table.sort(questRows, CompareQuests)
                    local charName = tostring(entry.name or "?")
                    local realm = tostring(entry.realm or "")
                    local label = realm ~= "" and (charName .. " · " .. realm) or charName
                    local groupRow = {
                        type = "character",
                        key = "char:" .. tostring(charKey),
                        char = entry,
                        count = #questRows,
                        members = questRows,
                        label = label,
                        updatedAt = tonumber(questLog.updatedAt) or 0,
                    }
                    charGroups[#charGroups + 1] = groupRow
                end
            end
        end
        table.sort(charGroups, function(a, b)
            local an = string.lower(tostring(a.char and a.char.name or a.label or ""))
            local bn = string.lower(tostring(b.char and b.char.name or b.label or ""))
            if an ~= bn then
                return an < bn
            end
            return string.lower(tostring(a.label or "")) < string.lower(tostring(b.label or ""))
        end)

        local rows = {}
        local questRows = {}
        local chars = {}
        for _, groupRow in ipairs(charGroups) do
            chars[#chars + 1] = groupRow
            rows[#rows + 1] = groupRow
            for _, questRow in ipairs(groupRow.members) do
                rows[#rows + 1] = questRow
                questRows[#questRows + 1] = questRow
            end
        end
        state.chars = chars
        state.rows = rows

        local columns = BuildQuestLogColumns(UI)
        state.columns = columns
        panel.questLogRows = rows
        panel.questLogChars = chars
        panel.questLogColumns = columns
        if panel.questLogBar then
            panel.questLogBar:SetStat("")
        end
        if state.table then
            state.table:Update(columns, rows, questRows)
        end
    end

    local view = {
        id = "quest.log",
        title = ns.T("Quest Log", "任务日志"),
        create = function(panel, ctx)
            local UI = ns.UI
            if not UI then
                return
            end
            state.panel = panel
            state.ctx = ctx
            panel.questLogState = state

            local bar = UI:CreateSectionBar(panel, {
                title = ns.T("Quest Log", "任务日志"),
                stat = "",
                width = 260,
                x = 0,
                y = 0,
            })
            panel.questLogBar = bar

            state.table = UI:CreateDataTable(panel, {
                name = "questLogTable",
                width = 948,
                rowWidth = 928,
                topOffset = -32,
                bottomOffset = 10,
                toolbarY = 0,
                headerHeight = 26,
                footerHeight = 26,
                rowHeight = 28,
                columnConfig = true,
                hiddenColumns = state.hiddenColumns,
                emptyText = ns.T(
                    "No quest log data matches these filters. Log in on each character or refresh the snapshot to record quest logs.",
                    "没有符合筛选条件的任务日志数据。请逐个登录角色或刷新快照以记录任务日志。"),
                search = {
                    width = 190,
                    placeholder = ns.T("Search quest or character", "搜索任务或角色"),
                    value = state.search,
                    onChange = function(value)
                        state.search = type(value) == "string" and value or ""
                        Refresh(panel, UI)
                    end,
                },
                filters = function()
                    return BuildFilterGroups(panel, UI)
                end,
                onRefresh = function()
                    local service = GetRosterServiceForQuestLog()
                    if service and type(service.Refresh) == "function" then
                        pcall(service.Refresh, service, { source = "questlog_refresh" })
                    end
                    Refresh(panel, UI)
                end,
                getRowKind = function(entry)
                    if entry and entry.type == "character" then
                        return "group"
                    end
                    return "data"
                end,
                groupHeader = function(entry)
                    return {
                        label = entry.label or tostring(entry.char and entry.char.name or ""),
                        color = "section",
                    }
                end,
                getCell = function(entry, column)
                    if entry and entry.type == "character" then
                        return { text = "", color = "muted" }
                    end
                    return BuildQuestCell(entry, column, UI)
                end,
                rowTooltip = function(entry)
                    if type(entry) ~= "table" then
                        return nil
                    end
                    if entry.type == "character" then
                        local char = entry.char or {}
                        return {
                            title = tostring(char.name or entry.label or "?"),
                            description = string.format(ns.T(
                                "Quest log snapshot with %d quests. Updated: %s",
                                "任务日志快照共 %d 个任务。更新时间：%s"),
                                tonumber(entry.count) or 0,
                                QuestLogTimestamp(entry.updatedAt)),
                            width = 320,
                        }
                    end
                    return BuildQuestTooltip(entry, UI)
                end,
            })
            panel.questLogGrid = state.table
            panel.questLogTable = state.table

            Refresh(panel, UI)
        end,
        refresh = function(panel, ctx)
            state.panel = panel
            state.ctx = ctx
            Refresh(panel, ns.UI)
        end,
    }
    view._state = state
    return view
end

local lastSharedQuest = 0
local lastSharedAt = 0

WarbandMateAPI:DefineModule({
    id = "quest",
    api = 1,
    title = ns.T("Quests", "任务"),
    description = ns.T("Quest log overview across characters plus quick confirmation options for accepting and turning in quests.", "跨角色任务日志总览，以及任务接受与交付的快捷确认设置。"),
    category = "adventure",
    order = 50,
    keywords = { "quest", "quests", "quest log", "accept", "turn in", "glow", "share", "任务", "任务日志", "接受", "交付", "分享" },
    hasSettings = true,
    views = { BuildQuestLogView() },
    owns = {},
    features = {
        {
            id = "quest.autoAccept",
            group = ns.T("Quest Dialog", "任务对话"),
            order = 10,
            name = ns.T("Auto Accept Quests", "自动接受任务"),
            description = ns.T("Automatically accept a quest when the quest detail appears. Skipped during combat.", "任务详情出现时自动接受任务，战斗中跳过。"),
            default = false,
            keywords = { "quest", "accept", "auto", "任务", "接受" },
            options = {
                {
                    key = "skipTrivial",
                    type = "boolean",
                    default = true,
                    name = ns.T("Skip Trivial Quests", "跳过低等级任务"),
                    description = ns.T("Do not auto-accept quests that are far below your level.", "不自动接受等级明显低于角色的任务。"),
                },
                {
                    key = "skipRepeatable",
                    type = "boolean",
                    default = false,
                    name = ns.T("Skip Repeatable Quests", "跳过可重复任务"),
                    description = ns.T("Do not auto accept daily, weekly, or other repeatable quests.", "不自动接受日常、周常等可重复任务。"),
                },
                {
                    key = "skipAccountCompleted",
                    type = "boolean",
                    default = false,
                    name = ns.T("Skip Account-Completed Quests", "跳过账号已完成任务"),
                    description = ns.T("Do not auto accept non-repeatable quests that this account has already completed.", "不自动接受本账号已经完成过的非重复任务。"),
                },
                {
                    key = "pauseWithShift",
                    type = "boolean",
                    default = true,
                    name = ns.T("Hold Shift to Pause Automation", "按住 Shift 暂停自动交互"),
                    description = ns.T("Skip quest automation while Shift is held so you can read or choose dialogue manually.", "按住 Shift 时暂停自动接受/交付任务，方便手动查看或选择对话。"),
                },
            },
            activate = function(ctx)
                ctx:RegisterEvent("QUEST_DETAIL", function(event, questID)
                    if not ShouldRun(ctx) then
                        return
                    end
                    Delay(ctx, function()
                        AcceptCurrentQuest(ctx)
                    end)
                end)
                ctx:RegisterEvent("QUEST_ACCEPT_CONFIRM", function(event, questID)
                    if not ShouldRun(ctx) then
                        return
                    end
                    Delay(ctx, function()
                        ConfirmAccept(ctx, questID)
                    end)
                end)
                ctx:RegisterEvent("QUEST_GREETING", function()
                    if not ShouldRun(ctx) then
                        return
                    end
                    Delay(ctx, function()
                        if ModuleFeatureEnabled("quest.autoTurnIn") and HasCompletedActiveQuest() then
                            return
                        end
                        AutoSelectAvailableQuest(ctx)
                    end)
                end)
                ctx:RegisterEvent("GOSSIP_SHOW", function()
                    if not ShouldRun(ctx) then
                        return
                    end
                    Delay(ctx, function()
                        if ModuleFeatureEnabled("quest.autoTurnIn") and HasCompletedActiveQuest() then
                            return
                        end
                        SelectGossipAvailable(ctx)
                    end)
                end)
            end,
        },
        {
            id = "quest.autoTurnIn",
            group = ns.T("Quest Dialog", "任务对话"),
            order = 20,
            name = ns.T("Auto Turn In Quests", "自动交付任务"),
            description = ns.T("Automatically turn in completed quests that have no reward choices. Skipped during combat and when a reward choice is required.", "自动交付没有可选奖励的已完成任务，战斗中或需要选择奖励时跳过。"),
            default = false,
            keywords = { "quest", "turn in", "complete", "任务", "交付", "完成" },
            options = {
                {
                    key = "autoGossip",
                    type = "boolean",
                    default = false,
                    name = ns.T("Auto Select Single Gossip Options", "自动选择唯一闲谈选项"),
                    description = ns.T("Select a gossip option only when the NPC offers exactly one option and the game marks it as safe to auto-select.", "仅当 NPC 只提供一个选项且游戏标记为可安全自动选择时自动选择。"),
                },
                {
                    key = "pauseWithShift",
                    type = "boolean",
                    default = true,
                    name = ns.T("Hold Shift to Pause Automation", "按住 Shift 暂停自动交互"),
                    description = ns.T("Skip quest automation while Shift is held so you can read or choose dialogue manually.", "按住 Shift 时暂停自动接受/交付任务，方便手动查看或选择对话。"),
                },
            },
            activate = function(ctx)
                ctx:RegisterEvent("QUEST_COMPLETE", function()
                    if not ShouldRun(ctx) then
                        return
                    end
                    Delay(ctx, function()
                        CompleteReward(ctx)
                    end)
                end)
                ctx:RegisterEvent("QUEST_PROGRESS", function()
                    if not ShouldRun(ctx) then
                        return
                    end
                    Delay(ctx, function()
                        CompleteProgress(ctx)
                    end)
                end)
                ctx:RegisterEvent("QUEST_GREETING", function()
                    if not ShouldRun(ctx) then
                        return
                    end
                    Delay(ctx, function()
                        if not SelectCompletedActiveQuest(ctx)
                            and ctx:GetOption("autoGossip") then
                            SelectSingleGossipOption(ctx)
                        end
                    end)
                end)
                ctx:RegisterEvent("GOSSIP_SHOW", function()
                    if not ShouldRun(ctx) then
                        return
                    end
                    Delay(ctx, function()
                        if not SelectGossipActive(ctx)
                            and ctx:GetOption("autoGossip") then
                            SelectSingleGossipOption(ctx)
                        end
                    end)
                end)
            end,
        },
        {
            id = "quest.combatGlow",
            group = ns.T("Quest HUD", "任务界面"),
            order = 30,
            name = ns.T("Combat Quest Tracker Glow", "战斗任务追踪器高亮"),
            description = ns.T("Adds a pulsing gold highlight around the quest tracker while you are in combat.", "在战斗期间为任务追踪器添加脉冲金色高亮边框。"),
            default = false,
            keywords = { "quest", "glow", "combat", "tracker", "任务", "高亮", "战斗", "追踪" },
            activate = function(ctx)
                local frame = CreateQuestGlow(ctx)
                local function Update()
                    if not ctx:IsActive() or not frame then
                        return
                    end
                    local shown = ctx:IsCombat()
                    if frame.SetShown then
                        pcall(frame.SetShown, frame, shown)
                    elseif shown then
                        if frame.Show then pcall(frame.Show, frame) end
                    elseif frame.Hide then
                        pcall(frame.Hide, frame)
                    end
                end
                ctx:RegisterEvent("PLAYER_REGEN_DISABLED", Update)
                ctx:RegisterEvent("PLAYER_REGEN_ENABLED", Update)
                ctx:RegisterEvent("PLAYER_ENTERING_WORLD", Update)
                Update()
                ctx:AddCleanup(function()
                    if frame and frame.Hide then
                        pcall(frame.Hide, frame)
                    end
                    if frame and frame.SetScript then
                        pcall(frame.SetScript, frame, "OnUpdate", nil)
                    end
                end)
            end,
        },
        {
            id = "quest.share",
            group = ns.T("Quest HUD", "任务界面"),
            order = 40,
            name = ns.T("Share Accepted Quests", "自动分享任务"),
            description = ns.T("When in a party or raid, share a quest automatically after you accept it. Some quests cannot be shared and are refused by the client.", "在队伍或团队中接取任务后自动分享；部分任务客户端会拒绝分享。"),
            default = false,
            keywords = { "quest", "share", "party", "任务", "分享", "队伍" },
            activate = function(ctx)
                ctx:RegisterEvent("QUEST_ACCEPTED", function(event, questID)
                    questID = tonumber(questID)
                    if not questID or questID <= 0 then
                        return
                    end
                    if type(IsInGroup) ~= "function" or not IsInGroup() then
                        return
                    end
                    if ctx:IsCombat() then
                        return
                    end
                    local now = type(GetTime) == "function" and (GetTime() or 0) or 0
                    if questID == lastSharedQuest and now - lastSharedAt < 5 then
                        return
                    end
                    lastSharedQuest, lastSharedAt = questID, now
                    if type(ShareQuest) == "function" then
                        pcall(ShareQuest, questID)
                    end
                end)
            end,
        },
    },
})
