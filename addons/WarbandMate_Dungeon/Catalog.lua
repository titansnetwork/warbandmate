local addonName, ns = ...

local L = ns.L
local unpack = table.unpack or unpack

local Dungeon = {}
ns.Dungeon = Dungeon

-- Shared compact difficulty control geometry. Catalog rows, detail headers and
-- toolbars all use the same fixed width so difficulty buttons never resize by
-- instance, difficulty count or label length.
Dungeon.DIFFICULTY_BUTTON_WIDTH = 80
Dungeon.DIFFICULTY_BUTTON_HEIGHT = 22
Dungeon.DIFFICULTY_BUTTON_GAP = 4
Dungeon.DIFFICULTY_FILL_STAGES = { 0, 0.25, 0.5, 0.75, 1 }

local state = {
    catalog = nil,
    byID = {},
    ordered = {},
    expansions = {},
    trackerCtx = nil,
    cvarApplied = false,
    cvarChanged = false,
    cvarOriginal = nil,
    building = false,
    lootCache = {},
    lootCacheCount = 0,
    globalLoot = nil,
    bossMedia = {},
    entranceMarkerCache = {},
    lastLockoutRequest = nil,
    floorInstanceCache = nil,
    collectionStatsCache = {},
}

local RawData = rawget(ns, "DungeonInstances") or {}
local RawZh = rawget(ns, "DungeonZh") or {}
local RawLoot = rawget(ns, "DungeonLoot") or {}
local RawAchievements = rawget(ns, "DungeonAchievements") or {}

local EXPANSION_ORDER = {
    ["Classic"] = 1,
    ["The Burning Crusade"] = 2,
    ["Wrath of the Lich King"] = 3,
    ["Cataclysm"] = 4,
    ["Mists of Pandaria"] = 5,
    ["Warlords of Draenor"] = 6,
    ["Legion"] = 7,
    ["Battle for Azeroth"] = 8,
    ["Shadowlands"] = 9,
    ["Dragonflight"] = 10,
    ["The War Within"] = 11,
    ["Midnight"] = 12,
}

local function LocalizeDataText(text)
    if type(text) ~= "string" then
        return nil
    end
    local value = text
    if ns.isZh and type(RawZh[text]) == "string" then
        value = RawZh[text]
    end
    value = value:gsub("%^(.-)%^", "|cffffd100%1|r")
    return value
end

Dungeon.LocalizeText = LocalizeDataText
Dungeon.RawData = RawData
Dungeon.RawLoot = RawLoot
Dungeon.RawAchievements = RawAchievements

-- Safe API helpers -----------------------------------------------------------

local function IsFiniteNumber(value)
    return type(value) == "number" and value == value
        and value ~= math.huge and value ~= -math.huge
end

local function ReadNumber(value)
    if IsFiniteNumber(value) then
        return value
    end
    if type(value) == "string" then
        local number = tonumber(value)
        if IsFiniteNumber(number) then
            return number
        end
    end
    return nil
end

local function ReadText(value)
    if type(value) == "string" then
        return value
    end
    return nil
end

local function ReadMediaID(value)
    local number = ReadNumber(value)
    if number and number > 0 then
        return math.floor(number)
    end
    return nil
end

local function Call(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, first = pcall(fn, ...)
    if not ok then
        return nil
    end
    return first
end

local function CallMulti(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local results = { pcall(fn, ...) }
    if not results[1] then
        return nil
    end
    return results
end

local function ReadXY(pos)
    if type(pos) ~= "table" and type(pos) ~= "userdata" then
        return nil
    end
    if type(pos.GetXY) == "function" then
        local results = CallMulti(pos.GetXY, pos)
        if results then
            local x = ReadNumber(results[2])
            local y = ReadNumber(results[3])
            if x and y then
                return x, y
            end
        end
    end
    if type(pos) == "table" then
        local x = ReadNumber(pos.x)
        local y = ReadNumber(pos.y)
        if x and y then
            return x, y
        end
    end
    return nil
end

local function Now()
    local value = Call(time)
    return IsFiniteNumber(value) and value or 0
end

local function RequestRefresh()
    if WarbandMateAPI and type(WarbandMateAPI.RequestRefresh) == "function" then
        pcall(WarbandMateAPI.RequestRefresh, WarbandMateAPI)
    end
end

local function GetModuleOption(module, featureID, key, default)
    local settings = module and module.settings
    local options = settings and settings.options
    local featureOptions = options and options[featureID]
    if type(featureOptions) == "table" and featureOptions[key] ~= nil then
        return featureOptions[key]
    end
    return default
end

-- CVar / native waypoint -----------------------------------------------------

local function GetCVarValue(name)
    local results = CallMulti(C_CVar and C_CVar.GetCVar, name)
    if results then
        local value = ReadText(results[2])
        if value ~= nil then
            return value
        end
    end
    local value = Call(GetCVar, name)
    return ReadText(value)
end

local function SetCVarValue(name, value)
    local assigned = false
    if type(C_CVar) == "table" and type(C_CVar.SetCVar) == "function" then
        local ok, result = pcall(C_CVar.SetCVar, name, value)
        if ok and result ~= false then
            assigned = true
        end
    end
    if not assigned and type(SetCVar) == "function" then
        local ok, result = pcall(SetCVar, name, value)
        if ok and result ~= false then
            assigned = true
        end
    end
    if not assigned then
        return false
    end
    return GetCVarValue(name) == value
end

function Dungeon:RestoreNavigationCvar()
    if state.cvarChanged and state.cvarOriginal ~= nil then
        SetCVarValue("showInGameNavigation", state.cvarOriginal)
    end
    state.cvarApplied = false
    state.cvarChanged = false
    state.cvarOriginal = nil
end

local function EnsureNavigationCvar()
    if state.cvarApplied then
        return true
    end
    local current = GetCVarValue("showInGameNavigation")
    state.cvarOriginal = current
    if current == "1" then
        state.cvarApplied = true
        state.cvarChanged = false
        return true
    end
    if SetCVarValue("showInGameNavigation", "1") then
        state.cvarApplied = true
        state.cvarChanged = true
        return true
    end
    state.cvarOriginal = nil
    return false
end

-- Catalog builder ------------------------------------------------------------

local DIFFICULTY_ORDER = { 14, 15, 16, 17, 23, 1, 2, 24, 4, 3, 5, 6, 7, 9, 8 }

-- Encounter Journal pseudo instance "Keystone Dungeons" (2 affix/keystone
-- entries, not a playable dungeon). Keep it out of the catalog.
local HIDDEN_JOURNAL_INSTANCES = {
    [1319] = true,
}

local DIFFICULTY_DEFS = {
    { key = "lfr", label = L.WM_DG_DIFF_LFR, ids = { 17, 7, 151 },
      raidOnly = true, fallbackDungeon = nil, fallbackRaid = 17 },
    { key = "normal", label = L.WM_DG_DIFF_NORMAL, ids = { 14, 1, 3, 4, 9, 150, 24, 33 },
      fallbackDungeon = 1, fallbackRaid = 14 },
    { key = "heroic", label = L.WM_DG_DIFF_HEROIC, ids = { 15, 2, 5, 6 },
      fallbackDungeon = 2, fallbackRaid = 15 },
    { key = "mythic", label = L.WM_DG_DIFF_MYTHIC, ids = { 23, 8, 16 },
      fallbackDungeon = 23, fallbackRaid = 16 },
}
local DIFFICULTY_DEF_BY_KEY = {}
local DIFFICULTY_KEY_BY_ID = {}
for _, def in ipairs(DIFFICULTY_DEFS) do
    DIFFICULTY_DEF_BY_KEY[def.key] = def
    for _, id in ipairs(def.ids) do
        DIFFICULTY_KEY_BY_ID[id] = def.key
    end
end

local function QueryInstanceDifficulties(instance)
    local api = C_EncounterJournal and C_EncounterJournal.InstanceHasDifficultyID
    local hasAPI = type(api) == "function"
    local available = {}
    local anyTrue = false
    if hasAPI then
        for _, def in ipairs(DIFFICULTY_DEFS) do
            if not (def.raidOnly and not instance.isRaid) then
                local chosen
                for _, difficultyID in ipairs(def.ids) do
                    local results = CallMulti(api, difficultyID)
                    if results and type(results[2]) == "boolean" then
                        if results[2] == true then
                            anyTrue = true
                            chosen = difficultyID
                            break
                        end
                    elseif results and results[2] then
                        anyTrue = true
                        chosen = difficultyID
                        break
                    end
                end
                if chosen then
                    available[def.key] = chosen
                end
            end
        end
    end
    if not anyTrue then
        for _, def in ipairs(DIFFICULTY_DEFS) do
            if not (def.raidOnly and not instance.isRaid) then
                local fallback = instance.isRaid and def.fallbackRaid or def.fallbackDungeon
                if fallback then
                    available[def.key] = fallback
                end
            end
        end
    end
    return available
end

local function MapTypeValues()
    local mapTypes = Enum and Enum.UIMapType
    local zone = type(mapTypes) == "table" and mapTypes.Zone or 3
    local dungeon = type(mapTypes) == "table" and mapTypes.Dungeon or 4
    return dungeon, zone
end

local function ResolveJournalForMap(mapID)
    local journalID = ReadNumber(Call(EJ_GetInstanceForMap, mapID))
    if journalID and journalID > 0 then
        return journalID
    end
    journalID = ReadNumber(Call(C_EncounterJournal.GetInstanceForGameMap, mapID))
    if journalID and journalID > 0 then
        return journalID
    end
    return nil
end

local function FloorOrder(mapID, mapInfo)
    local groupID = ReadNumber(Call(C_Map.GetMapGroupID, mapID))
    if groupID and groupID > 0 then
        local members = Call(C_Map.GetMapGroupMembersInfo, groupID)
        if type(members) == "table" then
            for _, member in ipairs(members) do
                if type(member) == "table" and ReadNumber(member.mapID) == mapID then
                    local height = ReadNumber(member.relativeHeightIndex)
                    if height then
                        return height * 100000 + mapID
                    end
                end
            end
        end
    end
    return mapID
end

local function ScanMaps()
    local mapInfoByID = {}
    if type(C_Map) ~= "table" then
        return {}, {}, mapInfoByID, {}, {}
    end
    for _, rootID in ipairs({ 946, 947 }) do
        local rootInfo = Call(C_Map.GetMapInfo, rootID)
        if type(rootInfo) == "table" and ReadNumber(rootInfo.mapID) then
            mapInfoByID[rootInfo.mapID] = rootInfo
        end
        local children = Call(C_Map.GetMapChildrenInfo, rootID, nil, true)
        if type(children) == "table" then
            for _, info in ipairs(children) do
                if type(info) == "table" then
                    local mapID = ReadNumber(info.mapID)
                    if mapID and mapID > 0 then
                        mapInfoByID[mapID] = info
                    end
                end
            end
        end
    end

    local floorsByJournal = {}
    local mapsByJournal = {}
    local entrances = {}
    local entranceLists = {}
    local dungeonType, zoneType = MapTypeValues()

    for mapID, info in pairs(mapInfoByID) do
        local journalID = ResolveJournalForMap(mapID)
        if not journalID and info and ReadNumber(info.parentMapID) and info.parentMapID > 0 then
            journalID = ResolveJournalForMap(info.parentMapID)
        end
        if journalID then
            local list = floorsByJournal[journalID]
            if not list then
                list = {}
                floorsByJournal[journalID] = list
            end
            list[#list + 1] = {
                mapID = mapID,
                name = ReadText(info and info.name) or tostring(mapID),
                mapType = info and info.mapType,
                order = FloorOrder(mapID, info),
            }
            local maps = mapsByJournal[journalID]
            if not maps then
                maps = {}
                mapsByJournal[journalID] = maps
            end
            maps[#maps + 1] = mapID
        end

        if info and info.mapType == zoneType then
            local list = Call(C_EncounterJournal.GetDungeonEntrancesForMap, mapID)
            if type(list) == "table" then
                for _, entrance in ipairs(list) do
                    if type(entrance) == "table" then
                        local jid = ReadNumber(entrance.journalInstanceID)
                        local x, y = ReadXY(entrance.position)
                        if jid and jid > 0 and x and y then
                            local entry = {
                                mapID = mapID,
                                x = x,
                                y = y,
                                name = ReadText(entrance.name) or ReadText(info.name) or "",
                            }
                            local list = entranceLists[jid]
                            if not list then
                                list = {}
                                entranceLists[jid] = list
                            end
                            local duplicate = false
                            for _, existing in ipairs(list) do
                                if existing.mapID == mapID
                                    and math.abs(existing.x - x) < 1e-6
                                    and math.abs(existing.y - y) < 1e-6 then
                                    duplicate = true
                                    break
                                end
                            end
                            if not duplicate then
                                list[#list + 1] = entry
                            end
                            if not entrances[jid] then
                                entrances[jid] = entry
                            end
                        end
                    end
                end
            end
        end
    end

    for _, floors in pairs(floorsByJournal) do
        table.sort(floors, function(a, b)
            if a.order ~= b.order then
                return a.order < b.order
            end
            return a.mapID < b.mapID
        end)
    end

    -- Keep the local map-type marker out of the returned floor list.
    if dungeonType then
        for _, floors in pairs(floorsByJournal) do
            for _, floor in ipairs(floors) do
                if floor.mapType == dungeonType then
                    floor.isDungeonMap = true
                end
            end
        end
    end

    return floorsByJournal, entrances, mapInfoByID, mapsByJournal, entranceLists
end

local function CollectBosses(journalID)
    local bosses, byEncounter = {}, {}
    local function walk()
        for index = 1, 200 do
            local results = CallMulti(EJ_GetEncounterInfoByIndex, index, journalID)
            if not results then
                break
            end
            local name = ReadText(results[2])
            local journalEncounterID = ReadNumber(results[4])
            if not journalEncounterID or journalEncounterID <= 0 then
                break
            end
            local dungeonEncounterID = ReadNumber(results[8])
            if not byEncounter[journalEncounterID] then
                local boss = {
                    order = #bosses + 1,
                    name = name or string.format(L.WM_DG_BOSS_FALLBACK_FMT, index),
                    journalEncounterID = journalEncounterID,
                    dungeonEncounterID = dungeonEncounterID,
                }
                byEncounter[journalEncounterID] = boss
                bosses[#bosses + 1] = boss
            elseif dungeonEncounterID and not byEncounter[journalEncounterID].dungeonEncounterID then
                byEncounter[journalEncounterID].dungeonEncounterID = dungeonEncounterID
            end
        end
    end

    walk()
    for _, difficultyID in ipairs(DIFFICULTY_ORDER) do
        if type(EJ_SetDifficulty) == "function" then
            Call(EJ_SetDifficulty, difficultyID)
            walk()
        else
            break
        end
    end
    return bosses
end

local function NormalizeMapCoord(value)
    value = ReadNumber(value)
    if not value then
        return nil
    end
    if value > 1.5 and value <= 100 then
        value = value / 100
    end
    if value < 0 then
        return 0
    elseif value > 1 then
        return 1
    end
    return value
end

local function AppendMapEncounterPin(pins, encounterID, mapX, mapY)
    encounterID = ReadNumber(encounterID)
    local x = NormalizeMapCoord(mapX)
    local y = NormalizeMapCoord(mapY)
    if not encounterID or not x or not y then
        return
    end
    for _, existing in ipairs(pins) do
        if existing.encounterID == encounterID then
            return
        end
    end
    pins[#pins + 1] = { encounterID = encounterID, x = x, y = y }
end

local function CollectMapEncounterPins(mapID)
    local pins = {}
    if not mapID or mapID <= 0 then
        return pins
    end
    if C_EncounterJournal and type(C_EncounterJournal.GetEncountersOnMap) == "function" then
        local list = Call(C_EncounterJournal.GetEncountersOnMap, mapID)
        if type(list) == "table" then
            for _, pin in ipairs(list) do
                if type(pin) == "table" then
                    AppendMapEncounterPin(pins, pin.encounterID, pin.mapX, pin.mapY)
                end
            end
        end
    end
    if #pins == 0 and type(EJ_GetMapEncounter) == "function" then
        for index = 1, 100 do
            local results = CallMulti(EJ_GetMapEncounter, mapID, index, true)
            if not results then
                break
            end
            local x = ReadNumber(results[2])
            local y = ReadNumber(results[3])
            local encounterID = ReadNumber(results[7])
            if not x or not y or not encounterID then
                break
            end
            AppendMapEncounterPin(pins, encounterID, x, y)
        end
    end
    return pins
end

local function FindBossMapPin(pins, boss)
    for _, pin in ipairs(pins) do
        if boss.journalEncounterID and pin.encounterID == boss.journalEncounterID then
            return pin
        end
    end
    for _, pin in ipairs(pins) do
        if boss.dungeonEncounterID and pin.encounterID == boss.dungeonEncounterID then
            return pin
        end
    end
    return nil
end

local function AssignBossPins(instance, pinCache)
    if #(instance.floors or {}) == 0 or #(instance.bosses or {}) == 0 then
        return
    end
    for _, boss in ipairs(instance.bosses) do
        if not boss.pin then
            for _, floor in ipairs(instance.floors) do
                local pins = pinCache[floor.mapID]
                if pins == nil then
                    pins = CollectMapEncounterPins(floor.mapID)
                    pinCache[floor.mapID] = pins
                end
                local matched = FindBossMapPin(pins, boss)
                if matched then
                    boss.pin = {
                        mapID = floor.mapID,
                        x = matched.x,
                        y = matched.y,
                    }
                    break
                end
            end
        end
    end
end

local function MergeImportedData(list, byID, expansionsByTier, maxExpansionTier)
    for journalID, data in pairs(RawData) do
        local jid = ReadNumber(journalID)
        if jid and type(data) == "table" and not HIDDEN_JOURNAL_INSTANCES[jid] then
            local instance = byID[jid]
            if not instance then
                local tierIndex = EXPANSION_ORDER[data.expansion or ""] or 0
                if maxExpansionTier and tierIndex > maxExpansionTier then
                    tierIndex = maxExpansionTier
                end
                if tierIndex > 0 and not expansionsByTier[tierIndex] then
                    expansionsByTier[tierIndex] = {
                        tier = tierIndex,
                        key = tostring(tierIndex),
                        name = LocalizeDataText(data.expansion) or data.expansion or L.WM_DG_UNKNOWN_EXPANSION,
                    }
                end
                local expansionEntry = expansionsByTier[tierIndex]
                instance = {
                    id = jid,
                    name = LocalizeDataText(data.name) or data.name or ("Instance " .. tostring(jid)),
                    expansion = expansionEntry and expansionEntry.name
                        or LocalizeDataText(data.expansion) or data.expansion or L.WM_DG_UNKNOWN_EXPANSION,
                    expansionIndex = tierIndex,
                    expansionKey = tostring(tierIndex),
                    isRaid = data.kind == "raid",
                    areaMapID = nil,
                    gameMapID = ReadNumber(data.instanceID),
                    floors = {},
                    entrance = nil,
                    bosses = {},
                }
                byID[jid] = instance
                list[#list + 1] = instance
            end

            instance.routeData = data
            local floorByMap = {}
            local function AddFloor(mapID, label, order)
                mapID = ReadNumber(mapID)
                if not mapID or mapID <= 0 then
                    return
                end
                local floor = floorByMap[mapID]
                if not floor then
                    floor = {
                        mapID = mapID,
                        name = label or tostring(mapID),
                        order = ReadNumber(order) or mapID,
                    }
                    floorByMap[mapID] = floor
                elseif label and label ~= "" then
                    floor.name = label
                end
            end

            for _, floor in ipairs(instance.floors or {}) do
                AddFloor(floor.mapID, floor.name, floor.order)
            end
            if type(data.maps) == "table" then
                local mapIDs = {}
                for mapID in pairs(data.maps) do
                    if ReadNumber(mapID) then
                        mapIDs[#mapIDs + 1] = ReadNumber(mapID)
                    end
                end
                table.sort(mapIDs)
                for _, mapID in ipairs(mapIDs) do
                    AddFloor(mapID, LocalizeDataText(data.maps[mapID] or data.maps[tostring(mapID)]), nil)
                end
            end
            for _, step in ipairs(type(data.routing) == "table" and data.routing or {}) do
                for _, segment in ipairs(type(step.segments) == "table" and step.segments or {}) do
                    local when = segment.when
                    if type(when) == "table" then
                        local mapID = ReadNumber(when.mapID)
                        if mapID then
                            AddFloor(mapID, nil, nil)
                        end
                    end
                end
            end
            local floors = {}
            for _, floor in pairs(floorByMap) do
                floors[#floors + 1] = floor
            end
            table.sort(floors, function(a, b)
                if a.order ~= b.order then
                    return a.order < b.order
                end
                return a.mapID < b.mapID
            end)
            instance.floors = floors

            if type(data.entrance) == "table" then
                local mapID = ReadNumber(data.entrance.mapID)
                local x = ReadNumber(data.entrance.x)
                local y = ReadNumber(data.entrance.y)
                if mapID and x and y then
                    instance.entrance = {
                        mapID = mapID,
                        x = x,
                        y = y,
                        name = instance.name,
                    }
                    if type(instance.entrances) ~= "table" or #instance.entrances == 0 then
                        instance.entrances = { instance.entrance }
                    end
                end
            end
        end
    end
end

local function MergeBosses(instance, clientBosses)
    local data = instance and instance.routeData
    if not data or type(data.bosses) ~= "table" or #data.bosses == 0 then
        return clientBosses
    end
    local byJournal, byDungeon = {}, {}
    for _, boss in ipairs(clientBosses or {}) do
        if boss.journalEncounterID then
            byJournal[boss.journalEncounterID] = boss
        end
        if boss.dungeonEncounterID then
            byDungeon[boss.dungeonEncounterID] = boss
        end
    end
    local merged, used = {}, {}
    for _, dataBoss in ipairs(data.bosses) do
        if type(dataBoss) == "table" then
            local journalEncounterID = ReadNumber(dataBoss.journalEncounterID)
            local dungeonEncounterID = ReadNumber(dataBoss.dungeonEncounterID)
            local matched = (journalEncounterID and byJournal[journalEncounterID])
                or (dungeonEncounterID and byDungeon[dungeonEncounterID])
            if matched then
                used[matched] = true
            end
            local entry = matched or {}
            entry.order = #merged + 1
            if not entry.name then
                entry.name = LocalizeDataText(dataBoss.name) or dataBoss.name
                    or string.format(L.WM_DG_BOSS_FALLBACK_FMT, #merged + 1)
            end
            entry.journalEncounterID = journalEncounterID or entry.journalEncounterID
            entry.dungeonEncounterID = dungeonEncounterID or entry.dungeonEncounterID
            entry.dungeonEncounterIDs = dataBoss.dungeonEncounterIDs
            entry.aliases = dataBoss.aliases
            entry.soloTip = dataBoss.soloTip
            entry.achievements = dataBoss.achievements
            entry.specialLoot = dataBoss.specialLoot
            entry.data = dataBoss
            merged[#merged + 1] = entry
        end
    end
    for _, clientBoss in ipairs(clientBosses or {}) do
        if not used[clientBoss] then
            clientBoss.order = #merged + 1
            merged[#merged + 1] = clientBoss
        end
    end
    return merged
end

local function ApplyRouteFallbackPins(instance)
    local data = instance and instance.routeData
    if not data then
        return
    end
    local stepsByBoss = {}
    for _, step in ipairs(type(data.routing) == "table" and data.routing or {}) do
        local bossIndex = ReadNumber(step.bossIndex)
        if bossIndex and not stepsByBoss[bossIndex] then
            stepsByBoss[bossIndex] = step
        end
    end
    local singleFloor = instance.floors and #instance.floors == 1 and instance.floors[1].mapID or nil
    local floorKnown = {}
    for _, floor in ipairs(instance.floors or {}) do
        floorKnown[floor.mapID] = true
    end
    local function LastRoutePoint(step)
        if not step or type(step.segments) ~= "table" then
            return nil
        end
        local preferred, secondary
        for segIndex = #step.segments, 1, -1 do
            local segment = step.segments[segIndex]
            if type(segment) == "table" and type(segment.points) == "table" then
                local segMapID = type(segment.when) == "table"
                    and ReadNumber(segment.when.mapID) or nil
                local mapID = segMapID or singleFloor
                if mapID and (segMapID == nil or segMapID == mapID)
                    and (floorKnown[mapID] or segMapID ~= nil) then
                    for pointIndex = #segment.points, 1, -1 do
                        local point = segment.points[pointIndex]
                        if type(point) == "table" then
                            local x = NormalizeMapCoord(point[1])
                            local y = NormalizeMapCoord(point[2])
                            if x and y then
                                local kind = tostring(segment.kind or "path")
                                local candidate = { mapID = mapID, x = x, y = y }
                                if (kind == "path" or kind == "") and #segment.points >= 2 then
                                    if not preferred then
                                        preferred = candidate
                                    end
                                elseif not secondary then
                                    secondary = candidate
                                end
                                break
                            end
                        end
                    end
                end
            end
        end
        return preferred or secondary
    end
    for index, boss in ipairs(instance.bosses or {}) do
        if not boss.pin then
            local found = LastRoutePoint(stepsByBoss[index])
            if found then
                boss.pin = {
                    mapID = found.mapID,
                    x = found.x,
                    y = found.y,
                }
            end
        end
    end
end

local function SortCatalog(list, expansions)
    table.sort(list, function(a, b)
        if a.expansionIndex ~= b.expansionIndex then
            return a.expansionIndex > b.expansionIndex
        end
        if a.isRaid ~= b.isRaid then
            return a.isRaid == false
        end
        local an, bn = string.lower(a.name or ""), string.lower(b.name or "")
        if an ~= bn then
            return an < bn
        end
        return a.id < b.id
    end)
    table.sort(expansions, function(a, b)
        if a.tier ~= b.tier then
            return a.tier > b.tier
        end
        return a.name < b.name
    end)
end

local function EnsureJournalLoaded()
    if type(EJ_GetNumTiers) == "function" and type(EJ_SelectTier) == "function"
        and type(EJ_GetInstanceByIndex) == "function" then
        return true
    end
    local addOns = rawget(_G, "C_AddOns")
    local isLoaded = addOns and type(addOns.IsAddOnLoaded) == "function" and addOns.IsAddOnLoaded
        or rawget(_G, "IsAddOnLoaded")
    local loadAddOn = addOns and type(addOns.LoadAddOn) == "function" and addOns.LoadAddOn
        or rawget(_G, "UIParentLoadAddOn") or rawget(_G, "LoadAddOn")
    if type(isLoaded) == "function" and type(loadAddOn) == "function" then
        local okLoaded, loaded = pcall(isLoaded, "Blizzard_EncounterJournal")
        if okLoaded and not loaded then
            pcall(loadAddOn, "Blizzard_EncounterJournal")
        end
    end
    return type(EJ_GetNumTiers) == "function" and type(EJ_SelectTier) == "function"
        and type(EJ_GetInstanceByIndex) == "function"
end

local function BuildCatalog()
    EnsureJournalLoaded()
    local list, byID = {}, {}
    local expansionsByTier = {}
    local floorsByJournal, entrances, entranceLists = {}, {}, {}
    local previousTier = ReadNumber(Call(EJ_GetCurrentTier))
    local previousInstance = ReadNumber(Call(EJ_GetSelectedInstance))
    local previousDifficulty = ReadNumber(Call(EJ_GetDifficulty))

    if type(C_Map) == "table" then
        local _, _, _, _, scannedEntrances
        floorsByJournal, entrances, _, _, scannedEntrances = ScanMaps()
        entranceLists = scannedEntrances or {}
    end

    local numTiers = ReadNumber(Call(EJ_GetNumTiers)) or 0
    if numTiers > 360 then
        numTiers = 360
    end
    local maxExpansionTier = nil
    local expansionLevel = ReadNumber(Call(GetExpansionLevel))
    if expansionLevel and expansionLevel >= 0 then
        maxExpansionTier = math.floor(expansionLevel) + 1
    end
    if not maxExpansionTier then
        local maxLevel = ReadNumber(Call(GetMaximumExpansionLevel))
        if maxLevel and maxLevel >= 0 then
            maxExpansionTier = math.floor(maxLevel) + 1
        end
    end
    for tier = 1, numTiers do
        local tierName = ReadText(Call(EJ_GetTierInfo, tier)) or L.WM_DG_UNKNOWN_EXPANSION
        local effectiveTier = tier
        if maxExpansionTier and tier > maxExpansionTier then
            effectiveTier = maxExpansionTier
        end
        local effectiveName = expansionsByTier[effectiveTier] and expansionsByTier[effectiveTier].name
            or tierName
        local changed = Call(EJ_SelectTier, tier)
        if changed ~= false then
            local raidFlags = { false, true }
            for _, isRaid in ipairs(raidFlags) do
                for index = 1, 300 do
                    local results = CallMulti(EJ_GetInstanceByIndex, index, isRaid)
                    if not results then
                        break
                    end
                    local journalID = ReadNumber(results[2])
                    if not journalID or journalID <= 0 then
                        break
                    end
                    if not byID[journalID] and not HIDDEN_JOURNAL_INSTANCES[journalID] then
                        local name = ReadText(results[3]) or ("Instance " .. tostring(journalID))
                        local bgImage = ReadMediaID(results[5])
                        local buttonImage = ReadMediaID(results[6])
                        local loreImage = ReadMediaID(results[7])
                        local buttonImage2 = ReadMediaID(results[8])
                        local areaMapID = ReadNumber(results[9])
                        local gameMapID = ReadNumber(results[12])
                        local raidFlag = results[14] == true or isRaid == true
                        local instance = {
                            id = journalID,
                            name = name,
                            expansion = effectiveName,
                            expansionIndex = effectiveTier,
                            expansionKey = tostring(effectiveTier),
                            isRaid = raidFlag,
                            areaMapID = areaMapID and areaMapID > 0 and areaMapID or nil,
                            gameMapID = gameMapID and gameMapID > 0 and gameMapID or nil,
                            bgImage = bgImage,
                            buttonImage = buttonImage,
                            loreImage = loreImage,
                            buttonImage2 = buttonImage2,
                            floors = floorsByJournal[journalID] or {},
                            entrance = entrances[journalID],
                            entrances = entranceLists[journalID] or {},
                            bosses = {},
                        }
                        byID[journalID] = instance
                        list[#list + 1] = instance
                    end
                end
            end
            if not expansionsByTier[effectiveTier] then
                expansionsByTier[effectiveTier] = {
                    tier = effectiveTier,
                    key = tostring(effectiveTier),
                    name = effectiveName,
                }
            end
        end
    end

    if previousTier then
        Call(EJ_SelectTier, previousTier)
    end

    MergeImportedData(list, byID, expansionsByTier, maxExpansionTier)
    if maxExpansionTier then
        for tier in pairs(expansionsByTier) do
            if tier > maxExpansionTier then
                expansionsByTier[tier] = nil
            end
        end
    end

    local pinCache = {}
    for _, instance in ipairs(list) do
        if #(instance.floors or {}) == 0 then
            local candidate = instance.areaMapID
            if candidate then
                local info = Call(C_Map.GetMapInfo, candidate)
                if type(info) == "table" then
                    instance.floors[1] = {
                        mapID = candidate,
                        name = ReadText(info.name) or instance.name,
                        order = candidate,
                        isDungeonMap = true,
                    }
                end
            end
        end
        if type(EJ_SelectInstance) == "function" then
            pcall(EJ_SelectInstance, instance.id)
        end
        instance.difficultyIDs = QueryInstanceDifficulties(instance)
        local clientBosses = CollectBosses(instance.id)
        instance.bosses = MergeBosses(instance, clientBosses)
        AssignBossPins(instance, pinCache)
        ApplyRouteFallbackPins(instance)
    end

    if previousDifficulty and type(EJ_SetDifficulty) == "function" then
        Call(EJ_SetDifficulty, previousDifficulty)
    end
    if previousInstance and type(EJ_SelectInstance) == "function" then
        pcall(EJ_SelectInstance, previousInstance)
    end

    local expansions = {}
    for _, expansion in pairs(expansionsByTier) do
        expansions[#expansions + 1] = expansion
    end
    SortCatalog(list, expansions)

    state.catalog = list
    state.byID = byID
    state.expansions = expansions
    state.floorInstanceCache = nil
    return list, byID
end

function Dungeon:EnsureCatalog()
    if state.catalog then
        return state.catalog, state.byID
    end
    if state.building then
        return state.catalog or {}, state.byID or {}
    end
    state.building = true
    local ok, list, byID = pcall(BuildCatalog)
    state.building = false
    if not ok then
        state.catalog = {}
        state.byID = {}
        state.expansions = {}
        if ns.ErrorLog and type(ns.ErrorLog.Add) == "function" then
            pcall(ns.ErrorLog.Add, ns.ErrorLog, "dungeon:catalog", tostring(list))
        end
        return state.catalog, state.byID
    end
    return state.catalog, state.byID
end

function Dungeon:ResetCatalog()
    state.catalog = nil
    state.byID = {}
    state.expansions = {}
    state.lootCache = {}
    state.lootCacheCount = 0
    state.globalLoot = nil
    state.bossMedia = {}
    state.entranceMarkerCache = {}
    state.lastLockoutRequest = nil
    state.floorInstanceCache = nil
    state.collectionStatsCache = {}
end

function Dungeon:GetInstances()
    return self:EnsureCatalog()
end

function Dungeon:GetExpansions()
    self:EnsureCatalog()
    return state.expansions
end

function Dungeon:GetInstance(instanceID)
    self:EnsureCatalog()
    instanceID = ReadNumber(instanceID)
    return instanceID and state.byID[instanceID] or nil
end

local EMPTY_MEDIA = {}

function Dungeon:GetInstanceMedia(instance)
    if type(instance) ~= "table" then
        return EMPTY_MEDIA
    end
    if instance._mediaQueried then
        return instance.media or EMPTY_MEDIA
    end
    instance._mediaQueried = true
    local media
    if instance.buttonImage or instance.bgImage or instance.loreImage
        or instance.buttonImage2 then
        media = {
            button = instance.buttonImage,
            background = instance.bgImage,
            lore = instance.loreImage,
            button2 = instance.buttonImage2,
        }
    elseif type(EJ_GetInstanceInfo) == "function" then
        local results = CallMulti(EJ_GetInstanceInfo, instance.id)
        if results then
            -- EJ_GetInstanceInfo: name, description, bgImage, buttonImage1,
            -- loreImage, buttonImage2, dungeonAreaMapID, link, ...
            local background = ReadMediaID(results[4])
            local button = ReadMediaID(results[5])
            local lore = ReadMediaID(results[6])
            local button2 = ReadMediaID(results[7])
            if background or button or lore or button2 then
                media = {
                    button = button,
                    background = background,
                    lore = lore,
                    button2 = button2,
                }
                instance.bgImage = background
                instance.buttonImage = button
                instance.loreImage = lore
                instance.buttonImage2 = button2
            end
        end
    end
    instance.media = media or false
    return media or EMPTY_MEDIA
end

function Dungeon:GetBossMedia(boss)
    if type(boss) ~= "table" then
        return nil
    end
    if boss.media ~= nil then
        return boss.media or nil
    end
    local encounterID = ReadNumber(boss.journalEncounterID)
    if not encounterID or encounterID <= 0 then
        boss.media = false
        return nil
    end
    state.bossMedia = state.bossMedia or {}
    local cached = state.bossMedia[encounterID]
    if cached == nil then
        local media
        if type(EJ_GetCreatureInfo) == "function" then
            local results = CallMulti(EJ_GetCreatureInfo, 1, encounterID)
            if results then
                -- EJ_GetCreatureInfo: id, name, description, displayInfo,
                -- iconImage, uiModelSceneID.
                local creatureName = ReadText(results[3])
                local description = ReadText(results[4])
                local displayInfo = ReadMediaID(results[5])
                local iconImage = ReadMediaID(results[6])
                local modelSceneID = ReadMediaID(results[7])
                if iconImage or displayInfo or description then
                    media = {
                        icon = iconImage,
                        displayInfo = displayInfo,
                        uiModelSceneID = modelSceneID,
                        description = description,
                        name = creatureName,
                    }
                end
            end
        end
        cached = media or false
        state.bossMedia[encounterID] = cached
    end
    boss.media = cached
    return cached or nil
end

local function MapParentID(mapID)
    mapID = ReadNumber(mapID)
    if not mapID or mapID <= 0 or not C_Map or type(C_Map.GetMapInfo) ~= "function" then
        return nil
    end
    local info = Call(C_Map.GetMapInfo, mapID)
    local parent = type(info) == "table" and ReadNumber(info.parentMapID) or nil
    if parent and parent > 0 then
        return parent
    end
    return nil
end

local function IsAncestorMap(mapID, ancestorID)
    if mapID == ancestorID then
        return true
    end
    local current = mapID
    local seen = {}
    for _ = 1, 10 do
        current = MapParentID(current)
        if not current or seen[current] then
            return false
        end
        if current == ancestorID then
            return true
        end
        seen[current] = true
    end
    return false
end

local function ProjectEntranceToMap(sourceMapID, x, y, targetMapID)
    if not (C_Map and type(C_Map.GetWorldPosFromMapPos) == "function"
        and type(C_Map.GetMapPosFromWorldPos) == "function") then
        return nil
    end
    local vector
    if type(CreateVector2D) == "function" then
        local ok, built = pcall(CreateVector2D, x, y)
        if ok then
            vector = built
        end
    end
    if not vector then
        vector = { x = x, y = y, GetXY = function(self) return self.x, self.y end }
    end
    local okWorld, continentID, worldPos = pcall(C_Map.GetWorldPosFromMapPos, sourceMapID, vector)
    if not okWorld or not continentID or not worldPos then
        return nil
    end
    local okPos, uiMapID, mapPos = pcall(C_Map.GetMapPosFromWorldPos, continentID, worldPos, targetMapID)
    if not okPos or not mapPos then
        return nil
    end
    local returnedMapID = ReadNumber(uiMapID)
    if returnedMapID and returnedMapID ~= targetMapID then
        return nil
    end
    local px, py = ReadXY(mapPos)
    if not px or not py or px < -0.02 or px > 1.02 or py < -0.02 or py > 1.02 then
        return nil
    end
    return math.max(0, math.min(1, px)), math.max(0, math.min(1, py))
end

function Dungeon:GetEntranceMarkersForMap(targetMapID)
    targetMapID = ReadNumber(targetMapID)
    if not targetMapID or targetMapID <= 0 then
        return {}
    end
    self:EnsureCatalog()
    state.entranceMarkerCache = state.entranceMarkerCache or {}
    local cached = state.entranceMarkerCache[targetMapID]
    if cached then
        return cached
    end
    local markers = {}
    for _, instance in ipairs(state.catalog or {}) do
        local entranceList = type(instance.entrances) == "table" and #instance.entrances > 0
            and instance.entrances or nil
        if not entranceList and type(instance.entrance) == "table" then
            entranceList = { instance.entrance }
        end
        for entranceIndex, entrance in ipairs(entranceList or {}) do
            local sourceMapID = ReadNumber(entrance.mapID)
            local x = ReadNumber(entrance.x)
            local y = ReadNumber(entrance.y)
            if sourceMapID and sourceMapID > 0 and x and y then
                local px, py
                if sourceMapID == targetMapID then
                    px, py = x, y
                elseif IsAncestorMap(sourceMapID, targetMapID) then
                    px, py = ProjectEntranceToMap(sourceMapID, x, y, targetMapID)
                end
                if px and py then
                    markers[#markers + 1] = {
                        instanceID = instance.id,
                        instance = instance,
                        entranceIndex = entranceIndex,
                        entrance = entrance,
                        name = (type(entrance.name) == "string" and entrance.name ~= "")
                            and entrance.name or instance.name or tostring(instance.id),
                        isRaid = instance.isRaid == true,
                        kind = instance.kind or (instance.isRaid and "raid" or "dungeon"),
                        expansionKey = instance.expansionKey,
                        sourceMapID = sourceMapID,
                        sourceX = x,
                        sourceY = y,
                        x = px,
                        y = py,
                    }
                end
            end
        end
    end
    state.entranceMarkerCache[targetMapID] = markers
    return markers
end

function Dungeon:FindInstanceByName(name)
    if type(name) ~= "string" or name == "" then
        return nil
    end
    self:EnsureCatalog()
    local lowerName = string.lower(name)
    for _, instance in ipairs(state.catalog or {}) do
        if type(instance.name) == "string" and string.lower(instance.name) == lowerName then
            return instance
        end
    end
    return nil
end

function Dungeon:GetRouteData(instance)
    if type(instance) ~= "table" then
        return nil
    end
    if type(instance.routeData) == "table" then
        return instance.routeData
    end
    return RawData[instance.id]
end

function Dungeon:GetRouteVariants(instance, difficultyKey)
    local data = self:GetRouteData(instance)
    local variants = {
        { value = "full", text = L.WM_DG_ROUTE_FULL },
    }
    if not data then
        return variants
    end
    local allowSkip = difficultyKey == nil or difficultyKey ~= "lfr"
    local allowLfr = difficultyKey == nil or difficultyKey == "lfr"
    if allowSkip and type(data.skipRoute) == "table" and #data.skipRoute > 0 then
        local label = L.WM_DG_ROUTE_SKIP
        if type(data.skipToBoss) == "string" and data.skipToBoss ~= "" then
            label = label .. " · " .. (LocalizeDataText(data.skipToBoss) or data.skipToBoss)
        end
        variants[#variants + 1] = { value = "skip", text = label }
    end
    if allowLfr and type(data.lfrWings) == "table" then
        local wingIDs = {}
        for wingID, wing in pairs(data.lfrWings) do
            if type(wing) == "table" then
                wingIDs[#wingIDs + 1] = wingID
            end
        end
        table.sort(wingIDs, function(a, b)
            local na = ReadNumber(a) or 0
            local nb = ReadNumber(b) or 0
            if na ~= nb then
                return na < nb
            end
            return tostring(a) < tostring(b)
        end)
        for _, wingID in ipairs(wingIDs) do
            local wing = data.lfrWings[wingID]
            local wingName = LocalizeDataText(wing.name) or wing.name or tostring(wingID)
            variants[#variants + 1] = {
                value = "lfr:" .. tostring(wingID),
                text = wingName,
            }
        end
    end
    return variants
end

function Dungeon:GetActiveRouting(instance, variantKey)
    local data = self:GetRouteData(instance)
    if not data then
        return {}
    end
    if variantKey == "skip" and type(data.skipRoute) == "table" then
        return data.skipRoute
    end
    if type(variantKey) == "string" then
        local wingID = variantKey:match("^lfr:(.+)$")
        if wingID then
            local wing = type(data.lfrWings) == "table" and data.lfrWings[wingID]
            if type(wing) == "table" and type(wing.routing) == "table" then
                return wing.routing
            end
        end
    end
    return type(data.routing) == "table" and data.routing or {}
end

function Dungeon:GetVariantBossIndexes(instance, variantKey)
    local result, seen = {}, {}
    local function add(index)
        index = ReadNumber(index)
        if index and index > 0 and not seen[index] then
            seen[index] = true
            result[#result + 1] = index
        end
    end
    if type(instance) == "table" and (variantKey == nil or variantKey == "full") then
        for index = 1, #(instance.bosses or {}) do
            add(index)
        end
        return result
    end
    local data = self:GetRouteData(instance)
    if variantKey == "skip" and data and type(data.skipRoute) == "table" then
        for _, step in ipairs(data.skipRoute) do
            if type(step) == "table" then
                add(step.bossIndex)
            end
        end
        if #result == 0 then
            for index = 1, #(instance.bosses or {}) do
                add(index)
            end
        end
        return result
    end
    if type(variantKey) == "string" then
        local wingID = variantKey:match("^lfr:(.+)$")
        local wing = wingID and data and data.lfrWings and data.lfrWings[wingID]
        if type(wing) == "table" then
            if type(wing.bosses) == "table" then
                for _, bossIndex in ipairs(wing.bosses) do
                    add(bossIndex)
                end
            end
            if #result == 0 and type(wing.routing) == "table" then
                for _, step in ipairs(wing.routing) do
                    if type(step) == "table" then
                        add(step.bossIndex)
                    end
                end
            end
            if #result > 0 then
                return result
            end
        end
    end
    for index = 1, #(instance.bosses or {}) do
        add(index)
    end
    return result
end

function Dungeon:GetStepForBoss(instance, bossIndex, variantKey)
    bossIndex = ReadNumber(bossIndex)
    if not bossIndex then
        return nil
    end
    local routing = self:GetActiveRouting(instance, variantKey)
    for _, step in ipairs(routing) do
        if type(step) == "table" and ReadNumber(step.bossIndex) == bossIndex then
            return step
        end
    end
    return nil
end

function Dungeon:GetStepMapID(instance, bossIndex, variantKey)
    local step = self:GetStepForBoss(instance, bossIndex, variantKey)
    if not step or type(step.segments) ~= "table" then
        return nil
    end
    local first
    for _, segment in ipairs(step.segments) do
        if type(segment) == "table" and type(segment.when) == "table" then
            local mapID = ReadNumber(segment.when.mapID)
            if mapID and mapID > 0 then
                if not first then
                    first = mapID
                end
                if type(segment.points) == "table" and #segment.points > 0 then
                    return mapID
                end
            end
        end
    end
    return first
end

function Dungeon:GetStepNote(instance, bossIndex, floorMapID, variantKey)
    local data = self:GetRouteData(instance)
    if not data then
        return nil
    end
    local step = self:GetStepForBoss(instance, bossIndex, variantKey)
    local lines = {}
    if step then
        local note, minNote
        for _, segment in ipairs(type(step.segments) == "table" and step.segments or {}) do
            if type(segment) == "table" and type(segment.note) == "string" and segment.note ~= "" then
                local when = segment.when
                local mapID = type(when) == "table" and ReadNumber(when.mapID) or nil
                if not floorMapID or not mapID or mapID == floorMapID then
                    note = segment.note
                    minNote = segment.minNote
                    break
                end
            end
        end
        if not note then
            for _, segment in ipairs(type(step.segments) == "table" and step.segments or {}) do
                if type(segment) == "table" and type(segment.note) == "string" and segment.note ~= "" then
                    note = segment.note
                    minNote = segment.minNote
                    break
                end
            end
        end
        note = note or step.note or minNote
        if note then
            lines[#lines + 1] = LocalizeDataText(note)
        elseif step.optional then
            lines[#lines + 1] = LocalizeDataText("Optional boss")
        end
        local tip = step.soloTip
        if type(tip) == "string" and tip ~= "" and tip ~= note then
            lines[#lines + 1] = LocalizeDataText(tip)
        end
    end
    if #lines == 0 and (variantKey == nil or variantKey == "full")
        and type(data.exitNote) == "string" and data.exitNote ~= "" then
        lines[1] = LocalizeDataText(data.exitNote)
    end
    if #lines == 0 then
        return nil
    end
    return table.concat(lines, "\n")
end

function Dungeon:IsBossOptional(instance, bossIndex, variantKey)
    local step = self:GetStepForBoss(instance, bossIndex, variantKey)
    return step and step.optional and true or false
end

function Dungeon:GetInstancesForFloorMap(mapID)
    mapID = ReadNumber(mapID)
    if not mapID or mapID <= 0 then
        return {}
    end
    mapID = math.floor(mapID)
    self:EnsureCatalog()
    if not state.floorInstanceCache then
        local cache = {}
        for _, instance in ipairs(state.catalog or {}) do
            for _, floor in ipairs(instance.floors or {}) do
                local floorMapID = ReadNumber(floor.mapID)
                if floorMapID and floorMapID > 0 and floorMapID == math.floor(floorMapID) then
                    local list = cache[floorMapID]
                    if not list then
                        list = {}
                        cache[floorMapID] = list
                    end
                    list[#list + 1] = instance
                end
            end
        end
        state.floorInstanceCache = cache
    end
    return state.floorInstanceCache[mapID] or {}
end

function Dungeon:GetFloorRouteSegments(instance, variantKey, floorMapID)
    local segments = {}
    if type(instance) ~= "table" then
        return segments
    end
    floorMapID = ReadNumber(floorMapID)
    local routing = self:GetActiveRouting(instance, variantKey)
    local floors = instance.floors or {}
    local primaryFloor = floors[1] and ReadNumber(floors[1].mapID) or nil
    for _, step in ipairs(routing or {}) do
        if type(step) == "table" and type(step.segments) == "table" then
            for _, segment in ipairs(step.segments) do
                if type(segment) == "table" and type(segment.points) == "table" then
                    local when = segment.when
                    local segMapID = type(when) == "table" and ReadNumber(when.mapID) or nil
                    local show
                    if segMapID then
                        show = floorMapID ~= nil and math.floor(segMapID) == math.floor(floorMapID)
                    else
                        show = #floors <= 1 or floorMapID == primaryFloor
                    end
                    if show then
                        local points = {}
                        for pointIndex = 1, #segment.points do
                            local point = segment.points[pointIndex]
                            if type(point) == "table" then
                                local px, py = ReadNumber(point[1]), ReadNumber(point[2])
                                if px and py then
                                    points[#points + 1] = {
                                        math.max(0, math.min(1, px)),
                                        math.max(0, math.min(1, py)),
                                    }
                                end
                            end
                        end
                        if #points >= 2 then
                            segments[#segments + 1] = {
                                step = step,
                                bossIndex = ReadNumber(step.bossIndex),
                                points = points,
                                note = LocalizeDataText(segment.note or step.note),
                                minNote = LocalizeDataText(segment.minNote)
                                    or LocalizeDataText(step.minNote),
                                kind = segment.kind,
                                optional = step.optional == true,
                            }
                        end
                    end
                end
            end
        end
    end
    return segments
end

-- Saved data and progress ----------------------------------------------------

local function EnsureData(module)
    if type(module) ~= "table" then
        return nil
    end
    local db = module.db
    if type(db) ~= "table" then
        return nil
    end
    if type(db.data) ~= "table" then
        db.data = {}
    end
    local data = db.data
    if type(data.progress) ~= "table" then
        data.progress = {}
    end
    return data
end

local function CurrentCharacterKey()
    if WarbandMateAPI and type(WarbandMateAPI.GetCurrentCharacterKey) == "function" then
        local key = Call(WarbandMateAPI.GetCurrentCharacterKey, WarbandMateAPI)
        if type(key) == "string" and key ~= "" then
            return key
        end
    end
    return "default"
end

local function GetCharacterProgress(module)
    local data = EnsureData(module)
    if not data then
        return nil, nil
    end
    local key = CurrentCharacterKey()
    if type(data.progress[key]) ~= "table" then
        data.progress[key] = {}
    end
    return data, data.progress[key]
end

local function GetViewState(module)
    local data = EnsureData(module)
    if not data then
        return nil
    end
    if type(data.viewByCharacter) ~= "table" then
        data.viewByCharacter = {}
    end
    local key = CurrentCharacterKey()
    local view = data.viewByCharacter[key]
    if type(view) ~= "table" then
        view = {}
        -- Migrate the legacy account-wide view state once into the first character.
        if next(data.viewByCharacter) == nil
            and (data.selectedInstance ~= nil or type(data.difficultyByInstance) == "table") then
            view.selectedInstance = ReadNumber(data.selectedInstance)
            if type(data.difficultyByInstance) == "table" then
                view.difficultyByInstance = {}
                for instanceID, difficultyKey in pairs(data.difficultyByInstance) do
                    view.difficultyByInstance[instanceID] = difficultyKey
                end
            end
            data.selectedInstance = nil
            data.difficultyByInstance = nil
        end
        data.viewByCharacter[key] = view
    end
    return view
end

function Dungeon:GetSelectedBossIndex(module, instance)
    if type(instance) ~= "table" then
        return nil
    end
    local view = GetViewState(module)
    if not view or type(view.selectedBossByInstance) ~= "table" then
        return nil
    end
    local index = ReadNumber(view.selectedBossByInstance[tostring(instance.id)])
    if index and index >= 1 and index <= #(instance.bosses or {}) then
        return index
    end
    return nil
end

function Dungeon:SetSelectedBossIndex(module, instance, bossIndex)
    if type(instance) ~= "table" then
        return false
    end
    local view = GetViewState(module)
    if not view then
        return false
    end
    if type(view.selectedBossByInstance) ~= "table" then
        view.selectedBossByInstance = {}
    end
    local key = tostring(instance.id)
    bossIndex = ReadNumber(bossIndex)
    if bossIndex and bossIndex >= 1 and bossIndex <= #(instance.bosses or {}) then
        view.selectedBossByInstance[key] = bossIndex
    else
        view.selectedBossByInstance[key] = nil
    end
    return true
end

function Dungeon:GetScope()
    return "character"
end

function Dungeon:GetSelectedInstance(module)
    local list = self:EnsureCatalog()
    local view = GetViewState(module)
    if view then
        local selectedID = ReadNumber(view.selectedInstance)
        if selectedID and state.byID[selectedID] then
            return state.byID[selectedID]
        end
    end
    for _, instance in ipairs(list) do
        if #(instance.bosses or {}) > 0 then
            return instance
        end
    end
    return list[1]
end

function Dungeon:SetSelectedInstance(module, instanceID)
    instanceID = ReadNumber(instanceID)
    if not instanceID or not self:GetInstance(instanceID) then
        return false
    end
    local view = GetViewState(module)
    if view then
        view.selectedInstance = instanceID
    end
    return true
end

local function EnsureProgressEntry(module, instance, create)
    if type(instance) ~= "table" then
        return nil
    end
    local _, store = GetCharacterProgress(module)
    if not store then
        return nil
    end
    local key = tostring(instance.id)
    local entry = store[key]
    if type(entry) ~= "table" and create then
        entry = {
            defeated = {},
            focus = 1,
            updatedAt = Now(),
        }
        store[key] = entry
    end
    if type(entry) == "table" and type(entry.defeated) ~= "table" then
        entry.defeated = {}
    end
    return entry
end

local function BossKey(boss)
    if not boss then
        return nil
    end
    return boss.progressKey
end

local function PrepareBossKeys(instance)
    if type(instance) ~= "table" or type(instance.bosses) ~= "table" then
        return
    end
    for index, boss in ipairs(instance.bosses) do
        if not boss.progressKey then
            if boss.dungeonEncounterID then
                boss.progressKey = "d:" .. tostring(boss.dungeonEncounterID)
            else
                boss.progressKey = "j:" .. tostring(boss.journalEncounterID or index)
            end
        end
    end
end

local function NormalizeName(text)
    if type(text) ~= "string" then
        return ""
    end
    return string.lower((text:gsub("^%s+", ""):gsub("%s+$", "")))
end

local function ReadSavedLockouts()
    local count = ReadNumber(Call(GetNumSavedInstances)) or 0
    local out = {}
    for index = 1, math.min(count, 200) do
        local results = CallMulti(GetSavedInstanceInfo, index)
        if results then
            local entry = {
                name = ReadText(results[2]) or "",
                lockoutId = ReadNumber(results[3]),
                reset = ReadNumber(results[4]) or 0,
                difficultyId = ReadNumber(results[5]),
                locked = results[6] == true,
                extended = results[7] == true,
                instanceIDMostSig = ReadNumber(results[8]),
                isRaid = results[9] == true,
                maxPlayers = ReadNumber(results[10]),
                difficultyName = ReadText(results[11]),
                numEncounters = ReadNumber(results[12]) or 0,
                encounterProgress = ReadNumber(results[13]) or 0,
                extendDisabled = results[14] == true,
                instanceId = ReadNumber(results[15]),
                link = ReadText(Call(GetSavedInstanceChatLink, index)),
                encounters = {},
            }
            if type(GetSavedInstanceEncounterInfo) == "function" and entry.numEncounters > 0 then
                for encounterIndex = 1, math.min(entry.numEncounters, 100) do
                    local er = CallMulti(GetSavedInstanceEncounterInfo, index, encounterIndex)
                    if er then
                        local savedName = ReadText(er[2]) or ""
                        entry.encounters[#entry.encounters + 1] = {
                            name = savedName,
                            icon = ReadNumber(er[3]),
                            killed = er[4] == true,
                        }
                    end
                end
            end
            out[#out + 1] = entry
        end
    end
    return out
end

local function MatchesSavedInstance(instance, entry)
    if entry.instanceId and entry.instanceId > 0 and entry.instanceId == instance.id then
        return true
    end
    if entry.instanceIDMostSig and entry.instanceIDMostSig > 0
        and entry.instanceIDMostSig == instance.id then
        return true
    end
    local instanceName = NormalizeName(instance.name)
    return instanceName ~= "" and instanceName == NormalizeName(entry.name)
end

function Dungeon:GetDifficultyOptions(instance)
    local options = {}
    if type(instance) ~= "table" then
        return options
    end
    local diffs = instance.difficultyIDs
    if type(diffs) ~= "table" then
        diffs = {}
        for _, def in ipairs(DIFFICULTY_DEFS) do
            if not (def.raidOnly and not instance.isRaid) then
                local id = instance.isRaid and def.fallbackRaid or def.fallbackDungeon
                if id then
                    diffs[def.key] = id
                end
            end
        end
    end
    for _, def in ipairs(DIFFICULTY_DEFS) do
        local difficultyID = ReadNumber(diffs[def.key])
        if difficultyID and not (def.raidOnly and not instance.isRaid) then
            options[#options + 1] = {
                key = def.key,
                label = def.label,
                difficultyID = difficultyID,
                raidOnly = def.raidOnly and true or false,
            }
        end
    end
    return options
end

function Dungeon:GetDifficultyOption(instance, difficultyKey)
    local options = self:GetDifficultyOptions(instance)
    if type(difficultyKey) == "string" then
        for _, option in ipairs(options) do
            if option.key == difficultyKey then
                return option
            end
        end
    end
    return options[#options]
end

function Dungeon:GetSelectedDifficultyKey(module, instance)
    local options = self:GetDifficultyOptions(instance)
    if #options == 0 then
        return nil
    end
    local view = GetViewState(module)
    local selected
    if view and type(view.difficultyByInstance) == "table" then
        selected = view.difficultyByInstance[tostring(instance.id)]
    end
    for _, option in ipairs(options) do
        if option.key == selected then
            return option.key
        end
    end
    return options[#options].key
end

function Dungeon:SetSelectedDifficulty(module, instance, difficultyKey)
    if type(instance) ~= "table" then
        return false
    end
    local found = false
    for _, option in ipairs(self:GetDifficultyOptions(instance)) do
        if option.key == difficultyKey then
            found = true
            break
        end
    end
    if not found then
        return false
    end
    local view = GetViewState(module)
    if view then
        if type(view.difficultyByInstance) ~= "table" then
            view.difficultyByInstance = {}
        end
        view.difficultyByInstance[tostring(instance.id)] = difficultyKey
    end
    return true
end

-- Official lockout cadence for a difficulty: normal dungeons have no lockout,
-- heroic dungeons reset daily, Mythic dungeons and all raid difficulties
-- (including LFR) reset weekly; unknown legacy modes use the fallback once rule.
function Dungeon:GetDifficultyCDRule(instance, difficultyKey)
    if type(instance) ~= "table" then
        return "none"
    end
    if instance.isRaid then
        return "weekly"
    end
    if difficultyKey == "normal" then
        return "none"
    elseif difficultyKey == "heroic" then
        return "daily"
    elseif difficultyKey == "mythic" then
        return "weekly"
    elseif difficultyKey == "lfr" then
        return "weekly"
    end
    return "once"
end

function Dungeon:GetDifficultyRuleLabel(instance, difficultyKey)
    local rule = self:GetDifficultyCDRule(instance, difficultyKey)
    if rule == "none" then
        return L.WM_DG_CD_RULE_NONE
    elseif rule == "daily" then
        return L.WM_DG_CD_RULE_DAILY
    elseif rule == "weekly" then
        return L.WM_DG_CD_RULE_WEEKLY
    elseif rule == "once" then
        return L.WM_DG_CD_RULE_ONCE
    end
    return L.WM_DG_CD_RULE_NONE
end

function Dungeon:IsSyncGameDifficulty(module)
    local data = EnsureData(module)
    return data and data.syncGameDifficulty == true or false
end

function Dungeon:SetSyncGameDifficulty(module, enabled)
    local data = EnsureData(module)
    if data then
        data.syncGameDifficulty = enabled and true or false
    end
    return true
end

function Dungeon:ApplyGameDifficulty(ctx, instance, option)
    if type(instance) ~= "table" or type(option) ~= "table" then
        return false, L.WM_DG_SYNC_FAILED
    end
    if type(InCombatLockdown) == "function" then
        local okCombat, inCombat = pcall(InCombatLockdown)
        if okCombat and inCombat then
            return false, L.WM_DG_SYNC_BLOCKED_COMBAT
        end
    end
    if type(CanChangePlayerDifficulty) == "function" then
        local results = CallMulti(CanChangePlayerDifficulty)
        if not results then
            return false, L.WM_DG_SYNC_BLOCKED
        end
        if results[2] == false then
            return false, L.WM_DG_SYNC_BLOCKED
        end
        if results[3] == false then
            return false, L.WM_DG_SYNC_COOLDOWN
        end
    end
    if option.key == "lfr" then
        return false, L.WM_DG_SYNC_LFR
    end
    local difficultyID = ReadNumber(option.difficultyID)
    if not difficultyID then
        return false, L.WM_DG_SYNC_FAILED
    end
    if instance.isRaid then
        if type(SetRaidDifficultyID) ~= "function" then
            return false, L.WM_DG_SYNC_UNAVAILABLE
        end
        local ok = pcall(SetRaidDifficultyID, difficultyID)
        if not ok then
            return false, L.WM_DG_SYNC_FAILED
        end
        return true
    end
    if type(SetDungeonDifficultyID) ~= "function" then
        return false, L.WM_DG_SYNC_UNAVAILABLE
    end
    local ok = pcall(SetDungeonDifficultyID, difficultyID)
    if not ok then
        return false, L.WM_DG_SYNC_FAILED
    end
    return true
end

function Dungeon:CanResetDungeons()
    if type(InCombatLockdown) == "function" then
        local okCombat, inCombat = pcall(InCombatLockdown)
        if okCombat and inCombat then
            return false, L.WM_DG_RESET_BLOCKED_COMBAT
        end
    end
    if type(IsInInstance) == "function" then
        local results = CallMulti(IsInInstance)
        if results and results[2] == true then
            return false, L.WM_DG_RESET_BLOCKED_INSTANCE
        end
    end
    if type(ResetInstances) ~= "function" then
        return false, L.WM_DG_RESET_UNAVAILABLE
    end
    return true, nil
end

function Dungeon:ResetDungeons()
    local canReset, reason = self:CanResetDungeons()
    if not canReset then
        return false, reason
    end
    local ok, result = pcall(ResetInstances)
    if not ok then
        return false, L.WM_DG_RESET_FAILED
    end
    if result == false then
        return false, L.WM_DG_RESET_FAILED
    end
    self:RequestLockoutRefresh(true)
    return true, L.WM_DG_RESET_SUCCESS
end

function Dungeon:FindBossIndexByName(instance, name)
    local target = NormalizeName(name)
    if target == "" or type(instance) ~= "table" then
        return nil
    end
    for index, boss in ipairs(instance.bosses or {}) do
        if NormalizeName(boss.name) == target then
            return index
        end
        local localized = LocalizeDataText(boss.name)
        if localized and NormalizeName(localized) == target then
            return index
        end
        for _, alias in ipairs(type(boss.aliases) == "table" and boss.aliases or {}) do
            if type(alias) == "string" then
                if NormalizeName(alias) == target then
                    return index
                end
                local localizedAlias = LocalizeDataText(alias)
                if localizedAlias and NormalizeName(localizedAlias) == target then
                    return index
                end
            end
        end
        local bossData = type(boss.data) == "table" and boss.data or nil
        if bossData then
            for _, alias in ipairs(type(bossData.aliases) == "table" and bossData.aliases or {}) do
                if type(alias) == "string" then
                    if NormalizeName(alias) == target then
                        return index
                    end
                    local localizedAlias = LocalizeDataText(alias)
                    if localizedAlias and NormalizeName(localizedAlias) == target then
                        return index
                    end
                end
            end
        end
    end
    return nil
end

function Dungeon:GetSavedLockouts()
    return ReadSavedLockouts()
end

function Dungeon:RequestLockoutRefresh(force)
    if type(RequestRaidInfo) ~= "function" then
        return false
    end
    local now = Now()
    if force or not state.lastLockoutRequest or now - state.lastLockoutRequest >= 15 then
        state.lastLockoutRequest = now
        pcall(RequestRaidInfo)
        return true
    end
    return false
end

function Dungeon:GetLockoutStatus(instance, difficultyKey, savedLockouts)
    local option = self:GetDifficultyOption(instance, difficultyKey)
    if not option then
        return nil
    end
    local def = DIFFICULTY_DEF_BY_KEY[option.key]
    if not def then
        return nil
    end
    local idSet = {}
    for _, id in ipairs(def.ids) do
        idSet[id] = true
    end
    local status = {
        key = option.key,
        difficultyID = option.difficultyID,
        locked = false,
        resetSeconds = nil,
        killsByBoss = {},
        killedCount = 0,
        progressTotal = #(instance.bosses or {}),
        lockoutIds = {},
    }
    local list = savedLockouts or self:GetSavedLockouts()
    for _, entry in ipairs(list) do
        if entry.locked and idSet[entry.difficultyId] and MatchesSavedInstance(instance, entry) then
            status.locked = true
            if entry.reset and entry.reset > 0
                and (not status.resetSeconds or entry.reset < status.resetSeconds) then
                status.resetSeconds = entry.reset
            end
            if entry.lockoutId then
                status.lockoutIds[#status.lockoutIds + 1] = entry.lockoutId
            end
            for _, encounter in ipairs(entry.encounters or {}) do
                if encounter.killed then
                    local bossIndex = self:FindBossIndexByName(instance, encounter.name)
                    if bossIndex and not status.killsByBoss[bossIndex] then
                        status.killsByBoss[bossIndex] = true
                        status.killedCount = status.killedCount + 1
                    end
                end
            end
        end
    end
    return status
end

function Dungeon:GetInstanceLockoutSnapshot(instance, savedLockouts)
    local snapshot = {
        statuses = {},
        lockedCount = 0,
        nextResetSeconds = nil,
    }
    if type(instance) ~= "table" then
        return snapshot
    end
    local list = savedLockouts or self:GetSavedLockouts()
    for _, option in ipairs(self:GetDifficultyOptions(instance)) do
        local status = self:GetLockoutStatus(instance, option.key, list)
        local rule = self:GetDifficultyCDRule(instance, option.key)
        local entry = {
            key = option.key,
            label = option.label,
            difficultyID = option.difficultyID,
            locked = status and status.locked == true or false,
            resetSeconds = status and status.resetSeconds or nil,
            killedCount = status and status.killedCount or 0,
            repeatable = rule == "none",
            cdRule = rule,
        }
        snapshot.statuses[#snapshot.statuses + 1] = entry
        if entry.locked then
            snapshot.lockedCount = snapshot.lockedCount + 1
            if entry.resetSeconds and entry.resetSeconds > 0
                and (not snapshot.nextResetSeconds or entry.resetSeconds < snapshot.nextResetSeconds) then
                snapshot.nextResetSeconds = entry.resetSeconds
            end
        end
    end
    return snapshot
end

function Dungeon:IsBossManuallyDefeated(module, instance, index, difficultyKey)
    if type(instance) ~= "table" or type(instance.bosses) ~= "table" then
        return false
    end
    PrepareBossKeys(instance)
    local boss = instance.bosses[index]
    local key = BossKey(boss)
    if not key then
        return false
    end
    local entry = EnsureProgressEntry(module, instance, false)
    if not entry then
        return false
    end
    if difficultyKey and type(entry.byDifficulty) == "table" then
        local scoped = entry.byDifficulty[difficultyKey]
        if type(scoped) == "table" and type(scoped.defeated) == "table"
            and scoped.defeated[key] == true then
            return true
        end
    end
    return type(entry.defeated) == "table" and entry.defeated[key] == true
end

function Dungeon:GetDifficultyKillSummary(module, instance, difficultyKey, savedLockouts)
    local summary = {
        defeated = {},
        killedCount = 0,
        total = type(instance) == "table" and #(instance.bosses or {}) or 0,
        lockout = nil,
    }
    if type(instance) ~= "table" or summary.total == 0 then
        return summary
    end
    local lockout = self:GetLockoutStatus(instance, difficultyKey, savedLockouts)
    summary.lockout = lockout
    for index = 1, summary.total do
        local liveKilled = lockout and lockout.killsByBoss[index] == true or false
        local manualKilled = not liveKilled
            and self:IsBossManuallyDefeated(module, instance, index, difficultyKey) or false
        if liveKilled or manualKilled then
            summary.defeated[index] = {
                live = liveKilled,
                manual = manualKilled,
            }
            summary.killedCount = summary.killedCount + 1
        end
    end
    return summary
end

-- Catalog rows show one boss avatar strip per instance. Prefer the selected
-- difficulty when it has an active lockout or manual marks; otherwise fall back
-- to the highest locked difficulty that has recorded boss kills so an alt's
-- current raid lockout is still visible without opening each difficulty.
local CATALOG_DIFFICULTY_PRIORITY = {
    lfr = 1,
    normal = 2,
    heroic = 3,
    mythic = 4,
}

function Dungeon:GetCatalogBossKillSummary(module, instance, savedLockouts)
    if type(instance) ~= "table" then
        return nil
    end
    local selectedKey = self:GetSelectedDifficultyKey(module, instance)
    local selectedSummary = self:GetDifficultyKillSummary(module, instance, selectedKey, savedLockouts)
    if selectedSummary and ((selectedSummary.killedCount or 0) > 0
        or (selectedSummary.lockout and selectedSummary.lockout.locked)) then
        return selectedSummary
    end
    local bestSummary, bestRank = nil, 0
    for _, option in ipairs(self:GetDifficultyOptions(instance)) do
        if option.key ~= selectedKey then
            local status = self:GetLockoutStatus(instance, option.key, savedLockouts)
            if status and status.locked and (status.killedCount or 0) > 0 then
                local rank = CATALOG_DIFFICULTY_PRIORITY[option.key] or 0
                if not bestSummary or rank > bestRank then
                    bestSummary = self:GetDifficultyKillSummary(module, instance, option.key, savedLockouts)
                    bestRank = rank
                end
            end
        end
    end
    return bestSummary or selectedSummary
end

function Dungeon:IsBossDefeated(module, instance, index)
    PrepareBossKeys(instance)
    local entry = EnsureProgressEntry(module, instance, false)
    local boss = type(instance) == "table" and type(instance.bosses) == "table" and instance.bosses[index]
    local key = BossKey(boss)
    if not entry or not key then
        return false
    end
    return entry.defeated[key] == true
end

function Dungeon:GetDefeatedCount(module, instance)
    if type(instance) ~= "table" or type(instance.bosses) ~= "table" then
        return 0, 0
    end
    PrepareBossKeys(instance)
    local entry = EnsureProgressEntry(module, instance, false)
    local defeated = 0
    for _, boss in ipairs(instance.bosses) do
        local key = BossKey(boss)
        if entry and key and entry.defeated[key] == true then
            defeated = defeated + 1
        end
    end
    return defeated, #instance.bosses
end

local function ClampFocus(instance, index)
    local total = type(instance) == "table" and type(instance.bosses) == "table" and #instance.bosses or 0
    if total <= 0 then
        return 1
    end
    index = math.floor(ReadNumber(index) or 1)
    if index < 1 then
        index = 1
    elseif index > total then
        index = total
    end
    return index
end

function Dungeon:GetFocusIndex(module, instance)
    if type(instance) ~= "table" or #(instance.bosses or {}) == 0 then
        return 1
    end
    local entry = EnsureProgressEntry(module, instance, false)
    return ClampFocus(instance, entry and entry.focus or 1)
end

function Dungeon:SetFocusIndex(module, instance, index)
    if type(instance) ~= "table" or #(instance.bosses or {}) == 0 then
        return false
    end
    index = ClampFocus(instance, index)
    local entry = EnsureProgressEntry(module, instance, true)
    if not entry then
        return false
    end
    entry.focus = index
    entry.updatedAt = Now()
    return true
end

function Dungeon:GetNextUndefeatedIndex(module, instance, startIndex, difficultyKey)
    if type(instance) ~= "table" or #(instance.bosses or {}) == 0 then
        return nil
    end
    PrepareBossKeys(instance)
    local total = #instance.bosses
    local current = ClampFocus(instance, startIndex)
    for offset = 1, total do
        local index = ((current - 1 + offset) % total) + 1
        if not self:IsBossManuallyDefeated(module, instance, index, difficultyKey) then
            return index
        end
    end
    return nil
end

local function ScopedDefeatedTable(entry, difficultyKey, create)
    if not difficultyKey then
        return entry.defeated
    end
    if create then
        if type(entry.byDifficulty) ~= "table" then
            entry.byDifficulty = {}
        end
        local scoped = entry.byDifficulty[difficultyKey]
        if type(scoped) ~= "table" then
            scoped = { defeated = {} }
            entry.byDifficulty[difficultyKey] = scoped
        end
        if type(scoped.defeated) ~= "table" then
            scoped.defeated = {}
        end
        return scoped.defeated
    end
    local scoped = type(entry.byDifficulty) == "table" and entry.byDifficulty[difficultyKey] or nil
    if type(scoped) == "table" and type(scoped.defeated) == "table" then
        return scoped.defeated
    end
    return nil
end

function Dungeon:MarkBoss(module, instance, index, defeated, difficultyKey)
    if type(instance) ~= "table" or type(instance.bosses) ~= "table" then
        return false
    end
    PrepareBossKeys(instance)
    index = ClampFocus(instance, index)
    local boss = instance.bosses[index]
    local key = BossKey(boss)
    if not key then
        return false
    end
    local entry = EnsureProgressEntry(module, instance, true)
    if not entry then
        return false
    end
    local defeatedTable = ScopedDefeatedTable(entry, difficultyKey, true)
    if defeated == false then
        defeatedTable[key] = nil
        if difficultyKey and type(entry.defeated) == "table" then
            entry.defeated[key] = nil
        end
    else
        defeatedTable[key] = true
        local autoAdvance = GetModuleOption(module, "dungeon.track", "autoAdvance", true)
        local focus = ClampFocus(instance, entry.focus or index)
        if autoAdvance and focus == index then
            local nextIndex = self:GetNextUndefeatedIndex(module, instance, index, difficultyKey)
            if nextIndex then
                entry.focus = nextIndex
                if self:GetSelectedBossIndex(module, instance) == index then
                    self:SetSelectedBossIndex(module, instance, nextIndex)
                end
            end
        end
    end
    entry.updatedAt = Now()
    return true
end

function Dungeon:ResetProgress(module, instance)
    if type(instance) ~= "table" then
        return false
    end
    local _, store = GetCharacterProgress(module)
    if not store then
        return false
    end
    store[tostring(instance.id)] = {
        defeated = {},
        focus = 1,
        updatedAt = Now(),
    }
    return true
end

-- Entry and target navigation ------------------------------------------------

local function PrintMessage(ctx, message)
    if ctx and type(ctx.Print) == "function" then
        ctx:Print(message)
    elseif WarbandMateAPI and type(WarbandMateAPI.Print) == "function" then
        pcall(WarbandMateAPI.Print, WarbandMateAPI, message)
    end
end

local function IsWaypointableMap(mapID)
    if C_Map and type(C_Map.CanSetUserWaypointOnMap) == "function" then
        local ok, canSet = pcall(C_Map.CanSetUserWaypointOnMap, mapID)
        if ok then
            return canSet == true
        end
    end
    return true
end

local function ConvertToParentWaypointableMap(mapID, x, y)
    if not (C_Map and type(C_Map.GetMapInfo) == "function"
        and type(C_Map.GetWorldPosFromMapPos) == "function"
        and type(C_Map.GetMapPosFromWorldPos) == "function"
        and type(CreateVector2D) == "function") then
        return nil
    end
    local info = Call(C_Map.GetMapInfo, mapID)
    local parentMapID = info and ReadNumber(info.parentMapID) or 0
    if parentMapID <= 0 then
        return nil
    end
    local vecOk, vector = pcall(CreateVector2D, x, y)
    if not vecOk or not vector then
        return nil
    end
    local okWorld, continentID, worldPos = pcall(C_Map.GetWorldPosFromMapPos, mapID, vector)
    if not okWorld or not worldPos then
        return nil
    end
    local okPos, uiMapID, mapPos = pcall(C_Map.GetMapPosFromWorldPos,
        continentID, worldPos, parentMapID)
    if not okPos or not uiMapID or not mapPos then
        return nil
    end
    local px, py = ReadXY(mapPos)
    if px and py then
        return uiMapID, px, py
    end
    return nil
end

function Dungeon:NavigateToPosition(ctx, mapID, x, y, label, successFmt)
    mapID = ReadNumber(mapID)
    x = ReadNumber(x)
    y = ReadNumber(y)
    if not mapID or not x or not y then
        PrintMessage(ctx, L.WM_DG_NAV_TARGET_FAILED)
        return false
    end
    if not (C_Map and type(C_Map.SetUserWaypoint) == "function") then
        PrintMessage(ctx, L.WM_DG_NATIVE_DISABLED)
        return false
    end
    local attempts = 0
    while mapID and not IsWaypointableMap(mapID) and attempts < 6 do
        local parentMapID, px, py = ConvertToParentWaypointableMap(mapID, x, y)
        if not parentMapID then
            break
        end
        mapID, x, y = parentMapID, px, py
        attempts = attempts + 1
    end
    if not IsWaypointableMap(mapID) then
        PrintMessage(ctx, L.WM_DG_NAV_FAILED)
        return false
    end
    local point
    if type(UiMapPoint) == "table" and type(UiMapPoint.CreateFromVector2D) == "function"
        and type(CreateVector2D) == "function" then
        local ok, created = pcall(CreateVector2D, x, y)
        if ok and created then
            local okPoint, value = pcall(UiMapPoint.CreateFromVector2D, mapID, created)
            if okPoint then
                point = value
            end
        end
    end
    if not point and type(UiMapPoint) == "table"
        and type(UiMapPoint.CreateFromCoordinates) == "function" then
        local okPoint, value = pcall(UiMapPoint.CreateFromCoordinates, mapID, x, y)
        if okPoint then
            point = value
        end
    end
    if not point then
        PrintMessage(ctx, L.WM_DG_NAV_FAILED)
        return false
    end
    EnsureNavigationCvar()
    local ok, wasSet = pcall(C_Map.SetUserWaypoint, point)
    if not ok or wasSet == false then
        PrintMessage(ctx, L.WM_DG_NAV_FAILED)
        return false
    end
    if type(C_SuperTrack) == "table" and type(C_SuperTrack.SetSuperTrackedUserWaypoint) == "function" then
        pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    end
    PrintMessage(ctx, string.format(successFmt or L.WM_DG_NAV_TARGET_SET, label or ""))
    return true
end

function Dungeon:NavigateToEntrance(ctx, instance)
    if type(instance) ~= "table" or type(instance.entrance) ~= "table" then
        PrintMessage(ctx, L.WM_DG_NO_ENTRANCE)
        return false
    end
    local entrance = instance.entrance
    local label = (type(entrance.name) == "string" and entrance.name ~= "")
        and entrance.name or (instance.name or "")
    return self:NavigateToPosition(ctx, entrance.mapID, entrance.x, entrance.y,
        label, L.WM_DG_NAV_SET)
end

function Dungeon:NavigateToBoss(ctx, instance, bossIndex)
    local boss = type(instance) == "table" and instance.bosses
        and instance.bosses[ReadNumber(bossIndex) or 0] or nil
    local pin = boss and boss.pin
    if not pin then
        PrintMessage(ctx, L.WM_DG_NAV_TARGET_FAILED)
        return false
    end
    return self:NavigateToPosition(ctx, pin.mapID, pin.x, pin.y,
        boss.name or instance.name or "", L.WM_DG_NAV_TARGET_SET)
end

-- Current instance / encounter tracking --------------------------------------

function Dungeon:GetCurrentInstance()
    local results = CallMulti(GetInstanceInfo)
    if not results then
        return nil
    end
    local name = ReadText(results[2])
    local instanceType = ReadText(results[3])
    if not instanceType or instanceType == "none" or instanceType == "" then
        return nil
    end
    local gameMapID = ReadNumber(results[9])
    local list, byID = self:EnsureCatalog()
    if gameMapID and gameMapID > 0 then
        local journalID = ReadNumber(Call(C_EncounterJournal.GetInstanceForGameMap, gameMapID))
        if not journalID then
            journalID = ReadNumber(Call(EJ_GetInstanceForMap, gameMapID))
        end
        if journalID and byID[journalID] then
            return byID[journalID]
        end
        for _, instance in ipairs(list) do
            if instance.gameMapID == gameMapID then
                return instance
            end
        end
    end
    if name and name ~= "" then
        return self:FindInstanceByName(name)
    end
    return nil
end

local function FindBossMatch(instance, encounterID, name, allowName)
    if type(instance) ~= "table" or type(instance.bosses) ~= "table" then
        return nil, nil
    end
    if encounterID then
        for index, boss in ipairs(instance.bosses) do
            if boss.dungeonEncounterID == encounterID or boss.journalEncounterID == encounterID then
                return index, boss
            end
            if type(boss.dungeonEncounterIDs) == "table" then
                for _, id in ipairs(boss.dungeonEncounterIDs) do
                    if tonumber(id) == encounterID then
                        return index, boss
                    end
                end
            end
        end
    end
    if allowName and type(name) == "string" and name ~= "" then
        local lowerName = string.lower(name)
        for index, boss in ipairs(instance.bosses) do
            if type(boss.name) == "string" and string.lower(boss.name) == lowerName then
                return index, boss
            end
            if type(boss.aliases) == "table" then
                for _, alias in ipairs(boss.aliases) do
                    if type(alias) == "string" then
                        if string.lower(alias) == lowerName then
                            return index, boss
                        end
                        local localized = RawZh[alias]
                        if localized and string.lower(localized) == lowerName then
                            return index, boss
                        end
                    end
                end
            end
        end
    end
    return nil, nil
end

function Dungeon:HandleEncounterEnd(module, encounterID, name, success)
    if success == false or success == 0 then
        return false
    end
    encounterID = ReadNumber(encounterID)
    self:EnsureCatalog()
    local allowName = GetModuleOption(module, "dungeon.track", "nameMatch", true) and true or false
    local candidates = {}
    local current = self:GetCurrentInstance()
    local selected = self:GetSelectedInstance(module)
    if current then
        candidates[#candidates + 1] = current
    end
    if selected and selected ~= current then
        candidates[#candidates + 1] = selected
    end
    for _, instance in ipairs(state.catalog or {}) do
        if instance ~= current and instance ~= selected then
            candidates[#candidates + 1] = instance
        end
    end
    for _, instance in ipairs(candidates) do
        local index, boss = FindBossMatch(instance, encounterID, name, allowName)
        if index and boss then
            if not self:IsBossDefeated(module, instance, index) then
                self:MarkBoss(module, instance, index, true)
                return true
            end
            return false
        end
    end
    return false
end

local function HandleWorldChange(ctx, selectCurrent)
    local module = ctx and ctx.module
    if not module or not state.catalog then
        return
    end
    local instance = Dungeon:GetCurrentInstance()
    if instance and selectCurrent then
        Dungeon:SetSelectedInstance(module, instance.id)
    end
    RequestRefresh()
end

function Dungeon:ActivateTracker(ctx)
    state.trackerCtx = ctx
    if ns.Tracker and type(ns.Tracker.Activate) == "function" then
        ns.Tracker:Activate(ctx)
    end
    if type(ctx.AddCleanup) == "function" then
        ctx:AddCleanup(function()
            if state.trackerCtx == ctx then
                state.trackerCtx = nil
                self:RestoreNavigationCvar()
            end
        end)
    end
    self:RequestLockoutRefresh(true)
    if type(ctx.RegisterEvent) == "function" then
        ctx:RegisterEvent("ENCOUNTER_END", function(_, encounterID, name, difficultyID, groupSize, success)
            if self:HandleEncounterEnd(ctx.module, encounterID, name, success) then
                RequestRefresh()
            end
            self:RequestLockoutRefresh()
        end)
        ctx:RegisterEvent("UPDATE_INSTANCE_INFO", function()
            RequestRefresh()
        end)
        ctx:RegisterEvent("PLAYER_ENTERING_WORLD", function()
            self:RequestLockoutRefresh(true)
            HandleWorldChange(ctx, true)
        end)
        ctx:RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
            self:RequestLockoutRefresh()
            HandleWorldChange(ctx, true)
        end)
    end
end

function Dungeon:DeactivateTracker(ctx)
    if ns.Tracker and type(ns.Tracker.Deactivate) == "function" then
        ns.Tracker:Deactivate(ctx)
    end
    if state.trackerCtx == ctx then
        state.trackerCtx = nil
    end
    self:RestoreNavigationCvar()
end

-- Loot, achievement and reputation data helpers -----------------------------

local function StripColorCodes(text)
    text = tostring(text or "")
    text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
    text = text:gsub("|r", "")
    return text
end

local function NameFromItemLink(link)
    if type(link) ~= "string" then
        return nil
    end
    local name = link:match("|h%[(.-)%]|h")
    if name and name ~= "" then
        return StripColorCodes(name)
    end
    return nil
end

local function IsPlaceholderItemName(name)
    if type(name) ~= "string" or name == "" then
        return true
    end
    name = StripColorCodes(name)
    local lower = string.lower(name)
    if lower:match("^item%s*#%s*%d+$") or lower == "unknown item" then
        return true
    end
    -- Clients without cached item metadata can return localized "Item #0"
    -- style placeholders from C_Item.GetItemNameByID/GetItemInfo. Treat them
    -- as missing so loot/EJ hints and item links supply the real name.
    if name:find("物品 #", 1, true) == 1 or name:find("#0", 1, true)
        or name == "未知物品"
    then
        return true
    end
    return false
end

local function ValidItemName(value)
    local name = ReadText(value)
    if name then
        name = StripColorCodes(name)
    end
    if name and name ~= "" and not IsPlaceholderItemName(name) then
        return name
    end
    return nil
end

local function ClientItemName(itemID)
    local results = CallMulti(C_Item and C_Item.GetItemNameByID, itemID)
    if results then
        local name = ValidItemName(results[2])
        if name then
            return name
        end
    end
    results = CallMulti(C_Item and C_Item.GetItemInfo, itemID)
    if results then
        local name = ValidItemName(results[2])
        if name then
            return name
        end
        local linked = NameFromItemLink(ReadText(results[3]))
        if linked and not IsPlaceholderItemName(linked) then
            return linked
        end
    end
    local name = ValidItemName(Call(GetItemNameByID, itemID))
    if name then
        return name
    end
    results = CallMulti(GetItemInfo, itemID)
    if results then
        name = ValidItemName(results[2])
        if name then
            return name
        end
        local linked = NameFromItemLink(ReadText(results[3]))
        if linked and not IsPlaceholderItemName(linked) then
            return linked
        end
    end
    return nil
end

local function GetItemInstantInfo(itemID)
    local results = CallMulti(C_Item and C_Item.GetItemInfoInstant, itemID)
    if not results then
        results = CallMulti(GetItemInfoInstant, itemID)
    end
    if results then
        local first = results[2]
        if type(first) == "table" then
            local icon = first.icon or first.iconTexture or first.iconFileID
            return icon, ReadNumber(first.quality), ReadText(first.itemName or first.name),
                ReadText(first.equipLoc or first.itemEquipLoc or first.inventoryType),
                ReadNumber(first.classID or first.itemClassID),
                ReadNumber(first.subClassID or first.subclassID),
                ReadText(first.itemType or first.type),
                ReadText(first.itemSubType or first.subType)
        end
        -- Retail returns: itemID, itemType, itemSubType, itemEquipLoc, icon, classID, subClassID.
        local icon = results[6]
        if not ((type(icon) == "number" and icon > 0)
            or (type(icon) == "string" and icon ~= "")) then
            icon = nil
        end
        return icon, nil, nil, ReadText(results[5]),
            ReadNumber(results[7]), ReadNumber(results[8]),
            ReadText(results[3]), ReadText(results[4])
    end
    local full = CallMulti(C_Item and C_Item.GetItemInfo, itemID)
    if full then
        local name = ReadText(full[2])
        local quality = ReadNumber(full[4])
        local icon = full[11]
        if type(icon) ~= "number" and type(icon) ~= "string" then
            icon = nil
        end
        local equipLoc = ReadText(full[10])
        local classID = ReadNumber(full[13])
        local subClassID = ReadNumber(full[14])
        local itemType = ReadText(full[7])
        local itemSubType = ReadText(full[8])
        if name or icon or quality or equipLoc then
            return icon, quality, name, equipLoc, classID, subClassID, itemType, itemSubType
        end
    end
    return nil, nil, nil, nil, nil, nil, nil, nil
end

local function ReadBool(value)
    if type(value) ~= "boolean" then
        return nil
    end
    local secretFn = rawget(_G, "issecretvalue")
    if type(secretFn) == "function" then
        local ok, secret = pcall(secretFn, value)
        if ok and secret == true then
            return nil
        end
    end
    return value
end

local function CallBool(fn, ...)
    local results = CallMulti(fn, ...)
    if not results then
        return nil
    end
    return ReadBool(results[2])
end

local function SourceCollected(api, sourceID)
    sourceID = ReadNumber(sourceID)
    if not sourceID or sourceID <= 0 then
        return nil
    end
    local infoFns = { api.GetAppearanceSourceInfo, api.GetSourceInfo }
    for _, fn in ipairs(infoFns) do
        if type(fn) == "function" then
            local results = CallMulti(fn, sourceID)
            local info = results and results[2]
            if type(info) == "table" then
                local value = ReadBool(info.isCollected)
                if value == nil then value = ReadBool(info.sourceIsCollected) end
                if value ~= nil then
                    return value
                end
            end
        end
    end
    return CallBool(api.PlayerHasTransmogItemModifiedAppearance, sourceID)
end

local function GetTransmogInfo(itemID)
    local api = rawget(_G, "C_TransmogCollection")
    if not (api and type(api.GetItemInfo) == "function") then
        return nil, nil, false
    end
    local results = CallMulti(api.GetItemInfo, itemID)
    local appearanceID, sourceID, collectedHint
    if results then
        for index = 2, #results do
            local value = results[index]
            if type(value) == "number" and ReadNumber(value) and ReadNumber(value) > 0 then
                if not appearanceID then
                    appearanceID = ReadNumber(value)
                elseif not sourceID and index == 3 then
                    sourceID = ReadNumber(value)
                end
            elseif type(value) == "boolean" then
                if collectedHint == nil then
                    collectedHint = ReadBool(value)
                end
            elseif type(value) == "table" then
                if not appearanceID then
                    appearanceID = ReadNumber(value.itemAppearanceID or value.appearanceID or value.visualID)
                end
                if not sourceID then
                    sourceID = ReadNumber(value.itemModifiedAppearanceID or value.sourceID or value.id)
                end
                if collectedHint == nil then
                    collectedHint = ReadBool(value.isCollected)
                end
            end
        end
        -- Real 12.1.7 returns appearanceID, itemModifiedAppearanceID (source ID).
        if not sourceID then
            local second = results[3]
            if type(second) == "number" and (not appearanceID or second ~= appearanceID) then
                sourceID = ReadNumber(second)
            end
        end
    end

    if sourceID and sourceID > 0 then
        local collected = SourceCollected(api, sourceID)
        if collected == true then
            return appearanceID, sourceID, true
        end
    end
    if collectedHint == true then
        return appearanceID, sourceID, true
    end

    local collected = false
    if appearanceID and appearanceID > 0 then
        if type(api.GetAllAppearanceSources) == "function" then
            local resultsList = CallMulti(api.GetAllAppearanceSources, appearanceID)
            local sources = resultsList and resultsList[2]
            if type(sources) == "table" then
                for _, source in pairs(sources) do
                    local value = type(source) == "table"
                        and (ReadBool(source.isCollected)
                            or SourceCollected(api, source.sourceID or source.itemModifiedAppearanceID or source.id))
                        or (type(source) == "number" and SourceCollected(api, source))
                        or nil
                    if value == true then
                        collected = true
                        break
                    end
                end
            end
        end
        if not collected and type(api.GetAppearanceSources) == "function" then
            local sourceResults = CallMulti(api.GetAppearanceSources, appearanceID)
            local sources = sourceResults and sourceResults[2]
            if type(sources) == "table" then
                for _, source in pairs(sources) do
                    local value
                    if type(source) == "table" then
                        local sourceIDValue = source.sourceID or source.itemModifiedAppearanceID or source.id
                        if sourceIDValue then
                            value = SourceCollected(api, sourceIDValue)
                        end
                        if value == nil then
                            value = ReadBool(source.isCollected)
                        end
                    elseif type(source) == "number" then
                        value = SourceCollected(api, source)
                    end
                    if value == true then
                        collected = true
                        break
                    end
                end
            end
        end
    end
    return appearanceID, sourceID, collected == true
end

function Dungeon:GetLootData(instance)
    local id = type(instance) == "table" and instance.id or instance
    id = ReadNumber(id)
    return id and RawLoot[id] or nil
end

local function AppendDifficultyLootEntry(entries, seen, itemID, bossIndex, source, extra)
    itemID = ReadNumber(itemID)
    bossIndex = ReadNumber(bossIndex) or 0
    if not itemID or itemID <= 0 then
        return
    end
    local key = tostring(bossIndex) .. ":" .. tostring(itemID)
    if seen[key] then
        return
    end
    seen[key] = true
    local entry = {
        itemID = itemID,
        bossIndex = bossIndex,
        source = source or "boss",
        key = key,
    }
    if type(extra) == "table" then
        for k, v in pairs(extra) do
            if entry[k] == nil then
                entry[k] = v
            end
        end
    end
    entries[#entries + 1] = entry
end

local function CollectEJLoot(instance, difficultyID)
    local previousTier = ReadNumber(Call(EJ_GetCurrentTier))
    local previousInstance = ReadNumber(Call(EJ_GetSelectedInstance))
    local previousDifficulty = ReadNumber(Call(EJ_GetDifficulty))
    local entries, seen = {}, {}
    local queriedBosses = 0

    if type(EJ_SelectInstance) == "function" and type(EJ_SetDifficulty) == "function" then
        if instance.expansionIndex and type(EJ_SelectTier) == "function" then
            pcall(EJ_SelectTier, instance.expansionIndex)
        end
        pcall(EJ_SetDifficulty, difficultyID)
        pcall(EJ_SelectInstance, instance.id)
        local selectEncounter = rawget(_G, "EJ_SelectEncounter")
        local getNumLoot = rawget(_G, "EJ_GetNumLoot")
        for bossIndex, boss in ipairs(instance.bosses or {}) do
            local encounterID = ReadNumber(boss.journalEncounterID)
            if encounterID and type(selectEncounter) == "function" and type(getNumLoot) == "function" then
                pcall(selectEncounter, encounterID)
                local numLoot = ReadNumber(Call(getNumLoot)) or 0
                if numLoot > 0 then
                    queriedBosses = queriedBosses + 1
                end
                for lootIndex = 1, math.min(numLoot, 300) do
                    local info
                    if C_EncounterJournal and type(C_EncounterJournal.GetLootInfoByIndex) == "function" then
                        info = Call(C_EncounterJournal.GetLootInfoByIndex, lootIndex)
                    end
                    if type(info) ~= "table" and type(EJ_GetLootInfoByIndex) == "function" then
                        local results = CallMulti(EJ_GetLootInfoByIndex, lootIndex)
                        if results then
                            info = {
                                itemID = ReadNumber(results[2]),
                                encounterID = ReadNumber(results[3]),
                                itemName = ReadText(results[4]),
                                itemIcon = results[5],
                                itemLink = ReadText(results[8]),
                            }
                        end
                    end
                    if type(info) == "table" then
                        local link = ReadText(info.itemLink) or ReadText(info.link)
                        local lootName = ValidItemName(info.itemName) or ValidItemName(info.name)
                            or NameFromItemLink(link)
                        local lootIcon = info.itemIcon or info.icon
                        if type(lootIcon) ~= "number" and type(lootIcon) ~= "string" then
                            lootIcon = nil
                        end
                        AppendDifficultyLootEntry(entries, seen, info.itemID, bossIndex, "boss", {
                            encounterID = ReadNumber(info.encounterID) or encounterID,
                            quality = ReadText(info.itemQuality)
                                or (type(info.itemQuality) == "number" and info.itemQuality or nil),
                            link = link,
                            name = lootName,
                            icon = lootIcon,
                        })
                    end
                end
            end
        end
    end

    if previousTier and type(EJ_SelectTier) == "function" then
        pcall(EJ_SelectTier, previousTier)
    end
    if previousInstance and type(EJ_SelectInstance) == "function" then
        pcall(EJ_SelectInstance, previousInstance)
    end
    if previousDifficulty and type(EJ_SetDifficulty) == "function" then
        pcall(EJ_SetDifficulty, previousDifficulty)
    end
    return entries, queriedBosses
end

function Dungeon:GetDifficultyLoot(instance, difficultyKey)
    if type(instance) ~= "table" then
        return {}, "none"
    end
    difficultyKey = difficultyKey or self:GetSelectedDifficultyKey(nil, instance)
    local option = self:GetDifficultyOption(instance, difficultyKey)
    if not option then
        return {}, "none"
    end
    state.lootCache = state.lootCache or {}
    local cacheKey = tostring(instance.id) .. ":" .. option.key
    local cached = state.lootCache[cacheKey]
    if cached then
        return cached.entries, cached.source
    end

    local entries = CollectEJLoot(instance, option.difficultyID)
    local source = "ej"
    local raw = RawLoot[instance.id]
    if #entries == 0 then
        source = "imported"
        local seen = {}
        if type(raw) == "table" then
            for bossIndex, list in pairs(type(raw.loot) == "table" and raw.loot or {}) do
                for _, itemID in ipairs(type(list) == "table" and list or {}) do
                    AppendDifficultyLootEntry(entries, seen, itemID, tonumber(bossIndex) or 0, "boss")
                end
            end
            for bossIndex, list in pairs(type(raw.special) == "table" and raw.special or {}) do
                for _, itemID in ipairs(type(list) == "table" and list or {}) do
                    AppendDifficultyLootEntry(entries, seen, itemID, tonumber(bossIndex) or 0, "special")
                end
            end
        end
    else
        local seen = {}
        for _, entry in ipairs(entries) do
            seen[tostring(entry.bossIndex) .. ":" .. tostring(entry.itemID)] = true
        end
        if type(raw) == "table" then
            for bossIndex, list in pairs(type(raw.special) == "table" and raw.special or {}) do
                for _, itemID in ipairs(type(list) == "table" and list or {}) do
                    AppendDifficultyLootEntry(entries, seen, itemID, tonumber(bossIndex) or 0, "special")
                end
            end
        end
    end
    table.sort(entries, function(a, b)
        if a.bossIndex ~= b.bossIndex then
            if a.bossIndex == 0 then
                return true
            elseif b.bossIndex == 0 then
                return false
            end
            return a.bossIndex < b.bossIndex
        end
        if a.itemID ~= b.itemID then
            return a.itemID < b.itemID
        end
        return tostring(a.source) < tostring(b.source)
    end)

    if state.lootCacheCount >= 24 then
        state.lootCache = {}
        state.lootCacheCount = 0
    end
    state.lootCache[cacheKey] = { entries = entries, source = source }
    state.lootCacheCount = state.lootCacheCount + 1
    return entries, source
end

function Dungeon:GetAchievementData(instance)
    local id = type(instance) == "table" and instance.id or instance
    id = ReadNumber(id)
    return id and RawAchievements[id] or nil
end

function Dungeon:GetItemInfo(itemID, hint)
    itemID = ReadNumber(itemID)
    if not itemID or itemID <= 0 then
        return nil
    end
    local name, icon, quality, collected, kind
    local equipLoc, classID, subClassID, transmogSourceID, transmogAppearanceID
    local itemType, itemSubType, link
    local hintName, hintIcon, hintLink, hintQuality
    if type(hint) == "table" then
        hintName = ValidItemName(hint.name) or ValidItemName(hint.itemName)
        hintLink = ReadText(hint.link) or ReadText(hint.itemLink)
        if not hintName then
            hintName = NameFromItemLink(hintLink)
        end
        hintIcon = hint.icon or hint.itemIcon
        if type(hintIcon) ~= "number" and type(hintIcon) ~= "string" then
            hintIcon = nil
        end
        hintQuality = ReadNumber(hint.quality) or ReadNumber(hint.itemQuality)
    end
    icon = hintIcon
    quality = hintQuality
    link = hintLink

    local mountID = ReadNumber(Call(C_MountJournal and C_MountJournal.GetMountFromItem, itemID))
    if mountID and mountID > 0 then
        local results = CallMulti(C_MountJournal.GetMountInfoByID, mountID)
        if results then
            local first = results[2]
            if type(first) == "table" then
                name = ReadText(first.name) or name
                icon = first.icon or first.iconTexture or icon
                collected = first.isCollected == true or first.collected == true
            else
                name = ReadText(results[2]) or name
                icon = results[4] or icon
                if type(results[12]) == "boolean" then
                    collected = results[12]
                end
            end
        end
        kind = "mount"
    end

    if not kind and C_ToyBox and type(C_ToyBox.GetToyFromItem) == "function" then
        local toyID = ReadNumber(Call(C_ToyBox.GetToyFromItem, itemID))
        if toyID and toyID > 0 then
            kind = "toy"
            local results = CallMulti(C_ToyBox.GetToyInfo, itemID)
            if results then
                name = ReadText(results[3]) or name
                icon = results[4] or icon
                quality = ReadNumber(results[7]) or quality
            end
            collected = Call(C_ToyBox.IsToyOwned, itemID) == true
            if not collected and type(PlayerHasToy) == "function" then
                collected = Call(PlayerHasToy, itemID) == true
            end
        end
    end

    if not kind and C_PetJournal and type(C_PetJournal.GetPetInfoByItemID) == "function" then
        local petID = ReadNumber(Call(C_PetJournal.GetPetInfoByItemID, itemID))
        if petID and petID > 0 then
            kind = "pet"
            local results = CallMulti(C_PetJournal.GetPetInfoBySpeciesID, petID)
            if results then
                local first = results[2]
                if type(first) == "table" then
                    name = ReadText(first.name) or name
                    icon = first.icon or first.iconTexture or icon
                else
                    name = ReadText(results[2]) or name
                    icon = results[3] or icon
                end
            end
            local countResults = CallMulti(C_PetJournal.GetNumCollectedInfo, petID)
            if countResults and (ReadNumber(countResults[2]) or 0) > 0 then
                collected = true
            end
        end
    end

    if not kind then
        local appearanceID, sourceID, transmogCollected = GetTransmogInfo(itemID)
        transmogAppearanceID = appearanceID
        transmogSourceID = sourceID
        collected = transmogCollected
    end

    if name and IsPlaceholderItemName(name) then
        name = nil
    end
    if (not name or name == "") or not icon or not equipLoc then
        local instantIcon, instantQuality, instantName, instantEquip,
            instantClass, instantSubClass, instantType, instantSubType = GetItemInstantInfo(itemID)
        icon = instantIcon or icon
        quality = quality or instantQuality
        name = ValidItemName(instantName) or name
        equipLoc = equipLoc or instantEquip
        classID = classID or instantClass
        subClassID = subClassID or instantSubClass
        itemType = itemType or instantType
        itemSubType = itemSubType or instantSubType
    end
    if not kind then
        if (type(equipLoc) == "string" and equipLoc ~= "")
            or classID == 2 or classID == 4 then
            kind = "equipment"
        elseif transmogAppearanceID and transmogAppearanceID > 0 then
            kind = "transmog"
        else
            kind = "item"
        end
    end
    if not link and C_Item and type(C_Item.GetItemLink) == "function" then
        link = ReadText(Call(C_Item.GetItemLink, itemID))
    end
    if not link and type(GetItemLink) == "function" then
        link = ReadText(Call(GetItemLink, itemID))
    end
    if quality == nil and C_Item and type(C_Item.GetItemInfo) == "function" then
        local full = CallMulti(C_Item.GetItemInfo, itemID)
        if full then
            quality = ReadNumber(full[4])
            if not link then
                link = ReadText(full[3])
            end
        end
    end
    if quality == nil and type(GetItemInfo) == "function" then
        local full = CallMulti(GetItemInfo, itemID)
        if full then
            quality = ReadNumber(full[4])
            if not link then
                link = ReadText(full[3])
            end
        end
    end
    if quality == nil and C_Item and type(C_Item.GetItemQualityByID) == "function" then
        local okQuality, qualityValue = pcall(C_Item.GetItemQualityByID, itemID)
        if okQuality then
            quality = ReadNumber(qualityValue)
        end
    end
    if not name or name == "" then
        name = ClientItemName(itemID) or hintName or NameFromItemLink(hintLink)
            or string.format(L.WM_DG_ITEM_FALLBACK, itemID)
    end
    if not icon and C_Item then
        local getter = C_Item.GetItemIconByID or C_Item.GetItemIcon
        if type(getter) == "function" then
            local okIcon, iconResult = pcall(getter, itemID)
            if okIcon and (type(iconResult) == "number" or type(iconResult) == "string") then
                icon = iconResult
            end
        end
    end
    if not icon then
        icon = hintIcon or "Interface\\Icons\\INV_Misc_QuestionMark"
    end
    return {
        itemID = itemID,
        name = name,
        icon = icon,
        quality = quality,
        kind = kind,
        collected = collected == true,
        equipLoc = equipLoc,
        classID = classID,
        subClassID = subClassID,
        itemType = itemType,
        itemSubType = itemSubType,
        link = link,
        transmogAppearanceID = transmogAppearanceID,
        transmogSourceID = transmogSourceID,
    }
end

local EQUIP_SLOT_LABEL_KEYS = {
    INVTYPE_HEAD = "WM_DG_SLOT_HEAD",
    INVTYPE_SHOULDER = "WM_DG_SLOT_SHOULDER",
    INVTYPE_CHEST = "WM_DG_SLOT_CHEST",
    INVTYPE_ROBE = "WM_DG_SLOT_CHEST",
    INVTYPE_WAIST = "WM_DG_SLOT_WAIST",
    INVTYPE_LEGS = "WM_DG_SLOT_LEGS",
    INVTYPE_FEET = "WM_DG_SLOT_FEET",
    INVTYPE_WRIST = "WM_DG_SLOT_WRIST",
    INVTYPE_HAND = "WM_DG_SLOT_HAND",
    INVTYPE_CLOAK = "WM_DG_SLOT_CLOAK",
    INVTYPE_TABARD = "WM_DG_SLOT_TABARD",
    INVTYPE_BODY = "WM_DG_SLOT_SHIRT",
    INVTYPE_WEAPON = "WM_DG_SLOT_MAINHAND",
    INVTYPE_WEAPONMAINHAND = "WM_DG_SLOT_MAINHAND",
    INVTYPE_2HWEAPON = "WM_DG_SLOT_TWO_HAND",
    INVTYPE_RANGED = "WM_DG_SLOT_MAINHAND",
    INVTYPE_RANGEDRIGHT = "WM_DG_SLOT_MAINHAND",
    INVTYPE_THROWN = "WM_DG_SLOT_MAINHAND",
    INVTYPE_WEAPONOFFHAND = "WM_DG_SLOT_OFFHAND",
    INVTYPE_SHIELD = "WM_DG_SLOT_SHIELD",
    INVTYPE_HOLDABLE = "WM_DG_SLOT_OFFHAND_ITEM",
    INVTYPE_NECK = "WM_DG_SLOT_NECK",
    INVTYPE_FINGER = "WM_DG_SLOT_RING",
    INVTYPE_TRINKET = "WM_DG_SLOT_TRINKET",
}

function Dungeon:GetItemTypeText(info)
    if type(info) ~= "table" then
        return L.WM_DG_KIND_ITEM
    end
    local kind = info.kind
    if kind == "mount" then
        return L.WM_DG_KIND_MOUNT
    elseif kind == "pet" then
        return L.WM_DG_KIND_PET
    elseif kind == "toy" then
        return L.WM_DG_KIND_TOY
    end
    local subtype = ReadText(info.itemSubType)
    if subtype and subtype ~= "" then
        return subtype
    end
    local itemType = ReadText(info.itemType)
    if itemType and itemType ~= "" then
        return itemType
    end
    local equipLoc = ReadText(info.equipLoc)
    local slotKey = equipLoc and EQUIP_SLOT_LABEL_KEYS[equipLoc] or nil
    if slotKey and L[slotKey] then
        return L[slotKey]
    end
    if kind == "equipment" then
        return L.WM_DG_KIND_EQUIPMENT or L.WM_DG_KIND_ITEM
    elseif kind == "transmog" then
        return L.WM_DG_KIND_TRANSMOG
    end
    return L.WM_DG_KIND_ITEM
end

function Dungeon:GetBossLootStats(instance, bossIndex)
    local data = self:GetLootData(instance)
    bossIndex = ReadNumber(bossIndex)
    if not data or not bossIndex then
        return 0, 0
    end
    local total, collected, seen = 0, 0, {}
    local function addList(list)
        for _, itemID in ipairs(type(list) == "table" and list or {}) do
            itemID = ReadNumber(itemID)
            if itemID and itemID > 0 and not seen[itemID] then
                seen[itemID] = true
                total = total + 1
                local info = self:GetItemInfo(itemID)
                if info and info.collected then
                    collected = collected + 1
                end
            end
        end
    end
    if bossIndex == 0 then
        addList(data.loot and data.loot[0])
    else
        addList(data.loot and data.loot[bossIndex])
        addList(data.special and data.special[bossIndex])
    end
    return collected, total
end

function Dungeon:GetDifficultyCollectionStats(instance, difficultyKey)
    if type(instance) ~= "table" then
        return 0, 0
    end
    difficultyKey = difficultyKey or self:GetSelectedDifficultyKey(nil, instance)
    state.collectionStatsCache = state.collectionStatsCache or {}
    local cacheKey = tostring(instance.id or 0) .. ":" .. tostring(difficultyKey or "")
    local now = 0
    if type(time) == "function" then
        now = tonumber(Call(time)) or 0
    end
    local cached = state.collectionStatsCache[cacheKey]
    if cached and cached.expiresAt and cached.expiresAt > now then
        return cached.collected, cached.total
    end
    local entries = self:GetDifficultyLoot(instance, difficultyKey)
    local seen = {}
    local collected, total = 0, 0
    for _, entry in ipairs(entries or {}) do
        local itemID = ReadNumber(entry.itemID)
        if itemID and itemID > 0 and not seen[itemID] then
            seen[itemID] = true
            total = total + 1
            local info = self:GetItemInfo(itemID)
            if info and info.collected then
                collected = collected + 1
            end
        end
    end
    state.collectionStatsCache[cacheKey] = {
        collected = collected,
        total = total,
        expiresAt = now + 10,
    }
    return collected, total
end

function Dungeon:GetInstanceCollectionStats(instance)
    local data = self:GetLootData(instance)
    if not data then
        return 0, 0
    end
    local total, collected, seen = 0, 0, {}
    local function addList(list)
        for _, itemID in ipairs(type(list) == "table" and list or {}) do
            itemID = ReadNumber(itemID)
            if itemID and itemID > 0 and not seen[itemID] then
                seen[itemID] = true
                total = total + 1
                local info = self:GetItemInfo(itemID)
                if info and info.collected then
                    collected = collected + 1
                end
            end
        end
    end
    for _, list in pairs(data.loot or {}) do
        addList(list)
    end
    for _, list in pairs(data.special or {}) do
        addList(list)
    end
    return collected, total
end

local function MakeLootSource(instance, bossIndex, origin, extra)
    bossIndex = ReadNumber(bossIndex) or 0
    local source = {
        instance = instance,
        instanceID = instance and instance.id,
        instanceName = instance and instance.name,
        bossIndex = bossIndex,
        boss = bossIndex > 0 and instance and instance.bosses and instance.bosses[bossIndex] or nil,
        origin = origin or "boss",
    }
    if type(extra) == "table" then
        for key, value in pairs(extra) do
            if source[key] == nil then
                source[key] = value
            end
        end
    end
    return source
end

function Dungeon:GetGlobalLootCatalog()
    self:EnsureCatalog()
    if state.globalLoot then
        return state.globalLoot
    end
    local catalog = { items = {}, byID = {}, sourceCount = 0 }
    for instanceID, data in pairs(RawLoot) do
        local numericID = ReadNumber(instanceID)
        local instance = numericID and state.byID[numericID] or nil
        if instance and type(data) == "table" then
            local seenPerItem = {}
            local function addList(bossIndex, list, origin)
                bossIndex = ReadNumber(bossIndex) or 0
                for _, rawID in ipairs(type(list) == "table" and list or {}) do
                    local itemID = ReadNumber(rawID)
                    if itemID and itemID > 0 then
                        local item = catalog.byID[itemID]
                        if not item then
                            item = { itemID = itemID, sources = {}, sourceCount = 0 }
                            catalog.byID[itemID] = item
                            catalog.items[#catalog.items + 1] = item
                        end
                        local seen = seenPerItem[itemID]
                        if not seen then
                            seen = {}
                            seenPerItem[itemID] = seen
                        end
                        if not seen[bossIndex] then
                            seen[bossIndex] = true
                            item.sources[#item.sources + 1] = MakeLootSource(instance, bossIndex, origin)
                            item.sourceCount = #item.sources
                            catalog.sourceCount = catalog.sourceCount + 1
                        end
                    end
                end
            end
            for bossIndex, list in pairs(type(data.loot) == "table" and data.loot or {}) do
                addList(bossIndex, list, "boss")
            end
            for bossIndex, list in pairs(type(data.special) == "table" and data.special or {}) do
                addList(bossIndex, list, "special")
            end
        end
    end
    for _, item in ipairs(catalog.items) do
        table.sort(item.sources, function(a, b)
            local ai, bi = a.instanceID or 0, b.instanceID or 0
            if ai ~= bi then
                return ai < bi
            end
            local ab, bb = a.bossIndex or 0, b.bossIndex or 0
            if ab == bb then
                return false
            end
            if ab == 0 then
                return false
            end
            if bb == 0 then
                return true
            end
            return ab < bb
        end)
    end
    table.sort(catalog.items, function(a, b)
        return a.itemID < b.itemID
    end)
    state.globalLoot = catalog
    return catalog
end

function Dungeon:GetGlobalLootItem(itemID)
    itemID = ReadNumber(itemID)
    if not itemID then
        return nil
    end
    local catalog = self:GetGlobalLootCatalog()
    return catalog.byID[itemID]
end

function Dungeon:GetGlobalLootItems()
    return self:GetGlobalLootCatalog().items
end

function Dungeon:GetItemSources(itemID)
    local item = self:GetGlobalLootItem(itemID)
    return item and item.sources or {}
end

function Dungeon:GetInstanceItemSources(instance, difficultyKey)
    if type(instance) ~= "table" then
        return {}, {}
    end
    local loot, lootSource = self:GetDifficultyLoot(instance, difficultyKey)
    local items, byID = {}, {}
    for _, entry in ipairs(loot or {}) do
        local itemID = ReadNumber(entry.itemID)
        if itemID and itemID > 0 then
            local item = byID[itemID]
            if not item then
                item = { itemID = itemID, sources = {}, sourceCount = 0 }
                byID[itemID] = item
                items[#items + 1] = item
            end
            local source = MakeLootSource(instance, entry.bossIndex, entry.source or "boss", {
                difficultyKey = difficultyKey,
                lootSource = lootSource,
            })
            item.sources[#item.sources + 1] = source
            item.sourceCount = #item.sources
        end
    end
    table.sort(items, function(a, b)
        return a.itemID < b.itemID
    end)
    return items, byID
end

function Dungeon:GetAchievementInfo(achievementID)
    achievementID = ReadNumber(achievementID)
    if not achievementID or achievementID <= 0 then
        return nil
    end
    local results = CallMulti(GetAchievementInfo, achievementID)
    if not results then
        return {
            id = achievementID,
            name = string.format(L.WM_DG_ACHIEVEMENT_FALLBACK, achievementID),
            points = 0,
            completed = false,
        }
    end
    return {
        id = ReadNumber(results[2]) or achievementID,
        name = ReadText(results[3]) or string.format(L.WM_DG_ACHIEVEMENT_FALLBACK, achievementID),
        points = ReadNumber(results[4]) or 0,
        completed = results[5] == true or results[5] == 1,
    }
end

function Dungeon:GetBossAchievementStats(instance, bossIndex, includeInstance)
    local data = self:GetAchievementData(instance)
    if not data then
        return 0, 0
    end
    local ids, seen = {}, {}
    local function add(list)
        for _, achievementID in ipairs(type(list) == "table" and list or {}) do
            achievementID = ReadNumber(achievementID)
            if achievementID and achievementID > 0 and not seen[achievementID] then
                seen[achievementID] = true
                ids[#ids + 1] = achievementID
            end
        end
    end
    add(data.bosses and data.bosses[bossIndex])
    if includeInstance then
        add(data.raid)
        add(data.glory and { data.glory } or nil)
    end
    local completed = 0
    for _, achievementID in ipairs(ids) do
        local info = self:GetAchievementInfo(achievementID)
        if info and info.completed then
            completed = completed + 1
        end
    end
    return completed, #ids
end

function Dungeon:GetInstanceAchievements(instance)
    local data = self:GetAchievementData(instance)
    local out, seen = {}, {}
    if not data then
        return out
    end
    local function addList(list)
        for _, achievementID in ipairs(type(list) == "table" and list or {}) do
            achievementID = ReadNumber(achievementID)
            if achievementID and achievementID > 0 and not seen[achievementID] then
                seen[achievementID] = true
                out[#out + 1] = self:GetAchievementInfo(achievementID)
            end
        end
    end
    addList(data.raid)
    local bossIndexes = {}
    for bossIndex in pairs(data.bosses or {}) do
        bossIndexes[#bossIndexes + 1] = bossIndex
    end
    table.sort(bossIndexes)
    for _, bossIndex in ipairs(bossIndexes) do
        addList(data.bosses[bossIndex])
    end
    if data.glory then
        addList({ data.glory })
    end
    return out
end

function Dungeon:GetReputationList()
    if not (C_Reputation and type(C_Reputation.GetNumFactions) == "function") then
        return {}
    end
    local count = ReadNumber(Call(C_Reputation.GetNumFactions)) or 0
    local out = {}
    for index = 1, math.min(count, 400) do
        local data = Call(C_Reputation.GetFactionDataByIndex, index)
        if type(data) == "table" and not data.isHeader and not data.isHeaderWithRep then
            local name = ReadText(data.name)
            if name and name ~= "" then
                local factionID = ReadNumber(data.factionID) or 0
                local accountWide = data.isAccountWide == true
                if not accountWide and factionID > 0
                    and type(C_Reputation.IsAccountWideReputation) == "function" then
                    accountWide = Call(C_Reputation.IsAccountWideReputation, factionID) == true
                end
                local paragon, paragonCurrent, paragonThreshold = false, nil, nil
                if factionID > 0 and type(C_Reputation.IsFactionParagon) == "function"
                    and Call(C_Reputation.IsFactionParagon, factionID) == true then
                    paragon = true
                    local results = CallMulti(C_Reputation.GetFactionParagonInfo, factionID)
                    if results then
                        paragonCurrent = ReadNumber(results[2])
                        paragonThreshold = ReadNumber(results[3])
                    end
                end
                out[#out + 1] = {
                    factionID = factionID,
                    name = name,
                    reaction = ReadNumber(data.reaction) or 0,
                    standing = ReadNumber(data.currentStanding) or 0,
                    threshold = ReadNumber(data.currentReactionThreshold) or 0,
                    nextThreshold = ReadNumber(data.nextReactionThreshold) or 0,
                    accountWide = accountWide,
                    paragon = paragon,
                    paragonCurrent = paragonCurrent,
                    paragonThreshold = paragonThreshold,
                }
            end
        end
    end
    return out
end

-- Public service -------------------------------------------------------------

function Dungeon:RegisterService()
    local service = {
        GetScope = function() return self:GetScope() end,
        GetInstances = function() return self:GetInstances() end,
        GetExpansions = function() return self:GetExpansions() end,
        GetInstance = function(id) return self:GetInstance(id) end,
        GetEntranceMarkersForMap = function(mapID) return self:GetEntranceMarkersForMap(mapID) end,
        GetSelectedInstance = function(module) return self:GetSelectedInstance(module) end,
        SetSelectedInstance = function(module, id) return self:SetSelectedInstance(module, id) end,
        GetSelectedBossIndex = function(module, instance)
            return self:GetSelectedBossIndex(module, instance)
        end,
        SetSelectedBossIndex = function(module, instance, index)
            return self:SetSelectedBossIndex(module, instance, index)
        end,
        GetCurrentInstance = function() return self:GetCurrentInstance() end,
        GetDefeatedCount = function(module, instance) return self:GetDefeatedCount(module, instance) end,
        GetFocusIndex = function(module, instance) return self:GetFocusIndex(module, instance) end,
        SetFocusIndex = function(module, instance, index) return self:SetFocusIndex(module, instance, index) end,
        MarkBoss = function(module, instance, index, defeated, difficultyKey)
            return self:MarkBoss(module, instance, index, defeated, difficultyKey)
        end,
        ResetProgress = function(module, instance) return self:ResetProgress(module, instance) end,
        NavigateToEntrance = function(ctx, instance) return self:NavigateToEntrance(ctx, instance) end,
        NavigateToBoss = function(ctx, instance, bossIndex)
            return self:NavigateToBoss(ctx, instance, bossIndex)
        end,
        GetDifficultyOptions = function(instance) return self:GetDifficultyOptions(instance) end,
        GetSelectedDifficultyKey = function(module, instance)
            return self:GetSelectedDifficultyKey(module, instance)
        end,
        SetSelectedDifficulty = function(module, instance, key)
            return self:SetSelectedDifficulty(module, instance, key)
        end,
        GetSavedLockouts = function() return self:GetSavedLockouts() end,
        GetInstanceCollectionStats = function(instance) return self:GetInstanceCollectionStats(instance) end,
        RequestLockoutRefresh = function(force) return self:RequestLockoutRefresh(force) end,
        GetLockoutStatus = function(instance, key, saved)
            return self:GetLockoutStatus(instance, key, saved)
        end,
        GetInstanceLockoutSnapshot = function(instance, saved)
            return self:GetInstanceLockoutSnapshot(instance, saved)
        end,
        GetDifficultyKillSummary = function(module, instance, key, saved)
            return self:GetDifficultyKillSummary(module, instance, key, saved)
        end,
        GetDifficultyLoot = function(instance, key)
            return self:GetDifficultyLoot(instance, key)
        end,
        GetDifficultyCollectionStats = function(instance, key)
            return self:GetDifficultyCollectionStats(instance, key)
        end,
        GetGlobalLootItems = function() return self:GetGlobalLootItems() end,
        GetGlobalLootItem = function(itemID) return self:GetGlobalLootItem(itemID) end,
        GetItemSources = function(itemID) return self:GetItemSources(itemID) end,
        GetInstanceItemSources = function(instance, key)
            return self:GetInstanceItemSources(instance, key)
        end,
        GetRouteVariants = function(instance, key) return self:GetRouteVariants(instance, key) end,
        IsSyncGameDifficulty = function(module) return self:IsSyncGameDifficulty(module) end,
        SetSyncGameDifficulty = function(module, enabled)
            return self:SetSyncGameDifficulty(module, enabled)
        end,
        ApplyGameDifficulty = function(ctx, instance, option)
            return self:ApplyGameDifficulty(ctx, instance, option)
        end,
        CanResetDungeons = function() return self:CanResetDungeons() end,
        ResetDungeons = function() return self:ResetDungeons() end,
        GetTracker = function() return ns.Tracker end,
        GetTrackerCharacters = function()
            return ns.Tracker and ns.Tracker:GetCharacters() or {}
        end,
        GetTrackerLockouts = function(showExpired)
            return ns.Tracker and ns.Tracker:GetLockoutRows(showExpired) or {}
        end,
        GetTrackerCurrencies = function()
            return ns.Tracker and ns.Tracker:GetCurrencyRows() or {}
        end,
        GetTrackerWeekly = function(showBonusRolls)
            return ns.Tracker and ns.Tracker:GetWeeklyRows(showBonusRolls) or {}
        end,
        GetTrackerHistory = function()
            return ns.Tracker and ns.Tracker:GetHistoryState() or nil
        end,
    }
    if WarbandMateAPI and type(WarbandMateAPI.RegisterService) == "function" then
        pcall(WarbandMateAPI.RegisterService, WarbandMateAPI, "dungeon", 1, service)
    end
    return service
end

-- Local helpers used by Views.
Dungeon.ReadNumber = ReadNumber
Dungeon.ReadText = ReadText
Dungeon.Call = Call
Dungeon.CallMulti = CallMulti
Dungeon.ReadXY = ReadXY
Dungeon.GetModuleOption = GetModuleOption
Dungeon.PrepareBossKeys = PrepareBossKeys
Dungeon.ClientItemName = ClientItemName
Dungeon.ValidItemName = ValidItemName

return Dungeon
