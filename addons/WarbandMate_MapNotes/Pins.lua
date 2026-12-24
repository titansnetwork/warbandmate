local addonName, ns = ...

local L = ns.L
local Catalog = ns.Catalog
local MapPinsModule = ns.MapNotes

local Pins = {}
ns.Pins = Pins
local Actions = {}
ns.Actions = Actions

local CLUSTER_DISTANCE = 0.014
local DUNGEON_DEDUPE_DISTANCE = 0.02
local MAX_TOOLTIP_LINES = 8

local function GetService(name)
    if WarbandMateAPI and type(WarbandMateAPI.GetService) == "function" then
        return WarbandMateAPI:GetService(name)
    end
    return nil
end

local function GetUI()
    if WarbandMateAPI and type(WarbandMateAPI.GetUI) == "function" then
        local ok, ui = pcall(WarbandMateAPI.GetUI, WarbandMateAPI)
        if ok and ui then
            return ui
        end
    end
    return nil
end

local function Notify(message, ctx)
    if not message or message == "" then
        return
    end
    if ctx and type(ctx.Print) == "function" then
        ctx:Print(message)
    elseif WarbandMateAPI and type(WarbandMateAPI.Print) == "function" then
        pcall(WarbandMateAPI.Print, WarbandMateAPI, message)
    end
end

function Actions.OpenMap(node, ctx)
    if not node then
        return false
    end
    local service = GetService("mapPins")
    local opened = false
    if service and type(service.OpenMap) == "function" then
        opened = service:OpenMap(node.mapID) and true or false
    end
    if not opened then
        Notify(L.WM_MN_MSG_MAP_OPEN_FAILED, ctx)
    end
    return opened
end

function Actions.OpenInstance(node, ctx)
    local instance = Catalog:GetNodeInstance(node)
    if not instance then
        return false
    end
    local module = WarbandMateAPI and type(WarbandMateAPI.GetModule) == "function"
        and WarbandMateAPI:GetModule("dungeon") or nil
    if not module then
        return false
    end
    local service = GetService("dungeon")
    if service and type(service.SetSelectedInstance) == "function" then
        pcall(service.SetSelectedInstance, service, module, instance.id)
    end
    local ui = GetUI()
    if ui and type(ui.OpenTab) == "function" then
        pcall(ui.OpenTab, ui, "dungeon")
    end
    if ui and type(ui.ShowModuleSubtab) == "function" then
        pcall(ui.ShowModuleSubtab, ui, module, "dungeon.route")
    end
    if WarbandMateAPI and type(WarbandMateAPI.RequestRefresh) == "function" then
        pcall(WarbandMateAPI.RequestRefresh, WarbandMateAPI)
    end
    return true
end

function Actions.OpenProfessionPage(node, ctx)
    if not node or not node.professionKey then
        return false
    end
    local ui = GetUI()
    if not ui or type(ui.OpenTab) ~= "function" then
        return false
    end
    local service = GetService("professions")
    if service and type(service.SetSelectedProfession) == "function" then
        pcall(service.SetSelectedProfession, service, node.professionKey)
    end
    local target = tostring(node.professionKey)
    local opened = pcall(ui.OpenTab, ui, target) and true or false
    if opened and WarbandMateAPI and type(WarbandMateAPI.RequestRefresh) == "function" then
        pcall(WarbandMateAPI.RequestRefresh, WarbandMateAPI)
    end
    return opened
end

function Actions.OpenTeleportPage(node, ctx)
    local ui = GetUI()
    if ui and type(ui.OpenTab) == "function" then
        return pcall(ui.OpenTab, ui, "teleport") and true or false
    end
    return false
end

function Actions.OpenDetails(node, ctx)
    if not node then
        return false
    end
    if MapPinsModule and type(MapPinsModule.SelectNode) == "function" then
        MapPinsModule:SelectNode(node.key)
    end
    return Actions.OpenView(ctx)
end

function Actions.OpenView(ctx)
    local module = WarbandMateAPI and type(WarbandMateAPI.GetModule) == "function"
        and WarbandMateAPI:GetModule("mapnotes") or nil
    local ui = GetUI()
    if ui and type(ui.OpenTab) == "function" then
        pcall(ui.OpenTab, ui, "mapnotes")
    end
    if module and ui and type(ui.ShowModuleSubtab) == "function" then
        pcall(ui.ShowModuleSubtab, ui, module, "mapnotes.search")
    end
    if WarbandMateAPI and type(WarbandMateAPI.RequestRefresh) == "function" then
        pcall(WarbandMateAPI.RequestRefresh, WarbandMateAPI)
    end
    return true
end

function Actions.OpenClusterDetails(nodes, ctx)
    if type(nodes) ~= "table" or #nodes == 0 then
        return false
    end
    if #nodes == 1 then
        return Actions.OpenNode(nodes[1], ctx)
    end
    if MapPinsModule and type(MapPinsModule.SelectCluster) == "function" then
        MapPinsModule:SelectCluster(nodes)
    elseif MapPinsModule and type(MapPinsModule.SelectNode) == "function" then
        MapPinsModule:SelectNode(nodes[1].key)
    end
    return Actions.OpenView(ctx)
end



function Actions.OpenNode(node, ctx)
    if not node then
        return false
    end
    if node.category == "instances" then
        local instance = Catalog:ResolveInstance(node)
        if instance and (node.subtype == "dungeon" or node.subtype == "raid"
            or node.subtype == "lfr" or node.subtype == "multi") then
            if Actions.OpenInstance(node, ctx) then
                return true
            end
        end
    end
    return Actions.OpenDetails(node, ctx)
end

local function WaypointFailureMessage(reason)
    if reason == "combat" then
        return L.WM_MN_MSG_WAYPOINT_COMBAT
    elseif reason == "map" or reason == "nomap" then
        return L.WM_MN_MSG_WAYPOINT_MAP
    end
    return L.WM_MN_MSG_WAYPOINT_FAILED
end

function Actions.SetWaypoint(node, ctx)
    if not node then
        return false
    end
    local title = Catalog:GetNodeName(node)
    local waypointService = GetService("waypoint")
    if waypointService and type(waypointService.SetWaypoint) == "function" then
        local ok, result = waypointService:SetWaypoint(node.mapID, node.x, node.y, title, nil)
        if ok then
            Notify(string.format(L.WM_MN_MSG_WAYPOINT_SET, title), ctx)
            return true
        end
        Notify(WaypointFailureMessage(result), ctx)
        return false
    end
    local mapPins = GetService("mapPins")
    if mapPins and type(mapPins.SetUserWaypoint) == "function" then
        local ok, reason = mapPins:SetUserWaypoint(node.mapID, node.x, node.y)
        if ok then
            Notify(string.format(L.WM_MN_MSG_WAYPOINT_SET, title), ctx)
            return true
        end
        Notify(WaypointFailureMessage(reason), ctx)
        return false
    end
    Notify(L.WM_MN_MSG_WAYPOINT_FAILED, ctx)
    return false
end

function Actions.CopyCoordinates(node, ctx)
    if not node then
        return false
    end
    local text = string.format("%s %s",
        Catalog:GetMapName(node.mapID),
        string.format(L.WM_MN_COORDS_FMT, (tonumber(node.x) or 0) * 100, (tonumber(node.y) or 0) * 100))
    local ui = GetUI()
    if ui and type(ui.ShowCopyDialog) == "function" then
        pcall(ui.ShowCopyDialog, ui, text)
    elseif WarbandMateAPI and type(WarbandMateAPI.CopyText) == "function" then
        pcall(WarbandMateAPI.CopyText, WarbandMateAPI, text)
    end
    Notify(L.WM_MN_MSG_COORDS_COPIED, ctx)
    return true
end

-- Dungeon entrance dedupe and clustering --------------------------------------

local function BuildDungeonCoverage(mapID)
    local service = GetService("dungeon")
    if not service or type(service.GetEntranceMarkersForMap) ~= "function" then
        return nil
    end
    local ok, markers = pcall(service.GetEntranceMarkersForMap, service, mapID)
    if not ok or type(markers) ~= "table" or #markers == 0 then
        return nil
    end
    local coverage = {}
    for _, marker in ipairs(markers) do
        local instanceID = tonumber(marker.instanceID)
        if instanceID then
            coverage[instanceID] = coverage[instanceID] or {}
            table.insert(coverage[instanceID], marker)
        end
    end
    return coverage
end

local function IsCoveredByDungeon(node, coverage)
    if not coverage or not node then
        return false
    end
    -- Only actual entrance markers are deduplicated; LFR/registrant, delve,
    -- passage and exit markers remain visible even when they share an ID.
    if node.subtype ~= "dungeon" and node.subtype ~= "raid" and node.subtype ~= "multi" then
        return false
    end
    local ids = node.instanceIDs
    if type(ids) ~= "table" or #ids == 0 then
        return false
    end
    for _, id in ipairs(ids) do
        local markers = coverage[tonumber(id)]
        if not markers then
            return false
        end
        local near = false
        for _, marker in ipairs(markers) do
            local dx = (tonumber(marker.x) or 0) - (node.x or 0)
            local dy = (tonumber(marker.y) or 0) - (node.y or 0)
            if dx * dx + dy * dy <= DUNGEON_DEDUPE_DISTANCE * DUNGEON_DEDUPE_DISTANCE then
                near = true
                break
            end
        end
        if not near then
            return false
        end
    end
    return true
end

local function ClusterKey(node)
    local category = node.category or "other"
    if category == "professions" then
        return category .. ":" .. tostring(node.professionKey or node.subtype or node.type)
    end
    if category == "classHalls" then
        return category .. ":" .. tostring(node.classKey or node.subtype or node.type)
    end
    return category
end

local function SortTooltipNodes(nodes)
    table.sort(nodes, function(a, b)
        local an = string.lower(Catalog:GetNodeName(a) or "")
        local bn = string.lower(Catalog:GetNodeName(b) or "")
        if an ~= bn then
            return an < bn
        end
        return tostring(a.key) < tostring(b.key)
    end)
end

local function ClusterNodes(nodes)
    local clusters = {}
    local thresholdSq = CLUSTER_DISTANCE * CLUSTER_DISTANCE
    local groups = {}
    for _, node in ipairs(nodes or {}) do
        local groupKey = ClusterKey(node)
        local list = groups[groupKey]
        if not list then
            list = {}
            groups[groupKey] = list
            clusters[#clusters + 1] = { groupKey = groupKey, nodes = list, x = 0, y = 0 }
        end
        list[#list + 1] = node
    end
    local result = {}
    for _, group in ipairs(clusters) do
        local buckets = {}
        for _, node in ipairs(group.nodes) do
            local found
            for _, bucket in ipairs(buckets) do
                local dx = bucket.x - node.x
                local dy = bucket.y - node.y
                if dx * dx + dy * dy <= thresholdSq then
                    found = bucket
                    break
                end
            end
            if not found then
                found = { groupKey = group.groupKey, nodes = {}, x = node.x, y = node.y }
                buckets[#buckets + 1] = found
            end
            local count = #found.nodes
            found.x = (found.x * count + node.x) / (count + 1)
            found.y = (found.y * count + node.y) / (count + 1)
            found.nodes[#found.nodes + 1] = node
        end
        for _, bucket in ipairs(buckets) do
            SortTooltipNodes(bucket.nodes)
            bucket.primary = bucket.nodes[1]
            result[#result + 1] = bucket
        end
    end
    table.sort(result, function(a, b)
        if a.y ~= b.y then
            return a.y < b.y
        end
        if a.x ~= b.x then
            return a.x < b.x
        end
        return tostring(a.primary and a.primary.key or "") < tostring(b.primary and b.primary.key or "")
    end)
    return result
end

-- Tooltip and pin descriptors -------------------------------------------------

local function BuildSingleTooltip(node)
    local name = Catalog:GetNodeName(node)
    local lines = {}
    local categoryLabel = Catalog:GetCategoryLabel(node.category)
    local subtypeLabel = Catalog:GetSubtypeLabel(node)
    lines[#lines + 1] = categoryLabel .. " · " .. subtypeLabel
    local mapName = Catalog:GetMapName(node.mapID)
    lines[#lines + 1] = string.format("%s %s", mapName,
        string.format(L.WM_MN_TOOLTIP_COORDS_FMT, (node.x or 0) * 100, (node.y or 0) * 100))
    if node.category == "transport" then
        local linkName
        if node.linkMapID then
            linkName = Catalog:GetMapName(node.linkMapID)
        elseif type(node.linkMaps) == "table" and node.linkMaps[1] then
            linkName = Catalog:GetMapName(node.linkMaps[1])
        end
        if linkName then
            lines[#lines + 1] = string.format(L.WM_MN_TOOLTIP_LINK_FMT, linkName)
        end
    end
    if node.category == "instances" then
        local instance = Catalog:ResolveInstance(node)
        if instance then
            local locked = Catalog:GetLockoutLocked(node)
            lines[#lines + 1] = locked and L.WM_MN_STATUS_LOCKED or L.WM_MN_STATUS_READY
            local collected, total = Catalog:GetCollectionStats(node)
            if collected and total and total > 0 then
                lines[#lines + 1] = string.format(L.WM_MN_COLLECTION_FMT, collected, total)
            end
        end
    elseif node.category == "professions" and node.professionKey then
        lines[#lines + 1] = Catalog:GetProfessionLabel(node.professionKey)
    elseif node.category == "classHalls" and node.classKey then
        lines[#lines + 1] = Catalog:GetClassLabel(node.classKey)
    end
    if node.timeState == "conditional" then
        lines[#lines + 1] = L.WM_MN_TIMELINE_WARNING
    elseif node.timeState == "legacy" then
        lines[#lines + 1] = L.WM_MN_LEGACY_WARNING
    end
    if type(node.timeNote) == "string" and node.timeNote ~= "" then
        lines[#lines + 1] = node.timeNote
    end
    return {
        title = name,
        description = table.concat(lines, "\n"),
        footer = L.WM_MN_TOOLTIP_FOOTER,
        width = 340,
    }
end

local function BuildClusterTooltip(cluster)
    local nodes = cluster and cluster.nodes or {}
    if #nodes == 0 then
        return nil
    end
    if #nodes == 1 then
        return BuildSingleTooltip(nodes[1])
    end
    local lines = {}
    local shown = math.min(#nodes, MAX_TOOLTIP_LINES)
    for index = 1, shown do
        local node = nodes[index]
        local line = string.format("%s · %s",
            Catalog:GetNodeName(node), Catalog:GetSubtypeLabel(node))
        if node.timeState == "conditional" then
            line = line .. " (" .. L.WM_MN_TOOLTIP_TIMELINE_TAG .. ")"
        end
        lines[#lines + 1] = line
    end
    if #nodes > shown then
        lines[#lines + 1] = "..."
    end
    return {
        title = string.format(L.WM_MN_TOOLTIP_CLUSTER_TITLE_FMT, #nodes),
        description = table.concat(lines, "\n"),
        footer = L.WM_MN_TOOLTIP_FOOTER,
        width = 340,
    }
end

local function ChooseClusterIcon(cluster)
    local nodes = cluster.nodes or {}
    local primary = nodes[1]
    if cluster.groupKey == "instances" then
        for _, node in ipairs(nodes) do
            if node.subtype == "raid" or node.subtype == "lfr" then
                return "Interface\\MINIMAP\\Raid"
            end
        end
        for _, node in ipairs(nodes) do
            if node.subtype == "dungeon" then
                return "Interface\\MINIMAP\\Dungeon"
            end
        end
    end
    return Catalog:GetNodeIcon(primary)
end

local function IsClusterLocked(cluster)
    local nodes = cluster.nodes or {}
    if #nodes == 0 or cluster.groupKey ~= "instances" then
        return false
    end
    local anyInstance = false
    for _, node in ipairs(nodes) do
        if node.category == "instances" and Catalog:ResolveInstance(node) then
            anyInstance = true
            if not Catalog:GetLockoutLocked(node) then
                return false
            end
        end
    end
    return anyInstance
end

local function ClusterColor(cluster)
    if IsClusterLocked(cluster) then
        return { 0.55, 0.55, 0.55, 1 }
    end
    local nodes = cluster.nodes or {}
    local primary = nodes[1]
    if primary and primary.category == "classHalls" and primary.classKey then
        return Catalog:GetClassColor(primary.classKey)
    end
    return nil
end

local function OnClusterClick(cluster)
    local nodes = cluster and cluster.nodes or {}
    if #nodes == 1 then
        local node = nodes[1]
        if Actions.OpenNode(node) then
            return
        end
        Actions.OpenDetails(node)
        return
    end
    Actions.OpenClusterDetails(nodes)
end

Pins.GetNodeTooltip = BuildSingleTooltip
Pins.GetClusterTooltip = BuildClusterTooltip

function Pins.GetPins(mapID)
    mapID = tonumber(mapID)
    if not mapID or mapID <= 0 then
        return {}
    end
    mapID = math.floor(mapID)
    local nodes = {}
    local coverage = BuildDungeonCoverage(mapID)
    for _, node in ipairs(Catalog:GetVisibleNodes(mapID, "map")) do
        if not (node.category == "instances" and IsCoveredByDungeon(node, coverage)) then
            nodes[#nodes + 1] = node
        end
    end
    local clusters = ClusterNodes(nodes)
    local descriptors = {}
    for index, cluster in ipairs(clusters) do
        local primary = cluster.primary
        descriptors[index] = {
            key = string.format("mapnotes:%d:%d:%s", mapID, index, tostring(primary and primary.key or index)),
            x = cluster.x,
            y = cluster.y,
            icon = ChooseClusterIcon(cluster),
            size = 18,
            order = 20,
            color = ClusterColor(cluster),
            cluster = cluster,
            tooltip = function()
                return BuildClusterTooltip(cluster)
            end,
            onClick = function()
                OnClusterClick(cluster)
            end,
            onRightClick = function()
                if primary then
                    Actions.SetWaypoint(primary)
                end
            end,
        }
    end
    return descriptors
end

-- World map pins are owned by WarbandMate_Dungeon; Map Notes only refreshes
-- minimap markers and search/tooltips. Keeping a single world-map pin source
-- avoids duplicate dungeon/delve markers.

local refreshScheduled = false

local function RunRefresh()
    refreshScheduled = false
end

function Pins.Refresh()
    if MapPinsModule and type(MapPinsModule.RefreshMinimap) == "function" then
        pcall(MapPinsModule.RefreshMinimap)
    end
    if refreshScheduled then
        return true
    end
    if C_Timer and type(C_Timer.After) == "function" then
        refreshScheduled = true
        C_Timer.After(0, RunRefresh)
        return true
    end
    RunRefresh()
    return true
end

return Pins
