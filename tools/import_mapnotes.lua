-- Generates addons/WarbandMate_MapNotes/Data.lua from an installed copy of
-- HandyNotes_MapNotes (Retail). Only node positions/types/ids/flags and
-- timeline metadata are transformed; no MapNotes BLP icons or Lua UI code are
-- copied. See NOTICE.md and docs/v2/MAP_NOTES_PLAN.md.
--
-- Usage (from repository root):
--   lua tools/import_mapnotes.lua <HandyNotes_MapNotes dir> addons/WarbandMate_MapNotes/Data.lua

local sourceDir = arg[1]
local outputPath = arg[2] or "addons/WarbandMate_MapNotes/Data.lua"
if type(sourceDir) ~= "string" or sourceDir == "" then
    io.stderr:write("usage: lua tools/import_mapnotes.lua <HandyNotes_MapNotes dir> [output path]\n")
    os.exit(1)
end
sourceDir = sourceDir:gsub("\\", "/"):gsub("/+$", "")

local SOURCE_VERSION = "3.8.1"

local function readFile(path)
    local handle, err = io.open(path, "r")
    if not handle then
        error("cannot open " .. tostring(path) .. ": " .. tostring(err), 2)
    end
    local data = handle:read("*a")
    handle:close()
    return data
end

local function writeFile(path, text)
    local handle, err = io.open(path, "wb")
    if not handle then
        error("cannot write " .. tostring(path) .. ": " .. tostring(err), 2)
    end
    handle:write(text)
    handle:close()
end

-- Sandbox environment ---------------------------------------------------------
local LOCALE = "zhCN"
local FACTION = "Alliance"

local function newPlaceholder(name)
    return setmetatable({}, {
        __call = function()
            return name
        end,
        __concat = function(a, b)
            return tostring(a) .. tostring(b)
        end,
        __tostring = function()
            return tostring(name)
        end,
    })
end

-- Blizzard string globals that appear in MapNotes node names/notes. Only used
-- for timeline keyword detection during import (not written to the data file).
local CONSTANT_TEXT = {
    ORDER_HALL_DEMONHUNTER = "Demon Hunter",
    ORDER_HALL_SHAMAN = "Shaman",
    ORDER_HALL_ROGUE = "Rogue",
    ORDER_HALL_PALADIN = "Paladin",
    ORDER_HALL_WARRIOR = "Warrior",
    ORDER_HALL_PRIEST = "Priest",
    ORDER_HALL_WARLOCK = "Warlock",
    ORDER_HALL_DRUID = "Druid",
    ORDER_HALL_HUNTER = "Hunter",
    ORDER_HALL_MONK = "Monk",
    ORDER_HALL_MAGE = "Mage",
    ORDER_HALL_DEATHKNIGHT = "Death Knight",
    ORDER_HALL_EVOKER = "Evoker",
    FACTION_ALLIANCE = "Alliance",
    FACTION_HORDE = "Horde",
    FACTION_NEUTRAL = "Neutral",
    MERCHANT = "Merchant",
    RAID_FINDER = "Raid Finder",
    DUNGEON_FLOOR_DRAGONSOUL1 = "Dragon Soul",
    REQUIRES_LABEL = "Requires",
    CALENDAR_FILTER_DARKMOON = "Darkmoon Faire",
    EXPANSION_NAME1 = "The Burning Crusade",
    EXPANSION_NAME2 = "Wrath of the Lich King",
    EXPANSION_NAME4 = "Mists of Pandaria",
    EXPANSION_NAME6 = "Legion",
    EXPANSION_NAME9 = "Dragonflight",
    EXPANSION_NAME10 = "The War Within",
    EXPANSION_NAME11 = "Midnight",
    PROFESSIONS_FISHING = "Fishing",
    PROFESSIONS_ARCHAEOLOGY = "Archaeology",
    PROFESSIONS_COOKING = "Cooking",
    INSCRIPTION = "Inscription",
    DUNGEON_FLOOR_GILNEAS3 = "Transport",
    POSTMASTER_PIPE_KALIMDOR = "Kalimdor",
    POSTMASTER_PIPE_EASTERNKINGDOMS = "Eastern Kingdoms",
    SPLASH_BATTLEFORAZEROTH_BOX_RIGHT_TITLE_HORDE = "The Horde",
    SPLASH_BATTLEFORAZEROTH_BOX_RIGHT_TITLE_ALLIANCE = "The Alliance",
    SPLASH_BATTLEFORAZEROTH_8_2_0_FEATURE1_TITLE = "Mechagon",
    SPLASH_LEGION_BOX_FEATURE1_TITLE = "Class Hall",
}

local localeTables = {}
local env = {}
for _, key in ipairs({
    "assert", "error", "ipairs", "next", "pairs", "pcall", "xpcall", "print",
    "select", "setmetatable", "getmetatable", "rawget", "rawset", "tonumber",
    "tostring", "type", "unpack", "table", "string", "math", "utf8", "os",
}) do
    env[key] = _G[key]
end
env._G = env

local function LibStub(name)
    if name == "AceLocale-3.0" then
        return {
            NewLocale = function(_, _, locale)
                localeTables[locale] = localeTables[locale] or {}
                return localeTables[locale]
            end,
            GetLocale = function(_, _)
                return setmetatable({}, {
                    __index = function(_, key)
                        local table_ = localeTables[LOCALE] or {}
                        local value = rawget(table_, key)
                        if type(value) == "string" then
                            return value
                        end
                        return tostring(key)
                    end,
                })
            end,
        }
    end
    return newPlaceholder(name)
end
env.LibStub = LibStub
env.GetLocale = function()
    return LOCALE
end
env.GetBuildInfo = function()
    return "12.1.7", "60000", "Dec 1 2026", 120107
end
env.UnitClass = function()
    return "Warrior", "WARRIOR", 1
end
env.UnitRace = function()
    return "Human", "Human", 1
end
env.C_CreatureInfo = {
    GetRaceInfo = function()
        return { raceName = "Dark Iron Dwarf" }
    end,
}
env.C_ClassInfo = {
    GetClassInfo = function(id)
        return { name = "Warrior", fileName = "WARRIOR", classID = id }
    end,
}
env.C_AreaPoiInfo = {
    GetAreaPOIInfo = function()
        return nil
    end,
}
for key, value in pairs(CONSTANT_TEXT) do
    env[key] = value
end

local function permTable(overrides)
    return setmetatable(overrides or {}, {
        __index = function(t, key)
            if key == "HideMapNote" or key == "EnemyFaction" or key == "ZoneEnemyFaction"
                or key == "MiniMapEnemyFaction" or key == "CapitalsEnemyFaction"
                or key == "MinimapCapitalsEnemyFaction" or key == "ContinentEnemyFaction"
                or key == "AzerothEnemyFaction" or key == "ZoneEnemyFaction"
                or key == "MiniMapEnemyFaction" or key == "CapitalsEnemyFaction"
                or key == "MinimapCapitalsEnemyFaction" then
                return false
            end
            local value = permTable()
            rawset(t, key, value)
            return value
        end,
    })
end

setmetatable(env, {
    __index = function(t, key)
        local value = CONSTANT_TEXT[key]
        if type(value) == "string" then
            rawset(t, key, value)
            return value
        end
        value = newPlaceholder(key)
        rawset(t, key, value)
        return value
    end,
})

local function autoMapTable()
    return setmetatable({}, {
        __index = function(t, key)
            local sub = {}
            rawset(t, key, sub)
            return sub
        end,
    })
end

-- Load MapNotes locale tables (for localized keyword hints only).
for _, locale in ipairs({ "enUS", "zhCN" }) do
    LOCALE = locale
    local path = sourceDir .. "/Locales/" .. locale .. ".lua"
    local chunk = loadfile(path, "t", env)
    if chunk then
        pcall(chunk, "HandyNotes_MapNotes")
    end
end
LOCALE = "zhCN"

local NODE_FILES = {
    "RetailSpecialLocations.lua",
    "RetailAzerothNodesLocation.lua",
    "RetailContinentNodesLocation.lua",
    "RetailWorldNodesLocation.lua",
    "RetailInsideDungeonNodesLocation.lua",
    "RetailZoneNodesLocation.lua",
    "RetailZoneDungeonNodesLocation.lua",
    "RetailClassHallZone.lua",
    "RetailCapitals.lua",
    "RetailGeneralZoneNodes.lua",
    "RetailPathsZoneNodes.lua",
}

local MINIMAP_FILES = {
    "RetailZoneMiniMapLocation.lua",
    "RetailZoneMiniMapDungeonNodesLocation.lua",
    "RetailClassHallMiniMap.lua",
    "RetailCapitalsMinimap.lua",
    "RetailGeneralMiniMapNodes.lua",
    "RetailPathsMiniMapNodes.lua",
}

local function runPass(faction)
    local nodes = autoMapTable()
    local minimap = autoMapTable()
    local profile = permTable({ faction = faction })
    -- per-pass ns table; functions are attached on the same table
    local ns = {
        nodes = nodes,
        minimap = minimap,
        Addon = { db = { profile = profile } },
        faction = faction,
        locale = LOCALE,
    }
    setmetatable(ns, {
        __index = function(t, key)
            if type(key) == "string" and key:match("^TextIcon") then
                local icon = { GetIconString = function() return "" end }
                rawset(t, key, icon)
                return icon
            end
            if key == "AreaPOIs" or key == "GetNpcInfo" or key == "GetNPCName" then
                local fn = function() return nil end
                rawset(t, key, fn)
                return fn
            end
            rawset(t, key, tostring(key))
            return tostring(key)
        end,
    })
    local selfObject = { faction = faction, db = { profile = profile } }
    local loadedFunctions = {}
    for _, file in ipairs(NODE_FILES) do
        local path = sourceDir .. "/Nodes/Retail/" .. file
        local chunk = assert(loadfile(path, "t", env))
        local before = {}
        for name, value in pairs(ns) do
            if type(name) == "string" and name:match("^Load") and type(value) == "function" then
                before[name] = value
            end
        end
        local ok, err = pcall(chunk, "HandyNotes_MapNotes", ns)
        if not ok then
            io.stderr:write(string.format("[warn] %s: %s\n", file, tostring(err)))
        else
            for name, value in pairs(ns) do
                if type(name) == "string" and name:match("^Load") and type(value) == "function"
                    and before[name] ~= value then
                    loadedFunctions[#loadedFunctions + 1] = { file = file, name = name, fn = value }
                end
            end
        end
    end
    for _, file in ipairs(MINIMAP_FILES) do
        local path = sourceDir .. "/Nodes/Retail/" .. file
        local chunk = assert(loadfile(path, "t", env))
        local before = {}
        for name, value in pairs(ns) do
            if type(name) == "string" and name:match("^Load") and type(value) == "function" then
                before[name] = value
            end
        end
        local ok, err = pcall(chunk, "HandyNotes_MapNotes", ns)
        if not ok then
            io.stderr:write(string.format("[warn] %s: %s\n", file, tostring(err)))
        else
            for name, value in pairs(ns) do
                if type(name) == "string" and name:match("^Load") and type(value) == "function"
                    and before[name] ~= value then
                    loadedFunctions[#loadedFunctions + 1] = { file = file, name = name, fn = value }
                end
            end
        end
    end
    for _, entry in ipairs(loadedFunctions) do
        local ok, err = pcall(entry.fn, selfObject)
        if not ok then
            io.stderr:write(string.format("[warn] %s.%s: %s\n", entry.file, entry.name, tostring(err)))
        end
    end
    return nodes, minimap
end

-- Classification --------------------------------------------------------------
local PROFESSION_BY_TYPE = {
    Blacksmith = "blacksmithing",
    Engineer = "engineering",
    Alchemy = "alchemy",
    Enchanting = "enchanting",
    Herbalism = "herbalism",
    Mining = "mining",
    Leatherworking = "leatherworking",
    Tailoring = "tailoring",
    Jewelcrafting = "jewelcrafting",
    Inscription = "inscription",
    Skinning = "skinning",
    Fishing = "fishing",
    Cooking = "cooking",
    Archaeology = "archaeology",
}

local CLASS_HALL_BY_TYPE = {
    CHDemonhunter = "demonhunter",
    CHPaladin = "paladin",
    CHRogue = "rogue",
    CHPriest = "priest",
    CHWarlock = "warlock",
    CHDruid = "druid",
    CHWarrior = "warrior",
    CHHunter = "hunter",
    CHShaman = "shaman",
    CHDeathknight = "deathknight",
    CHMonk = "monk",
    CHMage = "mage",
    CHEvoker = "evoker",
}

local CLASS_HALL_SUBTYPES = {
    CHVendor = "vendor",
    CHPortal = "portal",
    CHTravel = "travel",
    CHUpgrade = "upgrade",
    CHScoutingMap = "scoutingMap",
    CHMountMerchant = "vendor",
    CHStablemasterN = "stablemaster",
    CHMailbox = "mailbox",
}

local CLASS_HALL_MAP = {
    [24] = "paladin",
    [626] = "rogue",
    [647] = "deathknight",
    [648] = "deathknight",
    [695] = "warrior",
    [702] = "priest",
    [709] = "monk",
    [717] = "warlock",
    [720] = "demonhunter",
    [721] = "demonhunter",
    [726] = "shaman",
    [734] = "mage",
    [735] = "mage",
    [739] = "hunter",
    [747] = "druid",
}

local EXPANSION_LOGO_TYPES = {
    MN8 = true, LKalimdor = true, LEK = true, LLG = true, LZ = true, LMOP = true,
    LKT = true, LDF = true, LWotlk = true, TWW = true,
}

local LEGACY_TYPES = {
    VInstance = true, VInstanceD = true, VInstanceR = true, MultiVInstanceD = true,
    VKey1 = true,
}

local OTHER_SUBTYPES = {
    Zidormi = "zidormi",
    PetBattleDungeon = "petBattle",
    PortalPetBattleDungeon = "petBattle",
    PortalAPetBattleDungeon = "petBattle",
    MNL = "multi",
}

local function classify(node)
    local nodeType = tostring(node.type or "")
    if EXPANSION_LOGO_TYPES[nodeType] then
        return nil
    end
    -- Travel-path direction markers are per-step road arrows rather than
    -- standalone points of interest; they would flood the world map.
    if nodeType:find("Path") then
        return nil
    end
    if nodeType == "MNL" then
        return "services", "multi"
    end
    if CLASS_HALL_BY_TYPE[nodeType] then
        return "classHalls", "hall"
    end
    if type(nodeType) == "string" and (nodeType:find("^CH") or nodeType == "Recruit"
        or nodeType == "ArtifactForge" or nodeType == "Archivar") then
        return "classHalls", CLASS_HALL_SUBTYPES[nodeType] or "service"
    end
    if PROFESSION_BY_TYPE[nodeType] then
        return "professions", "trainer"
    end
    if nodeType == "ProfessionsMixed" then
        return "professions", "mixed"
    end
    if nodeType == "ProfessionOrders" then
        -- Crafting order benches are not profession trainers; excluded to keep
        -- the profession category scoped to actual trainer markers.
        return nil
    end

    -- Instances and instance-internal markers.
    if nodeType == "Dungeon" or nodeType == "MultipleD" then
        return "instances", (nodeType == "MultipleD") and "multi" or "dungeon"
    end
    if nodeType == "Raid" or nodeType == "MultipleR" then
        return "instances", (nodeType == "MultipleR") and "multi" or "raid"
    end
    if nodeType == "LFR" then
        return "instances", "lfr"
    end
    if nodeType == "Delves" or nodeType == "BountyDelves" then
        return "instances", "delve"
    end
    if nodeType == "DelvesPassage" then
        return "instances", "passage"
    end
    if nodeType == "Exit" then
        return "instances", "exit"
    end
    if nodeType == "MultipleM" then
        return "instances", "multi"
    end
    if nodeType == "PassageDungeon" or nodeType == "PassageDungeonRaidMulti"
        or nodeType:match("^Passage") then
        if LEGACY_TYPES[nodeType] then
            return "other", "oldInstance"
        end
        return "instances", "passage"
    end

    -- Services.
    local serviceType = nodeType
    if serviceType:match("^Zone") then
        serviceType = serviceType:gsub("^Zone", "")
    end
    if serviceType:match("^Continent") then
        serviceType = serviceType:gsub("^Continent", "")
    end
    if serviceType:find("Mailbox") then
        return "services", "mailbox"
    end
    if serviceType:find("Innkeeper") then
        return "services", "innkeeper"
    end
    if serviceType == "Bank" or serviceType:find("^Bank") then
        return "services", "bank"
    end
    if serviceType == "Auctioneer" then
        return "services", "auctioneer"
    end
    if serviceType:find("Stablemaster") then
        return "services", "stablemaster"
    end
    if serviceType:find("PvPVendor") or serviceType:find("PvEVendor") then
        return "services", "vendor"
    end
    if serviceType:find("RenownQuartermaster") then
        return "services", "quartermaster"
    end
    if serviceType:find("Transmog") then
        return "services", "transmogrifier"
    end
    if serviceType == "Barber" then
        return "services", "barber"
    end
    if serviceType == "ItemUpgrade" then
        return "services", "itemUpgrade"
    end
    if serviceType == "TradingPost" then
        return "services", "tradingPost"
    end
    if serviceType == "DecorExpert" then
        return "services", "decorExpert"
    end
    if serviceType == "Catalyst" then
        return "services", "catalyst"
    end
    if serviceType == "BlackMarket" then
        return "services", "blackMarket"
    end
    if serviceType == "MountMerchant" then
        return "services", "mountMerchant"
    end
    if serviceType:find("Repair") then
        return "services", "repair"
    end

    -- Transport.
    if nodeType:find("Portal") and not nodeType:find("PetBattle") then
        return "transport", "portal"
    end
    if nodeType:find("Ship") then
        return "transport", "ship"
    end
    if nodeType:find("Zeppelin") then
        return "transport", "zeppelin"
    end
    if nodeType == "Carriage" then
        return "transport", "carriage"
    end
    if nodeType:find("MoleMachine") then
        return "transport", "mole"
    end
    if nodeType == "RocketDrill" then
        return "transport", "drill"
    end
    if nodeType:find("WayGate") then
        return "transport", "waygate"
    end
    if nodeType == "Mirror" then
        return "transport", "mirror"
    end
    if nodeType == "DarkMoon" then
        return "transport", "darkmoon"
    end
    if nodeType == "Tport2" or nodeType == "TorghastUp" then
        return "transport", "teleport"
    end
    if nodeType == "HIcon" or nodeType == "AIcon" or nodeType == "HAIcon"
        or nodeType == "TravelM" or nodeType == "TravelA" or nodeType == "TravelL"
        or nodeType == "TravelH" or nodeType == "GilneanF" or nodeType == "DwarfF"
        or nodeType == "GoblinF" or nodeType == "KulM" then
        return "transport", "travel"
    end
    if nodeType:find("Path") then
        return "transport", "path"
    end
    if nodeType:find("PetBattle") then
        return "other", "petBattle"
    end
    if LEGACY_TYPES[nodeType] then
        return "other", "oldInstance"
    end
    return "other", OTHER_SUBTYPES[nodeType] or "misc"
end

local function toText(value)
    local kind = type(value)
    if kind == "string" then
        return value
    end
    if kind == "table" then
        local ok, text = pcall(tostring, value)
        if ok and type(text) == "string" then
            return text
        end
    end
    return ""
end

local LEGACY_PATTERNS = {
    "old version", "旧版本", "旧版", "removed", "no longer", "legacy", "已移除", "不复存在",
}

local CONDITIONAL_PATTERNS = {
    "timeline", "时间线", "phase", "位面", "相位", "阶段", "different time",
    "different phase", "other timeline", "different timeline", "zidormi",
    "switches weekly", "weekly", "every week", "first sunday", "each month",
    "one week", "only shown", "only available", "only during", "currently occupying",
    "during the", "hallow", "darkmoon", "暗月", "timewalking", "时空漫游", "漫游",
    "alternate", "old keyring", "old version", "旧版本", "旧版", "secret entrance",
    "节庆", "节日", "festival", "event", "活动", "history of", "历史", "不同阶段",
    "不同时间", "每周", "每月", "每周切换", "第一周", "一周", "占领", "希多尔米",
}

local function cleanTimeNote(node)
    local text = toText(node.dnID)
    if text == "" then
        text = toText(node.TransportName)
    end
    if text == "" then
        text = toText(node.name)
    end
    if text == "" then
        return nil
    end
    text = text:gsub("战利品", "物品"):gsub("团本", "团队副本")
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    text = text:gsub("[A-Z][A-Z0-9_]+", "")
    text = text:gsub("[\r\n]+", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then
        return nil
    end
    if utf8 and utf8.len and utf8.offset then
        local length = utf8.len(text)
        if length and length > 180 then
            local offset = utf8.offset(text, 181)
            if offset then
                text = text:sub(1, offset - 1) .. "..."
            end
        end
    end
    return text
end

local function detectTimeState(node, nodeType)
    if LEGACY_TYPES[nodeType] then
        return "legacy"
    end
    local text = string.lower(table.concat({
        toText(node.name), toText(node.dnID), toText(node.TransportName),
    }, "\n"))
    for _, pattern in ipairs(LEGACY_PATTERNS) do
        if text:find(pattern, 1, true) then
            return "legacy"
        end
    end
    if nodeType == "Zidormi" or nodeType == "DarkMoon" then
        return "conditional"
    end
    for _, pattern in ipairs(CONDITIONAL_PATTERNS) do
        if text:find(pattern, 1, true) then
            return "conditional"
        end
    end
    return "stable"
end

local function concatCoord(coord)
    local number = tonumber(coord)
    if not number then
        return tostring(coord)
    end
    number = math.floor(number)
    if number < 0 then
        return tostring(number)
    end
    local x = math.floor(number / 10000)
    local y = number % 10000
    return tostring(x) .. ":" .. tostring(y)
end

local function collectIds(node)
    local ids = {}
    local function add(value)
        local number = tonumber(value)
        if number and number > 0 then
            ids[#ids + 1] = math.floor(number)
        end
    end
    local raw = node.id
    if type(raw) == "table" then
        for _, value in ipairs(raw) do
            add(value)
        end
    else
        add(raw)
    end
    return ids
end

local function collectLinkMaps(node)
    local maps = {}
    local function add(value)
        local number = tonumber(value)
        if number and number > 0 then
            local mapID = math.floor(number)
            for _, existing in ipairs(maps) do
                if existing == mapID then
                    return
                end
            end
            maps[#maps + 1] = mapID
        end
    end
    add(node.mnID)
    for index = 2, 8 do
        add(node["mnID" .. tostring(index)])
    end
    return maps
end

local function buildRecord(mapID, coord, node, fromMinimap)
    local nodeType = tostring(node.type or "")
    if fromMinimap and nodeType:sub(1, 2) == "MM" then
        nodeType = nodeType:sub(3)
    end
    if nodeType == "" then
        return nil
    end
    local category, subtype = classify(node)
    if not category then
        return nil
    end
    local showInZone = node.showInZone == true
    local showOnContinent = node.showOnContinent == true
    local showOnMinimap = node.showOnMinimap == true or fromMinimap == true
    if not showInZone and not showOnContinent and not showOnMinimap then
        return nil
    end
    local coordNumber = tonumber(coord)
    if not coordNumber or coordNumber < 0 then
        return nil
    end
    coordNumber = math.floor(coordNumber)
    local x = math.floor(coordNumber / 10000) / 10000
    local y = (coordNumber % 10000) / 10000
    if x < 0 or x > 1 or y < 0 or y > 1 then
        return nil
    end
    local recordTimeState = detectTimeState(node, nodeType)
    local record = {
        x = x,
        y = y,
        type = nodeType,
        category = category,
        subtype = subtype,
        timeState = recordTimeState,
        z = showInZone or nil,
        c = showOnContinent or nil,
        mm = showOnMinimap or nil,
    }
    if recordTimeState == "conditional" then
        record.tn = cleanTimeNote(node)
    end
    local ids = collectIds(node)
    if #ids > 0 then
        record.ids = ids
    end
    local linkMaps = collectLinkMaps(node)
    if #linkMaps == 1 then
        record.mn = linkMaps[1]
    elseif #linkMaps > 1 then
        record.mns = linkMaps
    end
    if PROFESSION_BY_TYPE[nodeType] then
        record.prof = PROFESSION_BY_TYPE[nodeType]
    end
    if CLASS_HALL_BY_TYPE[nodeType] then
        record.cls = CLASS_HALL_BY_TYPE[nodeType]
    end
    return record
end

local function extractRecords(faction)
    local nodes, minimap = runPass(faction)
    local records = {}
    -- MapNotes stores nodes[mapID][coord]; minimap[mapID][coord] duplicates
    -- zone minimap-enabled entries. Merge minimap flags into zone nodes.
    for mapID, mapNodes in pairs(nodes) do
        mapID = tonumber(mapID)
        if mapID and mapID > 0 then
            local mmMap = minimap[mapID]
            for coord, node in pairs(mapNodes) do
                if type(node) == "table" then
                    local record = buildRecord(mapID, coord, node, false)
                    if record then
                        if mmMap and mmMap[coord] then
                            local mmNode = mmMap[coord]
                            if type(mmNode) == "table" and tostring(mmNode.type) == record.type then
                                record.mm = true
                            end
                        end
                        records[#records + 1] = { mapID = mapID, coord = tonumber(coord), record = record }
                    end
                end
            end
        end
    end
    -- Include minimap-only entries that have no matching zone node.
    -- Include minimap-only entries that have no matching zone node. Matching
    -- prefers the same normalized type, then the same category/subtype/faction
    -- at the same coordinate (minimap files use their own icon types).
    local zoneRecordsByCoord = {}
    for _, entry in ipairs(records) do
        local coordKey = entry.mapID .. "|" .. concatCoord(entry.coord)
        local list = zoneRecordsByCoord[coordKey]
        if not list then
            list = {}
            zoneRecordsByCoord[coordKey] = list
        end
        list[#list + 1] = entry.record
    end
    local seen = {}
    for _, entry in ipairs(records) do
        seen[entry.mapID .. "|" .. concatCoord(entry.coord) .. "|" .. entry.record.type] = true
    end
    for mapID, mapNodes in pairs(minimap) do
        mapID = tonumber(mapID)
        if mapID and mapID > 0 then
            for coord, node in pairs(mapNodes) do
                if type(node) == "table" then
                    local key = mapID .. "|" .. concatCoord(coord) .. "|" .. tostring(node.type)
                    if not seen[key] then
                        local record = buildRecord(mapID, coord, node, true)
                        if record then
                            local coordKey = mapID .. "|" .. concatCoord(coord)
                            local list = zoneRecordsByCoord[coordKey]
                            local matched = nil
                            if list then
                                for _, existing in ipairs(list) do
                                    if existing.type == record.type
                                        and (not record.f or not existing.f or existing.f == record.f) then
                                        matched = existing
                                        break
                                    end
                                end
                                if not matched then
                                    for _, existing in ipairs(list) do
                                        if existing.category == record.category
                                            and existing.subtype == record.subtype
                                            and (not record.f or not existing.f or existing.f == record.f) then
                                            matched = existing
                                            break
                                        end
                                    end
                                end
                            end
                            if matched then
                                matched.mm = true
                            else
                                record.mmOnly = true
                                local entry = { mapID = mapID, coord = coord, record = record }
                                records[#records + 1] = entry
                                if not list then
                                    list = {}
                                    zoneRecordsByCoord[coordKey] = list
                                end
                                list[#list + 1] = record
                            end
                            seen[key] = true
                        end
                    end
                end
            end
        end
    end
    return records
end

local function recordKey(mapID, x, y, record)
    local ids = record.ids and table.concat(record.ids, ",") or ""
    return table.concat({ tostring(mapID), tostring(record.x), tostring(record.y), record.type, ids }, "|")
end

local allianceRecords = extractRecords("Alliance")
local hordeRecords = extractRecords("Horde")

local merged = {}
local order = {}
local function addToMerged(mapID, record, faction)
    local key = recordKey(mapID, record.x, record.y, record)
    local entry = merged[key]
    if not entry then
        entry = { mapID = mapID, record = record, factions = {} }
        merged[key] = entry
        order[#order + 1] = entry
    end
    if faction then
        entry.factions[faction] = true
    end
    entry.record.mm = entry.record.mm or record.mm or nil
    entry.record.z = entry.record.z or record.z or nil
    entry.record.c = entry.record.c or record.c or nil
    if record.mn and not entry.record.mn and not entry.record.mns then
        entry.record.mn = record.mn
    end
end

for _, entry in ipairs(allianceRecords) do
    addToMerged(entry.mapID, entry.record, "A")
end
for _, entry in ipairs(hordeRecords) do
    addToMerged(entry.mapID, entry.record, "H")
end

for _, entry in ipairs(order) do
    local hasAlliance = entry.factions.A == true
    local hasHorde = entry.factions.H == true
    if hasAlliance and not hasHorde then
        entry.record.f = "A"
    elseif hasHorde and not hasAlliance then
        entry.record.f = "H"
    end
end

-- Infer class ownership for generic class hall nodes from known class hall map
-- IDs and from explicit CH<Class> nodes when a map belongs to one class only.
do
    local explicitClassesByMap = {}
    for _, entry in ipairs(order) do
        local record = entry.record
        if record.category == "classHalls" and record.cls then
            local set = explicitClassesByMap[entry.mapID]
            if not set then
                set = {}
                explicitClassesByMap[entry.mapID] = set
            end
            set[record.cls] = true
        end
    end
    local mapClass = {}
    for _, entry in ipairs(order) do
        local known = CLASS_HALL_MAP[entry.mapID]
        if known then
            mapClass[entry.mapID] = known
        end
    end
    for mapID, set in pairs(explicitClassesByMap) do
        if not mapClass[mapID] then
            local only
            local count = 0
            for classKey in pairs(set) do
                only = classKey
                count = count + 1
            end
            if count == 1 then
                mapClass[mapID] = only
            end
        end
    end
    for _, entry in ipairs(order) do
        local record = entry.record
        if record.category == "classHalls" and not record.cls and mapClass[entry.mapID] then
            record.cls = mapClass[entry.mapID]
        end
    end
end

-- Group by map and sort for stable output.
local byMap = {}
local mapIDs = {}
for _, entry in ipairs(order) do
    local mapID = entry.mapID
    if not byMap[mapID] then
        byMap[mapID] = {}
        mapIDs[#mapIDs + 1] = mapID
    end
    byMap[mapID][#byMap[mapID] + 1] = entry.record
end
table.sort(mapIDs)
for mapID in pairs(byMap) do
    table.sort(byMap[mapID], function(a, b)
        if a.y ~= b.y then
            return a.y < b.y
        end
        if a.x ~= b.x then
            return a.x < b.x
        end
        if a.type ~= b.type then
            return a.type < b.type
        end
        return tostring(a.subtype or "") < tostring(b.subtype or "")
    end)
end

-- Serialization ---------------------------------------------------------------
local function escapeString(text)
    text = tostring(text or "")
    text = text:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "\\r")
    return '"' .. text .. '"'
end

local function formatNumber(value)
    local text = string.format("%.4f", value):gsub("0+$", ""):gsub("%.$", "")
    if text == "-0" then
        text = "0"
    end
    return text
end

local counts = { total = 0 }
local categoryCounts = {}
local timeCounts = {}
local lines = {}
local function write(line)
    lines[#lines + 1] = line
end

write("-- Generated by tools/import_mapnotes.lua from HandyNotes_MapNotes " .. SOURCE_VERSION)
write("-- Node positions/types/ids/flags only; no MapNotes icons or Lua code are included.")
write("-- See NOTICE.md and docs/v2/MAP_NOTES_PLAN.md for attribution and scope.")
write("local addonName, ns = ...")
write("")
write("ns.Data = {")
write("    source = \"HandyNotes_MapNotes\",")
write("    sourceVersion = " .. escapeString(SOURCE_VERSION) .. ",")
write("    generatedAt = " .. escapeString(os.date("%Y-%m-%d")) .. ",")

local nodeLines = {}
for _, mapID in ipairs(mapIDs) do
    local records = byMap[mapID]
    nodeLines[#nodeLines + 1] = "        [" .. tostring(mapID) .. "] = {"
    for _, record in ipairs(records) do
        counts.total = counts.total + 1
        categoryCounts[record.category] = (categoryCounts[record.category] or 0) + 1
        timeCounts[record.timeState] = (timeCounts[record.timeState] or 0) + 1
        local parts = {
            formatNumber(record.x),
            formatNumber(record.y),
            escapeString(record.type),
            escapeString(record.category),
            escapeString(record.subtype),
            escapeString(record.timeState),
        }
        local flags = {}
        if record.z then flags[#flags + 1] = "z=1" end
        if record.c then flags[#flags + 1] = "c=1" end
        if record.mm then flags[#flags + 1] = "mm=1" end
        if record.mmOnly then flags[#flags + 1] = "mmOnly=1" end
        if record.f then flags[#flags + 1] = "f=" .. escapeString(record.f) end
        if record.mn then flags[#flags + 1] = "mn=" .. tostring(record.mn) end
        if record.mns then
            local list = {}
            for _, value in ipairs(record.mns) do
                list[#list + 1] = tostring(value)
            end
            flags[#flags + 1] = "mns={" .. table.concat(list, ",") .. "}"
        end
        if record.ids then
            local list = {}
            for _, value in ipairs(record.ids) do
                list[#list + 1] = tostring(value)
            end
            flags[#flags + 1] = "ids={" .. table.concat(list, ",") .. "}"
        end
        if record.prof then flags[#flags + 1] = "prof=" .. escapeString(record.prof) end
        if record.cls then flags[#flags + 1] = "cls=" .. escapeString(record.cls) end
        if record.tn and record.tn ~= "" then flags[#flags + 1] = "tn=" .. escapeString(record.tn) end
        nodeLines[#nodeLines + 1] = "            {" .. table.concat(parts, ",") .. ", " .. table.concat(flags, ", ") .. "},"
    end
    nodeLines[#nodeLines + 1] = "        },"
end

write("    nodeCount = " .. tostring(counts.total) .. ",")
local categoryOrder = { "instances", "services", "professions", "classHalls", "transport", "other" }
local statParts = {}
for _, category in ipairs(categoryOrder) do
    statParts[#statParts + 1] = string.format("%s = %d", category, categoryCounts[category] or 0)
end
write("    categoryCounts = { " .. table.concat(statParts, ", ") .. " },")
local timeParts = {}
for _, state in ipairs({ "stable", "conditional", "legacy" }) do
    timeParts[#timeParts + 1] = string.format("%s = %d", state, timeCounts[state] or 0)
end
write("    timeCounts = { " .. table.concat(timeParts, ", ") .. " },")
write("    nodes = {")
for _, line in ipairs(nodeLines) do
    write(line)
end
write("    },")
write("}")
write("")

writeFile(outputPath, table.concat(lines, "\n"))
print(string.format("Wrote %s (%d nodes, %d maps)", outputPath, counts.total, #mapIDs))
for _, category in ipairs(categoryOrder) do
    print(string.format("  %-12s %d", category, categoryCounts[category] or 0))
end
for _, state in ipairs({ "stable", "conditional", "legacy" }) do
    print(string.format("  %-12s %d", state, timeCounts[state] or 0))
end
