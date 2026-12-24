-- tests/v2/stub.lua
-- Permissive WoW API stub for WarbandMate v2 headless tests.
-- Runs on Lua 5.4 (and avoids syntax that would fail under Lua 5.1 where practical).

local unpack = table.unpack or unpack
local noop = function() end

function Mixin(object, ...)
    for index = 1, select("#", ...) do
        local mixin = select(index, ...)
        if type(mixin) == "table" then
            for key, value in pairs(mixin) do
                if rawget(object, key) == nil then
                    rawset(object, key, value)
                end
            end
        end
    end
    return object
end
function CreateFromMixins(...)
    return Mixin({}, ...)
end
_G.Mixin = Mixin
_G.CreateFromMixins = CreateFromMixins

_G.MapCanvasDataProviderMixin = {
    GetMap = function(self)
        return self._wmCanvas
    end,
    OnAdded = function(self)
        if type(self.RefreshAllData) == "function" then
            self:RefreshAllData(false)
        end
    end,
    OnRemoved = function(self) end,
}
_G.MapCanvasPinMixin = {
    UseFrameLevelType = function(self, frameLevelType)
        self._wmFrameLevelType = frameLevelType
    end,
    SetScalingLimits = function(self, scale, minScale, maxScale)
        self._wmScalingLimits = { scale, minScale, maxScale }
    end,
    SetPassThroughButtons = function(self, ...)
        self._wmPassThrough = { ... }
    end,
    SetPosition = function(self, x, y)
        self._wmPinX = tonumber(x) or 0
        self._wmPinY = tonumber(y) or 0
    end,
    GetPosition = function(self)
        return self._wmPinX or 0, self._wmPinY or 0
    end,
}

-- Test-visible state ----------------------------------------------------------
_G.__TEST_LOCALE = _G.__TEST_LOCALE or "zhCN"

_G.__frames = _G.__frames or {}
_G.__framesByName = _G.__framesByName or {}
_G.__addons = _G.__addons or {}
_G.__addonNS = _G.__addonNS or {}
_G.__tocMeta = _G.__tocMeta or {}
_G.__chatMessages = _G.__chatMessages or {}
_G.__timers = _G.__timers or {}
_G.__tickers = _G.__tickers or {}
_G.__cvars = _G.__cvars or {}
_G.__missingTOCFiles = _G.__missingTOCFiles or {}
_G.__testTime = _G.__testTime or 0
_G.__collectionFixtures = _G.__collectionFixtures or {
    mounts = {},
    pets = {},
    toys = {},
    heirlooms = {},
    housing = {},
    transmog = { categories = {}, appearances = {}, sourceInfos = {} },
}
_G.__dungeonFixtures = _G.__dungeonFixtures or {
    tiers = { "Classic", "Midnight" },
    instances = {
        {
            tier = 2,
            isRaid = false,
            journalID = 9001,
            name = "Shadowguard Point",
            mapID = 901,
            areaMapID = 0,
            floors = { 910 },
            bosses = {
                { journalEncounterID = 9101, dungeonEncounterID = 1001, name = "Boss One", mapID = 910, x = 0.25, y = 0.30 },
                { journalEncounterID = 9102, dungeonEncounterID = 1002, name = "Boss Two", mapID = 910, x = 0.70, y = 0.60 },
            },
            entrance = { mapID = 50, x = 0.40, y = 0.50, name = "Shadowguard Point" },
        },
        {
            tier = 1,
            isRaid = true,
            journalID = 9002,
            name = "Test Raid",
            mapID = 902,
            areaMapID = 0,
            floors = { 920, 921 },
            bosses = {
                { journalEncounterID = 9201, dungeonEncounterID = 2001, name = "First Boss", mapID = 920, x = 0.20, y = 0.40 },
                { journalEncounterID = 9202, dungeonEncounterID = 2002, name = "Second Boss", mapID = 920, x = 0.80, y = 0.40 },
                { journalEncounterID = 9203, dungeonEncounterID = 2003, name = "Final Boss", mapID = 921, x = 0.50, y = 0.50 },
            },
            entrance = { mapID = 51, x = 0.50, y = 0.20, name = "Test Raid" },
        },
    },
    maps = {
        [1400] = { mapID = 1400, name = "Test Continent", mapType = 1, parentMapID = 0 },
        [50] = { mapID = 50, name = "Test Zone", mapType = 3, parentMapID = 1400 },
        [51] = { mapID = 51, name = "Test Raid Zone", mapType = 3, parentMapID = 1400 },
        [910] = { mapID = 910, name = "Shadowguard Point", mapType = 4, parentMapID = 50 },
        [920] = { mapID = 920, name = "Test Raid Lower", mapType = 4, parentMapID = 51 },
        [921] = { mapID = 921, name = "Test Raid Upper", mapType = 4, parentMapID = 51 },
    },
    layers = {
        [910] = { layerWidth = 1000, layerHeight = 600, tileWidth = 500, tileHeight = 300, textures = { 91001, 91002, 91003, 91004 } },
        [920] = { layerWidth = 512, layerHeight = 512, tileWidth = 256, tileHeight = 256, textures = { 92001, 92002, 92003, 92004 } },
        [921] = { layerWidth = 512, layerHeight = 512, tileWidth = 256, tileHeight = 256, textures = { 92101, 92102, 92103, 92104 } },
    },
    achievements = {
        [12548] = { name = "Test Achievement", points = 10, completed = true },
        [12550] = { name = "Meta Achievement", points = 15, completed = false },
        [12551] = { name = "Other Achievement", points = 5, completed = false },
    },
    factions = {
        { factionID = 101, name = "Test Faction", reaction = 5, currentStanding = 100,
            currentReactionThreshold = 0, nextReactionThreshold = 3000, isAccountWide = true },
        { factionID = 102, name = "Paragon Faction", reaction = 8, currentStanding = 500,
            currentReactionThreshold = 0, nextReactionThreshold = 999, isAccountWide = false,
            paragon = { current = 50, threshold = 100 } },
    },
    loot = {
        [9001] = {
            [1] = {
                [9101] = { 111, 112 },
                [9102] = { 113 },
            },
            [2] = {
                [9101] = { 211, 212 },
                [9102] = { 213 },
            },
            [23] = {
                [9101] = { 231 },
                [9102] = { 232 },
            },
        },
        [9002] = {
            [7] = {
                [9201] = { 471 },
                [9202] = { 472 },
                [9203] = { 473 },
            },
            [17] = {
                [9201] = { 471 },
                [9202] = { 472 },
                [9203] = { 473 },
            },
            [14] = {
                [9201] = { 741 },
                [9202] = { 742 },
                [9203] = { 743 },
            },
            [15] = {
                [9201] = { 751, 752 },
                [9202] = { 753 },
                [9203] = { 754 },
            },
            [16] = {
                [9201] = { 761 },
                [9202] = { 762 },
                [9203] = { 763 },
            },
        },
    },
    lockouts = {
        {
            name = "Test Raid", lockoutId = 777, reset = 90000, difficultyId = 15,
            locked = true, extended = false, instanceIDMostSig = 9002, isRaid = true,
            maxPlayers = 30, difficultyName = "Heroic", numEncounters = 3,
            encounterProgress = 2, extendDisabled = false, instanceId = 9002,
            encounters = {
                { name = "First Boss", icon = 134400, killed = true },
                { name = "Second Boss", icon = 134400, killed = true },
                { name = "Final Boss", icon = 134400, killed = false },
            },
        },
        {
            name = "Test Raid", lockoutId = 778, reset = 85000, difficultyId = 14,
            locked = false, extended = false, instanceIDMostSig = 9002, isRaid = true,
            maxPlayers = 30, difficultyName = "Normal", numEncounters = 3,
            encounterProgress = 1, extendDisabled = false, instanceId = 9002,
            encounters = {
                { name = "First Boss", icon = 134400, killed = true },
            },
        },
        {
            name = "Shadowguard Point", lockoutId = 779, reset = 40000, difficultyId = 2,
            locked = true, extended = false, instanceIDMostSig = 9001, isRaid = false,
            maxPlayers = 5, difficultyName = "Heroic", numEncounters = 2,
            encounterProgress = 1, extendDisabled = false, instanceId = 9001,
            encounters = {
                { name = "Boss One", icon = 134400, killed = true },
                { name = "Boss Two", icon = 134400, killed = false },
            },
        },
    },
}

local function rawGetTable(name)
    local value = rawget(_G, name)
    if type(value) ~= "table" then
        value = {}
        rawset(_G, name, value)
    end
    return value
end

local function GetOrCreateList(name)
    local value = rawget(_G, name)
    if type(value) ~= "table" then
        value = {}
        rawset(_G, name, value)
    end
    return value
end

local function PermissiveNamespace(overrides)
    local ns = {}
    for key, value in pairs(overrides or {}) do
        ns[key] = value
    end
    return setmetatable(ns, {
        __index = function(self, key)
            if type(key) ~= "string" then
                return nil
            end
            local fn
            if key:match("^GetNum") then
                fn = function() return 0 end
            elseif key:match("^Is") or key:match("^Has") or key:match("^Can") or key:match("^Should") then
                fn = function() return false end
            elseif key:match("^Does") then
                fn = function() return false end
            else
                fn = function() return nil end
            end
            rawset(self, key, fn)
            return fn
        end,
    })
end
_G.__PermissiveNamespace = PermissiveNamespace

-- Widget methods --------------------------------------------------------------
local FrameMethods = {}
local NewWidget

local GENERIC_METHODS = {
    "SetPoint", "ClearAllPoints", "GetPoint", "GetNumPoints", "SetSize", "GetSize",
    "SetWidth", "GetWidth", "SetHeight", "GetHeight", "SetAllPoints", "SetParent",
    "GetParent", "GetName", "GetChildren", "GetRegions", "GetObjectType", "GetFrameType",
    "GetDebugName", "SetID", "GetID", "SetScript", "GetScript", "HookScript",
    "RegisterEvent", "UnregisterEvent", "RegisterUnitEvent", "UnregisterAllEvents",
    "IsEventRegistered", "Show", "Hide", "SetShown", "IsShown", "IsVisible", "IsHidden",
    "SetAlpha", "GetAlpha", "SetScale", "GetScale", "SetFrameStrata", "GetFrameStrata",
    "SetFrameLevel", "GetFrameLevel", "SetToplevel", "SetClampedToScreen", "SetMovable",
    "IsMovable", "SetUserPlaced", "SetResizable", "SetDontSavePosition", "StartMoving",
    "StopMovingOrSizing", "SetHitRectInsets", "EnableMouse", "IsMouseEnabled",
    "EnableMouseWheel", "EnableKeyboard", "SetPropagateKeyboardInput", "RegisterForDrag",
    "RegisterForClicks", "SetAttribute", "GetAttribute", "SetBackdrop", "SetBackdropColor",
    "SetBackdropBorderColor", "SetBackdropStyle", "SetColorTexture", "SetTexture",
    "SetAtlas", "SetTexCoord", "SetVertexColor", "SetDesaturated", "SetBlendMode",
    "SetDrawLayer", "SetTexelSnappingBias", "SetSnapToPixelGrid", "SetRotation",
    "SetGradient", "SetTextureSliceMargins", "SetTextureSliceMode", "SetMaskTexture",
    "SetFontObject", "GetFontObject", "SetFont", "GetFont", "SetTextColor",
    "GetTextColor", "SetText", "GetText", "SetShadowOffset", "SetShadowColor",
    "SetJustifyH", "GetJustifyH", "SetJustifyV", "SetWordWrap", "SetNonSpaceWrap",
    "SetSpacing", "SetTextScale", "SetTextInsets", "SetMultiLine", "SetAutoFocus",
    "SetMaxLetters", "SetMaxBytes", "SetFocus", "ClearFocus", "HasFocus",
    "HighlightText", "SetCursorPosition", "GetCursorPosition", "SetChecked", "GetChecked",
    "SetEnabled", "GetEnabled", "Enable", "Disable", "IsEnabled", "Lock", "Unlock",
    "SetNormalTexture", "SetPushedTexture", "SetHighlightTexture", "SetDisabledTexture",
    "SetCheckedTexture", "SetNormalAtlas", "SetPushedAtlas", "SetHighlightAtlas",
    "SetDisabledAtlas", "SetCheckedAtlas", "SetNormalFontObject", "SetPushedTextOffset",
    "SetButtonState", "GetButtonState", "SetMotionScriptsWhileDisabled", "Click",
    "SetValue", "GetValue", "SetMinMaxValues", "GetMinMaxValues", "SetValueStep",
    "GetValueStep", "SetObeyStepOnDrag", "SetThumbTexture", "SetOrientation",
    "SetStepsPerPage", "SetSliderValues", "SetScrollChild", "GetScrollChild",
    "SetVerticalScroll", "GetVerticalScroll", "SetHorizontalScroll", "GetHorizontalScroll",
    "GetVerticalScrollRange", "GetHorizontalScrollRange", "SetScrollOffset",
    "SetHideIfUnscrollable", "SetPropagateKeyboardInput", "SetFixedFrameStrata",
    "SetFixedFrameLevel", "SetForbidden", "SetObeyStepOnDrag", "SetPortraitTexture",
    "SetPortraitToAsset", "SetPortraitToTexture", "SetPushedTextOffset", "SetText",
    "GetTextWidth", "GetStringWidth", "GetNumLines", "SetInsertMode", "Insert",
    "SetTextInsets", "Clear", "SetCount", "SetCountText", "SetBarValues", "GetBarValues",
    "SetColorValue", "SetColorValueTexture", "SetColorValueThumbTexture", "SetColorTexture",
    "SetTexture", "SetVertexColor", "SetAlpha", "SetDrawLayer", "SetBlendMode",
    "SetRotation", "SetTexCoord", "SetGradient", "SetDesaturated", "SetMaskTexture",
    "CreateTexture", "CreateFontString", "CreateMaskTexture", "CreateLine",
    "CreateAnimationGroup", "CreateAnimation", "Play", "Stop", "Finish", "SetLooping",
    "SetToFinalAlpha", "SetDuration", "SetOrder", "SetOffset", "SetFromAlpha",
    "SetToAlpha", "SetScale", "SetTranslation", "SetRotation", "SetSmoothing",
    "SetStartDelay", "SetChildKey", "SetTargetKey", "SetTarget", "SetTargetName",
    "SetTargetParent", "SetLayoutIndex", "SetOnFinished", "SetScript", "SetPlaying",
    "SetStartPoint", "SetEndPoint", "SetHitRectInsets", "SetMouseClickEnabled",
    "SetMouseMotionEnabled", "SetObeyStepOnDrag", "SetUseParentLevel", "SetSize",
    "SetWidth", "SetHeight", "SetPoint", "ClearAllPoints", "SetAllPoints",
    "SetBackdrop", "SetBackdropColor", "SetBackdropBorderColor", "Refresh", "Update",
    "SetTextToFit", "SetWordWrap", "SetJustifyH", "SetJustifyV", "SetTextColor",
    "SetShadowColor", "SetShadowOffset", "SetFont", "SetFontObject", "SetSpacing",
    "SetTextScale", "SetTextInsets", "SetMultiLine", "SetAutoFocus", "SetMaxLetters",
    "SetMaxBytes", "SetCursorPosition", "HighlightText", "SetFocus", "ClearFocus",
    "GetText", "GetFontString", "GetFontString", "SetText", "SetNormalFontObject",
    "SetDisabledFontObject", "SetHighlightFontObject", "SetPushedFontObject",
    "SetIcon", "SetNormalTexture", "SetPushedTexture", "SetHighlightTexture",
    "SetDisabledTexture", "SetCheckedTexture", "SetNormalAtlas", "SetPushedAtlas",
    "SetHighlightAtlas", "SetDisabledAtlas", "SetCheckedAtlas", "SetTexCoord",
    "SetTexture", "SetAtlas", "SetSize", "SetWidth", "SetHeight", "SetPoint",
    "GetThumbTexture", "GetValue", "GetMinMaxValues", "GetValueStep",
    "SetValue", "SetMinMaxValues", "SetValueStep", "SetObeyStepOnDrag",
    "SetOrientation", "SetStepsPerPage", "SetThumbTexture", "Enable", "Disable",
    "SetEnabled", "GetEnabled", "IsEnabled", "Lock", "Unlock", "SetChecked", "GetChecked",
    "SetText", "GetText", "SetShown", "Show", "Hide", "IsShown", "SetAlpha",
    "SetPoint", "SetWidth", "SetHeight", "SetSize", "SetJustifyH", "SetWordWrap",
    "SetTextColor", "SetFont", "SetFontObject", "SetAllPoints", "SetColorTexture",
    "SetTexture", "SetTexCoord", "SetDrawLayer", "SetParent", "GetParent", "GetName",
    "GetObjectType", "GetWidth", "GetHeight", "GetSize", "GetPoint", "ClearAllPoints",
    "HookScript", "GetScript", "SetScript", "SetScrollChild", "GetScrollChild",
    "SetVerticalScroll", "GetVerticalScroll", "GetVerticalScrollRange",
    "SetHorizontalScroll", "GetHorizontalScroll", "GetHorizontalScrollRange",
    "SetScrollOffset", "CreateMaskTexture", "SetMaskTexture",
}

for _, name in ipairs(GENERIC_METHODS) do
    if not FrameMethods[name] then
        FrameMethods[name] = function() return nil end
    end
end

-- Explicit widget methods -----------------------------------------------------
function FrameMethods:GetName() return self.name end
function FrameMethods:GetParent() return self.parent end
function FrameMethods:GetObjectType() return self._type or "Frame" end
function FrameMethods:GetFrameType() return self._type or "Frame" end
function FrameMethods:GetChildren() return unpack(self.children or {}) end
function FrameMethods:GetRegions() return unpack(self.regions or {}) end
function FrameMethods:GetDebugName() return self.name or ("<" .. tostring(self._type or "Frame") .. ">") end

function FrameMethods:SetScript(script, func)
    if func ~= nil and type(script) == "string" and string.lower(script) == "onclick"
        and self._type ~= "Button" and self._type ~= "Checkbox" and self._type ~= "CheckButton" then
        error("Frame:SetScript(): Cannot assign script handler for 'onclick' (script type not supported by this object)")
    end
    if func == nil then
        self.scripts[script] = nil
    else
        self.scripts[script] = func
    end
end
function FrameMethods:RegisterForClicks(...)
    self.registeredClicks = { ... }
end
function FrameMethods:GetRegisteredClicks()
    return self.registeredClicks
end
function FrameMethods:RegisterForDrag(...)
    self.registeredDrags = { ... }
end
function FrameMethods:GetScript(script, ...)
    local func = self.scripts[script]
    if func then
        return func, ...
    end
    return nil
end
function FrameMethods:HookScript(script, func)
    if type(func) ~= "function" then
        return
    end
    self.hooks[script] = self.hooks[script] or {}
    self.hooks[script][#self.hooks[script] + 1] = func
end

function FrameMethods:RegisterEvent(event, ...)
    if type(event) ~= "string" then
        return
    end
    if not self.registeredEvents[event] then
        self.registeredEvents[event] = true
        self.registeredEventList[#self.registeredEventList + 1] = event
    end
    for index = 1, select("#", ...) do
        local extra = select(index, ...)
        if type(extra) == "string" then
            self.registeredEvents[extra] = true
        end
    end
end
function FrameMethods:UnregisterEvent(event)
    self.registeredEvents[event] = nil
end
function FrameMethods:UnregisterAllEvents()
    self.registeredEvents = {}
    self.registeredEventList = {}
end
function FrameMethods:IsEventRegistered(event)
    return self.registeredEvents[event] and true or false
end
function FrameMethods:RegisterUnitEvent(event, ...)
    self:RegisterEvent(event)
end

function FrameMethods:SetPoint(...)
    local point = { n = select("#", ...), ... }
    self.points[#self.points + 1] = point
    return self
end
function FrameMethods:ClearAllPoints()
    self.points = {}
end
function FrameMethods:GetPoint(index)
    local point = self.points[index or 1]
    if not point then
        return nil
    end
    return unpack(point, 1, point.n or #point)
end
function FrameMethods:GetNumPoints()
    return #self.points
end
function FrameMethods:SetSize(width, height)
    self.width = tonumber(width) or self.width or 0
    self.height = tonumber(height or width) or self.height or 0
    return self
end
function FrameMethods:SetWidth(width)
    self.width = tonumber(width) or self.width or 0
    return self
end
function FrameMethods:SetHeight(height)
    self.height = tonumber(height) or self.height or 0
    return self
end
function FrameMethods:GetWidth()
    return self.width or 0
end
function FrameMethods:GetHeight()
    return self.height or 0
end
function FrameMethods:GetSize()
    return self.width or 0, self.height or 0
end
function FrameMethods:SetAllPoints(relativeTo)
    self.allPoints = relativeTo or self.parent or true
    return self
end
function FrameMethods:SetParent(parent)
    self.parent = parent
    if parent and parent.children and not self._parentAdded then
        parent.children[#parent.children + 1] = self
        self._parentAdded = true
    end
    return self
end
function FrameMethods:Show()
    self.shown = true
    return self
end
function FrameMethods:Hide()
    self.shown = false
    if self._type == "GameTooltip" then
        self._owner = nil
    end
    return self
end
function FrameMethods:SetShown(shown)
    self.shown = shown and true or false
    return self
end
function FrameMethods:IsShown() return self.shown and true or false end
function FrameMethods:IsVisible() return self:IsShown() end
function FrameMethods:IsHidden() return not self.shown end
function FrameMethods:SetOwner(owner, anchor, x, y)
    self._owner = owner
    self._ownerAnchor = anchor
    self._ownerX = x
    self._ownerY = y
    return self
end
function FrameMethods:GetOwner() return self._owner end
function FrameMethods:IsOwned(frame) return self._owner == frame end

function FrameMethods:SetAlpha(alpha)
    self.alpha = tonumber(alpha) or 1
    return self
end
function FrameMethods:GetAlpha() return self.alpha or 1 end
function FrameMethods:SetScale(scale)
    self.scale = tonumber(scale) or 1
    return self
end
function FrameMethods:GetScale() return self.scale or 1 end
function FrameMethods:SetThickness(thickness)
    self.thickness = tonumber(thickness) or 0
    return self
end
function FrameMethods:GetThickness() return self.thickness or 0 end
function FrameMethods:SetHitRectThickness(thickness)
    self.hitRectThickness = tonumber(thickness) or 0
    return self
end
function FrameMethods:GetHitRectThickness() return self.hitRectThickness or 0 end
function FrameMethods:SetStartPoint(point, relativeTo, x, y)
    if type(relativeTo) == "number" then
        x, y = relativeTo, x
        relativeTo = self.parent
    end
    self.startPoint = {
        point = point,
        relativeTo = relativeTo,
        x = tonumber(x) or 0,
        y = tonumber(y) or 0,
    }
    return self
end
function FrameMethods:SetEndPoint(point, relativeTo, x, y)
    if type(relativeTo) == "number" then
        x, y = relativeTo, x
        relativeTo = self.parent
    end
    self.endPoint = {
        point = point,
        relativeTo = relativeTo,
        x = tonumber(x) or 0,
        y = tonumber(y) or 0,
    }
    return self
end
function FrameMethods:GetStartPoint()
    local value = self.startPoint or {}
    return value.point, value.relativeTo, value.x or 0, value.y or 0
end
function FrameMethods:GetEndPoint()
    local value = self.endPoint or {}
    return value.point, value.relativeTo, value.x or 0, value.y or 0
end
function FrameMethods:SetFrameStrata(strata) self.strata = strata end
function FrameMethods:GetFrameStrata() return self.strata or "MEDIUM" end
function FrameMethods:SetFrameLevel(level) self.level = tonumber(level) or 1 end
function FrameMethods:GetFrameLevel() return self.level or 1 end
function FrameMethods:SetToplevel(value) self.toplevel = value and true or false end
function FrameMethods:SetClampedToScreen(value) self.clamped = value and true or false end
function FrameMethods:SetMovable(value) self.movable = value and true or false end
function FrameMethods:IsMovable() return self.movable and true or false end
function FrameMethods:IsClampedToScreen() return self.clamped and true or false end
function FrameMethods:IsProtected() return self.protected and true or false end
function FrameMethods:StartMoving()
    self.moving = true
    self.moveCount = (self.moveCount or 0) + 1
end
function FrameMethods:StopMovingOrSizing()
    self.moving = false
    return self
end
function FrameMethods:EnableMouse(enabled)
    self.mouseEnabled = enabled and true or false
end
function FrameMethods:IsMouseEnabled()
    return self.mouseEnabled and true or false
end
function FrameMethods:EnableMouseWheel(enabled)
    self.mouseWheelEnabled = enabled and true or false
end
function FrameMethods:IsMouseWheelEnabled()
    return self.mouseWheelEnabled and true or false
end
function FrameMethods:SetPropagateMouseClicks(enabled)
    self.propagateMouseClicks = enabled and true or false
end
function FrameMethods:SetPropagateMouseMotion(enabled)
    self.propagateMouseMotion = enabled and true or false
end
function FrameMethods:IsUserPlaced() return self.userPlaced and true or false end
function FrameMethods:SetUserPlaced(value) self.userPlaced = value and true or false end
function FrameMethods:SetBackdrop(backdrop) self.backdrop = backdrop end
function FrameMethods:SetBackdropColor(r, g, b, a) self.backdropColor = { r, g, b, a } end
function FrameMethods:SetBackdropBorderColor(r, g, b, a) self.backdropBorderColor = { r, g, b, a } end

function FrameMethods:Insert(text)
    self.text = (self.text or "") .. tostring(text or "")
end
function FrameMethods:SetText(text)
    if type(text) ~= "string" then
        error("bad argument #2 to 'SetText' (Usage: self:SetText([string]))", 2)
    end
    self.text = text
    if self.Text and self.Text ~= self and self.Text.SetText then
        self.Text:SetText(self.text)
    end
    if self._type == "GameTooltip" then
        self._nativeCalls = {
            { method = "SetText", args = { self.text }, count = 1 },
        }
        self._lastNativeMethod = "SetText"
        self._lastNativeArgs = { self.text }
        self._lastNativeCount = 1
    end
end
function FrameMethods:GetText()
    return self.text or ""
end
function FrameMethods:SetTextColor(r, g, b, a)
    self.textColor = { r, g, b, a }
end
function FrameMethods:GetTextColor()
    local color = self.textColor or { 1, 1, 1, 1 }
    return color[1], color[2], color[3], color[4]
end
function FrameMethods:SetFontObject(font) self.fontObject = font end
function FrameMethods:GetFontObject() return self.fontObject end
function FrameMethods:GetFont()
    return self.font or self.fontObject or "Fonts\\FRIZQT__.TTF", self.fontSize or 12, self.fontFlags
end
function FrameMethods:SetFont(font, size, flags) self.font = font; self.fontSize = size; self.fontFlags = flags end
function FrameMethods:SetIgnoreParentScale(value)
    self.ignoreParentScale = value and true or false
    return self
end
function FrameMethods:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
function FrameMethods:SetJustifyH(justify) self.justifyH = justify end
function FrameMethods:GetJustifyH() return self.justifyH or "LEFT" end
function FrameMethods:SetJustifyV(justify) self.justifyV = justify end
function FrameMethods:GetJustifyV() return self.justifyV or "MIDDLE" end
function FrameMethods:AddMaskTexture(mask)
    self.maskTextures = self.maskTextures or {}
    self.maskTextures[#self.maskTextures + 1] = mask
    self.maskTexture = mask
    return true
end
function FrameMethods:RemoveMaskTexture(mask)
    if not self.maskTextures then return false end
    for index = #self.maskTextures, 1, -1 do
        if self.maskTextures[index] == mask then
            table.remove(self.maskTextures, index)
            self.maskTexture = self.maskTextures[#self.maskTextures]
            return true
        end
    end
    return false
end
function FrameMethods:SetTexture(texture, wrapH, wrapV)
    self.texture = texture
    self.wrapH = wrapH or self.wrapH
    self.wrapV = wrapV or self.wrapV
    if texture ~= nil then
        self.atlas = nil
    end
end
function FrameMethods:SetAtlas(atlas)
    self.atlas = atlas
    if atlas ~= nil then
        self.texture = nil
    end
end
function FrameMethods:SetDesaturated(value)
    self.desaturated = value and true or false
    return self
end
function FrameMethods:SetNormalTexture(texture) self.NormalTexture = texture end
function FrameMethods:GetNormalTexture() return self.NormalTexture end
function FrameMethods:SetTexCoord(...) self.texCoord = { ... } end
function FrameMethods:GetTexCoord()
    local coords = self.texCoord
    if type(coords) == "table" and #coords >= 4 then
        return coords[1], coords[2], coords[3], coords[4]
    end
    return 0, 1, 0, 1
end
function FrameMethods:SetVertexColor(r, g, b, a) self.vertexColor = { r, g, b, a } end
function FrameMethods:SetGradient(orientation, minColor, maxColor)
    self.gradient = { orientation = orientation, min = minColor, max = maxColor }
end
function FrameMethods:SetRotation(rotation)
    self.rotation = tonumber(rotation) or 0
    return self
end
function FrameMethods:SetTextureSliceMargins(left, top, right, bottom)
    self.sliceMargins = { left, top, right, bottom }
end
function FrameMethods:SetTextureSliceMode(mode) self.sliceMode = mode end
function FrameMethods:GetFontString() return self.Text end

-- Minimal GameTooltip / generic line support used by tooltip modules.
function FrameMethods:AddLine(text, r, g, b, wrap)
    self.lines = self.lines or {}
    self.lines[#self.lines + 1] = tostring(text or "")
    self._lineWidgets = self._lineWidgets or {}
    local line = NewWidget("FontString", nil, self)
    line:SetText(tostring(text or ""))
    self._lineWidgets[#self._lineWidgets] = line
    if self.name then
        _G[self.name .. "TextLeft" .. tostring(#self.lines)] = line
    end
    return line
end
function FrameMethods:NumLines()
    return self.lines and #self.lines or 0
end
function FrameMethods:ClearLines()
    if self.lines and self.name then
        for index = 1, #self.lines do
            _G[self.name .. "TextLeft" .. tostring(index)] = nil
        end
    end
    self.lines = {}
    self._lineWidgets = {}
    if self._type == "GameTooltip" then
        self._nativeCalls = {}
        self._lastNativeMethod = nil
        self._lastNativeArgs = nil
        self._lastNativeCount = nil
    end
end
function FrameMethods:SetUnit(name, unit)
    self._unitName = name
    self._unit = unit
end
function FrameMethods:GetUnit()
    return self._unitName, self._unit
end
function FrameMethods:SetItem(name, link)
    self._itemName = name
    self._itemLink = link
end
function FrameMethods:GetItem()
    return self._itemName, self._itemLink
end
function FrameMethods:SetSpell(name, spellID)
    self._spellName = name
    self._spellID = spellID
end
function FrameMethods:GetSpell()
    return self._spellName, self._spellID
end
function FrameMethods:SetBagItem(bag, slot)
    self:AddLine("bag:" .. tostring(bag) .. ":" .. tostring(slot))
end
function FrameMethods:SetInventoryItem(unit, slot)
    self:AddLine("inventory:" .. tostring(unit) .. ":" .. tostring(slot))
end

local function RecordNativeTooltipCall(self, method, ...)
    local args = { ... }
    local count = select("#", ...)
    self._nativeCalls = self._nativeCalls or {}
    self._nativeCalls[#self._nativeCalls + 1] = {
        method = method,
        args = args,
        count = count,
    }
    self._lastNativeMethod = method
    self._lastNativeArgs = args
    self._lastNativeCount = count
    return args
end

local function StartNativeTooltipCall(self, method, ...)
    self:ClearLines()
    return RecordNativeTooltipCall(self, method, ...)
end

function FrameMethods:SetItemByID(itemID)
    StartNativeTooltipCall(self, "SetItemByID", itemID)
    local id = tonumber(itemID) or 0
    self._itemName = "Item #" .. tostring(id)
    self._itemLink = string.format("|cffffffff|Hitem:%d|h[Item #%d]|h|r", id, id)
    self:AddLine(self._itemLink)
    self:Show()
    return true
end
function FrameMethods:SetHyperlink(link)
    StartNativeTooltipCall(self, "SetHyperlink", link)
    self._itemLink = link
    local itemID = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
    local spellID = type(link) == "string" and tonumber(link:match("spell:(%d+)")) or nil
    if itemID then
        self._itemName = "Item #" .. tostring(itemID)
    elseif spellID then
        self._spellID = spellID
        self._spellName = "Spell #" .. tostring(spellID)
    end
    self:AddLine(tostring(link or ""))
    self:Show()
    return true
end
function FrameMethods:SetToyByItemID(itemID)
    StartNativeTooltipCall(self, "SetToyByItemID", itemID)
    self._itemName = "Toy #" .. tostring(tonumber(itemID) or 0)
    self:AddLine("Toy item #" .. tostring(tonumber(itemID) or 0))
    self:Show()
    return true
end
function FrameMethods:SetMountBySpellID(spellID)
    StartNativeTooltipCall(self, "SetMountBySpellID", spellID)
    self:AddLine("Mount spell #" .. tostring(tonumber(spellID) or 0))
    self:Show()
    return true
end
function FrameMethods:SetSpellByID(spellID)
    StartNativeTooltipCall(self, "SetSpellByID", spellID)
    local id = tonumber(spellID) or 0
    self._spellID = id
    self._spellName = "Spell #" .. tostring(id)
    self:AddLine("Spell #" .. tostring(id))
    self:Show()
    return true
end
function FrameMethods:SetCompanionPet(petID)
    StartNativeTooltipCall(self, "SetCompanionPet", petID)
    self:AddLine("Companion pet " .. tostring(petID))
    self:Show()
    return true
end
function FrameMethods:SetRecipeResultItem(recipeID, ...)
    StartNativeTooltipCall(self, "SetRecipeResultItem", recipeID, ...)
    self:AddLine("Recipe result #" .. tostring(tonumber(recipeID) or 0))
    self:Show()
    return true
end

function FrameMethods:SetChecked(checked)
    self.checked = checked and true or false
end
function FrameMethods:GetChecked() return self.checked and true or false end
function FrameMethods:SetEnabled(enabled)
    self.enabled = enabled and true or false
end
function FrameMethods:GetEnabled() return self.enabled and true or false end
function FrameMethods:Enable() self.enabled = true end
function FrameMethods:Disable() self.enabled = false end
function FrameMethods:IsEnabled() return self.enabled and true or false end
function FrameMethods:Lock() self.locked = true end
function FrameMethods:Unlock() self.locked = false end

function FrameMethods:SetValue(value)
    self.value = tonumber(value) or 0
end
function FrameMethods:GetValue() return self.value or 0 end
function FrameMethods:SetMinMaxValues(minValue, maxValue)
    self.minValue = tonumber(minValue) or 0
    self.maxValue = tonumber(maxValue) or 1
end
function FrameMethods:GetMinMaxValues() return self.minValue or 0, self.maxValue or 1 end
function FrameMethods:SetValueStep(step) self.valueStep = tonumber(step) or 1 end
function FrameMethods:GetValueStep() return self.valueStep or 1 end
function FrameMethods:SetObeyStepOnDrag(obey) self.obeyStep = obey and true or false end
function FrameMethods:SetStepsPerPage(page) self.stepsPerPage = page end
function FrameMethods:SetOrientation(orientation) self.orientation = orientation end
function FrameMethods:SetScrollChild(child) self.scrollChild = child end
function FrameMethods:GetScrollChild() return self.scrollChild end
function FrameMethods:SetVerticalScroll(value) self.verticalScroll = tonumber(value) or 0 end
function FrameMethods:GetVerticalScroll() return self.verticalScroll or 0 end
function FrameMethods:SetHorizontalScroll(value) self.horizontalScroll = tonumber(value) or 0 end
function FrameMethods:GetHorizontalScroll() return self.horizontalScroll or 0 end
function FrameMethods:GetVerticalScrollRange()
    local child = self.scrollChild
    if child and (child.height or 0) > (self.height or 0) then
        return (child.height or 0) - (self.height or 0)
    end
    return 0
end
function FrameMethods:GetHorizontalScrollRange() return 0 end
function FrameMethods:SetHideIfUnscrollable(value) self.hideIfUnscrollable = value and true or false end

function FrameMethods:SetAttribute(key, value)
    self.attributes[key] = value
end
function FrameMethods:GetAttribute(key)
    return self.attributes[key]
end
function FrameMethods:SetID(id) self.id = id end
function FrameMethods:GetID() return self.id end

function FrameMethods:CreateTexture(name, layer, template, sublevel)
    return NewWidget("Texture", name, self, template, layer, sublevel)
end
function FrameMethods:CreateFontString(name, layer, template)
    return NewWidget("FontString", name, self, template, layer)
end
function FrameMethods:CreateMaskTexture(name, layer, template)
    return NewWidget("MaskTexture", name, self, template, layer)
end
function FrameMethods:CreateLine(name, layer, template, sublevel)
    return NewWidget("Line", name, self, template, layer, sublevel)
end
function FrameMethods:CreateAnimationGroup(name)
    return NewWidget("AnimationGroup", name, self, nil)
end
function FrameMethods:CreateAnimation(name)
    return NewWidget("Animation", name, self, nil)
end

function FrameMethods:Click(button)
    local handler = self.scripts.OnClick
    if handler then
        handler(self, button or "LeftButton")
    end
end
function FrameMethods:Refresh() end
function FrameMethods:Update() end

-- Frame creation --------------------------------------------------------------
NewWidget = function(frameType, name, parent, template, layer, sublevel)
    local frame = {
        _type = frameType or "Frame",
        name = name,
        parent = parent,
        template = template,
        layer = layer,
        sublevel = sublevel,
        shown = true,
        enabled = true,
        checked = false,
        scripts = {},
        hooks = {},
        registeredEvents = {},
        registeredEventList = {},
        points = {},
        children = {},
        regions = {},
        attributes = {},
        text = "",
        alpha = 1,
        scale = 1,
        width = 0,
        height = 0,
        value = 160,
        minValue = 0,
        maxValue = 1,
        valueStep = 1,
    }
    setmetatable(frame, { __index = FrameMethods })
    if parent then
        parent.children = parent.children or {}
        parent.regions = parent.regions or {}
        if frameType == "Texture" or frameType == "FontString" or frameType == "MaskTexture" or frameType == "Line" then
            parent.regions[#parent.regions + 1] = frame
        else
            parent.children[#parent.children + 1] = frame
        end
        frame._parentAdded = true
    end
    if name then
        _G[name] = frame
        _G.__framesByName[name] = frame
    end
    if frameType == "DressUpModel" then
        frame.dressUpCalls = { tryOn = {}, setUnit = {}, flags = {} }
        function frame:SetUnit(unit, blend, nativeForm)
            self.dressUpCalls.setUnit[#self.dressUpCalls.setUnit + 1] = {
                unit = unit,
                blend = blend,
                nativeForm = nativeForm,
            }
            self.unit = unit
            if _G.__testDressUpSetUnitResult ~= nil then
                return _G.__testDressUpSetUnitResult
            end
            return unit ~= nil
        end
        function frame:SetAutoDress(enabled)
            self.dressUpCalls.flags.autoDress = enabled ~= false
        end
        function frame:SetUseTransmogSkin(enabled)
            self.dressUpCalls.flags.useTransmogSkin = enabled ~= false
        end
        function frame:SetUseTransmogChoices(enabled)
            self.dressUpCalls.flags.useTransmogChoices = enabled ~= false
        end
        function frame:SetObeyHideInTransmogFlag(enabled)
            self.dressUpCalls.flags.obeyHideInTransmogFlag = enabled ~= false
        end
        function frame:SetSheathed(sheathed, hideWeapons)
            self.dressUpCalls.flags.sheathed = sheathed and true or false
            self.dressUpCalls.flags.hideWeapons = hideWeapons and true or false
        end
        function frame:SetKeepModelOnHide(enabled)
            self.dressUpCalls.flags.keepModelOnHide = enabled ~= false
        end
        function frame:SetRotation(radians, animate)
            self.dressUpCalls.flags.rotation = tonumber(radians) or 0
        end
        function frame:TryOn(item, handSlot, spellEnchantID)
            self.dressUpCalls.tryOn[#self.dressUpCalls.tryOn + 1] = {
                item = item,
                hand = handSlot,
                spellEnchantID = spellEnchantID,
            }
            if type(_G.__testDressUpTryOn) == "function" then
                return _G.__testDressUpTryOn(item, handSlot)
            end
            return _G.__testDressUpTryOnResult or 0
        end
        function frame:Dress()
            self.dressUpCalls.dress = (self.dressUpCalls.dress or 0) + 1
        end
        function frame:Undress()
            self.dressUpCalls.undress = (self.dressUpCalls.undress or 0) + 1
        end
        function frame:RefreshUnit()
            self.dressUpCalls.refresh = (self.dressUpCalls.refresh or 0) + 1
        end
        function frame:IsGeoReady()
            return true
        end
    end
    return frame
end
_G.__NewWidget = NewWidget

local function AttachTemplate(frame, template)
    if not template or template == "" then
        return
    end
    if template == "WarbandMateWorldMapPinTemplate" then
        local texture = NewWidget("Texture", nil, frame)
        texture:SetAllPoints()
        frame.texture = texture
        local mixin = _G.WarbandMateWorldMapPinMixin
        if type(mixin) == "table" then
            Mixin(frame, mixin)
        end
        return
    end
    if template:find("Template") and (
        template == "PortraitFrameTemplate"
        or template == "BasicFrameTemplate"
        or template == "BasicFrameTemplateWithInset"
        or template == "DialogBoxFrame"
        or template == "FrameTemplate"
    ) then
        local title = NewWidget("FontString", nil, frame)
        title:SetPoint("TOPLEFT", 16, -14)
        frame.TitleText = title
        local close = NewWidget("Button", nil, frame)
        close:SetSize(32, 32)
        close:SetPoint("TOPRIGHT", 0, 0)
        frame.CloseButton = close
        if template == "PortraitFrameTemplate" then
            local portrait = NewWidget("Texture", nil, frame)
            frame.Portrait = portrait
            function frame:GetPortrait()
                return self.Portrait
            end
            function frame:SetPortraitToAsset(asset)
                if self.Portrait and self.Portrait.SetTexture then
                    self.Portrait:SetTexture(asset)
                end
            end
            function frame:SetPortraitTexCoord(...)
                if self.Portrait and self.Portrait.SetTexCoord then
                    self.Portrait:SetTexCoord(...)
                end
            end
        end
        if frame.name then
            _G[frame.name .. "TitleText"] = title
            _G[frame.name .. "CloseButton"] = close
        end
    end
    if template == "ScrollFrameTemplate" then
        local bar = NewWidget("Frame", nil, frame)
        bar.hideIfUnscrollable = true
        frame.ScrollBar = bar
        if frame.name then
            _G[frame.name .. "ScrollBar"] = bar
        end
    end
    if template == "UIPanelButtonTemplate" or template == "PanelTopTabButtonTemplate"
        or template == "PanelTabButtonTemplate" or template == "UIDropDownMenuTemplate"
        or template == "UIPanelButtonTemplate2" then
        local text = NewWidget("FontString", nil, frame)
        text:SetPoint("CENTER", 0, 0)
        frame.Text = text
        if frame.name then
            _G[frame.name .. "Text"] = text
        end
    end
end

function CreateFrame(frameType, name, parent, template)
    local frame = NewWidget(frameType or "Frame", name, parent, template)
    AttachTemplate(frame, template)
    _G.__frames[#_G.__frames + 1] = frame
    if name then
        _G.__addons[name] = true
    end
    return frame
end
_G.CreateFrame = CreateFrame

-- Bootstrapping frames --------------------------------------------------------
_G.UISpecialFrames = _G.UISpecialFrames or {}
_G.UISpecialFrames = rawget(_G, "UISpecialFrames")
_G.UIParent = CreateFrame("Frame", "UIParent", nil)
_G.UIParent:SetSize(1920, 1080)
_G.UIParent:SetPoint("CENTER", 0, 0)
_G.WorldFrame = CreateFrame("Frame", "WorldFrame", nil)
_G.GameTooltip = CreateFrame("GameTooltip", "GameTooltip", _G.UIParent, "GameTooltipTemplate")
_G.GameTooltip:SetSize(300, 100)
_G.Minimap = CreateFrame("Frame", "Minimap", _G.UIParent)
_G.Minimap:SetSize(140, 140)
_G.Minimap:SetPoint("TOPRIGHT", -20, -20)
function _G.Minimap:GetCenter() return 70, 70 end
function _G.Minimap:GetEffectiveScale() return 1 end
_G.PlayerFrame = CreateFrame("Frame", "PlayerFrame", _G.UIParent)
_G.TargetFrame = CreateFrame("Frame", "TargetFrame", _G.UIParent)
_G.FocusFrame = CreateFrame("Frame", "FocusFrame", _G.UIParent)
_G.PetFrame = CreateFrame("Frame", "PetFrame", _G.UIParent)
_G.WorldMapFrame = CreateFrame("Frame", "WorldMapFrame", _G.UIParent)
_G.WorldMapFrame.canvasClickHandlers = {}
function _G.WorldMapFrame:AddCanvasClickHandler(handler, priority)
    self.canvasClickHandlers[#self.canvasClickHandlers + 1] = handler
    return true
end
function _G.WorldMapFrame:GetMapID()
    return self.mapID or 1519
end
function _G.WorldMapFrame:GetNormalizedCursorPosition()
    return self.cursorX or 0.25, self.cursorY or 0.75
end
_G.WorldMapFrame.dataProviders = {}
_G.WorldMapFrame.explorationPins = {}

local function MakeMapCanvas(worldMap)
    local canvas = CreateFrame("Frame", nil, worldMap)
    canvas:SetSize(800, 400)
    canvas.pinsByTemplate = {}
    canvas.pinOrder = {}
    function canvas:GetMapID()
        return worldMap:GetMapID()
    end
    function canvas:GetWidth()
        return 800
    end
    function canvas:GetHeight()
        return 400
    end
    function canvas:AcquirePin(template, ...)
        local pin = CreateFrame("Button", nil, self, template)
        if type(pin.OnLoad) == "function" then
            pcall(pin.OnLoad, pin)
        end
        if type(pin.OnAcquired) == "function" then
            pin:OnAcquired(...)
        end
        -- Wire the mixin event methods to frame script handlers so tests can
        -- use both direct method calls and FireScript.
        pin.scripts = pin.scripts or {}
        pin.scripts.OnEnter = pin.scripts.OnEnter or function(frame)
            if type(frame.OnMouseEnter) == "function" then
                frame:OnMouseEnter()
            end
        end
        pin.scripts.OnLeave = pin.scripts.OnLeave or function(frame)
            if type(frame.OnMouseLeave) == "function" then
                frame:OnMouseLeave()
            end
        end
        pin.scripts.OnMouseDown = pin.scripts.OnMouseDown or function(frame, button)
            if type(frame.OnMouseDown) == "function" then
                frame:OnMouseDown(button)
            end
        end
        pin.scripts.OnMouseUp = pin.scripts.OnMouseUp or function(frame, button)
            if type(frame.OnMouseUp) == "function" then
                frame:OnMouseUp(button)
            end
        end
        self.pinsByTemplate[template] = self.pinsByTemplate[template] or {}
        table.insert(self.pinsByTemplate[template], pin)
        self.pinOrder[#self.pinOrder + 1] = pin
        return pin
    end
    function canvas:EnumeratePinsByTemplate(template)
        local list = self.pinsByTemplate[template] or {}
        local index = 0
        return function()
            index = index + 1
            return list[index]
        end
    end
    function canvas:RemovePin(pin)
        for template, list in pairs(self.pinsByTemplate) do
            for index = #list, 1, -1 do
                if list[index] == pin then
                    if type(pin.OnReleased) == "function" then
                        pcall(pin.OnReleased, pin)
                    end
                    pin:Hide()
                    table.remove(list, index)
                end
            end
        end
        for index = #self.pinOrder, 1, -1 do
            if self.pinOrder[index] == pin then
                table.remove(self.pinOrder, index)
            end
        end
    end
    function canvas:RemoveAllPinsByTemplate(template)
        local list = self.pinsByTemplate[template] or {}
        local removed = {}
        for index = #list, 1, -1 do
            local pin = list[index]
            if pin then
                removed[pin] = true
                if type(pin.OnReleased) == "function" then
                    pcall(pin.OnReleased, pin)
                end
                pin:Hide()
            end
        end
        self.pinsByTemplate[template] = {}
        for index = #self.pinOrder, 1, -1 do
            if removed[self.pinOrder[index]] then
                table.remove(self.pinOrder, index)
            end
        end
    end
    return canvas
end

function _G.WorldMapFrame:GetCanvas()
    if not self._defaultCanvas then
        self._defaultCanvas = MakeMapCanvas(self)
    end
    return self._defaultCanvas
end
function _G.WorldMapFrame:AddDataProvider(provider)
    if type(provider) ~= "table" then
        return false
    end
    self.dataProviders[#self.dataProviders + 1] = provider
    provider._wmCanvas = self:GetCanvas()
    if type(provider.OnAdded) == "function" then
        provider:OnAdded()
    elseif type(provider.RefreshAllData) == "function" then
        provider:RefreshAllData(false)
    end
    return true
end
function _G.WorldMapFrame:RemoveDataProvider(provider)
    for index = #self.dataProviders, 1, -1 do
        if self.dataProviders[index] == provider then
            table.remove(self.dataProviders, index)
        end
    end
end
function _G.WorldMapFrame:EnumeratePinsByTemplate(template)
    if template == "MapExplorationPinTemplate" then
        local list = self.explorationPins or {}
        local index = 0
        return function()
            index = index + 1
            return list[index]
        end
    end
    local canvas = self:GetCanvas()
    if canvas and type(canvas.EnumeratePinsByTemplate) == "function" then
        return canvas:EnumeratePinsByTemplate(template)
    end
    return function() return nil end
end
local function BuildActionBarButtonFixture(name, slot)
    local button = CreateFrame("Button", name, _G.UIParent)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(134400)
    button.icon = icon
    local border = button:CreateTexture(nil, "ARTWORK")
    border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    button.NormalTexture = border
    local hotkey = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hotkey:SetText("Shift-Mouse Button 3")
    hotkey:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    button.HotKey = hotkey
    local label = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetText("")
    label:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    button.Name = label
    button.action = slot or tonumber(tostring(name):match("(%d+)$")) or 0
    return button
end
_G.BuildActionBarButtonFixture = BuildActionBarButtonFixture

for index = 1, 12 do
    BuildActionBarButtonFixture("ActionButton" .. index, index)
end
do
    local barPrefixes = {
        "MultiBarBottomLeftButton",
        "MultiBarBottomRightButton",
        "MultiBarRightButton",
        "MultiBarLeftButton",
        "MultiBar5Button",
        "MultiBar6Button",
        "MultiBar7Button",
        "MultiBar8Button",
    }
    local slot = 13
    for _, prefix in ipairs(barPrefixes) do
        for index = 1, 12 do
            BuildActionBarButtonFixture(prefix .. index, slot)
            slot = slot + 1
        end
    end
    for index = 1, 10 do
        BuildActionBarButtonFixture("PetActionButton" .. index, 200 + index)
        BuildActionBarButtonFixture("StanceButton" .. index, 220 + index)
    end
    BuildActionBarButtonFixture("ExtraActionButton1", 240)
end

_G.MainMenuBarArtFrame = CreateFrame("Frame", "MainMenuBarArtFrame", _G.UIParent)
_G.MainMenuBarArtFrameBackground = CreateFrame("Texture", "MainMenuBarArtFrameBackground", _G.UIParent)
_G.MainMenuBarBackground = CreateFrame("Texture", "MainMenuBarBackground", _G.UIParent)
_G.MainMenuBarLeftEndCap = CreateFrame("Texture", "MainMenuBarLeftEndCap", _G.UIParent)
_G.MainMenuBarRightEndCap = CreateFrame("Texture", "MainMenuBarRightEndCap", _G.UIParent)
_G.MainMenuBarPageNumber = CreateFrame("FontString", "MainMenuBarPageNumber", _G.UIParent)
_G.MainMenuBarArtFrame.Background = CreateFrame("Texture", nil, _G.MainMenuBarArtFrame)
_G.MainMenuBarArtFrame.LeftEndCap = CreateFrame("Texture", nil, _G.MainMenuBarArtFrame)
_G.MainMenuBarArtFrame.RightEndCap = CreateFrame("Texture", nil, _G.MainMenuBarArtFrame)
_G.MainMenuBarArtFrame.PageNumber = CreateFrame("FontString", nil, _G.MainMenuBarArtFrame)
_G.ActionBarUpButton = CreateFrame("Button", "ActionBarUpButton", _G.UIParent)
_G.ActionBarDownButton = CreateFrame("Button", "ActionBarDownButton", _G.UIParent)

-- Events ----------------------------------------------------------------------
function FireEvent(event, ...)
    local invoked = 0
    local snapshot = {}
    for index = 1, #_G.__frames do
        snapshot[index] = _G.__frames[index]
    end
    for index = 1, #snapshot do
        local frame = snapshot[index]
        if frame and frame.registeredEvents and frame.registeredEvents[event] then
            local handler = frame.scripts and frame.scripts.OnEvent
            if type(handler) == "function" then
                invoked = invoked + 1
                handler(frame, event, ...)
            end
            local hooks = frame.hooks and frame.hooks.OnEvent
            if hooks then
                for hookIndex = 1, #hooks do
                    invoked = invoked + 1
                    hooks[hookIndex](frame, event, ...)
                end
            end
        end
    end
    return invoked
end
_G.FireEvent = FireEvent

function FireScript(frame, script, ...)
    if not frame then
        return
    end
    local handler = frame.scripts and frame.scripts[script]
    if type(handler) == "function" then
        handler(frame, ...)
    end
    local hooks = frame.hooks and frame.hooks[script]
    if hooks then
        for index = 1, #hooks do
            hooks[index](frame, ...)
        end
    end
end
_G.FireScript = FireScript

-- Timers ----------------------------------------------------------------------
local function MakeTimerHandle(entry)
    entry.cancelled = false
    function entry:Cancel()
        self.cancelled = true
    end
    function entry:IsCancelled()
        return self.cancelled and true or false
    end
    return entry
end

C_Timer = {
    After = function(delay, callback)
        local handle = MakeTimerHandle({ delay = delay, callback = callback })
        _G.__timers[#_G.__timers + 1] = handle
        return handle
    end,
    NewTimer = function(delay, callback)
        return C_Timer.After(delay, callback)
    end,
    NewTicker = function(interval, callback, iterations)
        local ticker = MakeTimerHandle({
            interval = interval,
            callback = callback,
            iterations = iterations,
        })
        _G.__tickers[#_G.__tickers + 1] = ticker
        return ticker
    end,
}
_G.C_Timer = C_Timer

function FlushTimers()
    local batch = _G.__timers
    _G.__timers = {}
    local count = 0
    for index = 1, #batch do
        local entry = batch[index]
        if entry and not entry.cancelled and type(entry.callback) == "function" then
            count = count + 1
            entry.callback()
        end
    end
    return count
end
_G.FlushTimers = FlushTimers

-- Chat and popups -------------------------------------------------------------
local chatFrame = {
    messages = _G.__chatMessages,
    AddMessage = function(self, text, ...)
        local line = tostring(text or "")
        _G.__chatMessages[#_G.__chatMessages + 1] = line
    end,
    GetText = function(self)
        return table.concat(self.messages, "\n")
    end,
}
_G.DEFAULT_CHAT_FRAME = chatFrame
_G.ChatFrame1 = chatFrame
if not _G.ChatFrame1EditBox then
    _G.ChatFrame1EditBox = CreateFrame("EditBox", "ChatFrame1EditBox", _G.UIParent)
end

-- Chat message filter registry ------------------------------------------------
_G.__chatFilters = _G.__chatFilters or {}
function ChatFrame_AddMessageEventFilter(event, filterFunc)
    if type(event) ~= "string" or type(filterFunc) ~= "function" then
        return false
    end
    local list = _G.__chatFilters[event]
    if not list then
        list = {}
        _G.__chatFilters[event] = list
    end
    for index = 1, #list do
        if list[index] == filterFunc then
            return false
        end
    end
    list[#list + 1] = filterFunc
    return true
end
function ChatFrame_RemoveMessageEventFilter(event, filterFunc)
    local list = _G.__chatFilters[event]
    if not list then
        return false
    end
    for index = #list, 1, -1 do
        if list[index] == filterFunc then
            table.remove(list, index)
            return true
        end
    end
    return false
end
function __RunChatFilter(event, frame, ...)
    local list = _G.__chatFilters[event]
    local count = select("#", ...)
    local args = { ... }
    if not list or #list == 0 then
        return unpack(args, 1, count)
    end
    for _, filterFunc in ipairs(list) do
        local results = { filterFunc(frame or _G.ChatFrame1, event, unpack(args, 1, count)) }
        if results[1] == false and #results >= 2 then
            local newArgs = {}
            for index = 2, #results do
                newArgs[#newArgs + 1] = results[index]
            end
            args = newArgs
            count = #args
        end
    end
    return unpack(args, 1, count)
end
_G.ChatFrame_AddMessageEventFilter = ChatFrame_AddMessageEventFilter
_G.ChatFrame_RemoveMessageEventFilter = ChatFrame_RemoveMessageEventFilter
_G.__RunChatFilter = __RunChatFilter

function ChatEdit_DeactivateChat(editBox) end
function ChatEdit_ActivateChat(editBox) end
function ChatEdit_GetChannelTarget(editBox)
    return editBox and editBox.GetAttribute and editBox:GetAttribute("channelTarget") or 1
end
function SetItemRef(link, text, button, frame) end
function IsShiftKeyDown() return false end
function IsControlKeyDown() return false end
function IsAltKeyDown() return false end
_G.SlashCmdList = rawGetTable("SlashCmdList")
_G.StaticPopupDialogs = rawGetTable("StaticPopupDialogs")
local popupCounter = 0
function StaticPopup_Show(which, text, ...)
    popupCounter = popupCounter + 1
    local frame = CreateFrame("Frame", "StaticPopup" .. popupCounter, _G.UIParent)
    frame.which = which
    frame.text = text
    return frame
end
function StaticPopup_Hide() end
function StaticPopup_Visible() return nil end
_G.StaticPopup_Show = StaticPopup_Show
_G.StaticPopup_Hide = StaticPopup_Hide
_G.StaticPopup_Visible = StaticPopup_Visible

-- WoW Lua string/table helpers ------------------------------------------------
function strsplit(delimiter, text, limit)
    if text == nil then
        return nil
    end
    text = tostring(text)
    if not delimiter or delimiter == "" then
        return text
    end
    local results = {}
    local start = 1
    local count = 0
    while true do
        if limit and limit > 0 and count >= limit - 1 then
            results[#results + 1] = string.sub(text, start)
            break
        end
        local found = string.find(text, delimiter, start, true)
        if not found then
            results[#results + 1] = string.sub(text, start)
            break
        end
        results[#results + 1] = string.sub(text, start, found - 1)
        start = found + #delimiter
        count = count + 1
    end
    return unpack(results)
end
function strjoin(delimiter, ...)
    local parts = {}
    for index = 1, select("#", ...) do
        parts[#parts + 1] = tostring(select(index, ...))
    end
    return table.concat(parts, tostring(delimiter or ""))
end
function strtrim(text, chars)
    text = tostring(text or "")
    if chars and chars ~= "" then
        local pattern = "^[%s" .. chars:gsub("(%W)", "%%%1") .. "]+"
        local trailing = "[" .. chars:gsub("(%W)", "%%%1") .. "%s]+$"
        return (text:gsub(pattern, ""):gsub(trailing, ""))
    end
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end
strmatch = string.match
strfind = string.find
strsub = string.sub
strlower = string.lower
strupper = string.upper
strlen = string.len
strrep = string.rep
strrev = string.reverse
strbyte = string.byte
strchar = string.char
format = string.format
tinsert = table.insert
tremove = table.remove
function wipe(tbl)
    for key in pairs(tbl) do
        tbl[key] = nil
    end
    return tbl
end
function CopyTable(source, shallow)
    if type(source) ~= "table" then
        return source
    end
    local out = {}
    for key, value in pairs(source) do
        if type(value) == "table" and not shallow then
            out[key] = CopyTable(value)
        else
            out[key] = value
        end
    end
    return out
end
table.wipe = wipe

function time(t) return os.time(t) end
function date(fmt, t) return os.date(fmt, t) end
function GetTime()
    _G.__testTime = _G.__testTime + 0.01
    return _G.__testTime
end
function GetServerTime() return os.time() end

-- Locale and addon metadata ---------------------------------------------------
function GetLocale()
    return _G.__TEST_LOCALE or "zhCN"
end
function GetCurrentRegion() return 1 end
function GetCurrentRegionName() return "US" end
function GetBuildInfo()
    return "12.1.7", "71263", "Dec 2 2026", 120107
end
_G.WOW_PROJECT_ID = 1
_G.WOW_PROJECT_MAINLINE = 1
_G.LE_EXPANSION_LEVEL_CURRENT = 11
_G.MAX_PLAYER_LEVEL = 90
function GetExpansionLevel() return _G.LE_EXPANSION_LEVEL_CURRENT end
function GetMaximumExpansionLevel() return _G.LE_EXPANSION_LEVEL_CURRENT end
function GetExpansionDisplayInfo(expansionLevel)
    local level = tonumber(expansionLevel)
    if not level or level < 0 or level > 12 then
        return nil
    end
    return {
        logo = 900000 + level,
        banner = "expansion-banner-" .. tostring(level),
        highResBackgroundID = 910000 + level,
        lowResBackgroundID = 920000 + level,
        features = {},
    }
end
function GetMaxPlayerLevel() return _G.MAX_PLAYER_LEVEL end
function GetMaxLevelForPlayerExpansion() return _G.MAX_PLAYER_LEVEL end
function GetMaxLevelForLatestExpansion() return _G.MAX_PLAYER_LEVEL end
function GetMaxLevelForExpansionLevel() return _G.MAX_PLAYER_LEVEL end
function GetGameFamily() return "mainline" end
function GetRealmName() return "TestRealm" end
function GetNormalizedRealmName() return "TestRealm" end

-- Macro fixtures ---------------------------------------------------------------
_G.__macroSlots = _G.__macroSlots or {}
function GetNumMacros()
    local general, perChar = 0, 0
    for slot, macro in pairs(_G.__macroSlots) do
        if type(macro) == "table" and type(macro.name) == "string" and macro.name ~= "" then
            if slot >= 1 and slot <= 120 then
                general = general + 1
            elseif slot >= 121 then
                perChar = perChar + 1
            end
        end
    end
    return general, perChar
end
function GetMacroInfo(slot)
    local macro = _G.__macroSlots[tonumber(slot) or 0]
    if type(macro) ~= "table" then
        return nil
    end
    return macro.name or "", macro.icon or 134400, macro.body or ""
end
function GetMacroIndexByName(name)
    if type(name) ~= "string" or name == "" then
        return 0
    end
    for slot = 1, 150 do
        local macro = _G.__macroSlots[slot]
        if type(macro) == "table" and macro.name == name then
            return slot
        end
    end
    return 0
end
function CreateMacro(name, icon, body, perCharacter)
    local firstSlot, lastSlot = 1, 120
    if perCharacter then
        firstSlot, lastSlot = 121, 150
    end
    for slot = firstSlot, lastSlot do
        if _G.__macroSlots[slot] == nil then
            _G.__macroSlots[slot] = { name = name, icon = icon, body = body }
            return slot
        end
    end
    return nil
end
function EditMacro(slot, name, icon, body)
    slot = tonumber(slot) or 0
    local macro = _G.__macroSlots[slot]
    if type(macro) ~= "table" then
        return false
    end
    macro.name = name
    macro.icon = icon
    macro.body = body
    return true
end
function DeleteMacro(slot)
    slot = tonumber(slot) or 0
    if _G.__macroSlots[slot] == nil then
        return false
    end
    _G.__macroSlots[slot] = nil
    return true
end

function _G.__GetTOCMeta(addonName, field)
    local meta = _G.__tocMeta[addonName]
    if not meta then
        return nil
    end
    return meta[field] or meta[field:lower()]
end

local function GetAddOnMetadata(addonName, field)
    if addonName == nil or field == nil then
        return nil
    end
    return _G.__GetTOCMeta(addonName, field)
end
_G.GetAddOnMetadata = GetAddOnMetadata

C_AddOns = PermissiveNamespace({
    GetAddOnMetadata = GetAddOnMetadata,
    IsAddOnLoaded = function(name) return _G.__tocMeta[name] ~= nil end,
    GetNumAddOns = function() return 0 end,
    GetAddOnInfo = function() return nil end,
    DoesAddOnHaveLoadError = function() return false end,
    IsAddOnDefaultEnabled = function() return true end,
})
_G.C_AddOns = C_AddOns
function IsAddOnLoaded(name) return _G.__tocMeta[name] ~= nil end

-- Unit / character data -------------------------------------------------------
local function zhOr(en, zh) return GetLocale() == "zhCN" and zh or en end
function UnitFullName(unit)
    if unit == "player" or unit == nil then
        return "Testchar", "TestRealm"
    end
    return nil, nil
end
function UnitName(unit)
    if unit == "player" or unit == nil then
        return "Testchar", "TestRealm"
    end
    return nil, nil
end
function GetUnitName(unit, showRealm)
    if unit == "player" or unit == nil then
        return showRealm and "Testchar-TestRealm" or "Testchar"
    end
    return nil
end
function UnitExists(unit) return unit == "player" or unit == nil end
function UnitIsPlayer(unit) return unit == "player" or unit == nil end
function UnitIsFriend() return true end
function UnitIsEnemy() return false end
function UnitIsUnit(a, b) return a == b end
function UnitIsDeadOrGhost() return false end
function UnitIsConnected() return true end
function UnitAffectingCombat() return false end
function InCombatLockdown() return false end
function UnitLevel() return 80 end
function UnitClass(unit)
    if GetLocale() == "zhCN" then
        return "法师", "MAGE", 8
    end
    return "Mage", "MAGE", 8
end
function UnitRace(unit)
    if GetLocale() == "zhCN" then
        return "人类", "Human", 1, 1
    end
    return "Human", "Human", 1, 1
end
function UnitSex() return 2 end
function UnitFactionGroup() return "Alliance", "Alliance" end
function UnitGUID(unit)
    if unit == "player" or unit == nil then
        return "Player-1-00000001"
    end
    return nil
end
function UnitCastingInfo() return nil end
function UnitChannelInfo() return nil end
function UnitAura() return nil end
function UnitBuff() return nil end
function UnitDebuff() return nil end
function UnitHealth() return 100000 end
function UnitHealthMax() return 100000 end
function UnitPower() return 100000 end
function UnitPowerMax() return 100000 end
function UnitStat(unit, stat)
    if type(unit) == "number" and stat == nil then
        stat = unit
    end
    return 1000 + (tonumber(stat) or 0) * 100
end
function UnitArmor() return 5000 end
function UnitAttackPower() return 2000, 100 end
function UnitRangedAttackPower() return 0, 0 end
function UnitSpellHaste() return 10 end
function UnitCreatureType() return zhOr("Humanoid", "人形生物") end
function UnitClassification() return "normal" end
function GetAverageItemLevel() return 625.0, 625.0 end
function GetCritChance() return 15.5 end
function GetSpellCritChance() return 15.5 end
function GetHaste() return 12.0 end
function GetMasteryEffect() return 28.0 end
function GetVersatilityBonus() return 6.0 end
function GetCombatRatingBonus() return 6.0 end
function GetUnitSpeed() return 7 end
_G.CR_VERSATILITY_DAMAGE_DONE = 103
function GetMoney() return 12345678 end
function GetPlayerInfoByGUID() return nil end
function IsInGroup() return false end
function IsInRaid() return false end
_G.LE_PARTY_CATEGORY_HOME = _G.LE_PARTY_CATEGORY_HOME or 1
_G.LE_PARTY_CATEGORY_INSTANCE = _G.LE_PARTY_CATEGORY_INSTANCE or 2
function GetNumGroupMembers() return 0 end
function GetNumPartyMembers() return 0 end
function GetNumRaidMembers() return 0 end
function GetNumSubgroupMembers() return 0 end
function UnitInParty() return false end
function UnitInRaid() return false end
function UnitGroupRolesAssigned() return "NONE" end
function GetSpecialization() return 1 end
function GetActiveSpecGroup() return 1 end
function GetSpecializationInfo()
    return 62, zhOr("Arcane", "奥术"), zhOr("Arcane Mage", "奥术法师"), 134400, "DAMAGER", 1
end
function GetSpecializationInfoByID(specID)
    specID = tonumber(specID)
    if not specID or specID <= 0 then
        return nil
    end
    return specID, zhOr("Specialization", "专精"), "", 134400, "DAMAGER", "MAGE"
end
function GetSpecializationRole() return "DAMAGER" end
function GetProfessions() return nil end
function GetProfessionInfo() return nil end
function GetNumSkillLines() return 0 end
function GetSkillLineInfo() return nil end
function GetGuildInfo() return nil end
function IsInGuild() return false end
function GetNumGuildMembers() return 0 end
function GetGuildRosterInfo() return nil end

-- World / map / container / item / spell -------------------------------------
function GetZoneText() return zhOr("Stormwind City", "暴风城") end
function GetSubZoneText() return zhOr("Trade District", "贸易区") end
function GetRealZoneText() return zhOr("Stormwind City", "暴风城") end
function GetMinimapZoneText() return zhOr("Stormwind City", "暴风城") end
function GetBindLocation() return zhOr("Stormwind City", "暴风城") end
function GetXPExhaustion() return 12345 end
function GetRestState() return 1, zhOr("Rested", "休息中"), 1.5 end
function GetTimePlayed() return 90061 end
function GetCurrentMapAreaID() return 1519 end
function GetMapInfo() return nil end
function GetContainerNumSlots() return 0 end
function GetContainerNumFreeSlots() return 0, 0 end
function GetContainerItemInfo() return nil end
function GetContainerItemLink() return nil end
function GetContainerItemID() return nil end
function GetContainerItemCooldown() return 0, 0, 0 end
function GetContainerItemQuestInfo() return nil end
function GetBagName(index) return zhOr("Backpack", "背包") .. tostring(index or 0) end
function GetNumLootItems() return 0 end
function GetLootSlotInfo() return nil end
function GetLootSlotLink() return nil end
function LootSlot() end
function CloseLoot() end
function IsFishingLoot() return false end
function GetCursorInfo() return nil end
function GetCursorPosition() return 0, 0 end
function GetMouseFocus() return _G.UIParent end
function GetScreenWidth() return 1920 end
function GetScreenHeight() return 1080 end

function GetMoneyString(copper)
    copper = math.floor(tonumber(copper) or 0)
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local rest = copper % 100
    return string.format("%d|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t %d|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t %d|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t", gold, silver, rest)
end

C_Container = PermissiveNamespace({
    GetContainerNumSlots = function() return 0 end,
    GetContainerNumFreeSlots = function() return 0, 0 end,
    GetContainerItemInfo = function() return nil end,
    GetContainerItemLink = function() return nil end,
    GetContainerItemID = function() return nil end,
    GetContainerItemCooldown = function() return 0, 0, 0 end,
    GetContainerItemQuestInfo = function() return nil end,
    GetBagName = function(index) return zhOr("Backpack", "背包") .. tostring(index or 0) end,
    GetNumLootItems = function() return 0 end,
    GetLootSlotInfo = function() return nil end,
    GetLootSlotLink = function() return nil end,
    PickupContainerItem = noop,
    UseContainerItem = noop,
    GetContainerItemSpellName = function() return nil end,
})
_G.C_Container = C_Container

local function ParseItemID(item)
    if type(item) == "number" then
        return item
    end
    if type(item) == "string" then
        return tonumber(item:match("item:(%d+)")) or tonumber(item) or 12345
    end
    return 12345
end

C_Texture = PermissiveNamespace({
    GetAtlasInfo = function(path)
        if type(path) == "string" and path:match("^raceicon%d*%-maghar%-") then
            return nil
        end
        if type(path) == "string" and path:match("^expansion%-banner%-") then
            local level = tonumber(path:match("(%d+)$")) or 0
            return {
                width = 64,
                height = 32,
                atlas = path,
                file = 930000 + level,
                leftTexCoord = 0,
                rightTexCoord = 1,
                topTexCoord = 0,
                bottomTexCoord = 1,
            }
        end
        return { width = 32, height = 32, atlas = path }
    end,
})
_G.C_Texture = C_Texture
ItemLocation = ItemLocation or {
    CreateFromBagAndSlot = function(self, bag, slot)
        return { bagID = bag, slot = slot }
    end,
    CreateFromEquipmentSlot = function(self, slot)
        return { equipmentSlot = slot }
    end,
}
_G.ItemLocation = ItemLocation

C_Item = PermissiveNamespace({
    DoesItemExist = function() return true end,
    GetItemInfo = function(item)
        local id = ParseItemID(item)
        return "Test Item",
            string.format("|cffffffff|Hitem:%d::::::::80:::::::|h[Test Item]|h|r", id),
            4, 80, 0, "Armor", "Cloth", 1, "", 134400, 100, 4, 0, 1, 0, nil, false, ""
    end,
    GetItemInfoInstant = function(item)
        local id = ParseItemID(item)
        return id, "Armor", "Cloth", "", 134400, 4, 0
    end,
    GetItemCount = function(itemID, includeBank, includeReagentBank)
        local fixtures = _G.__delveFixtures
        local counts = fixtures and fixtures.itemCounts
        if type(counts) == "table" and counts[tonumber(itemID)] ~= nil then
            return counts[tonumber(itemID)]
        end
        return 0
    end,
    GetItemQualityColor = function(quality)
        return 1, 1, 1, "ffffffff"
    end,
    GetItemIconByID = function() return 134400 end,
    GetItemNameByID = function(itemID, ...)
        local fixtures = _G.__delveFixtures
        local names = fixtures and fixtures.itemNames
        if type(names) == "table" and type(names[tonumber(itemID)]) == "string" then
            return names[tonumber(itemID)]
        end
        return "Test Item"
    end,
    GetItemIDForItemInfo = function(item) return ParseItemID(item) end,
    GetItemLink = function(item)
        return string.format("|cffffffff|Hitem:%d::::::::80:::::::|h[Test Item]|h|r", ParseItemID(item))
    end,
    GetItemStats = function() return {} end,
    GetItemSpell = function() return nil end,
    GetItemCooldown = function() return 0, 0, 0 end,
    GetItemCreature = function() return nil end,
    GetItemSetInfo = function() return nil end,
    IsItemDataCached = function() return true end,
    IsItemDataCachedByID = function() return true end,
    RequestLoadItemDataByID = noop,
})
_G.C_Item = C_Item

local function SpellResult(spellID)
    return {
        name = "Test Spell",
        iconID = 134400,
        originalIconID = 134400,
        castTime = 0,
        minRange = 0,
        maxRange = 0,
        spellID = tonumber(spellID) or 1,
        originalSpellID = tonumber(spellID) or 1,
        isChanneled = false,
        isPassive = false,
    }
end
C_Spell = PermissiveNamespace({
    GetSpellInfo = function(spellID) return SpellResult(spellID) end,
    GetSpellName = function() return "Test Spell" end,
    GetSpellTexture = function() return 134400 end,
    GetSpellLink = function(spellID)
        return string.format("|cffffffff|Hspell:%d|h[Test Spell]|h|r", tonumber(spellID) or 1)
    end,
    GetSpellCooldown = function()
        return { startTime = 0, duration = 0, isEnabled = true, modRate = 1 }
    end,
    GetSpellCharges = function()
        return { currentCharges = 2, maxCharges = 2, cooldownStartTime = 0, cooldownDuration = 0, chargeModRate = 1 }
    end,
    IsSpellKnown = function() return false end,
    IsSpellUsable = function() return false end,
    IsSpellInRange = function() return nil end,
    GetOverrideSpell = function(spellID) return tonumber(spellID) end,
    GetSpellDescription = function() return "" end,
    GetSpellSubtext = function() return nil end,
    GetSpellCastTime = function() return 0 end,
})
_G.C_Spell = C_Spell
function GetSpellInfo(spellID)
    local id = tonumber(spellID) or 1
    return "Test Spell", "", 134400, 0, 0, 0, id
end
function GetSpellName(spellID) return "Test Spell", "" end
function GetSpellTexture() return 134400 end
function GetAchievementInfo(achievementID)
    achievementID = tonumber(achievementID)
    local fixtures = _G.__dungeonFixtures
    local entry = achievementID and fixtures and fixtures.achievements
        and fixtures.achievements[achievementID] or nil
    if type(entry) ~= "table" then
        return achievementID, "Achievement " .. tostring(achievementID), 10, false
    end
    return achievementID, entry.name or ("Achievement " .. tostring(achievementID)),
        tonumber(entry.points) or 0, entry.completed == true
end

function GetAchievementNumCriteria() return 0 end
function GetAchievementCriteriaInfo() return nil end

function GetSpellLink(spellID)
    return string.format("|cffffffff|Hspell:%d|h[Test Spell]|h|r", tonumber(spellID) or 1)
end
function GetSpellCooldown() return 0, 0, 1 end
function GetSpellCharges() return 2, 2, 0, 0 end
function IsSpellKnown() return false end

-- Legacy item API shims --------------------------------------------------------
function GetItemInfo(item)
    local id = ParseItemID(item)
    return "Test Item",
        string.format("|cffffffff|Hitem:%d::::::::80:::::::|h[Test Item]|h|r", id),
        4, 80, 0, "Armor", "Cloth", 1, "", 134400, 100, 4, 0, 1, 0, nil, false, ""
end
function GetItemInfoInstant(item)
    return ParseItemID(item), "Armor", "Cloth", "", 134400, 4, 0
end
function GetItemCount() return 0 end
function GetItemQualityColor() return 1, 1, 1, "ffffffff" end
function GetItemIconByID() return 134400 end
function GetItemNameByID() return "Test Item" end
function GetItemSpell() return nil end
function GetItemStats() return {} end
function GetInventoryItemLink() return nil end
function GetInventoryItemID() return 12345 end
function GetInventoryItemQuality() return 4 end
function GetInventoryItemDurability() return 100, 100 end
function GetInventoryItemTexture() return 134400 end
function GetInventorySlotInfo() return nil end

-- Map -------------------------------------------------------------------------
local mapPosition = {
    GetXY = function() return 0.5, 0.5 end,
}
local stubUserWaypoint = nil
local stubSuperTrackedUserWaypoint = nil
C_Map = PermissiveNamespace({
    GetBestMapForUnit = function(unit)
        local fixtures = _G.__delveFixtures
        if fixtures and tonumber(fixtures.currentMapID) then
            return tonumber(fixtures.currentMapID)
        end
        return 1519
    end,
    GetFallbackWorldMapID = function()
        local fixtures = _G.__delveFixtures
        if fixtures and tonumber(fixtures.fallbackWorldMapID) then
            return tonumber(fixtures.fallbackWorldMapID)
        end
        return 946
    end,
    GetMapInfo = function(mapID)
        local delveFixtures = _G.__delveFixtures
        local delveMap = delveFixtures and delveFixtures.maps and delveFixtures.maps[tonumber(mapID)]
        if delveMap then
            return {
                name = delveMap.name,
                mapID = tonumber(mapID),
                mapType = delveMap.mapType or 1,
                parentMapID = delveMap.parentMapID or 0,
                floorID = 0,
            }
        end
        local fixtures = _G.__dungeonFixtures
        local fixtureMap = fixtures and fixtures.maps and fixtures.maps[tonumber(mapID)]
        if fixtureMap then
            return {
                name = fixtureMap.name,
                mapID = fixtureMap.mapID,
                mapType = fixtureMap.mapType,
                parentMapID = fixtureMap.parentMapID or 0,
                floorID = fixtureMap.floorID or 0,
            }
        end
        return { name = zhOr("Stormwind City", "暴风城"), mapID = tonumber(mapID) or 1519, mapType = 1, parentMapID = 0, floorID = 0 }
    end,
    GetMapInfoAtPosition = function() return nil end,
    GetPlayerMapPosition = function() return mapPosition end,
    GetMapDisplayInfo = function() return nil end,
    GetMapChildrenInfo = function(rootMapID, mapType, all)
        local delveFixtures = _G.__delveFixtures
        local delveChildren = delveFixtures and delveFixtures.childrenByMap
            and delveFixtures.childrenByMap[tonumber(rootMapID)]
        if type(delveChildren) == "table" then
            return delveChildren
        end
        if tonumber(rootMapID) == 946 or tonumber(rootMapID) == 947 then
            local list = {}
            local fixtures = _G.__dungeonFixtures
            for _, info in pairs(fixtures and fixtures.maps or {}) do
                if type(info) == "table" then
                    list[#list + 1] = {
                        mapID = info.mapID,
                        name = info.name,
                        mapType = info.mapType,
                        parentMapID = info.parentMapID or 0,
                    }
                end
            end
            table.sort(list, function(a, b) return a.mapID < b.mapID end)
            return list
        end
        return {}
    end,
    GetMapArtLayers = function(mapID)
        local fixtures = _G.__dungeonFixtures
        local layer = fixtures and fixtures.layers and fixtures.layers[tonumber(mapID)]
        if not layer then
            return {}
        end
        return {
            {
                layerWidth = layer.layerWidth,
                layerHeight = layer.layerHeight,
                tileWidth = layer.tileWidth,
                tileHeight = layer.tileHeight,
                minScale = 1,
                maxScale = 1,
                additionalZoomSteps = 0,
            },
        }
    end,
    GetMapArtLayerTextures = function(mapID, layerIndex)
        local fixtures = _G.__dungeonFixtures
        local layer = fixtures and fixtures.layers and fixtures.layers[tonumber(mapID)]
        if not layer then
            return {}
        end
        return layer.textures or {}
    end,
    GetMapGroupID = function(mapID)
        local fixtures = _G.__dungeonFixtures
        local map = fixtures and fixtures.maps and fixtures.maps[tonumber(mapID)]
        return map and map.groupID or nil
    end,
    GetMapGroupMembersInfo = function(groupID)
        return nil
    end,
    GetMapLinks = function() return {} end,
    GetUserWaypoint = function() return stubUserWaypoint end,
    GetUserWaypointInfo = function() return nil end,
    GetCurrentMapID = function() return 1519 end,
    CanSetUserWaypointOnMap = function() return true end,
    SetUserWaypoint = function(point)
        stubUserWaypoint = point
        return true
    end,
    ClearUserWaypoint = function()
        stubUserWaypoint = nil
        return true
    end,
    GetWorldPosFromMapPos = function(mapID, pos)
        local x, y = pos.x or 0, pos.y or 0
        return mapID, { x = (tonumber(mapID) or 0) * 100 + x, y = (tonumber(mapID) or 0) * 100 + y,
            GetXY = function(self) return self.x, self.y end }
    end,
    GetMapPosFromWorldPos = function(continentID, worldPos, overrideMapID)
        local mapID = overrideMapID or continentID or 1519
        local base = (tonumber(mapID) or 0) * 100
        local wx, wy = worldPos.x or 0, worldPos.y or 0
        return mapID, { x = wx - base, y = wy - base,
            GetXY = function(self) return self.x, self.y end }
    end,
})
_G.C_Map = C_Map
function _G.CreateVector2D(x, y)
    return { x = tonumber(x) or 0, y = tonumber(y) or 0,
        GetXY = function(self) return self.x, self.y end }
end
_G.UiMapPoint = {
    CreateFromCoordinates = function(mapID, x, y)
        return { uiMapID = mapID, position = _G.CreateVector2D(x, y) }
    end,
    CreateFromVector2D = function(mapID, position)
        return { uiMapID = mapID, position = position }
    end,
}
_G.C_SuperTrack = PermissiveNamespace({
    SetSuperTrackedUserWaypoint = function(value)
        stubSuperTrackedUserWaypoint = value
        return true
    end,
    IsSuperTrackingUserWaypoint = function()
        return stubSuperTrackedUserWaypoint == true
    end,
    IsSuperTrackingAnything = function()
        return stubSuperTrackedUserWaypoint == true or _G.__superTrackedSystem == true
    end,
    GetHighestPrioritySuperTrackingType = function()
        if _G.__superTrackedSystem then
            return _G.Enum.SuperTrackingType.Quest
        end
        if stubSuperTrackedUserWaypoint then
            return _G.Enum.SuperTrackingType.UserWaypoint
        end
        return nil
    end,
    GetSuperTrackedQuestID = function() return nil end,
    GetSuperTrackedMapPin = function() return nil, nil end,
    GetSuperTrackedVignette = function() return nil end,
    GetSuperTrackedContent = function() return nil, nil end,
    GetSuperTrackedItemName = function() return nil, nil end,
})
_G.__navState = _G.__navState or 0
_G.__navStateAlphas = _G.__navStateAlphas or {}
_G.C_Navigation = PermissiveNamespace({
    GetTargetState = function()
        return _G.__navState or 0
    end,
    GetDistance = function()
        return 120
    end,
    GetFrame = function()
        return _G.__navFrame or nil
    end,
    HasValidScreenPosition = function()
        return true
    end,
    WasClampedToScreen = function()
        return false
    end,
})
_G.SuperTrackedFrame = {
    navFrame = nil,
    shown = true,
    alpha = 1,
    IsShown = function(self)
        return self.shown and true or false
    end,
    GetAlpha = function(self)
        return self.alpha or 1
    end,
    GetFrameLevel = function(self)
        return self.level or 1
    end,
    SetTargetAlphaForState = function(self, state, alpha)
        _G.__navStateAlphas[state] = alpha
        return self
    end,
    GetTargetAlphaBaseValue = function(self)
        return _G.__navStateAlphas[_G.__navState or 0] or 0
    end,
    Show = function(self)
        self.shown = true
        return self
    end,
    Hide = function(self)
        self.shown = false
        return self
    end,
    SetShown = function(self, shown)
        self.shown = shown and true or false
        return self
    end,
    CheckInitializeNavigationFrame = function(self)
        if not self.navFrame then
            self.navFrame = _G.__navFrame or nil
        end
        self:SetShown(self.navFrame ~= nil)
    end,
}

-- CVars -----------------------------------------------------------------------
local defaultCVars = {
    autoLootDefault = "1",
    autoLootRate = "0",
    autoLootClass = "1",
    nameplateShowEnemies = "1",
    nameplateShowFriends = "0",
    nameplateShowAll = "0",
    autoAcceptQuests = "0",
    autoTurnInQuests = "0",
    autoQuestProgress = "1",
    autoQuestWatch = "1",
    autoSelfCast = "1",
    ActionButtonUseKeyDown = "1",
    countdownForCooldowns = "0",
    colorblindMode = "0",
    cameraDistanceMaxZoomFactor = "1.9",
}
local function GetCVar(name)
    if name == nil then
        return nil
    end
    local value = _G.__cvars[name]
    if value ~= nil then
        return tostring(value)
    end
    return defaultCVars[name] or "0"
end
local function SetCVar(name, value)
    if name == nil then
        return false
    end
    _G.__cvars[name] = tostring(value or "0")
    return true
end
local function GetCVarDefault(name)
    return defaultCVars[name] or "0"
end
local function GetCVarBool(name)
    local value = GetCVar(name)
    return value ~= nil and value ~= "0" and value ~= "" and value ~= "false"
end
_G.GetCVar = GetCVar
_G.SetCVar = SetCVar
_G.GetCVarDefault = GetCVarDefault
_G.GetCVarBool = GetCVarBool
C_CVar = PermissiveNamespace({
    GetCVar = GetCVar,
    SetCVar = SetCVar,
    GetCVarDefault = GetCVarDefault,
    GetCVarBool = GetCVarBool,
    GetCVarInfo = function(name)
        return name, GetCVar(name), false, false, false, GetCVarDefault(name)
    end,
})
_G.C_CVar = C_CVar

-- Misc namespaces -------------------------------------------------------------
C_EventUtils = PermissiveNamespace({
    IsEventValid = function(event) return type(event) == "string" and event ~= "" end,
})
_G.C_EventUtils = C_EventUtils

C_TooltipInfo = PermissiveNamespace({
    GetCursorItem = function() return nil end,
    GetBagItem = function() return nil end,
    GetItemByID = function() return nil end,
    GetHyperlink = function() return nil end,
    GetUnit = function() return nil end,
    GetSpellByID = function() return nil end,
    GetSpellBookItem = function() return nil end,
    GetAction = function() return nil end,
    GetInventoryItem = function() return nil end,
})
_G.C_TooltipInfo = C_TooltipInfo

C_QuestLog = PermissiveNamespace({
    GetNumQuestLogEntries = function() return 0, 0 end,
    GetNumQuestLogChoices = function() return 0 end,
    GetQuestsOnMap = function() return {} end,
    GetQuestInfo = function() return nil end,
    IsQuestFlaggedCompleted = function(questID)
        local map = _G.__questCompleted
        local id = tonumber(questID)
        if type(map) == "table" and id and map[id] ~= nil then
            return map[id] == true
        end
        return false
    end,
    IsQuestFlaggedCompletedOnAccount = function(questID)
        local map = _G.__questCompletedAccount
        local id = tonumber(questID)
        if type(map) == "table" and id and map[id] ~= nil then
            return map[id] == true
        end
        return false
    end,
    GetTitleForQuestID = function(questID)
        local map = _G.__questTitles
        local id = tonumber(questID)
        if type(map) == "table" and id and map[id] ~= nil then
            return map[id]
        end
        return "Test Quest"
    end,
    GetQuestIDForQuestLogIndex = function() return 0 end,
    GetZoneStoryInfo = function() return nil end,
    RequestQuestUpdate = noop,
    GetQuestType = function() return nil end,
    IsOnQuest = function() return false end,
    ReadyForTurnIn = function() return false end,
    IsRepeatableQuest = function() return false end,
    IsWorldQuest = function() return false end,
})
_G.C_QuestLog = C_QuestLog
_G.C_QuestInfoSystem = PermissiveNamespace({
    GetQuestClassification = function() return nil end,
})
_G.C_AreaPoiInfo = PermissiveNamespace({
    GetAreaPOIInfo = function(mapID, poiID)
        local fixtures = _G.__delveFixtures
        local info = fixtures and fixtures.pois and fixtures.pois[tonumber(poiID)]
        if info then
            return info
        end
        return nil
    end,
    GetDelvesForMap = function(mapID)
        local fixtures = _G.__delveFixtures
        local list = fixtures and fixtures.delvesByMap and fixtures.delvesByMap[tonumber(mapID)]
        if type(list) == "table" then
            return list
        end
        return {}
    end,
})

C_TradeSkillUI = PermissiveNamespace({
    GetAllRecipeIDs = function() return {} end,
    GetRecipeInfo = function() return nil end,
    GetBaseProfessionInfo = function() return nil end,
    GetProfessionInfo = function() return nil end,
    GetChildProfessionInfo = function() return nil end,
    GetChildProfessionInfos = function() return {} end,
    GetProfessionInfoBySkillLineID = function() return nil end,
    GetConcentrationCurrencyID = function(skillLineID) return nil end,
    GetProfessionInventorySlots = function() return {} end,
    GetNumRecipes = function() return 0 end,
    GetRecipeCooldown = function(spellID)
        local map = _G.__cooldowns
        local id = tonumber(spellID)
        if type(map) == "table" and id and map[id] ~= nil then
            return tonumber(map[id]) or 0
        end
        return 0
    end,
    GetCraftingSlotInfo = function() return nil end,
    GetCraftRecipeInfo = function() return nil end,
    CraftRecipe = noop,
    OpenRecipe = noop,
})
_G.C_TradeSkillUI = C_TradeSkillUI

C_Professions = PermissiveNamespace({
    GetProfessionInfo = function() return nil end,
    GetProfessionInfoBySkillLineID = function() return nil end,
    GetBaseProfessionInfo = function() return nil end,
    GetProfessionName = function() return "" end,
    GetProfessionSkillLineID = function() return 0 end,
    GetProfessionRecipeIDs = function() return {} end,
})
_G.C_Professions = C_Professions

C_ProfSpecs = PermissiveNamespace({
    GetCurrencyInfoForSkillLine = function() return nil end,
    SkillLineHasSpecialization = function() return false end,
    GetSpecTabIDsForSkillLine = function() return {} end,
    GetConfigIDForSkillLine = function() return 0 end,
    GetTabInfo = function() return nil end,
    GetStateForTab = function() return 0 end,
})
_G.C_ProfSpecs = C_ProfSpecs

C_Map = _G.C_Map
C_GossipInfo = PermissiveNamespace({
    GetOptions = function() return {} end,
    GetAvailableQuests = function() return {} end,
    GetActiveQuests = function() return {} end,
    GetNumOptions = function() return 0 end,
    GetNumAvailableQuests = function() return 0 end,
    GetNumActiveQuests = function() return 0 end,
    GetFriendshipReputationRanks = function(factionID)
        local fixtures = _G.__delveFixtures
        local ranks = fixtures and fixtures.companionRanks
        if type(ranks) == "table" then
            return ranks[tonumber(factionID)] or ranks
        end
        return nil
    end,
    GetFriendshipReputation = function(factionID)
        local fixtures = _G.__delveFixtures
        local rep = fixtures and fixtures.companionReputation
        if type(rep) == "table" then
            return rep[tonumber(factionID)] or rep
        end
        return nil
    end,
    SelectGossipOption = noop,
    SelectGossipAvailableQuest = noop,
    SelectGossipActiveQuest = noop,
    Close = noop,
})
_G.C_GossipInfo = C_GossipInfo

C_ChatInfo = PermissiveNamespace({
    GetChannelList = function() return {} end,
    GetChannelName = function() return 0, nil end,
    SendAddonMessage = noop,
    RegisterAddonMessagePrefix = function() return true end,
    IsAddonMessagePrefixRegistered = function() return false end,
    ReplaceIconInChatMessage = function(text) return text end,
})
_G.C_ChatInfo = C_ChatInfo

C_NamePlate = PermissiveNamespace({
    GetNamePlates = function() return {} end,
    GetNamePlateForUnit = function() return nil end,
})
_G.C_NamePlate = C_NamePlate

C_ActionBar = PermissiveNamespace({
    GetActionInfo = function() return nil end,
    GetActionCooldown = function() return 0, 0, 0 end,
    GetActionTexture = function() return 134400 end,
    HasAction = function() return false end,
    GetBonusBarOffset = function() return 0 end,
    GetActionCount = function() return 0 end,
    GetActionLossOfControlCooldown = function() return 0, 0 end,
})
_G.C_ActionBar = C_ActionBar

C_UnitAuras = PermissiveNamespace({
    GetAuraDataByIndex = function() return nil end,
    GetAuraDataBySlot = function() return nil end,
    GetPlayerAuraBySpellID = function() return nil end,
    GetAuraDataByAuraInstanceID = function() return nil end,
    GetBuffDataByIndex = function(unit, index)
        local fixtures = _G.__delveFixtures
        local auras = fixtures and fixtures.auras
        if type(auras) == "table" then
            return auras[tonumber(index)]
        end
        return nil
    end,
})
_G.C_UnitAuras = C_UnitAuras

C_SpellBook = PermissiveNamespace({
    GetSpellBookItemInfo = function() return nil end,
    HasPetSpells = function() return false end,
    GetNumSpellTabs = function() return 0 end,
})
_G.C_SpellBook = C_SpellBook

C_ChatInfo = _G.C_ChatInfo
C_System = PermissiveNamespace({})
_G.C_System = C_System
C_Social = PermissiveNamespace({})
_G.C_Social = C_Social
C_PartyInfo = PermissiveNamespace({
    GetNumGroupMembers = function() return 0 end,
    IsInGroup = function() return false end,
    IsInRaid = function() return false end,
    GetPartyMemberCount = function() return 0, false end,
    IsDelveInProgress = function()
        local fixtures = _G.__delveFixtures
        return fixtures ~= nil and fixtures.inDelve == true
    end,
    IsDelveComplete = function()
        local fixtures = _G.__delveFixtures
        return fixtures ~= nil and fixtures.delveComplete == true
    end,
    DelveTeleportOut = function()
        local fixtures = _G.__delveFixtures
        if fixtures then
            fixtures.teleported = true
        end
    end,
})
_G.C_PartyInfo = C_PartyInfo
C_FriendList = PermissiveNamespace({
    GetNumFriends = function() return 0 end,
    GetNumOnlineFriends = function() return 0 end,
    GetFriendInfo = function() return nil end,
})
_G.C_FriendList = C_FriendList
local function SortedFixtureKeys(map)
    local ids = {}
    for key, value in pairs(map or {}) do
        local id = tonumber(key)
        if id and type(value) == "table" then
            ids[#ids + 1] = id
        end
    end
    table.sort(ids)
    return ids
end

C_MountJournal = PermissiveNamespace({
    GetNumMounts = function()
        return #SortedFixtureKeys(_G.__collectionFixtures.mounts)
    end,
    GetMountIDs = function()
        return SortedFixtureKeys(_G.__collectionFixtures.mounts)
    end,
    GetDisplayedMountInfo = function() return nil end,
    GetMountInfoByID = function(mountID)
        local mount = _G.__collectionFixtures.mounts[tonumber(mountID)]
        if not mount then
            return nil
        end
        -- Retail signature: name, spellID, icon, isActive, isUsable,
        -- sourceType, isFavorite, isFactionSpecific, faction,
        -- shouldHideOnChar, isCollected, mountID, isSteadyFlight.
        return mount.name or ("Mount " .. tostring(mountID)),
            mount.spellID or (tonumber(mountID) + 1000),
            mount.icon or "Interface\\Icons\\INV_Misc_QuestionMark",
            false, true, tonumber(mount.sourceType) or 0, false, false, nil,
            false, mount.collected == true, tonumber(mountID), false
    end,
    GetMountInfoExtraByID = function(mountID)
        local mount = _G.__collectionFixtures.mounts[tonumber(mountID)]
        if not mount then
            return nil
        end
        return mount.displayID or 1, mount.description or "", mount.source or "",
            false, 1, 0, 0, 0, false
    end,
    GetMountFromItem = function(itemID)
        for id, mount in pairs(_G.__collectionFixtures.mounts) do
            if mount.itemID == itemID then
                return tonumber(id)
            end
        end
        return nil
    end,
    GetMountLink = function(spellID)
        return string.format("|cffffffff|Hspell:%d|h[Mount Spell #%d]|h|r",
            tonumber(spellID) or 1, tonumber(spellID) or 1)
    end,
})
_G.C_MountJournal = C_MountJournal
C_PetJournal = PermissiveNamespace({
    GetNumPets = function()
        local keys = SortedFixtureKeys(_G.__collectionFixtures.pets)
        local owned = 0
        for _, id in ipairs(keys) do
            if _G.__collectionFixtures.pets[id].collected == true then
                owned = owned + 1
            end
        end
        return #keys, owned
    end,
    GetPetInfoByIndex = function(index)
        local keys = SortedFixtureKeys(_G.__collectionFixtures.pets)
        local speciesID = keys[tonumber(index)]
        local pet = speciesID and _G.__collectionFixtures.pets[speciesID]
        if not pet then
            return nil
        end
        -- Retail signature: petID, speciesID, owned, customName, level,
        -- favorite, isRevoked, speciesName, icon, petType, companionID,
        -- tooltip, description, isWild, canBattle, isTradeable, isUnique,
        -- obtainable.
        return "pet:" .. tostring(speciesID), tonumber(speciesID), pet.collected == true,
            nil, 1, false, false, pet.name or ("Pet " .. tostring(speciesID)),
            pet.icon or "Interface\\Icons\\INV_Misc_QuestionMark", 1, 1,
            pet.sourceText or "", pet.description or "", false, true, false, false, true
    end,
    GetPetInfoByPetID = function() return nil end,
    GetPetInfoBySpeciesID = function(speciesID)
        local pet = _G.__collectionFixtures.pets[tonumber(speciesID)]
        if not pet then
            return nil
        end
        return pet.name or ("Pet " .. tostring(speciesID)),
            pet.icon or "Interface\\Icons\\INV_Misc_QuestionMark",
            tonumber(pet.petTypeID) or 1,
            tonumber(pet.creatureID) or 1,
            pet.sourceText or "",
            pet.description or "",
            false, true, false, false, true
    end,
    GetNumCollectedInfo = function(speciesID)
        local pet = _G.__collectionFixtures.pets[tonumber(speciesID)]
        if not pet then
            return 0, 0
        end
        return pet.collected and 1 or 0, tonumber(pet.limit) or 1
    end,
    GetPetInfoByItemID = function(itemID)
        for id, pet in pairs(_G.__collectionFixtures.pets) do
            if pet.itemID == itemID then
                return tonumber(id)
            end
        end
        return nil
    end,
})
_G.C_PetJournal = C_PetJournal
C_ToyBox = PermissiveNamespace({
    GetNumToys = function()
        return #SortedFixtureKeys(_G.__collectionFixtures.toys)
    end,
    GetToyFromIndex = function(index)
        return SortedFixtureKeys(_G.__collectionFixtures.toys)[tonumber(index)]
    end,
    GetToyInfo = function(itemID)
        local toy = _G.__collectionFixtures.toys[tonumber(itemID)]
        if not toy then
            return nil
        end
        -- itemID, toyName, icon, isFavorite, hasFanfare, itemQuality
        return tonumber(itemID), toy.name or ("Toy " .. tostring(itemID)),
            toy.icon or "Interface\\Icons\\INV_Misc_QuestionMark",
            toy.favorite == true, toy.fanfare == true, tonumber(toy.quality) or 3
    end,
    GetToyFromItem = function(itemID)
        if _G.__collectionFixtures.toys[tonumber(itemID)] then
            return tonumber(itemID)
        end
        return nil
    end,
    IsToyOwned = function(itemID)
        local toy = _G.__collectionFixtures.toys[tonumber(itemID)]
        return toy ~= nil and toy.collected == true
    end,
})
_G.C_ToyBox = C_ToyBox
C_Heirloom = PermissiveNamespace({
    GetHeirloomItemIDs = function()
        return SortedFixtureKeys(_G.__collectionFixtures.heirlooms)
    end,
    GetNumHeirlooms = function()
        return #SortedFixtureKeys(_G.__collectionFixtures.heirlooms)
    end,
    GetHeirloomItemIDFromDisplayedIndex = function(index)
        return SortedFixtureKeys(_G.__collectionFixtures.heirlooms)[tonumber(index)]
    end,
    GetHeirloomInfo = function(itemID)
        local heirloom = _G.__collectionFixtures.heirlooms[tonumber(itemID)]
        if not heirloom then
            return nil
        end
        -- name, itemEquipLoc, isPvP, itemTexture, upgradeLevel, source,
        -- searchFiltered, effectiveLevel, minLevel, maxLevel
        return heirloom.name or ("Heirloom " .. tostring(itemID)),
            heirloom.equipLoc or "INVTYPE_CHEST",
            heirloom.isPvP == true,
            heirloom.icon or "Interface\\Icons\\INV_Misc_QuestionMark",
            tonumber(heirloom.upgradeLevel) or 0,
            tonumber(heirloom.source) or 0,
            false,
            tonumber(heirloom.effectiveLevel) or 1,
            tonumber(heirloom.minLevel) or 1,
            tonumber(heirloom.maxLevel) or 1
    end,
    IsItemHeirloom = function(itemID)
        return _G.__collectionFixtures.heirlooms[tonumber(itemID)] ~= nil
    end,
    PlayerHasHeirloom = function(itemID)
        local heirloom = _G.__collectionFixtures.heirlooms[tonumber(itemID)]
        return heirloom ~= nil and heirloom.collected == true
    end,
    GetHeirloomLink = function(itemID)
        local heirloom = _G.__collectionFixtures.heirlooms[tonumber(itemID)]
        if not heirloom then
            return nil
        end
        return string.format("|cffffffff|Hitem:%d::::::::1:::::::|h[%s]|h|r",
            tonumber(itemID) or 0, heirloom.name or ("Heirloom " .. tostring(itemID)))
    end,
})
_G.C_Heirloom = C_Heirloom
C_TransmogCollection = PermissiveNamespace({
    GetCategoryAppearances = function(categoryID)
        return _G.__collectionFixtures.transmog.categories[tonumber(categoryID)]
    end,
    GetAllAppearanceSources = function(appearanceID)
        local appearance = _G.__collectionFixtures.transmog.appearances[tonumber(appearanceID)]
        if not appearance then
            return {}
        end
        if appearance.modIDs then
            return appearance.modIDs
        end
        return appearance.sources or {}
    end,
    GetAppearanceSources = function(appearanceID)
        local appearance = _G.__collectionFixtures.transmog.appearances[tonumber(appearanceID)]
        return appearance and appearance.sources or {}
    end,
    GetAppearanceSourceInfo = function(itemModID)
        local infos = _G.__collectionFixtures.transmog.sourceInfos
        return infos and infos[tonumber(itemModID)] or nil
    end,
    GetItemInfo = function(itemID)
        for appearanceID, appearance in pairs(_G.__collectionFixtures.transmog.appearances) do
            for _, source in ipairs(appearance.sources or {}) do
                if source.itemID == itemID then
                    local sourceID = source.itemModifiedAppearanceID or source.sourceID or source.id
                    if type(sourceID) == "number" then
                        return tonumber(appearanceID), sourceID
                    end
                    return tonumber(appearanceID), source.isCollected == true
                end
            end
        end
        return nil, false
    end,
    PlayerHasTransmog = function(itemID)
        for _, appearance in pairs(_G.__collectionFixtures.transmog.appearances or {}) do
            for _, source in ipairs(appearance.sources or {}) do
                if source.itemID == itemID then
                    return source.isCollected == true
                end
            end
        end
        return false
    end,
    PlayerHasTransmogItemModifiedAppearance = function(sourceID)
        local id = tonumber(sourceID)
        local info = _G.__collectionFixtures.transmog.sourceInfos
            and _G.__collectionFixtures.transmog.sourceInfos[id]
        if info and info.isCollected ~= nil then
            return info.isCollected == true
        end
        for _, appearance in pairs(_G.__collectionFixtures.transmog.appearances or {}) do
            for _, source in ipairs(appearance.sources or {}) do
                local sid = source.itemModifiedAppearanceID or source.sourceID or source.id
                if tonumber(sid) == id then
                    return source.isCollected == true
                end
            end
            for _, modID in ipairs(appearance.modIDs or {}) do
                if tonumber(modID) == id then
                    if appearance.knownSources then
                        return appearance.knownSources[modID] == true
                    end
                    return appearance.collected == true
                end
            end
        end
        return false
    end,
    GetAppearanceInfoBySource = function(sourceID)
        local info = _G.__collectionFixtures.transmog.sourceInfos
            and _G.__collectionFixtures.transmog.sourceInfos[tonumber(sourceID)]
        if info and info.isAnySourceValidForPlayer ~= nil then
            return { isAnySourceValidForPlayer = info.isAnySourceValidForPlayer == true }
        end
        return nil
    end,
    PlayerCanCollectSource = function(sourceID)
        local info = _G.__collectionFixtures.transmog.sourceInfos
            and _G.__collectionFixtures.transmog.sourceInfos[tonumber(sourceID)]
        if info and info.playerCanCollect ~= nil then
            return true, info.playerCanCollect == true
        end
        return true, true
    end,
})
_G.C_TransmogCollection = C_TransmogCollection
C_Transmog = PermissiveNamespace({
    GetAllSetAppearancesByID = function(setID)
        local sets = _G.__collectionFixtures.transmog.sets
        return sets and sets[tonumber(setID)] or {}
    end,
})
_G.C_Transmog = C_Transmog
C_HousingCatalog = PermissiveNamespace({
    GetCatalogEntryInfoByItem = function(itemID)
        local decor = _G.__collectionFixtures.decor
        return decor and decor[tonumber(itemID)] or nil
    end,
    GetCatalogEntryInfoByRecordID = function(entryType, recordID)
        local housing = _G.__collectionFixtures.housing
        return housing and housing[tonumber(recordID)] or nil
    end,
    CreateCatalogSearcher = function()
        local searcher = {
            _results = {},
            _callback = nil,
        }
        function searcher:SetAutoUpdateOnParamChanges() end
        function searcher:SetCollected() end
        function searcher:SetUncollected() end
        function searcher:SetBaseVariantOnly() end
        function searcher:SetSearchText() end
        function searcher:SetResultsUpdatedCallback(callback)
            self._callback = callback
        end
        function searcher:RunSearch()
            local results = {}
            local housing = _G.__collectionFixtures.housing or {}
            for _, recordID in ipairs(SortedFixtureKeys(housing)) do
                local info = housing[recordID]
                results[#results + 1] = {
                    recordID = recordID,
                    entryType = tonumber(info.entryType) or 1,
                }
            end
            self._results = results
            if type(self._callback) == "function" then
                self._callback(results)
            end
            return results
        end
        function searcher:GetCatalogSearchResults()
            return self._results or {}
        end
        return searcher
    end,
})
_G.C_HousingCatalog = C_HousingCatalog
function PlayerHasToy(itemID)
    local toy = _G.__collectionFixtures.toys[tonumber(itemID)]
    return toy ~= nil and toy.collected == true
end
C_CurrencyInfo = PermissiveNamespace({
    GetCurrencyInfo = function(currencyID)
        local map = _G.__currencyFixtures
        local id = tonumber(currencyID)
        if type(map) == "table" and id and map[id] ~= nil then
            return map[id]
        end
        return nil
    end,
    GetCurrencyListSize = function() return 0 end,
    GetCurrencyListInfo = function() return nil end,
})
_G.C_CurrencyInfo = C_CurrencyInfo
local function DungeonFixtureInstanceByJournal(journalID)
    local fixtures = _G.__dungeonFixtures
    journalID = tonumber(journalID)
    for _, instance in ipairs(fixtures and fixtures.instances or {}) do
        if instance.journalID == journalID then
            return instance
        end
    end
    return nil
end

local function DungeonFixtureInstanceByMap(mapID)
    local fixtures = _G.__dungeonFixtures
    mapID = tonumber(mapID)
    if not mapID then
        return nil
    end
    for _, instance in ipairs(fixtures and fixtures.instances or {}) do
        if instance.mapID == mapID then
            return instance
        end
        for _, floorID in ipairs(instance.floors or {}) do
            if floorID == mapID then
                return instance
            end
        end
    end
    return nil
end

C_EncounterJournal = PermissiveNamespace({
    GetEncountersOnMap = function(uiMapID)
        local fixtures = _G.__dungeonFixtures
        local list = {}
        for _, instance in ipairs(fixtures and fixtures.instances or {}) do
            for _, boss in ipairs(instance.bosses or {}) do
                if boss.mapID == tonumber(uiMapID) then
                    list[#list + 1] = {
                        encounterID = boss.journalEncounterID,
                        mapX = boss.x,
                        mapY = boss.y,
                    }
                end
            end
        end
        return list
    end,
    GetDungeonEntrancesForMap = function(uiMapID)
        local fixtures = _G.__dungeonFixtures
        local list = {}
        for _, instance in ipairs(fixtures and fixtures.instances or {}) do
            local entrances = instance.entrances
            if type(entrances) ~= "table" or #entrances == 0 then
                entrances = instance.entrance and { instance.entrance } or {}
            end
            for _, entrance in ipairs(entrances) do
                if entrance and entrance.mapID == tonumber(uiMapID) then
                    list[#list + 1] = {
                        areaPoiID = instance.journalID,
                        position = { x = entrance.x, y = entrance.y,
                            GetXY = function(self) return self.x, self.y end },
                        name = entrance.name or instance.name,
                        description = "",
                        atlasName = "",
                        journalInstanceID = instance.journalID,
                    }
                end
            end
        end
        return list
    end,
    GetInstanceForGameMap = function(mapID)
        local instance = DungeonFixtureInstanceByMap(mapID)
        return instance and instance.journalID or nil
    end,
    InstanceHasDifficultyID = function(difficultyID)
        local fixtures = _G.__dungeonFixtures
        local journalID = _G.__ejState and _G.__ejState.selectedInstance
        local instance = journalID and DungeonFixtureInstanceByJournal(journalID) or nil
        if not instance then
            return false
        end
        difficultyID = tonumber(difficultyID)
        if instance.isRaid then
            return difficultyID == 7 or difficultyID == 14
                or difficultyID == 15 or difficultyID == 16 or difficultyID == 17
        end
        return difficultyID == 1 or difficultyID == 2
            or difficultyID == 23 or difficultyID == 8
    end,
    GetLootInfoByIndex = function(index, encounterIndex)
        local fixtures = _G.__dungeonFixtures
        local state = _G.__ejState or {}
        local journalID = state.selectedInstance
        local instanceLoot = fixtures and fixtures.loot and fixtures.loot[journalID]
        local difficultyLoot = instanceLoot and instanceLoot[state.difficulty]
        local encounterID = encounterIndex or state.selectedEncounter
        local items = difficultyLoot and encounterID and difficultyLoot[encounterID]
        local itemID = items and items[tonumber(index)]
        if not itemID then
            return nil
        end
        return {
            itemID = itemID,
            encounterID = encounterID,
            name = "Test Item " .. tostring(itemID),
            icon = 134400,
            link = string.format("|cffffffff|Hitem:%d::::::::80:::::::|h[Test Item %d]|h|r", itemID, itemID),
            itemQuality = 4,
        }
    end,
})
_G.C_EncounterJournal = C_EncounterJournal

_G.__ejState = _G.__ejState or {
    tier = 1,
    selectedInstance = nil,
    difficulty = 14,
    selectedEncounter = nil,
}

function EJ_GetNumTiers()
    local fixtures = _G.__dungeonFixtures
    return #(fixtures and fixtures.tiers or {})
end

function EJ_GetTierInfo(index)
    local fixtures = _G.__dungeonFixtures
    return fixtures and fixtures.tiers and fixtures.tiers[tonumber(index)] or nil
end

function EJ_SelectTier(index)
    _G.__ejState.tier = tonumber(index) or 1
    return true
end

function EJ_GetCurrentTier()
    return _G.__ejState.tier
end

function EJ_GetSelectedInstance()
    return _G.__ejState.selectedInstance
end

function EJ_SelectInstance(journalID)
    _G.__ejState.selectedInstance = tonumber(journalID)
    _G.__ejState.selectedEncounter = nil
    return true
end

function EJ_SelectEncounter(encounterID)
    _G.__ejState.selectedEncounter = tonumber(encounterID)
    return true
end

function EJ_GetNumLoot()
    local fixtures = _G.__dungeonFixtures
    local state = _G.__ejState or {}
    local instanceLoot = fixtures and fixtures.loot and fixtures.loot[state.selectedInstance]
    local difficultyLoot = instanceLoot and instanceLoot[state.difficulty]
    local items = difficultyLoot and state.selectedEncounter and difficultyLoot[state.selectedEncounter]
    return items and #items or 0
end

function EJ_GetDifficulty()
    return _G.__ejState.difficulty
end

function EJ_SetDifficulty(difficultyID)
    _G.__ejState.difficulty = tonumber(difficultyID) or 14
    return true
end

function EJ_GetInstanceForMap(mapID)
    local instance = DungeonFixtureInstanceByMap(mapID)
    return instance and instance.journalID or nil
end

function EJ_GetInstanceByIndex(index, isRaid)
    local fixtures = _G.__dungeonFixtures
    index = tonumber(index)
    local count = 0
    for _, instance in ipairs(fixtures and fixtures.instances or {}) do
        if instance.tier == _G.__ejState.tier and (instance.isRaid and true or false) == (isRaid and true or false) then
            count = count + 1
            if count == index then
                local bgImage = tonumber(instance.bgImage) or (913000 + instance.journalID)
                local buttonImage = tonumber(instance.buttonImage) or (914000 + instance.journalID)
                local loreImage = tonumber(instance.loreImage) or (915000 + instance.journalID)
                local buttonImage2 = tonumber(instance.buttonImage2) or 0
                return instance.journalID, instance.name, "", bgImage, buttonImage, loreImage, buttonImage2,
                    instance.areaMapID or 0, "|Hjournal:0:0|h[" .. instance.name .. "]|h",
                    true, instance.mapID, 0, instance.isRaid and true or false
            end
        end
    end
    return nil
end

function EJ_GetInstanceInfo(journalID)
    local instance = DungeonFixtureInstanceByJournal(journalID)
    if not instance then
        return nil
    end
    local bgImage = tonumber(instance.bgImage) or (913000 + instance.journalID)
    local buttonImage = tonumber(instance.buttonImage) or (914000 + instance.journalID)
    local loreImage = tonumber(instance.loreImage) or (915000 + instance.journalID)
    local buttonImage2 = tonumber(instance.buttonImage2) or 0
    return instance.name, "", bgImage, buttonImage, loreImage, buttonImage2,
        instance.areaMapID or 0,
        "|Hjournal:0:0|h[" .. instance.name .. "]|h", true, instance.mapID, 0,
        instance.isRaid and true or false
end

function EJ_GetEncounterInfoByIndex(index, journalID)
    local instance = DungeonFixtureInstanceByJournal(journalID or _G.__ejState.selectedInstance)
    local boss = instance and instance.bosses and instance.bosses[tonumber(index)]
    if not boss then
        return nil
    end
    return boss.name, "", boss.journalEncounterID, 0,
        "|Hjournal:0:" .. tostring(boss.journalEncounterID) .. "|h[" .. boss.name .. "]|h",
        instance.journalID, boss.dungeonEncounterID, instance.mapID
end

function EJ_GetEncounterInfo(journalEncounterID)
    local fixtures = _G.__dungeonFixtures
    for _, instance in ipairs(fixtures and fixtures.instances or {}) do
        for index, boss in ipairs(instance.bosses or {}) do
            if boss.journalEncounterID == tonumber(journalEncounterID) then
                return EJ_GetEncounterInfoByIndex(index, instance.journalID)
            end
        end
    end
    return nil
end

function EJ_GetCreatureInfo(index, encounterID)
    encounterID = tonumber(encounterID)
    if not encounterID or encounterID <= 0 then
        return nil
    end
    local name = "Test Boss"
    local description = nil
    local fixtures = _G.__dungeonFixtures
    for _, instance in ipairs(fixtures and fixtures.instances or {}) do
        for _, boss in ipairs(instance.bosses or {}) do
            if boss.journalEncounterID == encounterID then
                name = boss.name or name
                description = boss.description
                break
            end
        end
    end
    if type(description) ~= "string" or description == "" then
        description = "Test description for " .. tostring(name)
    end
    local displayInfo = 950000 + encounterID
    local iconImage = 960000 + encounterID
    return encounterID, name, description, displayInfo, iconImage, 1
end
C_Calendar = PermissiveNamespace({})
_G.C_Calendar = C_Calendar
C_Mail = PermissiveNamespace({})
_G.C_Mail = C_Mail
C_Bank = PermissiveNamespace({})
_G.C_Bank = C_Bank
C_AuctionHouse = PermissiveNamespace({})
_G.C_AuctionHouse = C_AuctionHouse
C_SpecializationInfo = PermissiveNamespace({
    GetSpecialization = function() return 1 end,
    GetActiveSpecGroup = function() return 1 end,
    GetSpecializationInfo = function()
        return 62, zhOr("Arcane", "奥术"), zhOr("Arcane Mage", "奥术法师"), 134400, "DAMAGER", 1
    end,
    GetSpecializationInfoByID = function(specID)
        specID = tonumber(specID)
        if not specID or specID <= 0 then
            return nil
        end
        return specID, zhOr("Specialization", "专精"), "", 134400, "DAMAGER", "MAGE"
    end,
    GetSpecializationRole = function() return "DAMAGER" end,
    GetSpellsForSpecialization = function() return {} end,
    IsSpecializationActivated = function() return true end,
})
_G.C_SpecializationInfo = C_SpecializationInfo
C_PvP = PermissiveNamespace({})
_G.C_PvP = C_PvP
C_ClassColor = PermissiveNamespace({
    GetClassColor = function(classFile)
        return { r = 0.25, g = 0.78, b = 0.92, a = 1 }
    end,
})
_G.C_ClassColor = C_ClassColor
C_Seasons = PermissiveNamespace({})
_G.C_Seasons = C_Seasons
C_AddOnProfiler = PermissiveNamespace({})
_G.C_AddOnProfiler = C_AddOnProfiler
C_WarbandScene = PermissiveNamespace({})
_G.C_WarbandScene = C_WarbandScene
C_Reputation = PermissiveNamespace({
    GetNumFactions = function()
        local fixtures = _G.__dungeonFixtures
        return #(fixtures and fixtures.factions or {})
    end,
    GetFactionDataByIndex = function(index)
        local fixtures = _G.__dungeonFixtures
        local source = fixtures and fixtures.factions and fixtures.factions[tonumber(index)]
        if not source then
            return nil
        end
        return source
    end,
    IsAccountWideReputation = function(factionID)
        local fixtures = _G.__dungeonFixtures
        for _, faction in ipairs(fixtures and fixtures.factions or {}) do
            if faction.factionID == tonumber(factionID) then
                return faction.isAccountWide == true
            end
        end
        return false
    end,
    IsFactionParagon = function(factionID)
        local fixtures = _G.__dungeonFixtures
        for _, faction in ipairs(fixtures and fixtures.factions or {}) do
            if faction.factionID == tonumber(factionID) then
                return faction.paragon ~= nil
            end
        end
        return false
    end,
    GetFactionParagonInfo = function(factionID)
        local fixtures = _G.__dungeonFixtures
        for _, faction in ipairs(fixtures and fixtures.factions or {}) do
            if faction.factionID == tonumber(factionID) and faction.paragon then
                return faction.paragon.current, faction.paragon.threshold, 0, false, false
            end
        end
        return nil
    end,
    GetFactionDataByID = function(factionID)
        local delveFixtures = _G.__delveFixtures
        local delveFactions = delveFixtures and delveFixtures.factions
        if type(delveFactions) == "table" and delveFactions[tonumber(factionID)] then
            return delveFactions[tonumber(factionID)]
        end
        local fixtures = _G.__dungeonFixtures
        for _, faction in ipairs(fixtures and fixtures.factions or {}) do
            if faction.factionID == tonumber(factionID) then
                return faction
            end
        end
        return nil
    end,
})
_G.C_Reputation = C_Reputation
C_MajorFactions = PermissiveNamespace({})
_G.C_MajorFactions = C_MajorFactions
C_DelvesUI = PermissiveNamespace({
    GetFactionForCompanion = function()
        local fixtures = _G.__delveFixtures
        return fixtures and fixtures.companionFactionID or nil
    end,
    GetTraitTreeForCompanion = function()
        local fixtures = _G.__delveFixtures
        return fixtures and fixtures.companionTreeID or nil
    end,
    GetRoleNodeForCompanion = function()
        local fixtures = _G.__delveFixtures
        return fixtures and fixtures.companionRoleNodeID or nil
    end,
    GetFlavorNodeForCompanion = function()
        local fixtures = _G.__delveFixtures
        return fixtures and fixtures.companionFlavorNodeID or nil
    end,
    GetCurioNodeForCompanion = function(kind)
        local fixtures = _G.__delveFixtures
        local nodes = fixtures and fixtures.companionCurioNodes
        if type(nodes) ~= "table" or kind == nil then
            return nil
        end
        return nodes[kind]
    end,
    GetTieredEntranceType = function()
        local fixtures = _G.__delveFixtures
        return fixtures and fixtures.tieredEntranceType or nil
    end,
    GetDelveEntranceTiers = function()
        local fixtures = _G.__delveFixtures
        return fixtures and fixtures.entranceTiers or nil
    end,
    SelectDelveEntranceTier = function(tier)
        local fixtures = _G.__delveFixtures
        if fixtures then
            fixtures.selectedTier = tonumber(tier)
        end
    end,
})
_G.C_DelvesUI = C_DelvesUI
C_ItemInteraction = PermissiveNamespace({})
_G.C_ItemInteraction = C_ItemInteraction
C_Traits = PermissiveNamespace({
    GetConfigIDByTreeID = function()
        local fixtures = _G.__delveFixtures
        return fixtures and fixtures.companionConfigID or nil
    end,
    GetNodeInfo = function(configID, nodeID)
        local fixtures = _G.__delveFixtures
        local nodes = fixtures and fixtures.companionNodes
        return type(nodes) == "table" and nodes[tonumber(nodeID)] or nil
    end,
    GetEntryInfo = function(configID, entryID)
        local fixtures = _G.__delveFixtures
        local entries = fixtures and fixtures.companionEntries
        return type(entries) == "table" and entries[tonumber(entryID)] or nil
    end,
    GetSubTreeInfo = function(configID, subTreeID)
        local fixtures = _G.__delveFixtures
        local subtrees = fixtures and fixtures.companionSubTrees
        return type(subtrees) == "table" and subtrees[tonumber(subTreeID)] or nil
    end,
    GetDefinitionInfo = function(definitionID)
        local fixtures = _G.__delveFixtures
        local defs = fixtures and fixtures.companionDefinitions
        return type(defs) == "table" and defs[tonumber(definitionID)] or nil
    end,
})
_G.C_Traits = C_Traits
C_UIWidgetManager = PermissiveNamespace({
    GetAllWidgetsBySetID = function(setID)
        local fixtures = _G.__delveFixtures
        return fixtures and fixtures.widgetsBySet and fixtures.widgetsBySet[tonumber(setID)] or nil
    end,
    GetScenarioHeaderDelvesWidgetVisualizationInfo = function(widgetID)
        local fixtures = _G.__delveFixtures
        return fixtures and fixtures.widgetInfos and fixtures.widgetInfos[tonumber(widgetID)] or nil
    end,
    GetSpellDisplayVisualizationInfo = function(widgetID)
        local fixtures = _G.__delveFixtures
        return fixtures and fixtures.spellWidgets and fixtures.spellWidgets[tonumber(widgetID)] or nil
    end,
})
_G.C_UIWidgetManager = C_UIWidgetManager
C_Scenario = PermissiveNamespace({
    GetStepInfo = function()
        local fixtures = _G.__delveFixtures
        local step = fixtures and fixtures.scenarioStep
        if type(step) == "table" then
            return unpack(step)
        end
        return nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, 0
    end,
})
_G.C_Scenario = C_Scenario
C_WeeklyRewards = PermissiveNamespace({
    GetActivities = function(activityType)
        local fixtures = _G.__delveFixtures
        local activities = fixtures and fixtures.vaultActivities
        return type(activities) == "table" and activities[tonumber(activityType)] or {}
    end,
    HasAvailableRewards = function()
        local fixtures = _G.__delveFixtures
        return fixtures ~= nil and fixtures.vaultReady == true
    end,
})
_G.C_WeeklyRewards = C_WeeklyRewards
C_Spell = _G.C_Spell
C_TooltipInfo = _G.C_TooltipInfo

function GetClassColor(classFile)
    return 0.25, 0.78, 0.92, 1
end
RAID_CLASS_COLORS = RAID_CLASS_COLORS or {
    MAGE = { r = 0.25, g = 0.78, b = 0.92, colorStr = "ff3fc7eb" },
    WARRIOR = { r = 0.78, g = 0.61, b = 0.43, colorStr = "ffc79c6e" },
}
_G.RAID_CLASS_COLORS = RAID_CLASS_COLORS

-- Tooltip globals -------------------------------------------------------------
GameTooltip = _G.GameTooltip
function GameTooltip_SetDefaultAnchor(tooltip, parent) end
function GameTooltip_Hide() end
function GameTooltip_AddErrorLine() end
function GameTooltip_AddColoredLine() end
function GameTooltip_AddNormalLine() end
function GameTooltip_AddBlankLineToTooltip() end
function GameTooltip_ClearMoney() end
function GameTooltip_ClearProgressBar() end
function GameTooltip_ShowProgressBar() end
function GameTooltip_ShowCompareItem() end
function GameTooltip_HideCompareItems() end
function GameTooltip_OnHide() end

-- Secure hooks ----------------------------------------------------------------
function hooksecurefunc(target, name, hook)
    if type(target) == "table" and type(name) == "string" and type(hook) == "function" then
        local original = target[name] or function() return nil end
        target[name] = function(...)
            local results = { n = select("#", ...), original(...) }
            hook(...)
            return unpack(results, 1, results.n)
        end
        return
    end
    if type(target) == "string" and type(name) == "function" then
        local original = rawget(_G, target) or function() return nil end
        rawset(_G, target, function(...)
            local results = { original(...) }
            name(...)
            return unpack(results)
        end)
        return
    end
    if type(target) == "table" and type(name) == "function" then
        name(target)
    end
end
_G.hooksecurefunc = hooksecurefunc

-- Panel / dropdown helpers -----------------------------------------------------
function PanelTemplates_SelectTab(tab) end
function PanelTemplates_DeselectTab(tab) end
function PanelTemplates_SetTab(tab, id) end
function PanelTemplates_GetSelectedTab() return 1 end
function PanelTemplates_TabResize() end
function PanelTemplates_UpdateTabs() end

function UIDropDownMenu_Initialize(dropdown, initFunc, displayMode, name) end
function UIDropDownMenu_AddButton(info, level) end
function UIDropDownMenu_SetWidth(dropdown, width) end
function UIDropDownMenu_SetText(dropdown, text) end
function UIDropDownMenu_GetText(dropdown) return nil end
function UIDropDownMenu_EnableDropDown(dropdown) end
function UIDropDownMenu_DisableDropDown(dropdown) end
function UIDropDownMenu_ToggleDropDown(dropdown) end
function UIDropDownMenu_SetSelectedValue(dropdown, value) end
function UIDropDownMenu_GetSelectedValue(dropdown) return nil end
function UIDropDownMenu_SetSelectedID(dropdown, id) end
function UIDropDownMenu_GetSelectedID(dropdown) return nil end
function UIDropDownMenu_SetAnchor(dropdown, x, y, point, relativeTo, relativePoint) end
function UIDropDownMenu_CreateInfo() return {} end
function UIDropDownMenu_Refresh(dropdown) end
function UIDropDownMenu_JustifyText(dropdown, justify) end
function UIDropDownMenu_SetButtonWidth(dropdown, width) end

function EasyMenu(menuList, menuFrame, anchor, x, y, displayMode, autoHideDelay) end

-- Dialogs / copy / misc UI globals --------------------------------------------
function CopyToClipboard(text) _G.__copiedText = tostring(text or "") end
_G.__testDressUpCalls = _G.__testDressUpCalls or {}
_G.__testCollectionsJournalCalls = _G.__testCollectionsJournalCalls or {}
function ChatEdit_InsertLink(text) return false end
function ChatEdit_GetActiveWindow() return nil end
local function RecordDressUpCall(name, ...)
    local record = { name = name, args = { ... }, count = select("#", ...) }
    _G.__testDressUpCalls[#_G.__testDressUpCalls + 1] = record
    return true
end
function DressUpItemLink(link) return RecordDressUpCall("DressUpItemLink", link) end
function DressUpLink(link) return RecordDressUpCall("DressUpLink", link) end
function DressUpMountLink(link) return RecordDressUpCall("DressUpMountLink", link) end
function DressUpBattlePetLink(link) return RecordDressUpCall("DressUpBattlePetLink", link) end
function DressUpBattlePet(creatureID, displayID, speciesID)
    return RecordDressUpCall("DressUpBattlePet", creatureID, displayID, speciesID)
end
function DressUpTransmogLink(link) return RecordDressUpCall("DressUpTransmogLink", link) end
function ToggleCollectionsJournal(tabIndex)
    _G.__testCollectionsJournalCalls[#_G.__testCollectionsJournalCalls + 1] = tabIndex or 0
    return true
end
function GetNumFrames() return #_G.__frames end
function EnumerateFrames(index) return _G.__frames[index] end
function GetErrorOutput() return nil end
function geterrorhandler() return function(err) error(err) end end
function message(text) end
_G.CopyToClipboard = CopyToClipboard

function GetAddOnInfo(index)
    return nil
end
function GetNumAddOns() return 0 end
function GetActionInfo() return nil end
function GetActionCooldown() return 0, 0, 0 end
function GetActionTexture() return 134400 end
function HasAction() return false end
function GetBonusBarOffset() return 0 end
function GetActionCount() return 0 end
function GetBindingKey() return nil end
function GetBindingAction() return nil end
function GetNumBindings() return 0 end
function GetBinding(index) return nil end
function SetBindingClick() end
function SaveBindings() end

function GetChannelName() return 0, nil end
function SendChatMessage() end
function GetNumFriends() return 0 end
function GetFriendInfo() return nil end
function BNGetNumFriends() return 0 end
function UnitIsGroupLeader() return false end
function UnitIsGroupAssistant() return false end
function GetRaidRosterInfo() return nil end
function GetLootMethod() return "freeforall", 0, 0 end
function IsInInstance() return false, "none" end
function GetInstanceInfo() return "World", "none", 0, "none", 0, 0, false, false, 0 end
function GetDifficultyInfo() return "" end
function CanChangePlayerDifficulty() return true, true end
function SetDungeonDifficultyID(difficultyID)
    _G.__testDungeonDifficultyID = tonumber(difficultyID)
    return true
end
function GetDungeonDifficultyID() return _G.__testDungeonDifficultyID or 1 end
function SetRaidDifficultyID(difficultyID)
    _G.__testRaidDifficultyID = tonumber(difficultyID)
    return true
end
function GetRaidDifficultyID() return _G.__testRaidDifficultyID or 14 end
function ResetInstances()
    _G.__testResetInstancesCalls = (_G.__testResetInstancesCalls or 0) + 1
end
function RequestRaidInfo() end
function GetNumSavedInstances()
    local fixtures = _G.__dungeonFixtures
    return #(fixtures and fixtures.lockouts or {})
end
function GetSavedInstanceInfo(index)
    local fixtures = _G.__dungeonFixtures
    local entry = fixtures and fixtures.lockouts and fixtures.lockouts[tonumber(index)]
    if not entry then
        return nil
    end
    return entry.name, entry.lockoutId, entry.reset, entry.difficultyId, entry.locked,
        entry.extended, entry.instanceIDMostSig, entry.isRaid, entry.maxPlayers,
        entry.difficultyName, entry.numEncounters, entry.encounterProgress,
        entry.extendDisabled, entry.instanceId
end
function GetSavedInstanceEncounterInfo(index, encounterIndex)
    local fixtures = _G.__dungeonFixtures
    local entry = fixtures and fixtures.lockouts and fixtures.lockouts[tonumber(index)]
    local encounter = entry and entry.encounters and entry.encounters[tonumber(encounterIndex)]
    if not encounter then
        return nil
    end
    return encounter.name, encounter.icon, encounter.killed, false
end
function GetSavedInstanceChatLink(index)
    local fixtures = _G.__dungeonFixtures
    local entry = fixtures and fixtures.lockouts and fixtures.lockouts[tonumber(index)]
    if not entry then
        return nil
    end
    if entry.link then
        return entry.link
    end
    return string.format("|cff00ff00|Hinstancelockout:%d|h[%s]|h|r",
        tonumber(entry.lockoutId) or tonumber(index) or 0, tostring(entry.name or "?"))
end
function GetCurrentDifficulty() return 1 end
function GetDungeonDifficultyID() return 1 end
function GetRaidDifficultyID() return 14 end
_G.C_Garrison = PermissiveNamespace({})
_G.C_Covenant = PermissiveNamespace({})
_G.C_LFGInfo = PermissiveNamespace({})
_G.C_LFGList = PermissiveNamespace({})
_G.C_ChallengeMode = PermissiveNamespace({ GetCurrentAffixes = function() return {} end })
_G.C_ScenarioInfo = PermissiveNamespace({ GetScenarioInfo = function() return nil end })
_G.C_CombatLog = PermissiveNamespace({})
_G.C_PlayerInfo = PermissiveNamespace({ GetPlayerInfo = function() return nil end })
_G.C_DeathInfo = PermissiveNamespace({})
_G.C_AccountInfo = PermissiveNamespace({ GetAccountExpansionLevel = function() return 10 end })
_G.C_MerchantFrame = PermissiveNamespace({ GetNumJunkItems = function() return 0 end })
_G.C_MerchantInfo = PermissiveNamespace({ GetMerchantNumItems = function() return 0 end })
_G.C_MailInfo = PermissiveNamespace({})
_G.C_TradeInfo = PermissiveNamespace({})
_G.C_VoiceChat = PermissiveNamespace({})
_G.C_Club = PermissiveNamespace({})
_G.C_Commentator = PermissiveNamespace({})
_G.C_Timer = C_Timer

-- Vendor / merchant globals (old APIs still used occasionally) ------------------
function GetMerchantNumItems() return 0 end
function GetMerchantItemInfo() return nil end
function GetMerchantItemLink() return nil end
function GetMerchantItemCostInfo() return 0 end
function GetMerchantItemMaxStack() return 1 end
function GetNumTradeSkills() return 0 end
function GetTradeSkillInfo() return nil end
function GetTradeSkillLine() return "", 0, 0 end
function GetTradeSkillNumMade() return 1, 1 end
function GetTradeSkillRecipeLink() return nil end
function GetTradeSkillCooldown() return 0 end
function GetTradeSkillTools() return nil end
function GetTradeSkillReagentInfo() return nil end
function GetTradeSkillReagentItemLink() return nil end
function GetCraftInfo() return nil end
function GetCraftNumMade() return 1, 1 end
function GetCraftDisplaySkillLine() return nil end
function GetCraftDescription() return "" end
function GetCraftItemLink() return nil end
function GetCraftReagentInfo() return nil end
function GetCraftReagentItemLink() return nil end
function GetCraftSkillLine() return 0 end
function GetCraftName() return "" end
function GetNumCrafts() return 0 end

-- Ecology / archaeology / fishing / misc data APIs -----------------------------
function GetArchaeologyInfo() return nil end
function GetNumArchaeologyRaces() return 0 end
function GetArchaeologyRaceInfo() return nil end
function GetNumFossils() return 0 end
function GetFossilInfo() return nil end
function GetFishingSkill() return 0, 0 end
function CanFish() return false end
function IsFishingLoot() return false end
function HasFishingBobber() return false end
function GetLiquidInfo() return nil end
function GetProfessionInfo() return nil end
function GetProfessionName() return "" end
_G.C_ArchaeologyInfo = PermissiveNamespace({})
_G.C_MerchantFrame = _G.C_MerchantFrame
_G.C_MerchantInfo = _G.C_MerchantInfo

-- Enum / constants -------------------------------------------------------------
_G.Enum = setmetatable({}, {
    __index = function(self, key)
        rawset(self, key, 0)
        return 0
    end,
})
_G.Enum.UITextureSliceMode = { Stretched = 0, Tiled = 1 }
_G.Enum.BankType = { Character = 1, Account = 2 }
_G.Enum.BagIndex = { ReagentBag = 5 }
_G.Enum.AuctionStatus = { Active = 1 }
_G.Enum.NavigationState = { Invalid = 0, Occluded = 1, InRange = 2, Disabled = 3 }
_G.Enum.SuperTrackingType = {
    Quest = 1,
    PartyMember = 2,
    UserWaypoint = 3,
    MapPin = 4,
    Content = 5,
    Corpse = 6,
    Vignette = 7,
}
_G.Enum.SuperTrackingMapPinType = {
    AreaPOI = 1,
    TaxiNode = 2,
    DigSite = 3,
    QuestOffer = 4,
    HousingPlot = 5,
}
_G.Enum.QuestClassification = {
    Normal = 1,
    Important = 2,
    Campaign = 3,
    Legendary = 4,
    Calling = 5,
    Meta = 6,
    Recurring = 7,
    Weekly = 8,
}
_G.Enum.QuestTag = {
    Legendary = 1,
}
_G.Enum.HeirloomSource = {
    Unknown = 0,
    Quest = 1,
    Vendor = 2,
    PvP = 3,
    Dungeon = 4,
    Raid = 5,
    WorldEvent = 6,
    Achievement = 7,
    Crafted = 8,
    Drop = 9,
}
_G.Enum.MountSourceType = {
    Unknown = 0,
    Quest = 1,
    Vendor = 2,
    PvP = 3,
    Dungeon = 4,
    Raid = 5,
    WorldEvent = 6,
    Achievement = 7,
    Store = 8,
    TradingPost = 9,
    WorldDrop = 10,
    Crafted = 11,
    Promotion = 12,
    Drop = 13,
}
_G.Enum.TransmogCollectionSource = {
    None = 0,
    Unknown = 1,
    Quest = 2,
    Vendor = 3,
    PvP = 4,
    Dungeon = 5,
    Raid = 6,
    WorldDrop = 7,
    Crafted = 8,
    Achievement = 9,
    Event = 10,
    TradingPost = 11,
    Promotion = 12,
    Drop = 13,
}
_G.Enum.TransmogCollectionType = {
    Head = 1,
    Shoulder = 2,
    Back = 3,
    Chest = 4,
    Shirt = 5,
    Tabard = 6,
    Wrist = 7,
    Hands = 8,
    Waist = 9,
    Legs = 10,
    Feet = 11,
    OneHAxe = 13,
    OneHSword = 14,
    OneHMace = 15,
    Dagger = 16,
    Fist = 17,
    Shield = 18,
    Holdable = 19,
    TwoHAxe = 20,
    TwoHSword = 21,
    TwoHMace = 22,
    Staff = 23,
    Polearm = 24,
    Bow = 25,
    Gun = 26,
    Crossbow = 27,
    Warglaives = 28,
    Paired = 29,
}
_G.Enum.PlayerInteractionType = { Auctioneer = 1, VoidStorageBanker = 2, GuildBanker = 3 }
function _G.CreateColor(r, g, b, a)
    return { r or 0, g or 0, b or 0, a == nil and 1 or a }
end

_G.C_Minimap = PermissiveNamespace({
    GetViewRadius = function() return 100 end,
})

-- Unknown C_* namespaces -------------------------------------------------------
setmetatable(_G, {
    __index = function(self, key)
        if type(key) == "string" and key:match("^C_[A-Z]") then
            local namespace = PermissiveNamespace({})
            rawset(self, key, namespace)
            return namespace
        end
        return nil
    end,
})

-- TOC loading ------------------------------------------------------------------
local function TrimLine(line)
    line = line:gsub("\r$", ""):gsub("%s+$", "")
    return line
end

local function TocAddonName(tocPath)
    local normalized = tostring(tocPath):gsub("\\", "/"):gsub("/+$", "")
    local base = normalized:match("([^/]+)$") or normalized
    return (base:gsub("%.[Tt][Oo][Cc]$", ""))
end

local function DirOf(tocPath)
    local normalized = tostring(tocPath):gsub("\\", "/")
    return normalized:match("^(.*)/[^/]+$") or "."
end

local function ReadMetaLine(line)
    local key, value = line:match("^##%s*([^:]+):%s*(.*)$")
    if not key then
        return nil, nil
    end
    return key:gsub("%s+$", ""), value
end

function LoadTOC(tocPath, options)
    options = options or {}
    assert(type(tocPath) == "string" and tocPath ~= "", "LoadTOC(path): path required")
    local addonName = TocAddonName(tocPath)
    local dir = DirOf(tocPath)
    local file = assert(io.open(tocPath, "r"), "LoadTOC: cannot open " .. tostring(tocPath))
    local raw = file:read("*a")
    file:close()
    raw = raw:gsub("^\239\187\191", "")
    local lines = {}
    for line in raw:gmatch("[^\r\n]+") do
        lines[#lines + 1] = line
    end

    local meta = {}
    local files = {}
    for _, line in ipairs(lines) do
        local key, value = ReadMetaLine(TrimLine(line))
        if key then
            meta[key] = value
            meta[key:lower()] = value
        else
            local trimmed = TrimLine(line)
            if trimmed ~= "" and not trimmed:match("^#") then
                files[#files + 1] = trimmed
            end
        end
    end
    _G.__tocMeta[addonName] = meta
    _G.__addons[addonName] = { name = addonName, toc = tocPath, dir = dir, meta = meta, files = files }

    local ns = _G.__addonNS[addonName]
    if not ns then
        ns = {}
        _G.__addonNS[addonName] = ns
    end

    local missing = {}
    for _, relative in ipairs(files) do
        local path = dir .. "/" .. relative:gsub("\\", "/")
        local probe = io.open(path, "r")
        if probe then
            if relative:lower():sub(-4) == ".xml" then
                -- Minimal XML handling: frame templates are emulated by the
                -- stub CreateFrame/AttachTemplate implementations.
                probe:close()
            else
                probe:close()
                local chunk = assert(loadfile(path))
                chunk(addonName, ns)
            end
        else
            missing[#missing + 1] = relative
            _G.__missingTOCFiles[#_G.__missingTOCFiles + 1] = { addon = addonName, file = relative, path = path }
            if not options.quiet then
                print(string.format("[stub] warning: %s lists missing file %s (skipped)", addonName, relative))
            end
        end
    end

    if options.addonLoaded ~= false then
        FireEvent("ADDON_LOADED", addonName)
    end
    return ns, missing
end
_G.LoadTOC = LoadTOC

function ResetStubState()
    _G.__frames = {}
    _G.__framesByName = {}
    _G.__addons = {}
    _G.__addonNS = {}
    _G.__tocMeta = {}
    _G.__chatMessages = {}
    _G.__timers = {}
    _G.__tickers = {}
    _G.__cvars = {}
    _G.__navState = 0
    _G.__navStateAlphas = {}
    _G.__superTrackedSystem = false
    _G.__missingTOCFiles = {}
    _G.__testTime = 0
    _G.__macroSlots = {}
end

return {
    LoadTOC = LoadTOC,
    FireEvent = FireEvent,
    FireScript = FireScript,
    FlushTimers = FlushTimers,
    NewWidget = NewWidget,
    PermissiveNamespace = PermissiveNamespace,
}
