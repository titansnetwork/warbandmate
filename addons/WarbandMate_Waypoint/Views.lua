local addonName, ns = ...
local L = ns.L
local UI = WarbandMateAPI and WarbandMateAPI:GetUI() or ns.UI

local Views = {}
ns.Views = Views

-- Helpers -------------------------------------------------------------------

local function IsSecret(value)
    if type(issecretvalue) == "function" then
        local ok, result = pcall(issecretvalue, value)
        if ok and result then
            return true
        end
    end
    return false
end

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, a, b, c = pcall(fn, ...)
    if not ok then
        return nil
    end
    if IsSecret(a) then a = nil end
    if IsSecret(b) then b = nil end
    if IsSecret(c) then c = nil end
    return a, b, c
end

local function Trim(text)
    if UI and UI.Trim then
        return UI.Trim(text)
    end
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function SafeNumber(value)
    if IsSecret(value) then
        return nil
    end
    local ok, number = pcall(tonumber, value)
    if not ok or type(number) ~= "number" or IsSecret(number) then
        return nil
    end
    if number ~= number or number == math.huge or number == -math.huge then
        return nil
    end
    return number
end

local function Clamp01(value)
    local number = SafeNumber(value)
    if not number then
        return 0.5
    end
    if number < 0 then
        return 0
    elseif number > 1 then
        return 1
    end
    return number
end

local navCVarOriginal = setmetatable({}, { __mode = "k" })

local function ReadNavigationCVar()
    local value
    if C_CVar and type(C_CVar.GetCVar) == "function" then
        local ok, result = pcall(C_CVar.GetCVar, "showInGameNavigation")
        if ok then
            value = result
        end
    end
    if value == nil and type(GetCVar) == "function" then
        local ok, result = pcall(GetCVar, "showInGameNavigation")
        if ok then
            value = result
        end
    end
    if type(value) == "boolean" then
        return value and "1" or "0"
    elseif type(value) == "number" then
        return tostring(value)
    elseif type(value) == "string" then
        local trimmed = value:match("^%s*(.-)%s*$")
        return trimmed or value
    end
    return nil
end

local function WriteNavigationCVar(value)
    local text = tostring(value or "1")
    if C_CVar and type(C_CVar.SetCVar) == "function" then
        local ok, result = pcall(C_CVar.SetCVar, "showInGameNavigation", text)
        if ok and result ~= false and ReadNavigationCVar() == text then
            return true
        end
    end
    if type(SetCVar) == "function" then
        local ok, result = pcall(SetCVar, "showInGameNavigation", text)
        if ok and result ~= false and ReadNavigationCVar() == text then
            return true
        end
    end
    return false
end

-- The native in-world navigation arrow / 3D waypoint marker is controlled by
-- the showInGameNavigation CVar. Setting a user waypoint and super-tracking it
-- has no visible in-world cursor effect while that CVar is "0", so keep it
-- enabled while the navigation pin feature is active and restore it afterwards.
local function EnsureNavigationCVar(ctx)
    if not ctx then
        return
    end
    if navCVarOriginal[ctx] == nil then
        navCVarOriginal[ctx] = ReadNavigationCVar() or false
    end
    if ReadNavigationCVar() ~= "1" then
        WriteNavigationCVar("1")
    end
    return ReadNavigationCVar() == "1"
end

local function RestoreNavigationCVar(ctx)
    if not ctx then
        return
    end
    local original = navCVarOriginal[ctx]
    if original == nil then
        return
    end
    navCVarOriginal[ctx] = nil
    local current = ReadNavigationCVar()
    if original and original ~= "1" and (current == "1" or current == nil) then
        WriteNavigationCVar(original)
    end
end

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
    if type(data.waypoints) ~= "table" then
        data.waypoints = {}
    end

    -- One-time migration of legacy 1.x pins (WarbandMate_WaypointDB.pins) into
    -- the v2 data schema so previously saved waypoints remain visible.
    if data.legacyMigrated ~= true then
        local migrated = false
        local legacyPins = type(db.pins) == "table" and db.pins or nil
        local legacyIDs = {}
        if legacyPins and #legacyPins > 0 then
            local existing = {}
            local maxID = 0
            for _, waypoint in ipairs(data.waypoints) do
                if type(waypoint) == "table" then
                    local id = SafeNumber(waypoint.id)
                    if id and id >= 0 then
                        existing[math.floor(id)] = true
                        if id > maxID then
                            maxID = math.floor(id)
                        end
                    end
                end
            end
            local nextID = SafeNumber(data.nextId)
            if not nextID or nextID < maxID then
                nextID = maxID
            end
            for _, pin in ipairs(legacyPins) do
                if type(pin) == "table" and pin.id ~= nil and existing[pin.id] == nil then
                    local mapID = SafeNumber(pin.mapID or pin.mapId or pin.uiMapID) or 0
                    local title = type(pin.name) == "string" and Trim(pin.name) or ""
                    if title == "" then
                        title = type(pin.title) == "string" and Trim(pin.title) or ""
                    end
                    if title == "" then
                        nextID = math.floor(nextID) + 1
                        title = string.format(L.WM_WP_DEFAULT_NAME, nextID)
                    else
                        nextID = math.floor(nextID) + 1
                    end
                    local waypoint = {
                        id = nextID,
                        title = title,
                        mapID = mapID > 0 and math.floor(mapID) or 0,
                        x = Clamp01(pin.x),
                        y = Clamp01(pin.y),
                        note = type(pin.note) == "string" and pin.note or "",
                        createdAt = SafeNumber(pin.createdAt or pin.created) or 0,
                    }
                    data.waypoints[#data.waypoints + 1] = waypoint
                    existing[pin.id] = true
                    legacyIDs[pin.id] = waypoint.id
                    migrated = true
                end
            end
            data.nextId = nextID
            if data.trackedId == nil and db.activePinID ~= nil and legacyIDs[db.activePinID] ~= nil then
                data.trackedId = legacyIDs[db.activePinID]
                migrated = true
            end
        end
        data.legacyMigrated = true
        if migrated then
            db.pins = nil
            db.activePinID = nil
        end
    end

    -- Normalize entries and repair missing IDs.
    local nextID = SafeNumber(data.nextId) or 0
    local maxID = math.floor(nextID)
    for index = #data.waypoints, 1, -1 do
        local waypoint = data.waypoints[index]
        if type(waypoint) ~= "table" then
            table.remove(data.waypoints, index)
        else
            if type(waypoint.title) ~= "string" then
                waypoint.title = type(waypoint.name) == "string" and waypoint.name
                    or (type(waypoint.label) == "string" and waypoint.label)
                    or nil
            end
            waypoint.mapID = SafeNumber(waypoint.mapID or waypoint.mapId or waypoint.uiMapID) or 0
            waypoint.mapID = math.floor(waypoint.mapID)
            waypoint.x = Clamp01(waypoint.x)
            waypoint.y = Clamp01(waypoint.y)
            if type(waypoint.note) ~= "string" then
                waypoint.note = ""
            end
            waypoint.createdAt = SafeNumber(waypoint.createdAt) or 0
            local id = SafeNumber(waypoint.id)
            if id and id >= 0 then
                waypoint.id = math.floor(id)
                if waypoint.id > maxID then
                    maxID = waypoint.id
                end
            else
                maxID = maxID + 1
                waypoint.id = maxID
            end
            if type(waypoint.title) ~= "string" or waypoint.title == "" then
                waypoint.title = string.format(L.WM_WP_DEFAULT_NAME, waypoint.id)
            end
        end
    end
    data.nextId = maxID
    local tracked = SafeNumber(data.trackedId)
    if tracked then
        data.trackedId = math.floor(tracked)
    elseif data.trackedId ~= nil then
        data.trackedId = nil
    end
    return data
end

local function RequestRefresh()
    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        WarbandMateAPI:RequestRefresh()
    end
end

local function FormatTimestamp(ts)
    ts = SafeNumber(ts)
    if not ts or ts <= 0 then
        return L.WM_WP_NONE
    end
    local ok, text = pcall(date, L.WM_WP_TIME_DATE, ts)
    if ok and type(text) == "string" then
        return text
    end
    return tostring(math.floor(ts))
end

local function GetMapName(mapID)
    mapID = SafeNumber(mapID)
    if not mapID or mapID <= 0 then
        return L.WM_WP_MAP_UNKNOWN
    end
    if C_Map and type(C_Map.GetMapInfo) == "function" then
        local info = SafeCall(C_Map.GetMapInfo, mapID)
        if type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
            return info.name
        end
    end
    return string.format(L.WM_WP_MAP_FALLBACK, math.floor(mapID))
end

local function ReadPosition(position)
    if not position or IsSecret(position) then
        return nil, nil
    end
    local x, y
    local ok, px, py = pcall(function()
        return position:GetXY()
    end)
    if ok then
        x, y = SafeNumber(px), SafeNumber(py)
    end
    if not x or not y then
        local okX, vx = pcall(function()
            return position.x
        end)
        local okY, vy = pcall(function()
            return position.y
        end)
        if okX and okY then
            x, y = SafeNumber(vx), SafeNumber(vy)
        end
    end
    if not x or not y then
        local okIndex, ix = pcall(function()
            return position[1]
        end)
        local okIndexY, iy = pcall(function()
            return position[2]
        end)
        if okIndex and okIndexY then
            x, y = SafeNumber(ix), SafeNumber(iy)
        end
    end
    if x and y and not (x == 0 and y == 0) then
        return x, y
    end
    return nil, nil
end

local function GetPlayerPosition()
    local mapID = 0
    if C_Map and type(C_Map.GetBestMapForUnit) == "function" then
        local id = SafeNumber(SafeCall(C_Map.GetBestMapForUnit, "player"))
        if id and id > 0 then
            mapID = math.floor(id)
        end
    end
    local x, y = 0.5, 0.5
    local got = false
    if C_Map and type(C_Map.GetPlayerMapPosition) == "function" and mapID > 0 then
        local pos = SafeCall(C_Map.GetPlayerMapPosition, mapID, "player")
        local px, py = ReadPosition(pos)
        if px and py then
            x, y = px, py
            got = true
        end
    end
    if not got and type(GetPlayerMapPosition) == "function" then
        local ok, px, py = pcall(GetPlayerMapPosition, "player", "")
        if ok then
            local nx, ny = SafeNumber(px), SafeNumber(py)
            if nx and ny and not (nx == 0 and ny == 0) then
                x, y = nx, ny
            end
        end
    end
    return mapID, Clamp01(x), Clamp01(y)
end

local function NativePinEnabled(module)
    local enabled = module and module.settings and module.settings.enabled
        and module.settings.enabled["waypoint.nativePin"]
    if enabled == nil then
        return true
    end
    return enabled and true or false
end

local navigationMarkerOriginal = {}

local function GetSuperTrackedFrame()
    local frame = rawget(_G, "SuperTrackedFrame")
    if type(frame) ~= "table" and type(frame) ~= "userdata" then
        return nil
    end
    return frame
end

local function GetNavigationMarkerStates()
    local navEnum = type(Enum) == "table" and type(Enum.NavigationState) == "table"
        and Enum.NavigationState or nil
    local invalid = navEnum and SafeNumber(navEnum.Invalid) or 0
    local disabled = navEnum and SafeNumber(navEnum.Disabled) or 3
    invalid = math.floor(invalid)
    disabled = math.floor(disabled)
    if invalid == disabled then
        return { invalid }
    end
    return { invalid, disabled }
end

local function GetCurrentNavigationState()
    if C_Navigation and type(C_Navigation.GetTargetState) == "function" then
        local ok, state = pcall(C_Navigation.GetTargetState)
        if ok then
            return SafeNumber(state)
        end
    end
    return nil
end

-- Blizzard's SuperTrackedFrame maps NavigationState.Invalid and .Disabled to
-- alpha 0. Some clients keep returning Invalid/Disabled for a valid tracked
-- target (quest/world quest/event map pin/user waypoint), which makes the
-- in-world navigation marker invisible. Temporarily lift those two state alphas
-- while any target is super-tracked and restore the original values on stop or
-- feature deactivate.
local function RestoreNavigationMarker()
    local frame = GetSuperTrackedFrame()
    for state, original in pairs(navigationMarkerOriginal) do
        if frame and type(frame.SetTargetAlphaForState) == "function" then
            pcall(frame.SetTargetAlphaForState, frame, state, original)
        end
        navigationMarkerOriginal[state] = nil
    end
end

local function IsAnySuperTracked()
    if not C_SuperTrack then
        return false
    end
    if type(C_SuperTrack.IsSuperTrackingAnything) == "function" then
        local ok, value = pcall(C_SuperTrack.IsSuperTrackingAnything)
        if ok then
            return value == true
        end
    end
    if type(C_SuperTrack.GetHighestPrioritySuperTrackingType) == "function" then
        local ok, value = pcall(C_SuperTrack.GetHighestPrioritySuperTrackingType)
        if ok then
            return value ~= nil
        end
    end
    if type(C_SuperTrack.IsSuperTrackingUserWaypoint) == "function" then
        local ok, value = pcall(C_SuperTrack.IsSuperTrackingUserWaypoint)
        return ok and value == true
    end
    return false
end

local function EnsureNavigationMarker()
    if not IsAnySuperTracked() then
        RestoreNavigationMarker()
        return false
    end
    local frame = GetSuperTrackedFrame()
    if not frame or type(frame.SetTargetAlphaForState) ~= "function" then
        return false
    end
    local currentState = GetCurrentNavigationState()
    for _, state in ipairs(GetNavigationMarkerStates()) do
        if navigationMarkerOriginal[state] == nil then
            local original = 0
            if currentState == state and type(frame.GetTargetAlphaBaseValue) == "function" then
                local ok, value = pcall(frame.GetTargetAlphaBaseValue, frame)
                local number = ok and SafeNumber(value) or nil
                if number then
                    original = number
                end
            end
            navigationMarkerOriginal[state] = original
        end
        pcall(frame.SetTargetAlphaForState, frame, state, 1)
    end
    return true
end

local function RefreshNavigationMarker(ctx)
    local module = ctx and ctx.module
    if not module or not NativePinEnabled(module) then
        RestoreNavigationMarker()
        return false
    end
    return EnsureNavigationMarker()
end

local function ClearNativePin()
    if C_SuperTrack and type(C_SuperTrack.SetSuperTrackedUserWaypoint) == "function" then
        pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, false)
    end
    if C_Map and type(C_Map.ClearUserWaypoint) == "function" then
        pcall(C_Map.ClearUserWaypoint)
    end
    RestoreNavigationMarker()
end

local function CreateMapPoint(mapID, x, y)
    if not (UiMapPoint and type(UiMapPoint.CreateFromCoordinates) == "function") then
        return nil
    end
    local ok, created = pcall(UiMapPoint.CreateFromCoordinates, mapID, x, y)
    if ok and created then
        return created
    end
    return nil
end

local function SetNativePin(waypoint)
    if not (C_Map and type(C_Map.SetUserWaypoint) == "function") then
        return false, "unsupported"
    end
    if InCombatLockdown and InCombatLockdown() then
        return false, "combat"
    end
    local mapID = SafeNumber(waypoint and (waypoint.mapID or waypoint.mapId))
    if not mapID or mapID <= 0 then
        return false, "nomap"
    end
    mapID = math.floor(mapID)
    local x = Clamp01(waypoint and waypoint.x)
    local y = Clamp01(waypoint and waypoint.y)
    if type(C_Map.CanSetUserWaypointOnMap) == "function" then
        local okCan, canSet = pcall(C_Map.CanSetUserWaypointOnMap, mapID)
        if not okCan then
            return false, "unsupported"
        end
        if canSet == false then
            return false, "map"
        end
    end
    local point = CreateMapPoint(mapID, x, y)
    if not point then
        return false, "unsupported"
    end
    local okSet, wasSet = pcall(C_Map.SetUserWaypoint, point)
    if not okSet or wasSet == false then
        return false, "failed"
    end
    if C_SuperTrack and type(C_SuperTrack.SetSuperTrackedUserWaypoint) == "function" then
        pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    end
    EnsureNavigationMarker()
    return true
end

local function PinFailureMessage(reason)
    if reason == "combat" then
        return L.WM_WP_COMBAT
    elseif reason == "nomap" then
        return L.WM_WP_ERR_NO_MAP
    elseif reason == "map" then
        return L.WM_WP_ERR_MAP
    elseif reason == "unsupported" then
        return L.WM_WP_ERR_UNSUPPORTED
    end
    return L.WM_WP_ERR_FAILED
end

local function IsNativePinShown(waypoint)
    if not (C_Map and type(C_Map.GetUserWaypoint) == "function" and waypoint) then
        return false
    end
    local ok, current = pcall(C_Map.GetUserWaypoint)
    if not ok or type(current) ~= "table" then
        return false
    end
    local currentMap = SafeNumber(current.uiMapID or current.mapID)
    local targetMap = SafeNumber(waypoint.mapID or waypoint.mapId)
    if not currentMap or not targetMap or math.floor(currentMap) ~= math.floor(targetMap) then
        return false
    end
    local px, py = ReadPosition(current.position)
    if not px or not py then
        px = SafeNumber(current.x)
        py = SafeNumber(current.y)
    end
    if not px or not py then
        return false
    end
    local tx = Clamp01(waypoint.x)
    local ty = Clamp01(waypoint.y)
    return math.abs(px - tx) <= 0.01 and math.abs(py - ty) <= 0.01
end

local function FindWaypoint(data, id)
    if not data or id == nil then
        return nil, nil
    end
    for index, waypoint in ipairs(data.waypoints or {}) do
        if type(waypoint) == "table" and waypoint.id == id then
            return waypoint, index
        end
    end
    return nil, nil
end

local function TrackWaypoint(ctx, waypoint, silent)
    local module = ctx.module
    local data = EnsureData(module)
    if not data or not waypoint then
        return
    end
    data.trackedId = waypoint.id
    if NativePinEnabled(module) then
        EnsureNavigationCVar(ctx)
        local ok, reason = SetNativePin(waypoint)
        if not ok then
            ctx:Print(PinFailureMessage(reason))
        end
    end
    if not silent then
        ctx:Print(string.format(L.WM_WP_TRACKING, waypoint.title or L.WM_WP_NONE))
    end
    RequestRefresh()
end

local function ApplyTrackedPin(ctx)
    local module = ctx and ctx.module
    local data = EnsureData(module)
    if not data or data.trackedId == nil then
        return false
    end
    local waypoint = FindWaypoint(data, data.trackedId)
    if not waypoint then
        return false
    end
    if not NativePinEnabled(module) then
        return true
    end
    EnsureNavigationCVar(ctx)
    return SetNativePin(waypoint)
end

function Views.ActivateNativePin(ctx)
    EnsureNavigationCVar(ctx)
    if ctx and type(ctx.AddCleanup) == "function" then
        ctx:AddCleanup(function()
            RestoreNavigationCVar(ctx)
        end)
    end
    local function apply()
        if ctx and type(ctx.IsActive) == "function" and not ctx:IsActive() then
            return
        end
        ApplyTrackedPin(ctx)
    end
    local function refreshMarker()
        if ctx and type(ctx.IsActive) == "function" and not ctx:IsActive() then
            return
        end
        RefreshNavigationMarker(ctx)
    end
    RefreshNavigationMarker(ctx)
    apply()
    if ctx and type(ctx.RegisterEvent) == "function" then
        ctx:RegisterEvent("PLAYER_ENTERING_WORLD", apply)
        ctx:RegisterEvent("NAVIGATION_FRAME_CREATED", refreshMarker)
        ctx:RegisterEvent("SUPER_TRACKING_CHANGED", refreshMarker)
    end
end

function Views.DeactivateNativePin(ctx)
    RestoreNavigationCVar(ctx)
    ClearNativePin()
end

Views.Waypoint = {
    EnsureData = EnsureData,
    SetNativePin = SetNativePin,
    ClearNativePin = ClearNativePin,
    ApplyTrackedPin = ApplyTrackedPin,
    IsNativePinShown = IsNativePinShown,
    PinFailureMessage = PinFailureMessage,
    GetPlayerPosition = GetPlayerPosition,
}
ns.Waypoint = Views.Waypoint

local function DeleteWaypoint(ctx, waypoint)
    local module = ctx.module
    local data = EnsureData(module)
    if not data or not waypoint then
        return
    end
    for index = #data.waypoints, 1, -1 do
        if data.waypoints[index] == waypoint or data.waypoints[index].id == waypoint.id then
            table.remove(data.waypoints, index)
            break
        end
    end
    if data.trackedId == waypoint.id then
        data.trackedId = nil
        ClearNativePin()
        RefreshNavigationMarker(ctx)
    end
    ctx:Print(string.format(L.WM_WP_DELETED, waypoint.title or L.WM_WP_NONE))
    RequestRefresh()
end

local function ClearTracking(ctx)
    local data = EnsureData(ctx.module)
    if data then
        data.trackedId = nil
    end
    ClearNativePin()
    RefreshNavigationMarker(ctx)
    ctx:Print(L.WM_WP_CLEARED)
    RequestRefresh()
end

-- List view -----------------------------------------------------------------

function Views.CreateList(page, ctx)
    local panel = { ctx = ctx }
    panel.values = {}

    local currentLabel = UI:CreateLabel(page, {
        kind = "muted",
        point = "TOPRIGHT",
        relativeTo = page,
        relativePoint = "TOPRIGHT",
        x = -24,
        y = -10,
        width = 500,
        align = "right",
        text = "",
    })
    panel.currentLabel = currentLabel

    local function AddCurrent()
        local module = ctx.module
        local data = EnsureData(module)
        if not data then
            return
        end
        local mapID, x, y = GetPlayerPosition()
        local title = Trim(panel.titleInput:GetText() or "")
        local nextID = (tonumber(data.nextId) or 0) + 1
        if title == "" then
            title = string.format(L.WM_WP_DEFAULT_NAME, nextID)
        end
        data.nextId = nextID
        local waypoint = {
            id = nextID,
            title = title,
            mapID = mapID,
            x = x,
            y = y,
            note = "",
            createdAt = (type(time) == "function" and time()) or 0,
        }
        data.waypoints[#data.waypoints + 1] = waypoint
        panel.titleInput:SetText("")
        ctx:Print(string.format(L.WM_WP_ADDED, title))
        TrackWaypoint(ctx, waypoint, true)
        panel:Refresh()
        RequestRefresh()
    end

    local titleInput = UI:CreateInput(page, {
        x = 0,
        y = -4,
        width = 280,
        height = 22,
        placeholder = L.WM_WP_NAME_PLACEHOLDER,
        onEnter = function()
            AddCurrent()
        end,
    })
    panel.titleInput = titleInput

    UI:CreateButton(page, {
        text = L.WM_WP_BTN_ADD,
        width = 126,
        height = 22,
        variant = "primary",
        x = 288,
        y = -2,
        onClick = AddCurrent,
    })

    local listHolder = UI:CreatePanel(page, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 0, -34 },
            { "BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0 },
        },
    })

    local listView = UI:CreateList(listHolder, {
        rowHeight = 34,
        rowWidth = 924,
        emptyText = L.WM_WP_EMPTY,
        onSelect = function(entry, index, row)
            if entry and entry.waypoint then
                TrackWaypoint(ctx, entry.waypoint)
                if page.__wmRefresh then
                    page.__wmRefresh()
                end
            end
        end,
        onBind = function(row, entry, index)
            if not row.titleText then
                row.titleText = UI:CreateLabel(row, {
                    kind = "value",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 8,
                    y = 0,
                    width = 194,
                })
                row.coordsText = UI:CreateLabel(row, {
                    kind = "body",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 208,
                    y = 0,
                    width = 160,
                })
                row.noteText = UI:CreateLabel(row, {
                    kind = "muted",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 374,
                    y = 0,
                    width = 234,
                })
                row.createdText = UI:CreateLabel(row, {
                    kind = "muted",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 616,
                    y = 0,
                    width = 150,
                })

                row.trackButton = UI:CreateButton(row, {
                    text = L.WM_WP_BTN_TRACK,
                    width = 60,
                    height = 20,
                    variant = "default",
                    point = "RIGHT",
                    relativeTo = row,
                    relativePoint = "RIGHT",
                    x = -68,
                    y = 0,
                    onClick = function()
                        local bound = row.entry
                        if bound and bound.waypoint then
                            TrackWaypoint(ctx, bound.waypoint)
                            if page.__wmRefresh then
                                page.__wmRefresh()
                            end
                        end
                    end,
                })
                row.deleteButton = UI:CreateButton(row, {
                    text = L.WM_WP_BTN_DELETE,
                    width = 60,
                    height = 20,
                    variant = "destructive",
                    point = "RIGHT",
                    relativeTo = row,
                    relativePoint = "RIGHT",
                    x = -4,
                    y = 0,
                    onClick = function()
                        local bound = row.entry
                        if bound and bound.waypoint then
                            local waypoint = bound.waypoint
                            UI:ShowConfirmDialog({
                                title = L.WM_WP_BTN_DELETE,
                                message = waypoint.title or L.WM_WP_NONE,
                                confirmText = L.WM_WP_BTN_DELETE,
                                danger = true,
                                onConfirm = function()
                                    DeleteWaypoint(ctx, waypoint)
                                    if page.__wmRefresh then
                                        page.__wmRefresh()
                                    end
                                end,
                            })
                        end
                    end,
                })
                if row.trackButton.SetFrameLevel then
                    row.trackButton:SetFrameLevel(row:GetFrameLevel() + 2)
                end
                if row.deleteButton.SetFrameLevel then
                    row.deleteButton:SetFrameLevel(row:GetFrameLevel() + 2)
                end
            end
            if entry then
                row.entry = entry
                local waypoint = entry.waypoint
                local tracked = ctx.module and ctx.module.db and ctx.module.db.data
                    and ctx.module.db.data.trackedId == waypoint.id
                local titleText = waypoint.title or L.WM_WP_NONE
                if tracked then
                    titleText = "★ " .. tostring(titleText)
                end
                row.titleText:SetText(titleText)
                row.coordsText:SetText(string.format(L.WM_WP_COORDS_FMT,
                    tonumber(waypoint.x) or 0.5, tonumber(waypoint.y) or 0.5))
                local note = type(waypoint.note) == "string" and waypoint.note or ""
                row.noteText:SetText(note ~= "" and note or L.WM_WP_NONE)
                row.createdText:SetText(FormatTimestamp(waypoint.createdAt))
            else
                row.entry = nil
            end
        end,
    })
    panel.listView = listView

    function panel:Refresh()
        local module = ctx.module
        local data = EnsureData(module)
        local mapID, x, y = GetPlayerPosition()
        panel.currentLabel:SetText(string.format(L.WM_WP_CURRENT_COORDS, GetMapName(mapID), x, y))

        local entries = {}
        local list = data and data.waypoints or {}
        for index, waypoint in ipairs(list) do
            if type(waypoint) == "table" then
                entries[#entries + 1] = {
                    waypoint = waypoint,
                    index = index,
                }
            end
        end
        panel.listView:SetData(entries)
        local trackedIndex
        local trackedId = data and data.trackedId
        if trackedId ~= nil then
            for entryIndex, entry in ipairs(entries) do
                if entry.waypoint.id == trackedId then
                    trackedIndex = entryIndex
                    break
                end
            end
        end
        panel.listView:Select(trackedIndex)
    end

    page.__wmRefresh = function()
        panel:Refresh()
    end
    panel:Refresh()
end

function Views.RefreshList(page, ctx)
    if page and page.__wmRefresh then
        page.__wmRefresh()
    end
end

-- Navigation view -----------------------------------------------------------

function Views.CreateNav(page, ctx)
    local panel = { ctx = ctx, values = {} }

    UI:CreateHeading(page, {
        title = L.WM_WP_SECTION_NAV,
        x = 0,
        y = -6,
        width = 360,
    })

    local clearButton = UI:CreateButton(page, {
        text = L.WM_WP_BTN_CLEAR,
        width = 120,
        height = 22,
        variant = "default",
        point = "TOPRIGHT",
        relativeTo = page,
        relativePoint = "TOPRIGHT",
        x = -24,
        y = -2,
        onClick = function()
            ClearTracking(ctx)
            if page.__wmRefresh then
                page.__wmRefresh()
            end
        end,
    })
    panel.clearButton = clearButton

    local stats = UI:CreatePanel(page, {
        variant = "panel",
        width = 880,
        height = 176,
        x = 0,
        y = -34,
    })
    panel.stats = stats

    local rows = {
        { key = "title", label = L.WM_WP_TITLE_FIELD },
        { key = "map", label = L.WM_WP_MAP_FIELD },
        { key = "coords", label = L.WM_WP_COORDS_FIELD },
        { key = "note", label = L.WM_WP_NOTE_FIELD },
        { key = "created", label = L.WM_WP_CREATED_FIELD },
        { key = "status", label = L.WM_WP_STATUS_FIELD },
    }
    local y = -14
    for _, row in ipairs(rows) do
        UI:CreateLabel(stats, {
            kind = "label",
            text = row.label,
            x = 14,
            y = y,
            width = 180,
        })
        panel.values[row.key] = UI:CreateLabel(stats, {
            kind = "value",
            text = L.WM_WP_NONE,
            x = 204,
            y = y,
            width = 662,
        })
        y = y - 26
    end

    panel.empty = UI:CreateEmptyState(page, {
        text = L.WM_WP_NAV_EMPTY,
        x = 6,
        y = -82,
        width = 560,
    })

    UI:CreateLabel(page, {
        kind = "muted",
        text = L.WM_WP_NAV_HINT,
        x = 0,
        y = -220,
        width = 880,
        wrap = true,
    })

    function panel:Refresh()
        local module = ctx.module
        local data = EnsureData(module)
        local waypoint
        if data and data.trackedId ~= nil then
            waypoint = FindWaypoint(data, data.trackedId)
            if not waypoint then
                data.trackedId = nil
            end
        end
        if not waypoint then
            panel.stats:Hide()
            panel.empty:Show()
            panel.clearButton:SetEnabled(false)
            return
        end
        panel.stats:Show()
        panel.empty:Hide()
        panel.clearButton:SetEnabled(true)

        panel.values.title:SetText(waypoint.title or L.WM_WP_NONE)
        panel.values.map:SetText(GetMapName(waypoint.mapID))
        panel.values.coords:SetText(string.format(L.WM_WP_COORDS_FMT,
            tonumber(waypoint.x) or 0.5, tonumber(waypoint.y) or 0.5))
        local note = type(waypoint.note) == "string" and waypoint.note or ""
        panel.values.note:SetText(note ~= "" and note or L.WM_WP_NONE)
        panel.values.created:SetText(FormatTimestamp(waypoint.createdAt))
        panel.values.status:SetText(NativePinEnabled(module)
            and (IsNativePinShown(waypoint) and L.WM_WP_STATUS_PINNED or L.WM_WP_STATUS_TRACKED)
            or L.WM_WP_STATUS_TRACKED)
    end

    page.__wmRefresh = function()
        panel:Refresh()
    end
    panel:Refresh()
end

function Views.RefreshNav(page, ctx)
    if page and page.__wmRefresh then
        page.__wmRefresh()
    end
end
