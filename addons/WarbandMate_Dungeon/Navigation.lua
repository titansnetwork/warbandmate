local addonName, ns = ...

local L = ns.L
local Dungeon = ns.Dungeon
local Navigation = {}
ns.Navigation = Navigation

local ReadNumber = Dungeon.ReadNumber
local ReadText = Dungeon.ReadText

local function StyleTexture(name)
    local ui = WarbandMateAPI and type(WarbandMateAPI.GetUI) == "function"
        and WarbandMateAPI:GetUI() or ns.UI
    if ui and type(ui.GetStyleTexture) == "function" then
        return ui:GetStyleTexture(name)
    end
    return nil
end

local NAVIGATION_FEATURE_ID = "dungeon.navigation"
local WORLD_PIN_SOURCE_ID = "dungeon.navigation"
local NAVIGATION_DATA_VERSION = 1

local state = {
    activeCtx = nil,
    activeModule = nil,
    revision = 0,
}

local function IsInCombat()
    if type(InCombatLockdown) ~= "function" then
        return false
    end
    local ok, value = pcall(InCombatLockdown)
    return ok and value == true
end

local function Clamp01(value)
    value = ReadNumber(value) or 0
    if value < 0 then
        return 0
    elseif value > 1 then
        return 1
    end
    return value
end

local function Trim(text)
    if type(text) ~= "string" then
        return ""
    end
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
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

local function RequestRefresh()
    if WarbandMateAPI and type(WarbandMateAPI.RequestRefresh) == "function" then
        pcall(WarbandMateAPI.RequestRefresh, WarbandMateAPI)
    end
end

local function GetService(name)
    if WarbandMateAPI and type(WarbandMateAPI.GetService) == "function" then
        return WarbandMateAPI:GetService(name)
    end
    return nil
end

local function GetModule(module)
    if type(module) == "table" then
        return module
    end
    if WarbandMateAPI and type(WarbandMateAPI.GetModule) == "function" then
        local ok, value = pcall(WarbandMateAPI.GetModule, WarbandMateAPI, "dungeon")
        if ok then
            return value
        end
    end
    return state.activeModule
end

local function Option(module, key, default)
    local active = GetModule(module)
    if Dungeon.GetModuleOption then
        return Dungeon.GetModuleOption(active, NAVIGATION_FEATURE_ID, key, default)
    end
    local options = active and active.settings and active.settings.options
    local featureOptions = options and options[NAVIGATION_FEATURE_ID]
    if type(featureOptions) == "table" and featureOptions[key] ~= nil then
        return featureOptions[key]
    end
    return default
end

function Navigation:IsFeatureActive(module)
    local active = GetModule(module)
    local enabled = active and active.settings and active.settings.enabled
    return type(enabled) == "table" and enabled[NAVIGATION_FEATURE_ID] == true
end

local function EnsureData(module)
    local active = type(module) == "table" and module or nil
    if not active then
        return nil
    end
    local db = active.db
    if type(db) ~= "table" then
        return nil
    end
    if type(db.data) ~= "table" then
        db.data = {}
    end
    local data = db.data
    if type(data.navigation) ~= "table" then
        data.navigation = {}
    end
    if data.navigation.version ~= NAVIGATION_DATA_VERSION then
        data.navigation.version = NAVIGATION_DATA_VERSION
    end
    return data.navigation
end

local function MapInfo(mapID)
    mapID = ReadNumber(mapID)
    if not mapID or mapID <= 0 or not (C_Map and type(C_Map.GetMapInfo) == "function") then
        return nil
    end
    local ok, info = pcall(C_Map.GetMapInfo, math.floor(mapID))
    if ok and type(info) == "table" then
        return info
    end
    return nil
end

local function MapName(mapID)
    local info = MapInfo(mapID)
    if info and type(info.name) == "string" and info.name ~= "" then
        return info.name
    end
    return string.format(L.WM_DG_NAV_MAP_FALLBACK_FMT, math.floor(ReadNumber(mapID) or 0))
end

local function ReadPosition(value)
    if type(value) ~= "table" then
        return nil, nil
    end
    local px, py
    if type(value.GetXY) == "function" then
        local ok, first, second = pcall(value.GetXY, value)
        if ok then
            px = ReadNumber(first)
            py = ReadNumber(second)
        end
    end
    if not px or not py then
        px = ReadNumber(value.x)
        py = ReadNumber(value.y)
    end
    if px and py then
        return px, py
    end
    return nil, nil
end

local function GetPlayerState()
    local player = {
        mapID = nil,
        x = nil,
        y = nil,
        hasPosition = false,
    }
    if C_Map and type(C_Map.GetBestMapForUnit) == "function" then
        local ok, value = pcall(C_Map.GetBestMapForUnit, "player")
        value = ok and ReadNumber(value) or nil
        if value and value > 0 then
            player.mapID = math.floor(value)
        end
    end
    if not player.mapID then
        return player
    end
    if C_Map and type(C_Map.GetPlayerMapPosition) == "function" then
        local ok, position = pcall(C_Map.GetPlayerMapPosition, player.mapID, "player")
        if ok then
            local px, py = ReadPosition(position)
            if px and py and not (px == 0 and py == 0) then
                player.x = Clamp01(px)
                player.y = Clamp01(py)
                player.hasPosition = true
            end
        end
    end
    if not player.hasPosition and type(GetPlayerMapPosition) == "function" then
        local ok, px, py = pcall(GetPlayerMapPosition, "player", "")
        px, py = ok and ReadNumber(px) or nil, ok and ReadNumber(py) or nil
        if px and py and not (px == 0 and py == 0) then
            player.x = Clamp01(px)
            player.y = Clamp01(py)
            player.hasPosition = true
        end
    end
    return player
end

local function ProjectPoint(fromMapID, x, y, toMapID)
    fromMapID = ReadNumber(fromMapID)
    toMapID = ReadNumber(toMapID)
    x, y = ReadNumber(x), ReadNumber(y)
    if not fromMapID or not toMapID or not x or not y or fromMapID <= 0 or toMapID <= 0 then
        return nil, nil
    end
    fromMapID = math.floor(fromMapID)
    toMapID = math.floor(toMapID)
    if fromMapID == toMapID then
        return Clamp01(x), Clamp01(y)
    end
    if not (C_Map and type(C_Map.GetWorldPosFromMapPos) == "function"
        and type(C_Map.GetMapPosFromWorldPos) == "function") then
        return nil, nil
    end
    local vector
    if type(CreateVector2D) == "function" then
        local ok, created = pcall(CreateVector2D, x, y)
        if ok then
            vector = created
        end
    end
    if not vector then
        return nil, nil
    end
    local okWorld, continentID, worldPos = pcall(C_Map.GetWorldPosFromMapPos, fromMapID, vector)
    if not okWorld or continentID == nil or worldPos == nil then
        return nil, nil
    end
    local okPos, returnedMap, mapPos = pcall(C_Map.GetMapPosFromWorldPos, continentID, worldPos, toMapID)
    if not okPos or mapPos == nil then
        return nil, nil
    end
    local returnedID = ReadNumber(returnedMap)
    if returnedID and returnedID ~= 0 and math.floor(returnedID) ~= toMapID then
        return nil, nil
    end
    local px, py = ReadPosition(mapPos)
    if not px or not py then
        return nil, nil
    end
    return Clamp01(px), Clamp01(py)
end

local function BuildChain(mapID)
    local chain = {}
    local mapSeen = {}
    local current = ReadNumber(mapID)
    if not current or current <= 0 then
        return chain
    end
    current = math.floor(current)
    for _ = 1, 24 do
        if not current or current <= 0 or mapSeen[current] then
            break
        end
        chain[#chain + 1] = current
        mapSeen[current] = true
        local info = MapInfo(current)
        local parent = info and ReadNumber(info.parentMapID) or nil
        if not parent or parent <= 0 or parent == current then
            break
        end
        current = math.floor(parent)
    end
    return chain
end

local function ActiveStepIndex(steps, player)
    if type(steps) ~= "table" or #steps == 0 then
        return 1
    end
    if not player or not player.mapID then
        return 1
    end
    local chain = BuildChain(player.mapID)
    local depth = {}
    for index, mapID in ipairs(chain) do
        depth[mapID] = index
    end
    local bestIndex, bestDepth = 1, math.huge
    for index, step in ipairs(steps) do
        local rank = step and step.mapID and depth[step.mapID] or nil
        if rank and rank < bestDepth then
            bestIndex = index
            bestDepth = rank
        end
    end
    return bestIndex
end

local function NormalizeTarget(target)
    if type(target) ~= "table" then
        return nil
    end
    local mapID = ReadNumber(target.mapID)
    local x = ReadNumber(target.x)
    local y = ReadNumber(target.y)
    if not mapID or mapID <= 0 or not x or not y then
        return nil
    end
    local name = ReadText(target.name)
    if not name or name == "" then
        name = L.WM_DG_NAV_CUSTOM_DEFAULT
    end
    local copy = {
        kind = type(target.kind) == "string" and target.kind or "custom",
        name = name,
        mapID = math.floor(mapID),
        x = Clamp01(x),
        y = Clamp01(y),
    }
    local optional = {
        "note", "instanceID", "bossIndex", "category", "subtype",
        "expansion", "zoneName", "isBountiful", "areaPoiID", "sourceKey",
    }
    for _, key in ipairs(optional) do
        if target[key] ~= nil then
            copy[key] = target[key]
        end
    end
    return copy
end

function Navigation:TargetKey(target)
    if type(target) ~= "table" then
        return ""
    end
    return string.format("%s:%d:%.4f:%.4f:%s",
        tostring(target.kind or "custom"),
        math.floor(ReadNumber(target.mapID) or 0),
        Clamp01(target.x), Clamp01(target.y),
        tostring(target.name or ""))
end

function Navigation:MapName(mapID)
    return MapName(mapID)
end

function Navigation:KindLabel(target)
    local kind = type(target) == "table" and target.kind or "dungeon"
    if kind == "raid" then
        return L.WM_DG_KIND_RAID
    elseif kind == "delve" then
        return L.WM_DG_KIND_DELVE
    elseif kind == "mapnote" then
        return L.WM_DG_NAV_KIND_MAPNOTE
    elseif kind == "custom" then
        return L.WM_DG_NAV_KIND_CUSTOM
    end
    return L.WM_DG_KIND_DUNGEON
end

function Navigation:IconForTarget(target)
    local kind = type(target) == "table" and target.kind or "dungeon"
    if kind == "raid" then
        return StyleTexture("official.mapRaid")
    elseif kind == "mapnote" then
        return StyleTexture("official.mapNote")
    elseif kind == "delve" or kind == "custom" then
        return StyleTexture("official.mapPin")
    end
    return StyleTexture("official.mapDungeon")
end

local function CopyTarget(target)
    return NormalizeTarget(target)
end

function Navigation:PlanTarget(module, target, playerOverride)
    local normalized = CopyTarget(target)
    if not normalized then
        return nil
    end
    local player = playerOverride or GetPlayerState()
    local steps = {}
    local targetX, targetY = normalized.x, normalized.y
    local targetName = normalized.name

    local function AddTargetStep(fromX, fromY)
        steps[#steps + 1] = {
            mapID = normalized.mapID,
            mapName = MapName(normalized.mapID),
            x = targetX,
            y = targetY,
            fromX = fromX,
            fromY = fromY,
            kind = "target",
            title = string.format(L.WM_DG_NAV_STEP_TARGET_FMT, targetName),
            note = normalized.note,
        }
    end

    if player.mapID == normalized.mapID and player.hasPosition then
        steps[#steps + 1] = {
            mapID = normalized.mapID,
            mapName = MapName(normalized.mapID),
            x = targetX,
            y = targetY,
            fromX = player.x,
            fromY = player.y,
            kind = "direct",
            title = string.format(L.WM_DG_NAV_STEP_GO_FMT, targetName),
            note = normalized.note,
        }
    elseif player.mapID and player.hasPosition and player.mapID ~= normalized.mapID then
        local startChain = BuildChain(player.mapID)
        local targetChain = BuildChain(normalized.mapID)
        local targetSet = {}
        for _, mapID in ipairs(targetChain) do
            targetSet[mapID] = true
        end
        local lcaIndex
        for index, mapID in ipairs(startChain) do
            if targetSet[mapID] then
                lcaIndex = index
                break
            end
        end
        local lca = lcaIndex and startChain[lcaIndex] or nil
        local path = {}
        if lca then
            for index = 1, lcaIndex do
                path[#path + 1] = startChain[index]
            end
            local targetIndex
            for index, mapID in ipairs(targetChain) do
                if mapID == lca then
                    targetIndex = index
                    break
                end
            end
            if targetIndex then
                for index = targetIndex - 1, 1, -1 do
                    path[#path + 1] = targetChain[index]
                end
            end
        end
        local addedTarget = false
        for _, mapID in ipairs(path) do
            local fromX, fromY = ProjectPoint(player.mapID, player.x, player.y, mapID)
            local toX, toY = ProjectPoint(normalized.mapID, targetX, targetY, mapID)
            if toX and toY then
                local title, kind
                if mapID == normalized.mapID then
                    kind = "target"
                    title = string.format(L.WM_DG_NAV_STEP_TARGET_FMT, targetName)
                    addedTarget = true
                elseif mapID == player.mapID then
                    kind = "depart"
                    title = string.format(L.WM_DG_NAV_STEP_DEPART_FMT, targetName)
                else
                    kind = "travel"
                    title = string.format(L.WM_DG_NAV_STEP_THROUGH_FMT, MapName(mapID), targetName)
                end
                steps[#steps + 1] = {
                    mapID = mapID,
                    mapName = MapName(mapID),
                    x = toX,
                    y = toY,
                    fromX = fromX,
                    fromY = fromY,
                    kind = kind,
                    title = title,
                    note = mapID == normalized.mapID and normalized.note or nil,
                }
            end
        end
        if not addedTarget then
            AddTargetStep(nil, nil)
        end
    else
        AddTargetStep(nil, nil)
    end

    local activeStep = ActiveStepIndex(steps, player)
    state.revision = state.revision + 1
    return {
        version = NAVIGATION_DATA_VERSION,
        revision = state.revision,
        target = normalized,
        targetKey = self:TargetKey(normalized),
        steps = steps,
        activeStep = activeStep,
        playerMapID = player.mapID,
        hasPlayerPosition = player.hasPosition,
    }
end

function Navigation:GetTarget(module)
    local data = EnsureData(GetModule(module))
    if not data then
        return nil
    end
    local target = data.target
    if type(target) ~= "table" then
        return nil
    end
    local normalized = CopyTarget(target)
    if normalized then
        data.target = normalized
    end
    return normalized
end

function Navigation:GetPlan(module, force)
    local active = GetModule(module)
    local data = EnsureData(active)
    if not data then
        return nil
    end
    local target = self:GetTarget(active)
    if not target then
        data.plan = nil
        return nil
    end
    local player = GetPlayerState()
    local plan = data.plan
    local key = self:TargetKey(target)
    if force or type(plan) ~= "table" or plan.targetKey ~= key
        or plan.playerMapID ~= player.mapID
        or type(plan.steps) ~= "table" or #plan.steps == 0 then
        plan = self:PlanTarget(active, target, player)
        data.plan = plan
    end
    return plan
end

function Navigation:GetActiveStep(module)
    local plan = self:GetPlan(module)
    if not plan or type(plan.steps) ~= "table" or #plan.steps == 0 then
        return nil, nil
    end
    local index = math.max(1, math.min(#plan.steps, ReadNumber(plan.activeStep) or 1))
    return plan.steps[index], plan, index
end

local function ApplyWaypoint(module, target, ctx, silent)
    if not Option(module, "useWaypoint", true) then
        return false, "disabled"
    end
    if IsInCombat() then
        return false, "combat"
    end
    local service = GetService("waypoint")
    if service and type(service.SetWaypoint) == "function" then
        local ok, result, reason = pcall(service.SetWaypoint, service,
            target.mapID, target.x, target.y, target.name or "", target.note)
        if ok and result == true then
            return true, "waypoint"
        end
        if ok then
            local failure = type(reason) == "string" and reason
                or (type(result) == "string" and result or nil)
            if failure and failure ~= "unsupported" then
                return false, failure
            end
        end
    end
    if Dungeon and type(Dungeon.NavigateToPosition) == "function" then
        local sink = { Print = function() end }
        local ok = Dungeon:NavigateToPosition(sink, target.mapID, target.x, target.y,
            target.name or "", nil)
        if ok then
            if not silent then
                PrintMessage(ctx, string.format(L.WM_DG_NAV_TARGET_SET, target.name or ""))
            end
            return true, "native"
        end
        return false, "failed"
    end
    return false, "unsupported"
end

function Navigation:RefreshWorldIntegration()
    local Views = rawget(ns, "Views")
    if Views then
        if type(Views.RefreshWorldMapPins) == "function" then
            pcall(Views.RefreshWorldMapPins)
        end
        if type(Views.RefreshNavigationOverlay) == "function" then
            pcall(Views.RefreshNavigationOverlay)
        end
    end
    local service = GetService("mapPins")
    if service and type(service.Refresh) == "function" then
        pcall(service.Refresh, service)
    end
end

function Navigation:SetTarget(module, target, ctx)
    local active = GetModule(module)
    local data = EnsureData(active)
    if not data then
        PrintMessage(ctx, L.WM_DG_NAV_FAILED)
        return false
    end
    local normalized = CopyTarget(target)
    if not normalized then
        PrintMessage(ctx, L.WM_DG_NAV_CUSTOM_INVALID)
        return false
    end
    local plan = self:PlanTarget(active, normalized)
    data.target = normalized
    data.plan = plan
    data.revision = state.revision
    local ok, reason = ApplyWaypoint(active, normalized, ctx, true)
    if ok then
        PrintMessage(ctx, string.format(L.WM_DG_NAV_TARGET_SET, normalized.name or ""))
    elseif reason == "combat" then
        PrintMessage(ctx, L.WM_DG_NAV_COMBAT)
    elseif reason ~= "disabled" then
        PrintMessage(ctx, L.WM_DG_NAV_FAILED)
    end
    self:RefreshWorldIntegration()
    RequestRefresh()
    return true, plan, ok, reason
end

function Navigation:RefreshPlan(module, ctx)
    local active = GetModule(module)
    local data = EnsureData(active)
    if not data then
        return false
    end
    local target = self:GetTarget(active)
    if not target then
        return false
    end
    data.plan = self:PlanTarget(active, target)
    data.revision = state.revision
    self:RefreshWorldIntegration()
    return true, data.plan
end

function Navigation:ClearTarget(module, ctx, clearWaypoint)
    local active = GetModule(module)
    local data = EnsureData(active)
    if not data then
        return false
    end
    local hadTarget = type(data.target) == "table"
    data.target = nil
    data.plan = nil
    data.revision = state.revision + 1
    state.revision = data.revision
    if clearWaypoint ~= false then
        local service = GetService("waypoint")
        local cleared = false
        if service and type(service.ClearWaypoint) == "function" then
            local ok, result = pcall(service.ClearWaypoint, service, true)
            cleared = ok and result == true
        end
        if not cleared then
            if C_Map and type(C_Map.ClearUserWaypoint) == "function" then
                pcall(C_Map.ClearUserWaypoint)
            end
            if type(C_SuperTrack) == "table"
                and type(C_SuperTrack.SetSuperTrackedUserWaypoint) == "function" then
                pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, false)
            end
        end
    end
    if hadTarget then
        PrintMessage(ctx, L.WM_DG_NAV_CLEARED)
    end
    self:RefreshWorldIntegration()
    RequestRefresh()
    return true
end

function Navigation:GetRouteLegsForMap(module, mapID)
    local active = GetModule(module)
    if not self:IsFeatureActive(active) then
        return nil
    end
    if not Option(active, "showWorldRoute", true) then
        return nil
    end
    mapID = ReadNumber(mapID)
    if not mapID or mapID <= 0 then
        return nil
    end
    mapID = math.floor(mapID)
    local plan = self:GetPlan(active)
    if not plan or type(plan.steps) ~= "table" then
        return nil
    end
    local legs = {}
    local function AddLeg(fromX, fromY, toX, toY)
        local dx = toX - fromX
        local dy = toY - fromY
        if math.abs(dx) + math.abs(dy) > 0.0001 then
            legs[#legs + 1] = {
                x1 = fromX,
                y1 = fromY,
                x2 = toX,
                y2 = toY,
                color = { 0.16, 0.72, 1, 0.98 },
                width = 3,
            }
            return true
        end
        return false
    end
    for _, step in ipairs(plan.steps) do
        if step.mapID == mapID and step.fromX and step.fromY and step.x and step.y then
            AddLeg(step.fromX, step.fromY, step.x, step.y)
        end
    end
    if #legs == 0 then
        -- Project plan legs onto the currently displayed map so the route is
        -- also visible when the player opens a parent/child map instead of the
        -- exact target map page.
        for _, step in ipairs(plan.steps) do
            if step.fromX and step.fromY and step.x and step.y then
                local fromX, fromY = ProjectPoint(step.mapID, step.fromX, step.fromY, mapID)
                local toX, toY = ProjectPoint(step.mapID, step.x, step.y, mapID)
                if fromX and fromY and toX and toY then
                    AddLeg(fromX, fromY, toX, toY)
                end
            end
        end
    end
    if #legs == 0 then
        local target = self:GetTarget(active)
        local targetX = target and ReadNumber(target.x) or nil
        local targetY = target and ReadNumber(target.y) or nil
        local player = GetPlayerState()
        if target and targetX and targetY then
            if target.mapID == mapID then
                if player.hasPosition and player.mapID == mapID then
                    AddLeg(player.x, player.y, targetX, targetY)
                elseif player.hasPosition then
                    local fromX, fromY = ProjectPoint(player.mapID, player.x, player.y, mapID)
                    if fromX and fromY then
                        AddLeg(fromX, fromY, targetX, targetY)
                    end
                end
            elseif player.hasPosition then
                local fromX, fromY = ProjectPoint(player.mapID, player.x, player.y, mapID)
                local toX, toY = ProjectPoint(target.mapID, targetX, targetY, mapID)
                if fromX and fromY and toX and toY then
                    AddLeg(fromX, fromY, toX, toY)
                end
            end
        end
    end
    if #legs == 0 then
        return nil
    end
    local key = string.format("navigation:%s:%s:%s:%s",
        tostring(plan.targetKey), tostring(plan.revision),
        tostring(plan.activeStep), tostring(plan.playerMapID))
    return legs, key
end

function Navigation:GetWorldPins(module, mapID)
    local active = GetModule(module)
    if not self:IsFeatureActive(active) then
        return {}
    end
    mapID = ReadNumber(mapID)
    if not mapID or mapID <= 0 then
        return {}
    end
    mapID = math.floor(mapID)
    local target = self:GetTarget(active)
    if not target or target.mapID ~= mapID then
        return {}
    end
    if not Option(active, "showWorldRoute", true) then
        return {}
    end
    local descriptor = {
        key = "dungeon.navigation:target:" .. self:TargetKey(target),
        x = target.x,
        y = target.y,
        icon = self:IconForTarget(target),
        size = 28,
        order = 30,
        color = { 0.96, 0.78, 0.32, 1 },
        tooltip = function()
            local step = self:GetActiveStep(active)
            local description
            if step then
                description = step.title or ""
            else
                description = L.WM_DG_NAV_NO_ACTIVE
            end
            if target.note and target.note ~= "" then
                description = description .. "\n" .. tostring(target.note)
            end
            return {
                title = target.name or "",
                description = description,
                footer = L.WM_DG_NAV_TARGET_PIN_HINT,
                width = 340,
            }
        end,
        onClick = function()
            local ui = WarbandMateAPI and type(WarbandMateAPI.GetUI) == "function"
                and WarbandMateAPI:GetUI() or ns.UI
            if ui and type(ui.OpenTab) == "function" then
                pcall(ui.OpenTab, ui, "dungeon")
            end
            if ui and active and type(ui.ShowModuleSubtab) == "function" then
                pcall(ui.ShowModuleSubtab, ui, active, "dungeon.navigation")
            end
        end,
        onRightClick = function()
            local ok, reason = ApplyWaypoint(active, target, state.activeCtx, false)
            if ok then
                PrintMessage(state.activeCtx, string.format(L.WM_DG_NAV_TARGET_SET, target.name or ""))
            elseif reason == "combat" then
                PrintMessage(state.activeCtx, L.WM_DG_NAV_COMBAT)
            elseif reason ~= "disabled" then
                PrintMessage(state.activeCtx, L.WM_DG_NAV_FAILED)
            end
        end,
    }
    return { descriptor }
end

function Navigation:SearchTargets(query, limit)
    limit = math.max(1, math.floor(ReadNumber(limit) or 120))
    query = Trim(query or "")
    local lowerQuery = string.lower(query)
    local results = {}
    local function matches(text)
        if lowerQuery == "" then
            return true
        end
        if type(text) ~= "string" then
            return false
        end
        return string.find(string.lower(text), lowerQuery, 1, true) ~= nil
    end
    local function add(target)
        if #results >= limit then
            return false
        end
        results[#results + 1] = target
        return true
    end

    local instances = Dungeon:GetInstances() or {}
    local instanceTargets = {}
    for _, instance in ipairs(instances) do
        local entrances = type(instance.entrances) == "table" and #instance.entrances > 0
            and instance.entrances or (instance.entrance and { instance.entrance } or {})
        for _, entrance in ipairs(entrances) do
            local mapID = ReadNumber(entrance.mapID)
            local x, y = ReadNumber(entrance.x), ReadNumber(entrance.y)
            if mapID and mapID > 0 and x and y then
                local entranceName = ReadText(entrance.name)
                local haystack = table.concat({
                    tostring(instance.name or ""),
                    tostring(instance.expansion or ""),
                    tostring(entranceName or ""),
                }, " ")
                if matches(haystack) then
                    instanceTargets[#instanceTargets + 1] = {
                        kind = instance.isRaid and "raid" or "dungeon",
                        name = instance.name or entranceName or "",
                        mapID = mapID,
                        x = x,
                        y = y,
                        instanceID = instance.id,
                        expansion = instance.expansion,
                        zoneName = entranceName,
                    }
                end
            end
        end
    end
    table.sort(instanceTargets, function(a, b)
        local ak = a.kind == "dungeon" and 0 or 1
        local bk = b.kind == "dungeon" and 0 or 1
        if ak ~= bk then
            return ak < bk
        end
        local an, bn = string.lower(a.name or ""), string.lower(b.name or "")
        if an ~= bn then
            return an < bn
        end
        return (tonumber(a.mapID) or 0) < (tonumber(b.mapID) or 0)
    end)
    for _, target in ipairs(instanceTargets) do
        if not add(target) then
            break
        end
    end

    local Delves = rawget(ns, "Delves")
    if Delves and type(Delves.GetAllDelves) == "function" and #results < limit then
        local ok, delves = pcall(Delves.GetAllDelves, Delves)
        if ok and type(delves) == "table" then
            for _, delve in ipairs(delves) do
                local mapID = ReadNumber(delve.zoneID)
                local x, y = ReadNumber(delve.x), ReadNumber(delve.y)
                if mapID and mapID > 0 and x and y and type(delve.name) == "string" then
                    local haystack = tostring(delve.name) .. " " .. tostring(delve.zoneName or "")
                    if matches(haystack) then
                        local target = {
                            kind = "delve",
                            name = delve.name,
                            mapID = mapID,
                            x = x,
                            y = y,
                            note = delve.zoneName,
                            zoneName = delve.zoneName,
                            isBountiful = delve.isBountiful == true,
                            areaPoiID = delve.areaPoiID,
                        }
                        if not add(target) then
                            break
                        end
                    end
                end
            end
        end
    end

    if query ~= "" and #results < limit then
        local service = GetService("mapnotes")
        if service and type(service.Search) == "function" then
            local ok, entries = pcall(service.Search, service, query, {
                category = "all",
                includeConditional = true,
                limit = math.min(40, limit - #results),
            })
            if ok and type(entries) == "table" then
                for _, entry in ipairs(entries) do
                    local node = type(entry) == "table" and entry.node or nil
                    local mapID = node and ReadNumber(node.mapID) or nil
                    local x = node and ReadNumber(node.x) or nil
                    local y = node and ReadNumber(node.y) or nil
                    if mapID and mapID > 0 and x and y then
                        local noteParts = {}
                        if entry.categoryLabel then
                            noteParts[#noteParts + 1] = entry.categoryLabel
                        end
                        if entry.subtypeLabel then
                            noteParts[#noteParts + 1] = entry.subtypeLabel
                        end
                        if entry.mapName then
                            noteParts[#noteParts + 1] = entry.mapName
                        end
                        local target = {
                            kind = "mapnote",
                            name = entry.name or node.name or tostring(entry.categoryLabel or ""),
                            mapID = mapID,
                            x = x,
                            y = y,
                            note = table.concat(noteParts, " · "),
                            category = node.category,
                            subtype = node.subtype,
                            sourceKey = node.key,
                        }
                        if not add(target) then
                            break
                        end
                    end
                end
            end
        end
    end
    return results
end

function Navigation:Activate(ctx)
    state.activeCtx = ctx
    state.activeModule = ctx and ctx.module or state.activeModule
    local service = GetService("mapPins")
    if service and type(service.RegisterSource) == "function" then
        local module = state.activeModule
        pcall(service.RegisterSource, service, WORLD_PIN_SOURCE_ID, {
            order = 30,
            GetPins = function(_, mapID)
                return Navigation:GetWorldPins(module, mapID)
            end,
        })
    end
    local Views = rawget(ns, "Views")
    if Views and type(Views.ActivateNavigationOverlay) == "function" then
        pcall(Views.ActivateNavigationOverlay, ctx)
    end
    if ctx and type(ctx.RegisterEvent) == "function" then
        local function OnAreaChanged()
            local module = state.activeModule
            if Navigation:IsFeatureActive(module) and Option(module, "autoRecalculate", true) then
                Navigation:RefreshPlan(module, state.activeCtx)
            else
                Navigation:RefreshWorldIntegration()
            end
        end
        ctx:RegisterEvent("ZONE_CHANGED_NEW_AREA", OnAreaChanged)
        ctx:RegisterEvent("PLAYER_ENTERING_WORLD", OnAreaChanged)
    end
    if self:GetTarget(state.activeModule) then
        self:RefreshPlan(state.activeModule, ctx)
    else
        self:RefreshWorldIntegration()
    end
end

function Navigation:Deactivate(ctx)
    state.activeCtx = nil
    local service = GetService("mapPins")
    if service and type(service.UnregisterSource) == "function" then
        pcall(service.UnregisterSource, service, WORLD_PIN_SOURCE_ID)
    end
    local Views = rawget(ns, "Views")
    if Views and type(Views.DeactivateNavigationOverlay) == "function" then
        pcall(Views.DeactivateNavigationOverlay, ctx)
    end
    self:RefreshWorldIntegration()
end

function Navigation:OnOptionChanged(ctx, key, value)
    if key == "showWorldRoute" or key == "useWaypoint" or key == "autoRecalculate" then
        self:RefreshWorldIntegration()
    end
end

return Navigation
