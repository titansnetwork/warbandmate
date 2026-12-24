local addonName, ns = ...

-- Collection catalog service --------------------------------------------------
-- Reads mounts, pets, toys and transmog appearances directly from the client
-- collection APIs. No item/source database is bundled: only compact snapshots
-- of known/collected IDs are persisted to detect newly collected entries and
-- entries added by a client patch.

local Collection = {}
ns.Collection = Collection

local KINDS = { "mount", "pet", "toy", "heirloom", "transmog", "housing" }
local KIND_RANK = { mount = 1, pet = 2, toy = 3, heirloom = 4, transmog = 5, housing = 6 }
local SOURCE_ORDER = {
    "raid", "dungeon", "quest", "vendor", "worlddrop", "drop", "pvp",
    "crafted", "achievement", "tradingpost", "event", "promotion",
    "exploration", "other", "unknown",
}
local SOURCE_LABELS = {
    raid = { en = "Raid", zh = "团队副本" },
    dungeon = { en = "Dungeon", zh = "地下城" },
    quest = { en = "Quest", zh = "任务" },
    vendor = { en = "Vendor", zh = "商人" },
    worlddrop = { en = "World Drop", zh = "世界掉落" },
    drop = { en = "Drop", zh = "掉落" },
    pvp = { en = "PvP", zh = "PvP" },
    crafted = { en = "Crafted", zh = "制作" },
    achievement = { en = "Achievement", zh = "成就" },
    tradingpost = { en = "Trading Post", zh = "商栈" },
    event = { en = "Event", zh = "活动" },
    promotion = { en = "Promotion", zh = "促销" },
    exploration = { en = "Discovery", zh = "探索" },
    other = { en = "Other", zh = "其他" },
    unknown = { en = "Unknown", zh = "未知" },
}
local KIND_LABELS = {
    mount = { en = "Mount", zh = "坐骑" },
    pet = { en = "Pet", zh = "宠物" },
    toy = { en = "Toy", zh = "玩具" },
    heirloom = { en = "Heirloom", zh = "传家宝" },
    transmog = { en = "Appearances", zh = "外观" },
    housing = { en = "Housing", zh = "营区" },
}
local SCHEMA_VERSION = 1
local RECENT_LIMIT = 200
local MAX_PET_SPECIES_ID = 5000
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local SLICE_BUDGET_MS = 2.5
local sliceStartedAt = nil

local function MaybeYieldSlice()
    if type(debugprofilestop) ~= "function" or not sliceStartedAt then
        return false
    end
    local ok, now = pcall(debugprofilestop)
    if ok and type(now) == "number" and (now - sliceStartedAt) >= SLICE_BUDGET_MS then
        coroutine.yield()
        return true
    end
    return false
end

local function T(en, zh)
    if ns.T then
        return ns.T(en, zh)
    end
    return en
end

local function IsSecret(value)
    if type(issecretvalue) == "function" then
        local ok, result = pcall(issecretvalue, value)
        if ok and result then
            return true
        end
    end
    return false
end

local function IsTrue(value)
    return not IsSecret(value) and value == true
end

local function NotFalse(value)
    return IsSecret(value) or value ~= false
end

local function Pcall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local results = { pcall(fn, ...) }
    if not results[1] then
        return nil
    end
    return results
end

local function ToNumber(value)
    if value == nil then
        return nil
    end
    if type(value) == "number" then
        if value ~= value then
            return nil
        end
        if type(issecretvalue) == "function" and issecretvalue(value) then
            return nil
        end
        return value
    end
    if IsSecret(value) then
        return nil
    end
    local ok, number = pcall(tonumber, value)
    if not ok or type(number) ~= "number" or number ~= number then
        return nil
    end
    return number
end

local function CleanText(value)
    if type(value) ~= "string" or IsSecret(value) then
        return ""
    end
    if not value:find("|", 1, true)
        and not value:find("\n", 1, true)
        and not value:find("\r", 1, true)
    then
        local trimmed = value:match("^%s*(.-)%s*$") or ""
        if trimmed:find("%s%s") then
            return (trimmed:gsub("%s+", " "))
        end
        return trimmed
    end
    local text = value
        :gsub("|c%x%x%x%x%x%x%x%x", "")
        :gsub("|r", "")
        :gsub("|T.-|t", " ")
        :gsub("[\r\n]+", " ")
        :gsub("%s+", " ")
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function Now()
    if type(GetServerTime) == "function" then
        local ok, value = pcall(GetServerTime)
        if ok and type(value) == "number" and value > 0 then
            return math.floor(value)
        end
    end
    if type(time) == "function" then
        local ok, value = pcall(time)
        if ok and type(value) == "number" then
            return math.floor(value)
        end
    end
    return 0
end

local function CurrentZone()
    local mapID, zoneName
    if C_Map and type(C_Map.GetBestMapForUnit) == "function" then
        local ok, value = pcall(C_Map.GetBestMapForUnit, "player")
        if ok then
            mapID = ToNumber(value)
        end
    end
    if mapID and mapID > 0 and C_Map and type(C_Map.GetMapInfo) == "function" then
        local ok, info = pcall(C_Map.GetMapInfo, mapID)
        if ok and type(info) == "table" and type(info.name) == "string" then
            zoneName = CleanText(info.name)
        end
    end
    return mapID, (zoneName ~= "" and zoneName or nil)
end

local function GetClientInterface()
    local interface = 0
    local version, build = "", ""
    if type(GetBuildInfo) == "function" then
        local results = { pcall(GetBuildInfo) }
        if results[1] then
            version = tostring(results[2] or "")
            build = tostring(results[3] or "")
            interface = ToNumber(results[5]) or 0
        end
    end
    if ns.GameInfo and type(ns.GameInfo.GetConstants) == "function" then
        local ok, constants = pcall(ns.GameInfo.GetConstants, ns.GameInfo)
        if ok and type(constants) == "table" then
            interface = ToNumber(constants.interfaceVersion) or interface
            version = tostring(constants.clientVersion or version)
        end
    end
    return interface, version .. ":" .. build
end

-- Source normalization ---------------------------------------------------------

local mountSourceMap = {}
local transmogSourceMap = {}
local heirloomSourceMap = {}
local sourceMapsReady = false

local function NormalizeSourceToken(name)
    local token = tostring(name or ""):lower():gsub("[^a-z]", "")
    if token == "" then
        return nil
    end
    if token:find("raid", 1, true) then
        return "raid"
    elseif token:find("dungeon", 1, true) or token:find("instance", 1, true) then
        return "dungeon"
    elseif token:find("quest", 1, true) then
        return "quest"
    elseif token:find("vendor", 1, true) or token:find("merchant", 1, true) then
        return "vendor"
    elseif token:find("pvp", 1, true) or token:find("arena", 1, true) or token:find("battleground", 1, true) then
        return "pvp"
    elseif token:find("craft", 1, true) or token:find("profession", 1, true) then
        return "crafted"
    elseif token:find("achiev", 1, true) then
        return "achievement"
    elseif token:find("trading", 1, true) then
        return "tradingpost"
    elseif token:find("event", 1, true) or token:find("holiday", 1, true) or token:find("festival", 1, true) then
        return "event"
    elseif token:find("promo", 1, true) or token:find("store", 1, true)
        or token:find("shop", 1, true) or token:find("collector", 1, true)
        or token:find("blizzard", 1, true) then
        return "promotion"
    elseif token:find("worlddrop", 1, true) or token == "world" then
        return "worlddrop"
    elseif token:find("drop", 1, true) then
        return "drop"
    elseif token:find("discover", 1, true) or token:find("explor", 1, true) then
        return "exploration"
    end
    return "other"
end

local function BuildEnumMap(enumTable, target)
    if type(enumTable) ~= "table" then
        return
    end
    for name, value in pairs(enumTable) do
        if type(name) == "string" and type(value) == "number" then
            local key = NormalizeSourceToken(name)
            if key then
                target[value] = key
            end
        end
    end
end

local function EnsureSourceMaps()
    if sourceMapsReady then
        return
    end
    sourceMapsReady = true
    local enum = rawget(_G, "Enum")
    if type(enum) == "table" then
        BuildEnumMap(enum.MountSourceType, mountSourceMap)
        BuildEnumMap(enum.TransmogCollectionSource, transmogSourceMap)
        BuildEnumMap(enum.TransmogSource, transmogSourceMap)
        BuildEnumMap(enum.HeirloomSource, heirloomSourceMap)
    end
end

local function ResolveSourceKey(kind, sourceType)
    EnsureSourceMaps()
    local number = ToNumber(sourceType)
    if not number or number == 0 then
        return "unknown"
    end
    local key
    if kind == "mount" then
        key = mountSourceMap[number]
    elseif kind == "transmog" then
        key = transmogSourceMap[number]
    elseif kind == "heirloom" then
        key = heirloomSourceMap[number]
    end
    if key and SOURCE_LABELS[key] then
        return key
    end
    return "other"
end

function Collection:GetKindLabel(kind)
    local item = KIND_LABELS[kind]
    if item then
        return T(item.en, item.zh)
    end
    return tostring(kind or "")
end

function Collection:GetSourceLabel(key)
    local item = SOURCE_LABELS[key] or SOURCE_LABELS.unknown
    return T(item.en, item.zh)
end

local function ExpansionLabel(key)
    if key == nil or key == "" or key == "unknown" then
        return T("Unknown", "未知")
    end
    local Data = ns.UI and ns.UI.Data
    if Data and type(Data.ExpansionName) == "function" then
        local ok, name = pcall(Data.ExpansionName, key, T("Unknown", "未知"))
        if ok and type(name) == "string" and name ~= "" then
            return name
        end
    end
    return T("Unknown", "未知")
end

function Collection:GetExpansionLabel(key)
    return ExpansionLabel(key)
end

-- Item metadata ----------------------------------------------------------------

local ITEM_CACHE_LIMIT = 4096
local itemDataCache = {}
local itemDataCacheCount = 0
local itemExpansionCache = {}
local itemExpansionCount = 0

local function ClearItemCaches()
    itemDataCache = {}
    itemDataCacheCount = 0
    itemExpansionCache = {}
    itemExpansionCount = 0
end

local function GetItemExpansionID(itemID)
    itemID = ToNumber(itemID)
    if not itemID or itemID <= 0 then
        return nil
    end
    local cached = itemExpansionCache[itemID]
    if cached ~= nil then
        return cached or nil
    end
    local expansionID
    local infoFn = C_Item and C_Item.GetItemInfo
    if type(infoFn) == "function" then
        local ok, first, _, _, _, _, _, _, _, _, _, _, _, _, _, value = pcall(infoFn, itemID)
        if ok then
            if type(first) == "table" then
                expansionID = ToNumber(first.expansionID or first.expansion)
            else
                expansionID = ToNumber(value)
            end
        end
    end
    if itemExpansionCount >= ITEM_CACHE_LIMIT then
        itemExpansionCache = {}
        itemExpansionCount = 0
    end
    itemExpansionCache[itemID] = expansionID or false
    itemExpansionCount = itemExpansionCount + 1
    return expansionID
end

local function GetItemData(itemID)
    itemID = ToNumber(itemID)
    if not itemID or itemID <= 0 then
        return {}
    end
    local cached = itemDataCache[itemID]
    if cached then
        return cached
    end
    local data = {}
    local infoFn = C_Item and C_Item.GetItemInfo
    if type(infoFn) == "function" then
        -- Capture the fixed return list directly to avoid allocating a result table per item.
        local ok, first, link, quality, _, _, _, _, _, _, texture, _, _, _, _, expansionID =
            pcall(infoFn, itemID)
        if ok then
            if type(first) == "table" then
                if type(first.itemName) == "string" then data.name = first.itemName end
                if type(first.name) == "string" then data.name = data.name or first.name end
                if type(first.itemLink) == "string" then data.link = first.itemLink end
                if type(first.link) == "string" then data.link = data.link or first.link end
                if type(first.icon) == "string" or type(first.icon) == "number" then
                    data.icon = first.icon
                elseif type(first.itemTexture) == "string" or type(first.itemTexture) == "number" then
                    data.icon = first.itemTexture
                end
                data.quality = ToNumber(first.quality or first.itemQuality)
                data.expansionID = ToNumber(first.expansionID or first.expansion)
            else
                if type(first) == "string" and first ~= "" then data.name = first end
                if type(link) == "string" then data.link = link end
                if type(quality) == "number" then data.quality = quality end
                if type(texture) == "string" or type(texture) == "number" then
                    data.icon = texture
                end
                if type(expansionID) == "number" then
                    data.expansionID = expansionID
                end
            end
        end
    end
    if not data.name and C_Item and type(C_Item.GetItemNameByID) == "function" then
        local ok, name = pcall(C_Item.GetItemNameByID, itemID)
        if ok and type(name) == "string" and name ~= "" then
            data.name = name
        end
    end
    if not data.icon and C_Item and type(C_Item.GetItemIconByID) == "function" then
        local ok, icon = pcall(C_Item.GetItemIconByID, itemID)
        if ok and (type(icon) == "string" or type(icon) == "number") then
            data.icon = icon
        end
    end
    if data.quality == nil and C_Item and type(C_Item.GetItemQualityByID) == "function" then
        local ok, quality = pcall(C_Item.GetItemQualityByID, itemID)
        if ok then
            data.quality = ToNumber(quality)
        end
    end
    if itemDataCacheCount >= ITEM_CACHE_LIMIT then
        itemDataCache = {}
        itemDataCacheCount = 0
    end
    itemDataCache[itemID] = data
    itemDataCacheCount = itemDataCacheCount + 1
    return data
end

local function NormalizeIcon(icon)
    if IsSecret(icon) then
        return FALLBACK_ICON
    end
    if type(icon) == "string" and icon ~= "" then
        return icon
    end
    if type(icon) == "number" and icon > 0 then
        return icon
    end
    return FALLBACK_ICON
end

local function MakeEntry(entry)
    entry.kind = entry.kind or "toy"
    entry.id = ToNumber(entry.id) or 0
    entry.name = CleanText(entry.name)
    if entry.name == "" then
        entry.name = string.format(T("%s #%d", "%s #%d"), Collection:GetKindLabel(entry.kind), entry.id)
    end
    local sourceText = CleanText(entry.sourceText)
    entry.sourceText = sourceText ~= "" and sourceText or nil
    local description = CleanText(entry.description)
    entry.description = description ~= "" and description or nil
    entry.icon = NormalizeIcon(entry.icon)
    entry.quality = ToNumber(entry.quality)
    entry.collected = entry.collected == true
    entry.sourceKey = entry.sourceKey or "unknown"
    if not SOURCE_LABELS[entry.sourceKey] then
        entry.sourceKey = "unknown"
    end
    local expansionID = ToNumber(entry.expansionID)
    entry.expansionID = expansionID
    entry.expansionKey = expansionID and tostring(expansionID) or "unknown"
    local sourceLabel = Collection:GetSourceLabel(entry.sourceKey)
    if entry.kind == "transmog" then
        local count = tonumber(entry.sourceCount) or 0
        if count > 1 then
            entry.metaSource = sourceLabel .. " +" .. tostring(count - 1)
        elseif sourceLabel ~= "" then
            entry.metaSource = sourceLabel
        else
            entry.metaSource = T("Unknown", "未知")
        end
    else
        entry.metaSource = entry.sourceText or sourceLabel
    end
    entry.nameLower = string.lower(entry.name)
    -- Precompute sort keys so Query's table.sort performs a single string
    -- comparison per pair instead of recomputing formatted keys every swap.
    -- The previous comparator did ~70k nested calls for 5.6k items (~40 ms).
    local sortRank = KIND_RANK[entry.kind] or 99
    local sortId = math.max(0, math.floor(ToNumber(entry.id) or 0))
    local idKey = string.format("%012d", sortId)
    local expansionRank = expansionID and math.max(0, math.floor(expansionID)) or 9999
    local qualityRank = math.max(0, 100 - (tonumber(entry.quality) or -1))
    entry._sortExpansion = string.format("%09d", expansionRank) .. "\0"
        .. string.format("%03d", sortRank) .. "\0" .. entry.nameLower .. "\0" .. idKey
    entry._sortName = entry.nameLower .. "\0" .. string.format("%03d", sortRank) .. "\0" .. idKey
    entry._sortKind = string.format("%03d", sortRank) .. "\0" .. entry.nameLower .. "\0" .. idKey
    entry._sortQuality = string.format("%04d", qualityRank) .. "\0" .. entry.nameLower .. "\0" .. idKey
    entry.isNew = false
    return entry
end

-- Builders ---------------------------------------------------------------------

local function BuildMounts()
    local list = {}
    local api = C_MountJournal
    if not (api and type(api.GetMountIDs) == "function") then
        return list
    end
    local idsResults = Pcall(api.GetMountIDs)
    local ids = idsResults and idsResults[2]
    if type(ids) ~= "table" then
        return list
    end
    for index = 1, #ids do
        local mountID = ToNumber(ids[index])
        if mountID and mountID > 0 then
            local name, spellID, icon, sourceType, collected, mountIDValue, sourceText, description
            local infoResults = Pcall(api.GetMountInfoByID, mountID)
            if infoResults then
                local first = infoResults[2]
                if type(first) == "table" then
                    name = first.name
                    spellID = ToNumber(first.spellID)
                    icon = first.icon or first.iconTexture
                    sourceType = first.sourceType
                    collected = first.isCollected == true or first.collected == true
                    mountIDValue = ToNumber(first.mountID)
                    description = first.description
                else
                    name = type(first) == "string" and first or nil
                    spellID = ToNumber(infoResults[3])
                    icon = infoResults[4]
                    sourceType = infoResults[7]
                    -- Retail: ... isCollected is the 11th return value.
                    if type(infoResults[12]) == "boolean" then
                        collected = infoResults[12]
                    else
                        collected = false
                    end
                    mountIDValue = ToNumber(infoResults[13])
                end
            end
            if type(api.GetMountInfoExtraByID) == "function" then
                local extraResults = Pcall(api.GetMountInfoExtraByID, mountID)
                if extraResults then
                    local first = extraResults[2]
                    if type(first) == "table" then
                        sourceText = first.source or first.sourceText
                        description = description or first.description
                    else
                        description = description or extraResults[3]
                        sourceText = extraResults[4]
                    end
                end
            end
            local sourceKey = ResolveSourceKey("mount", sourceType)
            list[#list + 1] = MakeEntry({
                key = "mount:" .. tostring(mountID),
                kind = "mount",
                id = mountIDValue or mountID,
                name = name,
                icon = icon,
                spellID = spellID,
                collected = collected == true,
                sourceKey = sourceKey,
                sourceText = sourceText,
                description = description,
            })
        end
        if index % 5 == 0 then
            MaybeYieldSlice()
        end
        if index % 20 == 0 then
            coroutine.yield()
        end
    end
    return list
end

local function BuildPetsFromIndex()
    local api = C_PetJournal
    if type(api) ~= "table" or type(api.GetNumPets) ~= "function"
        or type(api.GetPetInfoByIndex) ~= "function" then
        return nil
    end
    -- The journal only indexes species matching the active filters. Enable all
    -- collected/not-collected, type and source filters (guarded for clients and
    -- tests without the filter API).
    if type(api.SetFilterChecked) == "function" then
        local collectedFlag = rawget(_G, "LE_PET_JOURNAL_FILTER_COLLECTED")
        local uncollectedFlag = rawget(_G, "LE_PET_JOURNAL_FILTER_NOT_COLLECTED")
        if collectedFlag then
            pcall(api.SetFilterChecked, collectedFlag, true)
        end
        if uncollectedFlag then
            pcall(api.SetFilterChecked, uncollectedFlag, true)
        end
    end
    if type(api.SetAllPetTypesChecked) == "function" then
        pcall(api.SetAllPetTypesChecked, true)
    end
    if type(api.SetAllPetSourcesChecked) == "function" then
        pcall(api.SetAllPetSourcesChecked, true)
    end
    local countResults = Pcall(api.GetNumPets)
    local total = ToNumber(countResults and (countResults[2] or countResults[3]))
    if not total or total <= 0 then
        return nil
    end
    total = math.min(math.floor(total), 10000)
    local list = {}
    local seenSpecies = {}
    for index = 1, total do
        local results = Pcall(api.GetPetInfoByIndex, index)
        if results then
            local first = results[2]
            local speciesID, name, icon, sourceText, description, collected
            if type(first) == "table" then
                local info = first
                speciesID = ToNumber(info.speciesID or info.petSpeciesID or info.id)
                name = info.speciesName or info.name
                icon = info.icon or info.iconTexture or info.speciesIcon
                sourceText = info.tooltip or info.sourceText or info.source
                description = info.description
                collected = info.owned == true or info.isOwned == true
                    or info.collected == true
            else
                -- petID, speciesID, owned, customName, level, favorite,
                -- isRevoked, speciesName, icon, petType, companionID, tooltip,
                -- description, isWild, canBattle, isTradeable, isUnique, obtainable
                speciesID = ToNumber(results[3])
                collected = results[4] == true
                name = results[9]
                icon = results[10]
                sourceText = results[13]
                description = results[14]
            end
            if speciesID and speciesID > 0 and not seenSpecies[speciesID] then
                local speciesName = CleanText(name or "")
                if speciesName ~= "" then
                    seenSpecies[speciesID] = true
                    list[#list + 1] = MakeEntry({
                        key = "pet:" .. tostring(speciesID),
                        kind = "pet",
                        id = speciesID,
                        name = speciesName,
                        icon = icon,
                        collected = collected == true,
                        sourceKey = (type(sourceText) == "string" and sourceText ~= "")
                            and "other" or "unknown",
                        sourceText = sourceText,
                        description = description,
                    })
                end
            end
        end
        if index % 20 == 0 then
            MaybeYieldSlice()
        end
        if index % 100 == 0 then
            coroutine.yield()
        end
    end
    if #list > 0 then
        return list
    end
    return nil
end

local function BuildPets()
    local indexed = BuildPetsFromIndex()
    if indexed then
        return indexed
    end
    local list = {}
    local api = C_PetJournal
    if not (api and type(api.GetPetInfoBySpeciesID) == "function") then
        return list
    end
    local maxSpecies = MAX_PET_SPECIES_ID
    if type(api.GetMaxSpeciesID) == "function" then
        local ok, value = pcall(api.GetMaxSpeciesID)
        local number = ToNumber(value)
        if number and number > 0 then
            maxSpecies = number
        end
    end
    for speciesID = 1, maxSpecies do
        local results = Pcall(api.GetPetInfoBySpeciesID, speciesID)
        local name, icon, sourceText, description
        if results then
            local first = results[2]
            if type(first) == "table" then
                name = first.name
                icon = first.icon or first.iconTexture
                sourceText = first.sourceText or first.source
                description = first.description
            else
                name = type(first) == "string" and first or nil
                icon = results[3]
                sourceText = results[6]
                description = results[7]
            end
        end
        if type(name) == "string" and name ~= "" then
            local collected = false
            if type(api.GetNumCollectedInfo) == "function" then
                local countResults = Pcall(api.GetNumCollectedInfo, speciesID)
                if countResults then
                    collected = (ToNumber(countResults[2]) or 0) > 0
                end
            end
            list[#list + 1] = MakeEntry({
                key = "pet:" .. tostring(speciesID),
                kind = "pet",
                id = speciesID,
                name = name,
                icon = icon,
                collected = collected,
                sourceKey = (type(sourceText) == "string" and sourceText ~= "") and "other" or "unknown",
                sourceText = sourceText,
                description = description,
            })
        end
        if speciesID % 10 == 0 then
            MaybeYieldSlice()
        end
        if speciesID % 100 == 0 then
            coroutine.yield()
        end
    end
    return list
end

local function BuildToys()
    local list = {}
    local api = C_ToyBox
    if not (api and type(api.GetNumToys) == "function" and type(api.GetToyFromIndex) == "function") then
        return list
    end
    local countResults = Pcall(api.GetNumToys)
    local count = ToNumber(countResults and countResults[2]) or 0
    if count <= 0 then
        return list
    end
    local seen = {}
    for index = 1, count do
        local results = Pcall(api.GetToyFromIndex, index)
        local itemID = ToNumber(results and results[2])
        if itemID and itemID > 0 and not seen[itemID] then
            seen[itemID] = true
            local name, icon, quality
            if type(api.GetToyInfo) == "function" then
                local infoResults = Pcall(api.GetToyInfo, itemID)
                if infoResults then
                    local first = infoResults[2]
                    if type(first) == "table" then
                        name = first.name or first.toyName
                        icon = first.icon or first.iconTexture
                        quality = first.quality or first.itemQuality
                    else
                        -- itemID, toyName, icon, isFavorite, hasFanfare, itemQuality
                        if type(infoResults[3]) == "string" and infoResults[3] ~= "" then
                            name = infoResults[3]
                        end
                        icon = infoResults[4]
                        quality = infoResults[7]
                    end
                end
            end
            local collected = false
            if type(api.IsToyOwned) == "function" then
                local ok, owned = pcall(api.IsToyOwned, itemID)
                collected = ok and owned == true
            elseif type(PlayerHasToy) == "function" then
                local ok, owned = pcall(PlayerHasToy, itemID)
                collected = ok and owned == true
            end
            local item = GetItemData(itemID)
            list[#list + 1] = MakeEntry({
                key = "toy:" .. tostring(itemID),
                kind = "toy",
                id = itemID,
                itemID = itemID,
                name = name or item.name,
                icon = icon or item.icon,
                quality = quality or item.quality,
                collected = collected,
                sourceKey = "unknown",
                expansionID = item.expansionID,
            })
        end
        if index % 5 == 0 then
            MaybeYieldSlice()
        end
        if index % 25 == 0 then
            coroutine.yield()
        end
    end
    return list
end

local function GetTransmogCategories()
    local values = {}
    local enum = rawget(_G, "Enum")
    local categoryEnum = enum and enum.TransmogCollectionType
    if type(categoryEnum) == "table" then
        for _, value in pairs(categoryEnum) do
            if type(value) == "number" and value > 0 then
                values[value] = true
            end
        end
    end
    local list = {}
    for value in pairs(values) do
        list[#list + 1] = value
    end
    table.sort(list)
    if #list == 0 then
        for index = 1, 29 do
            list[#list + 1] = index
        end
    end
    return list
end

local function ExtractListFromCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, r1, r2, r3, r4, r5, r6, r7, r8 = pcall(fn, ...)
    if not ok then
        return nil
    end
    if type(r1) == "table" then return r1 end
    if type(r2) == "table" then return r2 end
    if type(r3) == "table" then return r3 end
    if type(r4) == "table" then return r4 end
    if type(r5) == "table" then return r5 end
    if type(r6) == "table" then return r6 end
    if type(r7) == "table" then return r7 end
    if type(r8) == "table" then return r8 end
    return nil
end

local TRANSMO_SOURCE_PRIORITY = {
    raid = 1, dungeon = 2, quest = 3, vendor = 4, worlddrop = 5, drop = 6,
    pvp = 7, crafted =8, achievement = 9, tradingpost = 10, event = 11,
    promotion = 12, exploration = 13, other = 14, unknown = 15,
}

local function ReadText(value)
    if type(value) ~= "string" or value == "" or IsSecret(value) then
        return nil
    end
    return value
end

local function ReadIcon(value)
    if IsSecret(value) then
        return nil
    end
    if type(value) == "string" and value ~= "" then
        return value
    end
    if type(value) == "number" and value > 0 then
        return value
    end
    return nil
end

local function ParseItemLink(link)
    if type(link) ~= "string" or link == "" or IsSecret(link) then
        return nil, nil
    end
    local itemID = ToNumber(link:match("item:(%d+)"))
    local linkName = link:match("%[(.-)%]")
    return itemID, ReadText(linkName)
end

local function TransmogSourceFromInfo(info, sourceID)
    if type(info) ~= "table" then
        return nil
    end
    local itemID, linkName = ParseItemLink(info.itemLink)
    local resolvedSourceID = ToNumber(sourceID or info.sourceID or info.itemModID or info.itemModifiedAppearanceID)
    return {
        visualID = ToNumber(info.itemAppearanceID or info.visualID),
        sourceID = resolvedSourceID,
        itemModID = resolvedSourceID,
        itemID = itemID,
        name = linkName,
        icon = ReadIcon(info.icon),
        quality = ToNumber(info.quality),
        sourceType = info.sourceType,
        isCollected = IsTrue(info.isCollected),
        isValidSourceForPlayer = true,
        playerCanCollect = true,
        meetsTransmogPlayerCondition = true,
    }
end

local function HydrateTransmogSource(api, source)
    if type(source) ~= "table" then
        return source
    end
    local rawSourceID = source.sourceID or source.itemModID or source.itemModifiedAppearanceID or source.id
    local sourceID = ToNumber(rawSourceID)
    local rawItemID = source.itemID
    local rawName = ReadText(source.name)
    local rawIcon = ReadIcon(source.icon)
    local rawSourceType = source.sourceType
    local rawCollected = IsTrue(source.isCollected)
    local itemID = ToNumber(rawItemID)
    local name = rawName
    local icon = rawIcon
    local quality = ToNumber(source.quality)
    local sourceType = rawSourceType
    local collected = rawCollected
    if sourceID then
        -- GetSourceInfo carries itemID/name/quality/class-proficiency fields;
        -- GetAppearanceSourceInfo carries icon/itemLink across class boundaries.
        if (not itemID or not name or not icon or sourceType == nil)
            and type(api.GetSourceInfo) == "function" then
            local ok, info = pcall(api.GetSourceInfo, sourceID)
            if ok and type(info) == "table" then
                if not itemID then itemID = ToNumber(info.itemID) end
                if not name then name = ReadText(info.name) end
                if quality == nil then quality = ToNumber(info.quality) end
                if sourceType == nil then sourceType = info.sourceType end
                if not collected then collected = IsTrue(info.isCollected) end
            end
        end
        if not icon and type(api.GetSourceIcon) == "function" then
            local ok, value = pcall(api.GetSourceIcon, sourceID)
            if ok then
                icon = ReadIcon(value)
            end
        end
        if not itemID and type(api.GetSourceItemID) == "function" then
            local ok, value = pcall(api.GetSourceItemID, sourceID)
            local numeric = ok and ToNumber(value) or nil
            if numeric and numeric > 0 then
                itemID = numeric
            end
        end
        if not itemID and C_Transmog and type(C_Transmog.GetItemIDForSource) == "function" then
            local ok, value = pcall(C_Transmog.GetItemIDForSource, sourceID)
            local numeric = ok and ToNumber(value) or nil
            if numeric and numeric > 0 then
                itemID = numeric
            end
        end
        if (not itemID or not name or not icon or sourceType == nil)
            and type(api.GetAppearanceSourceInfo) == "function" then
            local ok, info = pcall(api.GetAppearanceSourceInfo, sourceID)
            if ok and type(info) == "table" then
                local infoItemID, infoName = ParseItemLink(info.itemLink)
                if not itemID then itemID = infoItemID end
                if not name and infoName then name = infoName end
                if not icon then icon = ReadIcon(info.icon) end
                if sourceType == nil then sourceType = info.sourceType end
                if not collected then collected = IsTrue(info.isCollected) end
            end
        end
    end
    if itemID == ToNumber(rawItemID) and name == rawName and icon == rawIcon
        and sourceType == rawSourceType and collected == rawCollected
        and quality == ToNumber(source.quality) then
        return source
    end
    return {
        visualID = source.visualID,
        sourceID = rawSourceID,
        itemModID = source.itemModID or rawSourceID,
        itemID = itemID or rawItemID,
        name = name or source.name,
        icon = icon or source.icon,
        quality = quality or source.quality,
        sourceType = sourceType or source.sourceType,
        isCollected = collected and true or source.isCollected,
        isValidSourceForPlayer = source.isValidSourceForPlayer,
        playerCanCollect = source.playerCanCollect,
        meetsTransmogPlayerCondition = source.meetsTransmogPlayerCondition,
    }
end

local function CollectSparseArray(list, maxCount)
    local out = {}
    if type(list) ~= "table" then
        return out, 0
    end
    local keys = {}
    for key, value in pairs(list) do
        if type(key) == "number" and value ~= nil then
            keys[#keys + 1] = key
        end
    end
    table.sort(keys)
    local total = #keys
    for index = 1, total do
        if maxCount and #out >= maxCount then
            break
        end
        out[#out + 1] = list[keys[index]]
    end
    return out, total
end

local function CollectTransmogSources(api, appearanceID)
    if type(api.GetAppearanceSources) == "function" then
        local sourceList = ExtractListFromCall(api.GetAppearanceSources, appearanceID)
        if type(sourceList) == "table" then
            local values, count = CollectSparseArray(sourceList, 6)
            local tables = {}
            local validCount = 0
            for index = 1, #values do
                local source = values[index]
                if type(source) == "table" then
                    tables[#tables + 1] = source
                    if NotFalse(source.isValidSourceForPlayer)
                        and NotFalse(source.playerCanCollect)
                        and NotFalse(source.meetsTransmogPlayerCondition) then
                        validCount = validCount + 1
                    end
                end
            end
            if validCount > 0 then
                return tables, math.max(count, #tables)
            end
        end
    end
    if type(api.GetAllAppearanceSources) == "function" then
        local ids = ExtractListFromCall(api.GetAllAppearanceSources, appearanceID)
        local values, count = CollectSparseArray(ids, 6)
        if count > 0 then
            local list = {}
            local infoFn = api.GetAppearanceSourceInfo
            if type(infoFn) == "function" then
                -- Inspect a few itemModifiedAppearance IDs for representative
                -- name/icon/sourceType instead of resolving every source.
                local limit = math.min(#values, 3)
                for index = 1, limit do
                    local id = values[index]
                    if type(id) == "table" then
                        if id.sourceID or id.itemModID or id.itemModifiedAppearanceID or id.id then
                            list[#list + 1] = id
                        end
                    elseif type(id) == "number" and id > 0 then
                        local ok, info = pcall(infoFn, id)
                        if ok and type(info) == "table" then
                            local source = TransmogSourceFromInfo(info, id)
                            if source then
                                list[#list + 1] = source
                            end
                        end
                    end
                end
            end
            return list, count
        end
    end
    return nil, 0
end

local function BuildTransmogEntry(appearanceID, appData)
    local api = C_TransmogCollection
    local appInfo = type(appData) == "table" and appData or nil
    local collected = (appInfo and (IsTrue(appInfo.isCollected) or IsTrue(appInfo.collected))) or false
    local sourceList, rawCount = CollectTransmogSources(api, appearanceID)
    local validCount = 0
    local primaryKey
    local primaryPriority
    local rep
    if type(sourceList) == "table" then
        for index = 1, #sourceList do
            local source = sourceList[index]
            if type(source) == "table" then
                local valid = NotFalse(source.isValidSourceForPlayer)
                    and NotFalse(source.playerCanCollect)
                    and NotFalse(source.meetsTransmogPlayerCondition)
                if valid then
                    validCount = validCount + 1
                    if IsTrue(source.isCollected) then
                        collected = true
                    end
                    local key = ResolveSourceKey("transmog", source.sourceType)
                    if key ~= "unknown" then
                        local priority = TRANSMO_SOURCE_PRIORITY[key] or 50
                        if not primaryPriority or priority < primaryPriority then
                            primaryKey = key
                            primaryPriority = priority
                        end
                    end
                    if not rep then
                        rep = source
                    elseif ToNumber(source.itemID) and not ToNumber(rep.itemID) then
                        rep = source
                    elseif ToNumber(source.itemID) and ToNumber(rep.itemID) and IsTrue(source.isCollected)
                        and not IsTrue(rep.isCollected)
                    then
                        rep = source
                    end
                end
            end
        end
    end
    if not rep and not appInfo then
        return nil
    end
    if rep then
        rep = HydrateTransmogSource(api, rep)
        if IsTrue(rep and rep.isCollected) then
            collected = true
        end
        if not primaryKey then
            local key = ResolveSourceKey("transmog", rep and rep.sourceType)
            if key ~= "unknown" then
                primaryKey = key
            end
        end
    end
    local itemID = ToNumber(rep and rep.itemID) or ToNumber(appInfo and appInfo.itemID)
    local quality = ToNumber(rep and rep.quality) or ToNumber(appInfo and appInfo.quality)
    local name = ReadText(appInfo and appInfo.name)
        or ReadText(appInfo and appInfo.itemName)
        or ReadText(rep and rep.name)
    local icon = ReadIcon(appInfo and appInfo.icon)
        or ReadIcon(appInfo and appInfo.iconTexture)
        or ReadIcon(rep and rep.icon)
    local expansionID = ToNumber(rep and rep.expansionID)
        or ToNumber(appInfo and appInfo.expansionID)
    if not name or not icon or quality == nil then
        local item = itemID and GetItemData(itemID) or nil
        if item then
            name = name or ReadText(item.name)
            icon = icon or ReadIcon(item.icon)
            quality = quality == nil and item.quality or quality
            expansionID = expansionID or item.expansionID
        end
    elseif not expansionID and itemID then
        expansionID = GetItemExpansionID(itemID)
    end
    local sourceKey = primaryKey or "unknown"
    local sourceCount = validCount
    if sourceCount < 1 then
        sourceCount = rawCount > 0 and rawCount or 1
    end
    return MakeEntry({
        key = "transmog:" .. tostring(appearanceID),
        kind = "transmog",
        id = appearanceID,
        itemID = itemID,
        name = name,
        icon = icon,
        quality = quality,
        collected = collected,
        sourceKey = sourceKey,
        sourceCount = sourceCount,
        expansionID = expansionID,
        description = appInfo and appInfo.description,
    })
end

local function UpdateTransmogProgress(appearanceState, list, catIndex, totalCategories)
    if appearanceState then
        appearanceState.entryCount = #list
        if totalCategories and totalCategories > 0 then
            appearanceState.categoryProgress = catIndex / totalCategories
        end
    end
end

local function BuildTransmog(appearanceState)
    local list = {}
    local api = C_TransmogCollection
    if not api then
        return list
    end
    local categorySource
    local getterKind = "categories"
    if type(api.GetCategoryAppearances) == "function" then
        categorySource = GetTransmogCategories()
    elseif type(api.GetAllAppearances) == "function" then
        categorySource = { "all" }
        getterKind = "all"
    else
        return list
    end
    local seen = {}
    local totalCategories = #categorySource
    for catIndex = 1, totalCategories do
        local categoryID = categorySource[catIndex]
        local apps
        if getterKind == "all" then
            apps = ExtractListFromCall(api.GetAllAppearances)
        else
            apps = ExtractListFromCall(api.GetCategoryAppearances, categoryID)
        end
        if type(apps) == "table" then
            local processedSinceYield = 0
            for index = 1, #apps do
                local raw = apps[index]
                local appID, appData
                if type(raw) == "table" then
                    appID = ToNumber(raw.appearanceID or raw.visualID or raw.id)
                    appData = raw
                else
                    appID = ToNumber(raw)
                end
                if appID and appID > 0 and not seen[appID] then
                    seen[appID] = true
                    local entry = BuildTransmogEntry(appID, appData)
                    if entry then
                        list[#list + 1] = entry
                    end
                    processedSinceYield = processedSinceYield + 1
                    MaybeYieldSlice()
                    if processedSinceYield >= 8 then
                        processedSinceYield = 0
                        UpdateTransmogProgress(appearanceState, list, catIndex, totalCategories)
                        coroutine.yield()
                    end
                end
            end
        end
        UpdateTransmogProgress(appearanceState, list, catIndex, totalCategories)
        coroutine.yield()
    end
    seen = nil
    return list
end

local state
local housingCache = { searcher = nil, results = nil, pending = false, lastRequest = 0 }

local function ResolveHousingInfo(api, raw)
    if type(raw) == "table" then
        local recordID = ToNumber(raw.recordID)
        if not recordID and type(raw.entryID) == "table" then
            recordID = ToNumber(raw.entryID.recordID)
        end
        if not recordID then
            recordID = ToNumber(raw.id)
        end
        local entryType = ToNumber(raw.entryType) or 1
        if recordID and type(api.GetCatalogEntryInfoByRecordID) == "function" then
            local results = Pcall(api.GetCatalogEntryInfoByRecordID, entryType, recordID)
            if results and type(results[2]) == "table" then
                return results[2]
            end
        end
        local variantID = raw.entryVariantID or raw.variantIdentifier
        if variantID and type(api.GetCatalogEntryVariantInfo) == "function" then
            local results = Pcall(api.GetCatalogEntryVariantInfo, variantID)
            if results and type(results[2]) == "table" then
                local info = results[2]
                local infoRecord = ToNumber(info.recordID)
                if infoRecord and type(api.GetCatalogEntryInfoByRecordID) == "function" then
                    local fuller = Pcall(api.GetCatalogEntryInfoByRecordID,
                        ToNumber(info.entryType) or entryType, infoRecord)
                    if fuller and type(fuller[2]) == "table" then
                        return fuller[2]
                    end
                end
                return info
            end
        end
        if raw.itemID and type(api.GetCatalogEntryInfoByItem) == "function" then
            local results = Pcall(api.GetCatalogEntryInfoByItem, raw.itemID)
            if results and type(results[2]) == "table" then
                return results[2]
            end
        end
        if recordID and raw.name ~= nil then
            return raw
        end
    elseif type(raw) == "number" and type(api.GetCatalogEntryVariantInfo) == "function" then
        local results = Pcall(api.GetCatalogEntryVariantInfo, raw)
        if results and type(results[2]) == "table" then
            local info = results[2]
            local infoRecord = ToNumber(info.recordID)
            if infoRecord and type(api.GetCatalogEntryInfoByRecordID) == "function" then
                local fuller = Pcall(api.GetCatalogEntryInfoByRecordID,
                    ToNumber(info.entryType) or 1, infoRecord)
                if fuller and type(fuller[2]) == "table" then
                    return fuller[2]
                end
            end
            return info
        end
    end
    return nil
end

local function QueueHousingRebuild()
    local function run()
        if not state then
            return
        end
        if state.status == "building" then
            state.queuedRefreshKinds["housing"] = true
        elseif Collection and type(Collection.Rebuild) == "function" then
            Collection:Rebuild("housing")
        end
    end
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(0, run)
    else
        run()
    end
end

local function RunHousingSearch()
    local api = rawget(_G, "C_HousingCatalog")
    if not (api and type(api.CreateCatalogSearcher) == "function") then
        return false
    end
    if housingCache.pending then
        return false
    end
    if not housingCache.searcher then
        local results = Pcall(api.CreateCatalogSearcher)
        local searcher = results and results[2]
        if not searcher then
            return false
        end
        housingCache.searcher = searcher
    end
    local searcher = housingCache.searcher
    local function call(name, ...)
        if type(searcher[name]) ~= "function" then
            return nil
        end
        return Pcall(searcher[name], searcher, ...)
    end
    call("SetAutoUpdateOnParamChanges", false)
    call("SetCollected", true)
    call("SetUncollected", true)
    call("SetBaseVariantOnly", true)
    call("SetSearchText", "")
    call("SetResultsUpdatedCallback", function(results)
        if type(results) ~= "table" then
            results = {}
        end
        housingCache.results = results
        housingCache.pending = false
        if not housingCache.inBuild then
            QueueHousingRebuild()
        end
    end)
    housingCache.pending = true
    housingCache.lastRequest = Now()
    local runResults = call("RunSearch")
    if runResults == nil and type(searcher.RunSearch) ~= "function" then
        housingCache.pending = false
        return false
    end
    if housingCache.pending and type(searcher.GetCatalogSearchResults) == "function" then
        local polled = Pcall(searcher.GetCatalogSearchResults, searcher)
        if polled and type(polled[2]) == "table" and #polled[2] > 0 then
            housingCache.results = polled[2]
            housingCache.pending = false
        end
    end
    return true
end

local function BuildHeirlooms()
    local list = {}
    local api = rawget(_G, "C_Heirloom")
    if not (api and type(api.PlayerHasHeirloom) == "function") then
        return list
    end
    local ids = {}
    if type(api.GetHeirloomItemIDs) == "function" then
        local results = Pcall(api.GetHeirloomItemIDs)
        if results and type(results[2]) == "table" then
            ids = results[2]
        end
    elseif type(api.GetNumHeirlooms) == "function"
        and type(api.GetHeirloomItemIDFromDisplayedIndex) == "function"
    then
        local countResults = Pcall(api.GetNumHeirlooms)
        local count = ToNumber(countResults and countResults[2]) or 0
        for index = 1, count do
            local results = Pcall(api.GetHeirloomItemIDFromDisplayedIndex, index)
            local itemID = ToNumber(results and results[2])
            if itemID and itemID > 0 then
                ids[#ids + 1] = itemID
            end
        end
    end
    local seen = {}
    for index = 1, #ids do
        local itemID = ToNumber(ids[index])
        if itemID and itemID > 0 and not seen[itemID] then
            seen[itemID] = true
            local name, icon, sourceType, upgradeLevel, minLevel, maxLevel, effectiveLevel
            if type(api.GetHeirloomInfo) == "function" then
                local results = Pcall(api.GetHeirloomInfo, itemID)
                if results then
                    local first = results[2]
                    if type(first) == "table" then
                        name = first.name
                        icon = first.itemTexture or first.icon
                        sourceType = first.source
                        upgradeLevel = ToNumber(first.upgradeLevel)
                        effectiveLevel = ToNumber(first.effectiveLevel)
                        minLevel = ToNumber(first.minLevel)
                        maxLevel = ToNumber(first.maxLevel)
                    else
                        -- name, itemEquipLoc, isPvP, itemTexture, upgradeLevel,
                        -- source, searchFiltered, effectiveLevel, minLevel, maxLevel
                        name = type(first) == "string" and first or nil
                        icon = results[5]
                        upgradeLevel = ToNumber(results[6])
                        sourceType = results[7]
                        effectiveLevel = ToNumber(results[9])
                        minLevel = ToNumber(results[10])
                        maxLevel = ToNumber(results[11])
                    end
                end
            end
            local collected = false
            local ok, owned = pcall(api.PlayerHasHeirloom, itemID)
            if ok then
                collected = owned == true
            end
            local item = GetItemData(itemID)
            list[#list + 1] = MakeEntry({
                key = "heirloom:" .. tostring(itemID),
                kind = "heirloom",
                id = itemID,
                itemID = itemID,
                name = name or item.name,
                icon = icon or item.icon,
                quality = item.quality or 7,
                collected = collected,
                sourceKey = ResolveSourceKey("heirloom", sourceType),
                expansionID = item.expansionID,
                upgradeLevel = upgradeLevel,
                effectiveLevel = effectiveLevel,
                minLevel = minLevel,
                maxLevel = maxLevel,
            })
        end
        if index % 20 == 0 then
            MaybeYieldSlice()
            coroutine.yield()
        end
    end
    return list
end

local function BuildHousing()
    local list = {}
    local api = rawget(_G, "C_HousingCatalog")
    if not api then
        return list
    end
    if housingCache.results == nil then
        local now = Now()
        if not housingCache.pending
            and (now == 0 or now - (housingCache.lastRequest or 0) >= 15)
        then
            housingCache.inBuild = true
            RunHousingSearch()
            housingCache.inBuild = false
        end
        if housingCache.results == nil and housingCache.searcher
            and type(housingCache.searcher.GetCatalogSearchResults) == "function"
        then
            local polled = Pcall(housingCache.searcher.GetCatalogSearchResults, housingCache.searcher)
            if polled and type(polled[2]) == "table" and #polled[2] > 0 then
                housingCache.results = polled[2]
                housingCache.pending = false
            end
        end
        if housingCache.results == nil then
            return list
        end
    end
    local seen = {}
    local rawList = housingCache.results
    for index = 1, #rawList do
        local info = ResolveHousingInfo(api, rawList[index])
        if type(info) == "table" then
            local recordID = ToNumber(info.recordID)
            if not recordID and type(info.entryID) == "table" then
                recordID = ToNumber(info.entryID.recordID)
            end
            local itemID = ToNumber(info.itemID)
            recordID = recordID or itemID or index
            local key = "housing:" .. tostring(recordID)
            if not seen[key] then
                seen[key] = true
                local stored = ToNumber(info.totalNumStored or info.quantity) or 0
                local placed = ToNumber(info.totalNumPlaced or info.numPlaced) or 0
                local redeemable = ToNumber(info.remainingRedeemable) or 0
                local collected = stored > 0 or placed > 0 or redeemable > 0
                    or info.collected == true
                local item = itemID and GetItemData(itemID) or {}
                local sourceText = CleanText(info.sourceText)
                local sourceKey = sourceText ~= "" and NormalizeSourceToken(sourceText) or "unknown"
                local iconAtlas = type(info.iconAtlas) == "string" and info.iconAtlas ~= ""
                    and info.iconAtlas or nil
                local description = info.isUniqueTrophy
                    and T("Unique trophy decor.", "独特奖杯装饰。") or nil
                list[#list + 1] = MakeEntry({
                    key = key,
                    kind = "housing",
                    id = recordID,
                    itemID = itemID,
                    name = info.name or item.name,
                    icon = ReadIcon(info.iconTexture) or ReadIcon(item.icon),
                    iconAtlas = iconAtlas,
                    quality = ToNumber(info.quality) or item.quality,
                    collected = collected,
                    sourceKey = sourceKey,
                    sourceText = sourceText ~= "" and sourceText or nil,
                    expansionID = ToNumber(info.expansionID) or item.expansionID,
                    stored = stored,
                    placed = placed,
                    redeemable = redeemable,
                    description = description,
                })
            end
        end
        if index % 20 == 0 then
            MaybeYieldSlice()
            coroutine.yield()
        end
    end
    return list
end

local function BuildEntriesForKind(kind, appearanceState)
    if kind == "mount" then
        return BuildMounts()
    elseif kind == "pet" then
        return BuildPets()
    elseif kind == "toy" then
        return BuildToys()
    elseif kind == "heirloom" then
        return BuildHeirlooms()
    elseif kind == "transmog" then
        return BuildTransmog(appearanceState)
    elseif kind == "housing" then
        return BuildHousing()
    end
    return {}
end

-- Compact ID snapshot encoding -------------------------------------------------

local ID_ENCODING_PREFIX = "2|"

-- ID encoding v2 stores absolute IDs in encounter order (no sort, no huge
-- delta table). Chunked concatenation lets yieldable snapshots respect the
-- per-frame slice budget instead of blocking one frame for ~200 ms.
local function EncodeIDs(ids, yieldable)
    if type(ids) ~= "table" or #ids == 0 then
        return ""
    end
    local out = {}
    local parts = {}
    local count = 0
    for index = 1, #ids do
        local value = math.floor(ToNumber(ids[index]) or 0)
        if value > 0 then
            parts[#parts + 1] = tostring(value)
            count = count + 1
            if #parts >= 512 then
                out[#out + 1] = table.concat(parts, ",")
                parts = {}
                if yieldable then
                    MaybeYieldSlice()
                    coroutine.yield()
                end
            elseif yieldable and index % 1024 == 0 then
                MaybeYieldSlice()
            end
        end
    end
    if #parts > 0 then
        out[#out + 1] = table.concat(parts, ",")
    end
    if count == 0 then
        return ""
    end
    return ID_ENCODING_PREFIX .. table.concat(out, ",")
end

local function DecodeIDs(encoded, yieldable)
    local set = {}
    if type(encoded) ~= "string" or encoded == "" then
        return set
    end
    if encoded:sub(1, 2) == ID_ENCODING_PREFIX then
        local body = encoded:sub(3)
        local count = 0
        for part in body:gmatch("[^,]+") do
            local value = ToNumber(part)
            if value and value > 0 then
                set[math.floor(value)] = true
            end
            count = count + 1
            if yieldable and count % 2048 == 0 then
                MaybeYieldSlice()
                coroutine.yield()
            end
        end
        return set
    end
    -- Legacy delta-encoded snapshot strings.
    local previous = 0
    for part in encoded:gmatch("[^,]+") do
        local delta = ToNumber(part)
        if delta then
            previous = previous + math.floor(delta)
            set[previous] = true
        end
    end
    return set
end

Collection._EncodeIDs = EncodeIDs
Collection._DecodeIDs = DecodeIDs

-- Service state ----------------------------------------------------------------

local function EmptyByKind()
    local byKind = {}
    for _, kind in ipairs(KINDS) do
        byKind[kind] = {}
    end
    return byKind
end

state = {
    status = "idle",
    progress = 0,
    progressText = "",
    entries = {},
    byKind = EmptyByKind(),
    byKey = {},
    builtKinds = {},
    options = {
        includeTransmog = true,
        history = false,
        notify = false,
    },
    listeners = {},
    snapshotRecorded = false,
    dirty = false,
    buildGeneration = 0,
    queuedRefreshKinds = {},
    queuedRefreshAll = false,
}

local function GetStore(create)
    local db = ns.db
    if type(db) ~= "table" then
        return nil
    end
    if type(db.data) ~= "table" then
        if not create then
            return nil
        end
        db.data = {}
    end
    local store = db.data.collection
    if type(store) ~= "table" then
        if not create then
            return nil
        end
        store = {}
        db.data.collection = store
    end
    if create then
        store.schema = store.schema or SCHEMA_VERSION
        if type(store.recent) ~= "table" then
            store.recent = {}
        end
        if type(store.targets) ~= "table" then
            store.targets = {}
        end
    end
    return store
end

local function Notify(reason, payload)
    local listeners = state.listeners
    if #listeners == 0 then
        return
    end
    local snapshot = {}
    for index = 1, #listeners do
        snapshot[index] = listeners[index]
    end
    for index = 1, #snapshot do
        local listener = snapshot[index]
        local ok, err = pcall(listener, reason, payload)
        if not ok and ns.LogError then
            ns:LogError("collection:listener", tostring(err))
        end
    end
end

function Collection:Subscribe(listener)
    if type(listener) ~= "function" then
        return nil
    end
    state.listeners[#state.listeners + 1] = listener
    return listener
end

function Collection:Unsubscribe(listener)
    if not listener then
        return false
    end
    for index = #state.listeners, 1, -1 do
        if state.listeners[index] == listener then
            table.remove(state.listeners, index)
            return true
        end
    end
    return false
end

function Collection:SetNewCollectedHandler(handler)
    state.newCollectedHandler = type(handler) == "function" and handler or nil
end

function Collection:GetNewCollectedHandler()
    return state.newCollectedHandler
end

local function RebuildIndex()
    local entries = {}
    local byKey = {}
    for _, kind in ipairs(KINDS) do
        if state.builtKinds[kind] then
            local list = state.byKind[kind] or {}
            for index = 1, #list do
                local entry = list[index]
                entries[#entries + 1] = entry
                byKey[entry.key] = entry
            end
        end
    end
    state.entries = entries
    state.byKey = byKey
end

local function ProcessSnapshot(kindList, entriesSource, yieldable)
    local store = GetStore(true)
    if not store then
        return {}
    end
    local old = store.snapshot
    local currentInterface, currentBuild = GetClientInterface()
    local versionChanged = old ~= nil and (old.interface ~= currentInterface or old.build ~= currentBuild)
    local snapshot = old or { known = {}, collected = {}, newIDs = {} }
    snapshot.known = snapshot.known or {}
    snapshot.collected = snapshot.collected or {}
    snapshot.newIDs = snapshot.newIDs or {}
    local newly = {}
    local now = Now()
    local mapID, zoneName = CurrentZone()
    for _, kind in ipairs(kindList) do
        local entries = (entriesSource and entriesSource[kind]) or state.byKind[kind] or {}
        -- Async housing search may not have delivered results on the first
        -- build. Do not record an empty baseline for housing, otherwise the
        -- later searcher rebuild would flag every owned decor as newly
        -- collected history.
        local skipSnapshot = kind == "housing" and housingCache.results == nil
        if skipSnapshot then
            for index = 1, #entries do
                entries[index].isNew = false
            end
        else
        local knownIDs = {}
        local collectedIDs = {}
        local oldCollected = old and old.collected and old.collected[kind]
        local oldCollectedSet = type(oldCollected) == "string"
            and DecodeIDs(oldCollected, yieldable) or nil
        for index = 1, #entries do
            local entry = entries[index]
            knownIDs[#knownIDs + 1] = entry.id
            if entry.collected then
                collectedIDs[#collectedIDs + 1] = entry.id
                if oldCollectedSet and not oldCollectedSet[entry.id] then
                    newly[#newly + 1] = entry
                end
            end
            if yieldable then
                MaybeYieldSlice()
                if index % 200 == 0 then
                    coroutine.yield()
                end
            end
        end
        local oldKnown = old and old.known and old.known[kind]
        local oldKnownSet = nil
        if versionChanged then
            oldKnownSet = type(oldKnown) == "string"
                and DecodeIDs(oldKnown, yieldable) or nil
        end
        local newIDSet = {}
        if versionChanged and oldKnownSet then
            local added = {}
            for index = 1, #knownIDs do
                local id = knownIDs[index]
                if not oldKnownSet[id] then
                    added[#added + 1] = id
                    newIDSet[id] = true
                end
                if yieldable then
                    MaybeYieldSlice()
                    if index % 500 == 0 then
                        coroutine.yield()
                    end
                end
            end
            snapshot.newIDs[kind] = EncodeIDs(added, yieldable)
        elseif old and not versionChanged and old.newIDs and type(old.newIDs[kind]) == "string"
            and oldKnown ~= nil
        then
            newIDSet = DecodeIDs(old.newIDs[kind], yieldable)
            snapshot.newIDs[kind] = old.newIDs[kind]
        else
            snapshot.newIDs[kind] = ""
        end
        snapshot.known[kind] = EncodeIDs(knownIDs, yieldable)
        snapshot.collected[kind] = EncodeIDs(collectedIDs, yieldable)
        for index = 1, #entries do
            local entry = entries[index]
            entry.isNew = newIDSet[entry.id] and true or false
            if yieldable then
                MaybeYieldSlice()
                if index % 500 == 0 then
                    coroutine.yield()
                end
            end
        end
        end
        if yieldable then
            coroutine.yield()
        end
    end
    snapshot.interface = currentInterface
    snapshot.build = currentBuild
    snapshot.takenAt = now
    snapshot.initialized = true
    store.snapshot = snapshot
    if #newly > 0 then
        local recent = store.recent
        for index = 1, #newly do
            local entry = newly[index]
            recent[#recent + 1] = {
                key = entry.key,
                at = now,
                mapID = mapID,
                zone = zoneName,
            }
        end
        while #recent > RECENT_LIMIT do
            table.remove(recent, 1)
        end
    end
    return newly
end

local ResolveTargetEntry

local function ComputeSummary()
    local store = GetStore(false)
    local summary = {
        total = 0,
        collected = 0,
        uncollected = 0,
        percent = 0,
        byKind = {},
        newTotal = 0,
        newUncollected = 0,
        recentCount = store and #store.recent or 0,
        targetCount = 0,
        lastRefreshAt = store and store.snapshot and store.snapshot.takenAt or 0,
    }
    for _, kind in ipairs(KINDS) do
        local kindSummary = { total = 0, collected = 0, uncollected = 0, percent = 0, built = state.builtKinds[kind] == true }
        if kindSummary.built then
            local list = state.byKind[kind] or {}
            for index = 1, #list do
                local entry = list[index]
                kindSummary.total = kindSummary.total + 1
                if entry.collected then
                    kindSummary.collected = kindSummary.collected + 1
                else
                    kindSummary.uncollected = kindSummary.uncollected + 1
                end
                if entry.isNew then
                    summary.newTotal = summary.newTotal + 1
                    if not entry.collected then
                        summary.newUncollected = summary.newUncollected + 1
                    end
                end
            end
            if kindSummary.total > 0 then
                kindSummary.percent = kindSummary.collected / kindSummary.total
            end
            summary.total = summary.total + kindSummary.total
            summary.collected = summary.collected + kindSummary.collected
            summary.uncollected = summary.uncollected + kindSummary.uncollected
        end
        summary.byKind[kind] = kindSummary
    end
    if summary.total > 0 then
        summary.percent = summary.collected / summary.total
    end
    if store then
        for key in pairs(store.targets or {}) do
            if ResolveTargetEntry(key) then
                summary.targetCount = summary.targetCount + 1
            end
        end
    end
    state.summary = summary
    return summary
end

function Collection:GetSummary()
    if not state.summary then
        return ComputeSummary()
    end
    return state.summary
end

function Collection:IsReady()
    return state.status == "ready"
end

function Collection:IsBuilding()
    return state.status == "building"
end

function Collection:GetState()
    return {
        status = state.status,
        progress = state.progress,
        progressText = state.progressText,
        ready = state.status == "ready",
        building = state.status == "building",
        includeTransmog = state.options.includeTransmog,
    }
end

function Collection:IsKindEnabled(kind)
    if kind == "transmog" then
        return state.options.includeTransmog == true
    end
    return KIND_RANK[kind] ~= nil
end

function Collection:GetEntries(kind)
    if kind then
        if not state.builtKinds[kind] then
            return {}
        end
        return state.byKind[kind] or {}
    end
    return state.entries
end

function Collection:GetEntry(key)
    return state.byKey[key]
end

local function KindOrderList()
    local list = {}
    for _, kind in ipairs(KINDS) do
        if state.builtKinds[kind] then
            list[#list + 1] = kind
        end
    end
    return list
end

function Collection:GetBuiltKinds()
    return KindOrderList()
end

function Collection:GetAvailableExpansions()
    local seen = {}
    for _, kind in ipairs(KINDS) do
        if state.builtKinds[kind] then
            local list = state.byKind[kind] or {}
            for index = 1, #list do
                seen[list[index].expansionKey] = true
            end
        end
    end
    local keyed = {}
    for key in pairs(seen) do
        local id = ToNumber(key)
        keyed[#keyed + 1] = { key = key, order = id or 9999 }
    end
    table.sort(keyed, function(a, b)
        if a.order ~= b.order then
            return a.order < b.order
        end
        return a.key < b.key
    end)
    local out = {}
    for index = 1, #keyed do
        local item = keyed[index]
        out[#out + 1] = { value = item.key, text = ExpansionLabel(item.key) }
    end
    return out
end

function Collection:GetAvailableSources()
    local seen = {}
    for _, kind in ipairs(KINDS) do
        if state.builtKinds[kind] then
            local list = state.byKind[kind] or {}
            for index = 1, #list do
                seen[list[index].sourceKey] = true
            end
        end
    end
    local out = {}
    for _, key in ipairs(SOURCE_ORDER) do
        if seen[key] then
            out[#out + 1] = { value = key, text = Collection:GetSourceLabel(key) }
        end
    end
    return out
end

-- Query ------------------------------------------------------------------------

local kindSearchText, sourceSearchText, expansionSearchText = {}, {}, {}
local function CachedLower(cache, key, labelFn)
    local text = cache[key]
    if text == nil then
        text = string.lower(tostring(labelFn() or ""))
        cache[key] = text
    end
    return text
end

local function EntryMatchesText(entry, query)
    if query == "" then
        return true
    end
    local name = entry.nameLower or string.lower(entry.name or "")
    local kindText = CachedLower(kindSearchText, entry.kind, function()
        return Collection:GetKindLabel(entry.kind)
    end)
    local sourceText = CachedLower(sourceSearchText, entry.sourceKey, function()
        return Collection:GetSourceLabel(entry.sourceKey)
    end)
    local expansionText = CachedLower(expansionSearchText, entry.expansionKey, function()
        return ExpansionLabel(entry.expansionKey)
    end)
    for term in query:gmatch("%S+") do
        local matched = name:find(term, 1, true) ~= nil
            or kindText:find(term, 1, true) ~= nil
            or sourceText:find(term, 1, true) ~= nil
            or expansionText:find(term, 1, true) ~= nil
        if not matched and entry.sourceText and entry.sourceText ~= "" then
            matched = string.lower(entry.sourceText):find(term, 1, true) ~= nil
        end
        if not matched and entry.metaSource and entry.metaSource ~= "" then
            local meta = entry.metaSource
            local sourceLabel = Collection:GetSourceLabel(entry.sourceKey)
            if meta ~= sourceLabel then
                matched = string.lower(meta):find(term, 1, true) ~= nil
            end
        end
        if not matched then
            return false
        end
    end
    return true
end

function Collection:Query(filters)
    local diagnostics = ns.Diagnostics
    local started = diagnostics and diagnostics:Now() or nil
    filters = type(filters) == "table" and filters or {}
    local kindFilter = filters.kind
    if kindFilter and kindFilter ~= "all" and kindFilter ~= "" then
        if not KIND_RANK[kindFilter] then
            kindFilter = nil
        end
    else
        kindFilter = nil
    end
    local expansionFilter = filters.expansion
    if expansionFilter == "all" or expansionFilter == "" then
        expansionFilter = nil
    end
    local sourceFilter = filters.source
    if sourceFilter == "all" or sourceFilter == "" then
        sourceFilter = nil
    end
    local status = filters.status or "all"
    local query = string.lower(CleanText(filters.text or ""))
    local store = GetStore(false)
    local targets = store and store.targets or {}
    local recentAt = {}
    if store and type(store.recent) == "table" then
        for index = 1, #store.recent do
            local item = store.recent[index]
            if item and item.key then
                recentAt[item.key] = math.max(recentAt[item.key] or 0, tonumber(item.at) or 0)
            end
        end
    end
    local pool = kindFilter and (state.byKind[kindFilter] or {}) or state.entries
    local results = {}
    local uncollected = 0
    for index = 1, #pool do
        local entry = pool[index]
        if (not expansionFilter or entry.expansionKey == expansionFilter)
            and (not sourceFilter or entry.sourceKey == sourceFilter)
            and EntryMatchesText(entry, query)
        then
            local accept = true
            if status == "uncollected" then
                accept = entry.collected ~= true
            elseif status == "collected" then
                accept = entry.collected == true
            elseif status == "targets" then
                accept = targets[entry.key] ~= nil
            elseif status == "new" then
                accept = entry.isNew == true
            end
            if accept then
                results[#results + 1] = entry
                if not entry.collected then
                    uncollected = uncollected + 1
                end
            end
        end
    end
    local sortKey = filters.sort or "expansion"
    if sortKey == "name" then
        table.sort(results, function(a, b)
            return (a._sortName or "") < (b._sortName or "")
        end)
    elseif sortKey == "quality" then
        table.sort(results, function(a, b)
            return (a._sortQuality or "") < (b._sortQuality or "")
        end)
    elseif sortKey == "kind" then
        table.sort(results, function(a, b)
            return (a._sortKind or "") < (b._sortKind or "")
        end)
    elseif sortKey == "recent" then
        table.sort(results, function(a, b)
            local at, bt = recentAt[a.key] or 0, recentAt[b.key] or 0
            if at ~= bt then return at > bt end
            local an, bn = a.nameLower or "", b.nameLower or ""
            if an ~= bn then return an < bn end
            return a.id < b.id
        end)
    else
        table.sort(results, function(a, b)
            return (a._sortExpansion or "") < (b._sortExpansion or "")
        end)
    end
    if diagnostics and started then
        diagnostics:AfterCollectionQuery(diagnostics:Now() - started, #pool, #results, sortKey)
    end
    return results, { uncollected = uncollected, totalBuilt = #state.entries }
end

function Collection:RandomUncollected(opts)
    opts = type(opts) == "table" and opts or {}
    local pool = {}
    local kindFilter = opts.kind
    local entries = (kindFilter and kindFilter ~= "all" and state.byKind[kindFilter]) or state.entries
    for index = 1, #entries do
        local entry = entries[index]
        if not entry.collected and entry.usable ~= false then
            pool[#pool + 1] = entry
        end
    end
    if #pool == 0 then
        return nil
    end
    return pool[math.random(1, #pool)]
end

-- Targets / recent -------------------------------------------------------------

ResolveTargetEntry = function(key)
    local entry = state.byKey[key]
    if entry then
        return entry
    end
    local extras = ns.CollectionExtras
    if extras and type(extras.GetEntryByKey) == "function" then
        local ok, value = pcall(extras.GetEntryByKey, key)
        if ok and value then
            return value
        end
    end
    return nil
end

function Collection:IsTarget(key)
    local store = GetStore(false)
    return store ~= nil and store.targets ~= nil and store.targets[key] ~= nil
end

function Collection:SetTarget(key, enabled)
    if type(key) ~= "string" or key == "" then
        return false
    end
    local entry = ResolveTargetEntry(key)
    if not entry and not key:match("^[%w_]+:%d+$") then
        return false
    end
    local store = GetStore(true)
    if not store then
        return false
    end
    store.targets = store.targets or {}
    if enabled then
        store.targets[key] = Now()
    else
        store.targets[key] = nil
    end
    ComputeSummary()
    Notify("targets", entry or { key = key })
    return true
end

function Collection:SetWishlist(key, enabled)
    return self:SetTarget(key, enabled)
end

function Collection:IsWishlisted(key)
    return self:IsTarget(key)
end

function Collection:ToggleWishlist(key)
    local enabled = not self:IsTarget(key)
    if self:SetTarget(key, enabled) then
        return enabled
    end
    return nil
end

function Collection:GetTargets()
    local store = GetStore(false)
    local out = {}
    if not store or type(store.targets) ~= "table" then
        return out
    end
    for key, at in pairs(store.targets) do
        local entry = ResolveTargetEntry(key)
        if entry then
            out[#out + 1] = { entry = entry, at = tonumber(at) or 0 }
        end
    end
    table.sort(out, function(a, b)
        if a.at ~= b.at then
            return a.at > b.at
        end
        return a.entry.key < b.entry.key
    end)
    local list = {}
    for index = 1, #out do
        list[#list + 1] = out[index].entry
    end
    return list
end

function Collection:GetRecent()
    local store = GetStore(false)
    local out = {}
    if not store or type(store.recent) ~= "table" then
        return out
    end
    for index = #store.recent, 1, -1 do
        local item = store.recent[index]
        if type(item) == "table" and item.key then
            local entry = state.byKey[item.key]
            if entry then
                out[#out + 1] = {
                    key = item.key,
                    at = tonumber(item.at) or 0,
                    mapID = item.mapID,
                    zone = item.zone,
                    entry = entry,
                }
            end
        end
    end
    return out
end

function Collection:ClearRecent()
    local store = GetStore(true)
    if not store then
        return 0
    end
    local count = #store.recent
    store.recent = {}
    ComputeSummary()
    Notify("recent")
    return count
end

-- Build lifecycle --------------------------------------------------------------

local function FinishBuild(generation, fullBuild)
    if generation ~= state.buildGeneration then
        return
    end
    ClearItemCaches()
    local built = state._buildResult
    local kinds = state._buildKinds
    local buildError = state.buildError
    state._buildResult = nil
    state._buildKinds = nil
    state.buildError = nil
    state._buildSnapshotStartedAt = nil
    local diagnostics = ns.Diagnostics
    local buildStats = state.buildStats
    state.buildStats = nil
    if not kinds then
        state._buildNewly = nil
        state._buildSnapshotMs = nil
        state._buildDidSnapshot = nil
        -- A build failed before producing any data; keep previous catalog.
        state.status = state.summary and "ready" or "ready"
        state.progress = 1
        state.progressText = ""
        if buildError then
            state.lastBuildError = buildError
            if ns.LogError then
                ns:LogError("collection:build", buildError)
            end
        end
        Notify("built", { kinds = {} })
        return
    end
    built = built or {}
    if fullBuild then
        state.builtKinds = {}
        state.byKind = EmptyByKind()
    end
    for _, kind in ipairs(kinds) do
        state.byKind[kind] = built[kind] or {}
        state.builtKinds[kind] = true
    end
    RebuildIndex()
    local newly = state._buildNewly or {}
    local snapshotMs = state._buildSnapshotMs or 0
    local didSnapshot = state._buildDidSnapshot == true
    state._buildNewly = nil
    state._buildSnapshotMs = nil
    state._buildDidSnapshot = nil
    state.snapshotRecorded = didSnapshot and true or false
    state.status = "ready"
    state.progress = 1
    state.progressText = ""
    state.dirty = false
    ComputeSummary()
    if diagnostics and buildStats and buildStats.startedAt then
        diagnostics:AfterCollectionBuild({
            totalMs = diagnostics:Now() - buildStats.startedAt,
            frames = buildStats.frames,
            maxSliceMs = buildStats.maxSliceMs,
            snapshotMs = snapshotMs,
            entries = (function()
                local counts = {}
                for _, kind in ipairs(KINDS) do
                    counts[kind] = #(state.byKind[kind] or {})
                end
                return counts
            end)(),
        })
    end
    if buildError then
        state.lastBuildError = buildError
    end
    Notify("built", { kinds = kinds })
    local handler = state.newCollectedHandler
    if handler and #newly > 0 then
        local ok, err = pcall(handler, newly)
        if not ok and ns.LogError then
            ns:LogError("collection:newcollected", tostring(err))
        end
    end
    local queuedKinds = state.queuedRefreshKinds
    local queuedAll = state.queuedRefreshAll
    state.queuedRefreshKinds = {}
    state.queuedRefreshAll = false
    if queuedAll then
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                Collection:Rebuild()
            end)
        end
    elseif next(queuedKinds) ~= nil then
        local list = {}
        for kind in pairs(queuedKinds) do
            list[#list + 1] = kind
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                for _, kind in ipairs(list) do
                    Collection:Rebuild(kind)
                end
            end)
        end
    end
end

function Collection:Rebuild(kind)
    if kind ~= nil and not KIND_RANK[kind] then
        kind = nil
    end
    local fullBuild = kind == nil
    if kind == "transmog" and not state.options.includeTransmog then
        return false
    end
    local kindList = {}
    if fullBuild then
        for _, candidate in ipairs(KINDS) do
            if candidate ~= "transmog" or state.options.includeTransmog then
                kindList[#kindList + 1] = candidate
            end
        end
    else
        kindList[1] = kind
    end
    state.buildGeneration = state.buildGeneration + 1
    local generation = state.buildGeneration
    state.status = "building"
    state.progress = 0
    state.progressText = T("Reading collection data...", "正在读取收藏数据…")
    state.buildError = nil
    state._buildResult = nil
    state._buildKinds = nil
    state.dirty = false
    local diagnostics = ns.Diagnostics
    state.buildStats = {
        startedAt = diagnostics and diagnostics:Now() or 0,
        frames = 0,
        maxSliceMs = 0,
    }
    local appearanceState = { entryCount = 0, categoryProgress = 0 }
    state._currentKind = nil
    state._buildNewly = nil
    state._buildSnapshotMs = nil
    state._buildDidSnapshot = false
    local co = coroutine.create(function()
        local built = {}
        for _, currentKind in ipairs(kindList) do
            state._currentKind = currentKind
            appearanceState.entryCount = 0
            appearanceState.categoryProgress = 0
            local list = BuildEntriesForKind(currentKind, appearanceState)
            built[currentKind] = list or {}
            if currentKind == "transmog" then
                state.progressText = string.format(T("Reading transmog appearances (%d)...", "正在整理幻化外观（%d 项）…"),
                    #built[currentKind])
            elseif currentKind == "mount" then
                state.progressText = string.format(T("Reading mounts (%d)...", "正在整理坐骑（%d 项）…"),
                    #built[currentKind])
            elseif currentKind == "pet" then
                state.progressText = string.format(T("Reading pets (%d)...", "正在整理宠物（%d 项）…"),
                    #built[currentKind])
            elseif currentKind == "toy" then
                state.progressText = string.format(T("Reading toys (%d)...", "正在整理玩具（%d 项）…"),
                    #built[currentKind])
            end
            state.progress = (#kindList > 0) and 0 or 0
            coroutine.yield()
        end
        state._buildResult = built
        state._buildKinds = kindList
        if state.options.history and #kindList > 0 then
            state._currentKind = "snapshot"
            state.progressText = T("Updating collection snapshot...", "正在更新收藏快照…")
            local snapshotStart = diagnostics and diagnostics:Now() or nil
            state._buildNewly = ProcessSnapshot(kindList, built, true)
            state._buildSnapshotMs = 0
            state._buildDidSnapshot = true
            if snapshotStart then
                -- Kept only for diagnostics tools; slice budget is measured in Step.
                state._buildSnapshotStartedAt = snapshotStart
            end
        end
    end)
    local function Step()
        if generation ~= state.buildGeneration or state.status ~= "building" then
            return
        end
        local stepStarted = diagnostics and diagnostics:Now() or nil
        local profile = type(debugprofilestop) == "function" and debugprofilestop() or nil
        local resumes = 0
        while coroutine.status(co) ~= "dead" do
            sliceStartedAt = profile
            local ok, err = coroutine.resume(co)
            if not ok then
                state.buildError = tostring(err)
                break
            end
            resumes = resumes + 1
            if coroutine.status(co) == "dead" then
                break
            end
            if profile then
                local nowProfile = debugprofilestop()
                if nowProfile - profile >= 3 then
                    break
                end
            elseif resumes >= 64 then
                break
            end
        end
        sliceStartedAt = nil
        if diagnostics and stepStarted then
            local stepElapsed = diagnostics:Now() - stepStarted
            local stats = state.buildStats
            if stats then
                stats.frames = (stats.frames or 0) + 1
                if stepElapsed > (stats.maxSliceMs or 0) then
                    stats.maxSliceMs = stepElapsed
                end
            end
            diagnostics:AfterCollectionSlice(state._currentKind or "build", stepElapsed,
                appearanceState.entryCount or 0)
        end
        if coroutine.status(co) == "dead" or state.buildError then
            FinishBuild(generation, fullBuild)
        else
            if state._currentKind == "transmog" then
                state.progressText = string.format(T("Reading transmog appearances (%d)...", "正在整理幻化外观（%d 项）…"),
                    appearanceState.entryCount or 0)
            end
            -- Progress is approximate; the current phase label is authoritative.
            state.progress = math.min(0.95, (state.progress or 0) + 0.01)
            Notify("progress", state.progress)
            if C_Timer and C_Timer.After then
                C_Timer.After(0, Step)
            else
                Step()
            end
        end
    end
    Step()
    return true
end

function Collection:EnsureBuilt()
    if state.status == "ready" and not state.dirty then
        return true
    end
    if state.status == "building" then
        if state.dirty then
            -- Option change requested a rebuild while a previous build runs.
            state.dirty = false
            return self:Rebuild()
        end
        return false
    end
    if state.status == "idle" or state.dirty then
        return self:Rebuild()
    end
    return false
end

function Collection:Configure(options)
    if type(options) ~= "table" then
        return
    end
    local oldInclude = state.options.includeTransmog
    local oldHistory = state.options.history
    if options.includeTransmog ~= nil then
        state.options.includeTransmog = options.includeTransmog and true or false
    end
    if options.history ~= nil then
        state.options.history = options.history and true or false
    end
    if options.notify ~= nil then
        state.options.notify = options.notify and true or false
    end
    if oldInclude ~= state.options.includeTransmog then
        state.dirty = true
    end
    if state.options.history and not oldHistory and state.status == "ready" and not state.snapshotRecorded then
        local kinds = KindOrderList()
        local diagnostics = ns.Diagnostics
        local snapshotStart = diagnostics and diagnostics:Now() or nil
        local newly = ProcessSnapshot(kinds, nil, false)
        if diagnostics and snapshotStart then
            diagnostics:AfterSnapshot(diagnostics:Now() - snapshotStart, kinds)
        end
        state.snapshotRecorded = true
        ComputeSummary()
        Notify("built", { kinds = kinds })
        local handler = state.newCollectedHandler
        if handler and #newly > 0 then
            pcall(handler, newly)
        end
    end
end

function Collection:GetOptions()
    return {
        includeTransmog = state.options.includeTransmog,
        history = state.options.history,
        notify = state.options.notify,
    }
end

function Collection:ScheduleRefresh(kind, delay)
    if not state.options.history then
        return
    end
    if state.status == "idle" then
        -- No catalog yet this session; login/pet-journal events must not start
        -- a background full scan. EnsureBuilt (UI open or delayed timer) will
        -- create the baseline once.
        return
    end
    if state.status == "building" then
        if kind and KIND_RANK[kind] then
            state.queuedRefreshKinds[kind] = true
        else
            state.queuedRefreshAll = true
        end
        return
    end
    state.refreshToken = (state.refreshToken or 0) + 1
    local token = state.refreshToken
    local function run()
        if state.refreshToken ~= token or not state.options.history then
            return
        end
        if state.status == "building" then
            if kind and KIND_RANK[kind] then
                state.queuedRefreshKinds[kind] = true
            else
                state.queuedRefreshAll = true
            end
            return
        end
        if kind and KIND_RANK[kind] then
            Collection:Rebuild(kind)
        else
            Collection:Rebuild()
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(delay or 0.7, run)
    else
        run()
    end
end

function Collection:ResetForTest()
    ClearItemCaches()
    state.status = "idle"
    state.progress = 0
    state.progressText = ""
    state.entries = {}
    state.byKind = EmptyByKind()
    state.byKey = {}
    state.builtKinds = {}
    state.summary = nil
    state.dirty = false
    state.snapshotRecorded = false
    state.buildStats = nil
    state.buildGeneration = state.buildGeneration + 1
    state.queuedRefreshKinds = {}
    state.queuedRefreshAll = false
    housingCache.searcher = nil
    housingCache.results = nil
    housingCache.pending = false
    housingCache.lastRequest = 0
    housingCache.inBuild = false
    sliceStartedAt = nil
end

-- Register service -------------------------------------------------------------

local API = {
    Configure = function(options) return Collection:Configure(options) end,
    EnsureBuilt = function() return Collection:EnsureBuilt() end,
    Rebuild = function(kind) return Collection:Rebuild(kind) end,
    RefreshKind = function(kind) return Collection:Rebuild(kind) end,
    ScheduleRefresh = function(kind, delay) return Collection:ScheduleRefresh(kind, delay) end,
    GetState = function() return Collection:GetState() end,
    GetSummary = function() return Collection:GetSummary() end,
    GetEntries = function(kind) return Collection:GetEntries(kind) end,
    GetEntry = function(key) return Collection:GetEntry(key) end,
    Query = function(filters) return Collection:Query(filters) end,
    RandomUncollected = function(opts) return Collection:RandomUncollected(opts) end,
    GetRecent = function() return Collection:GetRecent() end,
    ClearRecent = function() return Collection:ClearRecent() end,
    GetTargets = function() return Collection:GetTargets() end,
    GetWishlist = function() return Collection:GetTargets() end,
    SetTarget = function(key, enabled) return Collection:SetTarget(key, enabled) end,
    SetWishlist = function(key, enabled) return Collection:SetWishlist(key, enabled) end,
    ToggleWishlist = function(key) return Collection:ToggleWishlist(key) end,
    IsTarget = function(key) return Collection:IsTarget(key) end,
    IsWishlisted = function(key) return Collection:IsWishlisted(key) end,
    GetKinds = function()
        local kinds = {}
        for index, kind in ipairs(KINDS) do
            kinds[index] = kind
        end
        return kinds
    end,
    GetAvailableExpansions = function() return Collection:GetAvailableExpansions() end,
    GetAvailableSources = function() return Collection:GetAvailableSources() end,
    GetKindLabel = function(kind) return Collection:GetKindLabel(kind) end,
    GetSourceLabel = function(key) return Collection:GetSourceLabel(key) end,
    GetExpansionLabel = function(key) return Collection:GetExpansionLabel(key) end,
    Subscribe = function(listener) return Collection:Subscribe(listener) end,
    Unsubscribe = function(listener) return Collection:Unsubscribe(listener) end,
    SetNewCollectedHandler = function(handler) return Collection:SetNewCollectedHandler(handler) end,
    IsKindEnabled = function(kind) return Collection:IsKindEnabled(kind) end,
}

if ns.Services then
    ns.Services:Register("collection", 1, API)
end
if ns.API and type(ns.API.RegisterService) == "function" then
    pcall(ns.API.RegisterService, ns.API, "collection", 1, API)
end
