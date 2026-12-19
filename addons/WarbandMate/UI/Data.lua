local addonName, ns = ...

local UI = ns.UI

-- Shared data resolvers and formatters. Modules should use these instead of
-- calling C_Item / C_Spell / class-color APIs directly, so unknown IDs and
-- missing APIs degrade to the same localized placeholders everywhere.
local Data = {}
UI.Data = Data

local itemCache = {}
local spellCache = {}
local toyCache = {}
local mountCache = {}
local petCache = {}
local transmogCache = {}

local FALLBACK_QUALITY = {
    [0] = { 0.62, 0.62, 0.62 },
    [1] = { 0.92, 0.92, 0.92 },
    [2] = { 0.22, 0.78, 0.25 },
    [3] = { 0.25, 0.55, 0.95 },
    [4] = { 0.72, 0.38, 0.95 },
    [5] = { 1.0, 0.58, 0.15 },
    [6] = { 0.95, 0.83, 0.45 },
    [7] = { 0.35, 0.78, 0.92 },
}

local CLASS_FALLBACK_COLORS = {
    WARRIOR = { 0.78, 0.61, 0.43 },
    PALADIN = { 0.96, 0.55, 0.73 },
    HUNTER = { 0.67, 0.83, 0.45 },
    ROGUE = { 1.00, 0.96, 0.41 },
    PRIEST = { 1.00, 1.00, 1.00 },
    DEATHKNIGHT = { 0.77, 0.12, 0.23 },
    SHAMAN = { 0.00, 0.44, 0.87 },
    MAGE = { 0.25, 0.78, 0.92 },
    WARLOCK = { 0.58, 0.51, 0.79 },
    MONK = { 0.00, 1.00, 0.59 },
    DRUID = { 1.00, 0.49, 0.04 },
    DEMONHUNTER = { 0.64, 0.19, 0.79 },
    EVOKER = { 0.20, 0.58, 0.50 },
}

local CLASS_NAMES = {
    WARRIOR = { en = "Warrior", zh = "战士" },
    PALADIN = { en = "Paladin", zh = "圣骑士" },
    HUNTER = { en = "Hunter", zh = "猎人" },
    ROGUE = { en = "Rogue", zh = "潜行者" },
    PRIEST = { en = "Priest", zh = "牧师" },
    DEATHKNIGHT = { en = "Death Knight", zh = "死亡骑士" },
    SHAMAN = { en = "Shaman", zh = "萨满祭司" },
    MAGE = { en = "Mage", zh = "法师" },
    WARLOCK = { en = "Warlock", zh = "术士" },
    MONK = { en = "Monk", zh = "武僧" },
    DRUID = { en = "Druid", zh = "德鲁伊" },
    DEMONHUNTER = { en = "Demon Hunter", zh = "恶魔猎手" },
    EVOKER = { en = "Evoker", zh = "唤魔师" },
}

local CLASS_BY_ID = {
    [1] = "WARRIOR", [2] = "PALADIN", [3] = "HUNTER", [4] = "ROGUE", [5] = "PRIEST",
    [6] = "DEATHKNIGHT", [7] = "SHAMAN", [8] = "MAGE", [9] = "WARLOCK", [10] = "MONK",
    [11] = "DRUID", [12] = "DEMONHUNTER", [13] = "EVOKER",
}

local QUALITY_NAMES = {
    [0] = { en = "Poor", zh = "劣质" },
    [1] = { en = "Common", zh = "普通" },
    [2] = { en = "Uncommon", zh = "优秀" },
    [3] = { en = "Rare", zh = "精良" },
    [4] = { en = "Epic", zh = "史诗" },
    [5] = { en = "Legendary", zh = "传说" },
    [6] = { en = "Artifact", zh = "神器" },
    [7] = { en = "Heirloom", zh = "传家宝" },
}

local PROFESSION_NAMES = {
    blacksmithing = { en = "Blacksmithing", zh = "锻造" },
    engineering = { en = "Engineering", zh = "工程学" },
    alchemy = { en = "Alchemy", zh = "炼金术" },
    enchanting = { en = "Enchanting", zh = "附魔" },
    herbalism = { en = "Herbalism", zh = "草药学" },
    mining = { en = "Mining", zh = "采矿" },
    leatherworking = { en = "Leatherworking", zh = "制皮" },
    tailoring = { en = "Tailoring", zh = "裁缝" },
    jewelcrafting = { en = "Jewelcrafting", zh = "珠宝加工" },
    inscription = { en = "Inscription", zh = "铭文" },
    skinning = { en = "Skinning", zh = "剥皮" },
    fishing = { en = "Fishing", zh = "钓鱼" },
    cooking = { en = "Cooking", zh = "烹饪" },
    archaeology = { en = "Archaeology", zh = "考古学" },
    classic = { en = "Classic", zh = "经典旧世" },
    tbc = { en = "The Burning Crusade", zh = "燃烧的远征" },
    wotlk = { en = "Wrath of the Lich King", zh = "巫妖王之怒" },
    cata = { en = "Cataclysm", zh = "大灾变" },
    mop = { en = "Mists of Pandaria", zh = "熊猫人之谜" },
    wod = { en = "Warlords of Draenor", zh = "德拉诺之王" },
    legion = { en = "Legion", zh = "军团再临" },
    bfa = { en = "Battle for Azeroth", zh = "争霸艾泽拉斯" },
    shadowlands = { en = "Shadowlands", zh = "暗影国度" },
    dragonflight = { en = "Dragonflight", zh = "巨龙时代" },
    tww = { en = "The War Within", zh = "地心之战" },
    midnight = { en = "Midnight", zh = "至暗之夜" },
    current = { en = "Current", zh = "当前" },
}

function Data.Localized(key, en, zh)
    if key == "item" then
        return ns.isZh and zh or en
    end
    return ns.T(en, zh)
end

function Data.QualityColor(quality)
    quality = tonumber(quality) or 1
    local color = FALLBACK_QUALITY[quality]
    if ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality] then
        local q = ITEM_QUALITY_COLORS[quality]
        if q.r and q.g and q.b then
            color = { q.r, q.g, q.b }
        end
    elseif C_Item and type(C_Item.GetItemQualityColor) == "function" then
        local ok, r, g, b = pcall(C_Item.GetItemQualityColor, quality)
        if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then
            color = { r, g, b }
        end
    end
    return color or FALLBACK_QUALITY[1]
end

function Data.QualityName(quality)
    local item = QUALITY_NAMES[tonumber(quality) or 1] or QUALITY_NAMES[1]
    return ns.T(item.en, item.zh)
end

function Data.ClassInfo(classFile, classID)
    local token = classFile
    if (type(token) ~= "string" or token == "") and classID then
        token = CLASS_BY_ID[tonumber(classID) or 0]
    end
    token = string.upper(tostring(token or ""))
    if token ~= "" and not CLASS_NAMES[token] then
        local numeric = tonumber(token)
        if numeric and CLASS_BY_ID[numeric] then
            token = CLASS_BY_ID[numeric]
        else
            local lowerToken = string.lower(token)
            for key, entry in pairs(CLASS_NAMES) do
                if string.lower(tostring(entry.en)) == lowerToken or entry.zh == token then
                    token = key
                    break
                end
            end
        end
    end
    if token == "" or token == "UNKNOWN" then
        return {
            token = "UNKNOWN",
            name = ns.T("Unknown", "未知"),
            color = { 0.62, 0.64, 0.68 },
            icon = "Interface\\Icons\\INV_Misc_QuestionMark",
        }
    end
    local entry = CLASS_NAMES[token]
    local name = entry and ns.T(entry.en, entry.zh) or token
    local color = CLASS_FALLBACK_COLORS[token] or { 0.62, 0.64, 0.68 }
    local classColor = nil
    if C_ClassColor and C_ClassColor.GetClassColor then
        local ok, c = pcall(C_ClassColor.GetClassColor, token)
        if ok and type(c) == "table" then
            classColor = { c.r or c[1] or color[1], c.g or c[2] or color[2], c.b or c[3] or color[3] }
        end
    elseif RAID_CLASS_COLORS and RAID_CLASS_COLORS[token] then
        local c = RAID_CLASS_COLORS[token]
        classColor = { c.r or c[1] or color[1], c.g or c[2] or color[2], c.b or c[3] or color[3] }
    end
    if classColor then
        color = classColor
    end
    -- Try the official API for localized class names if available.
    local okName = false
    if GetClassInfo and type(classID) == "number" then
        local ok, localized = pcall(GetClassInfo, classID)
        if ok and type(localized) == "string" and localized ~= "" then
            name = localized
            okName = true
        end
    end
    if not okName and C_ClassInfo and type(C_ClassInfo.GetClassInfo) == "function" and classID then
        local ok, info = pcall(C_ClassInfo.GetClassInfo, classID)
        if ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
            name = info.name
        end
    end
    return {
        token = token,
        name = name,
        color = color,
        icon = "Interface\\Icons\\ClassIcon_" .. string.lower(token),
    }
end

function Data.ClassIconTexture(classFile, classID)
    return Data.ClassInfo(classFile, classID).icon
end

function Data.ClassName(classFile, classID)
    return Data.ClassInfo(classFile, classID).name
end

function Data.ProfessionName(profId)
    local item = PROFESSION_NAMES[profId]
    if item then
        return ns.T(item.en, item.zh)
    end
    return tostring(profId or "")
end

function Data.Item(itemID, extra)
    itemID = tonumber(itemID)
    if not itemID or itemID <= 0 then
        return {
            id = 0,
            name = ns.T("Unknown Item", "未知物品"),
            icon = "Interface\\Icons\\INV_Misc_QuestionMark",
            quality = 0,
            count = (extra and tonumber(extra.count)) or 0,
        }
    end
    local cached = itemCache[itemID]
    if not cached or not cached._resolved then
        local name, link, quality, _, _, _, _, _, _, texture
        if C_Item and type(C_Item.GetItemInfo) == "function" then
            local ok, rName, rLink, rQuality, _, _, _, _, _, _, rTexture = pcall(C_Item.GetItemInfo, itemID)
            if ok then
                name, link, quality, texture = rName, rLink, rQuality, rTexture
            end
        end
        if not name and type(GetItemInfo) == "function" then
            local ok, rName, rLink, rQuality, _, _, _, _, _, _, rTexture = pcall(GetItemInfo, itemID)
            if ok then
                name, link, quality, texture = rName, rLink, rQuality, rTexture
            end
        end
        if type(texture) ~= "string" and type(texture) ~= "number" and C_Item then
            if type(C_Item.GetItemIconByID) == "function" then
                local ok, icon = pcall(C_Item.GetItemIconByID, itemID)
                if ok and (type(icon) == "string" or type(icon) == "number") then
                    texture = icon
                end
            elseif type(C_Item.GetItemIcon) == "function" then
                local ok, icon = pcall(C_Item.GetItemIcon, itemID)
                if ok and (type(icon) == "string" or type(icon) == "number") then
                    texture = icon
                end
            end
        end
        if (type(name) ~= "string" or name == "") and C_Item and type(C_Item.GetItemNameByID) == "function" then
            local ok, itemName = pcall(C_Item.GetItemNameByID, itemID)
            if ok and type(itemName) == "string" and itemName ~= "" then
                name = itemName
            end
        end
        if quality == nil and C_Item and type(C_Item.GetItemQualityByID) == "function" then
            local ok, q = pcall(C_Item.GetItemQualityByID, itemID)
            if ok then
                quality = q
            end
        end
        cached = cached or { id = itemID }
        cached.id = itemID
        cached.name = (type(name) == "string" and name ~= "") and name or (ns.isZh and ("物品 #" .. itemID) or ("Item #" .. itemID))
        cached.link = link
        cached.quality = tonumber(quality) or 0
        local validTexture = type(texture) == "string" and texture ~= ""
            or type(texture) == "number" and texture > 0
        cached.icon = validTexture and texture or "Interface\\Icons\\INV_Misc_QuestionMark"
        cached._resolved = type(name) == "string"
        itemCache[itemID] = cached
    end
    local result = {
        id = itemID,
        name = cached.name,
        link = cached.link,
        quality = cached.quality,
        qualityColor = Data.QualityColor(cached.quality),
        icon = cached.icon,
    }
    if extra then
        result.count = tonumber(extra.count) or 0
        if extra.name and (not cached._resolved) then
            result.name = extra.name
        end
        if extra.quality and not cached._resolved then
            result.quality = tonumber(extra.quality) or 0
            result.qualityColor = Data.QualityColor(result.quality)
        end
        if extra.icon and not cached._resolved then
            result.icon = extra.icon
        end
    end
    return result
end

function Data.Spell(spellID)
    spellID = tonumber(spellID)
    if not spellID or spellID <= 0 then
        return nil
    end
    local cached = spellCache[spellID]
    if cached then
        return cached
    end
    local name, icon
    if C_Spell and type(C_Spell.GetSpellInfo) == "function" then
        local ok, info = pcall(C_Spell.GetSpellInfo, spellID)
        if ok and type(info) == "table" then
            name = info.name
            icon = info.icon or info.texture
        end
    end
    if not name and type(GetSpellInfo) == "function" then
        local ok, rName, _, rIcon = pcall(GetSpellInfo, spellID)
        if ok then
            name = rName
            icon = rIcon
        end
    end
    if not icon then
        if C_Spell and type(C_Spell.GetSpellTexture) == "function" then
            local ok, texture = pcall(C_Spell.GetSpellTexture, spellID)
            if ok and type(texture) == "string" then
                icon = texture
            end
        elseif type(GetSpellTexture) == "function" then
            local ok, texture = pcall(GetSpellTexture, spellID)
            if ok and type(texture) == "string" then
                icon = texture
            end
        end
    end
    local resolved = {
        id = spellID,
        name = (type(name) == "string" and name ~= "") and name or (ns.isZh and ("法术 #" .. spellID) or ("Spell #" .. spellID)),
        icon = (type(icon) == "string" and icon ~= "") and icon or "Interface\\Icons\\INV_Misc_QuestionMark",
    }
    if type(name) == "string" and name ~= "" then
        spellCache[spellID] = resolved
    end
    return resolved
end

function Data.Toy(itemID, extra)
    itemID = tonumber(itemID) or 0
    local cached = toyCache[itemID]
    if not cached then
        local name, icon, quality
        if C_ToyBox and type(C_ToyBox.GetToyInfo) == "function" then
            local results = { pcall(C_ToyBox.GetToyInfo, itemID) }
            if results[1] then
                local first = results[2]
                if type(first) == "table" then
                    name = first.name or first.toyName
                    icon = first.icon or first.iconTexture
                    quality = tonumber(first.quality or first.itemQuality)
                else
                    -- C_ToyBox.GetToyInfo(itemID) returns:
                    -- itemID, toyName, icon, isFavorite, hasFanfare, itemQuality
                    if type(results[3]) == "string" and results[3] ~= "" then
                        name = results[3]
                    end
                    if type(results[4]) == "string" or type(results[4]) == "number" then
                        icon = results[4]
                    end
                    if type(results[7]) == "number" then
                        quality = results[7]
                    end
                end
            end
        end
        local collected = false
        if C_ToyBox and type(C_ToyBox.IsToyOwned) == "function" then
            local ok, owned = pcall(C_ToyBox.IsToyOwned, itemID)
            collected = ok and owned == true
        elseif type(PlayerHasToy) == "function" then
            local ok, owned = pcall(PlayerHasToy, itemID)
            collected = ok and owned == true
        end
        local item = Data.Item(itemID, extra)
        if quality == nil then
            quality = item.quality
        end
        cached = {
            id = itemID,
            item = item,
            name = (type(name) == "string" and name ~= "") and name or item.name,
            icon = icon or item.icon,
            quality = quality,
            qualityColor = Data.QualityColor(quality),
            collected = collected and true or false,
        }
        toyCache[itemID] = cached
    end
    return cached
end

function Data.Currency(currencyID, amount)
    currencyID = tonumber(currencyID) or 0
    amount = tonumber(amount) or 0
    local name
    if C_CurrencyInfo and type(C_CurrencyInfo.GetCurrencyInfo) == "function" then
        local ok, info = pcall(C_CurrencyInfo.GetCurrencyInfo, currencyID)
        if ok and type(info) == "table" then
            name = info.name
        end
    end
    return {
        id = currencyID,
        name = (type(name) == "string" and name ~= "") and name or (ns.isZh and ("货币 #" .. currencyID) or ("Currency #" .. currencyID)),
        amount = amount,
    }
end

local function PackCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local results = { pcall(fn, ...) }
    if not results[1] then
        return nil
    end
    return results
end

local function FirstString(results, startIndex)
    if not results then
        return nil
    end
    for index = startIndex or 2, #results do
        local value = results[index]
        if type(value) == "string" and value ~= "" then
            return value
        end
    end
    return nil
end

local function FindBoolean(results, startIndex)
    if not results then
        return nil
    end
    for index = startIndex or 2, #results do
        local value = results[index]
        if type(value) == "boolean" then
            return value
        end
    end
    return nil
end

local function LastBoolean(results)
    if not results then
        return nil
    end
    for index = #results, 2, -1 do
        local value = results[index]
        if type(value) == "boolean" then
            return value
        end
    end
    return nil
end

local function FirstIcon(results, startIndex)
    if not results then
        return nil
    end
    for index = startIndex or 2, #results do
        local value = results[index]
        if type(value) == "string" and value ~= "" then
            return value
        elseif type(value) == "number" and value > 0 then
            return value
        end
    end
    return nil
end

function Data.Mount(mountID, extra)
    extra = type(extra) == "table" and extra or nil
    mountID = tonumber(mountID) or (extra and tonumber(extra.mountID)) or 0
    local itemID = extra and tonumber(extra.itemID) or nil
    if mountID <= 0 and itemID and C_MountJournal and type(C_MountJournal.GetMountFromItem) == "function" then
        local results = PackCall(C_MountJournal.GetMountFromItem, itemID)
        mountID = results and tonumber(results[2]) or 0
    end
    if mountID <= 0 then
        return {
            id = 0,
            mountID = 0,
            itemID = itemID,
            name = (extra and extra.name) or ns.T("Unknown Mount", "未知坐骑"),
            icon = "Interface\\Icons\\INV_Misc_QuestionMark",
            collected = false,
        }
    end
    local cached = mountCache[mountID]
    if not cached then
        local name, icon, collected, spellID, sourceType, mountIDValue
        if C_MountJournal and type(C_MountJournal.GetMountInfoByID) == "function" then
            local results = PackCall(C_MountJournal.GetMountInfoByID, mountID)
            if results then
                local first = results[2]
                if type(first) == "table" then
                    name = type(first.name) == "string" and first.name or name
                    icon = first.icon or first.iconTexture or icon
                    collected = type(first.isCollected) == "boolean" and first.isCollected
                        or (type(first.collected) == "boolean" and first.collected) or collected
                    spellID = tonumber(first.spellID) or spellID
                    sourceType = tonumber(first.sourceType) or sourceType
                    mountIDValue = tonumber(first.mountID) or mountIDValue
                else
                    -- Retail signature: name, spellID, icon, isActive, isUsable,
                    -- sourceType, isFavorite, isFactionSpecific, faction,
                    -- shouldHideOnChar, isCollected, mountID, isSteadyFlight.
                    name = type(first) == "string" and first or name
                    spellID = tonumber(results[3]) or spellID
                    icon = results[4]
                    sourceType = tonumber(results[7]) or sourceType
                    if type(results[12]) == "boolean" then
                        collected = results[12]
                    else
                        collected = LastBoolean(results)
                    end
                    mountIDValue = tonumber(results[13]) or mountIDValue
                end
            end
        end
        cached = {
            id = mountID,
            mountID = mountIDValue or mountID,
            itemID = itemID,
            spellID = spellID,
            sourceType = sourceType,
            name = (type(name) == "string" and name ~= "") and name
                or (extra and extra.name)
                or ns.T("Mount #%d", "坐骑 #%d"):format(mountID),
            icon = icon or "Interface\\Icons\\INV_Misc_QuestionMark",
            collected = collected == true,
        }
        mountCache[mountID] = cached
    end
    if extra and extra.name and cached.name and cached.name:find("#", 1, true) then
        cached.name = extra.name
    end
    return cached
end

function Data.Pet(speciesID, extra)
    extra = type(extra) == "table" and extra or nil
    speciesID = tonumber(speciesID) or (extra and tonumber(extra.speciesID)) or 0
    local itemID = extra and tonumber(extra.itemID) or nil
    if speciesID <= 0 and itemID and C_PetJournal and type(C_PetJournal.GetPetInfoByItemID) == "function" then
        local results = PackCall(C_PetJournal.GetPetInfoByItemID, itemID)
        speciesID = results and tonumber(results[2]) or 0
    end
    if speciesID <= 0 then
        return {
            id = 0,
            speciesID = 0,
            itemID = itemID,
            name = (extra and extra.name) or ns.T("Unknown Pet", "未知宠物"),
            icon = "Interface\\Icons\\INV_Misc_QuestionMark",
            collected = false,
            limit = 0,
        }
    end
    local cached = petCache[speciesID]
    if not cached then
        local name, icon, petTypeID, collected, limit, sourceText, description
        if C_PetJournal and type(C_PetJournal.GetPetInfoBySpeciesID) == "function" then
            local results = PackCall(C_PetJournal.GetPetInfoBySpeciesID, speciesID)
            if results then
                local first = results[2]
                if type(first) == "table" then
                    name = type(first.name) == "string" and first.name or name
                    icon = first.icon or first.iconTexture or icon
                    petTypeID = tonumber(first.petTypeID) or petTypeID
                    sourceText = type(first.sourceText) == "string" and first.sourceText or nil
                    description = type(first.description) == "string" and first.description or nil
                else
                    name = type(first) == "string" and first or name
                    icon = results[3]
                    petTypeID = tonumber(results[4])
                    sourceText = type(results[6]) == "string" and results[6] or nil
                    description = type(results[7]) == "string" and results[7] or nil
                end
            end
        end
        if C_PetJournal and type(C_PetJournal.GetNumCollectedInfo) == "function" then
            local results = PackCall(C_PetJournal.GetNumCollectedInfo, speciesID)
            if results then
                collected = (tonumber(results[2]) or 0) > 0
                limit = tonumber(results[3]) or 0
            end
        end
        cached = {
            id = speciesID,
            speciesID = speciesID,
            itemID = itemID,
            name = (type(name) == "string" and name ~= "") and name
                or (extra and extra.name)
                or ns.T("Pet #%d", "宠物 #%d"):format(speciesID),
            icon = icon or "Interface\\Icons\\INV_Misc_QuestionMark",
            petTypeID = petTypeID,
            collected = collected == true,
            limit = limit or 0,
            sourceText = sourceText,
            description = description,
        }
        petCache[speciesID] = cached
    end
    if extra and extra.name and cached.name and cached.name:find("#", 1, true) then
        cached.name = extra.name
    end
    return cached
end

function Data.Transmog(itemID, extra)
    extra = type(extra) == "table" and extra or nil
    itemID = tonumber(itemID) or 0
    local item = Data.Item(itemID, extra)
    if itemID <= 0 then
        local fallbackName = (extra and type(extra.name) == "string" and extra.name ~= "" and extra.name)
            or item.name
        local fallbackIcon = (extra and extra.icon) or item.icon
        local fallbackQuality = (extra and tonumber(extra.quality)) or item.quality or 0
        return {
            id = 0,
            itemID = 0,
            item = item,
            name = fallbackName,
            icon = fallbackIcon,
            quality = fallbackQuality,
            qualityColor = Data.QualityColor(fallbackQuality),
            collected = false,
        }
    end
    local cached = transmogCache[itemID]
    if not cached then
        local appearanceID, collected
        if C_TransmogCollection then
            if type(C_TransmogCollection.GetItemInfo) == "function" then
                local results = PackCall(C_TransmogCollection.GetItemInfo, itemID)
                if results then
                    for index = 2, #results do
                        local value = results[index]
                        if type(value) == "number" and not appearanceID then
                            appearanceID = value
                        elseif type(value) == "boolean" then
                            collected = collected or value
                        end
                    end
                end
            end
            if collected == nil and appearanceID and type(C_TransmogCollection.GetAppearanceSources) == "function" then
                local results = PackCall(C_TransmogCollection.GetAppearanceSources, appearanceID)
                local sources = results and results[2]
                if type(sources) == "table" then
                    for _, source in ipairs(sources) do
                        if type(source) == "table" and source.isCollected == true then
                            collected = true
                            break
                        end
                    end
                end
            end
        end
        cached = {
            id = itemID,
            itemID = itemID,
            item = item,
            appearanceID = appearanceID,
            name = (extra and extra.name) or item.name,
            icon = (extra and extra.icon) or item.icon,
            quality = (extra and extra.quality) or item.quality,
            qualityColor = item.qualityColor or Data.QualityColor(item.quality),
            collected = collected == true,
        }
        transmogCache[itemID] = cached
    end
    return cached
end

-- Formatters ------------------------------------------------------------------
local function thousands(n)
    local sign = n < 0 and "-" or ""
    n = math.floor(math.abs(n) + 0.5)
    local formatted = tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if formatted:sub(1, 1) == "," then
        formatted = formatted:sub(2)
    end
    return sign .. formatted
end

function UI:FormatMoney(copper, opts)
    copper = math.floor(tonumber(copper) or 0)
    opts = opts or {}
    if opts.mode == "plain" then
        local gold = math.floor(math.abs(copper) / 10000)
        local silver = math.floor((math.abs(copper) % 10000) / 100)
        local rest = math.abs(copper) % 100
        local sign = copper < 0 and "-" or ""
        if ns.isZh then
            return string.format("%s%d金 %d银 %d铜", sign, gold, silver, rest)
        end
        return string.format("%s%dg %ds %dc", sign, gold, silver, rest)
    end
    if copper < 0 then
        return "-" .. self:FormatMoney(-copper, opts)
    end
    if copper == 0 then
        return "0"
    end
    if GetMoneyString then
        local ok, text = pcall(GetMoneyString, copper)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local rest = copper % 100
    if ns.isZh then
        return string.format("%d金 %d银 %d铜", gold, silver, rest)
    end
    return string.format("%dg %ds %dc", gold, silver, rest)
end

function UI:FormatNumber(value, opts)
    local n = tonumber(value) or 0
    opts = opts or {}
    if opts.raw then
        return thousands(n)
    end
    if math.abs(n) >= 1000000 then
        return string.format("%.1fM", n / 1000000)
    elseif math.abs(n) >= 10000 then
        return string.format("%.1fK", n / 1000)
    end
    if n == math.floor(n) then
        return tostring(math.floor(n))
    end
    return string.format("%.1f", n)
end

function UI:FormatDuration(seconds, opts)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    opts = opts or {}
    if opts.compact then
        local hours = math.floor(seconds / 3600)
        local minutes = math.floor((seconds % 3600) / 60)
        local secs = seconds % 60
        if hours > 0 then
            return string.format("%d:%02d:%02d", hours, minutes, secs)
        end
        return string.format("%d:%02d", minutes, secs)
    end
    if seconds < 60 then
        return ns.isZh and string.format("%d 秒", seconds) or string.format("%d sec", seconds)
    elseif seconds < 3600 then
        return ns.isZh and string.format("%d 分钟", math.floor(seconds / 60))
            or string.format("%d min", math.floor(seconds / 60))
    end
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    return ns.isZh and string.format("%d 小时 %d 分钟", hours, minutes)
        or string.format("%d hr %d min", hours, minutes)
end

function UI:FormatPercent(value, digits)
    value = tonumber(value) or 0
    local fmt = "%." .. tostring(tonumber(digits) or 0) .. "f%%"
    return string.format(fmt, value * 100)
end

function UI:FormatDateTime(timestamp)
    timestamp = tonumber(timestamp) or 0
    if timestamp <= 0 then
        return "--"
    end
    return (date and date("%Y-%m-%d %H:%M", timestamp)) or tostring(timestamp)
end

function UI:FormatRelativeTime(timestamp)
    timestamp = tonumber(timestamp) or 0
    if timestamp <= 0 then
        return ns.T("Never", "从未")
    end
    local diff = math.max(0, (time and time() or 0) - timestamp)
    if diff < 60 then
        return ns.T("Just now", "刚刚")
    elseif diff < 3600 then
        return string.format(ns.T("%d min ago", "%d 分钟前"), math.floor(diff / 60))
    elseif diff < 86400 then
        return string.format(ns.T("%d hr ago", "%d 小时前"), math.floor(diff / 3600))
    end
    return string.format(ns.T("%d days ago", "%d 天前"), math.floor(diff / 86400))
end
