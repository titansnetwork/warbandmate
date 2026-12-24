local addonName, ns = ...

local L = ns.L
local Data = ns.Data or { nodes = {}, nodeCount = 0 }

local Catalog = {
    state = {
        categories = {
            instances = false,
            services = false,
            professions = false,
            classHalls = false,
            transport = false,
            other = false,
        },
        showConditional = false,
        classFilter = "current",
    },
    revision = 0,
    hydratedByMap = {},
    nodesByKey = {},
    mapTypeCache = {},
    searchIndex = nil,
}
ns.Catalog = Catalog

local CATEGORY_ORDER = { "instances", "services", "professions", "classHalls", "transport", "other" }
local CATEGORY_LABELS = {
    instances = L.WM_MN_CAT_INSTANCES,
    services = L.WM_MN_CAT_SERVICES,
    professions = L.WM_MN_CAT_PROFESSIONS,
    classHalls = L.WM_MN_CAT_CLASSHALLS,
    transport = L.WM_MN_CAT_TRANSPORT,
    other = L.WM_MN_CAT_OTHER,
}
Catalog.CATEGORY_ORDER = CATEGORY_ORDER
Catalog.CATEGORY_LABELS = CATEGORY_LABELS

local SUBTYPE_LABELS = {
    dungeon = L.WM_MN_SUBTYPE_DUNGEON,
    raid = L.WM_MN_SUBTYPE_RAID,
    lfr = L.WM_MN_SUBTYPE_LFR,
    delve = L.WM_MN_SUBTYPE_DELVE,
    exit = L.WM_MN_SUBTYPE_EXIT,
    passage = L.WM_MN_SUBTYPE_PASSAGE,
    multi = L.WM_MN_SUBTYPE_MULTI,
    portal = L.WM_MN_SUBTYPE_PORTAL,
    ship = L.WM_MN_SUBTYPE_SHIP,
    zeppelin = L.WM_MN_SUBTYPE_ZEPPELIN,
    carriage = L.WM_MN_SUBTYPE_CARRIAGE,
    mole = L.WM_MN_SUBTYPE_MOLE,
    drill = L.WM_MN_SUBTYPE_DRILL,
    waygate = L.WM_MN_SUBTYPE_WAYGATE,
    mirror = L.WM_MN_SUBTYPE_MIRROR,
    darkmoon = L.WM_MN_SUBTYPE_DARKMOON,
    teleport = L.WM_MN_SUBTYPE_TELEPORT,
    travel = L.WM_MN_SUBTYPE_TRAVEL,
    path = L.WM_MN_SUBTYPE_PATH,
    trainer = L.WM_MN_SUBTYPE_TRAINER,
    mixed = L.WM_MN_SUBTYPE_MIXED,
    mailbox = L.WM_MN_SUBTYPE_MAILBOX,
    innkeeper = L.WM_MN_SUBTYPE_INNKEEPER,
    bank = L.WM_MN_SUBTYPE_BANK,
    auctioneer = L.WM_MN_SUBTYPE_AUCTIONEER,
    stablemaster = L.WM_MN_SUBTYPE_STABLEMASTER,
    vendor = L.WM_MN_SUBTYPE_VENDOR,
    quartermaster = L.WM_MN_SUBTYPE_QUARTERMASTER,
    transmogrifier = L.WM_MN_SUBTYPE_TRANSMOG,
    barber = L.WM_MN_SUBTYPE_BARBER,
    itemUpgrade = L.WM_MN_SUBTYPE_ITEM_UPGRADE,
    tradingPost = L.WM_MN_SUBTYPE_TRADING_POST,
    decorExpert = L.WM_MN_SUBTYPE_DECOR,
    catalyst = L.WM_MN_SUBTYPE_CATALYST,
    blackMarket = L.WM_MN_SUBTYPE_BLACK_MARKET,
    mountMerchant = L.WM_MN_SUBTYPE_MOUNT_MERCHANT,
    repair = L.WM_MN_SUBTYPE_REPAIR,
    zidormi = L.WM_MN_SUBTYPE_ZIDORMI,
    petBattle = L.WM_MN_SUBTYPE_PET_BATTLE,
    oldInstance = L.WM_MN_SUBTYPE_OLD_INSTANCE,
    hall = L.WM_MN_SUBTYPE_CLASS_HALL,
    service = L.WM_MN_SUBTYPE_CLASS_HALL_SERVICE,
    scoutingMap = L.WM_MN_SUBTYPE_CLASS_HALL_SCOUTING,
    recruit = L.WM_MN_SUBTYPE_CLASS_HALL_RECRUIT,
    forge = L.WM_MN_SUBTYPE_CLASS_HALL_FORGE,
    archivar = L.WM_MN_SUBTYPE_CLASS_HALL_ARCHIVE,
    upgrade = L.WM_MN_SUBTYPE_CLASS_HALL_UPGRADE,
    misc = L.WM_MN_SUBTYPE_OTHER,
}

local CLASS_HALL_SUBTYPE_KEYS = {
    portal = "portal",
    travel = "travel",
    vendor = "vendor",
    mailbox = "mailbox",
    stablemaster = "stablemaster",
    scoutingMap = "scoutingMap",
    upgrade = "upgrade",
    service = "service",
    recruit = "recruit",
    forge = "forge",
    archivar = "archivar",
}

local PROFESSION_LABELS = {
    blacksmithing = L.WM_MN_PROF_BLACKSMITHING,
    engineering = L.WM_MN_PROF_ENGINEERING,
    alchemy = L.WM_MN_PROF_ALCHEMY,
    enchanting = L.WM_MN_PROF_ENCHANTING,
    herbalism = L.WM_MN_PROF_HERBALISM,
    mining = L.WM_MN_PROF_MINING,
    leatherworking = L.WM_MN_PROF_LEATHERWORKING,
    tailoring = L.WM_MN_PROF_TAILORING,
    jewelcrafting = L.WM_MN_PROF_JEWELCRAFTING,
    inscription = L.WM_MN_PROF_INSCRIPTION,
    skinning = L.WM_MN_PROF_SKINNING,
    fishing = L.WM_MN_PROF_FISHING,
    cooking = L.WM_MN_PROF_COOKING,
    archaeology = L.WM_MN_PROF_ARCHAEOLOGY,
}

local CLASS_LABELS = {
    warrior = L.WM_MN_CLASS_WARRIOR,
    paladin = L.WM_MN_CLASS_PALADIN,
    hunter = L.WM_MN_CLASS_HUNTER,
    rogue = L.WM_MN_CLASS_ROGUE,
    priest = L.WM_MN_CLASS_PRIEST,
    deathknight = L.WM_MN_CLASS_DEATHKNIGHT,
    shaman = L.WM_MN_CLASS_SHAMAN,
    mage = L.WM_MN_CLASS_MAGE,
    warlock = L.WM_MN_CLASS_WARLOCK,
    monk = L.WM_MN_CLASS_MONK,
    druid = L.WM_MN_CLASS_DRUID,
    demonhunter = L.WM_MN_CLASS_DEMONHUNTER,
    evoker = L.WM_MN_CLASS_EVOKER,
}

local PROFESSION_ICONS = {
    blacksmithing = "Interface\\Icons\\Trade_BlackSmithing",
    engineering = "Interface\\Icons\\Trade_Engineering",
    alchemy = "Interface\\Icons\\Trade_Alchemy",
    enchanting = "Interface\\Icons\\Trade_Engraving",
    herbalism = "Interface\\Icons\\Trade_Herbalism",
    mining = "Interface\\Icons\\Trade_Mining",
    leatherworking = "Interface\\Icons\\Trade_LeatherWorking",
    tailoring = "Interface\\Icons\\Trade_Tailoring",
    jewelcrafting = "Interface\\Icons\\INV_Misc_Gem_01",
    inscription = "Interface\\Icons\\INV_Inscription_Tradeskill01",
    skinning = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
    fishing = "Interface\\Icons\\Trade_Fishing",
    cooking = "Interface\\Icons\\INV_Misc_Food_15",
    archaeology = "Interface\\Icons\\Trade_Archaeology",
}

local SERVICE_ICONS = {
    mailbox = "Interface\\Icons\\INV_Letter_15",
    innkeeper = "Interface\\Icons\\INV_Misc_Food_15",
    bank = "Interface\\Icons\\INV_Misc_Bag_10",
    auctioneer = "Interface\\Icons\\INV_Misc_Coin_01",
    stablemaster = "Interface\\Icons\\Ability_Mount_RidingHorse",
    vendor = "Interface\\Icons\\INV_Misc_Coin_02",
    quartermaster = "Interface\\Icons\\INV_Misc_Coin_01",
    transmogrifier = "Interface\\Icons\\INV_Shirt_White_01",
    barber = "Interface\\Icons\\INV_Misc_Comb_01",
    itemUpgrade = "Interface\\Icons\\INV_Misc_Anvil_01",
    tradingPost = "Interface\\Icons\\INV_Misc_Coin_02",
    decorExpert = "Interface\\Icons\\INV_Misc_Note_01",
    catalyst = "Interface\\Icons\\INV_Misc_Gem_01",
    blackMarket = "Interface\\Icons\\INV_Misc_Coin_02",
    mountMerchant = "Interface\\Icons\\Ability_Mount_RidingHorse",
    repair = "Interface\\Icons\\INV_Misc_Wrench_01",
    multi = "Interface\\Icons\\INV_Misc_Bag_10",
}

local TRANSPORT_ICONS = {
    portal = "Interface\\Icons\\Spell_Arcane_TeleportStormwind",
    teleport = "Interface\\Icons\\Spell_Arcane_TeleportStormwind",
    waygate = "Interface\\Icons\\Spell_Arcane_TeleportStormwind",
    mirror = "Interface\\Icons\\Spell_Arcane_TeleportStormwind",
    darkmoon = "Interface\\Icons\\Spell_Arcane_TeleportStormwind",
    ship = "Interface\\Icons\\INV_Misc_Map_01",
    zeppelin = "Interface\\Icons\\INV_Misc_Map_01",
    carriage = "Interface\\Icons\\INV_Misc_Map_01",
    mole = "Interface\\Icons\\INV_Misc_Map_01",
    drill = "Interface\\Icons\\INV_Misc_Map_01",
    travel = "Interface\\Icons\\INV_Misc_Map_01",
    path = "Interface\\Icons\\INV_Misc_Map_01",
}

local DEFAULT_ICON = "Interface\\Icons\\INV_Misc_Note_01"
local DUNGEON_ICON = "Interface\\MINIMAP\\Dungeon"
local RAID_ICON = "Interface\\MINIMAP\\Raid"
local DELVE_ICON = "Interface\\Icons\\INV_Misc_Map_01"
local CLASS_HALL_ICON = "Interface\\Icons\\INV_Misc_Book_09"

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, a, b, c = pcall(fn, ...)
    if ok then
        return a, b, c
    end
    return nil
end

local function GetMapName(mapID)
    mapID = tonumber(mapID)
    if not mapID or mapID <= 0 then
        return L.WM_MN_MAP_UNKNOWN
    end
    mapID = math.floor(mapID)
    if C_Map and type(C_Map.GetMapInfo) == "function" then
        local ok, info = pcall(C_Map.GetMapInfo, mapID)
        if ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
            return info.name
        end
    end
    return string.format(L.WM_MN_MAP_FALLBACK, mapID)
end

function Catalog:GetMapName(mapID)
    return GetMapName(mapID)
end

function Catalog:GetMapType(mapID)
    mapID = tonumber(mapID)
    if not mapID or mapID <= 0 then
        return nil
    end
    if self.mapTypeCache[mapID] ~= nil then
        return self.mapTypeCache[mapID] or nil
    end
    local mapType = nil
    if C_Map and type(C_Map.GetMapInfo) == "function" then
        local ok, info = pcall(C_Map.GetMapInfo, mapID)
        if ok and type(info) == "table" and type(info.mapType) == "number" then
            mapType = info.mapType
        end
    end
    self.mapTypeCache[mapID] = mapType or false
    return mapType
end

local function GetPlayerFaction()
    if type(UnitFactionGroup) == "function" then
        local ok, group = pcall(UnitFactionGroup, "player")
        if ok then
            if group == "Alliance" then
                return "A"
            elseif group == "Horde" then
                return "H"
            end
        end
    end
    return nil
end

function Catalog:GetPlayerFaction()
    return GetPlayerFaction()
end

function Catalog:MatchesFaction(node)
    if not node or not node.faction then
        return true
    end
    local faction = GetPlayerFaction()
    if not faction then
        return true
    end
    return node.faction == faction
end

function Catalog:GetCurrentClassKey()
    if type(UnitClass) == "function" then
        local ok, _, englishClass = pcall(UnitClass, "player")
        if ok and type(englishClass) == "string" and englishClass ~= "" then
            return string.lower(englishClass)
        end
    end
    return nil
end

function Catalog:MatchesClassFilter(node)
    if not node or node.category ~= "classHalls" then
        return true
    end
    if self.state.classFilter == "all" then
        return true
    end
    if not node.classKey then
        return true
    end
    local current = self:GetCurrentClassKey()
    if not current then
        return true
    end
    return node.classKey == current
end

function Catalog:GetRevision()
    return self.revision
end

function Catalog:BumpRevision()
    self.revision = (self.revision or 0) + 1
    return self.revision
end

function Catalog:SetCategoryEnabled(category, enabled)
    if CATEGORY_LABELS[category] == nil then
        return false
    end
    local value = enabled == true
    if self.state.categories[category] == value then
        return false
    end
    self.state.categories[category] = value
    self:BumpRevision()
    return true
end

function Catalog:IsCategoryEnabled(category)
    return self.state.categories[category] == true
end

function Catalog:SetShowConditional(enabled)
    local value = enabled == true
    if self.state.showConditional == value then
        return false
    end
    self.state.showConditional = value
    self:BumpRevision()
    return true
end

function Catalog:SetClassFilter(filter)
    if filter ~= "current" and filter ~= "all" then
        filter = "current"
    end
    if self.state.classFilter == filter then
        return false
    end
    self.state.classFilter = filter
    self:BumpRevision()
    return true
end

function Catalog:GetCategories()
    local list = {}
    for _, id in ipairs(CATEGORY_ORDER) do
        list[#list + 1] = { id = id, label = CATEGORY_LABELS[id] }
    end
    return list
end

function Catalog:GetCategoryLabel(category)
    return CATEGORY_LABELS[category] or L.WM_MN_SUBTYPE_OTHER
end

function Catalog:GetProfessionLabel(professionKey)
    return PROFESSION_LABELS[professionKey] or tostring(professionKey or "")
end

function Catalog:GetClassLabel(classKey)
    if not classKey then
        return nil
    end
    return CLASS_LABELS[classKey] or tostring(classKey)
end

local CLASS_TOKENS = {
    warrior = "WARRIOR",
    paladin = "PALADIN",
    hunter = "HUNTER",
    rogue = "ROGUE",
    priest = "PRIEST",
    deathknight = "DEATHKNIGHT",
    shaman = "SHAMAN",
    mage = "MAGE",
    warlock = "WARLOCK",
    monk = "MONK",
    druid = "DRUID",
    demonhunter = "DEMONHUNTER",
    evoker = "EVOKER",
}

function Catalog:GetClassColor(classKey)
    if not classKey then
        return nil
    end
    local token = CLASS_TOKENS[classKey] or string.upper(tostring(classKey))
    if C_ClassColor and type(C_ClassColor.GetClassColor) == "function" then
        local ok, color = pcall(C_ClassColor.GetClassColor, token)
        if ok and type(color) == "table" then
            local r = tonumber(color.r or color[1])
            local g = tonumber(color.g or color[2])
            local b = tonumber(color.b or color[3])
            if r and g and b then
                return { r, g, b, 1 }
            end
        end
    end
    local colors = rawget(_G, "RAID_CLASS_COLORS")
    local color = type(colors) == "table" and colors[token] or nil
    if type(color) == "table" then
        local r = tonumber(color.r or color[1])
        local g = tonumber(color.g or color[2])
        local b = tonumber(color.b or color[3])
        if r and g and b then
            return { r, g, b, 1 }
        end
    end
    return nil
end

function Catalog:GetSubtypeLabel(node)
    if not node then
        return ""
    end
    if node.category == "classHalls" then
        local classLabel = self:GetClassLabel(node.classKey)
        local subtypeKey = CLASS_HALL_SUBTYPE_KEYS[node.subtype]
        local suffix = subtypeKey and SUBTYPE_LABELS[subtypeKey] or SUBTYPE_LABELS.hall
        if node.subtype == "hall" then
            if classLabel then
                if ns.isZh then
                    return classLabel .. suffix
                end
                return classLabel .. " " .. suffix
            end
            return suffix
        end
        return suffix
    end
    if node.category == "professions" then
        if node.subtype == "mixed" then
            return L.WM_MN_SUBTYPE_MIXED
        end
        if node.professionKey then
            return self:GetProfessionLabel(node.professionKey)
        end
        return SUBTYPE_LABELS[node.subtype] or L.WM_MN_SUBTYPE_TRAINER
    end
    return SUBTYPE_LABELS[node.subtype] or L.WM_MN_SUBTYPE_OTHER
end

function Catalog:GetDungeonService()
    if WarbandMateAPI and type(WarbandMateAPI.GetService) == "function" then
        return WarbandMateAPI:GetService("dungeon")
    end
    return nil
end

function Catalog:ResolveInstances(node)
    local resolved = {}
    local ids = node and node.instanceIDs
    if type(ids) ~= "table" or #ids == 0 then
        return resolved
    end
    local service = self:GetDungeonService()
    if not service or type(service.GetInstance) ~= "function" then
        return resolved
    end
    self.instanceCache = self.instanceCache or {}
    for _, id in ipairs(ids) do
        local cached = self.instanceCache[id]
        if cached == nil then
            local ok, instance = pcall(service.GetInstance, service, id)
            cached = (ok and type(instance) == "table") and instance or false
            self.instanceCache[id] = cached
        end
        if cached then
            resolved[#resolved + 1] = cached
        end
    end
    return resolved
end

function Catalog:ResolveInstance(node)
    local resolved = self:ResolveInstances(node)
    return resolved[1], resolved
end

function Catalog:ResolveNodeName(node, preResolved)
    if not node then
        return ""
    end
    if node.category == "instances" then
        if node.subtype == "multi" then
            local _, resolvedList = self:ResolveInstance(node)
            local names = {}
            for index = 1, math.min(#(resolvedList or {}), 3) do
                local resolved = resolvedList[index]
                if type(resolved.name) == "string" and resolved.name ~= "" then
                    names[#names + 1] = resolved.name
                end
            end
            if #names > 0 then
                return table.concat(names, ", ")
            end
            return self:GetSubtypeLabel(node)
        end
        if node.subtype == "delve" then
            local mapName = node.linkMapID and GetMapName(node.linkMapID) or nil
            if mapName then
                return string.format("%s · %s", mapName, L.WM_MN_SUBTYPE_DELVE)
            end
            return L.WM_MN_SUBTYPE_DELVE
        end
        local instance = preResolved
        if not instance then
            instance = self:ResolveInstance(node)
        end
        if instance and type(instance.name) == "string" and instance.name ~= "" then
            return instance.name
        end
        return self:GetSubtypeLabel(node)
    end
    if node.category == "professions" then
        if node.subtype == "mixed" then
            return L.WM_MN_SUBTYPE_MIXED
        end
        if node.professionKey then
            local label = self:GetProfessionLabel(node.professionKey)
            if ns.isZh then
                return label .. L.WM_MN_SUBTYPE_TRAINER
            end
            return label .. " " .. L.WM_MN_SUBTYPE_TRAINER
        end
        return self:GetSubtypeLabel(node)
    end
    return self:GetSubtypeLabel(node)
end

function Catalog:GetNodeName(node)
    if not node then
        return ""
    end
    if node.name then
        return node.name
    end
    node.name = self:ResolveNodeName(node)
    return node.name
end

function Catalog:GetNodeIcon(node)
    if not node then
        return DEFAULT_ICON
    end
    local category = node.category
    local subtype = node.subtype
    if category == "instances" then
        if subtype == "dungeon" then
            return DUNGEON_ICON
        elseif subtype == "raid" or subtype == "lfr" then
            return RAID_ICON
        elseif subtype == "delve" then
            return DELVE_ICON
        end
        return DELVE_ICON
    elseif category == "professions" then
        if node.professionKey and PROFESSION_ICONS[node.professionKey] then
            return PROFESSION_ICONS[node.professionKey]
        end
        return DEFAULT_ICON
    elseif category == "services" then
        return SERVICE_ICONS[subtype] or DEFAULT_ICON
    elseif category == "classHalls" then
        return CLASS_HALL_ICON
    elseif category == "transport" then
        return TRANSPORT_ICONS[subtype] or TRANSPORT_ICONS.travel
    end
    return DEFAULT_ICON
end

local function HydrateNode(mapID, rawIndex, record)
    local node = {
        key = tostring(mapID) .. ":" .. tostring(rawIndex),
        mapID = mapID,
        rawIndex = rawIndex,
        x = record[1],
        y = record[2],
        type = record[3],
        category = record[4],
        subtype = record[5],
        timeState = record[6] or "stable",
        showInZone = record.z == 1,
        showOnContinent = record.c == 1,
        showOnMinimap = record.mm == 1,
        minimapOnly = record.mmOnly == 1,
        faction = record.f,
        linkMapID = record.mn,
        linkMaps = record.mns,
        instanceIDs = record.ids,
        professionKey = record.prof,
        classKey = record.cls,
        timeNote = record.tn,
    }
    return node
end

function Catalog:GetNodesForMap(mapID)
    mapID = tonumber(mapID)
    if not mapID or mapID <= 0 then
        return {}
    end
    mapID = math.floor(mapID)
    local cached = self.hydratedByMap[mapID]
    if cached then
        return cached
    end
    local list = {}
    local rawMap = Data.nodes and Data.nodes[mapID]
    if type(rawMap) == "table" then
        local dedupe = {}
        for rawIndex, record in ipairs(rawMap) do
            local node = HydrateNode(mapID, rawIndex, record)
            local dedupeKey = string.format("%.4f:%.4f:%s:%s:%s:%s:%s",
                node.x or 0, node.y or 0, tostring(node.category), tostring(node.subtype),
                tostring(node.professionKey), tostring(node.classKey), tostring(node.faction))
            local existing = dedupe[dedupeKey]
            if existing then
                existing.showInZone = existing.showInZone or node.showInZone
                existing.showOnContinent = existing.showOnContinent or node.showOnContinent
                existing.showOnMinimap = existing.showOnMinimap or node.showOnMinimap
                existing.minimapOnly = existing.minimapOnly and node.minimapOnly
                if not existing.linkMapID and node.linkMapID then
                    existing.linkMapID = node.linkMapID
                end
                if not existing.instanceIDs and node.instanceIDs then
                    existing.instanceIDs = node.instanceIDs
                end
                if not existing.showInZone and not existing.showOnContinent and not existing.showOnMinimap then
                    existing.minimapOnly = true
                end
            else
                dedupe[dedupeKey] = node
                list[#list + 1] = node
                self.nodesByKey[node.key] = node
            end
        end
    end
    self.hydratedByMap[mapID] = list
    return list
end

function Catalog:GetNodeByKey(key)
    if type(key) ~= "string" or key == "" then
        return nil
    end
    local node = self.nodesByKey[key]
    if node then
        return node
    end
    local mapID = tonumber(key:match("^(%d+):"))
    if mapID then
        self:GetNodesForMap(mapID)
        return self.nodesByKey[key]
    end
    return nil
end

function Catalog:IsLayerVisible(node, layer)
    if not node then
        return false
    end
    if layer == "minimap" then
        return node.showOnMinimap == true
    end
    if layer == "search" then
        return true
    end
    if node.minimapOnly then
        return false
    end
    local mapType = self:GetMapType(node.mapID)
    if mapType == 2 then
        return node.showOnContinent == true
    end
    if mapType == 0 or mapType == 1 then
        return node.showInZone == true or node.showOnContinent == true
    end
    if mapType == 3 or mapType == 4 or mapType == 5 or mapType == 6 then
        return node.showInZone == true
    end
    return node.showInZone == true or node.showOnContinent == true
end

function Catalog:IsNodeVisible(node, layer, options)
    if not node then
        return false
    end
    options = options or {}
    if not options.ignoreCategories and not self.state.categories[node.category] then
        return false
    end
    if not self:MatchesFaction(node) then
        return false
    end
    if not options.ignoreClassFilter and not self:MatchesClassFilter(node) then
        return false
    end
    local includeConditional = options.includeConditional
    if includeConditional == nil then
        includeConditional = self.state.showConditional
    end
    if node.timeState == "legacy" then
        if not options.includeLegacy or not includeConditional then
            return false
        end
    elseif node.timeState == "conditional" and not includeConditional then
        return false
    end
    if not self:IsLayerVisible(node, layer) then
        return false
    end
    return true
end

function Catalog:GetVisibleNodes(mapID, layer, options)
    local result = {}
    for _, node in ipairs(self:GetNodesForMap(mapID)) do
        if self:IsNodeVisible(node, layer, options) then
            result[#result + 1] = node
        end
    end
    return result
end

function Catalog:BuildSearchEntry(node)
    if not node then
        return nil
    end
    local preResolved = nil
    if node.category == "instances" and node.subtype ~= "multi" and node.subtype ~= "delve" then
        preResolved = self:ResolveInstance(node)
    end
    local name = self:ResolveNodeName(node, preResolved)
    node.name = name
    local categoryLabel = self:GetCategoryLabel(node.category)
    local subtypeLabel = self:GetSubtypeLabel(node)
    local mapName = GetMapName(node.mapID)
    local professionLabel = node.professionKey and self:GetProfessionLabel(node.professionKey) or ""
    local classLabel = self:GetClassLabel(node.classKey) or ""
    local coordText = string.format("%.2f,%.2f", (node.x or 0) * 100, (node.y or 0) * 100)
    local linkName = ""
    if node.category == "transport" then
        if node.linkMapID then
            linkName = GetMapName(node.linkMapID)
        elseif type(node.linkMaps) == "table" and node.linkMaps[1] then
            linkName = GetMapName(node.linkMaps[1])
        end
    end
    local haystack = string.lower(table.concat({
        name, categoryLabel, subtypeLabel, mapName,
        tostring(node.type or ""), professionLabel, classLabel,
        coordText, linkName,
    }, " "))
    return {
        node = node,
        name = name,
        categoryLabel = categoryLabel,
        subtypeLabel = subtypeLabel,
        mapName = mapName,
        coordText = coordText,
        linkName = linkName,
        haystack = haystack,
    }
end

function Catalog:Search(query, options)
    options = options or {}
    local index = self.searchIndex
    if not index then
        index = {}
        local mapIDs = {}
        for mapID in pairs(Data.nodes or {}) do
            mapIDs[#mapIDs + 1] = tonumber(mapID)
        end
        table.sort(mapIDs)
        for _, mapID in ipairs(mapIDs) do
            for _, node in ipairs(self:GetNodesForMap(mapID)) do
                if self:MatchesFaction(node) then
                    local entry = self:BuildSearchEntry(node)
                    if entry then
                        index[#index + 1] = entry
                    end
                end
            end
        end
        local orderMap = {}
        for index_, id in ipairs(CATEGORY_ORDER) do
            orderMap[id] = index_
        end
        table.sort(index, function(a, b)
            local ao = orderMap[a.node.category] or 99
            local bo = orderMap[b.node.category] or 99
            if ao ~= bo then
                return ao < bo
            end
            local an, bn = string.lower(a.name or ""), string.lower(b.name or "")
            if an ~= bn then
                return an < bn
            end
            if a.node.mapID ~= b.node.mapID then
                return a.node.mapID < b.node.mapID
            end
            if a.node.y ~= b.node.y then
                return a.node.y < b.node.y
            end
            return a.node.x < b.node.x
        end)
        self.searchIndex = index
    end
    local includeConditional = options.includeConditional
    if includeConditional == nil then
        includeConditional = self.state.showConditional
    end
    local categoryFilter = options.category
    if categoryFilter == "all" or categoryFilter == "" then
        categoryFilter = nil
    end
    local wanted = {}
    if type(query) == "string" and query ~= "" then
        for token in query:lower():gmatch("%S+") do
            wanted[#wanted + 1] = token
        end
    end
    local results = {}
    local total = 0
    local limit = tonumber(options.limit) or 600
    for _, entry in ipairs(index) do
        local node = entry.node
        local pass = true
        if categoryFilter and node.category ~= categoryFilter then
            pass = false
        end
        if pass then
            if node.timeState == "legacy" then
                pass = includeConditional and options.includeLegacy == true
            elseif node.timeState == "conditional" and not includeConditional then
                pass = false
            end
        end
        if pass and #wanted > 0 then
            for _, token in ipairs(wanted) do
                if not entry.haystack:find(token, 1, true) then
                    pass = false
                    break
                end
            end
        end
        if pass then
            total = total + 1
            if #results < limit then
                results[#results + 1] = entry
            end
        end
    end
    return results, total
end

function Catalog:GetLockoutLocked(node)
    if not node or node.category ~= "instances" then
        return false
    end
    local instance = self:ResolveInstance(node)
    if not instance then
        return false
    end
    local service = self:GetDungeonService()
    if not service or type(service.GetInstanceLockoutSnapshot) ~= "function" then
        return false
    end
    local ok, snapshot = pcall(service.GetInstanceLockoutSnapshot, service, instance)
    return ok and type(snapshot) == "table" and (tonumber(snapshot.lockedCount) or 0) > 0
end

function Catalog:GetNodeInstance(node)
    if not node or node.category ~= "instances" then
        return nil
    end
    return self:ResolveInstance(node)
end

function Catalog:GetCollectionStats(node)
    if not node or node.category ~= "instances" then
        return nil, 0
    end
    local instance = self:ResolveInstance(node)
    if not instance then
        return nil, 0
    end
    local service = self:GetDungeonService()
    if not service or type(service.GetInstanceCollectionStats) ~= "function" then
        return nil, 0
    end
    self.collectionCache = self.collectionCache or {}
    local now = type(time) == "function" and time() or 0
    local cached = self.collectionCache[instance.id]
    if cached and now - cached.time < 10 then
        return cached.collected, cached.total
    end
    local ok, collected, total = pcall(service.GetInstanceCollectionStats, service, instance)
    collected = ok and tonumber(collected) or nil
    total = ok and tonumber(total) or nil
    if not collected or not total or total <= 0 then
        return nil, 0
    end
    self.collectionCache[instance.id] = { collected = collected, total = total, time = now }
    return collected, total
end

function Catalog:ClearCaches()
    self.hydratedByMap = {}
    self.nodesByKey = {}
    self.mapTypeCache = {}
    self.searchIndex = nil
    self.instanceCache = {}
    self.collectionCache = {}
    self:BumpRevision()
end

ns.MapNotes = ns.MapNotes or {}
local Module = ns.MapNotes
Module.selectedKey = nil

function Module:SelectNode(key)
    self.selectedKey = key
    self.clusterKeys = nil
    return true
end

function Module:SelectCluster(nodes)
    local keys = {}
    for _, node in ipairs(nodes or {}) do
        if node and node.key then
            keys[#keys + 1] = node.key
        end
    end
    if #keys == 0 then
        return false
    end
    self.clusterKeys = keys
    self.selectedKey = keys[1]
    return true
end

function Module:ClearCluster()
    self.clusterKeys = nil
end

function Module:GetClusterKeys()
    return self.clusterKeys
end

function Module:GetSelectedKey()
    return self.selectedKey
end

function Module:GetSelectedNode()
    if not self.selectedKey then
        return nil
    end
    return Catalog:GetNodeByKey(self.selectedKey)
end

return Catalog
