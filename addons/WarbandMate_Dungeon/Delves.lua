local addonName, ns = ...

local L = ns.L
local Dungeon = ns.Dungeon
local unpack = table.unpack or unpack

local Delves = {}
ns.Delves = Delves

local BOUNTIFUL_ATLAS = "delves-bountiful"
local COFFER_KEY_CURRENCY = 3028
local COFFER_SHARD_CURRENCY = 3310
local GILDED_STASH_WIDGET = 7591
local BOUNTY_ITEM_ID = 274374
local NEMESIS_ITEM_ID = 275910
local BOUNTY_QUEST_ID = 86371
local BOUNTY_BUFF_SPELL_ID = 1254631
local WORLD_ACTIVITY_TYPE = 6
local function GetUI()
    return WarbandMateAPI and type(WarbandMateAPI.GetUI) == "function"
        and WarbandMateAPI:GetUI() or ns.UI
end

local function DelveIcon(bountiful)
    local ui = GetUI()
    if ui and type(ui.GetStyleTexture) == "function" then
        return ui:GetStyleTexture(bountiful and "official.mapBountiful" or "official.mapPin")
    end
    return nil
end

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local results = { pcall(fn, ...) }
    if not results[1] then
        return nil
    end
    return unpack(results, 2)
end

local function ReadNumber(value)
    if type(value) ~= "number" then
        return nil
    end
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if ok and secret then
            return nil
        end
    end
    if value ~= value or value == math.huge or value == -math.huge then
        return nil
    end
    return value
end

local function SetText(label, text)
    if label and type(label.SetText) == "function" then
        pcall(label.SetText, label, tostring(text or ""))
    end
end

local function SetShown(frame, shown)
    if not frame then
        return
    end
    if type(frame.SetShown) == "function" then
        pcall(frame.SetShown, frame, shown and true or false)
    elseif shown and type(frame.Show) == "function" then
        pcall(frame.Show, frame)
    elseif not shown and type(frame.Hide) == "function" then
        pcall(frame.Hide, frame)
    end
end

local function EnableButton(button, enabled)
    if button and type(button.SetEnabled) == "function" then
        pcall(button.SetEnabled, button, enabled and true or false)
    end
end

local function CallMethod(object, method, ...)
    if type(object) ~= "table" and type(object) ~= "userdata" then
        return false
    end
    if type(object[method]) ~= "function" then
        return false
    end
    return pcall(object[method], object, ...)
end

local function PrintMessage(ctx, message)
    if type(message) ~= "string" or message == "" then
        return
    end
    if ctx and type(ctx.Print) == "function" then
        pcall(ctx.Print, ctx, message)
    elseif WarbandMateAPI and type(WarbandMateAPI.Print) == "function" then
        pcall(WarbandMateAPI.Print, WarbandMateAPI, message)
    end
end

local function GetOption(ctx, key, default)
    if ctx and type(ctx.GetOption) == "function" then
        local ok, value = pcall(ctx.GetOption, ctx, key)
        if ok and value ~= nil then
            return value
        end
    end
    return default
end

local function InCombat()
    local fn = rawget(_G, "InCombatLockdown")
    if type(fn) ~= "function" then
        return false
    end
    local ok, value = pcall(fn)
    return ok and value == true
end

local function CurrentInstanceName()
    local getter = rawget(_G, "GetInstanceInfo")
    if type(getter) == "function" then
        local results = { pcall(getter) }
        if results[1] and type(results[2]) == "string" and results[2] ~= "" then
            return results[2]
        end
    end
    return nil
end

local function PlayerMapID()
    local maps = rawget(_G, "C_Map")
    if type(maps) ~= "table" or type(maps.GetBestMapForUnit) ~= "function" then
        return nil
    end
    return ReadNumber(SafeCall(maps.GetBestMapForUnit, "player"))
end

local function MapInfo(mapID)
    local maps = rawget(_G, "C_Map")
    if type(maps) ~= "table" or type(maps.GetMapInfo) ~= "function" then
        return nil
    end
    local info = SafeCall(maps.GetMapInfo, mapID)
    return type(info) == "table" and info or nil
end

local function BuildDelveEntry(zoneID, poiID, info)
    if type(info) ~= "table" or type(info.name) ~= "string" or info.name == "" then
        return nil
    end
    local x, y = 0, 0
    if type(info.position) == "table" and type(info.position.GetXY) == "function" then
        local okX, px, py = pcall(info.position.GetXY, info.position)
        if okX then
            x = ReadNumber(px) or 0
            y = ReadNumber(py) or 0
        end
    end
    local mapInfo = MapInfo(zoneID)
    return {
        areaPoiID = ReadNumber(info.areaPoiID) or ReadNumber(poiID),
        zoneID = tonumber(zoneID) or 0,
        zoneName = (mapInfo and type(mapInfo.name) == "string" and mapInfo.name ~= "") and mapInfo.name or "",
        name = info.name,
        x = x,
        y = y,
        atlasName = type(info.atlasName) == "string" and info.atlasName or nil,
        isBountiful = info.atlasName == BOUNTIFUL_ATLAS,
        icon = DelveIcon(info.atlasName == BOUNTIFUL_ATLAS),
    }
end

local function GetDelvesHeaderInfo()
    local widgetNs = rawget(_G, "C_UIWidgetManager")
    local scenarioNs = rawget(_G, "C_Scenario")
    if type(widgetNs) ~= "table" or type(scenarioNs) ~= "table"
        or type(scenarioNs.GetStepInfo) ~= "function"
        or type(widgetNs.GetAllWidgetsBySetID) ~= "function"
        or type(widgetNs.GetScenarioHeaderDelvesWidgetVisualizationInfo) ~= "function" then
        return nil
    end
    local stepResults = { pcall(scenarioNs.GetStepInfo) }
    if not stepResults[1] then
        return nil
    end
    local widgetSetID = ReadNumber(stepResults[13])
    if not widgetSetID or widgetSetID == 0 then
        return nil
    end
    local widgets = SafeCall(widgetNs.GetAllWidgetsBySetID, widgetSetID)
    if type(widgets) ~= "table" then
        return nil
    end
    local enum = rawget(_G, "Enum")
    local visualTypes = type(enum) == "table" and type(enum.UIWidgetVisualizationType) == "table"
        and enum.UIWidgetVisualizationType or nil
    local delvesType = visualTypes and visualTypes.ScenarioHeaderDelves or 29
    local hiddenState = type(enum) == "table" and type(enum.WidgetShownState) == "table"
        and enum.WidgetShownState.Hidden or nil
    for _, widget in ipairs(widgets) do
        if type(widget) == "table" and widget.widgetType == delvesType and widget.widgetID then
            local info = SafeCall(widgetNs.GetScenarioHeaderDelvesWidgetVisualizationInfo, widget.widgetID)
            if type(info) == "table" and (not hiddenState or info.shownState ~= hiddenState) then
                return info
            end
        end
    end
    return nil
end

local function LivesCurrencyFromInfo(info)
    if type(info) ~= "table" or type(info.currencies) ~= "table" then
        return nil
    end
    for _, currency in ipairs(info.currencies) do
        if type(currency) == "table" and ReadNumber(currency.iconFileID) == 6013778 then
            return currency
        end
    end
    for _, currency in ipairs(info.currencies) do
        if type(currency) == "table" and type(currency.text) == "string"
            and currency.text:match("%d+") then
            return currency
        end
    end
    return nil
end

local function ReadSpellName(spellID)
    if not spellID then
        return nil
    end
    local spellNs = rawget(_G, "C_Spell")
    if type(spellNs) == "table" and type(spellNs.GetSpellInfo) == "function" then
        local info = SafeCall(spellNs.GetSpellInfo, spellID)
        if type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
            return info.name
        end
    end
    local getter = rawget(_G, "GetSpellInfo")
    if type(getter) == "function" then
        local name = SafeCall(getter, spellID)
        if type(name) == "string" and name ~= "" then
            return name
        end
    end
    return nil
end

local function CurrencyInfo(currencyID)
    local nsInfo = rawget(_G, "C_CurrencyInfo")
    if type(nsInfo) ~= "table" or type(nsInfo.GetCurrencyInfo) ~= "function" then
        return nil
    end
    local info = SafeCall(nsInfo.GetCurrencyInfo, currencyID)
    return type(info) == "table" and info or nil
end

local function ItemCount(itemID)
    local itemNs = rawget(_G, "C_Item")
    if type(itemNs) == "table" and type(itemNs.GetItemCount) == "function" then
        local count = ReadNumber(SafeCall(itemNs.GetItemCount, itemID, false))
        if count then
            return count
        end
    end
    local getter = rawget(_G, "GetItemCount")
    if type(getter) == "function" then
        return ReadNumber(SafeCall(getter, itemID)) or 0
    end
    return 0
end

local function ItemName(itemID, fallback)
    local itemNs = rawget(_G, "C_Item")
    if type(itemNs) == "table" and type(itemNs.GetItemNameByID) == "function" then
        local name = SafeCall(itemNs.GetItemNameByID, itemID)
        if type(name) == "string" and name ~= "" then
            return name
        end
    end
    local getter = rawget(_G, "GetItemNameByID")
    if type(getter) == "function" then
        local name = SafeCall(getter, itemID)
        if type(name) == "string" and name ~= "" then
            return name
        end
    end
    return fallback or ""
end

local function IsGroupFollower()
    local isInGroup = rawget(_G, "IsInGroup")
    if type(isInGroup) ~= "function" then
        return false
    end
    local okGroup, grouped = pcall(isInGroup)
    if not okGroup or not grouped then
        return false
    end
    local isLeader = rawget(_G, "UnitIsGroupLeader")
    if type(isLeader) ~= "function" then
        return false
    end
    local okLeader, leader = pcall(isLeader, "player")
    return okLeader and not leader
end

function Delves:IsInDelve()
    local party = rawget(_G, "C_PartyInfo")
    if type(party) ~= "table" or type(party.IsDelveInProgress) ~= "function" then
        return false
    end
    local ok, active = pcall(party.IsDelveInProgress)
    if not ok or active ~= true then
        return false
    end
    return PlayerMapID() ~= nil
end

function Delves:GetCurrentName()
    return CurrentInstanceName()
end

function Delves:IsDelveComplete()
    local party = rawget(_G, "C_PartyInfo")
    if type(party) ~= "table" or type(party.IsDelveComplete) ~= "function" then
        return false
    end
    local ok, complete = pcall(party.IsDelveComplete)
    return ok and complete == true
end

function Delves:GetCurrentTier()
    local info = GetDelvesHeaderInfo()
    if not info then
        return 0
    end
    local text = info.tierText and tostring(info.tierText) or ""
    return tonumber(text:match("%d+")) or 0
end

function Delves:GetLivesRemaining()
    local currency = LivesCurrencyFromInfo(GetDelvesHeaderInfo())
    if not currency then
        return nil
    end
    local text = currency.text and tostring(currency.text) or ""
    return tonumber(text:match("%d+"))
end

function Delves:GetDeathCount()
    local currency = LivesCurrencyFromInfo(GetDelvesHeaderInfo())
    if not currency or type(currency.tooltip) ~= "string" then
        return nil
    end
    return tonumber(currency.tooltip:match("(%d+)%s*$"))
end

function Delves:GetAllDelves(force)
    if self._delveCache and not force then
        return self._delveCache
    end
    local maps = rawget(_G, "C_Map")
    local poiNs = rawget(_G, "C_AreaPoiInfo")
    local entries = {}
    self._delveCache = entries
    if type(maps) ~= "table" or type(poiNs) ~= "table"
        or type(poiNs.GetDelvesForMap) ~= "function"
        or type(poiNs.GetAreaPOIInfo) ~= "function" then
        return entries
    end

    local mapQueue = {}
    local queued = {}
    local function Enqueue(mapID, depth)
        mapID = ReadNumber(mapID)
        if not mapID or mapID <= 0 or queued[mapID] or #mapQueue >= 400 then
            return
        end
        queued[mapID] = true
        mapQueue[#mapQueue + 1] = { mapID = mapID, depth = depth or 0 }
    end
    if type(maps.GetFallbackWorldMapID) == "function" then
        Enqueue(SafeCall(maps.GetFallbackWorldMapID), 0)
    end
    Enqueue(PlayerMapID(), 0)
    if #mapQueue == 0 then
        return entries
    end

    local ancestorCache = {}
    local function AncestorDepth(mapID)
        if ancestorCache[mapID] then
            return ancestorCache[mapID].depth
        end
        local ancestors = {}
        local current = mapID
        local depth = 0
        for _ = 1, 24 do
            if not current or current == 0 or ancestors[current] then
                break
            end
            ancestors[current] = true
            depth = depth + 1
            local info = MapInfo(current)
            local parent = info and ReadNumber(info.parentMapID) or nil
            if not parent or parent == 0 or parent == current then
                break
            end
            current = parent
        end
        ancestorCache[mapID] = { depth = depth, ancestors = ancestors }
        return depth
    end
    local function SharesChain(a, b)
        if a == b then
            return true
        end
        AncestorDepth(a)
        AncestorDepth(b)
        local aInfo, bInfo = ancestorCache[a], ancestorCache[b]
        if not aInfo or not bInfo then
            return false
        end
        for mapID in pairs(aInfo.ancestors) do
            if bInfo.ancestors[mapID] then
                return true
            end
        end
        return false
    end

    local candidates = {}
    local scanned = {}
    local cursor = 1
    while cursor <= #mapQueue do
        local node = mapQueue[cursor]
        cursor = cursor + 1
        local mapID = node.mapID
        if not scanned[mapID] then
            scanned[mapID] = true
            local poiIDs = SafeCall(poiNs.GetDelvesForMap, mapID)
            if type(poiIDs) == "table" then
                for _, poiID in ipairs(poiIDs) do
                    local info = SafeCall(poiNs.GetAreaPOIInfo, mapID, poiID)
                    local entry = BuildDelveEntry(mapID, poiID, info)
                    if entry then
                        candidates[#candidates + 1] = entry
                    end
                end
            end
            if type(maps.GetMapChildrenInfo) == "function" and node.depth < 4 then
                local children = SafeCall(maps.GetMapChildrenInfo, mapID, nil, false)
                if type(children) ~= "table" or #children == 0 then
                    children = SafeCall(maps.GetMapChildrenInfo, mapID, nil, true)
                end
                if type(children) == "table" then
                    for _, child in ipairs(children) do
                        if type(child) == "table" then
                            local childID = ReadNumber(child.mapID)
                            if childID and childID ~= mapID then
                                Enqueue(childID, node.depth + 1)
                            end
                        end
                    end
                end
            end
        end
    end

    local deduped = {}
    for _, candidate in ipairs(candidates) do
        local matchIndex
        for index, existing in ipairs(deduped) do
            if candidate.name == existing.name and SharesChain(candidate.zoneID, existing.zoneID) then
                matchIndex = index
                break
            end
        end
        if not matchIndex then
            deduped[#deduped + 1] = candidate
        else
            local existing = deduped[matchIndex]
            local candidateDepth = AncestorDepth(candidate.zoneID)
            local existingDepth = AncestorDepth(existing.zoneID)
            if candidateDepth > existingDepth then
                deduped[matchIndex] = candidate
            end
        end
    end

    table.sort(deduped, function(a, b)
        if a.isBountiful ~= b.isBountiful then
            return a.isBountiful == true
        end
        local az = (a.zoneName or "") .. " " .. (a.name or "")
        local bz = (b.zoneName or "") .. " " .. (b.name or "")
        return az < bz
    end)
    for index, entry in ipairs(deduped) do
        entries[index] = entry
    end
    return entries
end

function Delves:ClearCache()
    self._delveCache = nil
    self._entranceMarkerCache = nil
end

local function MapParentID(mapID)
    local maps = rawget(_G, "C_Map")
    if type(maps) ~= "table" or type(maps.GetMapInfo) ~= "function" then
        return nil
    end
    local info = SafeCall(maps.GetMapInfo, mapID)
    if type(info) ~= "table" then
        return nil
    end
    local parent = ReadNumber(info.parentMapID)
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
    for _ = 1, 12 do
        current = MapParentID(current)
        if not current or seen[current] then
            return false
        end
        seen[current] = true
        if current == ancestorID then
            return true
        end
    end
    return false
end

local function ProjectDelveToMap(sourceMapID, x, y, targetMapID)
    local maps = rawget(_G, "C_Map")
    if type(maps) ~= "table" or type(maps.GetWorldPosFromMapPos) ~= "function"
        or type(maps.GetMapPosFromWorldPos) ~= "function" then
        return nil
    end
    local vector
    local createVector = rawget(_G, "CreateVector2D")
    if type(createVector) == "function" then
        local ok, built = pcall(createVector, x, y)
        if ok then
            vector = built
        end
    end
    if not vector then
        vector = { x = x, y = y, GetXY = function(self) return self.x, self.y end }
    end
    local okWorld, continentID, worldPos = pcall(maps.GetWorldPosFromMapPos, sourceMapID, vector)
    if not okWorld or not continentID or not worldPos then
        return nil
    end
    local okPos, returnedMapID, mapPos = pcall(maps.GetMapPosFromWorldPos, continentID, worldPos, targetMapID)
    if not okPos or not mapPos then
        return nil
    end
    local returned = ReadNumber(returnedMapID)
    if returned and returned ~= targetMapID then
        return nil
    end
    local px, py
    if type(mapPos.GetXY) == "function" then
        local okXY, vx, vy = pcall(mapPos.GetXY, mapPos)
        if okXY then
            px, py = ReadNumber(vx), ReadNumber(vy)
        end
    end
    if not px or not py then
        px, py = ReadNumber(mapPos.x), ReadNumber(mapPos.y)
    end
    if not px or not py or px < -0.02 or px > 1.02 or py < -0.02 or py > 1.02 then
        return nil
    end
    return math.max(0, math.min(1, px)), math.max(0, math.min(1, py))
end

function Delves:GetEntranceMarkersForMap(targetMapID)
    targetMapID = ReadNumber(targetMapID)
    if not targetMapID or targetMapID <= 0 then
        return {}
    end
    self._entranceMarkerCache = self._entranceMarkerCache or {}
    local cached = self._entranceMarkerCache[targetMapID]
    if cached then
        return cached
    end
    local markers = {}
    for _, delve in ipairs(self:GetAllDelves()) do
        local sourceMapID = ReadNumber(delve.zoneID)
        local x, y = ReadNumber(delve.x), ReadNumber(delve.y)
        if sourceMapID and sourceMapID > 0 and x and y then
            local px, py
            if sourceMapID == targetMapID then
                px, py = x, y
            elseif IsAncestorMap(sourceMapID, targetMapID) then
                px, py = ProjectDelveToMap(sourceMapID, x, y, targetMapID)
            end
            if px and py then
                markers[#markers + 1] = {
                    delve = delve,
                    name = delve.name or "",
                    zoneName = delve.zoneName or "",
                    isBountiful = delve.isBountiful == true,
                    areaPoiID = delve.areaPoiID,
                    sourceMapID = sourceMapID,
                    sourceX = x,
                    sourceY = y,
                    x = px,
                    y = py,
                }
            end
        end
    end
    self._entranceMarkerCache[targetMapID] = markers
    return markers
end

function Delves:SelectDelve(delve)
    if type(delve) ~= "table" then
        self._pendingSelection = nil
        return
    end
    self._pendingSelection = {
        zoneID = delve.zoneID,
        areaPoiID = delve.areaPoiID,
        name = delve.name,
    }
end

function Delves:ConsumeSelectedDelve()
    local delve = self._pendingSelection
    self._pendingSelection = nil
    return delve
end

function Delves:GetCurrentDelve()
    local instanceName = CurrentInstanceName()
    if not instanceName or instanceName == "" then
        return nil
    end
    local maps = rawget(_G, "C_Map")
    local poiNs = rawget(_G, "C_AreaPoiInfo")
    if type(maps) ~= "table" or type(poiNs) ~= "table" then
        return nil
    end
    local zoneID = PlayerMapID()
    for _ = 1, 12 do
        if not zoneID or zoneID == 0 then
            break
        end
        if type(poiNs.GetDelvesForMap) == "function" and type(poiNs.GetAreaPOIInfo) == "function" then
            local poiIDs = SafeCall(poiNs.GetDelvesForMap, zoneID)
            if type(poiIDs) == "table" then
                for _, poiID in ipairs(poiIDs) do
                    local info = SafeCall(poiNs.GetAreaPOIInfo, zoneID, poiID)
                    if type(info) == "table" and info.name == instanceName then
                        return BuildDelveEntry(zoneID, poiID, info)
                    end
                end
            end
        end
        local info = MapInfo(zoneID)
        local parent = info and ReadNumber(info.parentMapID) or nil
        if not parent or parent == 0 or parent == zoneID then
            break
        end
        zoneID = parent
    end
    return nil
end

function Delves:IsInBountifulDelve()
    if not self:IsInDelve() then
        return false
    end
    local current = self:GetCurrentDelve()
    return current ~= nil and current.isBountiful == true
end

function Delves:GetCompanionProgress()
    local ui = rawget(_G, "C_DelvesUI")
    local gossip = rawget(_G, "C_GossipInfo")
    if type(ui) ~= "table" or type(ui.GetFactionForCompanion) ~= "function"
        or type(gossip) ~= "table"
        or type(gossip.GetFriendshipReputationRanks) ~= "function"
        or type(gossip.GetFriendshipReputation) ~= "function" then
        return nil
    end
    local factionID = ReadNumber(SafeCall(ui.GetFactionForCompanion, nil))
    if not factionID or factionID <= 0 then
        return nil
    end
    local ranks = SafeCall(gossip.GetFriendshipReputationRanks, factionID)
    local rep = SafeCall(gossip.GetFriendshipReputation, factionID)
    if type(ranks) ~= "table" or type(rep) ~= "table" then
        return nil
    end
    local factionData
    local repNs = rawget(_G, "C_Reputation")
    if type(repNs) == "table" and type(repNs.GetFactionDataByID) == "function" then
        factionData = SafeCall(repNs.GetFactionDataByID, factionID)
    end
    local level = ReadNumber(ranks.currentLevel) or 0
    local maxLevel = ReadNumber(ranks.maxLevel) or 0
    local standing = ReadNumber(rep.standing) or 0
    local reactionThreshold = ReadNumber(rep.reactionThreshold) or 0
    local nextThreshold = ReadNumber(rep.nextThreshold)
    local isMaxLevel = nextThreshold == nil
    local currentExperience = isMaxLevel and 1 or math.max(standing - reactionThreshold, 0)
    local nextLevelAt = isMaxLevel and 1 or math.max((nextThreshold or reactionThreshold) - reactionThreshold, 1)
    return {
        factionID = factionID,
        name = (type(factionData) == "table" and type(factionData.name) == "string"
            and factionData.name ~= "") and factionData.name or L.WM_DG_DELVES_COMPANION_TITLE,
        level = level,
        maxLevel = maxLevel,
        currentExperience = currentExperience,
        nextLevelAt = nextLevelAt,
        totalExperience = standing,
        isMaxLevel = isMaxLevel,
    }
end

function Delves:GetCompanionSetup()
    local setup = {
        roleKnown = false,
        roleSet = false,
        roleName = nil,
        flavorName = nil,
        combatName = nil,
        utilityName = nil,
    }
    local ui = rawget(_G, "C_DelvesUI")
    local traits = rawget(_G, "C_Traits")
    if type(ui) ~= "table" or type(traits) ~= "table"
        or type(ui.GetTraitTreeForCompanion) ~= "function"
        or type(traits.GetConfigIDByTreeID) ~= "function" then
        return setup
    end
    local treeID = ReadNumber(SafeCall(ui.GetTraitTreeForCompanion, nil))
    if not treeID or treeID == 0 then
        return setup
    end
    local configID = ReadNumber(SafeCall(traits.GetConfigIDByTreeID, treeID))
    if not configID then
        return setup
    end
    local function ReadNodeName(nodeID)
        nodeID = ReadNumber(nodeID)
        if not nodeID or nodeID == 0 or type(traits.GetNodeInfo) ~= "function" then
            return nil, false
        end
        local nodeInfo = SafeCall(traits.GetNodeInfo, configID, nodeID)
        if type(nodeInfo) ~= "table" then
            return nil, false
        end
        if not nodeInfo.activeEntry or not nodeInfo.activeEntry.entryID then
            return nil, false
        end
        local entryID = nodeInfo.activeEntry.entryID
        if type(traits.GetEntryInfo) ~= "function" then
            return nil, true
        end
        local entryInfo = SafeCall(traits.GetEntryInfo, configID, entryID)
        if type(entryInfo) ~= "table" then
            return nil, true
        end
        local name
        if entryInfo.definitionID and type(traits.GetDefinitionInfo) == "function" then
            local definitionInfo = SafeCall(traits.GetDefinitionInfo, entryInfo.definitionID)
            if type(definitionInfo) == "table" then
                local spellID = definitionInfo.overriddenSpellID or definitionInfo.spellID
                if spellID then
                    name = ReadSpellName(spellID)
                end
            end
        end
        if not name and entryInfo.subTreeID and type(traits.GetSubTreeInfo) == "function" then
            local subtree = SafeCall(traits.GetSubTreeInfo, configID, entryInfo.subTreeID)
            if type(subtree) == "table" and type(subtree.name) == "string" and subtree.name ~= "" then
                name = subtree.name
            end
        end
        return name, true
    end

    if type(ui.GetRoleNodeForCompanion) == "function" then
        local roleNodeID = SafeCall(ui.GetRoleNodeForCompanion, nil)
        if ReadNumber(roleNodeID) then
            setup.roleKnown = true
            local roleName, hasEntry = ReadNodeName(roleNodeID)
            if hasEntry then
                setup.roleSet = true
                setup.roleName = roleName
            end
        end
    end
    if type(ui.GetFlavorNodeForCompanion) == "function" then
        setup.flavorName = ReadNodeName(SafeCall(ui.GetFlavorNodeForCompanion, nil))
    end
    local enum = rawget(_G, "Enum")
    local curioTypes = type(enum) == "table" and enum.CurioType or nil
    if type(curioTypes) == "table" and type(ui.GetCurioNodeForCompanion) == "function" then
        setup.combatName = ReadNodeName(SafeCall(ui.GetCurioNodeForCompanion, curioTypes.Combat, nil))
        setup.utilityName = ReadNodeName(SafeCall(ui.GetCurioNodeForCompanion, curioTypes.Utility, nil))
    end
    return setup
end

function Delves:HasBountyBuff()
    if InCombat() then
        return false
    end
    local auras = rawget(_G, "C_UnitAuras")
    if type(auras) ~= "table" or type(auras.GetBuffDataByIndex) ~= "function" then
        return false
    end
    for index = 1, 40 do
        local aura = SafeCall(auras.GetBuffDataByIndex, "player", index)
        if type(aura) ~= "table" then
            break
        end
        local spellID = ReadNumber(aura.spellId) or ReadNumber(aura.spellID)
        if spellID == BOUNTY_BUFF_SPELL_ID then
            return true
        end
    end
    return false
end

function Delves:GetResources()
    local keyInfo = CurrencyInfo(COFFER_KEY_CURRENCY)
    local shardInfo = CurrencyInfo(COFFER_SHARD_CURRENCY)
    local keys = ReadNumber(keyInfo and keyInfo.quantity) or 0
    local shardOwned = ReadNumber(shardInfo and shardInfo.quantity) or 0
    local shardEarned = ReadNumber(shardInfo and shardInfo.quantityEarnedThisWeek) or 0
    local shardMax = ReadNumber(shardInfo and shardInfo.maxWeeklyQuantity) or 0

    local gildedLooted, gildedMax
    local widgetNs = rawget(_G, "C_UIWidgetManager")
    if type(widgetNs) == "table" and type(widgetNs.GetSpellDisplayVisualizationInfo) == "function" then
        local widget = SafeCall(widgetNs.GetSpellDisplayVisualizationInfo, GILDED_STASH_WIDGET)
        local tooltip = type(widget) == "table" and type(widget.spellInfo) == "table"
            and widget.spellInfo.tooltip or nil
        if type(tooltip) == "string" then
            local current, maximum = tooltip:match("(%d+)%s*/%s*(%d+)")
            gildedLooted = ReadNumber(tonumber(current))
            gildedMax = ReadNumber(tonumber(maximum))
        end
    end

    local bountyLooted = false
    local questLog = rawget(_G, "C_QuestLog")
    if type(questLog) == "table" and type(questLog.IsQuestFlaggedCompleted) == "function" then
        local ok, completed = pcall(questLog.IsQuestFlaggedCompleted, BOUNTY_QUEST_ID)
        bountyLooted = ok and completed == true
    end

    return {
        keys = keys,
        shardOwned = shardOwned,
        shardEarned = shardEarned,
        shardMax = shardMax,
        gildedLooted = gildedLooted,
        gildedMax = gildedMax,
        bountyCount = ItemCount(BOUNTY_ITEM_ID),
        bountyName = ItemName(BOUNTY_ITEM_ID, L.WM_DG_DELVES_BOUNTY_FALLBACK),
        bountyLooted = bountyLooted,
        bountyBuff = self:HasBountyBuff(),
        nemesisCount = ItemCount(NEMESIS_ITEM_ID),
        nemesisName = ItemName(NEMESIS_ITEM_ID, L.WM_DG_DELVES_NEMESIS_FALLBACK),
    }
end

function Delves:GetVaultActivities()
    local rewardsNs = rawget(_G, "C_WeeklyRewards")
    if type(rewardsNs) ~= "table" or type(rewardsNs.GetActivities) ~= "function" then
        return {}
    end
    local enum = rawget(_G, "Enum")
    local activityType = WORLD_ACTIVITY_TYPE
    if type(enum) == "table" and type(enum.WeeklyRewardsActivity) == "table"
        and enum.WeeklyRewardsActivity.World then
        activityType = enum.WeeklyRewardsActivity.World
    end
    local activities = SafeCall(rewardsNs.GetActivities, activityType)
    local result = {}
    if type(activities) ~= "table" then
        return result
    end
    for _, activity in ipairs(activities) do
        if type(activity) == "table" then
            result[#result + 1] = {
                progress = ReadNumber(activity.progress) or 0,
                threshold = ReadNumber(activity.threshold) or 0,
                level = ReadNumber(activity.level) or 0,
                id = activity.id,
            }
        end
    end
    return result
end

function Delves:HasAvailableVaultRewards()
    local rewardsNs = rawget(_G, "C_WeeklyRewards")
    if type(rewardsNs) ~= "table" or type(rewardsNs.HasAvailableRewards) ~= "function" then
        return false
    end
    local ok, available = pcall(rewardsNs.HasAvailableRewards)
    return ok and available == true
end

function Delves:OpenVault()
    local addonNs = rawget(_G, "C_AddOns")
    if type(addonNs) == "table" and type(addonNs.LoadAddOn) == "function" then
        pcall(addonNs.LoadAddOn, "Blizzard_WeeklyRewards")
    end
    local frame = rawget(_G, "WeeklyRewardsFrame")
    if frame and type(frame.Show) == "function" then
        local ok = pcall(frame.Show, frame)
        if ok then
            return true
        end
    end
    return false
end

function Delves:GetReminderState()
    local list = {}
    if not self:IsInDelve() or self:IsDelveComplete() then
        return list
    end
    local setup = self:GetCompanionSetup()
    if setup.roleKnown and not setup.roleSet and not IsGroupFollower() then
        list[#list + 1] = {
            key = "role",
            text = L.WM_DG_DELVES_REMINDER_ROLE,
            badge = L.WM_DG_DELVES_HUD_ROLE,
        }
    end
    local resources = self:GetResources()
    local bountiful = self:IsInBountifulDelve()
    if bountiful and resources.keys <= 0 then
        list[#list + 1] = {
            key = "keys",
            text = L.WM_DG_DELVES_REMINDER_KEYS,
            badge = L.WM_DG_DELVES_HUD_NO_KEY,
        }
    end
    if bountiful and resources.bountyCount > 0 and not resources.bountyBuff then
        list[#list + 1] = {
            key = "bounty",
            text = string.format(L.WM_DG_DELVES_REMINDER_BOUNTY, resources.bountyName),
            badge = L.WM_DG_DELVES_HUD_BOUNTY,
        }
    end
    if bountiful and resources.nemesisCount > 0 and resources.bountyCount <= 0
        and not resources.bountyLooted and not resources.bountyBuff then
        list[#list + 1] = {
            key = "nemesis",
            text = string.format(L.WM_DG_DELVES_REMINDER_NEMESIS, resources.bountyName, resources.nemesisName),
            badge = L.WM_DG_DELVES_HUD_NEMESIS,
        }
    end
    return list
end

function Delves:GetReminders()
    local reminders = {}
    for _, item in ipairs(self:GetReminderState()) do
        reminders[#reminders + 1] = item.text
    end
    return reminders
end

function Delves:LeaveDelve()
    if not self:IsInDelve() then
        return false, L.WM_DG_DELVES_LEAVE_NOT_IN
    end
    if InCombat() then
        return false, L.WM_DG_DELVES_LEAVE_COMBAT
    end
    local party = rawget(_G, "C_PartyInfo")
    if type(party) ~= "table" or type(party.DelveTeleportOut) ~= "function" then
        return false, L.WM_DG_DELVES_LEAVE_UNAVAILABLE
    end
    local ok = pcall(party.DelveTeleportOut)
    if not ok then
        return false, L.WM_DG_DELVES_LEAVE_UNAVAILABLE
    end
    return true, L.WM_DG_DELVES_LEAVE_OK
end

function Delves:NavigateTo(ctx, delve)
    if type(delve) ~= "table" or not delve.zoneID or not delve.areaPoiID then
        return false
    end
    if not Dungeon or type(Dungeon.NavigateToPosition) ~= "function" then
        return false
    end
    return Dungeon:NavigateToPosition(ctx, delve.zoneID, delve.x or 0, delve.y or 0,
        delve.name or "", L.WM_DG_DELVES_WAYPOINT_OK_FMT)
end

function Delves:TryFastTier(targetTier)
    if InCombat() then
        return false
    end
    targetTier = tonumber(targetTier) or 11
    if targetTier < 1 then
        targetTier = 1
    elseif targetTier > 11 then
        targetTier = 11
    end
    local ui = rawget(_G, "C_DelvesUI")
    if type(ui) ~= "table" or type(ui.GetDelveEntranceTiers) ~= "function"
        or type(ui.SelectDelveEntranceTier) ~= "function" then
        return false
    end
    local enum = rawget(_G, "Enum")
    local delveType = type(enum) == "table" and type(enum.TieredEntranceType) == "table"
        and enum.TieredEntranceType.Delve or nil
    if type(ui.GetTieredEntranceType) == "function" then
        local entranceType = SafeCall(ui.GetTieredEntranceType)
        if entranceType == nil then
            return false
        end
        if delveType and entranceType ~= delveType then
            return false
        end
    end
    local tiers = SafeCall(ui.GetDelveEntranceTiers)
    if type(tiers) ~= "table" then
        return false
    end
    local selectedTier
    for _, tierInfo in ipairs(tiers) do
        if type(tierInfo) == "table" and tierInfo.unlocked then
            local tier = ReadNumber(tierInfo.tier)
            if tier and tier <= targetTier and (not selectedTier or tier > selectedTier) then
                selectedTier = tier
            end
        end
    end
    if not selectedTier then
        return false
    end
    local ok = pcall(ui.SelectDelveEntranceTier, selectedTier)
    return ok == true, selectedTier
end

-- In-delve helper HUD --------------------------------------------------------

local function EnsureHud(helper)
    if helper.hud then
        return helper.hud
    end
    if Delves._hud and Delves._hud.frame then
        helper.hud = Delves._hud
        return helper.hud
    end
    local UI = GetUI()
    if not UI or type(UI.CreatePanel) ~= "function" then
        return nil
    end
    local okFrame, frame = pcall(UI.CreatePanel, UI, UIParent, {
        name = "WarbandMateDelveHud",
        width = 330,
        height = 96,
        point = "TOP",
        relativeTo = UIParent,
        relativePoint = "TOP",
        x = 0,
        y = -110,
        variant = "panel",
    })
    if not okFrame or not frame then
        return nil
    end
    CallMethod(frame, "SetFrameStrata", "MEDIUM")
    local hud = { frame = frame }
    hud.title = UI:CreateLabel(frame, {
        kind = "bodyStrong",
        color = "value",
        text = "",
        x = 12,
        y = -8,
        width = 188,
        wrap = false,
    })
    hud.tier = UI:CreateLabel(frame, {
        kind = "muted",
        color = "muted",
        text = "",
        point = "TOPRIGHT",
        relativeTo = frame,
        relativePoint = "TOPRIGHT",
        x = -12,
        y = -10,
        width = 116,
        align = "right",
        wrap = false,
    })
    hud.companion = UI:CreateLabel(frame, {
        kind = "secondary",
        color = "muted",
        text = "",
        x = 12,
        y = -29,
        width = 188,
        wrap = false,
    })
    hud.xp = UI:CreateLabel(frame, {
        kind = "secondary",
        color = "muted",
        text = "",
        point = "TOPRIGHT",
        relativeTo = frame,
        relativePoint = "TOPRIGHT",
        x = -12,
        y = -29,
        width = 116,
        align = "right",
        wrap = false,
    })
    if type(UI.CreateProgressBar) == "function" then
        local okBar, bar = pcall(UI.CreateProgressBar, UI, frame, {
            x = 12,
            y = -48,
            width = 190,
            height = 14,
            variant = "bar",
            text = "",
        })
        if okBar and bar then
            hud.bar = bar
        end
    end
    hud.warning = UI:CreateLabel(frame, {
        kind = "secondary",
        color = "muted",
        text = "",
        x = 12,
        y = -71,
        width = 306,
        height = 22,
        wrap = true,
    })
    hud.leave = UI:CreateButton(frame, {
        text = L.WM_DG_DELVES_LEAVE,
        width = 96,
        height = 22,
        variant = "default",
        point = "TOPRIGHT",
        relativeTo = frame,
        relativePoint = "TOPRIGHT",
        x = -10,
        y = -41,
        onClick = function()
            local active = Delves._helper
            if not active then
                return
            end
            local okLeave, message = Delves:LeaveDelve()
            PrintMessage(active.ctx, message)
            if okLeave then
                Delves:RefreshHelper(false)
            end
        end,
    })
    hud.frame:Hide()
    helper.hud = hud
    Delves._hud = hud
    return hud
end

function Delves:RefreshHelper(checkReminders)
    local helper = self._helper
    if not helper or not helper.ctx or helper.ctx.active == false then
        return
    end
    local hud = EnsureHud(helper)
    if not hud then
        return
    end
    local inDelve = self:IsInDelve()
    if not inDelve then
        SetShown(hud.frame, false)
        helper.wasInDelve = false
        return
    end
    SetShown(hud.frame, true)
    local name = CurrentInstanceName() or L.WM_DG_DELVES_HUD_UNKNOWN
    SetText(hud.title, name)
    local meta = {}
    local tier = self:GetCurrentTier()
    if tier and tier > 0 then
        meta[#meta + 1] = string.format(L.WM_DG_DELVES_HUD_TIER_FMT, tier)
    end
    local lives = self:GetLivesRemaining()
    if lives then
        meta[#meta + 1] = string.format(L.WM_DG_DELVES_HUD_LIVES_FMT, lives)
    end
    SetText(hud.tier, table.concat(meta, " · "))

    local showCompanion = GetOption(helper.ctx, "delveCompanion", true) ~= false
    SetShown(hud.companion, showCompanion)
    SetShown(hud.xp, showCompanion)
    SetShown(hud.bar, showCompanion and hud.bar ~= nil)
    if showCompanion then
        local progress = self:GetCompanionProgress()
        if progress then
            local companionText = progress.isMaxLevel
                and string.format(L.WM_DG_DELVES_COMPANION_MAX_FMT, progress.name, progress.level)
                or string.format(L.WM_DG_DELVES_COMPANION_LEVEL_FMT, progress.name, progress.level)
            SetText(hud.companion, companionText)
            if progress.isMaxLevel then
                if hud.bar and hud.bar.SetValue then
                    hud.bar:SetValue(1, L.WM_DG_DELVES_COMPANION_MAX_XP)
                end
                SetText(hud.xp, L.WM_DG_DELVES_COMPANION_MAX_XP)
            else
                local needed = math.max(progress.nextLevelAt or 1, 1)
                local current = math.max(progress.currentExperience or 0, 0)
                local xpText = string.format(L.WM_DG_DELVES_COMPANION_XP_FMT, math.floor(current), math.floor(needed))
                if hud.bar and hud.bar.SetValue then
                    hud.bar:SetValue(current / needed, xpText)
                end
                SetText(hud.xp, xpText)
            end
        else
            SetText(hud.companion, L.WM_DG_DELVES_COMPANION_NONE)
            SetText(hud.xp, "")
            if hud.bar and hud.bar.SetValue then
                hud.bar:SetValue(0, "")
            end
        end
    end

    local showReminders = GetOption(helper.ctx, "delveReminders", true) ~= false
    local reminderState = showReminders and not self:IsDelveComplete() and self:GetReminderState() or {}
    if showReminders then
        local badges = {}
        for _, item in ipairs(reminderState) do
            if item.badge then
                badges[#badges + 1] = item.badge
            end
        end
        SetText(hud.warning, table.concat(badges, " · "))
    else
        SetText(hud.warning, "")
    end
    EnableButton(hud.leave, not InCombat())

    if checkReminders and not helper.wasInDelve and showReminders then
        for _, item in ipairs(reminderState) do
            PrintMessage(helper.ctx, L.WM_DG_DELVES_REMINDER_PREFIX .. tostring(item.text or ""))
        end
    end
    helper.wasInDelve = true
end

function Delves:OnOptionChanged()
    if self._helper then
        self:RefreshHelper(false)
    end
end

function Delves:TryFastEnterFromEvent(ctx, interactionType)
    if not ctx or ctx.active == false then
        return
    end
    if GetOption(ctx, "delveFastEnter", false) ~= true then
        return
    end
    local enum = rawget(_G, "Enum")
    local expected = type(enum) == "table" and type(enum.PlayerInteractionType) == "table"
        and enum.PlayerInteractionType.TieredEntrance or nil
    if expected and interactionType ~= expected then
        return
    end
    if not expected and interactionType == nil then
        return
    end
    local targetTier = tonumber(GetOption(ctx, "delveFastTier", 11)) or 11
    return self:TryFastTier(targetTier)
end

function Delves:ActivateHelper(ctx)
    self:DeactivateHelper()
    local helper = {
        ctx = ctx,
        module = ctx and ctx.module or nil,
        wasInDelve = false,
    }
    self._helper = helper
    EnsureHud(helper)
    if ctx and type(ctx.RegisterEvent) == "function" then
        for _, event in ipairs({
            "PLAYER_ENTERING_WORLD",
            "ZONE_CHANGED_NEW_AREA",
            "ACTIVE_DELVE_DATA_UPDATE",
            "DELVES_ACCOUNT_DATA_ELEMENT_CHANGED",
            "UPDATE_FACTION",
            "TRAIT_CONFIG_UPDATED",
            "PLAYER_EQUIPMENT_CHANGED",
            "CURRENCY_DISPLAY_UPDATE",
            "QUEST_LOG_UPDATE",
            "WEEKLY_REWARDS_UPDATE",
            "PLAYER_REGEN_DISABLED",
            "PLAYER_REGEN_ENABLED",
        }) do
            ctx:RegisterEvent(event, function()
                self:RefreshHelper(true)
            end)
        end
        ctx:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, interactionType)
            self:TryFastEnterFromEvent(ctx, interactionType)
        end)
    end
    if ctx and type(ctx.NewTicker) == "function" then
        helper.ticker = ctx:NewTicker(1, function()
            self:RefreshHelper(false)
        end)
    end
    self:RefreshHelper(true)
end

function Delves:DeactivateHelper()
    local helper = self._helper
    if not helper then
        return
    end
    if helper.ticker and type(helper.ticker.Cancel) == "function" then
        pcall(helper.ticker.Cancel, helper.ticker)
    end
    if helper.hud and helper.hud.frame then
        SetShown(helper.hud.frame, false)
    end
    self._helper = nil
end
