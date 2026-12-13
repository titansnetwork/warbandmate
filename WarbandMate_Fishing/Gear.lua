local addonName, ns = ...
local L = ns.L

local Gear = {}
ns.Gear = Gear
ns:RegisterModule("Gear", Gear)

Gear.savedWeapons = nil
Gear.equippedPoleID = nil
Gear.appliedLureID = nil
Gear.pendingRestore = false

local function IsFishingPole(itemID)
    if not itemID then
        return false
    end
    local _, _, _, _, _, _, subclassID = C_Item.GetItemInfoInstant(itemID)
    return subclassID == Enum.ItemWeaponSubclass.Fishingpole
end

function Gear:GetEquippedPole()
    local itemID = GetInventoryItemID("player", INVSLOT_MAINHAND)
    if IsFishingPole(itemID) then
        return itemID
    end
    return nil
end

function Gear:FindPoleInBags()
    local bestID
    local bestItemLevel = -1
    local bagCount = NUM_BAG_SLOTS or 4

    for bag = 0, bagCount do
        local slots = C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, slots do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID and IsFishingPole(info.itemID) then
                local _, _, _, itemLevel = C_Item.GetItemInfo(info.itemID)
                itemLevel = itemLevel or 0
                if itemLevel > bestItemLevel then
                    bestID = info.itemID
                    bestItemLevel = itemLevel
                end
            end
        end
    end

    return bestID
end

function Gear:IsLureActive(itemID)
    local _, spellID = C_Item.GetItemSpell(itemID)
    if not spellID then
        return false
    end
    local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spellID)
    return ok and aura ~= nil
end

function Gear:FindLure()
    if not ns.settings.autoLure then
        return nil
    end

    for _, itemID in ipairs(ns.settings.lurePriority or {}) do
        if C_Item.GetItemCount(itemID) > 0 and not self:IsLureActive(itemID) then
            return itemID
        end
    end

    return nil
end

function Gear:BuildCastMacro()
    if not ns.settings.enabled then
        return nil
    end

    local fishing = ns.Fishing
    local spellName = fishing and fishing:GetSpellName() or "Fishing"
    local poleID
    local lureID

    if ns.settings.autoEquipPole and not self:GetEquippedPole() then
        poleID = self:FindPoleInBags()
        if not poleID then
            ns:Debug(L.WM_FISH_GEAR_NO_POLE)
        end
    end

    if ns.settings.autoLure then
        lureID = self:FindLure()
        if not lureID then
            ns:Debug(L.WM_FISH_GEAR_NO_LURE)
        end
    end

    if not poleID and not lureID then
        return nil
    end

    local lines = { "#showtooltip " .. spellName }

    if poleID then
        self.savedWeapons = {
            main = GetInventoryItemID("player", INVSLOT_MAINHAND),
            off = GetInventoryItemID("player", INVSLOT_OFFHAND),
        }
        self.equippedPoleID = poleID
        lines[#lines + 1] = "/equip item:" .. poleID
    end

    if lureID then
        self.appliedLureID = lureID
        lines[#lines + 1] = "/use item:" .. lureID
    end

    lines[#lines + 1] = "/cast " .. spellName
    return table.concat(lines, "\n")
end

function Gear:RestoreWeapons()
    if not self.savedWeapons then
        self.pendingRestore = false
        return
    end

    local mainNow = GetInventoryItemID("player", INVSLOT_MAINHAND)
    if self.equippedPoleID and mainNow ~= self.equippedPoleID then
        -- The player changed weapons manually; do not override their choice.
        self.savedWeapons = nil
        self.equippedPoleID = nil
        self.appliedLureID = nil
        self.pendingRestore = false
        return
    end

    local failed = false
    local saved = self.savedWeapons

    if saved.main then
        local ok = pcall(C_Item.EquipItemByName, saved.main)
        if not ok then
            failed = true
        end
    end

    if saved.off then
        local ok = pcall(C_Item.EquipItemByName, saved.off, INVSLOT_OFFHAND)
        if not ok then
            failed = true
        end
    end

    mainNow = GetInventoryItemID("player", INVSLOT_MAINHAND)
    if saved.main and mainNow ~= saved.main then
        failed = true
    end

    if failed then
        if InCombatLockdown() then
            self.pendingRestore = true
            ns:Debug(L.WM_FISH_GEAR_WEAPONS_DEFERRED)
            return
        end
        ns:Debug("weapon restore failed")
    else
        ns:Debug(L.WM_FISH_GEAR_WEAPONS_RESTORED)
    end

    self.savedWeapons = nil
    self.equippedPoleID = nil
    self.appliedLureID = nil
    self.pendingRestore = false
end

function Gear:OnCastFinished()
    -- Keep the pole equipped between casts; restoring on every cast would
    -- cause unnecessary weapon swaps while chain fishing.
end

function Gear:OnSessionEnd()
    if ns.settings.restoreWeapons then
        self:RestoreWeapons()
    else
        self.savedWeapons = nil
        self.equippedPoleID = nil
        self.appliedLureID = nil
        self.pendingRestore = false
    end
end

function Gear:OnCombatStart()
    if ns.settings.restoreWeapons and self.savedWeapons then
        self:RestoreWeapons()
    end
end

function Gear:OnCombatEnd()
    if self.pendingRestore then
        self:RestoreWeapons()
    end
end

function Gear:GetActiveLure()
    for _, itemID in ipairs(ns.settings.lurePriority or {}) do
        local _, spellID = C_Item.GetItemSpell(itemID)
        if spellID then
            local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spellID)
            if ok and aura then
                local name = C_Item.GetItemInfo(itemID)
                return itemID, name or ("item:" .. itemID)
            end
        end
    end
    return nil
end

function Gear:OnDisable()
    if self.savedWeapons then
        self:RestoreWeapons()
    end
end
