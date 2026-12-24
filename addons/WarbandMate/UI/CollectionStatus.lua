local addonName, ns = ...

local UI = ns.UI
local CollectionStatus = {}
UI.CollectionStatus = CollectionStatus

-- Resolves whether an item's transmog appearance or collectible reward is
-- already learned, can be learned by the current character, and how the item
-- binds. The resolver is read-only and guards every client API with pcall so
-- missing or combat-restricted data simply hides the reminder instead of
-- producing an error. Badge glyphs are host-owned TGA files under media/.

local function T(en, zh)
    return ns.T(en, zh)
end

local function IsSecretValue(value)
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if ok and secret then
            return true
        end
    end
    return false
end

local function ToNumber(value)
    if type(value) == "number" then
        if value ~= value or value == math.huge or value == -math.huge or IsSecretValue(value) then
            return nil
        end
        return value
    end
    if type(value) == "string" and value ~= "" then
        local number = tonumber(value)
        if number and number == number then
            return number
        end
    end
    return nil
end

local function ReadText(value)
    if type(value) ~= "string" or value == "" or IsSecretValue(value) then
        return nil
    end
    return value
end

local Unpack = table.unpack or unpack

local function Pack(...)
    return { n = select("#", ...), ... }
end

local function CallTable(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local args = Pack(...)
    local ok, result = pcall(function()
        return Pack(fn(Unpack(args, 1, args.n)))
    end)
    if not ok then
        return nil
    end
    return result
end

local function ForEachListValue(result, callback)
    if type(result) ~= "table" then
        return
    end
    if result.n == 1 and type(result[1]) == "table" then
        for key, value in pairs(result[1]) do
            if type(key) == "number" then
                callback(value, key)
            end
        end
        return
    end
    for index = 1, result.n or #result do
        callback(result[index], index)
    end
end

local function NormalizeLink(value)
    if type(value) ~= "string" or value == "" then
        return nil
    end
    if value:find("|Hitem:", 1, true) or value:match("^item[%-?%d:]+") then
        return value
    end
    local id = value:match("^Hitem:(%d+)") or value:match("item:(%d+)")
    if id then
        return "item:" .. id
    end
    return nil
end

local function ItemIDFrom(value)
    if type(value) == "number" then
        return value > 0 and math.floor(value) or nil
    end
    if type(value) == "string" then
        local id = value:match("item:(%d+)") or value:match("|Hitem:(%d+)")
        id = tonumber(id) or tonumber(value)
        if id and id > 0 then
            return math.floor(id)
        end
    elseif type(value) == "table" then
        local id = value.itemID or value.id or value.itemId or value.link
        if id ~= nil then
            return ItemIDFrom(id)
        end
    end
    return nil
end

local ICONS = {
    known = UI:GetStyleTexture("status.collectionKnown"),
    known_other = UI:GetStyleTexture("status.collectionKnownOther"),
    partial = UI:GetStyleTexture("status.collectionPartial"),
    unusable = UI:GetStyleTexture("status.collectionUnusable"),
    unknown = UI:GetStyleTexture("status.collectionUnknown"),
    untransmoggable = UI:GetStyleTexture("status.collectionUntransmoggable"),
}
CollectionStatus.ICONS = ICONS

local BIND_COLORS = {
    soulbound = { 0.35, 0.75, 1.00 },
    boe = { 1.00, 0.82, 0.30 },
    warbound = { 1.00, 0.45, 0.78 },
    consumable = { 0.45, 0.95, 0.55 },
    unknown = { 0.86, 0.86, 0.90 },
}
CollectionStatus.BIND_COLORS = BIND_COLORS

local STATUS_COLORS = {
    good = { 0.45, 0.92, 0.55 },
    warn = { 1.00, 0.82, 0.35 },
    muted = { 0.72, 0.72, 0.76 },
    accent = { 1.00, 0.78, 0.45 },
}
CollectionStatus.STATUS_COLORS = STATUS_COLORS

-- Equip locations whose appearance can be transmogged. Jewelry, trinkets
-- and bags are intentionally excluded.
local TRANSMOG_SLOTS = {
    INVTYPE_HEAD = true,
    INVTYPE_SHOULDER = true,
    INVTYPE_BODY = true,
    INVTYPE_CHEST = true,
    INVTYPE_ROBE = true,
    INVTYPE_WAIST = true,
    INVTYPE_LEGS = true,
    INVTYPE_FEET = true,
    INVTYPE_WRIST = true,
    INVTYPE_HAND = true,
    INVTYPE_CLOAK = true,
    INVTYPE_WEAPON = true,
    INVTYPE_SHIELD = true,
    INVTYPE_2HWEAPON = true,
    INVTYPE_WEAPONMAINHAND = true,
    INVTYPE_WEAPONOFFHAND = true,
    INVTYPE_HOLDABLE = true,
    INVTYPE_RANGED = true,
    INVTYPE_RANGEDRIGHT = true,
    INVTYPE_TABARD = true,
}

local ARMOR_SLOTS = {
    INVTYPE_HEAD = true,
    INVTYPE_SHOULDER = true,
    INVTYPE_CHEST = true,
    INVTYPE_ROBE = true,
    INVTYPE_WAIST = true,
    INVTYPE_LEGS = true,
    INVTYPE_FEET = true,
    INVTYPE_WRIST = true,
    INVTYPE_HAND = true,
}

local CLASS_ARMOR_SUBCLASS = {
    WARRIOR = 4, PALADIN = 4, DEATHKNIGHT = 4,
    HUNTER = 3, SHAMAN = 3, EVOKER = 3,
    DRUID = 2, MONK = 2, ROGUE = 2, DEMONHUNTER = 2,
    MAGE = 1, PRIEST = 1, WARLOCK = 1,
}

local KIND_LABELS = {
    mount = { "Mount", "坐骑" },
    pet = { "Pet", "宠物" },
    toy = { "Toy", "玩具" },
    decor = { "Decor", "装饰" },
}

local baseCache = {}
local cacheCount = 0

local function ResetCache()
    baseCache = {}
    cacheCount = 0
end

function CollectionStatus.Invalidate()
    ResetCache()
end

local function ItemInfo(itemID)
    local Data = UI and UI.Data
    if not Data or type(Data.ItemProfile) ~= "function" then
        return nil, nil
    end
    local profile = Data.ItemProfile(itemID, { detailedLevel = false })
    if not profile or not profile.itemID or profile.itemID <= 0 then
        return nil, nil
    end
    local hasInstant = profile.classID ~= nil or (type(profile.equipLoc) == "string" and profile.equipLoc ~= "")
    if not profile.resolved and not hasInstant then
        return nil, nil
    end
    local info = {
        itemID = profile.itemID,
        name = profile.resolved and profile.name or nil,
        link = profile.link,
        quality = profile.quality,
        itemLevel = profile.itemLevel,
        itemType = profile.itemType,
        itemSubType = profile.itemSubType,
        equipLoc = profile.equipLoc or "",
        texture = profile.icon,
        classID = profile.classID,
        subClassID = profile.subClassID,
        bindType = profile.bindType,
        expansionID = profile.expansionID,
        ready = profile.resolved,
    }
    return info, info.link
end

local function GetTransmogData(itemID)
    local api = _G.C_TransmogCollection
    if not api or type(api.GetItemInfo) ~= "function" then
        return nil
    end
    local result = CallTable(api.GetItemInfo, itemID)
    if not result then
        return nil
    end
    local appearanceID, sourceID, collectedHint
    for index = 1, result.n or #result do
        local value = result[index]
        if type(value) == "number" and value > 0 then
            if not appearanceID then
                appearanceID = value
            elseif not sourceID then
                sourceID = value
            end
        elseif type(value) == "boolean" and collectedHint == nil then
            collectedHint = value
        elseif type(value) == "table" then
            if not appearanceID then
                appearanceID = ToNumber(value.itemAppearanceID or value.appearanceID or value.visualID)
            end
            if not sourceID then
                sourceID = ToNumber(value.itemModifiedAppearanceID or value.sourceID or value.id)
            end
            if collectedHint == nil then
                if type(value.isCollected) == "boolean" then
                    collectedHint = value.isCollected
                elseif type(value.collected) == "boolean" then
                    collectedHint = value.collected
                end
            end
        end
    end
    if not appearanceID and not sourceID then
        return nil
    end
    return {
        appearanceID = appearanceID,
        sourceID = sourceID,
        collectedHint = collectedHint,
    }
end

local function IsSourceKnown(api, sourceID)
    if not sourceID or type(api.PlayerHasTransmogItemModifiedAppearance) ~= "function" then
        return nil
    end
    local ok, value = pcall(api.PlayerHasTransmogItemModifiedAppearance, sourceID)
    if ok and type(value) == "boolean" and not IsSecretValue(value) then
        return value
    end
    return nil
end

local function AppearanceKnown(api, itemID, transmog)
    if transmog.collectedHint ~= nil then
        if transmog.collectedHint then
            return true, true
        end
    end
    local knownFromItem = false
    if transmog.sourceID then
        knownFromItem = IsSourceKnown(api, transmog.sourceID) == true
    end
    if not knownFromItem and not transmog.sourceID
        and type(api.PlayerHasTransmog) == "function" then
        local ok, value = pcall(api.PlayerHasTransmog, itemID)
        if ok and value == true then
            knownFromItem = true
        end
    end
    if knownFromItem then
        return true, true
    end
    local known = false
    if type(api.PlayerHasTransmog) == "function" then
        local ok, value = pcall(api.PlayerHasTransmog, itemID)
        if ok and value == true then
            known = true
        end
    end
    if not known and transmog.appearanceID and type(api.GetAllAppearanceSources) == "function" then
        local result = CallTable(api.GetAllAppearanceSources, transmog.appearanceID)
        ForEachListValue(result, function(value)
            if known then
                return
            end
            if type(value) == "number" then
                if IsSourceKnown(api, value) == true then
                    known = true
                end
            elseif type(value) == "table" then
                if value.isCollected == true then
                    known = true
                else
                    local source = ToNumber(value.sourceID or value.itemModifiedAppearanceID or value.id)
                    if source and IsSourceKnown(api, source) == true then
                        known = true
                    end
                end
            end
        end)
    end
    return known, knownFromItem
end

local function AppearanceUsable(api, transmog, itemInfo)
    local sourceID = transmog.sourceID
    local usable
    if sourceID and type(api.GetAppearanceInfoBySource) == "function" then
        local ok, info = pcall(api.GetAppearanceInfoBySource, sourceID)
        if ok and type(info) == "table" and type(info.isAnySourceValidForPlayer) == "boolean" then
            usable = info.isAnySourceValidForPlayer
        end
    end
    if usable == nil and sourceID and type(api.PlayerCanCollectSource) == "function" then
        local result = CallTable(api.PlayerCanCollectSource, sourceID)
        if result then
            local canCollect = result[2]
            if type(canCollect) == "boolean" and not IsSecretValue(canCollect) then
                usable = canCollect
            end
        end
    end
    if itemInfo.classID == 4 and ARMOR_SLOTS[itemInfo.equipLoc or ""] then
        local subClassID = itemInfo.subClassID
        if subClassID and subClassID >= 1 and subClassID <= 4 then
            local okClass, _, token = pcall(UnitClass, "player")
            local armorType = okClass and CLASS_ARMOR_SUBCLASS[token] or nil
            if armorType and armorType ~= subClassID then
                usable = false
            end
        end
    end
    return usable
end

local function ResolveCollectible(itemID, info, category)
    local collected = false
    if category == "mount" then
        local api = _G.C_MountJournal
        if not api or type(api.GetMountFromItem) ~= "function" then
            return nil
        end
        local okID, mountID = pcall(api.GetMountFromItem, itemID)
        if not okID or not mountID or type(api.GetMountInfoByID) ~= "function" then
            return nil
        end
        local mountInfo = CallTable(api.GetMountInfoByID, mountID)
        if not mountInfo then
            return nil
        end
        if type(mountInfo[1]) == "table" then
            local data = mountInfo[1]
            collected = data.isCollected == true or data.collected == true
        elseif type(mountInfo[11]) == "boolean" then
            collected = mountInfo[11]
        elseif type(mountInfo[8]) == "boolean" then
            collected = mountInfo[8]
        end
        return collected, { mountID = mountID }
    end
    if category == "pet" then
        local api = _G.C_PetJournal
        if not api or type(api.GetPetInfoByItemID) ~= "function"
            or type(api.GetNumCollectedInfo) ~= "function" then
            return nil
        end
        local petInfo = CallTable(api.GetPetInfoByItemID, itemID)
        if not petInfo then
            return nil
        end
        local speciesID
        for index = 1, petInfo.n or #petInfo do
            local value = ToNumber(petInfo[index])
            if value and value > 0 then
                speciesID = value
                break
            end
        end
        if not speciesID then
            return nil
        end
        local infoCollected = CallTable(api.GetNumCollectedInfo, speciesID)
        local count = infoCollected and ToNumber(infoCollected[1]) or nil
        if count == nil then
            return nil
        end
        collected = count > 0
        return collected, { speciesID = speciesID }
    end
    if category == "toy" then
        local api = _G.C_ToyBox
        if not api then
            return nil
        end
        local isToy = false
        if type(api.GetToyFromItem) == "function" then
            local ok, toyID = pcall(api.GetToyFromItem, itemID)
            isToy = ok and toyID ~= nil
        end
        if not isToy and type(api.GetToyInfo) == "function" then
            local result = CallTable(api.GetToyInfo, itemID)
            isToy = result ~= nil and result[1] ~= nil
        end
        if not isToy then
            return nil
        end
        local collectedValue
        if type(api.IsToyOwned) == "function" then
            local ok, owned = pcall(api.IsToyOwned, itemID)
            if ok and type(owned) == "boolean" then
                collectedValue = owned
            end
        end
        if collectedValue == nil and type(PlayerHasToy) == "function" then
            local ok, owned = pcall(PlayerHasToy, itemID)
            if ok and type(owned) == "boolean" then
                collectedValue = owned
            end
        end
        collected = collectedValue == true
        return collected, {}
    end
    if category == "decor" then
        local api = _G.C_HousingCatalog
        if not api or type(api.GetCatalogEntryInfoByItem) ~= "function" then
            return nil
        end
        local ok, entry = pcall(api.GetCatalogEntryInfoByItem, itemID)
        if not ok or type(entry) ~= "table" then
            return nil
        end
        if entry.entryID == nil and entry.entryType == nil then
            return nil
        end
        local quantity = ToNumber(entry.quantity) or 0
        local placed = ToNumber(entry.numPlaced) or 0
        collected = quantity > 0 or placed > 0
        return collected, { quantity = quantity, placed = placed }
    end
    return nil
end

local function ResolveEnsemble(itemID)
    local itemApi = _G.C_Item
    local transmogApi = _G.C_Transmog
    if not itemApi or type(itemApi.GetItemLearnTransmogSet) ~= "function" then
        return nil
    end
    local okSet, setID = pcall(itemApi.GetItemLearnTransmogSet, itemID)
    if not okSet or not setID then
        return nil
    end
    local total, known = 0, 0
    local seen = {}
    if transmogApi and type(transmogApi.GetAllSetAppearancesByID) == "function" then
        local result = CallTable(transmogApi.GetAllSetAppearancesByID, setID)
        local api = _G.C_TransmogCollection
        ForEachListValue(result, function(entry)
            if type(entry) ~= "table" then
                return
            end
            local sourceID = ToNumber(entry.itemModifiedAppearanceID or entry.sourceID or entry.id)
            local appearanceID = ToNumber(entry.itemAppearanceID or entry.appearanceID or entry.visualID)
            if sourceID then
                if not appearanceID and api and type(api.GetAppearanceSourceInfo) == "function" then
                    local okInfo, sourceInfo = pcall(api.GetAppearanceSourceInfo, sourceID)
                    if okInfo and type(sourceInfo) == "table" then
                        appearanceID = ToNumber(sourceInfo.itemAppearanceID or sourceInfo.appearanceID)
                    end
                end
                local key = tostring(appearanceID or sourceID)
                if not seen[key] then
                    seen[key] = true
                    total = total + 1
                    if api and IsSourceKnown(api, sourceID) == true then
                        known = known + 1
                    end
                end
            end
        end)
    end
    local status
    if total == 0 then
        status = "untransmoggable"
    elseif known >= total then
        status = "known"
    elseif known > 0 then
        status = "partial"
    else
        status = "unknown"
    end
    return {
        setID = setID,
        knownCount = known,
        totalCount = total,
        status = status,
        known = total > 0 and known >= total,
    }
end

local function TooltipLinesForItem(itemID, link, opts)
    local lines = {}
    local api = _G.C_TooltipInfo
    if not api then
        return lines
    end
    local function collect(data)
        if type(data) ~= "table" or type(data.lines) ~= "table" then
            return
        end
        for _, line in pairs(data.lines) do
            if type(line) == "table" then
                local left = ReadText(line.leftText)
                local right = ReadText(line.rightText)
                if left then
                    lines[#lines + 1] = left
                end
                if right then
                    lines[#lines + 1] = right
                end
            end
        end
    end
    if opts and opts.bag ~= nil and opts.slot ~= nil and type(api.GetBagItem) == "function" then
        local ok, data = pcall(api.GetBagItem, opts.bag, opts.slot)
        if ok then
            collect(data)
        end
    end
    if #lines == 0 and link and type(api.GetHyperlink) == "function" then
        local ok, data = pcall(api.GetHyperlink, link)
        if ok then
            collect(data)
        end
    end
    if #lines == 0 and itemID and type(api.GetItemByID) == "function" then
        local ok, data = pcall(api.GetItemByID, itemID)
        if ok then
            collect(data)
        end
    end
    return lines
end

local function ScanBindText(itemID, link)
    local warbound, soulbound = false, false
    local lines = TooltipLinesForItem(itemID, link, nil)
    local warboundTexts = {
        rawget(_G, "ITEM_ACCOUNTBOUND"),
        rawget(_G, "ITEM_ACCOUNTBOUND_UNTIL_EQUIP"),
        rawget(_G, "ITEM_BIND_TO_ACCOUNT"),
        rawget(_G, "ITEM_BIND_TO_ACCOUNT_UNTIL_EQUIP"),
        "Warbound",
        "战团绑定",
    }
    local soulTexts = {
        rawget(_G, "ITEM_SOULBOUND"),
        "Soulbound",
        "灵魂绑定",
    }
    for _, text in ipairs(lines) do
        for _, token in pairs(warboundTexts) do
            if type(token) == "string" and token ~= "" and text:find(token, 1, true) then
                warbound = true
                break
            end
        end
        for _, token in pairs(soulTexts) do
            if type(token) == "string" and token ~= "" and text:find(token, 1, true) then
                soulbound = true
                break
            end
        end
        if warbound then
            break
        end
    end
    return warbound, soulbound
end

local function ResolveBindType(itemID, link, info, category, opts, base)
    if category == "pet" then
        return "consumable"
    end
    local bound
    if opts and opts.bag ~= nil and opts.slot ~= nil
        and _G.C_Container and type(C_Container.GetContainerItemInfo) == "function" then
        local ok, containerInfo = pcall(C_Container.GetContainerItemInfo, opts.bag, opts.slot)
        if ok and type(containerInfo) == "table" then
            if type(containerInfo.isBound) == "boolean" then
                bound = containerInfo.isBound
            elseif type(containerInfo.isBound) == "number" then
                bound = containerInfo.isBound ~= 0
            end
        end
    end
    local warbound, soulbound
    if base then
        warbound = base.bindTextWarbound == true
        soulbound = base.bindTextSoulbound == true
    else
        warbound, soulbound = ScanBindText(itemID, link)
    end
    if warbound then
        return "warbound"
    end
    if bound == true or soulbound then
        return "soulbound"
    end
    local bindType = info.bindType
    if bindType == 1 then
        return "soulbound"
    end
    if bindType == 2 or bindType == 3 then
        return "boe"
    end
    if bound == false then
        return "boe"
    end
    return "unknown"
end

function CollectionStatus.CanCatalyze(location)
    if not location then
        return false
    end
    local api = _G.C_Item
    if not api or type(api.DoesItemExist) ~= "function"
        or type(api.IsItemConvertibleAndValidForPlayer) ~= "function" then
        return false
    end
    local okExists, exists = pcall(api.DoesItemExist, location)
    if not okExists or exists == false then
        return false
    end
    local ok, value = pcall(api.IsItemConvertibleAndValidForPlayer, location)
    return ok and value == true and not IsSecretValue(value)
end

local function ResolveBase(itemID, link)
    local cacheKey = tostring(itemID)
    local cached = baseCache[cacheKey]
    if cached then
        return cached
    end
    local info, infoLink = ItemInfo(itemID)
    if not info then
        return nil
    end
    info.link = link or info.link or infoLink
    local result = {
        itemID = itemID,
        link = info.link,
        quality = info.quality or 0,
        category = "other",
        status = "unknown",
        known = false,
        knownFromItem = false,
        usable = nil,
        canLearn = nil,
        bindType = "unknown",
    }
    local slot = info.equipLoc or ""
    local transmogApi = _G.C_TransmogCollection
    local transmog = GetTransmogData(itemID)
    if transmog and TRANSMOG_SLOTS[slot] then
        local known, knownFromItem = AppearanceKnown(transmogApi, itemID, transmog)
        local usable = AppearanceUsable(transmogApi, transmog, info)
        if usable == nil then
            usable = true
        end
        result.category = "transmog"
        result.appearanceID = transmog.appearanceID
        result.sourceID = transmog.sourceID
        result.knownFromItem = knownFromItem == true
        result.known = known == true
        result.usable = usable ~= false
        result.canLearn = not result.known and result.usable
        if result.knownFromItem then
            result.status = result.usable and "known" or "known_unusable"
        elseif result.known then
            result.status = result.usable and "known_other" or "known_other_unusable"
        else
            result.status = "unknown"
        end
    else
        local collected
        local collectibleCategory
        for _, category in ipairs({ "mount", "toy", "pet", "decor" }) do
            local candidate, extra = ResolveCollectible(itemID, info, category)
            if candidate ~= nil then
                collected = candidate
                collectibleCategory = category
                result.collectible = extra
                break
            end
        end
        if collectibleCategory then
            result.category = collectibleCategory
            result.collected = collected == true
            result.known = result.collected
            result.status = result.collected and "collected" or "uncollected"
        else
            local ensemble = ResolveEnsemble(itemID)
            if ensemble then
                result.category = "ensemble"
                result.ensemble = ensemble
                result.known = ensemble.known == true
                result.knownCount = ensemble.knownCount
                result.totalCount = ensemble.totalCount
                result.status = ensemble.status
            elseif (info.classID == 2 or info.classID == 4)
                or (slot ~= "" and slot ~= "INVTYPE_BAG" and slot ~= "INVTYPE_NON_EQUIP_IGNORE") then
                result.category = "untransmoggable"
                result.status = "untransmoggable"
                result.slot = slot
                result.known = false
            else
                result.category = "other"
                result.status = "other"
            end
        end
    end
    result.bindTextWarbound, result.bindTextSoulbound = ScanBindText(itemID, info.link)
    if cacheCount >= 1024 then
        ResetCache()
    end
    baseCache[cacheKey] = result
    cacheCount = cacheCount + 1
    return result
end

function CollectionStatus.Resolve(item, opts)
    opts = opts or {}
    local itemID = ItemIDFrom(item)
    local link = type(item) == "string" and NormalizeLink(item) or opts.link
    if type(item) == "table" then
        link = link or NormalizeLink(item.link or item.hyperlink)
    end
    if not itemID and link then
        itemID = ItemIDFrom(link)
    end
    if not itemID then
        local battlepet = type(item) == "string" and item:match("battlepet:(%d+)")
        if not battlepet and type(link) == "string" then
            battlepet = link:match("battlepet:(%d+)")
        end
        if battlepet and _G.C_PetJournal and type(C_PetJournal.GetNumCollectedInfo) == "function" then
            local speciesID = tonumber(battlepet)
            local result = CallTable(C_PetJournal.GetNumCollectedInfo, speciesID)
            local count = result and ToNumber(result[1]) or 0
            return {
                itemID = 0,
                link = link,
                category = "pet",
                status = count > 0 and "collected" or "uncollected",
                collected = count > 0,
                known = count > 0,
                bindType = "consumable",
                speciesID = speciesID,
            }
        end
        return nil
    end
    local base = ResolveBase(itemID, link)
    if not base then
        return nil
    end
    local state = {
        itemID = base.itemID,
        link = base.link or link,
        quality = base.quality,
        category = base.category,
        status = base.status,
        known = base.known,
        knownFromItem = base.knownFromItem,
        usable = base.usable,
        canLearn = base.canLearn,
        collected = base.collected,
        collectible = base.collectible,
        ensemble = base.ensemble,
        knownCount = base.knownCount,
        totalCount = base.totalCount,
        appearanceID = base.appearanceID,
        sourceID = base.sourceID,
        slot = base.slot,
    }
    local info = ItemInfo(itemID) or { itemID = itemID }
    state.bindType = ResolveBindType(itemID, state.link, info, state.category, opts, base)
    state.canCatalyze = opts.location and CollectionStatus.CanCatalyze(opts.location) or false
    return state
end

local function CategoryKindLabel(category)
    local entry = KIND_LABELS[category]
    if entry then
        return T(entry[1], entry[2])
    end
    return nil
end

function CollectionStatus.GetOverlaySpec(state)
    if type(state) ~= "table" or state.category == "other" then
        return nil
    end
    local icon
    local alpha = 1
    local category = state.category
    if category == "transmog" then
        local status = state.status
        if status == "known" then
            icon = ICONS.known
        elseif status == "known_other" then
            icon = ICONS.known_other
        elseif status == "known_unusable" or status == "known_other_unusable" then
            icon = ICONS.unusable
            alpha = 0.78
        else
            icon = ICONS.unknown
        end
    elseif category == "ensemble" then
        if state.status == "known" then
            icon = ICONS.known
        elseif state.status == "partial" then
            icon = ICONS.partial
        elseif state.status == "untransmoggable" then
            icon = ICONS.untransmoggable
            alpha = 0.72
        else
            icon = ICONS.unknown
        end
    elseif category == "untransmoggable" then
        icon = ICONS.untransmoggable
        alpha = 0.72
    else
        icon = state.collected and ICONS.known or ICONS.unknown
    end
    local bindColor = BIND_COLORS[state.bindType] or BIND_COLORS.unknown
    return {
        icon = icon,
        r = bindColor[1],
        g = bindColor[2],
        b = bindColor[3],
        alpha = alpha,
        status = state.status,
        bindType = state.bindType,
        known = state.known == true,
    }
end

function CollectionStatus.GetStatusLabel(state)
    if type(state) ~= "table" then
        return ""
    end
    local category = state.category
    if category == "transmog" then
        if state.status == "known" then
            return T("Transmog learned", "幻化已学会")
        elseif state.status == "known_other" then
            return T("Transmog learned (another item)", "幻化已学会（其他物品）")
        elseif state.status == "known_unusable" then
            return T("Transmog learned (unusable by this character)",
                "幻化已学会（当前角色无法使用）")
        elseif state.status == "known_other_unusable" then
            return T("Transmog learned (another item, unusable by this character)",
                "幻化已学会（其他物品，当前角色无法使用）")
        end
        if state.usable == false then
            return T("Transmog not learned (unusable by this character)",
                "幻化未学会（当前角色无法使用）")
        end
        return T("Transmog not learned", "幻化未学会")
    end
    if category == "ensemble" then
        local known = tonumber(state.knownCount) or 0
        local total = tonumber(state.totalCount) or 0
        if state.status == "known" then
            return string.format(T("Ensemble appearances learned (%d/%d)",
                "套装外观已学会（%d/%d）"), known, total)
        elseif state.status == "partial" then
            return string.format(T("Ensemble appearances partially learned (%d/%d)",
                "套装外观部分学会（%d/%d）"), known, total)
        elseif state.status == "untransmoggable" then
            return T("Not transmoggable as appearance", "无法作为幻化外观学习")
        end
        return string.format(T("Ensemble appearances not learned (%d/%d)",
            "套装外观未学会（%d/%d）"), known, total)
    end
    if category == "untransmoggable" then
        return T("Not transmoggable as appearance", "无法作为幻化外观学习")
    end
    local kindLabel = CategoryKindLabel(category)
    if kindLabel then
        if state.collected then
            return string.format(T("Collected: %s", "已收集：%s"), kindLabel)
        end
        return string.format(T("Not collected: %s", "未收集：%s"), kindLabel)
    end
    return ""
end

function CollectionStatus.GetBindLabel(bindType)
    if bindType == "soulbound" then
        return T("Soulbound", "灵魂绑定")
    elseif bindType == "boe" then
        return T("Bind on Equip", "装备后绑定")
    elseif bindType == "warbound" then
        return T("Warbound", "战团绑定")
    elseif bindType == "consumable" then
        return T("Consumable", "消耗品")
    end
    return nil
end

function CollectionStatus.GetTooltipLines(state, opts)
    opts = opts or {}
    local lines = {}
    if type(state) ~= "table" then
        return lines
    end
    local function AddLine(text, color, icon, kind)
        if type(text) ~= "string" or text == "" then
            return
        end
        lines[#lines + 1] = {
            text = text,
            r = color[1],
            g = color[2],
            b = color[3],
            icon = icon,
            kind = kind or "status",
        }
    end
    if state.category == "transmog" or state.category == "ensemble"
        or state.category == "untransmoggable"
        or KIND_LABELS[state.category] then
        if opts.showTransmog ~= false or KIND_LABELS[state.category] then
            local label = CollectionStatus.GetStatusLabel(state)
            if label ~= "" then
                local spec = CollectionStatus.GetOverlaySpec(state)
                local color = STATUS_COLORS.accent
                if state.category == "transmog" or state.category == "ensemble" then
                    if state.status == "known" or state.status == "known_other" then
                        color = STATUS_COLORS.good
                    elseif state.status == "known_unusable" or state.status == "known_other_unusable" then
                        color = STATUS_COLORS.warn
                    elseif state.status == "untransmoggable" then
                        color = STATUS_COLORS.muted
                    elseif state.category == "ensemble" and state.status == "partial" then
                        color = STATUS_COLORS.warn
                    else
                        color = STATUS_COLORS.accent
                    end
                elseif state.category == "untransmoggable" then
                    color = STATUS_COLORS.muted
                elseif state.collected then
                    color = STATUS_COLORS.good
                else
                    color = STATUS_COLORS.accent
                end
                AddLine(label, color, spec and spec.icon or nil, "status")
            end
        end
    end
    if opts.showBindType ~= false and state.bindType
        and state.bindType ~= "unknown" and state.bindType ~= "consumable" then
        local bindLabel = CollectionStatus.GetBindLabel(state.bindType)
        if bindLabel then
            local color = BIND_COLORS[state.bindType] or BIND_COLORS.unknown
            AddLine(string.format(T("Bind: %s", "绑定：%s"), bindLabel), color, nil, "bind")
        end
    end
    if opts.showCatalyze ~= false and state.canCatalyze then
        AddLine(T("Can be catalyzed", "可催化"), STATUS_COLORS.warn, nil, "catalyze")
    end
    return lines
end

function CollectionStatus.GetOverlayStatus(state)
    local spec = CollectionStatus.GetOverlaySpec(state)
    return spec and spec.status or nil
end
