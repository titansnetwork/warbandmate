local addonName, ns = ...
local L = ns.L

local Fishing = {}
ns.Fishing = Fishing
ns:RegisterModule("Fishing", Fishing)

local FISHING_SPELL_IDS = {
    [7620] = true,
    [131474] = true,
    [131476] = true,
    [131490] = true,
}

local SECURE_BUTTON_NAME = "FishingMateSecureButton"

local SOUND_CVARS = {
    "Sound_EnableAmbience",
    "Sound_AmbienceVolume",
    "Sound_MusicVolume",
    "Sound_EnablePetSounds",
    "Sound_EnableSFX",
    "Sound_EnableAllSound",
    "Sound_EnableSoundWhenGameIsInBG",
    "Sound_SFXVolume",
    "Sound_MasterVolume",
}

local SOFT_TARGET_CVARS = {
    "SoftTargetInteract",
    "SoftTargetInteractArc",
    "SoftTargetInteractRange",
    "SoftTargetIconInteract",
    "SoftTargetIconGameObject",
}

-- Borrowed from BetterFishing: while a cast is running, hide friendly and
-- interactive NPC names/nameplates. "UnitNameHostleNPC" is Blizzard's own
-- (misspelled) CVar name and stays on, so hostile creatures keep their name.
local NAMEPLATE_CVARS = {
    "nameplateShowEnemies",
    "nameplateShowFriendlyPlayers",
    "UnitNameNPC",
    "UnitNameNonCombatCreatureName",
    "UnitNameHostleNPC",
    "UnitNameInteractiveNPC",
    "UnitNameFriendlySpecialNPCName",
}

local FISHING_BINDING = "WARBANDMATE_FISHING_CAST"
local INTERACT_BINDING = "WARBANDMATE_FISHING_INTERACT"

local function GetMouseFocusCompat()
    if GetMouseFoci then
        local foci = GetMouseFoci()
        return foci and foci[1]
    end
    if GetMouseFocus then
        return GetMouseFocus()
    end
    return nil
end

local function IsFishingSpellID(spellID)
    if spellID == nil then
        return false
    end
    if issecretvalue and issecretvalue(spellID) then
        return false
    end
    return FISHING_SPELL_IDS[spellID] == true
end

Fishing.state = "idle"
Fishing.secureButton = nil
Fishing.lastRightClick = 0
Fishing.armSerial = 0
Fishing.finishSerial = 0
Fishing.pendingBindingReset = false
Fishing.eventsRegistered = false
Fishing.alertedThisCast = false

local function GetCVarValue(name)
    if GetCVar then
        return GetCVar(name)
    end
    if C_CVar and C_CVar.GetCVar then
        return C_CVar.GetCVar(name)
    end
    return nil
end

local function SetCVarValue(name, value)
    local ok = pcall(SetCVar, name, value)
    if not ok and C_CVar and C_CVar.SetCVar then
        ok = pcall(C_CVar.SetCVar, name, value)
    end
    return ok
end

function Fishing:GetSpellName()
    local name = C_Spell.GetSpellName(7620)
    if name then
        return name
    end
    local info = C_Spell.GetSpellInfo(131474)
    return info and info.name or nil
end

function Fishing:IsFishing()
    return IsFishingSpellID(select(8, UnitChannelInfo("player")))
end

function Fishing:IsFlying()
    return IsFlying and IsFlying() or false
end

function Fishing:CanCast()
    if not ns.settings.enabled then
        return false
    end
    if InCombatLockdown() then
        return false, L.WM_FISH_FISHING_IN_COMBAT
    end
    if self:IsFlying() then
        return false, L.WM_FISH_FISHING_FLYING
    end
    if GetNumLootItems() > 0 then
        return false, L.WM_FISH_FISHING_LOOT
    end
    if IsPlayerMoving and IsPlayerMoving() then
        return false, L.WM_FISH_FISHING_CANNOT_NOW
    end
    if IsMounted and IsMounted() then
        return false, L.WM_FISH_FISHING_CANNOT_NOW
    end
    if IsFalling and IsFalling() then
        return false, L.WM_FISH_FISHING_CANNOT_NOW
    end
    if IsStealthed and IsStealthed() then
        return false, L.WM_FISH_FISHING_CANNOT_NOW
    end
    if IsSwimming and IsSwimming() then
        return false, L.WM_FISH_FISHING_CANNOT_NOW
    end
    if IsSubmerged and IsSubmerged() then
        return false, L.WM_FISH_FISHING_CANNOT_NOW
    end
    if UnitHasVehicleUI and UnitHasVehicleUI("player") then
        return false, L.WM_FISH_FISHING_CANNOT_NOW
    end
    if HasFullControl and not HasFullControl() then
        return false, L.WM_FISH_FISHING_CANNOT_NOW
    end
    if C_SpellBook and C_SpellBook.IsSpellKnown then
        local known = C_SpellBook.IsSpellKnown(131474)
            or C_SpellBook.IsSpellKnown(131490)
            or C_SpellBook.IsSpellKnown(131476)
            or C_SpellBook.IsSpellKnown(7620)
        if not known then
            return false, L.WM_FISH_FISHING_NO_SPELL
        end
    end
    return true
end

function Fishing:GetSecureButton()
    if self.secureButton then
        return self.secureButton
    end

    local button = CreateFrame("Button", SECURE_BUTTON_NAME, UIParent, "SecureActionButtonTemplate")
    button:SetSize(1, 1)
    button:SetAlpha(0)
    button:EnableMouse(false)
    button:RegisterForClicks("AnyDown", "AnyUp")
    button:SetAttribute("type", "spell")
    button:SetAttribute("spell", self:GetSpellName() or 7620)
    button:SetScript("PostClick", function(self)
        C_Timer.After(0, function()
            if InCombatLockdown() then
                Fishing.pendingBindingReset = true
            elseif Fishing.state == "idle" and not Fishing:IsFishing() then
                pcall(ClearOverrideBindings, self)
            end
        end)
    end)
    self.secureButton = button
    return button
end

function Fishing:ClearBindings()
    if InCombatLockdown() then
        self.pendingBindingReset = true
        return
    end
    local button = self:GetSecureButton()
    ClearOverrideBindings(button)
end

function Fishing:SetCastBindings(useClick)
    if InCombatLockdown() then
        self.pendingBindingReset = true
        return
    end

    local button = self:GetSecureButton()
    ClearOverrideBindings(button)

    local key1, key2 = GetBindingKey(FISHING_BINDING)
    if not key1 and not key2 then
        ns:Print(L.WM_FISH_FISHING_BOUND)
        return
    end

    local spellName = self:GetSpellName()
    local function Apply(key)
        if useClick then
            SetOverrideBindingClick(button, true, key, button:GetName())
        elseif spellName then
            SetOverrideBindingSpell(button, true, key, spellName)
        end
    end

    if key1 then
        Apply(key1)
    end
    if key2 then
        Apply(key2)
    end
end

function Fishing:ApplyInteractBindings()
    if InCombatLockdown() then
        self.pendingBindingReset = true
        return
    end

    local button = self:GetSecureButton()
    ClearOverrideBindings(button)

    local bindings = { FISHING_BINDING, INTERACT_BINDING }
    for _, binding in ipairs(bindings) do
        local key1, key2 = GetBindingKey(binding)
        if key1 then
            SetOverrideBinding(button, true, key1, "INTERACTTARGET")
        end
        if key2 then
            SetOverrideBinding(button, true, key2, "INTERACTTARGET")
        end
    end
end

function Fishing:OnInteractKey()
    if not ns.settings.enabled then
        return
    end
    if self:IsFishing() then
        self:ApplyInteractBindings()
        if InteractWithTarget then
            pcall(InteractWithTarget)
        end
    else
        self:OnKeyPress()
    end
end

function Fishing:PrepareSecureButton(useMacro)
    local button = self:GetSecureButton()
    local spellName = self:GetSpellName() or "Fishing"

    if useMacro then
        button:SetAttribute("type", "macro")
        button:SetAttribute("macrotext", useMacro)
        button:SetAttribute("spell", nil)
    else
        button:SetAttribute("type", "spell")
        button:SetAttribute("spell", spellName)
        button:SetAttribute("macrotext", nil)
    end
end

function Fishing:ArmCast(forMouse)
    if InCombatLockdown() then
        self.pendingBindingReset = true
        return
    end

    local spellName = self:GetSpellName()
    if not spellName then
        ns:Print(L.WM_FISH_FISHING_NO_SPELL)
        return
    end

    local macro = ns.Gear and ns.Gear:BuildCastMacro() or nil
    self:PrepareSecureButton(macro)
    self.armSerial = self.armSerial + 1
    local serial = self.armSerial

    if forMouse then
        if InCombatLockdown() then
            self.pendingBindingReset = true
            return
        end
        local button = self:GetSecureButton()
        SetOverrideBindingClick(button, true, "BUTTON2", button:GetName())
        C_Timer.After(0.35, function()
            if self.armSerial ~= serial then
                return
            end
            if InCombatLockdown() then
                self.pendingBindingReset = true
                return
            end
            if self:IsFishing() then
                self:ApplyInteractBindings()
            else
                self:ClearBindings()
            end
        end)
    else
        self:SetCastBindings(macro ~= nil)
        C_Timer.After(0.8, function()
            if self.armSerial == serial and self.state == "idle" then
                self:ClearBindings()
            end
        end)
    end

    ns:Debug("armed cast, macro=" .. tostring(macro ~= nil) .. ", mouse=" .. tostring(forMouse))
end

function Fishing:SetMouseInteract()
    if InCombatLockdown() then
        self.pendingBindingReset = true
        return
    end

    local button = self:GetSecureButton()
    SetOverrideBinding(button, true, "BUTTON2", "INTERACTTARGET")

    self.armSerial = self.armSerial + 1
    local serial = self.armSerial
    C_Timer.After(0.35, function()
        if self.armSerial ~= serial then
            return
        end
        if InCombatLockdown() then
            self.pendingBindingReset = true
            return
        end
        if self:IsFishing() then
            self:ApplyInteractBindings()
        else
            self:ClearBindings()
        end
    end)
end

function Fishing:OnKeyPress()
    if not ns.settings.enabled then
        return
    end

    local canCast, reason = self:CanCast()
    if not canCast then
        if reason then
            ns:Print(reason)
        end
        return
    end

    if self:IsFishing() then
        self:ApplyInteractBindings()
        return
    end

    self:ArmCast(false)
end

function Fishing:OnChannelStart(spellID)
    if not IsFishingSpellID(spellID) then
        return
    end
    if self.state == "waiting" then
        return
    end

    self.alertedThisCast = false
    self.state = "waiting"
    self:ApplyInteractBindings()
    self:ApplySound()
    self:ApplyNameplates()
    if ns.Tracking then
        ns.Tracking:OnCastStarted()
    end
    if ns.UI then
        ns.UI:Refresh()
    end
    ns:Debug("fishing channel started: " .. tostring(spellID))
end

function Fishing:OnChannelStop()
    if self.state ~= "waiting" then
        return
    end

    self.state = "lootwait"
    self.finishSerial = self.finishSerial + 1
    local serial = self.finishSerial
    C_Timer.After(1.0, function()
        if self.state == "lootwait" and self.finishSerial == serial then
            self:Finish("stopped")
        end
    end)
    if ns.UI then
        ns.UI:Refresh()
    end
end

function Fishing:OnLootReady()
    local ok, isFishing = pcall(IsFishingLoot)
    if not ok or not isFishing then
        return
    end

    self.state = "looting"
    self.finishSerial = self.finishSerial + 1
    if not self.alertedThisCast and ns.Alert then
        self.alertedThisCast = true
        pcall(ns.Alert.Catch, ns.Alert)
    end
    if ns.Tracking then
        ns.Tracking:OnLootReady()
    end
    if ns.UI then
        ns.UI:Refresh()
    end
end

function Fishing:OnLootClosed()
    if self.state == "looting" then
        self:Finish("caught")
    end
end

function Fishing:Finish(reason)
    if self.state == "idle" then
        return
    end

    self.state = "idle"
    self.lastRightClick = 0
    self.armSerial = self.armSerial + 1
    self:ClearBindings()
    self:RestoreSound()
    self:RestoreNameplates()
    if ns.Gear then
        ns.Gear:OnCastFinished()
    end
    if ns.Tracking then
        ns.Tracking:OnCastFinished(reason)
    end
    if ns.UI then
        ns.UI:Refresh()
    end
    ns:Debug("fishing finished: " .. tostring(reason))
end

function Fishing:ApplySound()
    if not ns.settings.enhancedSound then
        return
    end
    if self.soundSnapshot then
        return
    end

    local snapshot = {}
    for _, cvar in ipairs(SOUND_CVARS) do
        local value = GetCVarValue(cvar)
        if value ~= nil then
            snapshot[cvar] = value
        end
    end

    self.soundSnapshot = snapshot
    ns.db.soundSnapshot = snapshot

    local scale = tostring(ns.settings.soundScale or 1.0)
    SetCVarValue("Sound_EnableAmbience", "0")
    SetCVarValue("Sound_AmbienceVolume", "0")
    SetCVarValue("Sound_MusicVolume", "0")
    SetCVarValue("Sound_EnablePetSounds", "0")
    SetCVarValue("Sound_EnableSFX", "1")
    SetCVarValue("Sound_EnableAllSound", "1")
    SetCVarValue("Sound_EnableSoundWhenGameIsInBG", "1")
    SetCVarValue("Sound_SFXVolume", scale)
    SetCVarValue("Sound_MasterVolume", scale)
end

function Fishing:RestoreSound()
    local snapshot = self.soundSnapshot or ns.db.soundSnapshot
    if not snapshot then
        self.soundSnapshot = nil
        ns.db.soundSnapshot = nil
        return
    end

    for cvar, value in pairs(snapshot) do
        SetCVarValue(cvar, value)
    end

    self.soundSnapshot = nil
    ns.db.soundSnapshot = nil
end

function Fishing:ApplySoftTarget()
    if not ns.settings.autoSoftTarget then
        return
    end
    if self.softTargetSnapshot then
        SetCVarValue("SoftTargetInteract", "3")
        SetCVarValue("SoftTargetInteractArc", "2")
        SetCVarValue("SoftTargetInteractRange", tostring(ns.settings.interactRange or 12))
        SetCVarValue("SoftTargetIconInteract", ns.settings.blockNearbyNPCs and "0" or "1")
        SetCVarValue("SoftTargetIconGameObject", "1")
        return
    end

    local snapshot = {}
    for _, cvar in ipairs(SOFT_TARGET_CVARS) do
        local value = GetCVarValue(cvar)
        if value ~= nil then
            snapshot[cvar] = value
        end
    end

    self.softTargetSnapshot = snapshot
    ns.db.softTargetSnapshot = snapshot

    SetCVarValue("SoftTargetInteract", "3")
    SetCVarValue("SoftTargetInteractArc", "2")
    SetCVarValue("SoftTargetInteractRange", tostring(ns.settings.interactRange or 12))
    SetCVarValue("SoftTargetIconInteract", ns.settings.blockNearbyNPCs and "0" or "1")
    SetCVarValue("SoftTargetIconGameObject", "1")
end

function Fishing:RestoreSoftTarget()
    local snapshot = self.softTargetSnapshot or ns.db.softTargetSnapshot
    if not snapshot then
        self.softTargetSnapshot = nil
        ns.db.softTargetSnapshot = nil
        return
    end

    local ourValues = {
        SoftTargetInteract = "3",
        SoftTargetInteractArc = "2",
        SoftTargetInteractRange = tostring(ns.settings.interactRange or 12),
        SoftTargetIconInteract = ns.settings.blockNearbyNPCs and "0" or "1",
        SoftTargetIconGameObject = "1",
    }

    for cvar, value in pairs(snapshot) do
        local current = GetCVarValue(cvar)
        if current == nil or current == ourValues[cvar] then
            SetCVarValue(cvar, value)
        end
    end

    self.softTargetSnapshot = nil
    ns.db.softTargetSnapshot = nil
end

local function ShouldHideNameplates()
    if not ns.settings.hideNameplates then
        return false
    end
    -- BetterFishing snapshots and restores the same CVars; running both
    -- would let one addon's restore undo the other's snapshot.
    if IsAddOnLoaded and IsAddOnLoaded("BetterFishing") then
        return false
    end
    return true
end

local function NameplateValues()
    return {
        nameplateShowEnemies = "0",
        nameplateShowFriendlyPlayers = "0",
        UnitNameNPC = "0",
        UnitNameNonCombatCreatureName = "0",
        UnitNameHostleNPC = "1",
        UnitNameInteractiveNPC = "0",
        UnitNameFriendlySpecialNPCName = "0",
    }
end

function Fishing:ApplyNameplates()
    if not ShouldHideNameplates() then
        return
    end
    if not self.nameplateSnapshot then
        local snapshot = {}
        for _, cvar in ipairs(NAMEPLATE_CVARS) do
            local value = GetCVarValue(cvar)
            if value ~= nil then
                snapshot[cvar] = value
            end
        end
        self.nameplateSnapshot = snapshot
        ns.db.nameplateSnapshot = snapshot
    end
    for cvar, value in pairs(NameplateValues()) do
        SetCVarValue(cvar, value)
    end
end

function Fishing:RestoreNameplates()
    local snapshot = self.nameplateSnapshot or ns.db.nameplateSnapshot
    if not snapshot then
        self.nameplateSnapshot = nil
        ns.db.nameplateSnapshot = nil
        return
    end
    local ourValues = NameplateValues()
    for cvar, value in pairs(snapshot) do
        local current = GetCVarValue(cvar)
        if current == nil or current == ourValues[cvar] then
            SetCVarValue(cvar, value)
        end
    end
    self.nameplateSnapshot = nil
    ns.db.nameplateSnapshot = nil
end

function Fishing:OnGlobalMouseDown(button)
    if button ~= "RightButton" then
        return
    end
    if not ns.settings.doubleClick then
        return
    end
    if InCombatLockdown() then
        return
    end
    if IsMouseButtonDown("LeftButton") then
        return
    end
    if GetNumLootItems() > 0 then
        return
    end
    local focus = GetMouseFocusCompat()
    if focus and WorldFrame and focus ~= WorldFrame then
        return
    end

    local now = GetTime()
    local last = self.lastRightClick or 0
    local window = ns.settings.doubleClickWindow or 0.2
    self.lastRightClick = now

    if now - last < 0.05 or now - last > window then
        return
    end

    self.lastRightClick = 0

    if self:IsFishing() then
        self:SetMouseInteract()
    else
        local canCast = self:CanCast()
        if canCast then
            self:ArmCast(true)
        end
    end
end

function Fishing:RecoverState()
    if not self:IsFishing() then
        self.state = "idle"
        self:ClearBindings()
        self:RestoreSound()
        self:RestoreNameplates()
    end
end

function Fishing:RegisterEvents()
    if self.eventsRegistered then
        return
    end
    self.eventsRegistered = true

    ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", function(_, unit, _, spellID)
        if unit == "player" then
            Fishing:OnChannelStart(spellID)
        end
    end)

    ns:RegisterEvent("UNIT_SPELLCAST_START", function(_, unit, _, spellID)
        if unit == "player" then
            Fishing:OnChannelStart(spellID)
        end
    end)

    ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP", function(_, unit, _, spellID)
        if unit == "player" and IsFishingSpellID(spellID) then
            Fishing:OnChannelStop()
        end
    end)

    ns:RegisterEvent("UNIT_SPELLCAST_STOP", function(_, unit, _, spellID)
        if unit == "player" and IsFishingSpellID(spellID) then
            Fishing:OnChannelStop()
        end
    end)

    local function OnFailed(_, unit, _, spellID)
        if unit == "player"
            and IsFishingSpellID(spellID)
            and (Fishing.state == "waiting" or Fishing.state == "lootwait")
        then
            Fishing:Finish("failed")
        end
    end

    ns:RegisterEvent("UNIT_SPELLCAST_FAILED", OnFailed)
    ns:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED", OnFailed)

    ns:RegisterEvent("LOOT_READY", function()
        Fishing:OnLootReady()
    end)

    ns:RegisterEvent("LOOT_OPENED", function()
        Fishing:OnLootReady()
    end)

    ns:RegisterEvent("LOOT_CLOSED", function()
        Fishing:OnLootClosed()
    end)

    ns:RegisterEvent("GLOBAL_MOUSE_DOWN", function(_, button)
        Fishing:OnGlobalMouseDown(button)
    end)

    ns:RegisterEvent("PLAYER_REGEN_DISABLED", function()
        if ns.Gear then
            ns.Gear:OnCombatStart()
        end
        if Fishing.state ~= "idle" then
            Fishing:Finish("combat")
        end
    end)

    ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
        if Fishing.pendingBindingReset then
            Fishing.pendingBindingReset = false
            if Fishing:IsFishing() then
                Fishing:ApplyInteractBindings()
            else
                Fishing:ClearBindings()
            end
        end
        if ns.Gear then
            ns.Gear:OnCombatEnd()
        end
    end)

    ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
        Fishing:RecoverState()
    end)
end

function Fishing:OnEnable()
    self:GetSecureButton()
    self:RegisterEvents()

    if ns.db.soundSnapshot then
        self.soundSnapshot = ns.db.soundSnapshot
        self:RestoreSound()
    end
    if ns.db.softTargetSnapshot then
        self.softTargetSnapshot = ns.db.softTargetSnapshot
        self:RestoreSoftTarget()
    end
    if ns.db.nameplateSnapshot then
        self.nameplateSnapshot = ns.db.nameplateSnapshot
        self:RestoreNameplates()
    end

    self:ApplySoftTarget()
    self:RecoverState()
end

function Fishing:OnDisable()
    self:ClearBindings()
    self:RestoreSound()
    self:RestoreSoftTarget()
    self:RestoreNameplates()
    self.state = "idle"
end
