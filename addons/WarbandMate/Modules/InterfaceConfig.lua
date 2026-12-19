local addonName, ns = ...

local T = ns.T
local UI = ns.UI

-- Weak-key tables holding state for Blizzard-created frames and textures.
local hiddenState = setmetatable({}, { __mode = "k" })
local savedAlpha = setmetatable({}, { __mode = "k" })
local savedTexCoords = setmetatable({}, { __mode = "k" })
local savedBarColors = setmetatable({}, { __mode = "k" })
local healthTextOverlays = setmetatable({}, { __mode = "k" })
local resourceOverlayByFrame = setmetatable({}, { __mode = "k" })
local slotOverlays = setmetatable({}, { __mode = "k" })

local function GetGlobal(name)
    if type(name) == "string" and _G then
        return _G[name]
    end
    return nil
end

local function IsFrameObject(object)
    if object == nil then
        return false
    end
    local kind = type(object)
    return kind == "table" or kind == "userdata"
end

local function IsHideable(object)
    return IsFrameObject(object) and type(object.Hide) == "function"
end

local function ToNumber(value)
    if type(value) ~= "number" then
        return nil
    end
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if ok and secret then
            return nil
        end
    end
    return value
end

local function HideRegion(region)
    if not IsHideable(region) then
        return
    end
    if hiddenState[region] == nil then
        local shown = true
        if type(region.IsShown) == "function" then
            local ok, value = pcall(region.IsShown, region)
            if ok then
                shown = value and true or false
            end
        end
        hiddenState[region] = shown
    end
    pcall(region.Hide, region)
end

local function RestoreRegion(region)
    if not IsFrameObject(region) then
        return
    end
    local state = hiddenState[region]
    if state == nil then
        return
    end
    hiddenState[region] = nil
    if state and type(region.Show) == "function" then
        pcall(region.Show, region)
    elseif not state and type(region.Hide) == "function" then
        pcall(region.Hide, region)
    end
end

local function SetRememberedAlpha(region, alpha)
    if not IsFrameObject(region) or type(region.SetAlpha) ~= "function" then
        return
    end
    if savedAlpha[region] == nil then
        local original = 1
        if type(region.GetAlpha) == "function" then
            local ok, value = pcall(region.GetAlpha, region)
            if ok and type(value) == "number" then
                original = value
            end
        end
        savedAlpha[region] = original
    end
    pcall(region.SetAlpha, region, alpha)
end

local function RestoreRememberedAlpha(region)
    if not IsFrameObject(region) then
        return
    end
    local original = savedAlpha[region]
    if original == nil then
        return
    end
    savedAlpha[region] = nil
    if type(region.SetAlpha) == "function" then
        pcall(region.SetAlpha, region, original)
    end
end

local function SaveBarColor(bar)
    if not IsFrameObject(bar) or savedBarColors[bar] ~= nil then
        return
    end
    if type(bar.GetStatusBarColor) == "function" then
        local ok, r, g, b, a = pcall(bar.GetStatusBarColor, bar)
        if ok then
            savedBarColors[bar] = {
                tonumber(r) or 1,
                tonumber(g) or 1,
                tonumber(b) or 1,
                tonumber(a) or 1,
            }
            return
        end
    end
    savedBarColors[bar] = false
end

local function RestoreBarColor(bar)
    if not IsFrameObject(bar) then
        return
    end
    local state = savedBarColors[bar]
    if state == nil then
        return
    end
    savedBarColors[bar] = nil
    if type(state) == "table" and type(bar.SetStatusBarColor) == "function" then
        pcall(bar.SetStatusBarColor, bar, state[1], state[2], state[3], state[4])
    end
end

local function GetCVarValue(name)
    if C_CVar and type(C_CVar.GetCVar) == "function" then
        local ok, value = pcall(C_CVar.GetCVar, name)
        if ok then
            return value
        end
    end
    if type(GetCVar) == "function" then
        local ok, value = pcall(GetCVar, name)
        if ok then
            return value
        end
    end
    return nil
end

local function SetCVarValue(name, value)
    local text = tostring(value)
    if C_CVar and type(C_CVar.SetCVar) == "function" then
        local ok, result = pcall(C_CVar.SetCVar, name, text)
        if ok then
            return result ~= false
        end
    end
    if type(SetCVar) == "function" then
        local ok, result = pcall(SetCVar, name, text)
        if ok then
            return result ~= false
        end
    end
    return false
end

local FALLBACK_CLASS_COLORS = {
    WARRIOR = { 0.78, 0.61, 0.43 },
    PALADIN = { 0.96, 0.55, 0.73 },
    HUNTER = { 0.67, 0.83, 0.45 },
    ROGUE = { 1.00, 0.96, 0.41 },
    PRIEST = { 1.00, 1.00, 1.00 },
    DEATHKNIGHT = { 0.77, 0.12, 0.23 },
    SHAMAN = { 0.00, 0.44, 0.87 },
    MAGE = { 0.25, 0.78, 0.92 },
    WARLOCK = { 0.53, 0.53, 0.93 },
    MONK = { 0.00, 1.00, 0.59 },
    DRUID = { 1.00, 0.49, 0.04 },
    DEMONHUNTER = { 0.64, 0.19, 0.79 },
    EVOKER = { 0.20, 0.58, 0.50 },
}

local function GetUnitClassColor(unit)
    if not unit then
        return nil
    end
    if type(UnitExists) == "function" then
        local okExists, exists = pcall(UnitExists, unit)
        if okExists and not exists then
            return nil
        end
    end
    local classFile
    if type(UnitClassBase) == "function" then
        local ok, value = pcall(UnitClassBase, unit)
        if ok and type(value) == "string" then
            classFile = value
        end
    end
    if not classFile and type(UnitClass) == "function" then
        local ok, _, class = pcall(UnitClass, unit)
        if ok and type(class) == "string" then
            classFile = class
        end
    end
    if not classFile then
        return nil
    end
    local colors = RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if not colors then
        colors = FALLBACK_CLASS_COLORS[classFile]
    end
    if type(colors) ~= "table" then
        return nil
    end
    local r = colors.r or colors[1]
    local g = colors.g or colors[2]
    local b = colors.b or colors[3]
    if type(r) == "number" and type(g) == "number" and type(b) == "number" then
        return r, g, b
    end
    return nil
end

-- Action bar helpers ----------------------------------------------------------
local function IsSecretValue(value)
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if ok and secret then
            return true
        end
    end
    return false
end

local ACTION_BAR_GROUPS = {
    { prefix = "ActionButton", count = tonumber(GetGlobal("NUM_ACTIONBAR_BUTTONS")) or 12 },
    { prefix = "MultiBarBottomLeftButton", count = 12 },
    { prefix = "MultiBarBottomRightButton", count = 12 },
    { prefix = "MultiBarRightButton", count = 12 },
    { prefix = "MultiBarLeftButton", count = 12 },
    { prefix = "MultiBar5Button", count = 12 },
    { prefix = "MultiBar6Button", count = 12 },
    { prefix = "MultiBar7Button", count = 12 },
    { prefix = "MultiBar8Button", count = 12 },
    { prefix = "PetActionButton", count = tonumber(GetGlobal("NUM_PET_ACTION_SLOTS")) or 10 },
    { prefix = "StanceButton", count = tonumber(GetGlobal("NUM_STANCE_SLOTS"))
        or tonumber(GetGlobal("NUM_SHAPESHIFT_SLOTS")) or 10 },
}

local function ForEachActionButton(callback)
    if type(callback) ~= "function" then
        return
    end
    local seen = {}
    local function visit(button, name)
        if IsFrameObject(button) and not seen[button] then
            seen[button] = true
            callback(button, name)
        end
    end
    for _, group in ipairs(ACTION_BAR_GROUPS) do
        for index = 1, group.count or 0 do
            local name = group.prefix .. index
            visit(GetGlobal(name), name)
        end
    end
    visit(GetGlobal("ExtraActionButton1"), "ExtraActionButton1")
end

local actionBarShowCallbacks = setmetatable({}, { __mode = "k" })
local actionBarShowHooked = setmetatable({}, { __mode = "k" })

local function SetActionBarShowCallback(region, callback)
    if not IsHideable(region) then
        return
    end
    actionBarShowCallbacks[region] = callback
    if not actionBarShowHooked[region] and type(region.HookScript) == "function" then
        actionBarShowHooked[region] = true
        pcall(region.HookScript, region, "OnShow", function(showing)
            local current = showing or region
            local handler = actionBarShowCallbacks[current]
            if handler then
                handler(current)
            end
        end)
    end
end

local function ClearActionBarShowCallback(region)
    if region then
        actionBarShowCallbacks[region] = nil
    end
end

local actionBarMixinListeners = {}
local actionBarMixinHooked = {}

local function EnsureActionBarMixinListener(key, globalName, method)
    local list = actionBarMixinListeners[key]
    if not list then
        list = {}
        actionBarMixinListeners[key] = list
    end
    if not actionBarMixinHooked[key] then
        local mixin = GetGlobal(globalName)
        if type(mixin) == "table" and type(mixin[method]) == "function"
            and type(hooksecurefunc) == "function" then
            local ok = pcall(hooksecurefunc, mixin, method, function(...)
                local listeners = actionBarMixinListeners[key]
                if not listeners or #listeners == 0 then
                    return
                end
                local snapshot = {}
                for index = 1, #listeners do
                    snapshot[index] = listeners[index]
                end
                for index = 1, #snapshot do
                    pcall(snapshot[index], ...)
                end
            end)
            if ok then
                actionBarMixinHooked[key] = true
            end
        end
    end
end

local function AddActionBarMixinListener(key, globalName, method, listener)
    EnsureActionBarMixinListener(key, globalName, method)
    local list = actionBarMixinListeners[key]
    if not list then
        return function() end
    end
    list[#list + 1] = listener
    local removed = false
    return function()
        if removed then
            return
        end
        removed = true
        for index = #list, 1, -1 do
            if list[index] == listener then
                table.remove(list, index)
            end
        end
    end
end

local function GetActionBarButtonRegion(button, name, field, suffix)
    if not IsFrameObject(button) then
        return nil
    end
    local ok, region = pcall(function()
        return button[field]
    end)
    if ok and IsHideable(region) then
        return region
    end
    if name and suffix then
        region = GetGlobal(name .. suffix)
        if IsHideable(region) then
            return region
        end
    end
    return nil
end

local function CollectActionBarTextRegions(button, name, out, seen)
    seen = seen or {}
    local function add(region, role)
        if IsHideable(region) and not seen[region] then
            seen[region] = true
            out[#out + 1] = { region = region, role = role, button = button }
        end
    end
    add(GetActionBarButtonRegion(button, name, "HotKey", "HotKey"), "keybind")
    add(GetActionBarButtonRegion(button, name, "HotKeyText", "HotKeyText"), "keybind")
    add(GetActionBarButtonRegion(button, name, "Name", "Name"), "macro")
    add(GetActionBarButtonRegion(button, name, "MacroText", "MacroText"), "macro")
end

local function GetActionBarBorderTexture(button)
    if not IsFrameObject(button) then
        return nil
    end
    local ok, texture = pcall(function()
        return button.NormalTexture
    end)
    if ok and IsFrameObject(texture) then
        return texture
    end
    if type(button.GetNormalTexture) == "function" then
        ok, texture = pcall(button.GetNormalTexture, button)
        if ok and IsFrameObject(texture) then
            return texture
        end
    end
    return nil
end

local function GetActionBarIconTexture(button, name)
    if not IsFrameObject(button) then
        return nil
    end
    local ok, icon = pcall(function()
        return button.icon
    end)
    if ok and IsFrameObject(icon) then
        return icon
    end
    ok, icon = pcall(function()
        return button.Icon
    end)
    if ok and IsFrameObject(icon) then
        return icon
    end
    if not name and type(button.GetName) == "function" then
        local okName, value = pcall(button.GetName, button)
        if okName and type(value) == "string" then
            name = value
        end
    end
    if name then
        icon = GetGlobal(name .. "Icon")
        if IsFrameObject(icon) then
            return icon
        end
    end
    return nil
end

local function EscapePattern(text)
    return tostring(text or ""):gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
end

local function ShortenHotkeyText(text)
    if type(text) ~= "string" or text == "" then
        return text
    end
    if _G.RANGE_INDICATOR and text == _G.RANGE_INDICATOR then
        return text
    end
    local short = string.upper(text)
    for index = 1, 31 do
        local label = GetGlobal("KEY_BUTTON" .. index)
        if type(label) == "string" and label ~= "" then
            short = short:gsub(EscapePattern(string.upper(label)), "M" .. index)
        end
        short = short:gsub("MOUSE%s*BUTTON%s*" .. index, "M" .. index)
    end
    local wheelUp = GetGlobal("KEY_MOUSEWHEELUP")
    if type(wheelUp) ~= "string" or wheelUp == "" then
        wheelUp = "MOUSE WHEEL UP"
    end
    short = short:gsub(EscapePattern(string.upper(wheelUp)), "MWU")
    local wheelDown = GetGlobal("KEY_MOUSEWHEELDOWN")
    if type(wheelDown) ~= "string" or wheelDown == "" then
        wheelDown = "MOUSE WHEEL DOWN"
    end
    short = short:gsub(EscapePattern(string.upper(wheelDown)), "MWD")
    short = short:gsub("MOUSE%s*WHEEL%s*UP", "MWU")
    short = short:gsub("MOUSE%s*WHEEL%s*DOWN", "MWD")
    short = short:gsub("MOUSE%s*WHEEL", "MW")
    short = short:gsub("MOUSE%s*BUTTON", "M")
    short = short:gsub("MOUSEBUTTON", "M")
    short = short:gsub("BUTTON", "M")
    short = short:gsub("MOUSE", "M")
    short = short:gsub("SHIFT%s*%-%s*", "S")
    short = short:gsub("CTRL%s*%-%s*", "C")
    short = short:gsub("CONTROL%s*%-%s*", "C")
    short = short:gsub("ALT%s*%-%s*", "A")
    short = short:gsub("OPTION%s*%-%s*", "O")
    short = short:gsub("COMMAND%s*%-%s*", "CM")
    short = short:gsub("PAGE%s*UP", "PU")
    short = short:gsub("PAGE%s*DOWN", "PD")
    short = short:gsub("PAGEUP", "PU")
    short = short:gsub("PAGEDOWN", "PD")
    short = short:gsub("NUM%s*PAD%s*", "N")
    short = short:gsub("NUMPAD", "N")
    short = short:gsub("SPACEBAR", "SP")
    short = short:gsub("SPACE", "SP")
    short = short:gsub("BACKSPACE", "BS")
    short = short:gsub("DELETE", "DEL")
    short = short:gsub("INSERT", "INS")
    short = short:gsub("HOME", "HM")
    short = short:gsub("CAPSLOCK", "CAPS")
    short = short:gsub("%s+", "")
    return short
end

-- Unit frame helpers ----------------------------------------------------------
local UNIT_FRAME_DEFS = {
    { unit = "player", name = "PlayerFrame" },
    { unit = "target", name = "TargetFrame" },
    { unit = "focus", name = "FocusFrame" },
}

local function CollectPortraitRegions()
    local list = {}
    local seen = {}
    local function add(region)
        if IsHideable(region) and not seen[region] then
            seen[region] = true
            list[#list + 1] = region
        end
    end
    for _, def in ipairs(UNIT_FRAME_DEFS) do
        local frame = GetGlobal(def.name)
        if frame then
            add(frame.Portrait)
            add(frame.portrait)
            add(frame.PortraitContainer)
            add(frame.PortraitFrame)
            add(frame.portraitFrame)
            add(GetGlobal(def.name .. "Portrait"))
            add(GetGlobal(def.name .. "PortraitFrame"))
        end
    end
    return list
end

local function FindHealthBar(def)
    local frame = GetGlobal(def.name)
    if not frame then
        return nil
    end
    local bar = frame.healthbar or frame.HealthBar or frame.healthBar
    if not bar then
        bar = GetGlobal(def.name .. "HealthBar") or GetGlobal(def.name .. "Healthbar")
    end
    if IsFrameObject(bar) then
        return bar
    end
    return nil
end

-- Gear helpers ----------------------------------------------------------------
local function GetEquippedLink(slot, unit)
    if type(GetInventoryItemLink) ~= "function" then
        return nil
    end
    local ok, link = pcall(GetInventoryItemLink, unit or "player", slot)
    if ok and type(link) == "string" and link ~= "" and not IsSecretValue(link) then
        return link
    end
    return nil
end

local function GetItemInfoSafe(link)
    if type(link) ~= "string" or link == "" then
        return nil, nil
    end
    local getter
    if C_Item and type(C_Item.GetItemInfo) == "function" then
        getter = C_Item.GetItemInfo
    elseif type(GetItemInfo) == "function" then
        getter = GetItemInfo
    end
    if not getter then
        return nil, nil
    end
    local ok, name, _, _, level = pcall(getter, link)
    if not ok then
        return nil, nil
    end
    return type(name) == "string" and name or nil, type(level) == "number" and level or nil
end

local function GetSlotItemLevel(link)
    if type(link) ~= "string" or link == "" then
        return nil
    end
    if C_Item then
        if type(C_Item.GetCurrentItemLevel) == "function" then
            local ok, level = pcall(C_Item.GetCurrentItemLevel, link)
            if ok and type(level) == "number" then
                return level
            end
        end
        if type(C_Item.GetDetailedItemLevelInfo) == "function" then
            local ok, level = pcall(C_Item.GetDetailedItemLevelInfo, link)
            if ok and type(level) == "number" then
                return level
            end
        end
    end
    if type(GetDetailedItemLevelInfo) == "function" then
        local ok, level = pcall(GetDetailedItemLevelInfo, link)
        if ok and type(level) == "number" then
            return level
        end
    end
    return nil
end

local GEAR_PREVIEW_SLOTS = {
    { slot = 1, label = T("Head", "头部"), enchantable = true },
    { slot = 2, label = T("Neck", "颈部") },
    { slot = 3, label = T("Shoulder", "肩部"), enchantable = true },
    { slot = 15, label = T("Back", "背部") },
    { slot = 5, label = T("Chest", "胸部"), enchantable = true },
    { slot = 6, label = T("Waist", "腰部") },
    { slot = 7, label = T("Legs", "腿部"), enchantable = true },
    { slot = 8, label = T("Feet", "脚部"), enchantable = true },
    { slot = 9, label = T("Wrist", "腕部") },
    { slot = 10, label = T("Hands", "手部") },
    { slot = 11, label = T("Finger 1", "手指"), enchantable = true },
    { slot = 12, label = T("Finger 2", "手指"), enchantable = true },
    { slot = 13, label = T("Trinket 1", "饰品") },
    { slot = 14, label = T("Trinket 2", "饰品") },
    { slot = 16, label = T("Main Hand", "主手"), enchantable = true },
    { slot = 17, label = T("Off Hand", "副手") },
}

local GEAR_ENCHANT_ACTIVE_ATLAS = "Professions-ChatIcon-Quality-Tier3"
local GEAR_GEM_ACTIVE_ATLAS = "Professions-ChatIcon-Quality-Tier5"
local GEAR_STATUS_INACTIVE_ATLAS = "QuestBlob"

local function ParseItemLinkFields(itemLink)
    if type(itemLink) ~= "string" then
        return nil
    end
    local itemString = itemLink:match("item[%-?%d:]+")
    if not itemString then
        return nil
    end
    local fields = {}
    local start = 1
    while true do
        local separator = itemString:find(":", start, true)
        if separator then
            fields[#fields + 1] = itemString:sub(start, separator - 1)
            start = separator + 1
        else
            fields[#fields + 1] = itemString:sub(start)
            break
        end
    end
    return fields
end

local function GetGearEnchantState(itemLink)
    local fields = ParseItemLinkFields(itemLink)
    local enchantID = fields and fields[3]
    return enchantID ~= nil and enchantID ~= "" and enchantID ~= "0"
end

local function GetGearGemStates(itemLink)
    local itemInfo = type(itemLink) == "string" and (itemLink:match("item[%-?%d:]+") or itemLink) or nil
    if not itemInfo or not C_Item then
        return {}
    end
    local socketCount = 0
    if type(C_Item.GetItemNumSockets) == "function" then
        local ok, value = pcall(C_Item.GetItemNumSockets, itemInfo)
        socketCount = ok and (ToNumber(value) or 0) or 0
    end
    if socketCount <= 0 and type(C_Item.GetItemNumAddedSockets) == "function" then
        local ok, value = pcall(C_Item.GetItemNumAddedSockets, itemInfo)
        local added = ok and (ToNumber(value) or 0) or 0
        if added > 0 then
            socketCount = added
        end
    end
    if socketCount <= 0 then
        return {}
    end
    local states = {}
    for index = 1, math.floor(socketCount) do
        local hasGem = false
        if type(C_Item.GetItemGemID) == "function" then
            local ok, gemID = pcall(C_Item.GetItemGemID, itemInfo, index)
            local value = ok and ToNumber(gemID) or nil
            hasGem = value ~= nil and value > 0
        end
        states[index] = hasGem
    end
    return states
end

local function GetGearItemInfo(link)
    if type(link) ~= "string" or link == "" then
        return nil, 1, nil
    end
    local getter
    if C_Item and type(C_Item.GetItemInfo) == "function" then
        getter = C_Item.GetItemInfo
    elseif type(GetItemInfo) == "function" then
        getter = GetItemInfo
    end
    local name, quality, baseLevel
    if getter then
        local ok, itemName, _, itemQuality, itemLevel = pcall(getter, link)
        if ok then
            if type(itemName) == "string" and itemName ~= "" and not IsSecretValue(itemName) then
                name = itemName
            end
            quality = ToNumber(itemQuality)
            baseLevel = ToNumber(itemLevel)
        end
    end
    if not quality and type(link) == "string" then
        local prefixQuality = tonumber(link:match("|cnIQ(%d+):"))
        if prefixQuality then
            quality = prefixQuality
        end
    end
    if not name then
        local extracted = link:match("%[(.-)%]")
        if type(extracted) == "string" and extracted ~= "" then
            name = extracted
        end
    end
    return name or T("Unknown Item", "未知物品"), quality or 1, baseLevel
end

local function GetGearQualityColor(quality)
    local UI = ns.UI
    if UI and UI.Data and type(UI.Data.QualityColor) == "function" then
        local ok, color = pcall(UI.Data.QualityColor, quality)
        if ok and type(color) == "table" then
            return color
        end
    end
    return { 1, 1, 1 }
end

local function GetGearSlotItemLevel(unit, slot, link)
    if type(link) ~= "string" or link == "" then
        return nil
    end
    if unit == "player" and slot and ItemLocation
        and type(ItemLocation.CreateFromEquipmentSlot) == "function"
        and C_Item and type(C_Item.GetCurrentItemLevel) == "function" then
        local okLoc, location = pcall(ItemLocation.CreateFromEquipmentSlot, ItemLocation, slot)
        if not okLoc or not location then
            okLoc, location = pcall(ItemLocation.CreateFromEquipmentSlot, slot)
        end
        if okLoc and location then
            local exists = true
            if type(C_Item.DoesItemExist) == "function" then
                local okExists, value = pcall(C_Item.DoesItemExist, location)
                exists = (not okExists) or value == true
            end
            if exists then
                local okLevel, value = pcall(C_Item.GetCurrentItemLevel, location)
                local level = okLevel and ToNumber(value) or nil
                if level and level > 0 then
                    return math.floor(level + 0.5)
                end
            end
        end
    end
    if C_Item and type(C_Item.GetDetailedItemLevelInfo) == "function" then
        local ok, value = pcall(C_Item.GetDetailedItemLevelInfo, link)
        local level = ok and ToNumber(value) or nil
        if level and level > 0 then
            return math.floor(level + 0.5)
        end
    end
    if type(GetDetailedItemLevelInfo) == "function" then
        local ok, value = pcall(GetDetailedItemLevelInfo, link)
        local level = ok and ToNumber(value) or nil
        if level and level > 0 then
            return math.floor(level + 0.5)
        end
    end
    local _, _, baseLevel = GetGearItemInfo(link)
    if baseLevel and baseLevel > 0 then
        return math.floor(baseLevel + 0.5)
    end
    return nil
end

local function GetGearUnitNameSafe(unit)
    if type(UnitName) == "function" then
        local ok, name = pcall(UnitName, unit)
        if ok and type(name) == "string" and name ~= "" and not IsSecretValue(name) then
            return name
        end
    end
    return T("Unknown", "未知")
end

local function GetGearUnitClassInfo(unit)
    local localizedClass, classFile
    if type(UnitClass) == "function" then
        local ok, localized, file = pcall(UnitClass, unit)
        if ok then
            if type(localized) == "string" and localized ~= "" and not IsSecretValue(localized) then
                localizedClass = localized
            end
            if type(file) == "string" and file ~= "" and not IsSecretValue(file) then
                classFile = file
            end
        end
    end
    local UI = ns.UI
    local classInfo
    if classFile and UI and UI.Data and type(UI.Data.ClassInfo) == "function" then
        local ok, info = pcall(UI.Data.ClassInfo, classFile)
        if ok and type(info) == "table" then
            classInfo = info
        end
    end
    local color = classInfo and classInfo.color or { 1, 1, 1 }
    if not localizedClass or localizedClass == "" then
        localizedClass = classInfo and classInfo.name or ""
    end
    local icon = classInfo and classInfo.icon or "Interface\\Icons\\INV_Misc_QuestionMark"
    return localizedClass, classFile, color, icon
end

local function GetGearUnitSubtitle(unit, localizedClass)
    local level
    if type(UnitLevel) == "function" then
        local ok, value = pcall(UnitLevel, unit)
        level = ok and ToNumber(value) or nil
    end
    local parts = {}
    local specName
    if unit == "player" and type(GetSpecialization) == "function"
        and type(GetSpecializationInfo) == "function" then
        local okSpec, specIndex = pcall(GetSpecialization)
        specIndex = okSpec and ToNumber(specIndex) or nil
        if specIndex then
            local okInfo, _, name = pcall(GetSpecializationInfo, specIndex)
            if okInfo and type(name) == "string" and name ~= "" and not IsSecretValue(name) then
                specName = name
            end
        end
    end
    if specName and specName ~= "" then
        if localizedClass and localizedClass ~= "" then
            parts[#parts + 1] = specName .. " " .. localizedClass
        else
            parts[#parts + 1] = specName
        end
    elseif localizedClass and localizedClass ~= "" then
        parts[#parts + 1] = localizedClass
    end
    return table.concat(parts, " "), level and level > 0 and math.floor(level) or nil
end

local function GetGearUnitItemLevel(unit, rows)
    local value
    if unit == "player" and type(GetAverageItemLevel) == "function" then
        local ok, overall, equipped = pcall(GetAverageItemLevel)
        if ok then
            value = ToNumber(equipped) or ToNumber(overall)
        end
    elseif unit ~= "player" and C_PaperDollInfo
        and type(C_PaperDollInfo.GetInspectItemLevel) == "function" then
        local ok, level = pcall(C_PaperDollInfo.GetInspectItemLevel, unit)
        if ok then
            value = ToNumber(level)
        end
    end
    if (not value or value <= 0) and rows then
        local total, count = 0, 0
        for _, row in ipairs(rows) do
            local level = tonumber(row.itemLevel)
            if row.itemLink and level and level > 0 then
                total = total + level
                count = count + 1
            end
        end
        if count > 0 then
            value = total / count
        end
    end
    return value
end

local function BuildGearRowStatuses(slotDef, itemLink)
    local statuses = {}
    if not itemLink then
        return statuses
    end
    if slotDef.enchantable then
        local active = GetGearEnchantState(itemLink)
        statuses[#statuses + 1] = {
            kind = "enchant",
            active = active,
            atlas = active and GEAR_ENCHANT_ACTIVE_ATLAS or GEAR_STATUS_INACTIVE_ATLAS,
            tooltip = active and T("Enchanted", "已附魔") or T("No enchant", "未附魔"),
        }
    end
    local gems = GetGearGemStates(itemLink)
    for index, hasGem in ipairs(gems) do
        statuses[#statuses + 1] = {
            kind = "gem",
            active = hasGem,
            socketIndex = index,
            atlas = hasGem and GEAR_GEM_ACTIVE_ATLAS or GEAR_STATUS_INACTIVE_ATLAS,
            tooltip = hasGem and T("Socketed", "已镶嵌") or T("Empty socket", "空插槽"),
        }
    end
    return statuses
end

local function BuildGearPreviewData(unit, isInspect, opts)
    opts = opts or {}
    local name = GetGearUnitNameSafe(unit)
    local localizedClass, _, classColor, classIcon = GetGearUnitClassInfo(unit)
    local rows = {}
    for _, def in ipairs(GEAR_PREVIEW_SLOTS) do
        local link = GetEquippedLink(def.slot, unit)
        local row = {
            slotID = def.slot,
            slotLabel = def.label,
            unit = unit,
            itemLink = link,
        }
        if link then
            local itemName, quality = GetGearItemInfo(link)
            local itemLevel = GetGearSlotItemLevel(unit, def.slot, link)
            row.empty = false
            row.itemName = itemName
            row.quality = quality
            row.itemColor = GetGearQualityColor(quality)
            row.itemLevel = itemLevel
            row.levelText = (opts.showItemLevel ~= false and itemLevel)
                and string.format("%d", math.floor(itemLevel + 0.5)) or ""
            if itemLevel and UI and UI.ItemLevel then
                local r, g, b = UI.ItemLevel.GetColor(link, itemLevel, quality)
                row.levelColor = { r, g, b }
            else
                row.levelColor = "value"
            end
            row.statuses = opts.showStatusIcons ~= false
                and BuildGearRowStatuses(def, link) or {}
            if isInspect and opts.showOwnComparison then
                local ownLink = GetEquippedLink(def.slot, "player")
                local ownLevel = ownLink and GetGearSlotItemLevel("player", def.slot, ownLink) or nil
                if ownLevel then
                    local colorKey = "value"
                    if itemLevel and itemLevel > 0 then
                        if ownLevel > itemLevel then
                            colorKey = "good"
                        elseif ownLevel < itemLevel then
                            colorKey = "bad"
                        end
                    end
                    row.compare = {
                        text = string.format("%s %d", T("Self", "自身"), math.floor(ownLevel + 0.5)),
                        color = colorKey,
                    }
                end
            end
        else
            row.empty = true
            row.statuses = {}
        end
        rows[#rows + 1] = row
    end
    local itemLevel = GetGearUnitItemLevel(unit, rows)
    local subtitle, level = GetGearUnitSubtitle(unit, localizedClass)
    local header = {
        name = name,
        subtitle = subtitle,
        levelText = level and string.format("%d", level) or "",
        levelColor = "accent",
        nameColor = classColor,
        subtitleColor = classColor,
        accentColor = classColor,
        portraitUnit = unit,
        portraitIcon = classIcon,
        itemLevelColor = "accent",
        itemLevelText = (opts.showItemLevel ~= false and itemLevel)
            and string.format("%.1f", itemLevel) or "",
    }
    return header, rows
end

local function FrameIsVisible(frame)
    if not IsFrameObject(frame) then
        return false
    end
    if type(frame.IsVisible) == "function" then
        local ok, value = pcall(frame.IsVisible, frame)
        if ok and not IsSecretValue(value) then
            return value and true or false
        end
    end
    if type(frame.IsShown) == "function" then
        local ok, value = pcall(frame.IsShown, frame)
        if ok and not IsSecretValue(value) then
            return value and true or false
        end
    end
    return false
end

local lastGearPreviewMode = "player"
local gearPreviewPanel = nil
local gearPreviewRefreshHook = nil
local gearPreviewHookedFrames = setmetatable({}, { __mode = "k" })

local function GetInspectGearUnit()
    local inspectFrame = GetGlobal("InspectFrame")
    local inspectPaper = GetGlobal("InspectPaperDollFrame")
    if not IsFrameObject(inspectFrame) or not FrameIsVisible(inspectFrame) then
        return nil
    end
    if IsFrameObject(inspectPaper) and not FrameIsVisible(inspectPaper) then
        return nil
    end
    local unit = inspectFrame.unit
    if type(unit) ~= "string" or unit == "" or IsSecretValue(unit) then
        return nil
    end
    if type(UnitExists) == "function" then
        local ok, exists = pcall(UnitExists, unit)
        if ok and not IsSecretValue(exists) and exists == false then
            return nil
        end
    end
    return unit
end

local function GetGearPreviewContext()
    local characterFrame = GetGlobal("CharacterFrame")
    local paperDoll = GetGlobal("PaperDollFrame")
    local inspectFrame = GetGlobal("InspectFrame")
    local inspectPaper = GetGlobal("InspectPaperDollFrame")
    local inspectUnit = GetInspectGearUnit()
    local inspectAvailable = inspectUnit ~= nil
    local playerAvailable = IsFrameObject(characterFrame) and FrameIsVisible(characterFrame)
        and (not IsFrameObject(paperDoll) or FrameIsVisible(paperDoll))
    local mode
    if lastGearPreviewMode == "inspect" and inspectAvailable then
        mode = "inspect"
    elseif playerAvailable then
        mode = "player"
    elseif inspectAvailable then
        mode = "inspect"
    end
    if not mode then
        return nil
    end
    if mode == "inspect" then
        local anchor = IsFrameObject(inspectPaper) and inspectPaper or inspectFrame
        return {
            mode = mode,
            unit = inspectUnit,
            isInspect = true,
            anchor = anchor,
        }
    end
    local anchor = IsFrameObject(paperDoll) and paperDoll or characterFrame
    return {
        mode = mode,
        unit = "player",
        isInspect = false,
        anchor = anchor,
    }
end

local function EnsureGearPreviewPanel()
    if gearPreviewPanel then
        return gearPreviewPanel
    end
    local UI = ns.UI
    if not UI or type(UI.CreateGearPreviewPanel) ~= "function" then
        return nil
    end
    local ok, panel = pcall(UI.CreateGearPreviewPanel, UI, UIParent, {
        name = "WarbandMateGearPreviewPanel",
    })
    if ok and panel then
        gearPreviewPanel = panel
        return panel
    end
    return nil
end

local function HookGearPreviewFrame(frame, mode)
    if not IsFrameObject(frame) or gearPreviewHookedFrames[frame] then
        return
    end
    if type(frame.HookScript) ~= "function" then
        return
    end
    gearPreviewHookedFrames[frame] = true
    local function notify()
        if gearPreviewRefreshHook then
            gearPreviewRefreshHook()
        end
    end
    pcall(frame.HookScript, frame, "OnShow", function()
        if mode then
            lastGearPreviewMode = mode
        end
        notify()
    end)
    pcall(frame.HookScript, frame, "OnHide", notify)
    pcall(frame.HookScript, frame, "OnSizeChanged", notify)
end

local function HookGearPreviewFrames()
    HookGearPreviewFrame(GetGlobal("CharacterFrame"), "player")
    HookGearPreviewFrame(GetGlobal("PaperDollFrame"), "player")
    HookGearPreviewFrame(GetGlobal("InspectFrame"), "inspect")
    HookGearPreviewFrame(GetGlobal("InspectPaperDollFrame"), "inspect")
end

local function HideGearPreviewTooltip(owner)
    local tooltip = GetGlobal("GameTooltip")
    if not tooltip then
        return
    end
    if owner and type(tooltip.IsOwned) == "function" then
        local ok, owned = pcall(tooltip.IsOwned, tooltip, owner)
        if ok and not owned then
            return
        end
    end
    if type(tooltip.Hide) == "function" then
        pcall(tooltip.Hide, tooltip)
    end
end

local SLOT_FRAME_SUFFIXES = {
    { suffix = "HeadSlot", slot = 1 },
    { suffix = "NeckSlot", slot = 2 },
    { suffix = "ShoulderSlot", slot = 3 },
    { suffix = "BackSlot", slot = 15 },
    { suffix = "ChestSlot", slot = 5 },
    { suffix = "WristSlot", slot = 9 },
    { suffix = "HandsSlot", slot = 10 },
    { suffix = "WaistSlot", slot = 6 },
    { suffix = "LegsSlot", slot = 7 },
    { suffix = "FeetSlot", slot = 8 },
    { suffix = "Finger0Slot", slot = 11 },
    { suffix = "Finger1Slot", slot = 12 },
    { suffix = "Trinket0Slot", slot = 13 },
    { suffix = "Trinket1Slot", slot = 14 },
    { suffix = "MainHandSlot", slot = 16 },
    { suffix = "SecondaryHandSlot", slot = 17 },
    { suffix = "OffHandSlot", slot = 17 },
    { suffix = "RangedSlot", slot = 19 },
}

local SLOT_FRAME_DEFS = {}
local function AddSlotFrameDefs(prefix)
    for _, item in ipairs(SLOT_FRAME_SUFFIXES) do
        SLOT_FRAME_DEFS[#SLOT_FRAME_DEFS + 1] = {
            frame = prefix .. item.suffix,
            prefix = prefix,
            slot = item.slot,
        }
    end
end
AddSlotFrameDefs("Character")
AddSlotFrameDefs("Inspect")

local slotOverlayRefreshHook = nil
local slotOverlayOptions = { position = "topCenter", fontSize = 13 }

local function GetSlotOverlayUnit(prefix)
    if prefix == "Character" then
        return "player"
    end
    return GetInspectGearUnit()
end

local function UpdateSlotOverlays(options)
    if not UI or not UI.ItemLevel then
        return
    end
    if UI.ItemLevel.InCombat() then
        return
    end
    options = options or slotOverlayOptions
    local position = options.position or "topCenter"
    for _, def in ipairs(SLOT_FRAME_DEFS) do
        local button = GetGlobal(def.frame)
        if button and type(button.CreateFontString) == "function" then
            local text = slotOverlays[button]
            if not text then
                if UI.ItemLevel.CreateBadge then
                    local ok, badge = pcall(UI.ItemLevel.CreateBadge, button)
                    if ok and badge then
                        text = badge
                        slotOverlays[button] = text
                    end
                end
            end
            if text then
                local unit = GetSlotOverlayUnit(def.prefix)
                local link = unit and GetEquippedLink(def.slot, unit) or nil
                local level = nil
                if link then
                    level = GetGearSlotItemLevel(unit, def.slot, link)
                end
                if level and level > 0 then
                    if UI.ItemLevel.UpdateBadge then
                        pcall(UI.ItemLevel.UpdateBadge, text, button, level, link, nil, {
                            position = position,
                            fontSize = options.fontSize,
                        })
                    else
                        pcall(text.SetText, text, tostring(math.floor(level + 0.5)))
                        pcall(text.Show, text)
                    end
                else
                    if UI.ItemLevel.HideBadge then
                        pcall(UI.ItemLevel.HideBadge, text)
                    else
                        pcall(text.SetText, text, "")
                        pcall(text.Hide, text)
                    end
                end
            end
        end
    end
end

local function SyncItemOverlay(ctx)
    if not UI or not UI.ItemLevel or not UI.ItemLevel.ConfigureOverlay then
        return
    end
    UI.ItemLevel.ConfigureOverlay({
        enabled = true,
        position = ctx:GetOption("position") or "topCenter",
        fontSize = ToNumber(ctx:GetOption("fontSize")) or 13,
        showBags = ctx:GetOption("showBags") ~= false,
        showBank = ctx:GetOption("showBank") ~= false,
        showMerchant = ctx:GetOption("showMerchant") ~= false,
        showAuction = ctx:GetOption("showAuction") ~= false,
        showOther = ctx:GetOption("showOther") ~= false,
        showFlyout = ctx:GetOption("showFlyout") ~= false,
    })
end

-- Module: actionbars ----------------------------------------------------------
local actionBarArtLive = nil
local actionBarCropLive = nil
local actionBarTextLive = nil
local actionBarTextStyleLive = nil

WarbandMateAPI:DefineModule({
    id = "actionbars",
    api = 1,
    title = T("Action Bars", "动作条"),
    description = T("Declutter action bars: hide artwork, borders and text, crop icons, style labels and highlight out-of-range buttons.",
        "整理动作条：隐藏装饰、边框与文字，裁剪图标，调整文字样式并高亮超出射程的按钮。"),
    category = "interface",
    group = "actionbars",
    order = 20,
    keywords = { "actionbars", "action bars", "动作条", "buttons", "icons", "keybind", "macro", "range",
        "按键", "图标", "射程", "边框" },
    owns = { "MainMenuBar", "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
        "MultiBarLeftButton", "MultiBarRightButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button",
        "MultiBar8Button", "PetActionButton", "StanceButton" },
    features = {
        {
            id = "actionbars.hideArt",
            name = T("Hide action bar art", "隐藏动作条装饰"),
            description = T("Hides the main action bar background artwork, end caps and page number.",
                "隐藏主动作条背景装饰、两端装饰和页码。"),
            group = T("Appearance", "外观"),
            order = 10,
            default = true,
            keywords = { "art", "background", "endcap", "page", "装饰", "背景", "页码" },
            options = {
                {
                    key = "hideBackground",
                    type = "boolean",
                    default = true,
                    name = T("Hide background art", "隐藏背景装饰"),
                    description = T("Hides the main action bar background texture.", "隐藏主动作条背景纹理。"),
                    keywords = { "background", "art", "背景", "装饰" },
                },
                {
                    key = "hideEndCaps",
                    type = "boolean",
                    default = true,
                    name = T("Hide end caps", "隐藏两端装饰"),
                    description = T("Hides the gryphon and end-cap artwork on both ends of the main bar.",
                        "隐藏主动作条两端的装饰。"),
                    keywords = { "endcap", "gryphon", "art", "两端", "装饰" },
                },
                {
                    key = "hidePageNumber",
                    type = "boolean",
                    default = true,
                    name = T("Hide page number", "隐藏页码"),
                    description = T("Hides the action bar page number text.", "隐藏动作条页码文字。"),
                    keywords = { "page", "number", "页码" },
                },
            },
            activate = function(ctx)
                local active = true
                local options = {
                    background = ctx:GetOption("hideBackground") ~= false,
                    endcaps = ctx:GetOption("hideEndCaps") ~= false,
                    pageNumber = ctx:GetOption("hidePageNumber") ~= false,
                }
                local managed = {}
                local function getArtTargets()
                    local targets = {}
                    local seen = {}
                    local function add(region, group)
                        if IsHideable(region) and not seen[region] then
                            seen[region] = true
                            targets[#targets + 1] = { region = region, group = group }
                        end
                    end
                    for _, name in ipairs({ "MainMenuBarArtFrameBackground", "MainMenuBarBackground" }) do
                        add(GetGlobal(name), "background")
                    end
                    for _, name in ipairs({
                        "MainMenuBarLeftEndCap",
                        "MainMenuBarRightEndCap",
                        "MainMenuBarArtFrameLeftEndCap",
                        "MainMenuBarArtFrameRightEndCap",
                    }) do
                        add(GetGlobal(name), "endcaps")
                    end
                    for _, name in ipairs({
                        "MainMenuBarPageNumber",
                        "ActionBarUpButton",
                        "ActionBarDownButton",
                    }) do
                        add(GetGlobal(name), "pageNumber")
                    end
                    local artFrames = { GetGlobal("MainMenuBarArtFrame"), GetGlobal("MainActionBar") }
                    for _, art in ipairs(artFrames) do
                        if IsFrameObject(art) then
                            local fields = {
                                { "Background", "background" },
                                { "background", "background" },
                                { "LeftEndCap", "endcaps" },
                                { "RightEndCap", "endcaps" },
                                { "leftEndCap", "endcaps" },
                                { "rightEndCap", "endcaps" },
                                { "PageNumber", "pageNumber" },
                                { "pageNumber", "pageNumber" },
                                { "ActionBarPageNumber", "pageNumber" },
                            }
                            for _, def in ipairs(fields) do
                                local ok, region = pcall(function()
                                    return art[def[1]]
                                end)
                                if ok then
                                    add(region, def[2])
                                end
                            end
                        end
                    end
                    return targets
                end
                local function applyRegion(entry)
                    local region, group = entry.region, entry.group
                    if not IsHideable(region) then
                        return
                    end
                    if options[group] then
                        managed[region] = true
                        HideRegion(region)
                        SetActionBarShowCallback(region, function(showing)
                            if active and options[group] and IsHideable(showing) then
                                HideRegion(showing)
                            end
                        end)
                    elseif managed[region] then
                        managed[region] = nil
                        ClearActionBarShowCallback(region)
                        RestoreRegion(region)
                    end
                end
                local function applyAll()
                    if not active then
                        return
                    end
                    for _, entry in ipairs(getArtTargets()) do
                        applyRegion(entry)
                    end
                    for _, art in ipairs({ GetGlobal("MainMenuBarArtFrame"), GetGlobal("MainActionBar") }) do
                        if IsFrameObject(art) then
                            SetActionBarShowCallback(art, function()
                                if active then
                                    for _, entry in ipairs(getArtTargets()) do
                                        applyRegion(entry)
                                    end
                                end
                            end)
                        end
                    end
                end
                local live = {
                    active = true,
                    setOption = function(key, value)
                        options[key] = value ~= false
                        applyAll()
                    end,
                }
                actionBarArtLive = live
                applyAll()
                local events = { "PLAYER_ENTERING_WORLD", "ACTIONBAR_PAGE_CHANGED", "PLAYER_REGEN_ENABLED" }
                for _, event in ipairs(events) do
                    ctx:RegisterEvent(event, function()
                        if active then
                            applyAll()
                        end
                    end)
                end
                ctx:AddCleanup(function()
                    active = false
                    live.active = false
                    ClearActionBarShowCallback(GetGlobal("MainMenuBarArtFrame"))
                    ClearActionBarShowCallback(GetGlobal("MainActionBar"))
                    for region in pairs(managed) do
                        ClearActionBarShowCallback(region)
                        RestoreRegion(region)
                    end
                    managed = {}
                    if actionBarArtLive == live then
                        actionBarArtLive = nil
                    end
                end)
            end,
            applyOption = function(ctx, key, value)
                if not actionBarArtLive or not actionBarArtLive.active then
                    return
                end
                if key == "hideBackground" then
                    actionBarArtLive.setOption("background", value)
                elseif key == "hideEndCaps" then
                    actionBarArtLive.setOption("endcaps", value)
                elseif key == "hidePageNumber" then
                    actionBarArtLive.setOption("pageNumber", value)
                end
            end,
        },
        {
            id = "actionbars.hideBorders",
            name = T("Hide action button borders", "隐藏动作按钮边框"),
            description = T("Hides the default border texture around action buttons.", "隐藏动作按钮周围的默认边框。"),
            group = T("Appearance", "外观"),
            order = 20,
            default = true,
            keywords = { "border", "frame", "边框", "按钮" },
            activate = function(ctx)
                local active = true
                local saved = setmetatable({}, { __mode = "k" })
                local function applyButton(button)
                    local texture = GetActionBarBorderTexture(button)
                    if not IsFrameObject(texture) then
                        return
                    end
                    if saved[texture] == nil then
                        local alpha = 1
                        if type(texture.GetAlpha) == "function" then
                            local ok, value = pcall(texture.GetAlpha, texture)
                            if ok and type(value) == "number" then
                                alpha = value
                            end
                        end
                        local shown = true
                        if type(texture.IsShown) == "function" then
                            local ok, value = pcall(texture.IsShown, texture)
                            if ok then
                                shown = value and true or false
                            end
                        end
                        saved[texture] = { alpha = alpha, shown = shown }
                    end
                    if type(texture.SetAlpha) == "function" then
                        pcall(texture.SetAlpha, texture, 0)
                    end
                    if type(texture.Hide) == "function" then
                        pcall(texture.Hide, texture)
                    end
                    SetActionBarShowCallback(texture, function(showing)
                        if active and IsFrameObject(showing) then
                            if type(showing.SetAlpha) == "function" then
                                pcall(showing.SetAlpha, showing, 0)
                            end
                            if type(showing.Hide) == "function" then
                                pcall(showing.Hide, showing)
                            end
                        end
                    end)
                end
                local function applyAll()
                    if active then
                        ForEachActionButton(function(button)
                            applyButton(button)
                        end)
                    end
                end
                applyAll()
                local removeMixin = AddActionBarMixinListener("UpdateButtonArt", "BaseActionButtonMixin", "UpdateButtonArt",
                    function(button)
                        if active then
                            applyButton(button)
                        end
                    end)
                local events = { "PLAYER_ENTERING_WORLD", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED",
                    "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_REGEN_ENABLED" }
                for _, event in ipairs(events) do
                    ctx:RegisterEvent(event, function()
                        if active then
                            applyAll()
                        end
                    end)
                end
                ctx:AddCleanup(function()
                    active = false
                    removeMixin()
                    for texture, state in pairs(saved) do
                        ClearActionBarShowCallback(texture)
                        if type(texture.SetAlpha) == "function" then
                            pcall(texture.SetAlpha, texture, state.alpha)
                        end
                        if state.shown and type(texture.Show) == "function" then
                            pcall(texture.Show, texture)
                        elseif not state.shown and type(texture.Hide) == "function" then
                            pcall(texture.Hide, texture)
                        end
                    end
                    saved = setmetatable({}, { __mode = "k" })
                end)
            end,
        },
        {
            id = "actionbars.cropIcons",
            name = T("Crop action button icons", "裁剪动作按钮图标"),
            description = T("Trims the outer edge of action button icons for a cleaner look.",
                "裁剪动作按钮图标边缘，让界面更整洁。"),
            group = T("Appearance", "外观"),
            order = 30,
            default = true,
            keywords = { "crop", "icon", "zoom", "图标", "裁剪" },
            options = {
                {
                    key = "cropInset",
                    type = "slider",
                    default = 0.10,
                    min = 0.02,
                    max = 0.20,
                    step = 0.01,
                    name = T("Crop amount", "裁剪幅度"),
                    description = T("How much of each icon edge is trimmed; higher values zoom in more.",
                        "裁剪图标边缘的幅度；数值越大，图标放大越明显。"),
                    formatter = function(value)
                        return string.format("%.0f%%", (tonumber(value) or 0) * 100)
                    end,
                    keywords = { "crop", "inset", "zoom", "裁剪", "边距" },
                },
            },
            activate = function(ctx)
                local active = true
                local inset = ToNumber(ctx:GetOption("cropInset")) or 0.10
                if inset < 0.02 then
                    inset = 0.02
                elseif inset > 0.20 then
                    inset = 0.20
                end
                local saved = setmetatable({}, { __mode = "k" })
                local touched = {}
                local function setIconInset(icon, value)
                    if IsFrameObject(icon) and type(icon.SetTexCoord) == "function" then
                        pcall(icon.SetTexCoord, icon, value, 1 - value, value, 1 - value)
                    end
                end
                local function applyIcon(icon)
                    if not IsFrameObject(icon) or type(icon.SetTexCoord) ~= "function" then
                        return
                    end
                    if saved[icon] == nil then
                        local coords
                        if type(icon.GetTexCoord) == "function" then
                            local ok, left, right, top, bottom = pcall(icon.GetTexCoord, icon)
                            if ok and type(left) == "number" and type(right) == "number"
                                and type(top) == "number" and type(bottom) == "number" then
                                coords = { left, right, top, bottom }
                            end
                        end
                        saved[icon] = coords or { 0, 1, 0, 1 }
                        touched[#touched + 1] = icon
                    end
                    setIconInset(icon, inset)
                end
                local function applyAll()
                    if active then
                        ForEachActionButton(function(button, name)
                            local icon = GetActionBarIconTexture(button, name)
                            if icon then
                                applyIcon(icon)
                            end
                        end)
                    end
                end
                applyAll()
                local live = {
                    active = true,
                    applyInset = function(value)
                        inset = value
                        for index = 1, #touched do
                            setIconInset(touched[index], inset)
                        end
                        applyAll()
                    end,
                }
                actionBarCropLive = live
                local removeMixin = AddActionBarMixinListener("UpdateButtonArt", "BaseActionButtonMixin", "UpdateButtonArt",
                    function(button)
                        if not active then
                            return
                        end
                        local name
                        if type(button.GetName) == "function" then
                            local ok, value = pcall(button.GetName, button)
                            if ok and type(value) == "string" then
                                name = value
                            end
                        end
                        local icon = GetActionBarIconTexture(button, name)
                        if icon then
                            applyIcon(icon)
                        end
                    end)
                local events = { "PLAYER_ENTERING_WORLD", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED",
                    "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_REGEN_ENABLED" }
                for _, event in ipairs(events) do
                    ctx:RegisterEvent(event, function()
                        if active then
                            applyAll()
                        end
                    end)
                end
                ctx:AddCleanup(function()
                    active = false
                    live.active = false
                    removeMixin()
                    for index = #touched, 1, -1 do
                        local icon = touched[index]
                        local coords = saved[icon]
                        if coords and IsFrameObject(icon) and type(icon.SetTexCoord) == "function" then
                            pcall(icon.SetTexCoord, icon, coords[1], coords[2], coords[3], coords[4])
                        end
                        saved[icon] = nil
                    end
                    touched = {}
                    if actionBarCropLive == live then
                        actionBarCropLive = nil
                    end
                end)
            end,
            applyOption = function(ctx, key, value)
                if key ~= "cropInset" or not actionBarCropLive or not actionBarCropLive.active then
                    return
                end
                local inset = ToNumber(value) or 0.10
                if inset < 0.02 then
                    inset = 0.02
                elseif inset > 0.20 then
                    inset = 0.20
                end
                actionBarCropLive.applyInset(inset)
            end,
        },
        {
            id = "actionbars.hideAssistedRotation",
            name = T("Hide assisted rotation highlight", "隐藏辅助战斗高亮"),
            description = T("Hides the assisted combat rotation glow and overlay on action buttons.",
                "隐藏动作按钮上的辅助战斗高亮和叠加效果。"),
            group = T("Appearance", "外观"),
            order = 40,
            default = true,
            keywords = { "assisted", "rotation", "highlight", "辅助", "高亮" },
            activate = function(ctx)
                local active = true
                local saved = setmetatable({}, { __mode = "k" })
                local function applyFrame(frame)
                    if not IsFrameObject(frame) then
                        return
                    end
                    if saved[frame] == nil then
                        local alpha = 1
                        if type(frame.GetAlpha) == "function" then
                            local ok, value = pcall(frame.GetAlpha, frame)
                            if ok and type(value) == "number" then
                                alpha = value
                            end
                        end
                        saved[frame] = alpha
                    end
                    if type(frame.SetAlpha) == "function" then
                        pcall(frame.SetAlpha, frame, 0)
                    end
                    SetActionBarShowCallback(frame, function(showing)
                        if active and IsFrameObject(showing) and type(showing.SetAlpha) == "function" then
                            pcall(showing.SetAlpha, showing, 0)
                        end
                    end)
                end
                local function applyButton(button)
                    if not IsFrameObject(button) then
                        return
                    end
                    local ok, frame = pcall(function()
                        return button.AssistedCombatRotationFrame
                    end)
                    if ok then
                        applyFrame(frame)
                    end
                end
                local function applyAll()
                    if active then
                        ForEachActionButton(function(button)
                            applyButton(button)
                        end)
                    end
                end
                applyAll()
                local owner = {}
                local eventRegistry = _G.EventRegistry
                if type(eventRegistry) == "table" and type(eventRegistry.RegisterCallback) == "function" then
                    pcall(eventRegistry.RegisterCallback, eventRegistry,
                        "ActionButton.OnAssistedCombatRotationFrameChanged",
                        function(_, button)
                            if active then
                                applyButton(button)
                            end
                        end, owner)
                end
                local events = { "PLAYER_ENTERING_WORLD", "ACTIONBAR_SLOT_CHANGED",
                    "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_REGEN_ENABLED" }
                for _, event in ipairs(events) do
                    ctx:RegisterEvent(event, function()
                        if active then
                            applyAll()
                        end
                    end)
                end
                ctx:AddCleanup(function()
                    active = false
                    if type(eventRegistry) == "table" and type(eventRegistry.UnregisterCallback) == "function" then
                        pcall(eventRegistry.UnregisterCallback, eventRegistry,
                            "ActionButton.OnAssistedCombatRotationFrameChanged", owner)
                    end
                    for frame, original in pairs(saved) do
                        ClearActionBarShowCallback(frame)
                        if IsFrameObject(frame) and type(frame.SetAlpha) == "function" then
                            pcall(frame.SetAlpha, frame, original)
                        end
                    end
                    saved = setmetatable({}, { __mode = "k" })
                end)
            end,
        },
        {
            id = "actionbars.hideText",
            name = T("Hide keybind and macro text", "隐藏按键与宏文字"),
            description = T("Hides keybind labels and macro names on action buttons.",
                "隐藏动作按钮上的按键标签、宏名称与文字。"),
            group = T("Text", "文字"),
            order = 50,
            default = true,
            keywords = { "text", "keybind", "macro", "hotkey", "文字", "按键", "宏" },
            options = {
                {
                    key = "hideKeybinds",
                    type = "boolean",
                    default = true,
                    name = T("Hide keybind labels", "隐藏按键文字"),
                    description = T("Hides keybind labels while this option is on.", "开启时隐藏按键绑定文字。"),
                    keywords = { "keybind", "hotkey", "按键", "快捷键" },
                },
                {
                    key = "hideMacroNames",
                    type = "boolean",
                    default = true,
                    name = T("Hide macro names and text", "隐藏宏名称与文字"),
                    description = T("Hides macro names and macro text on action buttons.", "隐藏动作按钮上的宏名称和宏说明。"),
                    keywords = { "macro", "name", "宏", "名称" },
                },
            },
            activate = function(ctx)
                local active = true
                local options = {
                    keybind = ctx:GetOption("hideKeybinds") ~= false,
                    macro = ctx:GetOption("hideMacroNames") ~= false,
                }
                local entries = {}
                local byRegion = {}
                local function ensureRegion(region, role, button)
                    if not IsHideable(region) then
                        return nil
                    end
                    local item = byRegion[region]
                    if not item then
                        item = { region = region, role = role, button = button, managed = false }
                        byRegion[region] = item
                        entries[#entries + 1] = item
                    end
                    return item
                end
                local function applyItem(item)
                    local region = item.region
                    if not IsHideable(region) then
                        return
                    end
                    if options[item.role] then
                        item.managed = true
                        HideRegion(region)
                        SetActionBarShowCallback(region, function(showing)
                            if active and options[item.role] and IsHideable(showing) then
                                HideRegion(showing)
                            end
                        end)
                    else
                        ClearActionBarShowCallback(region)
                        if item.managed then
                            item.managed = false
                            RestoreRegion(region)
                        end
                    end
                end
                local function getButtonName(button)
                    if type(button.GetName) == "function" then
                        local ok, value = pcall(button.GetName, button)
                        if ok and type(value) == "string" then
                            return value
                        end
                    end
                    return nil
                end
                local function applyButton(button, name)
                    local found = {}
                    CollectActionBarTextRegions(button, name or getButtonName(button), found, {})
                    for _, data in ipairs(found) do
                        local item = ensureRegion(data.region, data.role, button)
                        if item then
                            applyItem(item)
                        end
                    end
                end
                local function refreshAll()
                    if not active then
                        return
                    end
                    ForEachActionButton(function(button, name)
                        applyButton(button, name)
                    end)
                    for _, item in ipairs(entries) do
                        applyItem(item)
                    end
                end
                refreshAll()
                local live = {
                    active = true,
                    setOption = function(role, enabled)
                        options[role] = enabled
                        refreshAll()
                    end,
                }
                actionBarTextLive = live
                local removeHotkey = AddActionBarMixinListener("UpdateHotkeys", "ActionBarActionButtonMixin", "UpdateHotkeys",
                    function(button)
                        if active then
                            applyButton(button)
                        end
                    end)
                local removeArt = AddActionBarMixinListener("UpdateButtonArt", "BaseActionButtonMixin", "UpdateButtonArt",
                    function(button)
                        if active then
                            applyButton(button)
                        end
                    end)
                local events = { "PLAYER_ENTERING_WORLD", "UPDATE_BINDINGS", "UPDATE_MACROS",
                    "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "PLAYER_SPECIALIZATION_CHANGED",
                    "PLAYER_REGEN_ENABLED" }
                for _, event in ipairs(events) do
                    ctx:RegisterEvent(event, function()
                        if active then
                            refreshAll()
                        end
                    end)
                end
                ctx:AddCleanup(function()
                    active = false
                    live.active = false
                    removeHotkey()
                    removeArt()
                    for index = #entries, 1, -1 do
                        local item = entries[index]
                        ClearActionBarShowCallback(item.region)
                        if item.managed then
                            RestoreRegion(item.region)
                        end
                    end
                    entries = {}
                    byRegion = {}
                    if actionBarTextLive == live then
                        actionBarTextLive = nil
                    end
                end)
            end,
            applyOption = function(ctx, key, value)
                if not actionBarTextLive or not actionBarTextLive.active then
                    return
                end
                if key == "hideKeybinds" then
                    actionBarTextLive.setOption("keybind", value ~= false)
                elseif key == "hideMacroNames" then
                    actionBarTextLive.setOption("macro", value ~= false)
                end
            end,
        },
        {
            id = "actionbars.shortHotkeys",
            name = T("Shorten keybind text", "缩短按键文字"),
            description = T("Displays compact abbreviations such as SM3 instead of Shift + Mouse Button 3.",
                "用缩写显示按键（例如将 Shift + 鼠标键 3 显示为 SM3）。"),
            group = T("Text", "文字"),
            order = 60,
            default = true,
            keywords = { "hotkey", "keybind", "short", "按键", "缩写" },
            activate = function(ctx)
                local active = true
                local saved = setmetatable({}, { __mode = "k" })
                local touched = {}
                local shortenCache = {}
                local function shortenText(text)
                    local cached = shortenCache[text]
                    if cached == nil then
                        local short = ShortenHotkeyText(text)
                        if type(short) ~= "string" or short == "" then
                            short = text
                        end
                        shortenCache[text] = short
                        cached = short
                    end
                    return cached
                end
                local function applyRegion(region)
                    if not IsHideable(region) or type(region.GetText) ~= "function"
                        or type(region.SetText) ~= "function" then
                        return
                    end
                    local ok, current = pcall(region.GetText, region)
                    if not ok or type(current) ~= "string" or current == "" then
                        return
                    end
                    if IsSecretValue(current) then
                        return
                    end
                    if _G.RANGE_INDICATOR and current == _G.RANGE_INDICATOR then
                        return
                    end
                    local state = saved[region]
                    if state then
                        if current ~= state.short and current ~= state.original then
                            state.original = current
                        end
                    else
                        state = { original = current, short = current }
                        saved[region] = state
                        touched[#touched + 1] = region
                    end
                    local short = shortenText(state.original)
                    state.short = short
                    if current ~= short then
                        pcall(region.SetText, region, short)
                    end
                end
                local function applyButton(button, name)
                    local region = GetActionBarButtonRegion(button, name, "HotKey", "HotKey")
                    if region then
                        applyRegion(region)
                    end
                    region = GetActionBarButtonRegion(button, name, "HotKeyText", "HotKeyText")
                    if region then
                        applyRegion(region)
                    end
                end
                local function refreshAll()
                    if active then
                        ForEachActionButton(function(button, name)
                            applyButton(button, name)
                        end)
                    end
                end
                refreshAll()
                local removeHotkey = AddActionBarMixinListener("UpdateHotkeys", "ActionBarActionButtonMixin", "UpdateHotkeys",
                    function(button)
                        if not active then
                            return
                        end
                        local name
                        if type(button.GetName) == "function" then
                            local ok, value = pcall(button.GetName, button)
                            if ok and type(value) == "string" then
                                name = value
                            end
                        end
                        applyButton(button, name)
                    end)
                local refreshToken = nil
                local function scheduleRefresh(delay)
                    if not active then
                        return
                    end
                    local token = {}
                    refreshToken = token
                    local function run()
                        if not active or refreshToken ~= token then
                            return
                        end
                        refreshToken = nil
                        refreshAll()
                    end
                    if C_Timer and type(C_Timer.After) == "function" then
                        C_Timer.After(delay or 0.1, run)
                    else
                        run()
                    end
                end
                local debouncedEvents = {
                    PLAYER_ENTERING_WORLD = true,
                    ACTIONBAR_SLOT_CHANGED = true,
                    PLAYER_REGEN_ENABLED = true,
                }
                local events = { "PLAYER_ENTERING_WORLD", "UPDATE_BINDINGS", "ACTIONBAR_SLOT_CHANGED",
                    "ACTIONBAR_PAGE_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_REGEN_ENABLED" }
                for _, event in ipairs(events) do
                    if debouncedEvents[event] then
                        ctx:RegisterEvent(event, function()
                            scheduleRefresh(0.1)
                        end)
                    else
                        ctx:RegisterEvent(event, function()
                            if active then
                                refreshAll()
                            end
                        end)
                    end
                end
                ctx:AddCleanup(function()
                    active = false
                    refreshToken = nil
                    removeHotkey()
                    for index = #touched, 1, -1 do
                        local region = touched[index]
                        local state = saved[region]
                        if state and IsHideable(region) and type(region.SetText) == "function" then
                            local ok, current = false, nil
                            if type(region.GetText) == "function" then
                                ok, current = pcall(region.GetText, region)
                            end
                            if not ok or current == state.short then
                                pcall(region.SetText, region, state.original)
                            end
                        end
                        saved[region] = nil
                    end
                    touched = {}
                end)
            end,
        },
        {
            id = "actionbars.textStyle",
            name = T("Customize action bar text", "自定义动作条文字"),
            description = T("Sets custom font sizes and outline for keybind and macro text.",
                "自定义按键与宏文字的字号和描边。"),
            group = T("Text", "文字"),
            order = 70,
            default = true,
            keywords = { "font", "text", "size", "outline", "字体", "文字", "字号", "描边" },
            options = {
                {
                    key = "keybindSize",
                    type = "slider",
                    default = 12,
                    min = 8,
                    max = 24,
                    step = 1,
                    name = T("Keybind font size", "按键文字字号"),
                    description = T("Font size for keybind labels.", "按键标签的文字大小。"),
                    formatter = function(value)
                        return string.format("%d", math.floor((tonumber(value) or 12) + 0.5))
                    end,
                    keywords = { "keybind", "font", "size", "按键", "字号" },
                },
                {
                    key = "macroSize",
                    type = "slider",
                    default = 10,
                    min = 8,
                    max = 20,
                    step = 1,
                    name = T("Macro text size", "宏文字字号"),
                    description = T("Font size for macro names and text.", "宏名称与说明的文字大小。"),
                    formatter = function(value)
                        return string.format("%d", math.floor((tonumber(value) or 10) + 0.5))
                    end,
                    keywords = { "macro", "font", "size", "宏", "字号" },
                },
                {
                    key = "outline",
                    type = "select",
                    default = "OUTLINE",
                    name = T("Font outline", "字体描边"),
                    description = T("Outline style applied to action bar text.", "动作条文字使用的描边样式。"),
                    choices = {
                        { value = "OUTLINE", label = T("Outline", "细描边") },
                        { value = "THICKOUTLINE", label = T("Thick outline", "粗描边") },
                        { value = "MONOCHROMEOUTLINE", label = T("Monochrome outline", "单色描边") },
                        { value = "NONE", label = T("None", "无") },
                    },
                    keywords = { "outline", "font", "描边" },
                },
            },
            activate = function(ctx)
                local active = true
                local options = {
                    keybindSize = ToNumber(ctx:GetOption("keybindSize")) or 12,
                    macroSize = ToNumber(ctx:GetOption("macroSize")) or 10,
                    outline = ctx:GetOption("outline") or "OUTLINE",
                }
                local saved = setmetatable({}, { __mode = "k" })
                local touched = {}
                local function normalizeOptions()
                    options.keybindSize = math.max(8, math.min(24,
                        math.floor((ToNumber(options.keybindSize) or 12) + 0.5)))
                    options.macroSize = math.max(8, math.min(20,
                        math.floor((ToNumber(options.macroSize) or 10) + 0.5)))
                    if type(options.outline) ~= "string" or (options.outline ~= "OUTLINE"
                        and options.outline ~= "THICKOUTLINE" and options.outline ~= "MONOCHROMEOUTLINE"
                        and options.outline ~= "NONE") then
                        options.outline = "OUTLINE"
                    end
                end
                normalizeOptions()
                local function setRegionFont(region, state)
                    local targetSize = state.role == "keybind" and options.keybindSize or options.macroSize
                    local flags = options.outline
                    if flags == "NONE" then
                        flags = nil
                    end
                    local ok
                    if flags then
                        ok = pcall(region.SetFont, region, state.face, targetSize, flags)
                    else
                        ok = pcall(region.SetFont, region, state.face, targetSize)
                    end
                    if not ok and state.face ~= (STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF") then
                        pcall(region.SetFont, region, STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", targetSize, flags)
                    end
                end
                local function applyRegion(region, role)
                    if not IsHideable(region) or type(region.SetFont) ~= "function" then
                        return
                    end
                    local state = saved[region]
                    if not state then
                        local face, size, flags
                        if type(region.GetFont) == "function" then
                            local ok, f, s, fl = pcall(region.GetFont, region)
                            if ok then
                                face, size, flags = f, s, fl
                            end
                        end
                        state = {
                            face = (type(face) == "string" and face ~= "") and face
                                or (STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"),
                            size = ToNumber(size) or 12,
                            flags = flags,
                            role = role,
                        }
                        saved[region] = state
                        touched[#touched + 1] = region
                    end
                    state.role = role
                    setRegionFont(region, state)
                end
                local function getButtonName(button)
                    if type(button.GetName) == "function" then
                        local ok, value = pcall(button.GetName, button)
                        if ok and type(value) == "string" then
                            return value
                        end
                    end
                    return nil
                end
                local function applyButton(button, name)
                    local found = {}
                    CollectActionBarTextRegions(button, name or getButtonName(button), found, {})
                    for _, data in ipairs(found) do
                        applyRegion(data.region, data.role)
                    end
                end
                local function applyAll()
                    if not active then
                        return
                    end
                    for index = 1, #touched do
                        local region = touched[index]
                        local state = saved[region]
                        if state and IsHideable(region) then
                            setRegionFont(region, state)
                        end
                    end
                    ForEachActionButton(function(button, name)
                        applyButton(button, name)
                    end)
                end
                applyAll()
                local live = {
                    active = true,
                    setOption = function(key, value)
                        if key == "keybindSize" then
                            options.keybindSize = value
                        elseif key == "macroSize" then
                            options.macroSize = value
                        elseif key == "outline" then
                            options.outline = value
                        end
                        normalizeOptions()
                        applyAll()
                    end,
                }
                actionBarTextStyleLive = live
                local removeHotkey = AddActionBarMixinListener("UpdateHotkeys", "ActionBarActionButtonMixin", "UpdateHotkeys",
                    function(button)
                        if active then
                            applyButton(button)
                        end
                    end)
                local removeArt = AddActionBarMixinListener("UpdateButtonArt", "BaseActionButtonMixin", "UpdateButtonArt",
                    function(button)
                        if active then
                            applyButton(button)
                        end
                    end)
                local events = { "PLAYER_ENTERING_WORLD", "UPDATE_BINDINGS", "UPDATE_MACROS",
                    "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "PLAYER_SPECIALIZATION_CHANGED",
                    "PLAYER_REGEN_ENABLED" }
                for _, event in ipairs(events) do
                    ctx:RegisterEvent(event, function()
                        if active then
                            applyAll()
                        end
                    end)
                end
                ctx:AddCleanup(function()
                    active = false
                    live.active = false
                    removeHotkey()
                    removeArt()
                    for index = #touched, 1, -1 do
                        local region = touched[index]
                        local state = saved[region]
                        if state and IsHideable(region) and type(region.SetFont) == "function" then
                            if state.flags and state.flags ~= "" then
                                pcall(region.SetFont, region, state.face, state.size, state.flags)
                            else
                                pcall(region.SetFont, region, state.face, state.size)
                            end
                        end
                        saved[region] = nil
                    end
                    touched = {}
                    if actionBarTextStyleLive == live then
                        actionBarTextStyleLive = nil
                    end
                end)
            end,
            applyOption = function(ctx, key, value)
                if not actionBarTextStyleLive or not actionBarTextStyleLive.active then
                    return
                end
                if key == "keybindSize" or key == "macroSize" or key == "outline" then
                    actionBarTextStyleLive.setOption(key, value)
                end
            end,
        },
        {
            id = "actionbars.redRange",
            name = T("Red range indicator", "超出射程红色提示"),
            description = T("Tints action button icons red while the current target is out of range.",
                "当前目标超出技能射程时，将动作按钮图标染成红色。"),
            group = T("Gameplay", "辅助"),
            order = 80,
            default = true,
            keywords = { "range", "red", "out of range", "射程", "红色", "距离" },
            activate = function(ctx)
                local active = true
                local slotToButton = {}
                local tinted = setmetatable({}, { __mode = "k" })
                local rebuildPending = false
                local function getIcon(button)
                    if not IsFrameObject(button) then
                        return nil
                    end
                    local name
                    if type(button.GetName) == "function" then
                        local ok, value = pcall(button.GetName, button)
                        if ok and type(value) == "string" then
                            name = value
                        end
                    end
                    return GetActionBarIconTexture(button, name)
                end
                local function tintButton(button)
                    if not IsFrameObject(button) then
                        return
                    end
                    local icon = getIcon(button)
                    if not icon or type(icon.SetVertexColor) ~= "function" then
                        return
                    end
                    tinted[button] = true
                    pcall(icon.SetVertexColor, icon, 1, 0.15, 0.15)
                end
                local function clearButton(button)
                    if not tinted[button] then
                        return
                    end
                    tinted[button] = nil
                    if type(button.UpdateUsable) == "function" then
                        local ok = pcall(button.UpdateUsable, button)
                        if ok then
                            return
                        end
                    end
                    local icon = getIcon(button)
                    if icon and type(icon.SetVertexColor) == "function" then
                        pcall(icon.SetVertexColor, icon, 1, 1, 1)
                    end
                end
                local function clearAll()
                    local buttons = {}
                    for button in pairs(tinted) do
                        buttons[#buttons + 1] = button
                    end
                    for index = 1, #buttons do
                        clearButton(buttons[index])
                    end
                end
                local function rebuildSlotMap()
                    if InCombatLockdown and InCombatLockdown() then
                        if not rebuildPending then
                            rebuildPending = true
                            ctx:DeferOutOfCombat(function()
                                rebuildPending = false
                                rebuildSlotMap()
                            end)
                        end
                        return
                    end
                    slotToButton = {}
                    ForEachActionButton(function(button, name)
                        if IsFrameObject(button) then
                            local ok, action = pcall(function()
                                return button.action
                            end)
                            if ok and not IsSecretValue(action) then
                                local slot = tonumber(action)
                                if slot and slot > 0 then
                                    slotToButton[slot] = button
                                    return
                                end
                            end
                            if type(name) == "string" then
                                local index = tonumber(name:match("^ActionButton(%d+)$"))
                                if index then
                                    slotToButton[index] = button
                                end
                            end
                        end
                    end)
                end
                rebuildSlotMap()
                local function onRangeUpdate(slot, isInRange, checksRange)
                    if IsSecretValue(slot) then
                        return
                    end
                    local slotNumber = tonumber(slot)
                    if not slotNumber then
                        return
                    end
                    local button = slotToButton[slotNumber]
                    if not button then
                        return
                    end
                    local unknown = false
                    if IsSecretValue(isInRange) then
                        isInRange = nil
                        unknown = true
                    end
                    if IsSecretValue(checksRange) then
                        checksRange = nil
                        unknown = true
                    end
                    if not unknown and checksRange and isInRange == false then
                        tintButton(button)
                    elseif tinted[button] then
                        clearButton(button)
                    end
                end
                local function onEvent(event, ...)
                    if not active then
                        return
                    end
                    if event == "ACTION_RANGE_CHECK_UPDATE" then
                        onRangeUpdate(...)
                    elseif event == "PLAYER_TARGET_CHANGED" then
                        clearAll()
                    elseif event == "ACTIONBAR_SLOT_CHANGED" then
                        rebuildSlotMap()
                    elseif event == "PLAYER_REGEN_ENABLED" then
                        if rebuildPending then
                            rebuildPending = false
                            rebuildSlotMap()
                        end
                    elseif event == "ACTIONBAR_PAGE_CHANGED" or event == "UPDATE_BONUS_ACTIONBAR"
                        or event == "PLAYER_SPECIALIZATION_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
                        rebuildSlotMap()
                        clearAll()
                    end
                end
                local events = { "ACTION_RANGE_CHECK_UPDATE", "PLAYER_TARGET_CHANGED", "ACTIONBAR_SLOT_CHANGED",
                    "PLAYER_REGEN_ENABLED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR",
                    "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_ENTERING_WORLD" }
                for _, event in ipairs(events) do
                    ctx:RegisterEvent(event, onEvent)
                end
                local removeMixin = AddActionBarMixinListener("UpdateUsable", "ActionBarActionButtonMixin", "UpdateUsable",
                    function(button)
                        if active and tinted[button] then
                            local icon = getIcon(button)
                            if icon and type(icon.SetVertexColor) == "function" then
                                pcall(icon.SetVertexColor, icon, 1, 0.15, 0.15)
                            end
                        end
                    end)
                ctx:AddCleanup(function()
                    active = false
                    removeMixin()
                    clearAll()
                    slotToButton = {}
                end)
            end,
        },
    },
})

-- Module: unitframes ----------------------------------------------------------
WarbandMateAPI:DefineModule({
    id = "unitframes",
    api = 1,
    title = T("Unit Frames", "单位框架"),
    description = T("Customize player, target and focus unit frames: portraits, class colors and health text.",
        "自定义玩家、目标和焦点单位框架：头像、职业颜色与生命值文字。"),
    category = "interface",
    group = "units",
    order = 30,
    keywords = { "unitframes", "unit frames", "单位框架", "portrait", "health" },
    owns = { "PlayerFrame", "TargetFrame", "FocusFrame" },
    features = {
        {
            id = "unitframes.hidePortraits",
            name = T("Hide portraits", "隐藏头像"),
            description = T("Hides the portraits on player, target and focus frames.",
                "隐藏玩家、目标和焦点框架的头像。"),
            group = T("Appearance", "外观"),
            order = 10,
            default = false,
            activate = function(ctx)
                local regions = CollectPortraitRegions()
                for _, region in ipairs(regions) do
                    HideRegion(region)
                end
                local function Reapply()
                    for _, region in ipairs(regions) do
                        if hiddenState[region] ~= nil then
                            pcall(region.Hide, region)
                        end
                    end
                end
                ctx:RegisterEvent("PLAYER_ENTERING_WORLD", Reapply)
                ctx:RegisterEvent("PLAYER_TARGET_CHANGED", Reapply)
                ctx:RegisterEvent("PLAYER_FOCUS_CHANGED", Reapply)
                ctx:AddCleanup(function()
                    for index = #regions, 1, -1 do
                        RestoreRegion(regions[index])
                    end
                end)
            end,
        },
        {
            id = "unitframes.classColor",
            name = T("Class color health bars", "职业颜色生命条"),
            description = T("Colors player, target and focus health bars by unit class.",
                "按单位职业为玩家、目标和焦点生命条着色。"),
            group = T("Appearance", "外观"),
            order = 20,
            default = false,
            activate = function(ctx)
                local entries = {}
                for _, def in ipairs(UNIT_FRAME_DEFS) do
                    local bar = FindHealthBar(def)
                    if bar then
                        entries[#entries + 1] = { unit = def.unit, bar = bar }
                    end
                end
                local scheduled = false
                local function Apply()
                    for _, entry in ipairs(entries) do
                        local bar = entry.bar
                        if type(bar.SetStatusBarColor) == "function" then
                            local r, g, b = GetUnitClassColor(entry.unit)
                            if r and g and b then
                                SaveBarColor(bar)
                                pcall(bar.SetStatusBarColor, bar, r, g, b, 1)
                            end
                        end
                    end
                end
                local function ScheduleApply()
                    if scheduled then
                        return
                    end
                    scheduled = true
                    ctx:NewTimer(0, function()
                        scheduled = false
                        Apply()
                    end)
                end
                Apply()
                local events = {
                    "PLAYER_ENTERING_WORLD",
                    "PLAYER_TARGET_CHANGED",
                    "PLAYER_FOCUS_CHANGED",
                    "PLAYER_REGEN_DISABLED",
                    "PLAYER_REGEN_ENABLED",
                    "UNIT_FACTION",
                    "UPDATE_SHAPESHIFT_FORM",
                    "GROUP_ROSTER_UPDATE",
                }
                for _, event in ipairs(events) do
                    ctx:RegisterEvent(event, ScheduleApply)
                end
                ctx:AddCleanup(function()
                    for index = #entries, 1, -1 do
                        RestoreBarColor(entries[index].bar)
                    end
                end)
            end,
        },
        {
            id = "unitframes.healthText",
            name = T("Health percentage text", "生命值百分比文字"),
            description = T("Shows a health percentage text overlay on player, target and focus frames.",
                "在玩家、目标和焦点框架上显示生命值百分比文字。"),
            group = T("Text", "文字"),
            order = 30,
            default = false,
            activate = function(ctx)
                local entries = {}
                local ready = false

                local function UpdateHealthText()
                    if not ready then
                        return
                    end
                    for _, entry in ipairs(entries) do
                        local overlay = entry.overlay
                        local text = overlay and overlay.text
                        if text then
                            local exists = true
                            if type(UnitExists) == "function" then
                                local okExists, value = pcall(UnitExists, entry.unit)
                                if okExists then
                                    exists = value and true or false
                                end
                            end
                            local health = type(UnitHealth) == "function" and ToNumber(UnitHealth(entry.unit)) or nil
                            local maxHealth = type(UnitHealthMax) == "function" and ToNumber(UnitHealthMax(entry.unit)) or nil
                            if exists and health and maxHealth and maxHealth > 0 then
                                local pct = math.floor((health / maxHealth) * 100 + 0.5)
                                pcall(text.SetText, text, string.format("%d%%", pct))
                                pcall(overlay.Show, overlay)
                            else
                                pcall(text.SetText, text, "")
                                pcall(overlay.Hide, overlay)
                            end
                        end
                    end
                end

                local function Setup()
                    ready = true
                    for _, def in ipairs(UNIT_FRAME_DEFS) do
                        local bar = FindHealthBar(def)
                        if bar then
                            local overlay = healthTextOverlays[bar]
                            if not overlay then
                                local ok, created = pcall(CreateFrame, "Frame", nil, bar)
                                if ok and created then
                                    pcall(created.SetAllPoints, created, bar)
                                    if type(created.SetFrameLevel) == "function" and type(bar.GetFrameLevel) == "function" then
                                        local okLevel, level = pcall(bar.GetFrameLevel, bar)
                                        if okLevel and type(level) == "number" then
                                            pcall(created.SetFrameLevel, created, level + 1)
                                        end
                                    end
                                    local UI = ns.UI
                                    local okText, text = false, nil
                                    if UI and type(UI.CreateLabel) == "function" then
                                        okText, text = pcall(UI.CreateLabel, UI, created, {
                                            kind = "value",
                                            text = "",
                                            point = "CENTER",
                                            relativePoint = "CENTER",
                                            x = 0,
                                            y = 0,
                                        })
                                    end
                                    if okText and text then
                                        created.text = text
                                        healthTextOverlays[bar] = created
                                        overlay = created
                                    else
                                        pcall(created.Hide, created)
                                    end
                                end
                            end
                            if overlay then
                                entries[#entries + 1] = { unit = def.unit, bar = bar, overlay = overlay }
                            end
                        end
                    end
                    UpdateHealthText()
                end

                local function OnEvent(event, ...)
                    if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_CONNECTION" then
                        local unit = ...
                        if type(unit) == "string" and unit ~= "player" and unit ~= "target" and unit ~= "focus" then
                            return
                        end
                    end
                    UpdateHealthText()
                end

                ctx:DeferOutOfCombat(Setup)
                local events = {
                    "PLAYER_ENTERING_WORLD",
                    "PLAYER_TARGET_CHANGED",
                    "PLAYER_FOCUS_CHANGED",
                    "UNIT_HEALTH",
                    "UNIT_MAXHEALTH",
                    "UNIT_CONNECTION",
                    "PLAYER_LEVEL_UP",
                }
                for _, event in ipairs(events) do
                    ctx:RegisterEvent(event, OnEvent)
                end
                ctx:AddCleanup(function()
                    ready = false
                    for _, entry in ipairs(entries) do
                        if entry.overlay then
                            pcall(entry.overlay.Hide, entry.overlay)
                        end
                    end
                end)
            end,
        },
    },
})

-- Module: resourcebars --------------------------------------------------------
WarbandMateAPI:DefineModule({
    id = "resourcebars",
    api = 1,
    title = T("Resource Bars", "资源条"),
    description = T("Shows percentage overlays for player power, experience and watched reputation.",
        "显示玩家能量、经验和当前关注声望的百分比。"),
    category = "interface",
    group = "units",
    order = 40,
    keywords = { "resourcebars", "resource", "power", "experience", "reputation", "资源条" },
    owns = { "PlayerFrame" },
    features = {
        {
            id = "resourcebars.percent",
            name = T("Power, experience and reputation percentages", "能量、经验与声望百分比"),
            description = T("Shows a small text overlay with player power, experience and watched reputation percentages.",
                "在玩家框架旁显示能量、经验和当前关注声望的百分比文字。"),
            group = T("Display", "显示"),
            order = 10,
            default = false,
            activate = function(ctx)
                local ready = false
                local overlay = nil

                local function BuildText()
                    local lines = {}
                    local power = type(UnitPower) == "function" and ToNumber(UnitPower("player")) or nil
                    local maxPower = type(UnitPowerMax) == "function" and ToNumber(UnitPowerMax("player")) or nil
                    if power and maxPower and maxPower > 0 then
                        local pct = math.floor((power / maxPower) * 100 + 0.5)
                        local powerToken = nil
                        if type(UnitPowerType) == "function" then
                            local ok, _, token = pcall(UnitPowerType, "player")
                            if ok and type(token) == "string" then
                                powerToken = token
                            end
                        end
                        local label = (powerToken and _G and _G[powerToken]) or T("Power", "能量")
                        lines[#lines + 1] = string.format("%s: %d%%", tostring(label), pct)
                    end
                    local xp = type(UnitXP) == "function" and ToNumber(UnitXP("player")) or nil
                    local maxXP = type(UnitXPMax) == "function" and ToNumber(UnitXPMax("player")) or nil
                    if xp and maxXP and maxXP > 0 then
                        local pct = math.floor((xp / maxXP) * 100 + 0.5)
                        lines[#lines + 1] = string.format("%s: %d%%", T("XP", "经验"), pct)
                    end
                    if type(GetWatchedFactionInfo) == "function" then
                        local ok, name, _, a, b, c, d = pcall(GetWatchedFactionInfo)
                        if ok and type(name) == "string" and name ~= "" then
                            local minValue, maxValue, currentValue
                            if d ~= nil then
                                minValue = ToNumber(b)
                                maxValue = ToNumber(c)
                                currentValue = ToNumber(d)
                            else
                                minValue = ToNumber(a)
                                maxValue = ToNumber(b)
                                currentValue = ToNumber(c)
                            end
                            if minValue and maxValue and currentValue and maxValue > minValue then
                                local pct = math.floor(((currentValue - minValue) / (maxValue - minValue)) * 100 + 0.5)
                                pct = math.max(0, math.min(100, pct))
                                lines[#lines + 1] = string.format("%s: %d%%", name, pct)
                            end
                        end
                    end
                    return table.concat(lines, "\n")
                end

                local function UpdateOverlay()
                    if not ready or not overlay then
                        return
                    end
                    local text = BuildText()
                    if text ~= "" then
                        if overlay.text then
                            pcall(overlay.text.SetText, overlay.text, text)
                        end
                        pcall(overlay.Show, overlay)
                    elseif overlay.text then
                        pcall(overlay.text.SetText, overlay.text, "")
                    end
                end

                local function Setup()
                    local playerFrame = GetGlobal("PlayerFrame")
                    if not playerFrame then
                        return
                    end
                    overlay = resourceOverlayByFrame[playerFrame]
                    if not overlay then
                        local ok, created = pcall(CreateFrame, "Frame", nil, playerFrame)
                        if not ok or not created then
                            return
                        end
                        pcall(created.SetSize, created, 160, 44)
                        pcall(created.SetPoint, created, "TOPLEFT", playerFrame, "BOTTOMLEFT", 0, -2)
                        local UI = ns.UI
                        local okText, text = false, nil
                        if UI and type(UI.CreateLabel) == "function" then
                            okText, text = pcall(UI.CreateLabel, UI, created, {
                                kind = "value",
                                text = "",
                                point = "TOPLEFT",
                                relativePoint = "TOPLEFT",
                                x = 0,
                                y = 0,
                                width = 160,
                                height = 44,
                                align = "left",
                                wrap = false,
                            })
                        end
                        if not okText or not text then
                            pcall(created.Hide, created)
                            return
                        end
                        created.text = text
                        resourceOverlayByFrame[playerFrame] = created
                        overlay = created
                    end
                    ready = true
                    UpdateOverlay()
                end

                local function OnEvent(event, ...)
                    if event == "UNIT_POWER_UPDATE" or event == "UNIT_DISPLAYPOWER" or event == "UNIT_MAXPOWER" then
                        local unit = ...
                        if type(unit) == "string" and unit ~= "player" then
                            return
                        end
                    end
                    UpdateOverlay()
                end

                ctx:DeferOutOfCombat(Setup)
                local events = {
                    "PLAYER_ENTERING_WORLD",
                    "UNIT_POWER_UPDATE",
                    "UNIT_DISPLAYPOWER",
                    "UNIT_MAXPOWER",
                    "PLAYER_XP_UPDATE",
                    "UPDATE_EXPANSION_LEVEL",
                    "PLAYER_LEVEL_UP",
                    "UPDATE_FACTION",
                    "UNIT_LEVEL",
                }
                for _, event in ipairs(events) do
                    ctx:RegisterEvent(event, OnEvent)
                end
                ctx:AddCleanup(function()
                    ready = false
                    if overlay then
                        pcall(overlay.Hide, overlay)
                    end
                end)
            end,
        },
    },
})

-- Module: nameplates ----------------------------------------------------------
WarbandMateAPI:DefineModule({
    id = "nameplates",
    api = 1,
    title = T("Nameplates", "姓名板"),
    description = T("Control enemy nameplate visibility and friendly player nameplate class colors.",
        "控制敌方姓名板显示以及友方玩家姓名板职业颜色。"),
    category = "interface",
    group = "units",
    order = 50,
    keywords = { "nameplates", "nameplate", "姓名板", "enemy", "class color" },
    owns = { "NamePlateDriverFrame" },
    features = {
        {
            id = "nameplates.enemy",
            name = T("Always show enemy nameplates", "始终显示敌方姓名板"),
            description = T("Sets the enemy nameplate CVar so enemy nameplates stay visible, and restores it when disabled.",
                "设置敌方姓名板选项使其保持显示，关闭时恢复原设置。"),
            group = T("Nameplates", "姓名板"),
            order = 10,
            default = false,
            activate = function(ctx)
                local original = GetCVarValue("nameplateShowEnemies")
                SetCVarValue("nameplateShowEnemies", "1")
                ctx:AddCleanup(function()
                    if original ~= nil then
                        SetCVarValue("nameplateShowEnemies", original)
                    end
                end)
            end,
        },
        {
            id = "nameplates.friendlyClassColor",
            name = T("Friendly class color nameplates", "友方姓名板职业颜色"),
            description = T("Best-effort class coloring for friendly player nameplate health bars; does nothing if the native layout is unavailable.",
                "尽力按职业为友方玩家姓名板生命条着色；原生界面不可用时不会产生变化。"),
            group = T("Nameplates", "姓名板"),
            order = 20,
            default = false,
            activate = function(ctx)
                local touchedBars = {}
                local seenBars = {}

                local function ApplyPlate(unit)
                    if type(unit) ~= "string" or unit == "" then
                        return
                    end
                    if type(UnitIsPlayer) == "function" then
                        local okPlayer, isPlayer = pcall(UnitIsPlayer, unit)
                        if not okPlayer or not isPlayer then
                            return
                        end
                    end
                    local r, g, b = GetUnitClassColor(unit)
                    if not r or not g or not b then
                        return
                    end
                    if not (C_NamePlate and type(C_NamePlate.GetNamePlateForUnit) == "function") then
                        return
                    end
                    local okPlate, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
                    if not okPlate or not IsFrameObject(plate) then
                        return
                    end
                    local unitFrame = plate.UnitFrame or plate
                    if not IsFrameObject(unitFrame) then
                        return
                    end
                    local bar = unitFrame.healthBar or unitFrame.HealthBar or unitFrame.healthbar
                    if not IsFrameObject(bar) or type(bar.SetStatusBarColor) ~= "function" then
                        return
                    end
                    if not seenBars[bar] then
                        seenBars[bar] = true
                        touchedBars[#touchedBars + 1] = bar
                    end
                    SaveBarColor(bar)
                    pcall(bar.SetStatusBarColor, bar, r, g, b, 1)
                end

                local function OnEvent(event, unit)
                    if event == "NAME_PLATE_UNIT_ADDED" then
                        ApplyPlate(unit)
                    elseif event == "PLAYER_ENTERING_WORLD" then
                        if C_NamePlate and type(C_NamePlate.GetNamePlates) == "function" then
                            local ok, plates = pcall(C_NamePlate.GetNamePlates)
                            if ok and type(plates) == "table" then
                                for _, plate in ipairs(plates) do
                                    local token = IsFrameObject(plate) and plate.namePlateUnitToken or nil
                                    if type(token) == "string" then
                                        ApplyPlate(token)
                                    end
                                end
                            end
                        end
                    end
                end

                ctx:RegisterEvent("NAME_PLATE_UNIT_ADDED", OnEvent)
                ctx:RegisterEvent("PLAYER_ENTERING_WORLD", OnEvent)
                ctx:AddCleanup(function()
                    for index = #touchedBars, 1, -1 do
                        RestoreBarColor(touchedBars[index])
                    end
                end)
            end,
        },
    },
})

local function BadgeFontSizeOption()
    return {
        key = "fontSize",
        type = "slider",
        default = 13,
        min = 8,
        max = 20,
        step = 1,
        name = T("Badge font size", "角标字体大小"),
        description = T("Item level badge font size. Default 13 is a medium-small value; compact item icons scale down automatically.",
            "物品等级角标的字体大小；默认 13 为中间偏小值，小图标会自动缩小。"),
        formatter = function(value)
            return string.format("%d", math.floor((tonumber(value) or 13) + 0.5))
        end,
        keywords = { "font", "size", "badge", "ilvl", "字体", "大小", "角标" },
    }
end

-- Module: gearlv --------------------------------------------------------------
WarbandMateAPI:DefineModule({
    id = "gearlv",
    api = 1,
    title = T("Gear & Item Level", "装备与物品等级"),
    description = T("A character preview panel that follows the character and inspect panels with equipment, enchant and socket details, plus item level badges on character slots and item icons.",
        "跟随角色与观察面板的角色预览面板，显示装备、附魔与插槽信息，并在角色栏位与物品图标上显示物品等级角标。"),
    category = "interface",
    group = "gear",
    order = 70,
    keywords = { "gearlv", "gear", "item level", "ilvl", "badge", "preview", "enchant", "socket", "装备", "物品等级", "角标", "预览", "附魔", "插槽" },
    owns = { "CharacterFrame", "InspectFrame", "MerchantFrame", "BankFrame", "BankPanel", "AuctionHouseFrame",
        "InboxFrame", "OpenMailFrame", "GuildBankFrame", "GreatVaultFrame", "VaultFrame", "EquipmentFlyoutFrame" },
    features = {
        {
            id = "gearlv.panel",
            name = T("Character preview panel", "角色预览面板"),
            description = T("Shows a character preview panel beside the character and inspect panels with portrait, name, specialization/class, avatar level badge, average item level number and each equipment slot's item, enchant and socket status.",
                "在角色与观察面板旁显示角色预览面板，包含头像、姓名、专精/职业、头像等级角标、平均物品等级数值，以及各部位装备、附魔与插槽状态。"),
            group = T("Gear", "装备"),
            order = 10,
            default = false,
            options = {
                {
                    key = "showItemLevel",
                    type = "boolean",
                    default = true,
                    name = T("Show item level", "显示物品等级"),
                    description = T("Show the average equipped item level number in the header and each equipped item's rounded item level in the rows.",
                        "在标题显示平均装备物品等级数值，并在每行显示各部位物品等级。"),
                    keywords = { "item level", "ilvl", "物品等级" },
                },
                {
                    key = "showStatusIcons",
                    type = "boolean",
                    default = true,
                    name = T("Show enchant and socket status", "显示附魔与插槽状态"),
                    description = T("Mark enchanted or unenchanted slots and socketed or empty gem sockets next to each equipped item.",
                        "在每件已装备物品旁标记附魔状态与宝石插槽状态。"),
                    keywords = { "enchant", "gem", "socket", "附魔", "宝石", "插槽" },
                },
                {
                    key = "showOwnComparison",
                    type = "boolean",
                    default = false,
                    name = T("Compare with own gear", "对比自身装备"),
                    description = T("When inspecting another player, show your own item level for the same slot beside the inspected item.",
                        "观察其他玩家时，在对应部位旁显示自身装备的物品等级。"),
                    keywords = { "inspect", "compare", "观察", "对比" },
                },
            },
            activate = function(ctx)
                local panel = EnsureGearPreviewPanel()
                if not panel then
                    return
                end
                local active = true
                local function Refresh()
                    if not active then
                        return
                    end
                    HookGearPreviewFrames()
                    local context = GetGearPreviewContext()
                    if not context then
                        pcall(panel.Hide, panel)
                        HideGearPreviewTooltip(nil)
                        return
                    end
                    local anchor = context.anchor
                    panel:ClearAllPoints()
                    panel:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 0, 0)
                    if type(anchor.GetFrameStrata) == "function" and type(panel.SetFrameStrata) == "function" then
                        local ok, strata = pcall(anchor.GetFrameStrata, anchor)
                        if ok and strata then
                            pcall(panel.SetFrameStrata, panel, strata)
                        end
                    end
                    if type(anchor.GetFrameLevel) == "function" and type(panel.SetFrameLevel) == "function" then
                        local ok, level = pcall(anchor.GetFrameLevel, anchor)
                        level = ok and ToNumber(level) or nil
                        if level then
                            pcall(panel.SetFrameLevel, panel, level + 1)
                        end
                    end
                    local availableHeight = nil
                    if type(anchor.GetHeight) == "function" then
                        local ok, height = pcall(anchor.GetHeight, anchor)
                        height = ok and ToNumber(height) or nil
                        if height and height > 0 then
                            availableHeight = height
                        end
                    end
                    local options = {
                        showItemLevel = ctx:GetOption("showItemLevel") ~= false,
                        showStatusIcons = ctx:GetOption("showStatusIcons") ~= false,
                        showOwnComparison = ctx:GetOption("showOwnComparison") == true,
                    }
                    local header, rows = BuildGearPreviewData(context.unit, context.isInspect, options)
                    panel:SetData(header, rows, availableHeight)
                    pcall(panel.Show, panel)
                end

                gearPreviewRefreshHook = Refresh
                panel.onRowEnter = function(row, entry)
                    if not active or not entry or not entry.itemLink then
                        return
                    end
                    local tooltip = GetGlobal("GameTooltip")
                    if not tooltip then
                        return
                    end
                    if type(tooltip.SetOwner) == "function" then
                        pcall(tooltip.SetOwner, tooltip, row, "ANCHOR_RIGHT")
                    end
                    local shown = false
                    if type(tooltip.SetInventoryItem) == "function" and entry.unit and entry.slotID then
                        local ok = pcall(tooltip.SetInventoryItem, tooltip, entry.unit, entry.slotID)
                        shown = ok
                    end
                    if not shown and type(tooltip.SetHyperlink) == "function" and entry.itemLink then
                        pcall(tooltip.SetHyperlink, tooltip, entry.itemLink)
                    end
                    if type(tooltip.Show) == "function" then
                        pcall(tooltip.Show, tooltip)
                    end
                end
                panel.onRowLeave = function(row)
                    HideGearPreviewTooltip(row)
                end

                HookGearPreviewFrames()
                Refresh()

                ctx:RegisterEvent("ADDON_LOADED", function(_, loadedAddon)
                    local name = type(loadedAddon) == "string" and loadedAddon or ""
                    if name == "Blizzard_CharacterUI" or name == "Blizzard_InspectUI" or name == "Blizzard_UIPanels_Game" then
                        HookGearPreviewFrames()
                        Refresh()
                    end
                end)
                ctx:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", Refresh)
                ctx:RegisterEvent("PLAYER_ENTERING_WORLD", Refresh)
                ctx:RegisterEvent("PLAYER_REGEN_ENABLED", Refresh)
                ctx:RegisterEvent("PLAYER_LEVEL_UP", Refresh)
                ctx:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED", Refresh)
                ctx:RegisterEvent("ITEM_DATA_LOAD_RESULT", Refresh)
                ctx:RegisterEvent("UNIT_INVENTORY_CHANGED", function(_, unit)
                    if type(unit) ~= "string" or IsSecretValue(unit) then
                        return
                    end
                    if unit == "player" then
                        Refresh()
                        return
                    end
                    local context = GetGearPreviewContext()
                    if context and context.mode == "inspect" and context.unit == unit then
                        Refresh()
                    end
                end)
                ctx:RegisterEvent("INSPECT_READY", function()
                    Refresh()
                    ctx:NewTimer(0.05, Refresh)
                    ctx:NewTimer(0.25, Refresh)
                end)
                ctx:AddCleanup(function()
                    active = false
                    if gearPreviewRefreshHook == Refresh then
                        gearPreviewRefreshHook = nil
                    end
                    panel.onRowEnter = nil
                    panel.onRowLeave = nil
                    pcall(panel.Hide, panel)
                    HideGearPreviewTooltip(nil)
                end)
            end,
            applyOption = function(ctx, key, value)
                if gearPreviewRefreshHook then
                    gearPreviewRefreshHook()
                end
            end,
        },
        {
            id = "gearlv.slotOverlay",
            name = T("Item level on character slots", "角色栏位显示物品等级"),
            description = T("Displays each equipped item's item level on character and inspect slots, colored by item quality with configurable top position and font size.",
                "在角色与观察装备栏位上显示物品等级，按物品品质着色，并可设置顶部显示位置。"),
            group = T("Gear", "装备"),
            order = 20,
            default = false,
            options = {
                {
                    key = "position",
                    type = "select",
                    default = "topCenter",
                    name = T("Badge position", "角标位置"),
                    description = T("Top edge position of the item level badge on equipment slots. Bottom positions are avoided so other indicators never overlap.",
                        "装备栏位上物品等级角标的顶部位置；避开下方区域以避免与其他指示重叠。"),
                    choices = {
                        { value = "topLeft", label = T("Top left", "左上") },
                        { value = "topCenter", label = T("Top center", "上中") },
                        { value = "topRight", label = T("Top right", "右上") },
                    },
                    keywords = { "position", "corner", "位置", "左上", "上中", "右上" },
                },
                BadgeFontSizeOption(),
            },
            activate = function(ctx)
                local active = true
                slotOverlayOptions = {
                    position = ctx:GetOption("position") or "topCenter",
                    fontSize = ToNumber(ctx:GetOption("fontSize")) or 13,
                }
                local function Refresh()
                    if not active then
                        return
                    end
                    UpdateSlotOverlays(slotOverlayOptions)
                end
                slotOverlayRefreshHook = Refresh
                Refresh()
                ctx:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", Refresh)
                ctx:RegisterEvent("PLAYER_ENTERING_WORLD", Refresh)
                ctx:RegisterEvent("PLAYER_LEVEL_UP", Refresh)
                ctx:RegisterEvent("PLAYER_REGEN_ENABLED", Refresh)
                ctx:RegisterEvent("ITEM_DATA_LOAD_RESULT", Refresh)
                ctx:RegisterEvent("INSPECT_READY", Refresh)
                ctx:RegisterEvent("ADDON_LOADED", function(_, loadedAddon)
                    local name = type(loadedAddon) == "string" and loadedAddon or ""
                    if name == "Blizzard_CharacterUI" or name == "Blizzard_InspectUI" or name == "Blizzard_UIPanels_Game" then
                        HookGearPreviewFrames()
                        Refresh()
                    end
                end)
                local characterFrame = GetGlobal("CharacterFrame")
                if IsFrameObject(characterFrame) then
                    ctx:HookScript(characterFrame, "OnShow", Refresh)
                end
                local paperDoll = GetGlobal("PaperDollFrame")
                if IsFrameObject(paperDoll) then
                    ctx:HookScript(paperDoll, "OnShow", Refresh)
                end
                local inspectFrame = GetGlobal("InspectFrame")
                if IsFrameObject(inspectFrame) then
                    ctx:HookScript(inspectFrame, "OnShow", Refresh)
                    ctx:HookScript(inspectFrame, "OnHide", Refresh)
                end
                local inspectPaper = GetGlobal("InspectPaperDollFrame")
                if IsFrameObject(inspectPaper) then
                    ctx:HookScript(inspectPaper, "OnShow", Refresh)
                end
                ctx:AddCleanup(function()
                    active = false
                    if slotOverlayRefreshHook == Refresh then
                        slotOverlayRefreshHook = nil
                    end
                    for button, text in pairs(slotOverlays) do
                        if UI and UI.ItemLevel and UI.ItemLevel.HideBadge then
                            pcall(UI.ItemLevel.HideBadge, text)
                        elseif IsFrameObject(text) then
                            pcall(text.Hide, text)
                        end
                    end
                end)
            end,
            applyOption = function(ctx, key, value)
                if key == "position" then
                    slotOverlayOptions.position = type(value) == "string" and value or "topCenter"
                elseif key == "fontSize" then
                    slotOverlayOptions.fontSize = ToNumber(value) or 13
                end
                if slotOverlayRefreshHook then
                    slotOverlayRefreshHook()
                end
            end,
        },
        {
            id = "gearlv.itemOverlay",
            name = T("Item level on item icons", "物品图标显示物品等级"),
            description = T("Displays item levels on equippable items in bags, banks, merchants, auction house, mail, guild bank, vault, equipment flyouts and WarbandMate item lists, colored by item quality.",
                "在背包、银行、战团银行、商人、拍卖行、邮件、公会银行、宝库、装备选择弹窗以及 WarbandMate 物品列表中为装备物品显示物品等级，并按物品品质着色。"),
            group = T("Gear", "装备"),
            order = 30,
            default = false,
            keywords = { "item level", "ilvl", "badge", "bag", "bank", "merchant", "auction", "mail", "物品等级", "角标", "背包", "银行", "商人", "拍卖行", "邮件" },
            options = {
                {
                    key = "position",
                    type = "select",
                    default = "topCenter",
                    name = T("Badge position", "角标位置"),
                    description = T("Top edge position of item level badges. Only the top-left, top-center and top-right positions are offered so stack counts at the bottom stay readable.",
                        "物品等级角标在图标顶部的位置。仅提供左上、上中、右上，避免遮挡下方的堆叠数量。"),
                    choices = {
                        { value = "topLeft", label = T("Top left", "左上") },
                        { value = "topCenter", label = T("Top center", "上中") },
                        { value = "topRight", label = T("Top right", "右上") },
                    },
                    keywords = { "position", "corner", "位置", "左上", "上中", "右上" },
                },
                {
                    key = "showBags",
                    type = "boolean",
                    default = true,
                    name = T("Show in bags", "显示于背包"),
                    description = T("Show item levels on equippable items in bags.", "在背包中的装备物品上显示物品等级。"),
                    keywords = { "bag", "backpack", "背包" },
                },
                {
                    key = "showBank",
                    type = "boolean",
                    default = true,
                    name = T("Show in banks", "显示于银行"),
                    description = T("Show item levels on equippable items in character banks, warband banks and guild banks.",
                        "在角色银行、战团银行与公会银行中的装备物品上显示物品等级。"),
                    keywords = { "bank", "warband", "guild", "银行", "战团", "公会" },
                },
                {
                    key = "showMerchant",
                    type = "boolean",
                    default = true,
                    name = T("Show at merchants", "显示于商人"),
                    description = T("Show item levels on equippable items sold by merchants.", "在商人出售的装备物品上显示物品等级。"),
                    keywords = { "merchant", "vendor", "商人" },
                },
                {
                    key = "showAuction",
                    type = "boolean",
                    default = true,
                    name = T("Show at auction house", "显示于拍卖行"),
                    description = T("Show item levels on equippable items in the auction house.", "在拍卖行中的装备物品上显示物品等级。"),
                    keywords = { "auction", "拍卖行" },
                },
                {
                    key = "showOther",
                    type = "boolean",
                    default = true,
                    name = T("Show in mail and other windows", "显示于邮件与其他窗口"),
                    description = T("Show item levels on equippable items in mail, vault and other item windows.",
                        "在邮件、宝库与其他物品窗口中的装备物品上显示物品等级。"),
                    keywords = { "mail", "vault", "other", "邮件", "宝库", "其他" },
                },
                {
                    key = "showFlyout",
                    type = "boolean",
                    default = true,
                    name = T("Show in equipment flyouts", "显示于装备选择弹窗"),
                    description = T("Show item levels on equippable candidates in equipment selection flyouts.",
                        "在装备选择弹窗的候选装备上显示物品等级。"),
                    keywords = { "flyout", "equipment", "装备选择", "弹窗" },
                },
                BadgeFontSizeOption(),
            },
            activate = function(ctx)
                local active = true
                local pendingToken = nil
                local pendingCategories = {}
                local pendingItems = {}
                local pendingAll = false
                local function FlushRefresh()
                    pendingToken = nil
                    if not active or not UI or not UI.ItemLevel then
                        return
                    end
                    local categories, items, all = pendingCategories, pendingItems, pendingAll
                    pendingCategories = {}
                    pendingItems = {}
                    pendingAll = false
                    if all then
                        UI.ItemLevel.RefreshNativeOverlay()
                    else
                        if next(items) ~= nil then
                            UI.ItemLevel.RefreshNativeOverlay(nil, items)
                        end
                        if next(categories) ~= nil then
                            UI.ItemLevel.RefreshNativeOverlay(categories)
                        end
                    end
                    UI.ItemLevel.RefreshCustomButtons()
                end
                local function ScheduleRefresh(delay)
                    if not active then
                        return
                    end
                    local token = {}
                    pendingToken = token
                    local function Run()
                        if pendingToken ~= token then
                            return
                        end
                        FlushRefresh()
                    end
                    if C_Timer and type(C_Timer.After) == "function" then
                        C_Timer.After(delay or 0.2, Run)
                    else
                        Run()
                    end
                end
                local function RequestRefresh(categories, itemID)
                    if not active then
                        return
                    end
                    if itemID then
                        pendingItems[itemID] = true
                    elseif categories == nil then
                        pendingAll = true
                    else
                        for key, value in pairs(categories) do
                            if value then
                                pendingCategories[key] = true
                            end
                        end
                    end
                    if not pendingToken then
                        ScheduleRefresh(0.2)
                    end
                end
                SyncItemOverlay(ctx)
                local eventCategories = {
                    PLAYER_ENTERING_WORLD = true,
                    PLAYER_REGEN_ENABLED = true,
                    PLAYER_EQUIPMENT_CHANGED = true,
                    BAG_UPDATE_DELAYED = { bag = true },
                    BAG_OPEN = { bag = true },
                    BAG_CLOSED = { bag = true },
                    BANKFRAME_OPENED = { bank = true },
                    BANKFRAME_CLOSED = { bank = true },
                    PLAYERBANKSLOTS_CHANGED = { bank = true },
                    PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED = { bank = true },
                    BANK_TABS_CHANGED = { bank = true },
                    MERCHANT_SHOW = { merchant = true },
                    MERCHANT_UPDATE = { merchant = true },
                    MERCHANT_CLOSED = { merchant = true },
                    MAIL_SHOW = { other = true },
                    MAIL_CLOSED = { other = true },
                    MAIL_INBOX_UPDATE = { other = true },
                    AUCTION_HOUSE_SHOW = { auction = true },
                    AUCTION_HOUSE_CLOSED = { auction = true },
                    GUILDBANKFRAME_OPENED = { bank = true, other = true },
                    GUILDBANKFRAME_CLOSED = { bank = true, other = true },
                    GUILDBANK_UPDATE_TABS = { bank = true, other = true },
                }
                for event, categories in pairs(eventCategories) do
                    ctx:RegisterEvent(event, function()
                        if categories == true then
                            RequestRefresh(nil)
                        else
                            RequestRefresh(categories)
                        end
                    end)
                end
                ctx:RegisterEvent("ITEM_DATA_LOAD_RESULT", function(_, itemID)
                    local id = tonumber(itemID)
                    RequestRefresh(nil, id and id > 0 and id or false)
                end)
                local addonLoadCategories = {
                    Blizzard_CharacterUI = { flyout = true, other = true },
                    Blizzard_InspectUI = { flyout = true, other = true },
                    Blizzard_BankUI = { bank = true },
                    Blizzard_AuctionHouseUI = { auction = true },
                    Blizzard_MailFrame = { other = true },
                    Blizzard_GuildBankUI = { bank = true, other = true },
                    Blizzard_GreatVault = { other = true },
                    Blizzard_UIPanels_Game = { bag = true, other = true },
                }
                ctx:RegisterEvent("ADDON_LOADED", function(_, loadedAddon)
                    local name = type(loadedAddon) == "string" and loadedAddon or ""
                    local categories = addonLoadCategories[name]
                    if categories then
                        -- Defer the native frame scan; a synchronous full scan
                        -- during Blizzard_AuctionHouseUI load blocked ~20 ms.
                        RequestRefresh(categories)
                    end
                end)
                ctx:AddCleanup(function()
                    active = false
                    pendingToken = nil
                    pendingCategories = {}
                    pendingItems = {}
                    pendingAll = false
                    if UI and UI.ItemLevel then
                        UI.ItemLevel.ConfigureOverlay({ enabled = false })
                    end
                end)
            end,
            applyOption = function(ctx)
                SyncItemOverlay(ctx)
            end,
        },
    },
})

-- Module: cameradisplay -------------------------------------------------------
local WEATHER_DENSITY_VALUES = {
    low = "0",
    medium = "1",
    high = "3",
}

WarbandMateAPI:DefineModule({
    id = "cameradisplay",
    api = 1,
    title = T("Camera & Display", "镜头与画面"),
    description = T("Camera zoom, weather density and screen effect graphics options with automatic restoration.",
        "镜头缩放、天气密度和屏幕特效等画面选项，关闭时自动恢复原设置。"),
    category = "interface",
    group = "visuals",
    order = 90,
    keywords = { "cameradisplay", "camera", "display", "weather", "glow", "镜头", "画面" },
    owns = {},
    features = {
        {
            id = "cameradisplay.maxZoom",
            name = T("Increase maximum camera zoom", "扩大最大镜头缩放"),
            description = T("Raises the cameraDistanceMaxZoomFactor CVar and restores the original value when disabled.",
                "提高 cameraDistanceMaxZoomFactor 选项值，关闭时恢复原值。"),
            group = T("Camera", "镜头"),
            order = 10,
            default = false,
            options = {
                {
                    key = "factor",
                    type = "slider",
                    default = 2.6,
                    min = 1.0,
                    max = 3.0,
                    step = 0.1,
                    name = T("Zoom factor", "缩放倍率"),
                    description = T("Maximum camera zoom factor applied while enabled.", "启用时应用的最大镜头缩放倍率。"),
                    formatter = function(value)
                        return string.format("%.1fx", tonumber(value) or 2.6)
                    end,
                },
            },
            activate = function(ctx)
                local original = GetCVarValue("cameraDistanceMaxZoomFactor")
                local factor = tonumber(ctx:GetOption("factor")) or 2.6
                if factor < 0.1 then
                    factor = 2.6
                end
                SetCVarValue("cameraDistanceMaxZoomFactor", string.format("%.1f", factor))
                ctx:AddCleanup(function()
                    if original ~= nil then
                        SetCVarValue("cameraDistanceMaxZoomFactor", original)
                    end
                end)
            end,
        },
        {
            id = "cameradisplay.weather",
            name = T("Override weather density", "调整天气密度"),
            description = T("Sets the weatherDensity CVar to the selected level and restores the original value when disabled.",
                "将 weatherDensity 选项设为所选等级，关闭时恢复原值。"),
            group = T("Display", "画面"),
            order = 20,
            default = false,
            options = {
                {
                    key = "density",
                    type = "select",
                    default = "medium",
                    name = T("Weather density", "天气密度"),
                    description = T("Weather effect density applied while enabled.", "启用时应用的天气特效密度。"),
                    choices = {
                        { value = "low", label = T("Low", "低") },
                        { value = "medium", label = T("Medium", "中") },
                        { value = "high", label = T("High", "高") },
                    },
                },
            },
            activate = function(ctx)
                local original = GetCVarValue("weatherDensity")
                local choice = ctx:GetOption("density")
                local value = WEATHER_DENSITY_VALUES[choice] or "1"
                SetCVarValue("weatherDensity", value)
                ctx:AddCleanup(function()
                    if original ~= nil then
                        SetCVarValue("weatherDensity", original)
                    end
                end)
            end,
        },
        {
            id = "cameradisplay.screenEffects",
            name = T("Disable screen effects", "关闭屏幕特效"),
            description = T("Disables screen glow effects (ffxGlow) and restores the original value when disabled.",
                "关闭屏幕辉光特效（ffxGlow），关闭时恢复原值。"),
            group = T("Display", "画面"),
            order = 30,
            default = false,
            activate = function(ctx)
                local original = GetCVarValue("ffxGlow")
                SetCVarValue("ffxGlow", "0")
                ctx:AddCleanup(function()
                    if original ~= nil then
                        SetCVarValue("ffxGlow", original)
                    end
                end)
            end,
        },
    },
})

-- Module: uielements ----------------------------------------------------------
WarbandMateAPI:DefineModule({
    id = "uielements",
    api = 1,
    title = T("UI Elements", "界面元素"),
    description = T("Hide or skip selected UI elements: talking head, cinematics, zone text, boss banner and UI errors.",
        "隐藏或跳过选定的界面元素：对话头像、过场动画、区域文字、首领横幅和界面错误。"),
    category = "interface",
    group = "visuals",
    order = 100,
    keywords = { "uielements", "ui elements", "talking head", "cinematic", "zone text", "errors", "界面元素" },
    owns = { "TalkingHeadFrame", "UIErrorsFrame", "ZoneText" },
    features = {
        {
            id = "uielements.talkingHead",
            name = T("Hide talking head", "隐藏对话头像"),
            description = T("Suppresses the talking head frame while enabled. Changing this option requires a UI reload to fully restore native frames.",
                "启用时隐藏对话头像框架。更改此选项后需要重载界面才能完整恢复原生框架。"),
            group = T("Elements", "界面元素"),
            order = 10,
            default = false,
            reload = true,
            activate = function(ctx)
                local frame = GetGlobal("TalkingHeadFrame")
                local function Hide()
                    local target = GetGlobal("TalkingHeadFrame") or frame
                    if IsHideable(target) then
                        pcall(target.Hide, target)
                    end
                end
                Hide()
                if IsFrameObject(frame) then
                    ctx:HookScript(frame, "OnShow", Hide)
                end
                ctx:RegisterEvent("TALKINGHEAD_REQUESTED", function()
                    ctx:NewTimer(0, Hide)
                end)
            end,
        },
        {
            id = "uielements.cinematic",
            name = T("Skip cinematics", "跳过过场动画"),
            description = T("Stops cinematics when they start while enabled.", "启用时在过场动画开始时将其停止。"),
            group = T("Elements", "界面元素"),
            order = 20,
            default = false,
            activate = function(ctx)
                local function Stop()
                    if type(StopCinematic) == "function" then
                        pcall(StopCinematic)
                    end
                end
                ctx:RegisterEvent("CINEMATIC_START", Stop)
                ctx:HookGlobal("CinematicFrame_Show", Stop)
            end,
        },
        {
            id = "uielements.zoneText",
            name = T("Hide zone text", "隐藏区域文字"),
            description = T("Hides the zone name text frame while enabled. Changing this option requires a UI reload to fully restore native frames.",
                "启用时隐藏区域名称文字框架。更改此选项后需要重载界面才能完整恢复原生框架。"),
            group = T("Elements", "界面元素"),
            order = 30,
            default = false,
            reload = true,
            activate = function(ctx)
                local frames = {}
                local names = { "ZoneText", "ZoneText1", "ZoneText2" }
                for _, name in ipairs(names) do
                    local frame = GetGlobal(name)
                    if IsHideable(frame) then
                        frames[#frames + 1] = frame
                        ctx:HookScript(frame, "OnShow", function(showing)
                            local target = showing or frame
                            if IsHideable(target) then
                                pcall(target.Hide, target)
                            end
                        end)
                    end
                end
                local function HideAll()
                    for _, frame in ipairs(frames) do
                        pcall(frame.Hide, frame)
                    end
                end
                HideAll()
                local events = { "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS" }
                for _, event in ipairs(events) do
                    ctx:RegisterEvent(event, function()
                        ctx:NewTimer(0, HideAll)
                    end)
                end
            end,
        },
        {
            id = "uielements.bossBanner",
            name = T("Hide boss banner", "隐藏首领横幅"),
            description = T("Suppresses the boss encounter banner while enabled. Changing this option requires a UI reload to fully restore native frames.",
                "启用时隐藏首领遭遇横幅。更改此选项后需要重载界面才能完整恢复原生框架。"),
            group = T("Elements", "界面元素"),
            order = 40,
            default = false,
            reload = true,
            activate = function(ctx)
                local frames = {}
                local names = { "BossBanner", "BossBannerFrame" }
                for _, name in ipairs(names) do
                    local frame = GetGlobal(name)
                    if IsHideable(frame) then
                        frames[#frames + 1] = frame
                        ctx:HookScript(frame, "OnShow", function(showing)
                            local target = showing or frame
                            if IsHideable(target) then
                                pcall(target.Hide, target)
                            end
                        end)
                    end
                end
                local function HideAll()
                    for _, frame in ipairs(frames) do
                        pcall(frame.Hide, frame)
                    end
                end
                HideAll()
                ctx:RegisterEvent("ENCOUNTER_START", function()
                    ctx:NewTimer(0, HideAll)
                end)
            end,
        },
        {
            id = "uielements.errors",
            name = T("Hide UI errors", "隐藏界面错误"),
            description = T("Makes the UI errors frame invisible while enabled and restores its alpha when disabled.",
                "启用时隐藏界面错误提示框，关闭时恢复其透明度。"),
            group = T("Elements", "界面元素"),
            order = 50,
            default = false,
            activate = function(ctx)
                local function Apply()
                    local frame = GetGlobal("UIErrorsFrame")
                    if IsFrameObject(frame) then
                        SetRememberedAlpha(frame, 0)
                    end
                end
                Apply()
                ctx:RegisterEvent("PLAYER_ENTERING_WORLD", Apply)
                ctx:RegisterEvent("UI_ERROR_MESSAGE", Apply)
                ctx:AddCleanup(function()
                    local frame = GetGlobal("UIErrorsFrame")
                    if IsFrameObject(frame) then
                        RestoreRememberedAlpha(frame)
                    end
                end)
            end,
        },
    },
})
