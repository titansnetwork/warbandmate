local addonName, ns = ...
local L = ns.L
local API = WarbandMateAPI

if not API or not API.CreateFeatureModule then
    return
end

local MODULE_ID = "ui"
local FEATURE_MOVER = "ui.frameMover"
local FEATURE_TALKING_HEAD = "ui.talkingHead"
local FEATURE_CINEMATIC = "ui.skipCinematic"
local FEATURE_MINIMAP_INFO = "ui.minimapInfo"

local module
local talkingHeadEntries = {}
local cinematicEntries = {}
local moverEntries = {}
local talkingHeadHooked = false

local FRAME_NAMES = {
    "CharacterFrame",
    "SpellBookFrame",
    "PlayerSpellsFrame",
    "ProfessionsFrame",
    "AuctionHouseFrame",
    "MailFrame",
    "MerchantFrame",
    "GossipFrame",
    "DressUpFrame",
    "ItemTextFrame",
    "BankFrame",
    "TabardFrame",
    "PetitionFrame",
    "EncounterJournal",
    "CollectionsJournal",
    "PVEFrame",
    "LFDParentFrame",
    "CommunitiesFrame",
    "CalendarFrame",
    "FriendsFrame",
    "GuildFrame",
    "WorldMapFrame",
}

local function IsFeatureEnabled(featureID)
    return API:IsFeatureEnabled(MODULE_ID, featureID)
end

local function FeatureOption(featureID, key)
    return API:GetFeatureOption(MODULE_ID, featureID, key)
end

local function IsShiftHeld()
    return IsShiftKeyDown and IsShiftKeyDown() and true or false
end

local function UnregisterAll(entries)
    for _, entry in ipairs(entries) do
        API:UnregisterEvent(entry)
    end
    for index = #entries, 1, -1 do
        entries[index] = nil
    end
end

-- Talking heads -------------------------------------------------------------

local function HideTalkingHead()
    if IsFeatureEnabled(FEATURE_TALKING_HEAD) and TalkingHeadFrame then
        TalkingHeadFrame:Hide()
    end
end

local function HookTalkingHead()
    if talkingHeadHooked or not TalkingHeadFrame then
        return
    end
    talkingHeadHooked = true
    pcall(function()
        TalkingHeadFrame:HookScript("OnShow", HideTalkingHead)
    end)
end

local function OnTalkingHead()
    if not IsFeatureEnabled(FEATURE_TALKING_HEAD) then
        return
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0, HideTalkingHead)
    else
        HideTalkingHead()
    end
end

local function RegisterTalkingHead()
    HookTalkingHead()
    if #talkingHeadEntries > 0 then
        return
    end
    talkingHeadEntries[#talkingHeadEntries + 1] = API:RegisterEvent("TALKINGHEAD_REQUESTED", OnTalkingHead)
end

local function UnregisterTalkingHead()
    UnregisterAll(talkingHeadEntries)
end

-- Cinematics ----------------------------------------------------------------

local function ShouldSkipCinematic()
    if not IsFeatureEnabled(FEATURE_CINEMATIC) then
        return false
    end
    if FeatureOption(FEATURE_CINEMATIC, "requireModifier") and IsShiftHeld() then
        return false
    end
    return true
end

local function StopCurrentCinematic()
    if not ShouldSkipCinematic() then
        return
    end
    if C_Cinematic and C_Cinematic.InCinematic and not C_Cinematic.InCinematic() then
        return
    end

    local stop = C_Cinematic and C_Cinematic.StopCinematic or StopCinematic
    if stop then
        pcall(stop)
    end
end

local function OnCinematicStart(_, canBeCancelled)
    if not canBeCancelled or not ShouldSkipCinematic() then
        return
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.25, StopCurrentCinematic)
    else
        StopCurrentCinematic()
    end
end

local function RegisterCinematic()
    if #cinematicEntries > 0 then
        return
    end
    cinematicEntries[#cinematicEntries + 1] = API:RegisterEvent("CINEMATIC_START", OnCinematicStart)
end

local function UnregisterCinematic()
    UnregisterAll(cinematicEntries)
end

-- Frame mover ---------------------------------------------------------------

local function GetAnchor(name)
    local frame = name and _G[name]
    if frame and frame.GetPoint then
        return frame
    end
    return UIParent
end

local function SavePosition(frame, key)
    if not frame or not frame.GetPoint then
        return
    end
    local point, relativeTo, relativePoint, x, y = frame:GetPoint(1)
    if not point then
        return
    end
    return nil, {
        point = point,
        relativePoint = relativePoint or point,
        relativeTo = relativeTo and relativeTo.GetName and relativeTo:GetName() or nil,
        x = x or 0,
        y = y or 0,
    }
end

local function ApplyPosition(frame, saved)
    if not frame or not saved then
        return
    end
    frame:ClearAllPoints()
    frame:SetPoint(saved.point, GetAnchor(saved.relativeTo), saved.relativePoint, saved.x, saved.y)
end

local function SaveOriginalPosition(frame)
    if frame._wmOriginalPosition then
        return
    end
    local _, saved = SavePosition(frame)
    frame._wmOriginalPosition = saved
end

local function SaveCurrentPosition(frame)
    if not module or not module.db then
        return
    end
    local _, saved = SavePosition(frame)
    if not saved then
        return
    end
    local settings = module.db.settings
    settings.framePositions = settings.framePositions or {}
    settings.framePositions[frame:GetName()] = saved
end

local function ApplySavedPosition(frame)
    if not module or not module.db then
        return
    end
    local settings = module.db.settings
    local saved = settings.framePositions and settings.framePositions[frame:GetName()]
    if saved then
        ApplyPosition(frame, saved)
    end
end

local function CanDragFrame()
    if not IsFeatureEnabled(FEATURE_MOVER) then
        return false
    end
    if FeatureOption(FEATURE_MOVER, "requireShift") and not IsShiftHeld() then
        return false
    end
    if InCombatLockdown and InCombatLockdown() then
        return false
    end
    return true
end

local function OnFrameDragStart(frame)
    if not CanDragFrame() then
        return
    end
    frame:StartMoving()
end

local function OnFrameDragStop(frame)
    if not IsFeatureEnabled(FEATURE_MOVER) then
        return
    end
    frame:StopMovingOrSizing()
    SaveCurrentPosition(frame)
end

local function InstallFrame(frame)
    if not frame or frame._wmMoverInstalled then
        return
    end
    if frame.IsForbidden and frame:IsForbidden() then
        return
    end
    if frame.IsProtected and frame:IsProtected() then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        return
    end

    SaveOriginalPosition(frame)
    if not frame:IsMovable() then
        frame:SetMovable(true)
    end
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:HookScript("OnDragStart", OnFrameDragStart)
    frame:HookScript("OnDragStop", OnFrameDragStop)
    frame._wmMoverInstalled = true
    ApplySavedPosition(frame)
end

local function SetupFrames()
    if not IsFeatureEnabled(FEATURE_MOVER) then
        return
    end
    for _, name in ipairs(FRAME_NAMES) do
        local frame = _G[name]
        if frame then
            InstallFrame(frame)
        end
    end
end

local function OnAddonLoaded()
    SetupFrames()
end

local function RegisterMoverEvents()
    if #moverEntries > 0 then
        return
    end
    moverEntries[#moverEntries + 1] = API:RegisterEvent("ADDON_LOADED", OnAddonLoaded)
    moverEntries[#moverEntries + 1] = API:RegisterEvent("PLAYER_ENTERING_WORLD", SetupFrames)
end

local function UnregisterMoverEvents()
    UnregisterAll(moverEntries)
end

local function ResetFramePositions()
    if module and module.db then
        module.db.settings.framePositions = {}
    end
    for _, name in ipairs(FRAME_NAMES) do
        local frame = _G[name]
        if frame and frame._wmOriginalPosition then
            ApplyPosition(frame, frame._wmOriginalPosition)
        end
    end
    API:Print(L.WM_UI_RESET_DONE)
end

-- Minimap info --------------------------------------------------------------

local minimapInfo

local function UpdateMinimapInfo()
    if not minimapInfo then
        return
    end

    local parts = {}
    if FeatureOption(FEATURE_MINIMAP_INFO, "showCoords") then
        local text = "--, --"
        if C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition then
            local mapID = C_Map.GetBestMapForUnit("player")
            if mapID then
                local ok, position = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
                if ok and position then
                    local x, y = position:GetXY()
                    if x and y and x > 0 and y > 0 then
                        text = string.format("%.1f, %.1f", x * 100, y * 100)
                    end
                end
            end
        end
        parts[#parts + 1] = text
    end

    if FeatureOption(FEATURE_MINIMAP_INFO, "showClock") and GetGameTime then
        local hour, minute = GetGameTime()
        parts[#parts + 1] = string.format("%02d:%02d", hour or 0, minute or 0)
    end

    minimapInfo.text:SetText(table.concat(parts, "   "))
    minimapInfo:SetShown(#parts > 0)
end

local function CreateMinimapInfo()
    if minimapInfo or not Minimap then
        return minimapInfo
    end

    local frame = CreateFrame("Frame", "WarbandMateMinimapInfo", UIParent)
    frame:SetSize(190, 18)
    frame:SetPoint("TOP", Minimap, "BOTTOM", 0, -3)
    frame:SetFrameStrata("LOW")

    local text = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    text:SetPoint("CENTER")
    text:SetJustifyH("CENTER")
    text:SetTextColor(1, 0.92, 0.7)
    text:SetShadowColor(0, 0, 0, 1)
    text:SetShadowOffset(1, -1)
    frame.text = text

    frame.elapsed = 0
    frame:SetScript("OnUpdate", function(self, delta)
        self.elapsed = (self.elapsed or 0) + delta
        if self.elapsed >= 0.25 then
            self.elapsed = 0
            UpdateMinimapInfo()
        end
    end)

    minimapInfo = frame
    UpdateMinimapInfo()
    return frame
end

local function SetMinimapInfoShown(show)
    if not show then
        if minimapInfo then
            minimapInfo:Hide()
        end
        return
    end
    local frame = CreateMinimapInfo()
    if frame then
        frame:Show()
        UpdateMinimapInfo()
    end
end

-- Module --------------------------------------------------------------------

module = API:CreateFeatureModule({
    addonName = addonName,
    id = MODULE_ID,
    name = L.WM_UI_MODULE_NAME,
    description = L.WM_UI_MODULE_DESC,
    order = 10,
    savedVariable = "WarbandMate_UIDB",
    defaults = {
        schemaVersion = 1,
        settings = {
            enabled = {},
            options = {},
            framePositions = {},
        },
    },
    features = {
        {
            id = FEATURE_MOVER,
            name = L.WM_UI_FEATURE_FRAME_MOVER,
            description = L.WM_UI_FEATURE_FRAME_MOVER_DESC,
            default = false,
            options = {
                {
                    key = "requireShift",
                    type = "boolean",
                    default = true,
                    name = L.WM_UI_OPT_FRAME_MOVER_SHIFT,
                    description = L.WM_UI_OPT_FRAME_MOVER_SHIFT_DESC,
                },
            },
        },
        {
            id = FEATURE_TALKING_HEAD,
            name = L.WM_UI_FEATURE_TALKING_HEAD,
            description = L.WM_UI_FEATURE_TALKING_HEAD_DESC,
            default = false,
        },
        {
            id = FEATURE_CINEMATIC,
            name = L.WM_UI_FEATURE_CINEMATIC,
            description = L.WM_UI_FEATURE_CINEMATIC_DESC,
            default = false,
            options = {
                {
                    key = "requireModifier",
                    type = "boolean",
                    default = false,
                    name = L.WM_UI_OPT_CINEMATIC_SHIFT,
                    description = L.WM_UI_OPT_CINEMATIC_SHIFT_DESC,
                },
            },
        },
        {
            id = FEATURE_MINIMAP_INFO,
            name = L.WM_UI_FEATURE_MINIMAP,
            description = L.WM_UI_FEATURE_MINIMAP_DESC,
            default = true,
            options = {
                {
                    key = "showCoords",
                    type = "boolean",
                    default = true,
                    name = L.WM_UI_OPT_MINIMAP_COORDS,
                    description = L.WM_UI_OPT_MINIMAP_COORDS_DESC,
                },
                {
                    key = "showClock",
                    type = "boolean",
                    default = true,
                    name = L.WM_UI_OPT_MINIMAP_CLOCK,
                    description = L.WM_UI_OPT_MINIMAP_CLOCK_DESC,
                },
            },
        },
    },
    OnFeatureChanged = function(_, featureID, enabled)
        if featureID == FEATURE_MOVER then
            if enabled then
                RegisterMoverEvents()
                SetupFrames()
            else
                UnregisterMoverEvents()
            end
        elseif featureID == FEATURE_TALKING_HEAD then
            if enabled then
                RegisterTalkingHead()
            else
                UnregisterTalkingHead()
            end
        elseif featureID == FEATURE_CINEMATIC then
            if enabled then
                RegisterCinematic()
            else
                UnregisterCinematic()
            end
        elseif featureID == FEATURE_MINIMAP_INFO then
            SetMinimapInfoShown(enabled)
        end
    end,
    OnOptionChanged = function(_, featureID)
        if featureID == FEATURE_MINIMAP_INFO then
            UpdateMinimapInfo()
        end
    end,
})

API:RegisterCommand("ui", {
    usage = "/wm ui [reset]",
    help = L.WM_UI_COMMAND,
    sub = {
        reset = {
            help = L.WM_UI_RESET_COMMAND,
            run = ResetFramePositions,
        },
    },
    run = function()
        if API.OpenSettingsPage then
            API:OpenSettingsPage("module:ui")
        else
            API:ToggleEnhancements()
        end
    end,
})

function WarbandMate_UI_OnAddonCompartmentClick()
    if WarbandMateAPI and WarbandMateAPI.OpenSettingsPage then
        WarbandMateAPI:OpenSettingsPage("module:ui")
    elseif WarbandMateAPI then
        WarbandMateAPI:ToggleEnhancements()
    end
end
