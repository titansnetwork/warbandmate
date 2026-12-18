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
    return type(IsShiftKeyDown) == "function" and IsShiftKeyDown() and true or false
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

local function ShouldRun(ctx, requireShift)
    if not ctx or not ctx:IsActive() then
        return false
    end
    if ctx:IsCombat() then
        return false
    end
    if requireShift and not IsShiftHeld() then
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

local function AcceptCurrentQuest(ctx, requireShift)
    if not ShouldRun(ctx, requireShift) then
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

local function ConfirmAccept(ctx, questID, requireShift)
    if not ShouldRun(ctx, requireShift) then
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

local function SelectCompletedActiveQuest(ctx, requireShift)
    if not ShouldRun(ctx, requireShift) or type(GetNumActiveQuests) ~= "function" then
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

local function SelectAvailableQuest(ctx, requireShift)
    if not ShouldRun(ctx, requireShift) or type(GetNumAvailableQuests) ~= "function" then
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

local function CompleteReward(ctx, requireShift)
    if not ShouldRun(ctx, requireShift) then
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

local function CompleteProgress(ctx, requireShift)
    if not ShouldRun(ctx, requireShift) then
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

local function SelectGossipActive(ctx, requireShift)
    if not ShouldRun(ctx, requireShift) then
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

local function SelectGossipAvailable(ctx, requireShift)
    if not ShouldRun(ctx, requireShift) then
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

local function SelectSingleGossipOption(ctx, requireShift)
    if not ShouldRun(ctx, requireShift) then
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

local lastSharedQuest = 0
local lastSharedAt = 0

WarbandMateAPI:DefineModule({
    id = "quest",
    api = 1,
    title = ns.T("Quests", "任务"),
    description = ns.T("Quick confirmation options for accepting and turning in quests.", "任务接受与交付的快捷确认设置。"),
    category = "quests",
    order = 10,
    keywords = { "quest", "quests", "accept", "turn in", "glow", "share", "任务", "接受", "交付", "分享" },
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
                    key = "requireShift",
                    type = "boolean",
                    default = false,
                    name = ns.T("Hold Shift for Automation", "按住 Shift 才自动交互"),
                    description = ns.T("Only run quest automation while Shift is held.", "仅在按住 Shift 时执行任务辅助。"),
                },
            },
            activate = function(ctx)
                ctx:RegisterEvent("QUEST_DETAIL", function(event, questID)
                    if not ShouldRun(ctx, ctx:GetOption("requireShift")) then
                        return
                    end
                    Delay(ctx, function()
                        AcceptCurrentQuest(ctx, ctx:GetOption("requireShift"))
                    end)
                end)
                ctx:RegisterEvent("QUEST_ACCEPT_CONFIRM", function(event, questID)
                    if not ShouldRun(ctx, ctx:GetOption("requireShift")) then
                        return
                    end
                    Delay(ctx, function()
                        ConfirmAccept(ctx, questID, ctx:GetOption("requireShift"))
                    end)
                end)
                ctx:RegisterEvent("QUEST_GREETING", function()
                    if not ShouldRun(ctx, ctx:GetOption("requireShift")) then
                        return
                    end
                    Delay(ctx, function()
                        if ModuleFeatureEnabled("quest.autoTurnIn") and HasCompletedActiveQuest() then
                            return
                        end
                        SelectAvailableQuest(ctx, ctx:GetOption("requireShift"))
                    end)
                end)
                ctx:RegisterEvent("GOSSIP_SHOW", function()
                    if not ShouldRun(ctx, ctx:GetOption("requireShift")) then
                        return
                    end
                    Delay(ctx, function()
                        if ModuleFeatureEnabled("quest.autoTurnIn") and HasCompletedActiveQuest() then
                            return
                        end
                        SelectGossipAvailable(ctx, ctx:GetOption("requireShift"))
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
                    key = "requireShift",
                    type = "boolean",
                    default = false,
                    name = ns.T("Hold Shift for Automation", "按住 Shift 才自动交互"),
                    description = ns.T("Only run quest automation while Shift is held.", "仅在按住 Shift 时执行任务辅助。"),
                },
            },
            activate = function(ctx)
                ctx:RegisterEvent("QUEST_COMPLETE", function()
                    if not ShouldRun(ctx, ctx:GetOption("requireShift")) then
                        return
                    end
                    Delay(ctx, function()
                        CompleteReward(ctx, ctx:GetOption("requireShift"))
                    end)
                end)
                ctx:RegisterEvent("QUEST_PROGRESS", function()
                    if not ShouldRun(ctx, ctx:GetOption("requireShift")) then
                        return
                    end
                    Delay(ctx, function()
                        CompleteProgress(ctx, ctx:GetOption("requireShift"))
                    end)
                end)
                ctx:RegisterEvent("QUEST_GREETING", function()
                    if not ShouldRun(ctx, ctx:GetOption("requireShift")) then
                        return
                    end
                    Delay(ctx, function()
                        if not SelectCompletedActiveQuest(ctx, ctx:GetOption("requireShift"))
                            and ctx:GetOption("autoGossip") then
                            SelectSingleGossipOption(ctx, ctx:GetOption("requireShift"))
                        end
                    end)
                end)
                ctx:RegisterEvent("GOSSIP_SHOW", function()
                    if not ShouldRun(ctx, ctx:GetOption("requireShift")) then
                        return
                    end
                    Delay(ctx, function()
                        if not SelectGossipActive(ctx, ctx:GetOption("requireShift"))
                            and ctx:GetOption("autoGossip") then
                            SelectSingleGossipOption(ctx, ctx:GetOption("requireShift"))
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
            default = true,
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
