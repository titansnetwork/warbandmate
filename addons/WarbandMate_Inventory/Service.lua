local addonName, ns = ...
local L = ns.L

local Inventory = {}
ns.Inventory = Inventory
ns.ItemsService = Inventory

local SCHEMA_VERSION = 4
local MAX_ITEMS_PER_CHAR = 2000

local function DeepCopy(value, seen)
    if type(value) ~= "table" then
        return value
    end
    seen = seen or {}
    if seen[value] then
        return seen[value]
    end
    local copy = {}
    seen[value] = copy
    for key, item in pairs(value) do
        copy[DeepCopy(key, seen)] = DeepCopy(item, seen)
    end
    return copy
end

local function GetHostData()
    local api = rawget(_G, "WarbandMateAPI")
    local ui = api and type(api.GetUI) == "function" and api:GetUI() or nil
    return ui and ui.Data or nil
end

local defaults = {
    schemaVersion = SCHEMA_VERSION,
    settings = {
        autoScan = true,
        includeBank = true,
        includeWarband = true,
        includeEquipped = true,
        bagSkin = false,
        skinBackgroundTone = 12,
        skinBackgroundAlpha = 85,
        skinBorderTone = 45,
        skinBorderAlpha = 70,
        skinItemBackground = true,
        skinQuantitySize = 12,
        skinQuantityQualityColor = false,
    },
    guilds = {},
    warband = {
        items = {},
        updatedAt = 0,
    },
    shopping = {},
    chars = {},
    lastScan = 0,
    lastChar = nil,
}

local CATEGORY_BY_CLASS = {
    [0] = "consumable",
    [1] = "container",
    [2] = "equipment",
    [4] = "equipment",
    [5] = "reagent",
    [6] = "reagent",
    [7] = "reagent",
    [12] = "quest",
    [19] = "equipment",
}

local CATEGORY_ORDER = {
    equipment = 1,
    consumable = 2,
    reagent = 3,
    quest = 4,
    container = 5,
    other = 6,
    junk = 7,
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

local function Trim(text)
    text = tostring(text or "")
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local MAX_ACTIVITY_MAIL = 60
local MAX_ACTIVITY_AUCTIONS = 120
local MAIL_ATTACHMENT_LIMIT = 8
local AUCTION_TIME_LEFT_SECONDS = {
    [0] = 1800,
    [1] = 7200,
    [2] = 43200,
    [3] = 172800,
}

local function IsSecretValue(value)
    if type(value) ~= "string" and type(value) ~= "number" and type(value) ~= "boolean" then
        return false
    end
    local fn = rawget(_G, "issecretvalue")
    if type(fn) == "function" then
        local ok, secret = pcall(fn, value)
        if ok and secret == true then
            return true
        end
    end
    local canaccess = rawget(_G, "canaccessvalue")
    if type(canaccess) == "function" then
        local ok, accessible = pcall(canaccess, value)
        if ok and accessible == false then
            return true
        end
    end
    return false
end

local function ReadNumberValue(value)
    if IsSecretValue(value) then
        return nil
    end
    if type(value) == "number" and value == value then
        return value
    end
    if type(value) == "string" then
        return tonumber(value)
    end
    return nil
end

local function ReadTextValue(value)
    if type(value) ~= "string" then
        return nil
    end
    if IsSecretValue(value) then
        return nil
    end
    local text = Trim(value)
    if text == "" then
        return nil
    end
    return text
end

local function GetModule()
    local api = rawget(_G, "WarbandMateAPI")
    if type(api) == "table" and type(api.GetModule) == "function" then
        local ok, module = pcall(api.GetModule, api, "inventory")
        if ok and type(module) == "table" then
            return module
        end
    end
    return nil
end

local function FeatureEnabled(module, featureID, default)
    local settings = module and module.settings
    local enabled = settings and settings.enabled
    if type(enabled) == "table" and enabled[featureID] ~= nil then
        return enabled[featureID] and true or false
    end
    return default and true or false
end

local function FeatureOption(module, featureID, key, default)
    local settings = module and module.settings
    local options = settings and settings.options and settings.options[featureID]
    if type(options) == "table" and options[key] ~= nil then
        return options[key]
    end
    return default
end

local function ReadEffectiveSettings()
    local module = GetModule()
    return {
        autoScan = FeatureEnabled(module, "inventory.autoScan", true),
        includeBank = FeatureOption(module, "inventory.autoScan", "includeBank", true),
        includeWarband = FeatureOption(module, "inventory.autoScan", "includeWarband", true),
        includeEquipped = FeatureOption(module, "inventory.autoScan", "includeEquipped", true),
        bagSkin = FeatureEnabled(module, "inventory.bagSkin", false),
        skinBackgroundTone = FeatureOption(module, "inventory.bagSkin", "skinBackgroundTone", 12),
        skinBackgroundAlpha = FeatureOption(module, "inventory.bagSkin", "skinBackgroundAlpha", 85),
        skinBorderTone = FeatureOption(module, "inventory.bagSkin", "skinBorderTone", 45),
        skinBorderAlpha = FeatureOption(module, "inventory.bagSkin", "skinBorderAlpha", 70),
        skinItemBackground = FeatureOption(module, "inventory.bagSkin", "skinItemBackground", true),
        skinQuantitySize = FeatureOption(module, "inventory.bagSkin", "skinQuantitySize", 12),
        skinQuantityQualityColor = FeatureOption(module, "inventory.bagSkin", "skinQuantityQualityColor", false),
    }
end

local function GetCharKey()
    if WarbandMateAPI and WarbandMateAPI.GetCurrentCharacter then
        local char = WarbandMateAPI:GetCurrentCharacter()
        if char and char.key then
            local classFile, classID = char.classFile, char.classID
            if (classFile == nil or classID == nil) and type(UnitClass) == "function" then
                local ok, _, token, id = pcall(UnitClass, "player")
                if ok then
                    classFile = classFile or token
                    classID = classID or tonumber(id)
                end
            end
            return char.key, {
                key = char.key,
                name = char.name,
                realm = char.realm,
                classID = classID,
                classFile = classFile,
            }
        end
    end

    local name, realm = UnitFullName("player")
    if not name then
        return nil, nil
    end
    local displayRealm = (type(realm) == "string" and realm ~= "") and realm or (GetRealmName() or "")
    local key
    if WarbandMateAPI and WarbandMateAPI.GetCharacterKey then
        key = WarbandMateAPI:GetCharacterKey(name, realm)
    else
        key = name .. "-" .. displayRealm
    end
    local classFile, classID
    if type(UnitClass) == "function" then
        local okClass, _, token, id = pcall(UnitClass, "player")
        if okClass then
            classFile = token
            classID = tonumber(id)
        end
    end
    return key, {
        key = key,
        name = name,
        realm = displayRealm,
        classID = classID,
        classFile = classFile,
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

local function GetItemMetadata(itemID, fallbackIcon, fallbackQuality, fallbackLink, allowLoad)
    local Data = GetHostData()
    if not Data or type(Data.ItemProfile) ~= "function" then
        return nil, fallbackIcon, fallbackQuality
    end
    local profile = Data.ItemProfile(itemID, {
        detailedLevel = false,
        cachedOnly = not allowLoad,
        link = fallbackLink,
    })
    local name = profile.resolved and profile.name or nil
    local icon = fallbackIcon or profile.icon
    local quality
    if type(fallbackQuality) == "number" then
        quality = fallbackQuality
    else
        quality = profile.quality
    end
    return name, icon, quality, profile.classID, profile.subClassID, profile.equipLoc,
        profile.itemLevel, profile.sellPrice, profile.itemType, profile.itemSubType,
        profile.expansionID
end

local CONTAINER_KINDS = {
    "bags", "bank", "warband", "reagent", "equipped",
    "mail", "auctions", "guild", "void",
}

local function NewItemEntry(itemID)
    return {
        itemID = itemID,
        total = 0,
        bags = 0,
        bank = 0,
        warband = 0,
        reagent = 0,
        equipped = 0,
        mail = 0,
        auctions = 0,
        guild = 0,
        void = 0,
    }
end

local function CopyEntryMetadata(dst, src)
    if type(dst) ~= "table" or type(src) ~= "table" then
        return
    end
    dst.name = dst.name or src.name
    dst.icon = dst.icon or src.icon
    dst.quality = dst.quality or src.quality
    dst.classID = dst.classID or src.classID
    dst.subclassID = dst.subclassID or src.subclassID
    dst.equipLoc = dst.equipLoc or src.equipLoc
    dst.itemLevel = dst.itemLevel or src.itemLevel
    dst.sellPrice = dst.sellPrice or src.sellPrice
    dst.itemType = dst.itemType or src.itemType
    dst.itemSubType = dst.itemSubType or src.itemSubType
    dst.expansionID = dst.expansionID or src.expansionID
end

local function RecalcTotal(entry)
    local total = 0
    for _, kind in ipairs(CONTAINER_KINDS) do
        total = total + (entry[kind] or 0)
    end
    entry.total = total
end

local function FillEntry(entry, itemID, icon, quality, hyperlink)
    local name, classID, subclassID, equipLoc, itemLevel, sellPrice, itemType, itemSubType, expansionID
    name, icon, quality, classID, subclassID, equipLoc, itemLevel, sellPrice, itemType, itemSubType,
        expansionID =
        GetItemMetadata(itemID, icon or entry.icon, quality or entry.quality, hyperlink)
    if name then
        entry.name = name
    end
    if icon then
        entry.icon = icon
    end
    if quality then
        entry.quality = quality
    end
    if classID ~= nil then
        entry.classID = classID
    end
    if subclassID ~= nil then
        entry.subclassID = subclassID
    end
    if equipLoc ~= nil then
        entry.equipLoc = equipLoc
    end
    if itemLevel ~= nil then
        entry.itemLevel = itemLevel
    end
    if sellPrice ~= nil then
        entry.sellPrice = sellPrice
    end
    if itemType ~= nil then
        entry.itemType = itemType
    end
    if itemSubType ~= nil then
        entry.itemSubType = itemSubType
    end
    if expansionID ~= nil then
        entry.expansionID = expansionID
    end
end

local function AddItem(items, itemID, quantity, kind, hyperlink, icon, quality, previous)
    if not itemID or (quantity or 0) <= 0 then
        return
    end

    local entry = items[itemID]
    if not entry then
        if Inventory:CountItems(items) >= MAX_ITEMS_PER_CHAR then
            return
        end
        entry = NewItemEntry(itemID)
        local old = previous and previous[itemID]
        if type(old) == "table" then
            CopyEntryMetadata(entry, old)
        end
        if not entry.name or not entry.icon or entry.classID == nil then
            FillEntry(entry, itemID, icon or entry.icon, quality or entry.quality, hyperlink)
        end
        items[itemID] = entry
    elseif not entry.name or not entry.icon or entry.classID == nil then
        FillEntry(entry, itemID, entry.icon or icon, entry.quality or quality, hyperlink)
    end

    entry[kind] = (entry[kind] or 0) + quantity
    RecalcTotal(entry)
end

function Inventory:CountItems(items)
    local count = 0
    for _ in pairs(items) do
        count = count + 1
    end
    return count
end

local function TouchRevision(db)
    if type(db) == "table" then
        db.revision = (tonumber(db.revision) or 0) + 1
    end
end

function Inventory:GetRevision()
    local db = self:EnsureDB()
    return tonumber(db.revision) or 0
end

function Inventory:EnsureDB()
    local db = rawget(_G, "WarbandMate_InventoryDB")
    if type(db) ~= "table" then
        db = {}
        _G.WarbandMate_InventoryDB = db
    end
    local oldVersion = tonumber(db.schemaVersion) or 1
    if type(db.chars) ~= "table" then
        db.chars = {}
    end
    if type(db.guilds) ~= "table" then
        db.guilds = {}
    end
    if type(db.warband) ~= "table" then
        db.warband = {}
    end
    if type(db.warband.items) ~= "table" then
        db.warband.items = {}
    end
    if type(db.warband.updatedAt) ~= "number" then
        db.warband.updatedAt = 0
    end
    if type(db.shopping) ~= "table" then
        db.shopping = {}
    end

    -- Migrate the earlier v2 array-based shopping list (and db.data store).
    if #db.shopping > 0 then
        local migrated = {}
        for _, entry in ipairs(db.shopping) do
            if type(entry) == "table" then
                local id = tonumber(entry.itemID)
                if id and id > 0 then
                    migrated[math.floor(id)] = math.max(1, math.floor(
                        tonumber(entry.qty or entry.need or entry.target) or 1))
                end
            end
        end
        db.shopping = migrated
    end
    if type(db.data) == "table" then
        if type(db.data.shopping) == "table" then
            for key, value in pairs(db.data.shopping) do
                local id = tonumber(key)
                if not id and type(value) == "table" then
                    id = tonumber(value.itemID)
                    value = value.qty or value.need
                end
                if id and id > 0 then
                    local target = tonumber(value) or (type(value) == "table" and tonumber(value.qty or value.need)) or 1
                    if db.shopping[math.floor(id)] == nil then
                        db.shopping[math.floor(id)] = math.max(1, math.floor(target))
                    end
                end
            end
        end
        db.data = nil
    end

    -- Schema 3: guild bank counts move from per-character items to db.guilds
    -- so multiple guilds can be summarized without double counting.
    if oldVersion < 3 and type(db.chars) == "table" then
        for _, char in pairs(db.chars) do
            if type(char) == "table" then
                local items = char.items or {}
                local removed = false
                for itemID, entry in pairs(items) do
                    if type(entry) == "table" and (tonumber(entry.guild) or 0) > 0 then
                        entry.guild = 0
                        RecalcTotal(entry)
                        if (entry.total or 0) <= 0 then
                            items[itemID] = nil
                            removed = true
                        end
                    end
                end
                if removed then
                    char.itemCount = self:CountItems(items)
                end
            end
        end
    end

    -- Schema 4: the warband bank is account-wide. Older scans copied the same
    -- shared bank snapshot into every character that visited a warband bank,
    -- multiplying its counts in aggregated totals. Collapse those duplicates
    -- into db.warband once and strip warband counts from character rows.
    if oldVersion < 4 and type(db.chars) == "table" then
        local warbandItems = db.warband.items
        local migrated = false
        for _, char in pairs(db.chars) do
            if type(char) == "table" then
                local items = char.items or {}
                local removed = false
                for itemID, entry in pairs(items) do
                    if type(entry) == "table" then
                        local count = tonumber(entry.warband) or 0
                        if count > 0 then
                            migrated = true
                            local shared = warbandItems[itemID]
                            if not shared then
                                shared = NewItemEntry(itemID)
                                CopyEntryMetadata(shared, entry)
                                warbandItems[itemID] = shared
                            else
                                CopyEntryMetadata(shared, entry)
                            end
                            local existing = tonumber(shared.warband) or tonumber(shared.total) or 0
                            if count > existing then
                                shared.warband = count
                                shared.total = count
                            end
                            entry.warband = 0
                            RecalcTotal(entry)
                            if (entry.total or 0) <= 0 then
                                items[itemID] = nil
                                removed = true
                            end
                        end
                    end
                end
                if removed then
                    char.itemCount = self:CountItems(items)
                end
            end
        end
        if migrated then
            db.warband.updatedAt = tonumber(db.lastScan) or (time and time() or 0)
            self.aggregate = nil
        end
    end
    db.schemaVersion = SCHEMA_VERSION

    -- Canonicalise legacy character keys (name + realm) once.
    local api = rawget(_G, "WarbandMateAPI")
    if db.keyVersion ~= 2 and api and type(api.GetCharacterKey) == "function"
        and type(db.chars) == "table" then
        local rebuilt, remap = {}, {}
        for oldKey, char in pairs(db.chars) do
            if type(char) == "table" then
                local key = char.key
                if type(char.realm) == "string" and char.realm ~= "" then
                    key = api:GetCharacterKey(char.name, char.realm)
                end
                char.key = key
                remap[oldKey] = key
                local existing = rebuilt[key]
                if not existing or (char.updatedAt or 0) > (existing.updatedAt or 0) then
                    rebuilt[key] = char
                end
            end
        end
        db.chars = rebuilt
        if db.lastChar and remap[db.lastChar] then
            db.lastChar = remap[db.lastChar]
        end
        db.keyVersion = 2
    end

    self.db = db
    self.settings = ReadEffectiveSettings()
    return db
end

function Inventory:GetSettings()
    self.settings = ReadEffectiveSettings()
    return self.settings
end

function Inventory:GetBankBags()
    local result = {}
    local bankTypes = Enum and type(Enum.BankType) == "table" and Enum.BankType or nil
    if not C_Bank or type(C_Bank.FetchPurchasedBankTabIDs) ~= "function" or not bankTypes then
        return result
    end

    local function AddBankType(bankType, kind)
        if bankType == nil then
            return
        end
        local ok, ids = SafeCall(C_Bank.FetchPurchasedBankTabIDs, bankType)
        if ok and type(ids) == "table" then
            for _, bagID in ipairs(ids) do
                if type(bagID) == "number" then
                    result[#result + 1] = { id = bagID, kind = kind }
                end
            end
        end
    end

    if self.settings.includeBank then
        AddBankType(bankTypes.Character, "bank")
    end
    if self.settings.includeWarband then
        AddBankType(bankTypes.Account, "warband")
    end
    return result
end

function Inventory:ScanContainer(items, bagID, kind, previous)
    local slots = GetContainerSlots(bagID)
    if slots <= 0 then
        return
    end

    for slot = 1, slots do
        local info = GetContainerItem(bagID, slot)
        if info and info.itemID then
            AddItem(items, info.itemID, info.quantity or 1, kind, info.hyperlink, info.icon,
                info.quality, previous)
        end
    end
end

function Inventory:ScanEquipped(items, previous)
    if self.settings.includeEquipped == false then
        return
    end
    if not GetInventoryItemID then
        return
    end
    for slot = 1, 19 do
        local okID, itemID = pcall(GetInventoryItemID, "player", slot)
        if okID and type(itemID) == "number" and itemID > 0 then
            local link
            if GetInventoryItemLink then
                local okLink, value = pcall(GetInventoryItemLink, "player", slot)
                if okLink then
                    link = value
                end
            end
            AddItem(items, itemID, 1, "equipped", link, nil, nil, previous)
        end
    end
end

function Inventory:Scan(opts)
    opts = type(opts) == "table" and opts or {}
    local db = self:EnsureDB()
    local key, char = GetCharKey()
    if not key then
        return false, "no character"
    end

    local previous = db.chars[key] and db.chars[key].items or {}
    local items = {}
    local warbandItems = {}
    local maxBag = NUM_BAG_SLOTS or 4
    for bagID = 0, maxBag do
        self:ScanContainer(items, bagID, "bags", previous)
    end
    -- Retail reagent bag.
    self:ScanContainer(items, 5, "reagent", previous)
    self:ScanEquipped(items, previous)

    local scannedBank = { bank = false, warband = false }
    if not opts.skipBank then
        for _, bank in ipairs(self:GetBankBags()) do
            if GetContainerSlots(bank.id) > 0 then
                if bank.kind == "warband" then
                    self:ScanContainer(warbandItems, bank.id, "warband", previous)
                    scannedBank.warband = true
                else
                    self:ScanContainer(items, bank.id, "bank", previous)
                    scannedBank.bank = true
                end
            end
        end
    end

    -- Bank contents are only readable near a banker. If the bank is not
    -- visible, keep the last known bank counts instead of zeroing them.
    -- Offline container caches (mail, auctions, guild bank, void storage) are
    -- always preserved here and updated by their own event-driven scanners.
    -- The warband bank is shared by the account, so it lives in db.warband.
    local remove = {}
    for itemID, old in pairs(previous) do
        local entry = items[itemID]
        if not entry then
            entry = NewItemEntry(itemID)
            CopyEntryMetadata(entry, old)
            items[itemID] = entry
        end
        if self.settings.includeBank and not scannedBank.bank then
            entry.bank = old.bank or 0
        end
        for _, kind in ipairs({ "mail", "auctions", "void" }) do
            entry[kind] = old[kind] or 0
        end
        entry.warband = 0
        entry.guild = 0
        RecalcTotal(entry)
        if (entry.total or 0) <= 0 then
            remove[#remove + 1] = itemID
        end
    end
    for _, itemID in ipairs(remove) do
        items[itemID] = nil
    end

    if scannedBank.warband then
        db.warband.items = warbandItems
        db.warband.updatedAt = time()
    end

    local itemCount = self:CountItems(items)

    -- Drop legacy rows for this character that lost the realm suffix.
    local legacyKeys = {}
    for otherKey, other in pairs(db.chars) do
        if otherKey ~= key and type(other) == "table" and other.name == char.name
            and (other.realm == nil or other.realm == "")
            and ((tonumber(other.classID) or 0) == 0
                or (tonumber(char.classID) or 0) == 0
                or other.classID == char.classID) then
            legacyKeys[#legacyKeys + 1] = otherKey
        end
    end
    for _, otherKey in ipairs(legacyKeys) do
        db.chars[otherKey] = nil
    end

    local oldChar = db.chars[key]
    db.chars[key] = {
        key = key,
        name = char.name,
        realm = char.realm,
        classID = char.classID,
        classFile = char.classFile,
        updatedAt = time(),
        items = items,
        itemCount = itemCount,
        currencies = oldChar and oldChar.currencies or nil,
        currencyUpdatedAt = oldChar and oldChar.currencyUpdatedAt or nil,
        activity = oldChar and oldChar.activity or nil,
    }
    db.lastScan = time()
    db.lastChar = key
    TouchRevision(db)
    self.aggregate = nil

    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        WarbandMateAPI:RequestRefresh()
    end
    return true, itemCount
end

-- Offline external containers: mail, auctions, guild bank, void storage -----

local function ScanMailbox(now)
    if type(GetInboxNumItems) ~= "function" or type(GetInboxItem) ~= "function" then
        return nil, nil, "no_api"
    end
    local okNum, rawNum = pcall(GetInboxNumItems)
    local num = ReadNumberValue(rawNum)
    if not okNum or not num or num < 0 then
        return nil, nil, "no_api"
    end
    num = math.floor(num)
    local items = {}
    local maxAttachments = math.floor(ReadNumberValue(ATTACHMENTS_MAX) or 16)
    if maxAttachments < 1 then
        maxAttachments = 1
    end
    local hasHeader = type(GetInboxHeaderInfo) == "function"
    local entries = {}
    local totalMoney, totalCod, unread, returned, earliestExpiry = 0, 0, 0, 0, nil
    for mailIndex = 1, num do
        local entry
        if mailIndex <= MAX_ACTIVITY_MAIL then
            entry = { i = mailIndex, items = {} }
            entries[#entries + 1] = entry
        end
        if hasHeader then
            local results = { pcall(GetInboxHeaderInfo, mailIndex) }
            if results[1] then
                local first = results[2]
                local sender, subject, money, cod, daysLeft, wasRead, wasReturned, isGM
                if type(first) == "table" then
                    local info = first
                    sender = ReadTextValue(info.sender)
                    subject = ReadTextValue(info.subject)
                    money = ReadNumberValue(info.money)
                    cod = ReadNumberValue(info.CODAmount or info.codAmount or info.cod)
                    daysLeft = ReadNumberValue(info.daysLeft)
                    wasRead = info.wasRead == true
                    wasReturned = info.wasReturned == true
                    isGM = info.isGM == true
                else
                    sender = ReadTextValue(results[4])
                    subject = ReadTextValue(results[5])
                    money = ReadNumberValue(results[6])
                    cod = ReadNumberValue(results[7])
                    daysLeft = ReadNumberValue(results[8])
                    wasRead = results[10] == true
                    wasReturned = results[11] == true
                    isGM = results[14] == true
                end
                money = math.max(0, math.floor(money or 0))
                cod = math.max(0, math.floor(cod or 0))
                totalMoney = totalMoney + money
                totalCod = totalCod + cod
                if not wasRead then
                    unread = unread + 1
                end
                if wasReturned then
                    returned = returned + 1
                end
                local expiresAt
                if daysLeft and daysLeft >= 0 then
                    expiresAt = now + math.floor(math.min(daysLeft, 3650) * 86400)
                    if earliestExpiry == nil or expiresAt < earliestExpiry then
                        earliestExpiry = expiresAt
                    end
                end
                if entry then
                    entry.sender = sender
                    entry.subject = subject
                    entry.money = money
                    entry.cod = cod
                    entry.daysLeft = daysLeft and math.min(daysLeft, 3650) or nil
                    entry.expiresAt = expiresAt
                    entry.read = wasRead and true or false
                    entry.returned = wasReturned and true or false
                    entry.gm = isGM and true or nil
                end
            end
        end
        for attachmentIndex = 1, maxAttachments do
            local results = { pcall(GetInboxItem, mailIndex, attachmentIndex) }
            if results[1] then
                local itemID, rawIcon, count, rawQuality
                if type(results[2]) == "table" then
                    local info = results[2]
                    itemID = info.itemID
                    rawIcon = info.icon or info.texture
                    count = info.count or info.quantity
                    rawQuality = info.quality
                else
                    -- GetInboxItem returns: name, itemID, texture, count, quality, canUse
                    itemID = results[3]
                    rawIcon = results[4]
                    count = results[5]
                    rawQuality = results[6]
                end
                itemID = ReadNumberValue(itemID)
                count = math.max(1, math.floor(ReadNumberValue(count) or 1))
                local icon = ReadNumberValue(rawIcon) or ReadTextValue(rawIcon)
                local quality = ReadNumberValue(rawQuality)
                if itemID and itemID > 0 then
                    itemID = math.floor(itemID)
                    AddItem(items, itemID, count, "mail", nil, icon, quality)
                    if entry and #entry.items < MAIL_ATTACHMENT_LIMIT then
                        entry.items[#entry.items + 1] = {
                            itemID = itemID,
                            count = count,
                        }
                    end
                end
            end
        end
    end
    local activity = {
        scannedAt = now,
        count = num,
        shown = #entries,
        unread = unread,
        returned = returned,
        money = totalMoney,
        cod = totalCod,
        earliestExpiry = earliestExpiry,
        entries = entries,
    }
    return items, activity, nil
end

function Inventory:CollectMailItems()
    local items, _, err = ScanMailbox(time())
    if not items then
        return nil, err
    end
    return items
end

local function ScanAuctionHouse(now)
    local ah = rawget(_G, "C_AuctionHouse")
    if type(ah) ~= "table" or type(ah.GetNumOwnedAuctions) ~= "function"
        or type(ah.GetOwnedAuctionInfo) ~= "function" then
        return nil, nil, "no_api"
    end
    local okNum, rawNum = pcall(ah.GetNumOwnedAuctions)
    local num = ReadNumberValue(rawNum)
    if not okNum or not num or num < 0 then
        return nil, nil, "no_api"
    end
    num = math.floor(num)
    local auctionStatus = Enum and type(Enum.AuctionStatus) == "table" and Enum.AuctionStatus or nil
    local activeStatus = auctionStatus and auctionStatus.Active
    local items = {}
    local entries = {}
    local totalCount, totalBid, totalBuyout, earliestExpiry = 0, 0, 0, nil
    for index = 1, num do
        local okInfo, info = pcall(ah.GetOwnedAuctionInfo, index)
        if okInfo and type(info) == "table" then
            if not activeStatus or info.status == nil or info.status == activeStatus then
                local itemID = ReadNumberValue(info.itemKey and info.itemKey.itemID or info.itemID)
                local quantity = math.max(1, math.floor(
                    ReadNumberValue(info.quantity or info.itemCount) or 1))
                local quality = ReadNumberValue(info.itemQuality or info.quality)
                if itemID and itemID > 0 then
                    itemID = math.floor(itemID)
                    AddItem(items, itemID, quantity, "auctions", info.itemLink, nil, quality)
                    local bid = math.max(0, math.floor(ReadNumberValue(info.bidAmount) or 0))
                    local buyout = math.max(0, math.floor(ReadNumberValue(info.buyoutAmount) or 0))
                    local timeLeft = ReadNumberValue(info.timeLeft)
                    if timeLeft then
                        timeLeft = math.floor(timeLeft)
                    end
                    local timeLeftSeconds = ReadNumberValue(info.timeLeftSeconds)
                    if timeLeftSeconds and timeLeftSeconds > 0 then
                        timeLeftSeconds = math.floor(timeLeftSeconds)
                    else
                        timeLeftSeconds = nil
                    end
                    local bandSeconds = timeLeft and AUCTION_TIME_LEFT_SECONDS[timeLeft] or nil
                    local duration = timeLeftSeconds or bandSeconds
                    local expiresAt = duration and (now + duration) or nil
                    totalCount = totalCount + 1
                    totalBid = totalBid + bid
                    totalBuyout = totalBuyout + buyout
                    if expiresAt and (earliestExpiry == nil or expiresAt < earliestExpiry) then
                        earliestExpiry = expiresAt
                    end
                    if #entries < MAX_ACTIVITY_AUCTIONS then
                        entries[#entries + 1] = {
                            itemID = itemID,
                            quantity = quantity,
                            bid = bid,
                            buyout = buyout,
                            timeLeft = timeLeft,
                            timeLeftSeconds = timeLeftSeconds,
                            expiresAt = expiresAt,
                            hasBid = ReadTextValue(info.bidder) ~= nil,
                        }
                    end
                end
            end
        end
    end
    local activity = {
        scannedAt = now,
        count = totalCount,
        shown = #entries,
        totalBid = totalBid,
        totalBuyout = totalBuyout,
        earliestExpiry = earliestExpiry,
        entries = entries,
    }
    return items, activity, nil
end

function Inventory:CollectAuctionItems()
    local items, _, err = ScanAuctionHouse(time())
    if not items then
        return nil, err
    end
    return items
end

function Inventory:CollectGuildBankItems()
    if type(GetNumGuildBankTabs) ~= "function" then
        return nil, nil, "no_api"
    end
    local okTabs, tabs = pcall(GetNumGuildBankTabs)
    if not okTabs or type(tabs) ~= "number" or tabs <= 0 then
        return nil, nil, "no_api"
    end
    local items = {}
    local tabMeta = {}
    for tab = 1, tabs do
        local viewable = true
        local tabName, tabIcon
        if type(GetGuildBankTabInfo) == "function" then
            local results = { pcall(GetGuildBankTabInfo, tab) }
            if results[1] then
                tabName = ReadTextValue(results[2])
                if type(results[3]) == "string" or type(results[3]) == "number" then
                    tabIcon = results[3]
                end
                if results[4] == false then
                    viewable = false
                end
            end
        end
        if viewable then
            local tabItemCount = 0
            for slot = 1, 98 do
                local link
                if type(GetGuildBankItemLink) == "function" then
                    local okLink, value = pcall(GetGuildBankItemLink, tab, slot)
                    if okLink and type(value) == "string" and value ~= "" then
                        link = value
                    end
                end
                if link then
                    local itemID
                    local Data = GetHostData()
                    if Data and type(Data.ItemProfile) == "function" then
                        local okID, profile = pcall(Data.ItemProfile, link, { detailedLevel = false })
                        if okID and type(profile) == "table" then
                            itemID = tonumber(profile.itemID)
                            if not itemID or itemID <= 0 then
                                itemID = tonumber(link:match("item:(%d+)"))
                            end
                        end
                    end
                    if not itemID then
                        itemID = tonumber(link:match("item:(%d+)"))
                    end
                    if itemID then
                        local count, icon, quality = 1, nil, nil
                        if type(GetGuildBankItemInfo) == "function" then
                            local results = { pcall(GetGuildBankItemInfo, tab, slot) }
                            if results[1] then
                                icon = results[2]
                                count = math.max(1, math.floor(
                                    ReadNumberValue(results[3]) or 1))
                                quality = ReadNumberValue(results[6])
                            end
                        end
                        AddItem(items, itemID, count, "guild", link, icon, quality)
                        local entry = items[itemID]
                        if type(entry) == "table" then
                            if type(entry.tabs) ~= "table" then
                                entry.tabs = {}
                            end
                            entry.tabs[tab] = (tonumber(entry.tabs[tab]) or 0) + count
                        end
                        tabItemCount = tabItemCount + 1
                    end
                end
            end
            tabMeta[#tabMeta + 1] = {
                index = tab,
                name = tabName,
                icon = tabIcon,
                itemCount = tabItemCount,
            }
        end
    end
    return items, tabMeta, nil
end

function Inventory:CollectVoidItems()
    if type(GetVoidItemInfo) ~= "function" then
        return nil, "no_api"
    end
    if type(CanUseVoidStorage) == "function" then
        local okCan, canUse = pcall(CanUseVoidStorage)
        if okCan and not canUse then
            return nil, "no_api"
        end
    end
    local items = {}
    local pages = 2
    local maxSlots = 80
    for page = 1, pages do
        for slot = 1, maxSlots do
            local results = { pcall(GetVoidItemInfo, page, slot) }
            if results[1] then
                local itemID = tonumber(results[2])
                if itemID and itemID > 0 then
                    local link
                    if type(GetVoidItemHyperlinkString) == "function" then
                        local okLink, value = pcall(GetVoidItemHyperlinkString, (page - 1) * maxSlots + slot)
                        if okLink and type(value) == "string" then
                            link = value
                        end
                    end
                    AddItem(items, itemID, 1, "void", link, results[3], results[7])
                end
            end
        end
    end
    return items
end

function Inventory:GetCurrentGuildInfo()
    if type(GetGuildInfo) ~= "function" then
        return nil
    end
    local ok, guildName, _, _, realm = pcall(GetGuildInfo, "player")
    if not ok or type(guildName) ~= "string" or guildName == "" then
        return nil
    end
    local displayRealm = (type(realm) == "string" and realm ~= "") and realm
        or (GetRealmName and GetRealmName()) or ""
    local key
    if WarbandMateAPI and type(WarbandMateAPI.GetCharacterKey) == "function" then
        key = WarbandMateAPI:GetCharacterKey(guildName, displayRealm)
    else
        key = guildName .. "-" .. (displayRealm:gsub("%s+", ""))
    end
    return {
        key = key,
        name = guildName,
        realm = displayRealm,
    }
end

function Inventory:ScanGuildBank()
    local guild = self:GetCurrentGuildInfo()
    if not guild then
        return false, "no_guild"
    end
    local scanned, tabsMeta, err = self:CollectGuildBankItems()
    if not scanned then
        return false, tabsMeta or err
    end
    local db = self:EnsureDB()
    if type(db.guilds) ~= "table" then
        db.guilds = {}
    end
    local money = 0
    if type(GetGuildBankMoney) == "function" then
        local okMoney, value = pcall(GetGuildBankMoney)
        if okMoney and type(value) == "number" then
            money = value
        end
    end
    local guildData = {
        key = guild.key,
        name = guild.name,
        realm = guild.realm,
        updatedAt = time(),
        items = scanned,
        itemCount = self:CountItems(scanned),
        money = money,
        tabs = tabsMeta or {},
    }
    db.guilds[guild.key] = guildData
    self.aggregate = nil
    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        WarbandMateAPI:RequestRefresh()
    end
    return true, guildData.itemCount
end

function Inventory:GetGuilds()
    local db = self:EnsureDB()
    local list = {}
    for key, guild in pairs(db.guilds or {}) do
        if type(guild) == "table" then
            list[#list + 1] = {
                key = key,
                name = guild.name or key,
                realm = guild.realm,
                updatedAt = guild.updatedAt or 0,
                money = tonumber(guild.money) or 0,
                itemCount = tonumber(guild.itemCount) or self:CountItems(guild.items or {}),
                tabs = type(guild.tabs) == "table" and guild.tabs or {},
                tabCount = type(guild.tabs) == "table" and #guild.tabs or 0,
            }
        end
    end
    table.sort(list, function(a, b)
        local an, bn = tostring(a.name or ""), tostring(b.name or "")
        if an == bn then
            return tostring(a.realm or "") < tostring(b.realm or "")
        end
        return an < bn
    end)
    return DeepCopy(list)
end

function Inventory:GetGuildItems(guildKey, opts)
    if type(opts) == "number" then
        opts = { minQuality = opts }
    end
    opts = type(opts) == "table" and opts or {}
    local minQuality = tonumber(opts.minQuality) or 0
    local tabIndex = tonumber(opts.tab)
    local db = self:EnsureDB()
    local guild = guildKey and db.guilds and db.guilds[guildKey]
    local list = {}
    if type(guild) ~= "table" or type(guild.items) ~= "table" then
        return list
    end
    for itemID, entry in pairs(guild.items) do
        local count = 0
        if tabIndex then
            if type(entry.tabs) == "table" then
                count = tonumber(entry.tabs[tabIndex]) or 0
            else
                count = tonumber(entry.guild or entry.total) or 0
            end
        else
            count = tonumber(entry.guild or entry.total) or 0
        end
        local quality = tonumber(entry.quality) or 0
        if count > 0 and (minQuality <= 0 or quality >= minQuality) then
            list[#list + 1] = {
                itemID = itemID,
                name = entry.name or ("#" .. tostring(itemID)),
                icon = entry.icon,
                quality = entry.quality,
                count = count,
                tabs = entry.tabs,
            }
        end
    end
    table.sort(list, function(a, b)
        if a.count ~= b.count then
            return a.count > b.count
        end
        return tostring(a.name or "") < tostring(b.name or "")
    end)
    return DeepCopy(list)
end

function Inventory:GetGuildTabs(guildKey)
    local db = self:EnsureDB()
    local guild = guildKey and db.guilds and db.guilds[guildKey]
    if type(guild) == "table" and type(guild.tabs) == "table" then
        return DeepCopy(guild.tabs)
    end
    return {}
end

function Inventory:GetGuildSummary(itemID)
    itemID = tonumber(itemID)
    local result = {
        itemID = itemID,
        total = 0,
        guilds = {},
    }
    if not itemID then
        return result
    end
    local db = self:EnsureDB()
    for key, guild in pairs(db.guilds or {}) do
        if type(guild) == "table" and type(guild.items) == "table" then
            local entry = guild.items[itemID]
            local count = 0
            if type(entry) == "table" then
                count = tonumber(entry.guild or entry.total) or 0
            end
            if count > 0 then
                result.total = result.total + count
                result.guilds[#result.guilds + 1] = {
                    key = key,
                    name = guild.name or key,
                    realm = guild.realm,
                    count = count,
                }
            end
        end
    end
    table.sort(result.guilds, function(a, b)
        if a.count ~= b.count then
            return a.count > b.count
        end
        return tostring(a.name or "") < tostring(b.name or "")
    end)
    return result
end

function Inventory:ScanCurrencies()
    local infoAPI = rawget(_G, "C_CurrencyInfo")
    if type(infoAPI) ~= "table"
        or type(infoAPI.GetCurrencyListSize) ~= "function"
        or type(infoAPI.GetCurrencyListInfo) ~= "function" then
        return false, "no_api"
    end
    local key, char = GetCharKey()
    if not key then
        return false, "no character"
    end
    local okSize, size = pcall(infoAPI.GetCurrencyListSize)
    if not okSize or type(size) ~= "number" then
        return false, "no_api"
    end
    local currencies = {}
    for index = 1, size do
        local okInfo, info = pcall(infoAPI.GetCurrencyListInfo, index)
        if okInfo and type(info) == "table" and not info.isHeader and info.currencyID then
            local id = tonumber(info.currencyID)
            if id and id > 0 then
                local maxQuantity = tonumber(info.maxQuantity) or 0
                local accountTransferable = info.isAccountTransferable == true
                if info.isAccountTransferable == nil
                    and type(infoAPI.IsAccountTransferableCurrency) == "function" then
                    local okTransfer, transferable = pcall(
                        infoAPI.IsAccountTransferableCurrency, id)
                    if okTransfer and transferable == true then
                        accountTransferable = true
                    end
                end
                currencies[id] = {
                    currencyID = id,
                    name = type(info.name) == "string" and info.name or ("#" .. tostring(id)),
                    icon = info.iconFileID,
                    quantity = tonumber(info.quantity) or 0,
                    maxQuantity = maxQuantity > 0 and maxQuantity or nil,
                    isAccountWide = (info.isAccountWide == true or info.isAccountWideCurrency == true) and true or nil,
                    isAccountTransferable = accountTransferable and true or nil,
                }
            end
        end
    end
    local db = self:EnsureDB()
    local charData = db.chars[key]
    if not charData then
        charData = {
            key = key,
            name = char.name,
            realm = char.realm,
            classID = char.classID,
            classFile = char.classFile,
            updatedAt = time(),
            items = {},
            itemCount = 0,
        }
        db.chars[key] = charData
    end
    charData.currencies = currencies
    charData.currencyUpdatedAt = time()
    TouchRevision(db)
    self.currencyAggregate = nil
    self.currencyMap = nil
    self.currencyList = nil
    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        WarbandMateAPI:RequestRefresh()
    end
    return true, self:CountItems(currencies)
end

function Inventory:UpdateCurrency(currencyID)
    local id = tonumber(currencyID)
    if not id or id <= 0 then
        return false
    end
    local key = GetCharKey()
    if not key then
        return false
    end
    local infoAPI = rawget(_G, "C_CurrencyInfo")
    if type(infoAPI) ~= "table" or type(infoAPI.GetCurrencyInfo) ~= "function" then
        return false
    end
    local db = self:EnsureDB()
    local charData = db.chars[key]
    local currencies = charData and charData.currencies
    local existing = type(currencies) == "table" and currencies[id] or nil
    if type(existing) ~= "table" then
        return false
    end
    local okInfo, info = pcall(infoAPI.GetCurrencyInfo, id)
    if not okInfo or type(info) ~= "table" then
        return false
    end
    local maxQuantity = tonumber(info.maxQuantity) or 0
    local accountTransferable = info.isAccountTransferable == true
    if info.isAccountTransferable == nil
        and type(infoAPI.IsAccountTransferableCurrency) == "function" then
        local okTransfer, transferable = pcall(infoAPI.IsAccountTransferableCurrency, id)
        if okTransfer and transferable == true then
            accountTransferable = true
        end
    end
    currencies[id] = {
        currencyID = id,
        name = type(info.name) == "string" and info.name or existing.name or ("#" .. tostring(id)),
        icon = info.iconFileID or existing.icon,
        quantity = tonumber(info.quantity) or existing.quantity or 0,
        maxQuantity = maxQuantity > 0 and maxQuantity or existing.maxQuantity,
        isAccountWide = (info.isAccountWide == true or info.isAccountWideCurrency == true
            or existing.isAccountWide == true) and true or nil,
        isAccountTransferable = accountTransferable and true or existing.isAccountTransferable,
    }
    charData.currencyUpdatedAt = time()
    TouchRevision(db)
    self.currencyAggregate = nil
    self.currencyMap = nil
    self.currencyList = nil
    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        WarbandMateAPI:RequestRefresh()
    end
    return true
end

function Inventory:QueueCurrencyScan()
    if self.currencyQueued then
        return
    end
    self.currencyQueued = true
    local run = function()
        Inventory.currencyQueued = nil
        Inventory:ScanCurrencies()
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.5, run)
    else
        run()
    end
end

function Inventory:GetCurrencies()
    if not self.currencyMap then
        local db = self:EnsureDB()
        local aggregate = {}
        for key, char in pairs(db.chars or {}) do
            for id, info in pairs(char.currencies or {}) do
                id = tonumber(id)
                if id then
                    local row = aggregate[id]
                    if not row then
                        row = {
                            currencyID = id,
                            name = info.name or ("#" .. tostring(id)),
                            icon = info.icon or info.iconFileID,
                            total = 0,
                            accountWide = false,
                            accountTransferable = false,
                            chars = {},
                            count = 0,
                            sum = 0,
                            accountWideMax = 0,
                        }
                        aggregate[id] = row
                    else
                        if row.icon == nil then
                            row.icon = info.icon or info.iconFileID
                        end
                        if (not row.name or row.name:sub(1, 1) == "#") and info.name then
                            row.name = info.name
                        end
                    end
                    if info.isAccountTransferable then
                        row.accountTransferable = true
                    end
                    local qty = tonumber(info.quantity) or 0
                    row.count = row.count + 1
                    row.sum = row.sum + qty
                    if info.isAccountWide then
                        row.accountWide = true
                        if qty > row.accountWideMax then
                            row.accountWideMax = qty
                        end
                    end
                    if qty > 0 then
                        row.chars[#row.chars + 1] = {
                            key = key,
                            name = char.name or key,
                            realm = char.realm,
                            classID = char.classID,
                            classFile = char.classFile,
                            quantity = qty,
                            count = qty,
                        }
                    end
                end
            end
        end
        for _, row in pairs(aggregate) do
            row.total = row.accountWide and row.accountWideMax or row.sum
            row.isAccountTransferable = row.accountTransferable and true or nil
            row.accountTransferable = nil
            row.sum = nil
            row.accountWideMax = nil
            row.quantity = row.total
            row.count = #row.chars
            table.sort(row.chars, function(a, b)
                if a.quantity ~= b.quantity then
                    return a.quantity > b.quantity
                end
                return tostring(a.name or "") < tostring(b.name or "")
            end)
        end
        self.currencyMap = aggregate
        local list = {}
        for _, row in pairs(aggregate) do
            list[#list + 1] = row
        end
        table.sort(list, function(a, b)
            if (a.total or 0) ~= (b.total or 0) then
                return (a.total or 0) > (b.total or 0)
            end
            return tostring(a.name or "") < tostring(b.name or "")
        end)
        self.currencyList = list
    end
    return DeepCopy(self.currencyList)
end

function Inventory:GetCurrencySummary(currencyID)
    currencyID = tonumber(currencyID)
    if not currencyID then
        return nil
    end
    self:GetCurrencies()
    local row = self.currencyMap and self.currencyMap[currencyID] or nil
    return row and DeepCopy(row) or nil
end

function Inventory:GetCurrencyTotal(currencyID)
    local row = self:GetCurrencySummary(currencyID)
    return row and tonumber(row.total) or 0
end

function Inventory:AdjustShoppingTarget(itemID, delta)
    itemID = tonumber(itemID)
    delta = tonumber(delta)
    if not itemID or itemID <= 0 then
        return false
    end
    if not delta or delta <= 0 then
        delta = 1
    end
    local db = self:EnsureDB()
    db.shopping = db.shopping or {}
    local current = tonumber(db.shopping[itemID]) or 0
    db.shopping[itemID] = current + delta
    TouchRevision(db)
    return true, db.shopping[itemID]
end

-- Compatibility alias: the stored value is the desired total target.
function Inventory:AddShoppingItem(itemID, delta)
    return self:AdjustShoppingTarget(itemID, delta)
end

function Inventory:SetShoppingTarget(itemID, target)
    itemID = tonumber(itemID)
    target = tonumber(target)
    if not itemID or itemID <= 0 then
        return false
    end
    local db = self:EnsureDB()
    db.shopping = db.shopping or {}
    if not target or target <= 0 then
        db.shopping[itemID] = nil
    else
        db.shopping[itemID] = math.floor(target)
    end
    TouchRevision(db)
    return true, db.shopping[itemID]
end

function Inventory:RemoveShoppingItem(itemID)
    itemID = tonumber(itemID)
    local db = self:EnsureDB()
    if not itemID or not db.shopping or not db.shopping[itemID] then
        return false
    end
    db.shopping[itemID] = nil
    TouchRevision(db)
    return true
end

function Inventory:ClearShoppingList()
    local db = self:EnsureDB()
    db.shopping = {}
    TouchRevision(db)
    return true
end

function Inventory:GetShoppingList()
    local db = self:EnsureDB()
    local list = {}
    local prices = WarbandMateAPI and type(WarbandMateAPI.GetService) == "function"
        and WarbandMateAPI:GetService("prices") or nil
    for rawID, rawTarget in pairs(db.shopping or {}) do
        local itemID = tonumber(rawID)
        local target = tonumber(rawTarget) or 0
        if itemID and target > 0 then
            local row = self:Find(itemID)
            local name = row and row.name
            local icon = row and row.icon
            local quality = row and row.quality
            if not name or not icon or quality == nil then
                local metaName, metaIcon, metaQuality = GetItemMetadata(itemID, icon, quality)
                name = name or metaName
                icon = icon or metaIcon
                quality = quality or metaQuality
            end
            local have = self:GetTotal(itemID)
            local need = math.max(0, target - have)
            local price
            if prices and type(prices.GetPrice) == "function" then
                local ok, value = pcall(prices.GetPrice, prices, itemID, nil)
                if ok and type(value) == "number" and value > 0 then
                    price = value
                end
            end
            list[#list + 1] = {
                itemID = itemID,
                name = name or ("#" .. tostring(itemID)),
                icon = icon,
                quality = quality,
                target = target,
                have = have,
                need = need,
                price = price,
                cost = price and (price * need) or nil,
            }
        end
    end
    table.sort(list, function(a, b)
        if a.need ~= b.need then
            return a.need > b.need
        end
        return tostring(a.name or "") < tostring(b.name or "")
    end)
    return list
end

function Inventory:ScanExternal(kind)
    if kind == "guild" then
        return self:ScanGuildBank()
    end
    if kind ~= "mail" and kind ~= "auctions" and kind ~= "void" then
        return false, "unknown kind"
    end
    local db = self:EnsureDB()
    local key, char = GetCharKey()
    if not key then
        return false, "no character"
    end
    local scanned, activity, err
    local now = time()
    if kind == "mail" then
        scanned, activity, err = ScanMailbox(now)
    elseif kind == "auctions" then
        scanned, activity, err = ScanAuctionHouse(now)
    else
        scanned, err = self:CollectVoidItems()
    end
    if not scanned then
        return false, err
    end

    local charData = db.chars[key]
    if not charData then
        charData = {
            key = key,
            name = char.name,
            realm = char.realm,
            classID = char.classID,
            classFile = char.classFile,
            updatedAt = time(),
            items = {},
            itemCount = 0,
        }
        db.chars[key] = charData
    end
    if type(charData.items) ~= "table" then
        charData.items = {}
    end
    local items = charData.items
    local remove = {}
    for itemID, entry in pairs(items) do
        entry[kind] = 0
        RecalcTotal(entry)
        if (entry.total or 0) <= 0 then
            remove[#remove + 1] = itemID
        end
    end
    for _, itemID in ipairs(remove) do
        items[itemID] = nil
    end
    for itemID, scanEntry in pairs(scanned) do
        local qty = tonumber(scanEntry[kind]) or 0
        if qty > 0 then
            AddItem(items, itemID, qty, kind, nil, scanEntry.icon, scanEntry.quality)
        end
    end
    charData.itemCount = self:CountItems(items)
    if activity then
        if type(charData.activity) ~= "table" then
            charData.activity = {}
        end
        if kind == "mail" then
            charData.activity.mail = activity
        elseif kind == "auctions" then
            charData.activity.auctions = activity
        end
    end
    charData.updatedAt = now
    db.lastScan = now
    db.lastChar = key
    TouchRevision(db)
    self.aggregate = nil
    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        WarbandMateAPI:RequestRefresh()
    end
    return true, charData.itemCount
end

function Inventory:QueueExternalScan(kind)
    self.externalQueued = self.externalQueued or {}
    if self.externalQueued[kind] then
        return
    end
    self.externalQueued[kind] = true
    local run = function()
        Inventory.externalQueued[kind] = nil
        Inventory:ScanExternal(kind)
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.4, run)
    else
        run()
    end
end

function Inventory:GetCharacter(key)
    local db = self:EnsureDB()
    local char = db.chars[key]
    return char and DeepCopy(char) or nil
end

function Inventory:GetCharacterUsage(key)
    local db = self:EnsureDB()
    local char = type(db.chars) == "table" and db.chars[key] or nil
    if type(char) ~= "table" then
        return nil
    end
    local stamp = tostring(char.updatedAt or 0) .. ":" .. tostring(char.itemCount or 0)
        .. ":" .. tostring(db.revision or 0) .. ":" .. tostring(db.lastScan or 0)
    local cache = self._usageCache
    if type(cache) ~= "table" then
        cache = {}
        self._usageCache = cache
    end
    local cached = cache[key]
    if type(cached) == "table" and cached.stamp == stamp and type(cached.usage) == "table" then
        return DeepCopy(cached.usage)
    end
    local usage = {
        itemTypes = 0,
        total = 0,
        bags = 0,
        bank = 0,
        warband = 0,
        reagent = 0,
        equipped = 0,
        mail = 0,
        auctions = 0,
        guild = 0,
        ["void"] = 0,
        currencies = 0,
    }
    local items = type(char.items) == "table" and char.items or {}
    for _, entry in pairs(items) do
        if type(entry) == "table" then
            usage.itemTypes = usage.itemTypes + 1
            usage.total = usage.total + (tonumber(entry.total) or 0)
            usage.bags = usage.bags + (tonumber(entry.bags) or 0)
            usage.bank = usage.bank + (tonumber(entry.bank) or 0)
            usage.warband = usage.warband + (tonumber(entry.warband) or 0)
            usage.reagent = usage.reagent + (tonumber(entry.reagent) or 0)
            usage.equipped = usage.equipped + (tonumber(entry.equipped) or 0)
            usage.mail = usage.mail + (tonumber(entry.mail) or 0)
            usage.auctions = usage.auctions + (tonumber(entry.auctions) or 0)
            usage.guild = usage.guild + (tonumber(entry.guild) or 0)
            usage["void"] = usage["void"] + (tonumber(entry["void"]) or 0)
        end
    end
    for _ in pairs(type(char.currencies) == "table" and char.currencies or {}) do
        usage.currencies = usage.currencies + 1
    end
    cache[key] = { stamp = stamp, usage = usage }
    return DeepCopy(usage)
end

function Inventory:GetCharacterCurrencies(key)
    local db = self:EnsureDB()
    local char = type(db.chars) == "table" and db.chars[key] or nil
    if type(char) == "table" and type(char.currencies) == "table" then
        return DeepCopy(char.currencies)
    end
    return nil
end

function Inventory:GetCharacterActivity(key)
    local db = self:EnsureDB()
    local char = type(db.chars) == "table" and db.chars[key] or nil
    if type(char) == "table" and type(char.activity) == "table" then
        return DeepCopy(char.activity)
    end
    return nil
end

function Inventory:GetActivities()
    local db = self:EnsureDB()
    local list = {}
    for key, char in pairs(db.chars or {}) do
        if type(char) == "table" and type(char.activity) == "table" then
            list[#list + 1] = {
                key = key,
                name = char.name,
                realm = char.realm,
                classID = char.classID,
                classFile = char.classFile,
                updatedAt = char.updatedAt,
                activity = char.activity,
            }
        end
    end
    table.sort(list, function(a, b)
        local an = tostring(a.name or a.key or "")
        local bn = tostring(b.name or b.key or "")
        if an ~= bn then
            return an < bn
        end
        return tostring(a.key or "") < tostring(b.key or "")
    end)
    return DeepCopy(list)
end

function Inventory:ClearActivity(key)
    local db = self:EnsureDB()
    if type(key) == "string" and key ~= "" then
        local char = type(db.chars) == "table" and db.chars[key] or nil
        if type(char) ~= "table" then
            return false
        end
        char.activity = nil
        TouchRevision(db)
        if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
            pcall(WarbandMateAPI.RequestRefresh, WarbandMateAPI)
        end
        return true
    end
    for _, char in pairs(db.chars or {}) do
        if type(char) == "table" then
            char.activity = nil
        end
    end
    TouchRevision(db)
    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        pcall(WarbandMateAPI.RequestRefresh, WarbandMateAPI)
    end
    return true
end

function Inventory:GetCharacters()
    local db = self:EnsureDB()
    local list = {}
    for _, char in pairs(db.chars) do
        list[#list + 1] = DeepCopy(char)
    end
    table.sort(list, function(a, b)
        return (a.updatedAt or 0) > (b.updatedAt or 0)
    end)
    return list
end

-- Categories / search helpers ------------------------------------------------

function Inventory:ClassifyItem(row)
    if type(row.classID) == "number" and row.classID == 12 then
        return "quest"
    end
    if (tonumber(row.quality) or 1) == 0 then
        return "junk"
    end
    local category = type(row.classID) == "number" and CATEGORY_BY_CLASS[row.classID] or nil
    return category or "other"
end

function Inventory:GetCategoryLabel(category)
    local key = "WM_INV_CATEGORY_" .. string.upper(tostring(category or "other"))
    return L[key] or tostring(category or "other")
end

function Inventory:GetQualityLabel(quality)
    local key = "WM_INV_QUALITY_" .. tostring(math.floor(tonumber(quality) or 0))
    return L[key] or tostring(quality or 0)
end

function Inventory:BuildSearchText(row)
    local parts = {
        row.name or "",
        tostring(row.itemID or ""),
        row.category or "",
        self:GetCategoryLabel(row.category),
        self:GetQualityLabel(row.quality),
        row.equipLoc or "",
        row.itemType or "",
        row.itemSubType or "",
    }
    return string.lower(table.concat(parts, " "))
end

function Inventory:EnrichRow(row)
    if (not row.name or not row.icon or row.classID == nil or row.expansionID == nil)
        and row.itemID then
        local name, icon, quality, classID, subclassID, equipLoc, itemLevel, sellPrice, itemType, itemSubType,
            expansionID =
            GetItemMetadata(row.itemID, row.icon, row.quality, nil, true)
        row.name = row.name or name
        row.icon = row.icon or icon
        if row.quality == nil then
            row.quality = quality
        end
        if row.classID == nil then
            row.classID = classID
        end
        if row.subclassID == nil then
            row.subclassID = subclassID
        end
        if row.equipLoc == nil then
            row.equipLoc = equipLoc
        end
        if row.itemLevel == nil then
            row.itemLevel = itemLevel
        end
        if row.sellPrice == nil then
            row.sellPrice = sellPrice
        end
        if row.itemType == nil then
            row.itemType = itemType
        end
        if row.itemSubType == nil then
            row.itemSubType = itemSubType
        end
        if row.expansionID == nil then
            row.expansionID = expansionID
        end
    end
    row.category = self:ClassifyItem(row)
    row.searchText = self:BuildSearchText(row)
end

local function GetAggregateCache(self)
    if self.aggregate then
        return self.aggregate
    end

    local db = self:EnsureDB()
    local aggregate = {}
    local function EnsureRow(itemID, entry)
        local row = aggregate[itemID]
        if not row then
            row = {
                itemID = itemID,
                name = entry.name,
                icon = entry.icon,
                quality = entry.quality,
                classID = entry.classID,
                subclassID = entry.subclassID,
                equipLoc = entry.equipLoc,
                itemLevel = entry.itemLevel,
                sellPrice = entry.sellPrice,
                itemType = entry.itemType,
                itemSubType = entry.itemSubType,
                expansionID = entry.expansionID,
                total = 0,
                bags = 0,
                bank = 0,
                warband = 0,
                reagent = 0,
                equipped = 0,
                mail = 0,
                auctions = 0,
                guild = 0,
                ["void"] = 0,
                chars = {},
                guilds = {},
            }
            aggregate[itemID] = row
        end
        return row
    end

    for key, char in pairs(db.chars) do
        for itemID, entry in pairs(char.items or {}) do
            local total = tonumber(entry.total) or 0
            if total > 0 then
                local row = EnsureRow(itemID, entry)
                row.total = row.total + total
                for _, kind in ipairs(CONTAINER_KINDS) do
                    if kind ~= "guild" and kind ~= "warband" then
                        row[kind] = (row[kind] or 0) + (entry[kind] or 0)
                    end
                end
                row.chars[#row.chars + 1] = {
                    key = key,
                    name = char.name or key,
                    realm = char.realm,
                    classID = char.classID,
                    classFile = char.classFile,
                    count = total,
                    bags = entry.bags or 0,
                    bank = entry.bank or 0,
                    warband = 0,
                    reagent = entry.reagent or 0,
                    equipped = entry.equipped or 0,
                    mail = entry.mail or 0,
                    auctions = entry.auctions or 0,
                    guild = 0,
                    ["void"] = entry["void"] or 0,
                }
            end
        end
    end

    if self.settings.includeWarband ~= false and type(db.warband) == "table"
        and type(db.warband.items) == "table" then
        for itemID, entry in pairs(db.warband.items) do
            local count = tonumber(entry.warband) or tonumber(entry.total) or 0
            if count > 0 then
                local row = EnsureRow(itemID, entry)
                row.total = row.total + count
                row.warband = (row.warband or 0) + count
            end
        end
    end

    for guildKey, guild in pairs(db.guilds or {}) do
        if type(guild) == "table" and type(guild.items) == "table" then
            local tabNames = {}
            for _, tab in ipairs(type(guild.tabs) == "table" and guild.tabs or {}) do
                local index = type(tab) == "table" and tonumber(tab.index) or nil
                if index and index > 0 then
                    local name = type(tab.name) == "string" and tab.name or nil
                    if name == "" then
                        name = nil
                    end
                    tabNames[index] = name
                end
            end
            for itemID, entry in pairs(guild.items) do
                local count = tonumber(entry.guild or entry.total) or 0
                if count > 0 then
                    local row = EnsureRow(itemID, entry)
                    row.total = row.total + count
                    row.guild = (row.guild or 0) + count
                    local tabs = {}
                    if type(entry.tabs) == "table" then
                        for tabIndex, tabCount in pairs(entry.tabs) do
                            local index = tonumber(tabIndex)
                            local quantity = tonumber(tabCount) or 0
                            if index and index > 0 and quantity > 0 then
                                tabs[#tabs + 1] = {
                                    index = index,
                                    count = quantity,
                                    name = tabNames[index],
                                }
                            end
                        end
                        table.sort(tabs, function(a, b)
                            return a.index < b.index
                        end)
                    end
                    row.guilds[#row.guilds + 1] = {
                        key = guildKey,
                        name = guild.name or guildKey,
                        realm = guild.realm,
                        count = count,
                        tabs = #tabs > 0 and tabs or nil,
                    }
                end
            end
        end
    end

    for _, row in pairs(aggregate) do
        row.count = row.total
        row.quantity = row.total
        self:EnrichRow(row)
        table.sort(row.chars, function(a, b)
            if (a.count or 0) ~= (b.count or 0) then
                return (a.count or 0) > (b.count or 0)
            end
            return tostring(a.name or "") < tostring(b.name or "")
        end)
        if #row.guilds > 1 then
            table.sort(row.guilds, function(a, b)
                if a.count ~= b.count then
                    return a.count > b.count
                end
                return tostring(a.name or "") < tostring(b.name or "")
            end)
        end
    end

    self.aggregate = aggregate
    return aggregate
end

local function GetAggregateRowsSorted(self)
    local aggregate = GetAggregateCache(self)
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

function Inventory:GetAggregated()
    return DeepCopy(GetAggregateCache(self))
end

function Inventory:GetAggregatedList()
    return DeepCopy(GetAggregateRowsSorted(self))
end

function Inventory:Find(itemID)
    local row = GetAggregateCache(self)[itemID]
    return row and DeepCopy(row) or nil
end

function Inventory:GetTotal(itemID)
    local row = GetAggregateCache(self)[itemID]
    return row and row.total or 0
end

function Inventory:GetTotalAt(itemID, kind)
    local row = GetAggregateCache(self)[itemID]
    if not row or type(kind) ~= "string" then
        return 0
    end
    return tonumber(row[kind]) or 0
end

function Inventory:GetLocations(itemID)
    local row = GetAggregateCache(self)[itemID]
    local result = {}
    if not row then
        return result
    end
    for _, char in ipairs(row.chars or {}) do
        if (tonumber(char.count) or 0) > 0 then
            result[#result + 1] = {
                key = char.key,
                name = char.name,
                realm = char.realm,
                classID = char.classID,
                classFile = char.classFile,
                count = tonumber(char.count) or 0,
                bags = tonumber(char.bags) or 0,
                bank = tonumber(char.bank) or 0,
                warband = tonumber(char.warband) or 0,
                reagent = tonumber(char.reagent) or 0,
                equipped = tonumber(char.equipped) or 0,
                mail = tonumber(char.mail) or 0,
                auctions = tonumber(char.auctions) or 0,
                guild = tonumber(char.guild) or 0,
                void = tonumber(char.void) or 0,
            }
        end
    end
    return result
end

local QUALITY_ALIASES = {
    poor = 0,
    common = 1,
    uncommon = 2,
    rare = 3,
    epic = 4,
    legendary = 5,
    artifact = 6,
    heirloom = 7,
}

local function ParseCompareValue(spec)
    if type(spec) ~= "string" then
        return nil
    end
    local op, value = spec:match("^(>=)(%d+)$")
    if not op then
        op, value = spec:match("^(<=)(%d+)$")
    end
    if not op then
        op, value = spec:match("^([><=])(%d+)$")
    end
    if not op then
        value = spec:match("^(%d+)$")
        if value then
            op = "="
        end
    end
    if not op or not value then
        return nil
    end
    return op, tonumber(value)
end

local function CompareNumber(actual, op, expected)
    actual = tonumber(actual) or 0
    if op == ">=" then
        return actual >= expected
    elseif op == "<=" then
        return actual <= expected
    elseif op == ">" then
        return actual > expected
    elseif op == "<" then
        return actual < expected
    end
    return actual == expected
end

local function MatchesWhere(row, value)
    if value == "bags" or value == "bag" then
        return (tonumber(row.bags) or 0) > 0
    elseif value == "bank" then
        return (tonumber(row.bank) or 0) > 0
    elseif value == "warband" or value == "account" then
        return (tonumber(row.warband) or 0) > 0
    elseif value == "reagent" or value == "reagents" then
        return (tonumber(row.reagent) or 0) > 0
    elseif value == "equipped" or value == "gear" then
        return (tonumber(row.equipped) or 0) > 0
    elseif value == "mail" then
        return (tonumber(row.mail) or 0) > 0
    elseif value == "auctions" or value == "auction" then
        return (tonumber(row.auctions) or 0) > 0
    elseif value == "guild" then
        return (tonumber(row.guild) or 0) > 0
    elseif value == "void" then
        return (tonumber(row["void"]) or 0) > 0
    end
    return false
end

local function MatchesFieldToken(row, key, value, inventory)
    if key == "id" or key == "item" then
        local expected = tonumber(value)
        return expected ~= nil and (tonumber(row.itemID) or 0) == expected
    elseif key == "cat" or key == "category" then
        local wanted = string.lower(value)
        local category = string.lower(tostring(row.category or ""))
        if category == wanted then
            return true
        end
        local label = string.lower(tostring(inventory:GetCategoryLabel(row.category) or ""))
        return label == wanted
    elseif key == "quality" or key == "q" or key == "qual" then
        local op, expected = ParseCompareValue(value)
        if op then
            return CompareNumber(row.quality, op, expected)
        end
        local alias = QUALITY_ALIASES[string.lower(value)]
        if alias ~= nil then
            return (tonumber(row.quality) or 0) == alias
        end
        return false
    elseif key == "where" or key == "in" then
        return MatchesWhere(row, string.lower(value))
    elseif key == "count" or key == "total" then
        local op, expected = ParseCompareValue(value)
        if not op then
            return false
        end
        return CompareNumber(row.total, op, expected)
    elseif key == "ilvl" or key == "itemlevel" then
        local op, expected = ParseCompareValue(value)
        if not op then
            return false
        end
        return CompareNumber(row.itemLevel, op, expected)
    elseif key == "sell" or key == "sellprice" then
        local op, expected = ParseCompareValue(value)
        if not op then
            return false
        end
        return CompareNumber(row.sellPrice, op, expected)
    elseif key == "slot" or key == "type" then
        local needle = string.lower(value)
        local fields = {
            row.equipLoc, row.itemType, row.itemSubType,
        }
        for _, field in ipairs(fields) do
            if type(field) == "string" and string.find(string.lower(field), needle, 1, true) then
                return true
            end
        end
        return false
    end
    return nil
end

function Inventory:ExportShoppingList(listName, entries)
    listName = Trim(listName or "")
    if listName == "" then
        listName = L.WM_INV_DEFAULT_AH_LIST or "WarbandMate"
    end
    local addon = rawget(_G, "Auctionator")
    local api = addon and addon.API and addon.API.v1
    if type(api) ~= "table" or type(api.CreateShoppingList) ~= "function" then
        return false, "auctionator"
    end

    local terms = {}
    local function AddEntry(raw)
        local itemID, quantity, customName
        if type(raw) == "table" then
            itemID = tonumber(raw.itemID or raw.id)
            quantity = tonumber(raw.quantity or raw.qty)
            customName = raw.name
        else
            itemID = tonumber(raw)
        end
        if not itemID or itemID <= 0 then
            return
        end

        local name = customName
        if type(name) ~= "string" or name == "" then
            local Data = GetHostData()
            if Data and type(Data.ItemProfile) == "function" then
                local ok, profile = pcall(Data.ItemProfile, itemID, { detailedLevel = false })
                if ok and type(profile) == "table" and profile.resolved == true
                    and type(profile.name) == "string" and profile.name ~= ""
                then
                    name = profile.name
                end
            end
        end
        if type(name) ~= "string" or name == "" then
            name = tostring(itemID)
        end
        name = name:gsub("[;^]", " "):gsub('^"+', ""):gsub('"+$', "")
        name = Trim(name)
        if name == "" then
            name = tostring(itemID)
        end

        local searchString
        if type(api.ConvertToSearchString) == "function" then
            local ok, converted = pcall(api.ConvertToSearchString, "WarbandMate", {
                searchString = name,
                isExact = true,
                categoryKey = "",
                quantity = (quantity and quantity > 0) and quantity or nil,
            })
            if ok and type(converted) == "string" and converted ~= "" then
                searchString = converted
            end
        end
        if not searchString then
            searchString = name
            if quantity and quantity > 0 then
                searchString = searchString .. " x" .. tostring(quantity)
            end
        end
        terms[#terms + 1] = searchString
    end

    if type(entries) == "table" then
        for _, raw in ipairs(entries) do
            AddEntry(raw)
        end
    end
    if #terms == 0 then
        return false, "empty"
    end

    local ok, err = pcall(api.CreateShoppingList, "WarbandMate", listName, terms)
    if not ok then
        return false, tostring(err)
    end
    return true, #terms
end

local function CompareRows(a, b, sort)
    local aName = string.lower(tostring(a.name or a.itemID or ""))
    local bName = string.lower(tostring(b.name or b.itemID or ""))
    if sort == "name" then
        return aName < bName
    elseif sort == "quality" then
        local aq, bq = tonumber(a.quality) or 0, tonumber(b.quality) or 0
        if aq ~= bq then
            return aq > bq
        end
        local ai, bi = tonumber(a.itemLevel) or 0, tonumber(b.itemLevel) or 0
        if ai ~= bi then
            return ai > bi
        end
        return aName < bName
    elseif sort == "count" then
        local at, bt = tonumber(a.total) or 0, tonumber(b.total) or 0
        if at ~= bt then
            return at > bt
        end
        return aName < bName
    elseif sort == "ilvl" then
        local ai, bi = tonumber(a.itemLevel) or 0, tonumber(b.itemLevel) or 0
        if ai ~= bi then
            return ai > bi
        end
        return aName < bName
    end
    local ac = CATEGORY_ORDER[a.category] or 99
    local bc = CATEGORY_ORDER[b.category] or 99
    if ac ~= bc then
        return ac < bc
    end
    local aq, bq = tonumber(a.quality) or 0, tonumber(b.quality) or 0
    if aq ~= bq then
        return aq > bq
    end
    return aName < bName
end

function Inventory:ParseSearchTokens(search)
    search = string.lower(Trim(search or ""))
    local tokens = {}
    for token in search:gmatch("%S+") do
        local negate = token:sub(1, 1) == "!"
        local value = negate and token:sub(2) or token
        if value ~= "" then
            tokens[#tokens + 1] = { value = value, negate = negate }
        end
    end
    return tokens
end

function Inventory:RowMatchesTokens(row, tokens)
    if type(tokens) ~= "table" then
        return true
    end
    for _, token in ipairs(tokens) do
        local found
        local field, fieldValue = token.value:match("^([%a_]+):(.+)$")
        if field and fieldValue then
            found = MatchesFieldToken(row, string.lower(field), fieldValue, self)
        end
        if found == nil then
            local haystack = row.searchText or self:BuildSearchText(row)
            found = haystack:find(token.value, 1, true) ~= nil
        end
        if token.negate then
            if found then
                return false
            end
        elseif not found then
            return false
        end
    end
    return true
end

function Inventory:Query(options)
    options = options or {}
    local category = options.category or "all"
    local sort = options.sort or "category"
    local tokens = self:ParseSearchTokens(options.search)
    local location = options.location
    if type(location) ~= "string" or location == "" or location == "all" then
        location = nil
    end
    local minQuality = tonumber(options.minQuality)
    if minQuality and minQuality <= 0 then
        minQuality = nil
    end
    local equipLoc = type(options.equipLoc) == "string" and options.equipLoc ~= ""
        and string.upper(options.equipLoc) or nil
    local minItemLevel = tonumber(options.minItemLevel)
    if minItemLevel and minItemLevel <= 0 then
        minItemLevel = nil
    end
    local maxItemLevel = tonumber(options.maxItemLevel)
    if maxItemLevel and maxItemLevel <= 0 then
        maxItemLevel = nil
    end
    local expansionID = tonumber(options.expansionID)
    if expansionID and expansionID < 0 then
        expansionID = nil
    end

    local list = GetAggregateRowsSorted(self)
    local result = {}
    for _, row in ipairs(list) do
        local pass = category == "all" or row.category == category
        if pass and location then
            pass = (tonumber(row[location]) or 0) > 0
        end
        if pass and minQuality then
            pass = (tonumber(row.quality) or 0) >= minQuality
        end
        if pass and equipLoc then
            pass = type(row.equipLoc) == "string" and string.upper(row.equipLoc) == equipLoc
        end
        if pass and minItemLevel then
            pass = (tonumber(row.itemLevel) or 0) >= minItemLevel
        end
        if pass and maxItemLevel then
            pass = (tonumber(row.itemLevel) or 0) <= maxItemLevel
        end
        if pass and expansionID then
            pass = tonumber(row.expansionID) == expansionID
        end
        if pass and #tokens > 0 then
            pass = self:RowMatchesTokens(row, tokens)
        end
        if pass then
            result[#result + 1] = row
        end
    end

    table.sort(result, function(a, b)
        return CompareRows(a, b, sort)
    end)
    if options.limit and #result > options.limit then
        local trimmed = {}
        for index = 1, options.limit do
            trimmed[index] = DeepCopy(result[index])
        end
        return trimmed
    end
    return DeepCopy(result)
end

function Inventory:Search(text)
    local result = self:Query({ search = text or "", sort = "count", limit = 200 })
    -- Preserve the old name-only fallback for callers passing plain text.
    if #result == 0 and type(text) == "string" and text ~= "" then
        local needle = string.lower(text)
        for _, row in ipairs(GetAggregateRowsSorted(self)) do
            if string.find(string.lower(row.name or tostring(row.itemID)), needle, 1, true) then
                result[#result + 1] = DeepCopy(row)
                if #result >= 200 then
                    break
                end
            end
        end
    end
    return result
end

function Inventory:GetLastScan()
    local db = self:EnsureDB()
    return db.lastScan or 0
end

function Inventory:GetLastScanCharacter()
    local db = self:EnsureDB()
    return db.lastChar
end

-- v2 runtime, service aliases and commands -----------------------------------

function Inventory:Count(itemID, scope)
    scope = type(scope) == "string" and string.lower(scope) or "all"
    if scope == "all" or scope == "total" or scope == "" then
        return self:GetTotal(itemID)
    end
    return self:GetTotalAt(itemID, scope)
end

function Inventory:RefreshCurrencies()
    self:ScanCurrencies()
    return self:GetCurrencies()
end

function Inventory:CreateShoppingList(listName, entries)
    return self:ExportShoppingList(listName, entries)
end

function Inventory:GetDB()
    return DeepCopy(self:EnsureDB())
end

Inventory.bankOpen = false
Inventory.guildBankOpen = false

local Runtime = {}
ns.InventoryRuntime = Runtime
Runtime.enabled = false
Runtime.tokens = {}
Runtime.pendingScans = {}
Runtime.pendingExternal = {}
Runtime.pendingCurrency = nil

local function Schedule(delay, callback)
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(delay, callback)
        return true
    end
    callback()
    return false
end

local function NotifyRefresh()
    local api = rawget(_G, "WarbandMateAPI")
    if api and type(api.RequestRefresh) == "function" then
        pcall(api.RequestRefresh, api)
    end
end

function Runtime:GetBagSkinSettings()
    return Inventory:GetSettings()
end

function Runtime:GetScanSettings()
    return Inventory:GetSettings()
end

function Runtime:IsAutoScanOn()
    return Inventory:GetSettings().autoScan == true
end

function Runtime:IsBagSkinEnabled()
    return Inventory:GetSettings().bagSkin == true
end

function Runtime:ApplyBagSkin()
    if not self.enabled then
        return
    end
    if ns.BagSkin then
        pcall(ns.BagSkin.Apply, ns.BagSkin)
    end
end

function Runtime:IsBankOpen()
    if Inventory.bankOpen ~= nil then
        return Inventory.bankOpen and true or false
    end
    return false
end

function Runtime:Enable(module)
    self.module = module
    if self.enabled then
        return
    end
    self.enabled = true
    self.tokens = {}
    self.pendingScans = {}
    self.pendingExternal = {}
    self.pendingCurrency = nil
    Inventory:EnsureDB()
    Inventory.bankOpen = Inventory.bankOpen or false
    Inventory.guildBankOpen = Inventory.guildBankOpen or false
    local api = rawget(_G, "WarbandMateAPI")
    if not (api and type(api.RegisterEvent) == "function") then
        return
    end
    local function Add(event, callback)
        local token = api:RegisterEvent(event, function(evt, ...)
            if not self.enabled then
                return
            end
            callback(evt, ...)
        end)
        if token then
            self.tokens[#self.tokens + 1] = token
        end
    end

    Add("PLAYER_LOGIN", function()
        Inventory:EnsureDB()
        self:ApplyBagSkin()
        if self:IsAutoScanOn() then
            self:RequestScan(3.0)
        end
        self:QueueCurrencyScan(3.0)
    end)
    Add("PLAYER_ENTERING_WORLD", function()
        Inventory:EnsureDB()
        self:ApplyBagSkin()
        if self:IsAutoScanOn() then
            self:RequestScan(3.0)
        end
        self:QueueCurrencyScan(3.0)
    end)
    Add("BAG_UPDATE_DELAYED", function()
        self:ApplyBagSkin()
        if self:IsAutoScanOn() then
            self:RequestScan(0.8)
        end
    end)
    Add("PLAYER_EQUIPMENT_CHANGED", function()
        if self:IsAutoScanOn() then
            self:RequestScan(0.8)
        end
    end)
    Add("PLAYERBANKSLOTS_CHANGED", function()
        if self:IsAutoScanOn() and Inventory.bankOpen then
            self:RequestScan(0.5)
        end
    end)
    Add("PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED", function()
        if self:IsAutoScanOn() and Inventory.bankOpen then
            self:RequestScan(0.5)
        end
    end)
    Add("BANKFRAME_OPENED", function()
        Inventory:EnsureDB()
        Inventory.bankOpen = true
        self:ApplyBagSkin()
        if self:IsAutoScanOn() then
            self:RequestScan(0.3)
        end
    end)
    Add("BANKFRAME_CLOSED", function()
        Inventory.bankOpen = false
    end)
    Add("CURRENCY_DISPLAY_UPDATE", function(_, currencyID)
        if currencyID and Inventory:UpdateCurrency(currencyID) then
            return
        end
        self:QueueCurrencyScan(1.0)
    end)
    Add("MAIL_SHOW", function()
        self:QueueExternalScan("mail")
    end)
    Add("MAIL_INBOX_UPDATE", function()
        self:QueueExternalScan("mail")
    end)
    Add("OWNED_AUCTIONS_UPDATED", function()
        self:QueueExternalScan("auctions")
    end)
    Add("GUILDBANKFRAME_OPENED", function()
        Inventory.guildBankOpen = true
        self:QueueExternalScan("guild")
    end)
    Add("GUILDBANKFRAME_CLOSED", function()
        Inventory.guildBankOpen = false
    end)
    Add("GUILDBANK_UPDATE_TABS", function()
        if Inventory.guildBankOpen then
            self:QueueExternalScan("guild")
        end
    end)
    Add("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, interactionType)
        local enum = Enum and type(Enum.PlayerInteractionType) == "table" and Enum.PlayerInteractionType or nil
        if not enum then
            return
        end
        if interactionType == enum.Auctioneer then
            local ah = rawget(_G, "C_AuctionHouse")
            if ah and type(ah.QueryOwnedAuctions) == "function" then
                pcall(ah.QueryOwnedAuctions, {})
            end
        elseif interactionType == enum.VoidStorageBanker then
            self:QueueExternalScan("void")
            Schedule(1.0, function()
                if self.enabled then
                    self:QueueExternalScan("void")
                end
            end)
        end
    end)
    Add("PLAYER_REGEN_ENABLED", function()
        if ns.BagSkin and (ns.BagSkin.pending or ns.BagSkin:IsEnabled()) then
            pcall(ns.BagSkin.Apply, ns.BagSkin)
        end
    end)
    self:QueueCurrencyScan(1.0)
end

function Runtime:Disable(module)
    if not self.enabled then
        return
    end
    self.enabled = false
    self.pendingScans = {}
    self.pendingExternal = {}
    self.pendingCurrency = nil
    self.scanToken = (self.scanToken or 0) + 1
    self.currencyToken = (self.currencyToken or 0) + 1
    self.externalToken = (self.externalToken or 0) + 1
    local api = rawget(_G, "WarbandMateAPI")
    if api and type(api.UnregisterEvent) == "function" then
        for index = #(self.tokens or {}), 1, -1 do
            local token = self.tokens[index]
            if token then
                pcall(api.UnregisterEvent, api, token)
            end
            self.tokens[index] = nil
        end
    end
    self.tokens = {}
    if ns.BagSkin then
        pcall(ns.BagSkin.Apply, ns.BagSkin)
    end
end

function Runtime:RequestScan(delay)
    if not self.enabled then
        return
    end
    delay = tonumber(delay) or 0.5
    self.scanToken = (self.scanToken or 0) + 1
    local token = self.scanToken
    self.pendingScans[token] = true
    Schedule(delay, function()
        if not self.enabled or self.scanToken ~= token then
            return
        end
        self.pendingScans[token] = nil
        if self:IsAutoScanOn() then
            self:ScanNow()
        end
    end)
end

function Runtime:ScanNow()
    local ok, result = pcall(Inventory.Scan, Inventory, {
        skipBank = not Inventory.bankOpen,
    })
    if not ok then
        local api = rawget(_G, "WarbandMateAPI")
        if api and type(api.LogError) == "function" then
            pcall(api.LogError, api, "inventory", tostring(result))
        end
        return nil
    end
    self.lastScanTime = Inventory:GetLastScan()
    return result
end

function Runtime:QueueCurrencyScan(delay)
    if not self.enabled then
        return
    end
    self.currencyToken = (self.currencyToken or 0) + 1
    local token = self.currencyToken
    self.pendingCurrency = token
    Schedule(tonumber(delay) or 0.5, function()
        if not self.enabled or self.pendingCurrency ~= token then
            return
        end
        self.pendingCurrency = nil
        local ok = pcall(Inventory.ScanCurrencies, Inventory)
        if not ok then
            local api = rawget(_G, "WarbandMateAPI")
            if api and type(api.LogError) == "function" then
                pcall(api.LogError, api, "inventory-currency", "scan failed")
            end
        end
    end)
end

function Runtime:QueueExternalScan(kind)
    if not self.enabled then
        return
    end
    self.externalToken = (self.externalToken or 0) + 1
    local token = self.externalToken
    self.pendingExternal[kind] = token
    Schedule(0.4, function()
        if not self.enabled or self.pendingExternal[kind] ~= token then
            return
        end
        self.pendingExternal[kind] = nil
        pcall(Inventory.ScanExternal, Inventory, kind)
    end)
end

Inventory:EnsureDB()

if ns.API and type(ns.API.RegisterCommand) == "function" and ns.Runtime then
    -- Add the module subcommands are registered through the manifest.
end
