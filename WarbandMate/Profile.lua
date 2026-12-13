local addonName, ns = ...
local L = ns.L

local Profile = {}
ns.Profile = Profile
ns:RegisterModule("Profile", Profile)

Profile.PROFILE_PREFIX = "WARBANDMATEP1:"
Profile.VERSION = 1
Profile.KIND = "warbandmate-profile"
Profile.ACTION_SLOT_MIN = 1
Profile.ACTION_SLOT_MAX = 180
Profile.ACTION_SLOT_EXCLUDED_MIN = 121
Profile.ACTION_SLOT_EXCLUDED_MAX = 144
Profile.MAX_BACKUPS = 20
Profile.MAX_SAVED = 50

local MacroConsts = Constants and Constants.MacroConsts
local MAX_ACCOUNT_MACROS = MAX_ACCOUNT_MACROS or (MacroConsts and MacroConsts.MAX_ACCOUNT_MACROS) or 120
local MAX_CHARACTER_MACROS = MAX_CHARACTER_MACROS or (MacroConsts and MacroConsts.MAX_CHARACTER_MACROS) or 18

local function InCombat()
    return InCombatLockdown and InCombatLockdown() and true or false
end

local function IsActionSlot(slot)
    return type(slot) == "number"
        and slot >= Profile.ACTION_SLOT_MIN
        and slot <= Profile.ACTION_SLOT_MAX
        and not (slot >= Profile.ACTION_SLOT_EXCLUDED_MIN and slot <= Profile.ACTION_SLOT_EXCLUDED_MAX)
end

local function MacroKey(name, body, perCharacter)
    return tostring(name or "") .. "\0" .. tostring(body or "") .. "\0" .. (perCharacter and "1" or "0")
end

local function GetCharacterInfo()
    local name, realm = UnitName("player")
    local _, classFile = UnitClass("player")
    local specIndex = GetSpecialization and GetSpecialization()
    local specID, specName
    if specIndex and GetSpecializationInfo then
        specID, specName = GetSpecializationInfo(specIndex)
    end
    return {
        name = name,
        realm = realm,
        class = classFile,
        specID = specID,
        specName = specName,
        level = UnitLevel and UnitLevel("player") or 0,
    }
end

local function SafeMacroInfo(id)
    if id == nil then
        return nil
    end
    local ok, name, icon, body = pcall(GetMacroInfo, id)
    if ok and name then
        return name, icon, body
    end
    return nil
end

local function ResolveMacroSlot(slot)
    if InCombat() then
        return nil
    end
    ClearCursor()
    local ok = pcall(PickupAction, slot)
    if not ok then
        return nil
    end
    local cursorType, cursorID = GetCursorInfo()
    local name, body
    if cursorType == "macro" and cursorID then
        name, _, body = SafeMacroInfo(cursorID)
    end
    pcall(PlaceAction, slot)
    ClearCursor()
    return name, body
end

local function CaptureActionBars()
    local entries = {}
    local emptySlots = {}
    for slot = Profile.ACTION_SLOT_MIN, Profile.ACTION_SLOT_MAX do
        if IsActionSlot(slot) then
            local ok, actionType, id, subType = pcall(GetActionInfo, slot)
            if ok and actionType and id then
                local entry = {
                    slot = slot,
                    actionType = actionType,
                    id = id,
                    subType = subType,
                }
                if actionType == "macro" then
                    local name, _, body = SafeMacroInfo(id)
                    if not name then
                        name, body = ResolveMacroSlot(slot)
                    end
                    entry.macroName = name
                    entry.macroBody = body
                    entry.macroPerCharacter = type(id) == "number" and id > MAX_ACCOUNT_MACROS or false
                end
                entries[#entries + 1] = entry
            else
                emptySlots[#emptySlots + 1] = slot
            end
        end
    end
    return { entries = entries, emptySlots = emptySlots }
end

local function CaptureMacros()
    local entries = {}
    local globalCount, perCharCount = GetNumMacros()
    for index = 1, globalCount do
        local name, icon, body = SafeMacroInfo(index)
        if name then
            entries[#entries + 1] = {
                name = name,
                icon = icon,
                body = body or "",
                perCharacter = false,
            }
        end
    end
    for index = MAX_ACCOUNT_MACROS + 1, MAX_ACCOUNT_MACROS + perCharCount do
        local name, icon, body = SafeMacroInfo(index)
        if name then
            entries[#entries + 1] = {
                name = name,
                icon = icon,
                body = body or "",
                perCharacter = true,
            }
        end
    end
    return { entries = entries }
end

local function ResolveMacroBinding(command)
    local token = command and command:match("^MACRO%s+(.+)$")
    if not token then
        return nil
    end
    local index = tonumber(token)
    if not index then
        index = GetMacroIndexByName and GetMacroIndexByName(token)
    end
    if not index or index == 0 then
        return nil
    end
    local name, _, body = SafeMacroInfo(index)
    if not name then
        return nil
    end
    return {
        name = name,
        body = body or "",
        perCharacter = index > MAX_ACCOUNT_MACROS,
    }
end

local function CaptureBindings()
    local entries = {}
    local count = GetNumBindings and GetNumBindings() or 0
    for index = 1, count do
        local ok, command, category = pcall(GetBinding, index, true)
        if ok and command and command ~= "" then
            local keys = { select(3, GetBinding(index, true)) }
            local cleanKeys = {}
            for keyIndex = 1, #keys do
                local key = keys[keyIndex]
                if type(key) == "string" and key ~= "" then
                    cleanKeys[#cleanKeys + 1] = key
                end
            end
            if #cleanKeys > 0 then
                local entry = {
                    command = command,
                    category = category,
                    keys = cleanKeys,
                }
                local macro = ResolveMacroBinding(command)
                if macro then
                    entry.macroName = macro.name
                    entry.macroBody = macro.body
                    entry.macroPerCharacter = macro.perCharacter
                end
                entries[#entries + 1] = entry
            end
        end
    end
    return {
        set = GetCurrentBindingSet and GetCurrentBindingSet() or 1,
        entries = entries,
    }
end

-- Per-character/system settings worth cloning to same-class characters.
-- Account-wide CVars are harmless to set (they already match); the list is
-- deliberately conservative: display/camera/nameplate/interaction.
local CVAR_WHITELIST = {
    "nameplateMotion",
    "nameplateScale",
    "nameplateMaxDistance",
    "nameplateOccludedAlphaMult",
    "SoftTargetInteract",
    "SoftTargetInteractArc",
    "SoftTargetInteractRange",
    "SoftTargetIconInteract",
    "SoftTargetIconGameObject",
    "autoLootDefault",
    "expandBagBar",
    "cameraBobbingSmooth",
    "rotationInterpolationAmount",
    "MouseRawSpeed",
    "TurnSpeed",
    "cameraYawMoveSpeed",
    "cameraPitchMoveSpeed",
    "groundClutter",
    "particleDensity",
    "spellFlash",
}

local function CaptureCVars()
    local result = {}
    if not GetCVar then
        return result
    end
    for _, name in ipairs(CVAR_WHITELIST) do
        local ok, value = pcall(GetCVar, name)
        if ok and type(value) == "string" then
            result[name] = value
        end
    end
    return result
end

local function ApplyCVars(source)
    local applied = 0
    if type(source) ~= "table" or not SetCVar then
        return applied
    end
    for _, name in ipairs(CVAR_WHITELIST) do
        local value = source[name]
        if type(value) == "string" then
            if pcall(SetCVar, name, value) then
                applied = applied + 1
            end
        end
    end
    return applied
end

-- Edit Mode layouts are account-wide definitions; only the active layout
-- choice is per character, so templates carry the layout by name.
local function CaptureEditModeLayout()
    if not C_EditMode or not C_EditMode.GetLayouts or not C_EditMode.GetActiveLayout then
        return nil
    end
    local ok, layouts = pcall(C_EditMode.GetLayouts)
    if not ok or type(layouts) ~= "table" then
        return nil
    end
    local okActive, active = pcall(C_EditMode.GetActiveLayout)
    if not okActive or type(active) ~= "number" then
        return nil
    end
    local entry = layouts[active]
    if type(entry) == "table" then
        return entry.layoutName or entry.name
    end
    if type(entry) == "string" then
        return entry
    end
    return nil
end

local function ApplyEditModeLayout(name)
    if not name or not C_EditMode or not C_EditMode.GetLayouts or not C_EditMode.SetActiveLayout then
        return false
    end
    local ok, layouts = pcall(C_EditMode.GetLayouts)
    if not ok or type(layouts) ~= "table" then
        return false
    end
    for index, entry in ipairs(layouts) do
        local layoutName = type(entry) == "table" and (entry.layoutName or entry.name) or entry
        if layoutName == name then
            local applied = pcall(C_EditMode.SetActiveLayout, index)
            return applied and true or false
        end
    end
    return false
end

function Profile:Capture(sections)
    sections = sections or {}
    local result = {
        character = GetCharacterInfo(),
    }
    if sections.actionBars ~= false then
        result.actionBars = CaptureActionBars()
    end
    if sections.specBars == true and result.character.specID then
        result.specBars = { [result.character.specID] = CaptureActionBars() }
    end
    if sections.bindings ~= false then
        result.bindings = CaptureBindings()
    end
    if sections.macros ~= false then
        result.macros = CaptureMacros()
    end
    if sections.cvars ~= false then
        result.cvars = CaptureCVars()
    end
    if sections.editMode ~= false then
        result.editModeLayout = CaptureEditModeLayout()
    end
    return result
end

function Profile:Summarize(data)
    data = data or {}
    return {
        actions = data.actionBars and #(data.actionBars.entries or {}) or 0,
        bindings = data.bindings and #(data.bindings.entries or {}) or 0,
        macros = data.macros and #(data.macros.entries or {}) or 0,
    }
end

local function BuildPayload(data, sections, templateInfo)
    local summary = Profile:Summarize(data)
    return {
        v = Profile.VERSION,
        kind = Profile.KIND,
        addonVersion = ns.version,
        interface = select(4, GetBuildInfo()),
        exportedAt = time(),
        character = data.character,
        templateClass = templateInfo and templateInfo.templateClass or nil,
        templateSpecID = templateInfo and templateInfo.templateSpecID or nil,
        isTemplate = templateInfo and templateInfo.isTemplate or nil,
        sections = {
            actionBars = sections.actionBars ~= false,
            bindings = sections.bindings ~= false,
            macros = sections.macros ~= false,
        },
        actionBars = data.actionBars,
        specBars = data.specBars,
        bindings = data.bindings,
        macros = data.macros,
        cvars = data.cvars,
        editModeLayout = data.editModeLayout,
        summary = summary,
    }
end

function Profile:ExportText(sections)
    if InCombat() then
        return nil, nil, L.WM_PROFILE_COMBAT
    end
    sections = sections or { actionBars = true, bindings = true, macros = true }
    local data = self:Capture(sections)
    local summary = self:Summarize(data)
    if summary.actions == 0 and summary.bindings == 0 and summary.macros == 0 then
        return nil, summary, L.WM_PROFILE_EXPORT_EMPTY
    end
    local payload = BuildPayload(data, sections)
    local text, err = ns.Sync:Encode(payload, self.PROFILE_PREFIX)
    if not text then
        return nil, summary, err or L.WM_PROFILE_EXPORT_FAILED
    end
    return text, summary, payload
end

local function SanitizeMacros(source)
    local result = { entries = {} }
    if type(source) ~= "table" or type(source.entries) ~= "table" then
        return result
    end
    for _, entry in ipairs(source.entries) do
        if type(entry) == "table" then
            local name = type(entry.name) == "string" and entry.name or nil
            local body = type(entry.body) == "string" and entry.body or ""
            local icon = entry.icon
            if name and #name > 0 and #name <= 48 and #body <= 255
                and (type(icon) == "number" or type(icon) == "string") then
                result.entries[#result.entries + 1] = {
                    name = name,
                    icon = icon,
                    body = body,
                    perCharacter = entry.perCharacter == true,
                }
            end
            if #result.entries >= 200 then
                break
            end
        end
    end
    return result
end

local function SanitizeActionBars(source)
    local result = { entries = {}, emptySlots = {} }
    if type(source) ~= "table" then
        return result
    end
    if type(source.emptySlots) == "table" then
        for _, slot in ipairs(source.emptySlots) do
            if IsActionSlot(slot) and #result.emptySlots < Profile.ACTION_SLOT_MAX then
                result.emptySlots[#result.emptySlots + 1] = slot
            end
        end
    end
    if type(source.entries) ~= "table" then
        return result
    end
    for _, entry in ipairs(source.entries) do
        if type(entry) == "table" and IsActionSlot(entry.slot) then
            local actionType = type(entry.actionType) == "string" and entry.actionType or nil
            local id = entry.id
            if actionType and (type(id) == "number" or type(id) == "string") then
                local clean = {
                    slot = entry.slot,
                    actionType = actionType,
                    id = id,
                    subType = type(entry.subType) == "string" and entry.subType or nil,
                    macroName = type(entry.macroName) == "string" and entry.macroName or nil,
                    macroBody = type(entry.macroBody) == "string" and entry.macroBody or nil,
                    macroPerCharacter = entry.macroPerCharacter == true,
                }
                result.entries[#result.entries + 1] = clean
            end
            if #result.entries >= Profile.ACTION_SLOT_MAX then
                break
            end
        end
    end
    return result
end

local function SanitizeBindings(source)
    local result = { entries = {} }
    if type(source) ~= "table" or type(source.entries) ~= "table" then
        return result
    end
    for _, entry in ipairs(source.entries) do
        if type(entry) == "table" and type(entry.command) == "string" and #entry.command > 0 and #entry.command <= 200 then
            local keys = {}
            if type(entry.keys) == "table" then
                for _, key in ipairs(entry.keys) do
                    if type(key) == "string" and #key > 0 and #key <= 50 then
                        keys[#keys + 1] = key
                    end
                    if #keys >= 8 then
                        break
                    end
                end
            end
            if #keys > 0 then
                result.entries[#result.entries + 1] = {
                    command = entry.command,
                    category = type(entry.category) == "string" and entry.category or nil,
                    keys = keys,
                    macroName = type(entry.macroName) == "string" and entry.macroName or nil,
                    macroBody = type(entry.macroBody) == "string" and entry.macroBody or nil,
                    macroPerCharacter = entry.macroPerCharacter == true,
                }
            end
            if #result.entries >= 500 then
                break
            end
        end
    end
    result.set = tonumber(source.set) or 1
    return result
end

local function SanitizeSpecBars(source)
    local result = {}
    if type(source) ~= "table" then
        return result
    end
    local count = 0
    for key, bars in pairs(source) do
        local specID = tonumber(key)
        if specID then
            result[specID] = SanitizeActionBars(bars)
            count = count + 1
            if count >= 4 then
                break
            end
        end
    end
    return result
end

local function SanitizeCVars(source)
    local result = {}
    if type(source) ~= "table" then
        return result
    end
    for _, name in ipairs(CVAR_WHITELIST) do
        local value = source[name]
        if type(value) == "string" and #value <= 64 then
            result[name] = value
        end
    end
    return result
end

local function SanitizePayload(payload)
    if type(payload) ~= "table" or payload.kind ~= Profile.KIND or tonumber(payload.v) ~= Profile.VERSION then
        return nil, L.WM_PROFILE_IMPORT_BAD
    end
    local data = {
        character = type(payload.character) == "table" and payload.character or nil,
        templateClass = type(payload.templateClass) == "string" and payload.templateClass or nil,
        templateSpecID = tonumber(payload.templateSpecID) or nil,
        isTemplate = payload.isTemplate == true,
        specBars = SanitizeSpecBars(payload.specBars),
        cvars = SanitizeCVars(payload.cvars),
        editModeLayout = type(payload.editModeLayout) == "string" and #payload.editModeLayout <= 64 and payload.editModeLayout or nil,
        actionBars = SanitizeActionBars(payload.actionBars),
        bindings = SanitizeBindings(payload.bindings),
        macros = SanitizeMacros(payload.macros),
        sections = type(payload.sections) == "table" and payload.sections or nil,
    }
    return data
end

function Profile:Inspect(text)
    local payload, err = ns.Sync:Decode(text, self.PROFILE_PREFIX)
    if not payload then
        return nil, nil, err or L.WM_PROFILE_IMPORT_BAD
    end
    local data, sanitizeErr = SanitizePayload(payload)
    if not data then
        return nil, nil, sanitizeErr
    end
    local summary = {
        actions = #data.actionBars.entries,
        bindings = #data.bindings.entries,
        macros = #data.macros.entries,
        character = data.character,
        sections = data.sections,
    }
    return payload, summary, data
end

local function PickupSpellSafe(id)
    if C_Spell and C_Spell.PickupSpell then
        return pcall(C_Spell.PickupSpell, id)
    elseif PickupSpell then
        return pcall(PickupSpell, id)
    end
    return false
end

local function PickupItemSafe(id)
    if C_Item and C_Item.PickupItem then
        return pcall(C_Item.PickupItem, id)
    elseif PickupItem then
        return pcall(PickupItem, id)
    end
    return false
end

local function PickupMacroSafe(index)
    if index and index > 0 and PickupMacro then
        return pcall(PickupMacro, index)
    end
    return false
end

local function PickupEquipmentSetSafe(id)
    if not C_EquipmentSet or not C_EquipmentSet.PickupEquipmentSet then
        return false
    end
    if type(id) == "string" and C_EquipmentSet.GetEquipmentSetID then
        id = C_EquipmentSet.GetEquipmentSetID(id)
    end
    if type(id) ~= "number" then
        return false
    end
    return pcall(C_EquipmentSet.PickupEquipmentSet, id)
end

local function PickupMountSafe(id)
    if C_MountJournal and C_MountJournal.GetMountInfoByID then
        local _, spellID = C_MountJournal.GetMountInfoByID(id)
        if spellID then
            return PickupSpellSafe(spellID)
        end
    end
    return false
end

local function PickupPetSafe(id)
    if C_PetJournal and C_PetJournal.PickupPet then
        local ok = pcall(C_PetJournal.PickupPet, id, false)
        if ok and GetCursorInfo() then
            return true
        end
        return pcall(C_PetJournal.PickupPet, id, true)
    end
    return false
end

local function FindMacroIndex(entry, macroMap)
    local key = MacroKey(entry.macroName, entry.macroBody, entry.macroPerCharacter)
    local mapped = macroMap and macroMap[key]
    if mapped then
        return mapped
    end
    if entry.macroName and GetMacroIndexByName then
        local index = GetMacroIndexByName(entry.macroName)
        if index and index > 0 then
            local name, _, body = SafeMacroInfo(index)
            if name == entry.macroName and (not entry.macroBody or body == entry.macroBody) then
                return index
            end
        end
    end
    return nil
end

local function PickupActionEntry(entry, macroMap)
    local actionType = entry.actionType
    if actionType == "spell" or actionType == "flyout" or actionType == "companion" then
        return PickupSpellSafe(entry.id)
    elseif actionType == "item" then
        return PickupItemSafe(entry.id)
    elseif actionType == "macro" then
        local index = FindMacroIndex(entry, macroMap)
        return PickupMacroSafe(index)
    elseif actionType == "equipmentset" then
        return PickupEquipmentSetSafe(entry.id)
    elseif actionType == "summonmount" then
        return PickupMountSafe(entry.id)
    elseif actionType == "summonpet" then
        return PickupPetSafe(entry.id)
    end
    return false
end

local function ClearActionSlot(slot)
    ClearCursor()
    local ok, actionType = pcall(GetActionInfo, slot)
    if ok and actionType then
        pcall(PickupAction, slot)
    end
    ClearCursor()
end

local function ApplyMacros(source, options)
    local summary = { created = 0, updated = 0, skipped = 0, failed = 0, map = {} }
    if not source or type(source.entries) ~= "table" then
        return summary
    end
    local globalCount, perCharCount = GetNumMacros()
    for _, macro in ipairs(source.entries) do
        local existing = GetMacroIndexByName and GetMacroIndexByName(macro.name) or 0
        if existing and existing > 0 then
            local name, icon, body = SafeMacroInfo(existing)
            local key = MacroKey(macro.name, macro.body, macro.perCharacter)
            if name == macro.name and (body or "") == (macro.body or "") then
                summary.skipped = summary.skipped + 1
                summary.map[key] = existing
            elseif options.overwriteMacros then
                local ok = pcall(EditMacro, existing, macro.name, macro.icon or icon, macro.body)
                if ok then
                    summary.updated = summary.updated + 1
                    summary.map[key] = existing
                else
                    summary.failed = summary.failed + 1
                end
            else
                summary.skipped = summary.skipped + 1
            end
        else
            local atLimit = macro.perCharacter and perCharCount >= MAX_CHARACTER_MACROS
                or (not macro.perCharacter and globalCount >= MAX_ACCOUNT_MACROS)
            if atLimit then
                summary.skipped = summary.skipped + 1
            else
                local ok, newIndex = pcall(CreateMacro, macro.name, macro.icon or "INV_Misc_QuestionMark", macro.body, macro.perCharacter)
                if ok and type(newIndex) == "number" and newIndex > 0 then
                    summary.created = summary.created + 1
                    summary.map[MacroKey(macro.name, macro.body, macro.perCharacter)] = newIndex
                    if macro.perCharacter then
                        perCharCount = perCharCount + 1
                    else
                        globalCount = globalCount + 1
                    end
                else
                    summary.failed = summary.failed + 1
                end
            end
        end
    end
    return summary
end

local function ApplyActionBars(source, options, macroMap)
    local summary = { applied = 0, skipped = 0, failed = 0, cleared = 0 }
    if not source or type(source.entries) ~= "table" then
        return summary
    end

    if options.clearActionBars then
        for slot = Profile.ACTION_SLOT_MIN, Profile.ACTION_SLOT_MAX do
            if IsActionSlot(slot) then
                ClearActionSlot(slot)
                summary.cleared = summary.cleared + 1
            end
        end
    elseif type(source.emptySlots) == "table" then
        for _, slot in ipairs(source.emptySlots) do
            if IsActionSlot(slot) then
                ClearActionSlot(slot)
                summary.cleared = summary.cleared + 1
            end
        end
    end

    for _, entry in ipairs(source.entries) do
        if IsActionSlot(entry.slot) then
            ClearCursor()
            local ok = PickupActionEntry(entry, macroMap)
            if ok and GetCursorInfo() then
                local placed = pcall(PlaceAction, entry.slot)
                ClearCursor()
                if placed then
                    summary.applied = summary.applied + 1
                else
                    summary.failed = summary.failed + 1
                end
            else
                ClearCursor()
                summary.skipped = summary.skipped + 1
            end
        else
            summary.skipped = summary.skipped + 1
        end
    end
    return summary
end

local function ResolveBindingCommand(entry, macroMap)
    if not entry.macroName then
        return entry.command
    end
    local index = macroMap and macroMap[MacroKey(entry.macroName, entry.macroBody, entry.macroPerCharacter)]
    if not index and GetMacroIndexByName then
        index = GetMacroIndexByName(entry.macroName)
    end
    if index and index > 0 then
        return "MACRO " .. tostring(index)
    end
    return nil
end

local function ApplyBindings(source, options, macroMap)
    local summary = { applied = 0, skipped = 0, failed = 0, cleared = 0 }
    if not source or type(source.entries) ~= "table" then
        return summary
    end

    local preserved = {}
    if options.clearBindings then
        local count = GetNumBindings and GetNumBindings() or 0
        for index = 1, count do
            local ok, command = pcall(GetBinding, index, true)
            if ok and command and command:match("^WARBANDMATE") then
                local keys = { select(3, GetBinding(index, true)) }
                preserved[command] = keys
            end
        end
        for index = count, 1, -1 do
            local ok, command = pcall(GetBinding, index, true)
            if ok and command then
                local keys = { select(3, GetBinding(index, true)) }
                for keyIndex = 1, #keys do
                    local key = keys[keyIndex]
                    if type(key) == "string" and key ~= "" then
                        pcall(SetBinding, key)
                        summary.cleared = summary.cleared + 1
                    end
                end
            end
        end
    end

    for _, entry in ipairs(source.entries) do
        local command = ResolveBindingCommand(entry, macroMap)
        if command then
            for _, key in ipairs(entry.keys) do
                local ok, result = pcall(SetBinding, key, command)
                if ok and result ~= false then
                    summary.applied = summary.applied + 1
                else
                    summary.failed = summary.failed + 1
                end
            end
        else
            summary.skipped = summary.skipped + #(entry.keys or {})
        end
    end

    if options.clearBindings then
        for command, keys in pairs(preserved) do
            for _, key in ipairs(keys) do
                if type(key) == "string" and key ~= "" then
                    pcall(SetBinding, key, command)
                end
            end
        end
    end

    if SaveBindings and GetCurrentBindingSet then
        pcall(SaveBindings, GetCurrentBindingSet())
    end
    return summary
end

function Profile:ApplyData(data, options)
    options = options or {}
    if InCombat() then
        return false, L.WM_PROFILE_COMBAT
    end
    if not data then
        return false, L.WM_PROFILE_IMPORT_BAD
    end

    local settings = self:GetSettings()
    local shouldBackup = options.backup == true or (options.backup ~= false and settings.autoBackup ~= false)
    if shouldBackup and self:CreateBackup(L.WM_PROFILE_REASON_IMPORT) == false then
        return false, L.WM_PROFILE_COMBAT
    end

    local macroSummary = { created = 0, updated = 0, skipped = 0, failed = 0, map = {} }
    if options.macros ~= false then
        macroSummary = ApplyMacros(data.macros, options)
    end

    local actionSummary = { applied = 0, skipped = 0, failed = 0, cleared = 0 }
    if options.actionBars ~= false then
        local barsSource = data.actionBars
        if type(data.specBars) == "table" then
            local specID = GetCharacterInfo().specID
            if specID and data.specBars[specID] then
                barsSource = data.specBars[specID]
            end
        end
        actionSummary = ApplyActionBars(barsSource, options, macroSummary.map)
    end

    local bindingSummary = { applied = 0, skipped = 0, failed = 0, cleared = 0 }
    if options.bindings ~= false then
        bindingSummary = ApplyBindings(data.bindings, options, macroSummary.map)
    end

    local cvarApplied = 0
    if options.cvars ~= false and data.cvars then
        cvarApplied = ApplyCVars(data.cvars)
    end

    local editModeApplied = false
    if options.editMode ~= false and data.editModeLayout then
        editModeApplied = ApplyEditModeLayout(data.editModeLayout)
    end

    if ns.UI then
        ns.UI:RequestRefresh()
    end

    return true, {
        macros = macroSummary,
        actionBars = actionSummary,
        bindings = bindingSummary,
        cvars = cvarApplied,
        editMode = editModeApplied,
        skipped = macroSummary.skipped + actionSummary.skipped + bindingSummary.skipped,
    }
end

function Profile:ImportText(text, options)
    local payload, summary, data = self:Inspect(text)
    if not payload then
        return false, summary, data
    end
    if not options then
        options = {}
    end
    options.actionBars = options.actionBars ~= false
    options.bindings = options.bindings ~= false
    options.macros = options.macros ~= false
    if not options.actionBars and not options.bindings and not options.macros then
        return false, nil, L.WM_PROFILE_SECTION_EMPTY
    end
    local ok, result = self:ApplyData(data, options)
    if ok and data.isTemplate and data.templateClass then
        self:SaveImportedTemplate(data)
    end
    return ok, result
end

function Profile:GetSettings()
    if not ns.db.profiles then
        ns.db.profiles = {}
    end
    if not ns.db.profiles.settings then
        ns.db.profiles.settings = {}
    end
    local settings = ns.db.profiles.settings
    if settings.autoBackup == nil then
        settings.autoBackup = true
    end
    if settings.autoBackupOnLogin == nil then
        settings.autoBackupOnLogin = false
    end
    if tonumber(settings.maxBackups) == nil then
        settings.maxBackups = self.MAX_BACKUPS
    end
    return settings
end

function Profile:CreateBackup(reason)
    if InCombat() then
        return false, L.WM_PROFILE_COMBAT
    end
    local settings = self:GetSettings()
    local data = self:Capture({ actionBars = true, bindings = true, macros = true })
    local summary = self:Summarize(data)
    local record = {
        id = tostring(time()) .. ":" .. tostring(math.random(1000, 9999)),
        time = time(),
        reason = reason or L.WM_PROFILE_REASON_MANUAL,
        character = data.character,
        summary = summary,
        data = data,
    }
    if not ns.db.profiles.backups then
        ns.db.profiles.backups = {}
    end
    table.insert(ns.db.profiles.backups, 1, record)
    local maxBackups = tonumber(settings.maxBackups) or self.MAX_BACKUPS
    while #ns.db.profiles.backups > maxBackups do
        table.remove(ns.db.profiles.backups)
    end
    if ns.UI then
        ns.UI:RequestRefresh()
    end
    return record
end

function Profile:GetBackups()
    if not ns.db or not ns.db.profiles then
        return {}
    end
    return ns.db.profiles.backups or {}
end

function Profile:GetBackup(id)
    for _, record in ipairs(self:GetBackups()) do
        if record.id == id then
            return record
        end
    end
    return nil
end

function Profile:DeleteBackup(id)
    local backups = self:GetBackups()
    for index = #backups, 1, -1 do
        if backups[index].id == id then
            table.remove(backups, index)
            return true
        end
    end
    return false
end

function Profile:RestoreBackup(id)
    local record = self:GetBackup(id)
    if not record then
        return false, L.WM_PROFILE_BACKUP_MISSING
    end
    return self:ApplyData(record.data, {
        actionBars = true,
        bindings = true,
        macros = true,
        overwriteMacros = true,
        clearActionBars = false,
        clearBindings = true,
        backup = true,
    })
end

function Profile:SaveCurrent(name, sections)
    if InCombat() then
        return false, L.WM_PROFILE_COMBAT
    end
    sections = sections or { actionBars = true, bindings = true, macros = true }
    local data = self:Capture(sections)
    local summary = self:Summarize(data)
    local record = {
        id = tostring(time()) .. ":" .. tostring(math.random(1000, 9999)),
        name = name,
        time = time(),
        character = data.character,
        summary = summary,
        sections = {
            actionBars = sections.actionBars ~= false,
            bindings = sections.bindings ~= false,
            macros = sections.macros ~= false,
        },
        data = data,
    }
    if not ns.db.profiles.saved then
        ns.db.profiles.saved = {}
    end
    table.insert(ns.db.profiles.saved, 1, record)
    while #ns.db.profiles.saved > self.MAX_SAVED do
        table.remove(ns.db.profiles.saved)
    end
    return record
end

function Profile:GetSavedProfiles()
    if not ns.db or not ns.db.profiles then
        return {}
    end
    return ns.db.profiles.saved or {}
end

function Profile:GetSaved(id)
    for _, record in ipairs(self:GetSavedProfiles()) do
        if record.id == id then
            return record
        end
    end
    return nil
end

function Profile:DeleteSaved(id)
    local saved = self:GetSavedProfiles()
    for index = #saved, 1, -1 do
        if saved[index].id == id then
            table.remove(saved, index)
            return true
        end
    end
    return false
end

function Profile:LoadSaved(id)
    local record = self:GetSaved(id)
    if not record then
        return false, L.WM_PROFILE_SAVED_MISSING
    end
    return self:ApplyData(record.data, {
        actionBars = record.sections and record.sections.actionBars ~= false,
        bindings = record.sections and record.sections.bindings ~= false,
        macros = record.sections and record.sections.macros ~= false,
        overwriteMacros = false,
        clearActionBars = false,
        clearBindings = false,
        backup = true,
    })
end

-- Class templates: a saved profile marked for one class (optionally one
-- specialization). Same-class duplicates on the warband pick the template up
-- automatically on login (TryAutoApplyTemplate), so visiting each character
-- once is enough to clone bars/bindings/macros everywhere.

function Profile:GetPendingTemplateChars(record)
    if not record or not record.templateClass or not ns.Roster then
        return 0
    end
    local settings = self:GetSettings()
    local applied = settings.appliedTemplates or {}
    local count = 0
    for _, char in ipairs(ns.Roster:GetAllCharacters()) do
        if char.classFile == record.templateClass and applied[char.key] ~= record.id then
            count = count + 1
        end
    end
    return count
end

function Profile:MarkAsTemplate(id)
    local record = self:GetSaved(id)
    if not record then
        return false
    end
    local classFile = record.character and record.character.class
    if not classFile then
        return false
    end
    local specID = record.character and record.character.specID
    for _, other in ipairs(self:GetSavedProfiles()) do
        if other.isTemplate and other.templateClass == classFile and other.templateSpecID == specID then
            other.isTemplate = nil
        end
    end
    record.isTemplate = true
    record.templateClass = classFile
    record.templateSpecID = specID

    -- Refresh spec-scoped bars/CVars/Edit Mode from the current character
    -- when it is the template's class, so re-marking after a spec switch
    -- accumulates that specialization's bars into the same template.
    local current = GetCharacterInfo()
    if current.class == classFile then
        record.data = record.data or {}
        record.data.specBars = record.data.specBars or {}
        if current.specID then
            record.data.specBars[current.specID] = CaptureActionBars()
        end
        record.data.cvars = CaptureCVars()
        record.data.editModeLayout = CaptureEditModeLayout()
    end

    local pending = self:GetPendingTemplateChars(record)
    if pending > 0 then
        ns:Print(string.format(L.WM_PROFILE_TEMPLATE_PENDING_COUNT, pending))
    end
    return record
end

function Profile:GetClassTemplate(classFile, specID)
    if not classFile then
        return nil
    end
    local classMatch
    for _, record in ipairs(self:GetSavedProfiles()) do
        if record.isTemplate and record.templateClass == classFile then
            if specID and record.templateSpecID == specID then
                return record
            end
            classMatch = classMatch or record
        end
    end
    return classMatch
end

function Profile:ApplyClassTemplate(classFile, specID)
    local record = self:GetClassTemplate(classFile, specID)
    if not record then
        return false
    end
    return self:ApplyData(record.data, {
        actionBars = true,
        bindings = true,
        macros = true,
        overwriteMacros = true,
        clearActionBars = false,
        clearBindings = true,
        backup = true,
    })
end

function Profile:TryAutoApplyTemplate()
    if InCombat() then
        return false
    end
    if not ns.Roster or not ns.Roster.GetCurrentKey then
        return false
    end
    local info = GetCharacterInfo()
    local record = self:GetClassTemplate(info.class, info.specID)
    if not record then
        return false
    end
    local charKey = ns.Roster:GetCurrentKey()
    if not charKey then
        return false
    end
    local settings = self:GetSettings()
    settings.appliedTemplates = settings.appliedTemplates or {}
    if settings.appliedTemplates[charKey] == record.id then
        return false
    end
    local ok = self:ApplyClassTemplate(info.class, info.specID)
    if ok then
        settings.appliedTemplates[charKey] = record.id
        ns:Print(string.format(L.WM_PROFILE_TEMPLATE_APPLIED, record.name or ""))
        if ns.UI then
            ns.UI:RequestRefresh()
        end
    end
    return ok
end

function Profile:SaveImportedTemplate(data)
    if not data or not data.templateClass then
        return false
    end
    if not ns.db.profiles.saved then
        ns.db.profiles.saved = {}
    end
    local saved = ns.db.profiles.saved
    for index = #saved, 1, -1 do
        local other = saved[index]
        if other.isTemplate and other.templateClass == data.templateClass
            and other.templateSpecID == data.templateSpecID then
            table.remove(saved, index)
        end
    end
    local className = ns.Data and data.templateClass and ns.Data:GetClassName(nil, data.templateClass) or data.templateClass
    local record = {
        id = tostring(time()) .. ":" .. tostring(math.random(1000, 9999)),
        name = string.format(L.WM_PROFILE_TEMPLATE_META, className),
        time = time(),
        character = data.character,
        summary = self:Summarize(data),
        sections = { actionBars = true, bindings = true, macros = true },
        data = data,
        isTemplate = true,
        templateClass = data.templateClass,
        templateSpecID = data.templateSpecID,
    }
    table.insert(saved, 1, record)
    while #saved > self.MAX_SAVED do
        table.remove(saved)
    end
    local pending = self:GetPendingTemplateChars(record)
    if pending > 0 then
        ns:Print(string.format(L.WM_PROFILE_TEMPLATE_PENDING_COUNT, pending))
    end
    return record
end

function Profile:ExportSaved(id)
    local record = self:GetSaved(id)
    if not record then
        return nil, L.WM_PROFILE_SAVED_MISSING
    end
    local sections = record.sections or { actionBars = true, bindings = true, macros = true }
    local payload = BuildPayload(record.data, sections, {
        templateClass = record.templateClass,
        templateSpecID = record.templateSpecID,
        isTemplate = record.isTemplate,
    })
    local text, err = ns.Sync:Encode(payload, self.PROFILE_PREFIX)
    if not text then
        return nil, err or L.WM_PROFILE_EXPORT_FAILED
    end
    return text
end

function Profile:OnEnable()
    ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
        local settings = self:GetSettings()
        if not settings.autoBackupOnLogin or self.loginBackupDone then
            return
        end
        self.loginBackupDone = true
        C_Timer.After(5, function()
            if not InCombat() then
                self:CreateBackup(L.WM_PROFILE_REASON_LOGIN)
            end
        end)
    end)

    local function QueueAutoApply()
        C_Timer.After(1, function()
            if not InCombat() then
                self:TryAutoApplyTemplate()
            end
        end)
    end
    ns:RegisterEvent("PLAYER_ENTERING_WORLD", QueueAutoApply)
    ns:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED", function(_, unit)
        if unit == "player" then
            QueueAutoApply()
        end
    end)
end
