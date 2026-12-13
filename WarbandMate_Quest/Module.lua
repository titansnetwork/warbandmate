local addonName, ns = ...
local L = ns.L
local API = WarbandMateAPI

if not API or not API.CreateFeatureModule then
    return
end

local MODULE_ID = "quest"
local FEATURE_ID = "quest.automation"
local FEATURE_GLOW = "quest.combatGlow"
local eventEntries = {}
local glowFrame
local glowEntries = {}
local glowPhase = 0

local function IsEnabled()
    return API:IsFeatureEnabled(MODULE_ID, FEATURE_ID)
end

local function Option(key)
    return API:GetFeatureOption(MODULE_ID, FEATURE_ID, key)
end

local function IsShiftHeld()
    return IsShiftKeyDown and IsShiftKeyDown() and true or false
end

local function CanRun()
    if not IsEnabled() then
        return false
    end
    if InCombatLockdown and InCombatLockdown() then
        return false
    end
    if Option("requireModifier") and not IsShiftHeld() then
        return false
    end
    return true
end

local function QuestID()
    return GetQuestID and GetQuestID() or 0
end

local function QuestCall(func, questID)
    if type(func) ~= "function" then
        return false
    end
    local ok, value = pcall(func, questID)
    if ok then
        return value and true or false
    end
    return false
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

local function ShouldHandleQuest(questID)
    if not questID or questID == 0 then
        return false
    end

    local repeatable = IsRepeatable(questID)
    if Option("skipRepeatable") and repeatable then
        return false
    end
    if Option("skipTrivial") and IsTrivial(questID) then
        return false
    end
    if Option("skipAccountCompleted") and not repeatable and IsAccountCompleted(questID) then
        return false
    end
    return true
end

local function AcceptCurrentQuest()
    if not CanRun() then
        return
    end
    if not QuestFrameDetailPanel or not QuestFrameDetailPanel:IsShown() then
        return
    end
    if QuestFrame and QuestFrame.autoQuest then
        return
    end

    local questID = QuestID()
    if not ShouldHandleQuest(questID) then
        return
    end
    if QuestFlagsPVP and QuestFlagsPVP() then
        return
    end

    pcall(AcceptQuest)
end

local function SelectSingleGreeting()
    if not CanRun() then
        return
    end
    if not QuestFrameGreetingPanel or not QuestFrameGreetingPanel:IsShown() then
        return
    end
    if GetNumActiveQuests() > 0 then
        return
    end
    if GetNumAvailableQuests() ~= 1 then
        return
    end

    pcall(SelectAvailableQuest, 1)
end

local function CompleteReward()
    if not CanRun() then
        return
    end
    if not QuestFrameRewardPanel or not QuestFrameRewardPanel:IsShown() then
        return
    end
    if not ShouldHandleQuest(QuestID()) then
        return
    end

    local choices = GetNumQuestChoices and GetNumQuestChoices() or 0
    -- Multiple item rewards need a human decision.
    if choices > 1 then
        return
    end

    -- Never spend money silently.
    local money = GetQuestMoneyToGet and GetQuestMoneyToGet() or 0
    if money > 0 then
        return
    end

    local choice = choices == 1 and 1 or 0
    if QuestInfoFrame then
        QuestInfoFrame.itemChoice = choice
    end
    pcall(GetQuestReward, choice)
end

local function CompleteProgress()
    if not CanRun() then
        return
    end
    if not QuestFrameProgressPanel or not QuestFrameProgressPanel:IsShown() then
        return
    end
    if not ShouldHandleQuest(QuestID()) then
        return
    end
    if not IsQuestCompletable or not IsQuestCompletable() then
        return
    end

    local money = GetQuestMoneyToGet and GetQuestMoneyToGet() or 0
    if money > 0 then
        return
    end

    pcall(CompleteQuest)
end

local function SelectSingleGossip()
    if not Option("autoGossip") or not CanRun() then
        return
    end
    if not C_GossipInfo or not C_GossipInfo.GetOptions then
        return
    end

    local options = C_GossipInfo.GetOptions()
    if type(options) ~= "table" or #options ~= 1 then
        return
    end

    local option = options[1]
    if option and option.selectOptionWhenOnlyOption and option.gossipOptionID then
        pcall(C_GossipInfo.SelectOption, option.gossipOptionID)
    end
end

local function Delay(func)
    if C_Timer and C_Timer.After then
        C_Timer.After(0.2, func)
    else
        func()
    end
end

local handlers = {
    QUEST_DETAIL = function()
        if Option("autoAccept") then
            Delay(AcceptCurrentQuest)
        end
    end,
    QUEST_GREETING = function()
        if Option("autoAccept") then
            Delay(SelectSingleGreeting)
        end
    end,
    QUEST_COMPLETE = function()
        if Option("autoTurnIn") then
            Delay(CompleteReward)
        end
    end,
    QUEST_PROGRESS = function()
        if Option("autoTurnIn") then
            Delay(CompleteProgress)
        end
    end,
    GOSSIP_SHOW = function()
        if Option("autoGossip") then
            Delay(SelectSingleGossip)
        end
    end,
}

local function RegisterEvents()
    if #eventEntries > 0 then
        return
    end
    for event, handler in pairs(handlers) do
        eventEntries[#eventEntries + 1] = API:RegisterEvent(event, function(_, ...)
            return handler(...)
        end)
    end
end

local function UnregisterEvents()
    for _, entry in ipairs(eventEntries) do
        API:UnregisterEvent(entry)
    end
    eventEntries = {}
end

-- Quest tracker combat glow ------------------------------------------------

local function CreateQuestGlow()
    local tracker = ObjectiveTrackerFrame
    if not tracker then
        return nil
    end
    if glowFrame then
        return glowFrame
    end

    local frame = CreateFrame("Frame", "WarbandMateQuestCombatGlow", tracker, "BackdropTemplate")
    frame:SetPoint("TOPLEFT", tracker, "TOPLEFT", -8, 8)
    frame:SetPoint("BOTTOMRIGHT", tracker, "BOTTOMRIGHT", 8, -8)
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 2,
    })
    frame:SetBackdropColor(1, 0.82, 0.25, 0.02)
    frame:SetBackdropBorderColor(1, 0.82, 0.25, 0.5)
    frame:SetFrameStrata(tracker:GetFrameStrata() or "LOW")
    frame:SetFrameLevel((tracker:GetFrameLevel() or 1) + 1)
    frame:EnableMouse(false)

    frame:SetScript("OnUpdate", function(self, delta)
        glowPhase = (glowPhase + delta * 2.4) % (math.pi * 2)
        local alpha = 0.45 + 0.35 * math.sin(glowPhase)
        self:SetBackdropBorderColor(1, 0.82, 0.25, alpha)
        self:SetBackdropColor(1, 0.82, 0.25, 0.02 + 0.03 * alpha)
    end)

    glowFrame = frame
    frame:Hide()
    return frame
end

local function UpdateQuestGlow()
    if not API:IsFeatureEnabled(MODULE_ID, FEATURE_GLOW) then
        if glowFrame then
            glowFrame:Hide()
        end
        return
    end
    local frame = CreateQuestGlow()
    if not frame then
        return
    end
    frame:SetShown(InCombatLockdown and InCombatLockdown() and true or false)
end

local function RegisterQuestGlow()
    if #glowEntries > 0 then
        return
    end
    glowEntries[#glowEntries + 1] = API:RegisterEvent("PLAYER_REGEN_DISABLED", UpdateQuestGlow)
    glowEntries[#glowEntries + 1] = API:RegisterEvent("PLAYER_REGEN_ENABLED", UpdateQuestGlow)
    glowEntries[#glowEntries + 1] = API:RegisterEvent("PLAYER_ENTERING_WORLD", UpdateQuestGlow)
    UpdateQuestGlow()
end

local function UnregisterQuestGlow()
    for _, entry in ipairs(glowEntries) do
        API:UnregisterEvent(entry)
    end
    glowEntries = {}
    if glowFrame then
        glowFrame:Hide()
    end
end

API:CreateFeatureModule({
    addonName = addonName,
    id = MODULE_ID,
    name = L.WM_QUEST_MODULE_NAME,
    description = L.WM_QUEST_MODULE_DESC,
    order = 20,
    savedVariable = "WarbandMate_QuestDB",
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
            name = L.WM_QUEST_FEATURE_NAME,
            description = L.WM_QUEST_FEATURE_DESC,
            default = false,
            options = {
                {
                    key = "autoAccept",
                    type = "boolean",
                    default = true,
                    name = L.WM_QUEST_OPT_ACCEPT,
                    description = L.WM_QUEST_OPT_ACCEPT_DESC,
                },
                {
                    key = "autoTurnIn",
                    type = "boolean",
                    default = true,
                    name = L.WM_QUEST_OPT_TURNIN,
                    description = L.WM_QUEST_OPT_TURNIN_DESC,
                },
                {
                    key = "autoGossip",
                    type = "boolean",
                    default = false,
                    name = L.WM_QUEST_OPT_GOSSIP,
                    description = L.WM_QUEST_OPT_GOSSIP_DESC,
                },
                {
                    key = "requireModifier",
                    type = "boolean",
                    default = false,
                    name = L.WM_QUEST_OPT_MODIFIER,
                    description = L.WM_QUEST_OPT_MODIFIER_DESC,
                },
                {
                    key = "skipRepeatable",
                    type = "boolean",
                    default = false,
                    name = L.WM_QUEST_OPT_SKIP_REPEATABLE,
                    description = L.WM_QUEST_OPT_SKIP_REPEATABLE_DESC,
                },
                {
                    key = "skipTrivial",
                    type = "boolean",
                    default = false,
                    name = L.WM_QUEST_OPT_SKIP_TRIVIAL,
                    description = L.WM_QUEST_OPT_SKIP_TRIVIAL_DESC,
                },
                {
                    key = "skipAccountCompleted",
                    type = "boolean",
                    default = true,
                    name = L.WM_QUEST_OPT_SKIP_ACCOUNT,
                    description = L.WM_QUEST_OPT_SKIP_ACCOUNT_DESC,
                },
            },
        },
        {
            id = FEATURE_GLOW,
            name = L.WM_QUEST_FEATURE_GLOW,
            description = L.WM_QUEST_FEATURE_GLOW_DESC,
            default = true,
        },
    },
    OnFeatureChanged = function(_, featureID, enabled)
        if featureID == FEATURE_GLOW then
            if enabled then
                RegisterQuestGlow()
            else
                UnregisterQuestGlow()
            end
            return
        end
        if featureID ~= FEATURE_ID then
            return
        end
        if enabled then
            RegisterEvents()
        else
            UnregisterEvents()
        end
    end,
})

API:RegisterCommand("quest", {
    usage = "/wm quest",
    help = L.WM_QUEST_COMMAND,
    run = function()
        if API.OpenSettingsPage then
            API:OpenSettingsPage("module:quest")
        else
            API:ToggleEnhancements()
        end
    end,
})

function WarbandMate_Quest_OnAddonCompartmentClick()
    if WarbandMateAPI and WarbandMateAPI.OpenSettingsPage then
        WarbandMateAPI:OpenSettingsPage("module:quest")
    elseif WarbandMateAPI then
        WarbandMateAPI:ToggleEnhancements()
    end
end
