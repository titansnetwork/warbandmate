local addonName, ns = ...
local L = ns.L

local Teleport = {}
ns.Teleport = Teleport

local KEYWORDS = {
    "teleport", "portal", "hearth", "wormhole", "gateway", "waygate",
    "transporter", "warp", "rift", "tunnel", "shortcut", "path of",
    "ripper", "deepholm", "recall", "waystone",
    "传送", "传送门", "炉石", "虫洞", "传送器", "空间撕裂", "深岩之洲",
    "折跃", "裂隙", "通道", "捷径", "之路", "路径", "之门", "返回", "回城",
}

local EXTRA_SPELLS = {
    50977,  -- Death Gate
    556,    -- Astral Recall
    193753, -- Dreamwalk
    126892, -- Zen Pilgrimage
}

local function Matches(name)
    if not name then
        return false
    end
    local lowered = string.lower(name)
    for _, keyword in ipairs(KEYWORDS) do
        if string.find(lowered, keyword, 1, true) then
            return true
        end
    end
    return false
end

local function GetSpellName(spellID)
    if C_Spell and C_Spell.GetSpellName then
        local ok, name = pcall(C_Spell.GetSpellName, spellID)
        if ok then
            return name
        end
    end
    if GetSpellInfo then
        local ok, name = pcall(GetSpellInfo, spellID)
        if ok then
            return name
        end
    end
    return nil
end

local function IsPassiveSpell(spellID)
    if C_Spell and C_Spell.IsSpellPassive then
        local ok, passive = pcall(C_Spell.IsSpellPassive, spellID)
        if ok then
            return passive and true or false
        end
    end
    local global = rawget(_G, "IsPassiveSpell")
    if global then
        local ok, passive = pcall(global, spellID)
        if ok then
            return passive and true or false
        end
    end
    return false
end

local function IsKnownSpell(spellID)
    if IsPlayerSpell then
        local ok, known = pcall(IsPlayerSpell, spellID)
        if ok then
            return known and true or false
        end
    end
    if C_SpellBook and C_SpellBook.IsSpellKnown then
        local ok, known = pcall(C_SpellBook.IsSpellKnown, spellID)
        if ok then
            return known and true or false
        end
    end
    return false
end

local function GetContainerItem(bag, slot)
    local getInfo = (C_Container and C_Container.GetContainerItemInfo) or GetContainerItemInfo
    if not getInfo then
        return nil
    end
    local ok, info = pcall(getInfo, bag, slot)
    if not ok or type(info) ~= "table" then
        return nil
    end
    return info
end

local function GetContainerSlots(bag)
    if not C_Container or not C_Container.GetContainerNumSlots then
        return 0
    end
    local ok, slots = pcall(C_Container.GetContainerNumSlots, bag)
    return ok and slots or 0
end

function Teleport:GetSpellEntries()
    local entries = {}
    local seen = {}

    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
        local okLines, lines = pcall(C_SpellBook.GetNumSpellBookSkillLines)
        if okLines and type(lines) == "number" then
            for lineIndex = 1, lines do
                local okLine, line = pcall(C_SpellBook.GetSpellBookSkillLineInfo, lineIndex)
                if okLine and type(line) == "table" then
                    local offset = line.itemIndexOffset or 0
                    local count = line.numSpellBookItems or 0
                    for slotIndex = offset + 1, offset + count do
                        local okItem, item = pcall(C_SpellBook.GetSpellBookItemInfo, slotIndex, 0)
                        if okItem and type(item) == "table" and item.itemType == 1 and item.actionID then
                            local name = GetSpellName(item.actionID)
                            if name and Matches(name) and not seen[item.actionID]
                                and not IsPassiveSpell(item.actionID) then
                                seen[item.actionID] = true
                                entries[#entries + 1] = {
                                    key = "spell:" .. tostring(item.actionID),
                                    kind = "spell",
                                    id = item.actionID,
                                    name = name,
                                    icon = item.iconID,
                                }
                            end
                        end
                    end
                end
            end
        end
    end

    for _, spellID in ipairs(EXTRA_SPELLS) do
        if not seen[spellID] and IsKnownSpell(spellID) and not IsPassiveSpell(spellID) then
            local name = GetSpellName(spellID)
            if name then
                local icon
                if C_Spell and C_Spell.GetSpellTexture then
                    local okIcon, texture = pcall(C_Spell.GetSpellTexture, spellID)
                    if okIcon then
                        icon = texture
                    end
                end
                seen[spellID] = true
                entries[#entries + 1] = {
                    key = "spell:" .. tostring(spellID),
                    kind = "spell",
                    id = spellID,
                    name = name,
                    icon = icon,
                }
            end
        end
    end

    return entries
end

function Teleport:GetToyEntries()
    local entries = {}
    local toyBox = C_ToyBox
    if not toyBox or not toyBox.GetToyFromIndex or not toyBox.GetToyInfo then
        return entries
    end

    local total = 0
    if toyBox.GetNumToys then
        local ok, value = pcall(toyBox.GetNumToys)
        if ok and type(value) == "number" then
            total = math.max(total, value)
        end
    end
    if toyBox.GetNumTotalDisplayedToys then
        local ok, value = pcall(toyBox.GetNumTotalDisplayedToys)
        if ok and type(value) == "number" then
            total = math.max(total, value)
        end
    end
    if total <= 0 then
        return entries
    end

    for index = 1, total do
        local okID, itemID = pcall(toyBox.GetToyFromIndex, index)
        if okID and type(itemID) == "number" and itemID > 0 then
            local okInfo, _, name, icon = pcall(toyBox.GetToyInfo, itemID)
            if okInfo and name and Matches(name) then
                entries[#entries + 1] = {
                    key = "toy:" .. tostring(itemID),
                    kind = "toy",
                    id = itemID,
                    name = name,
                    icon = icon,
                }
            end
        end
    end
    return entries
end

function Teleport:GetItemEntries()
    local entries = {}
    local maxBag = NUM_BAG_SLOTS or 4
    for bag = 0, maxBag do
        local slots = GetContainerSlots(bag)
        for slot = 1, slots do
            local info = GetContainerItem(bag, slot)
            if info and info.itemID then
                local name = info.itemName
                if not name then
                    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
                    if getInfo then
                        local ok, itemName = pcall(getInfo, info.itemID)
                        if ok then
                            name = itemName
                        end
                    end
                end
                if Matches(name) then
                    entries[#entries + 1] = {
                        key = string.format("item:%d:%d", bag, slot),
                        kind = "item",
                        id = info.itemID,
                        bag = bag,
                        slot = slot,
                        name = name,
                        icon = info.iconFileID,
                        quantity = info.stackCount or 1,
                    }
                end
            end
        end
    end
    return entries
end

function Teleport:Scan()
    local entries = self:GetSpellEntries()
    for _, entry in ipairs(self:GetToyEntries()) do
        entries[#entries + 1] = entry
    end
    for _, entry in ipairs(self:GetItemEntries()) do
        entries[#entries + 1] = entry
    end
    table.sort(entries, function(a, b)
        if a.kind ~= b.kind then
            return a.kind == "spell"
        end
        return tostring(a.name or "") < tostring(b.name or "")
    end)
    self.entries = entries
    return #entries
end

function Teleport:GetEntries()
    if not self.entries then
        self:Scan()
    end
    return self.entries or {}
end

function Teleport:Use(entry)
    if not entry then
        return false, L.WM_TP_FAILED
    end
    if InCombatLockdown and InCombatLockdown() then
        return false, L.WM_TP_COMBAT
    end

    if entry.kind == "spell" then
        if not CastSpellByID then
            return false, L.WM_TP_FAILED
        end
        local ok = pcall(CastSpellByID, entry.id)
        return ok, ok and nil or L.WM_TP_FAILED
    end

    if entry.kind == "toy" then
        if not UseToy then
            return false, L.WM_TP_FAILED
        end
        local ok = pcall(UseToy, entry.id)
        return ok, ok and nil or L.WM_TP_FAILED
    end

    if entry.kind == "item" then
        local useItem = (C_Container and C_Container.UseContainerItem) or UseContainerItem
        if not useItem then
            return false, L.WM_TP_FAILED
        end
        local ok = pcall(useItem, entry.bag, entry.slot)
        return ok, ok and nil or L.WM_TP_FAILED
    end

    return false, L.WM_TP_FAILED
end

function Teleport:RegisterStream()
    if not WarbandMateAPI or not WarbandMateAPI.DataHub then
        return
    end
    WarbandMateAPI.DataHub:RegisterStream({
        id = "teleport.entries",
        version = 1,
        title = L.WM_TP_TITLE,
        poll = 20,
        collect = function(ctx)
            for _, entry in ipairs(Teleport:GetEntries()) do
                ctx.acquireRow({
                    key = entry.key,
                    kind = entry.kind,
                    id = entry.id,
                    name = entry.name,
                })
            end
        end,
    })
end

function Teleport:RegisterService()
    if not WarbandMateAPI or not WarbandMateAPI.RegisterService then
        return
    end
    WarbandMateAPI:RegisterService("teleport", {
        Scan = function()
            return Teleport:Scan()
        end,
        GetEntries = function()
            return Teleport:GetEntries()
        end,
        Use = function(_, entry)
            return Teleport:Use(entry)
        end,
    })
end

if WarbandMateAPI and WarbandMateAPI.RegisterEvent then
    for _, event in ipairs({ "SPELLS_CHANGED", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED" }) do
        WarbandMateAPI:RegisterEvent(event, function()
            if WarbandMateAPI.RequestRefresh then
                WarbandMateAPI:RequestRefresh()
            end
        end)
    end
end

Teleport:RegisterStream()
Teleport:RegisterService()
