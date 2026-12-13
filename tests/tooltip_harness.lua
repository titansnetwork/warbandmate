local function Widget(kind)
    local w = {
        kind = kind or "frame", text = "", scripts = {}, shown = true,
        enabled = true, state = "NORMAL", checked = false, name = "stub",
    }
    function w:SetSize() end
    function w:SetPoint() end
    function w:ClearAllPoints() end
    function w:SetAllPoints() end
    function w:SetWidth() end
    function w:SetHeight() end
    function w:SetJustifyH() end
    function w:SetSpacing() end
    function w:SetText(v) self.text = tostring(v or "") end
    function w:GetText() return self.text end
    function w:SetTextColor() end
    function w:SetColorTexture() end
    function w:SetTexture() end
    function w:SetBackdrop() end
    function w:SetBackdropColor() end
    function w:SetBackdropBorderColor() end
    function w:SetScript(name, fn) self.scripts[name] = fn end
    function w:GetScript(name) return self.scripts[name] end
    function w:Show() self.shown = true end
    function w:Hide() self.shown = false end
    function w:SetShown(v) self.shown = v and true or false end
    function w:IsShown() return self.shown end
    function w:SetEnabled(v) self.enabled = v and true or false end
    function w:SetButtonState(s) self.state = s end
    function w:SetChecked(v) self.checked = v and true or false end
    function w:GetChecked() return self.checked end
    function w:SetCheckedTexture() end
    function w:SetDisabledCheckedTexture() end
    function w:SetNormalTexture() end
    function w:SetPushedTexture() end
    function w:SetHighlightTexture() end
    function w:GetPoint() return "CENTER", nil, nil, 0, 0 end
    function w:StartMoving() end
    function w:StopMovingOrSizing() end
    function w:SetFrameStrata() end
    function w:SetClampedToScreen() end
    function w:SetMovable() end
    function w:EnableMouse() end
    function w:RegisterForDrag() end
    function w:RegisterEvent() end
    function w:UnregisterEvent() end
    function w:CreateFontString() return Widget("fontstring") end
    function w:CreateTexture() return Widget("texture") end
    function w:GetName() return self.name end
    function w:GetID() return 1 end
    function w:SetID() end
    function w:GetWidth() return 100 end
    function w:GetHeight() return 20 end
    function w:GetEffectiveScale() return 1 end
    function w:GetFrameLevel() return 1 end
    function w:SetFrameLevel() end
    function w:SetAlpha() end
    function w:SetScale() end
    function w:SetParent() end
    function w:SetMultiLine() end
    function w:SetAutoFocus() end
    function w:SetFontObject() end
    function w:SetTextInsets() end
    function w:ClearFocus() end
    function w:HasFocus() return false end
    function w:SetFocus() end
    function w:SetCursorPosition() end
    function w:SetSelection() end
    function w:SetMaxLetters() end
    function w:SetNumeric() end
    function w:HighlightText() end
    function w:SetScrollChild() end
    function w:GetVerticalScroll() return 0 end
    function w:SetVerticalScroll() end
    function w:GetVerticalScrollRange() return 0 end
    function w:SetHyperlinksEnabled() end
    function w:SetJustifyV() end
    function w:SetWordWrap() end
    function w:SetNonSpaceWrap() end
    function w:SetMaxLines() end
    function w:SetShadowColor() end
    function w:SetShadowOffset() end
    function w:SetTexCoord() end
    function w:SetVertexColor() end
    function w:SetGradient() end
    function w:SetGradientAlpha() end
    return w
end

function CreateFrame(kind, name, parent, template) return Widget(kind or "frame") end
UIParent = Widget("frame")
UISpecialFrames = {}
StaticPopupDialogs = {}
YES = "Yes"
NO = "No"
Constants = { MacroConsts = { MAX_ACCOUNT_MACROS = 120, MAX_CHARACTER_MACROS = 18 } }
SlashCmdList = {}
DEFAULT_CHAT_FRAME = nil
C_AddOns = { GetAddOnMetadata = function() return "1.0.0" end }
function GetAddOnMetadata() return "1.0.0" end
function GetLocale() return "zhCN" end
MAX_LEVEL = 80
function GetMaxPlayerLevel() return 80 end
function UnitClass() return "Mage", "MAGE", 8 end
function UnitRace() return "Human", "Human", 1 end
function UnitFactionGroup() return "Alliance" end
function UnitFullName() return "Main", "TestRealm" end
function GetRealmName() return "TestRealm" end
function GetNormalizedRealmName() return "TestRealm" end
function UnitLevel() return 80 end
function GetSpecialization() return 1 end
function GetSpecializationInfo() return 63, "Fire", nil, nil, "DAMAGER" end
function GetAverageItemLevel() return 600.0, 605.0 end
function GetMoney() return 1234567 end
function GetProfessions() return {} end
function GetProfessionInfo() return nil end
function GetZoneText() return "Stub Zone" end
function GetNumSavedInstances() return 0 end
function GetSavedInstanceInfo() return nil end
function RequestRaidInfo() end
function GetInventoryItemLink() return nil end
function GetInventoryItemID() return nil end
function GetBuildInfo() return "12.1.7", "60000", "2026-01-01", 120107 end
function GetMoneyString() return "" end
function time() return 1700000000 end
function GetTime() return 1000 end
function date(fmt) return "2026-01-01" end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function CopyToClipboard() end
function InCombatLockdown() return false end
C_Timer = { After = function(_, fn) if type(fn) == "function" then fn() end end, NewTicker = function() return { Cancel = function() end } end }
function hooksecurefunc() end
function debugstack() return "stub stack" end
unpack = table.unpack
Settings = nil
InterfaceOptions_AddCategory = nil
C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return 86400 end }
C_Map = { GetBestMapForUnit = function() return nil end, GetMapInfo = function() return nil end }
C_SkillInfo = { GetSkillLineInfoByID = function() return nil end, GetNumSkillLines = function() return 0 end, GetSkillLineInfo = function() return nil end }
C_Item = {
    GetItemInfo = function() return nil end,
    GetItemInfoInstant = function() return nil end,
    GetItemSpell = function() return nil end,
    GetItemCount = function() return 0 end,
}
C_UnitAuras = { GetPlayerAuraBySpellID = function() return nil end }
C_Spell = { GetSpellName = function() return nil end, GetSpellInfo = function() return nil end, GetSpellTexture = function() return nil end }
C_SpellBook = { IsSpellKnown = function() return false end }
C_CVar = { GetCVar = function() return "0" end, SetCVar = function() return true end }
function GetCVar() return "0" end
function SetCVar() return true end
function UnitChannelInfo() return nil end
function UnitHasVehicleUI() return false end
function UIFrameFadeOut() end
function PlaySoundFile() end
function GetMouseFoci() return {} end
function GetCursorInfo() return nil end
function GetBindingKey() return nil end
function GetNumLootItems() return 0 end
function GetLootSlotLink() return nil end
function GetLootSlotInfo() return nil end
function LootSlot() end
function IsMounted() return false end
function IsFlying() return false end
function IsSwimming() return false end
function UnitAffectingCombat() return false end
function GetNumBagSlots() return 0 end
function GetContainerNumSlots() return 0 end
Enum = { ItemWeaponSubclass = { Fishingpole = 20 } }
INVSLOT_MAINHAND = 16
NUM_BAG_SLOTS = 4
FISHING_SKILL_ID = 356

Enum = Enum or {}
Enum.Profession = Enum.Profession or {}
Enum.Profession.Cooking = 5

C_TradeSkillUI = {
    GetBaseProfessionInfo = function()
        return { profession = 5, professionName = "Cooking", skillLevel = 100, maxSkillLevel = 100 }
    end,
    GetAllRecipeIDs = function()
        return { 1, 2 }
    end,
    GetRecipeInfo = function(id)
        if id == 1 then
            return { recipeID = 1, name = "Test Stew", icon = 1234, learned = true, craftable = true, relativeDifficulty = 0, canSkillUp = false }
        end
        return { recipeID = 2, name = "Test Feast", icon = 5678, learned = false, craftable = false, relativeDifficulty = 3, canSkillUp = true }
    end,
    GetRecipeSchematic = function(id)
        if id == 1 then
            return { reagentSlotSchematics = {
                { quantityRequired = 2, required = true, reagents = { { itemID = 100 } } },
            } }
        end
        return { reagentSlotSchematics = {} }
    end,
    GetCraftableCount = function(id)
        return id == 1 and 3 or 0
    end,
}

C_Item.GetItemInfo = function(itemID)
    return "Reagent " .. tostring(itemID), nil, 1, 1, 1, "Tradeskill", "Cooking", 1, "", 999, 0
end

TooltipDataProcessor = {
    AddTooltipPostCall = function(dataType, callback)
        _G.__tooltipCallback = callback
    end,
}
Enum = Enum or {}
Enum.TooltipDataType = { Item = 1 }

ns = {}
function ns:RegisterModule(name, module) self.modules = self.modules or {}; self.modules[name] = module; self.moduleOrder = self.moduleOrder or {}; self.moduleOrder[#self.moduleOrder + 1] = module end
ns.eventHandlers = {}
ns.frame = Widget("frame")
function ns:RegisterEvent(event, cb) self.eventHandlers[event] = self.eventHandlers[event] or {}; self.eventHandlers[event][#self.eventHandlers[event] + 1] = { callback = cb } end
function ns:Debug() end
function ns:Print(msg) print("PRINT", msg) end
function ns:CopyText() return true end
function ns:GetDataVersion() return (self.db and self.db.meta and self.db.meta.dataVersion) or "x" end
function ns:SafeCall(label, func, ...)
    if type(func) ~= "function" then return false end
    local args = { ... }
    local argCount = select("#", ...)
    local ok, err = xpcall(function() return func(unpack(args, 1, argCount)) end, function(message) return tostring(message) end)
    if not ok then print("SAFECALL ERROR", label, err); self.ErrorLog:Add(label, err, err) end
    return ok
end
function ns:RegisterCommand() end

local function loadFile(file, namespace, addonName)
    local chunk = assert(loadfile(file))
    chunk(addonName or "WarbandMate", namespace)
end

local hostFiles = {
    "Localization.lua", "ErrorLog.lua", "Data.lua", "Core.lua", "FeatureModules.lua", "DataHub.lua", "Roster.lua", "UI.lua", "UI_Modules.lua",
}
for _, f in ipairs(hostFiles) do
    local ok, err = pcall(loadFile, "WarbandMate/" .. f, ns)
    assert(ok, "host " .. f .. ": " .. tostring(err))
end

ns:InitializeDB()
ns:InitializeModules()

local tip = {}
function tip:RegisterModule(name, module) self.modules = self.modules or {}; self.modules[name] = module end
tip.eventHandlers = {}
tip.frame = Widget("frame")
function tip:RegisterEvent(event, cb) self.eventHandlers[event] = self.eventHandlers[event] or {}; self.eventHandlers[event][#self.eventHandlers[event] + 1] = { callback = cb } end
function tip:Debug() end
function tip:Print(msg) print("PRINT", msg) end
function tip:CopyText() return true end
function tip:GetDataVersion() return "1.0.0" end
function tip:SafeCall(label, func, ...)
    if type(func) ~= "function" then return false end
    local args = { ... }
    local argCount = select("#", ...)
    local ok, err = xpcall(function() return func(unpack(args, 1, argCount)) end, function(message) return tostring(message) end)
    if not ok then print("TIP SAFECALL ERROR", label, err) end
    return ok
end
function tip:RegisterCommand() end

WarbandMateAPI:RegisterService("items", {
    Find = function(_, itemID)
        if itemID == 100 then
            return { total = 12, chars = { {}, {} } }
        end
        return nil
    end,
    Count = function(_, itemID) return itemID == 100 and 12 or 0 end,
})

local tipFiles = { "Localization.lua", "Tooltip.lua", "Host.lua" }
for _, f in ipairs(tipFiles) do
    local ok, err = pcall(loadFile, "WarbandMate_Tooltip/" .. f, tip, "WarbandMate_Tooltip")
    assert(ok, "tooltip " .. f .. ": " .. tostring(err))
end

-- CreateFeatureModule defers SavedVariables/module registration until the
-- owning addon fires ADDON_LOADED.
local addonHandlers = ns.eventHandlers and ns.eventHandlers.ADDON_LOADED
if addonHandlers then
    local pending = {}
    for index = 1, #addonHandlers do
        pending[index] = addonHandlers[index]
    end
    for index = 1, #pending do
        ns:SafeCall("event:ADDON_LOADED", pending[index].callback, "ADDON_LOADED", "WarbandMate_Tooltip")
    end
end

assert(ns.plugins["tooltip"], "tooltip plugin not registered")
assert(type(__tooltipCallback) == "function", "tooltip hook missing")
local testTooltip = {
    lines = {},
    AddLine = function(self, text) self.lines[#self.lines + 1] = text end,
    Show = function() end,
}
__tooltipCallback(testTooltip, { id = 100 })
assert(#testTooltip.lines >= 2, "tooltip lines missing")
assert(testTooltip.lines[1]:find("12"), "inventory count missing")
print("TOOLTIP DATA OK")

ns.UI:Show()
ns:RunCommand("tip")
print("TOOLTIP COMMAND OK")
print("TOOLTIP HARNESS DONE")
