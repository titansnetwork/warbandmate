local addonName, ns = ...
local L = ns.L

local Inventory = {}
ns.Inventory = Inventory

local SCHEMA_VERSION = 1
local MAX_ITEMS_PER_CHAR = 2000
local MAX_STREAM_ROWS = 500

local defaults = {
    schemaVersion = SCHEMA_VERSION,
    settings = {
        autoScan = true,
        includeBank = true,
        includeWarband = true,
    },
    chars = {},
    lastScan = 0,
    lastChar = nil,
}

local function MergeDefaults(dst, src)
    for key, value in pairs(src) do
        if type(value) == "table" then
            if type(dst[key]) ~= "table" then
                dst[key] = {}
            end
            MergeDefaults(dst[key], value)
        elseif dst[key] == nil then
            dst[key] = value
        end
    end
end

local function SafeCall(func, ...)
    if type(func) ~= "function" then
        return false
    end
    return pcall(func, ...)
end

local function GetCharKey()
    if WarbandMateAPI and WarbandMateAPI.GetCurrentCharacter then
        local char = WarbandMateAPI:GetCurrentCharacter()
        if char and char.key then
            return char.key, char
        end
    end

    local name, realm = UnitFullName("player")
    if not name then
        return nil, nil
    end
    realm = realm or GetRealmName() or ""
    return name .. "-" .. realm, {
        key = name .. "-" .. realm,
        name = name,
        realm = realm,
    }
end

local function GetContainerSlots(bagID)
    local getSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    if not getSlots then
        return 0
    end
    local ok, slots = SafeCall(getSlots, bagID)
    if ok and type(slots) == "number" then
        return slots
    end
    return 0
end

local function GetContainerItem(bagID, slot)
    local getInfo = (C_Container and C_Container.GetContainerItemInfo) or GetContainerItemInfo
    if not getInfo then
        return nil
    end

    local ok, info = SafeCall(getInfo, bagID, slot)
    if not ok or info == nil then
        return nil
    end

    if type(info) == "table" then
        return {
            itemID = info.itemID,
            quantity = info.stackCount or info.quantity or 1,
            hyperlink = info.hyperlink,
            icon = info.iconFileID,
            quality = info.quality,
        }
    end

    local name, _, _, quantity, quality, _, _, _, _, texture, _, itemID = getInfo(bagID, slot)
    if not itemID and not name then
        return nil
    end
    return {
        itemID = itemID,
        quantity = quantity or 1,
        quality = quality,
        icon = texture,
    }
end

local function GetItemMetadata(itemID, hyperlink, fallbackIcon, fallbackQuality)
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name, icon, quality = nil, fallbackIcon, fallbackQuality
    if getInfo then
        local ok, itemName, _, itemQuality, _, _, _, _, _, _, itemIcon = SafeCall(getInfo, itemID)
        if ok then
            name = itemName
            quality = itemQuality or quality
            icon = itemIcon or icon
        end
    end
    return name, icon, quality
end

local function AddItem(items, itemID, quantity, kind, hyperlink, icon, quality)
    if not itemID or (quantity or 0) <= 0 then
        return
    end

    local entry = items[itemID]
    if not entry then
        if Inventory:CountItems(items) >= MAX_ITEMS_PER_CHAR then
            return
        end
        local name, itemIcon, itemQuality = GetItemMetadata(itemID, hyperlink, icon, quality)
        entry = {
            itemID = itemID,
            name = name,
            icon = itemIcon,
            quality = itemQuality,
            total = 0,
            bags = 0,
            bank = 0,
            warband = 0,
            reagent = 0,
        }
        items[itemID] = entry
    elseif not entry.name or not entry.icon then
        local name, itemIcon, itemQuality = GetItemMetadata(itemID, hyperlink, entry.icon or icon, entry.quality or quality)
        entry.name = entry.name or name
        entry.icon = entry.icon or itemIcon
        entry.quality = entry.quality or itemQuality
    end

    entry[kind] = (entry[kind] or 0) + quantity
    entry.total = (entry.total or 0) + quantity
end

function Inventory:CountItems(items)
    local count = 0
    for _ in pairs(items) do
        count = count + 1
    end
    return count
end

function Inventory:EnsureDB()
    if self.db then
        return self.db
    end

    local db = WarbandMate_InventoryDB
    if type(db) ~= "table" then
        db = {}
        WarbandMate_InventoryDB = db
    end
    MergeDefaults(db, defaults)
    db.schemaVersion = SCHEMA_VERSION
    self.db = db
    self.settings = db.settings
    return db
end

function Inventory:GetBankBags()
    local result = {}
    if not C_Bank or not Enum or not Enum.BankType then
        return result
    end

    local function AddBankType(bankType, kind)
        local ok, ids = SafeCall(C_Bank.FetchPurchasedBankTabIDs, bankType)
        if ok and type(ids) == "table" then
            for _, bagID in ipairs(ids) do
                result[#result + 1] = { id = bagID, kind = kind }
            end
        end
    end

    if self.settings.includeBank then
        AddBankType(Enum.BankType.Character, "bank")
    end
    if self.settings.includeWarband then
        AddBankType(Enum.BankType.Account, "warband")
    end
    return result
end

function Inventory:ScanContainer(items, bagID, kind)
    local slots = GetContainerSlots(bagID)
    if slots <= 0 then
        return
    end

    for slot = 1, slots do
        local info = GetContainerItem(bagID, slot)
        if info and info.itemID then
            AddItem(items, info.itemID, info.quantity or 1, kind, info.hyperlink, info.icon, info.quality)
        end
    end
end

function Inventory:Scan()
    local db = self:EnsureDB()
    local key, char = GetCharKey()
    if not key then
        return false, "no character"
    end

    local items = {}
    local maxBag = NUM_BAG_SLOTS or 4
    for bagID = 0, maxBag do
        self:ScanContainer(items, bagID, "bags")
    end
    -- Retail reagent bag.
    self:ScanContainer(items, 5, "reagent")

    local scannedBank = { bank = false, warband = false }
    for _, bank in ipairs(self:GetBankBags()) do
        if GetContainerSlots(bank.id) > 0 then
            self:ScanContainer(items, bank.id, bank.kind)
            scannedBank[bank.kind] = true
        end
    end

    -- Bank contents are only readable near a banker. If the bank is not
    -- visible, keep the last known bank/warband counts instead of zeroing them.
    local previous = db.chars[key] and db.chars[key].items or {}
    if (self.settings.includeBank and not scannedBank.bank)
        or (self.settings.includeWarband and not scannedBank.warband) then
        for itemID, old in pairs(previous) do
            local entry = items[itemID]
            if not entry then
                entry = {
                    itemID = itemID,
                    name = old.name,
                    icon = old.icon,
                    quality = old.quality,
                    total = 0,
                    bags = 0,
                    bank = 0,
                    warband = 0,
                    reagent = 0,
                }
                items[itemID] = entry
            end
            if self.settings.includeBank and not scannedBank.bank then
                entry.bank = old.bank or 0
            end
            if self.settings.includeWarband and not scannedBank.warband then
                entry.warband = old.warband or 0
            end
            entry.total = (entry.bags or 0) + (entry.bank or 0) + (entry.warband or 0) + (entry.reagent or 0)
        end
    end

    local itemCount = self:CountItems(items)
    db.chars[key] = {
        key = key,
        name = char.name,
        realm = char.realm,
        classID = char.classID,
        classFile = char.classFile,
        updatedAt = time(),
        items = items,
        itemCount = itemCount,
    }
    db.lastScan = time()
    db.lastChar = key
    self.aggregate = nil

    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        WarbandMateAPI:RequestRefresh()
    end
    return true, itemCount
end

function Inventory:GetCharacter(key)
    local db = self:EnsureDB()
    return db.chars[key]
end

function Inventory:GetCharacters()
    local db = self:EnsureDB()
    local list = {}
    for _, char in pairs(db.chars) do
        list[#list + 1] = char
    end
    table.sort(list, function(a, b)
        return (a.updatedAt or 0) > (b.updatedAt or 0)
    end)
    return list
end

function Inventory:GetAggregated()
    if self.aggregate then
        return self.aggregate
    end

    local db = self:EnsureDB()
    local aggregate = {}
    for key, char in pairs(db.chars) do
        for itemID, entry in pairs(char.items or {}) do
            local row = aggregate[itemID]
            if not row then
                row = {
                    itemID = itemID,
                    name = entry.name,
                    icon = entry.icon,
                    quality = entry.quality,
                    total = 0,
                    bags = 0,
                    bank = 0,
                    warband = 0,
                    reagent = 0,
                    chars = {},
                }
                aggregate[itemID] = row
            end
            row.total = row.total + (entry.total or 0)
            row.bags = row.bags + (entry.bags or 0)
            row.bank = row.bank + (entry.bank or 0)
            row.warband = row.warband + (entry.warband or 0)
            row.reagent = row.reagent + (entry.reagent or 0)
            row.chars[#row.chars + 1] = {
                key = key,
                name = char.name or key,
                count = entry.total or 0,
            }
        end
    end

    self.aggregate = aggregate
    return aggregate
end

function Inventory:GetAggregatedList()
    local aggregate = self:GetAggregated()
    local list = {}
    for _, row in pairs(aggregate) do
        list[#list + 1] = row
    end
    table.sort(list, function(a, b)
        if (a.total or 0) ~= (b.total or 0) then
            return (a.total or 0) > (b.total or 0)
        end
        return tostring(a.name or a.itemID) < tostring(b.name or b.itemID)
    end)
    return list
end

function Inventory:Find(itemID)
    return self:GetAggregated()[itemID]
end

function Inventory:GetTotal(itemID)
    local row = self:Find(itemID)
    return row and row.total or 0
end

function Inventory:Search(text)
    local needle = string.lower(text or "")
    local result = {}
    for _, row in ipairs(self:GetAggregatedList()) do
        if needle == "" or string.find(string.lower(row.name or tostring(row.itemID)), needle, 1, true) then
            result[#result + 1] = row
            if #result >= 200 then
                break
            end
        end
    end
    return result
end

function Inventory:GetLastScan()
    local db = self:EnsureDB()
    return db.lastScan or 0
end

function Inventory:RegisterStream()
    if not WarbandMateAPI or not WarbandMateAPI.DataHub then
        return
    end
    WarbandMateAPI.DataHub:RegisterStream({
        id = "inventory.items",
        version = 1,
        title = L.WM_INV_TITLE,
        poll = 60,
        collect = function(ctx)
            local list = Inventory:GetAggregatedList()
            for index = 1, math.min(#list, MAX_STREAM_ROWS) do
                local row = list[index]
                ctx.acquireRow({
                    itemID = row.itemID,
                    name = row.name,
                    total = row.total,
                    bags = row.bags,
                    bank = row.bank,
                    warband = row.warband,
                    reagent = row.reagent,
                })
            end
        end,
    })
end

function Inventory:RegisterService()
    if not WarbandMateAPI or not WarbandMateAPI.RegisterService then
        return
    end
    WarbandMateAPI:RegisterService("items", {
        Count = function(_, itemID)
            return Inventory:GetTotal(itemID)
        end,
        Find = function(_, itemID)
            return Inventory:Find(itemID)
        end,
        Search = function(_, text)
            return Inventory:Search(text)
        end,
        Scan = function()
            return Inventory:Scan()
        end,
        GetLastScan = function()
            return Inventory:GetLastScan()
        end,
    })
end

function Inventory:QueueScan()
    if not self.settings or not self.settings.autoScan then
        return
    end
    if self.scanQueued then
        return
    end
    self.scanQueued = true
    C_Timer.After(2.0, function()
        Inventory.scanQueued = false
        Inventory:Scan()
    end)
end

if WarbandMateAPI and WarbandMateAPI.RegisterEvent then
    WarbandMateAPI:RegisterEvent("PLAYER_ENTERING_WORLD", function()
        Inventory:QueueScan()
    end)
    WarbandMateAPI:RegisterEvent("BAG_UPDATE_DELAYED", function()
        Inventory:QueueScan()
    end)
    WarbandMateAPI:RegisterEvent("PLAYERBANKSLOTS_CHANGED", function()
        Inventory:QueueScan()
    end)
    WarbandMateAPI:RegisterEvent("PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED", function()
        Inventory:QueueScan()
    end)
    WarbandMateAPI:RegisterEvent("BANKFRAME_OPENED", function()
        Inventory:QueueScan()
    end)
end

Inventory:RegisterStream()
Inventory:RegisterService()
