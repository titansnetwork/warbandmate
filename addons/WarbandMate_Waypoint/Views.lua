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

local function GetOption(ctx, key, default)
    if ctx and type(ctx.GetOption) == "function" then
        local ok, value = pcall(ctx.GetOption, ctx, key)
        if ok and value ~= nil then
            return value
        end
    end
    return default
end

local function OptionEnabled(ctx, key, default)
    local value = GetOption(ctx, key, default)
    if value == nil then
        return default ~= false
    end
    return value ~= false and value ~= 0 and value ~= "0"
end

local function IsMapWaypointable(mapID)
    if C_Map and type(C_Map.CanSetUserWaypointOnMap) == "function" then
        local ok, canSet = pcall(C_Map.CanSetUserWaypointOnMap, mapID)
        if ok then
            return canSet == true
        end
    end
    return true
end

local function ConvertMapPositionToParent(mapID, parentMapID, x, y)
    if not (C_Map and type(C_Map.GetWorldPosFromMapPos) == "function"
        and type(CreateVector2D) == "function")
    then
        return nil
    end
    local function ReadWorldPosition(map, wx, wy)
        local okVec, vec = pcall(CreateVector2D, wx, wy)
        if not okVec or not vec then
            return nil
        end
        local ok, _, pos = pcall(C_Map.GetWorldPosFromMapPos, map, vec)
        if not ok or not pos then
            return nil
        end
        local px, py
        local okGet = pcall(function()
            px, py = pos:GetXY()
        end)
        if okGet then
            px, py = SafeNumber(px), SafeNumber(py)
        end
        if not px or not py then
            px, py = SafeNumber(pos.x), SafeNumber(pos.y)
        end
        if not px or not py then
            return nil
        end
        return px, py
    end
    local c0x, c0y = ReadWorldPosition(mapID, 0, 0)
    local cRx, cRy = ReadWorldPosition(mapID, 1, 0)
    local cBx, cBy = ReadWorldPosition(mapID, 0, 1)
    local p0x, p0y = ReadWorldPosition(parentMapID, 0, 0)
    local pRx, pRy = ReadWorldPosition(parentMapID, 1, 0)
    local pBx, pBy = ReadWorldPosition(parentMapID, 0, 1)
    if not (c0x and cRx and cBx and p0x and pRx and pBx) then
        return nil
    end
    local worldX = c0x + x * (cRx - c0x) + y * (cBx - c0x)
    local worldY = c0y + x * (cRy - c0y) + y * (cBy - c0y)
    local offsetX, offsetY = worldX - p0x, worldY - p0y
    local bXx, bYx = pRx - p0x, pBx - p0x
    local bXy, bYy = pRy - p0y, pBy - p0y
    local determinant = bXx * bYy - bYx * bXy
    if determinant == 0 then
        return nil
    end
    local nx = (offsetX * bYy - offsetY * bYx) / determinant
    local ny = (offsetY * bXx - offsetX * bXy) / determinant
    return Clamp01(nx), Clamp01(ny)
end

local function ResolveWaypointCoordinates(mapID, x, y)
    mapID = SafeNumber(mapID)
    if not mapID or mapID <= 0 then
        return nil
    end
    mapID = math.floor(mapID)
    x, y = Clamp01(x), Clamp01(y)
    if IsMapWaypointable(mapID) then
        return mapID, x, y
    end
    local current = mapID
    for _ = 1, 4 do
        local info = C_Map and type(C_Map.GetMapInfo) == "function"
            and SafeCall(C_Map.GetMapInfo, current) or nil
        local parent = type(info) == "table" and SafeNumber(info.parentMapID) or nil
        if not parent or parent <= 0 then
            break
        end
        parent = math.floor(parent)
        local nx, ny = ConvertMapPositionToParent(current, parent, x, y)
        if not nx or not ny then
            break
        end
        current, x, y = parent, nx, ny
        if IsMapWaypointable(current) then
            return current, x, y
        end
    end
    return nil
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
    local function Verify()
        return ReadNavigationCVar() == text
    end
    if C_CVar and type(C_CVar.SetCVar) == "function" then
        local ok, result = pcall(C_CVar.SetCVar, "showInGameNavigation", text)
        if ok and result ~= false and Verify() then
            return true
        end
    end
    if type(SetCVar) == "function" then
        local ok, result = pcall(SetCVar, "showInGameNavigation", text)
        if ok and result ~= false and Verify() then
            return true
        end
        -- WaypointUI writes this CVar through the legacy wrapper with a
        -- boolean value; keep it as a second fallback for clients where
        -- C_CVar.SetCVar behaves differently.
        ok, result = pcall(SetCVar, "showInGameNavigation", text == "1")
        if ok and result ~= false and Verify() then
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

local function GetCurrentMapID()
    if not (C_Map and type(C_Map.GetBestMapForUnit) == "function") then
        return nil
    end
    local ok, value = pcall(C_Map.GetBestMapForUnit, "player")
    value = ok and SafeNumber(value) or nil
    if value and value > 0 then
        return math.floor(value)
    end
    return nil
end

local function ParseCoordinateValue(text)
    if type(text) ~= "string" then
        return nil
    end
    local raw = Trim(text)
    if raw == "" then
        return nil
    end
    local forcedPercent = raw:match("^([%d%.,%-]+)%%$")
    local numericText = forcedPercent or raw:gsub(",", ".")
    local value = SafeNumber(numericText)
    if value == nil or value < 0 then
        return nil
    end
    if forcedPercent then
        if value > 100 then
            return nil
        end
        return value / 100
    end
    if value <= 1 then
        return value
    elseif value <= 100 then
        return value / 100
    end
    return nil
end

local function ParseWayArgs(input, currentMapID)
    local text = Trim(tostring(input or ""))
    if text == "" then
        return nil, L.WM_WP_CMD_USAGE
    end
    local tokens = {}
    for token in text:gmatch("%S+") do
        tokens[#tokens + 1] = token
    end
    local mapID = currentMapID
    local first = tokens[1] or ""
    local explicit = first:lower():match("^map:(%d+)$") or first:match("^#(%d+)$")
    if explicit then
        mapID = SafeNumber(explicit)
        table.remove(tokens, 1)
    elseif #tokens >= 3 then
        local candidateMap = SafeNumber(tokens[1])
        if candidateMap and candidateMap > 100
            and ParseCoordinateValue(tokens[2]) ~= nil
            and ParseCoordinateValue(tokens[3]) ~= nil then
            mapID = candidateMap
            table.remove(tokens, 1)
        end
    end
    if #tokens < 2 then
        return nil, L.WM_WP_CMD_USAGE
    end
    local x = ParseCoordinateValue(tokens[1])
    local y = ParseCoordinateValue(tokens[2])
    if not x or not y then
        return nil, L.WM_WP_CMD_INVALID_COORDS
    end
    mapID = SafeNumber(mapID)
    if not mapID or mapID <= 0 then
        return nil, L.WM_WP_CMD_NO_MAP
    end
    local title = ""
    if #tokens > 2 then
        title = Trim(table.concat(tokens, " ", 3))
    end
    return {
        mapID = math.floor(mapID),
        x = Clamp01(x),
        y = Clamp01(y),
        title = title,
    }
end

local function EncodeWaypointField(text)
    local value = tostring(text or "")
    value = value:gsub("%%", "%%25")
    value = value:gsub("|", "%%7C")
    value = value:gsub(";", "%%3B")
    value = value:gsub("\r", "%%0D")
    value = value:gsub("\n", "%%0A")
    return value
end

local function DecodeWaypointField(text)
    return (tostring(text or ""):gsub("%%(%x%x)", function(hex)
        return string.char(tonumber(hex, 16))
    end))
end

local function ExportWaypoints(data)
    local lines = {}
    for _, waypoint in ipairs(data and data.waypoints or {}) do
        if type(waypoint) == "table" then
            lines[#lines + 1] = string.format("WMWP1|%d|%.4f|%.4f|%s|%s|%d",
                math.floor(SafeNumber(waypoint.mapID) or 0),
                SafeNumber(waypoint.x) or 0.5,
                SafeNumber(waypoint.y) or 0.5,
                EncodeWaypointField(waypoint.title or ""),
                EncodeWaypointField(waypoint.note or ""),
                math.floor(SafeNumber(waypoint.createdAt) or 0))
        end
    end
    return table.concat(lines, ";")
end

local function AddWaypointRecord(ctx, title, mapID, x, y, note, createdAt, silent)
    local data = EnsureData(ctx and ctx.module)
    if not data then
        return nil
    end
    mapID = SafeNumber(mapID)
    if not mapID or mapID <= 0 then
        return nil
    end
    local nextID = math.floor((SafeNumber(data.nextId) or 0) + 1)
    title = Trim(tostring(title or ""))
    if title == "" then
        title = string.format(L.WM_WP_DEFAULT_NAME, nextID)
    end
    local waypoint = {
        id = nextID,
        title = title,
        mapID = math.floor(mapID),
        x = Clamp01(x),
        y = Clamp01(y),
        note = type(note) == "string" and Trim(note) or "",
        createdAt = SafeNumber(createdAt) or (type(time) == "function" and time()) or 0,
    }
    data.nextId = nextID
    data.waypoints[#data.waypoints + 1] = waypoint
    if not silent then
        ctx:Print(string.format(L.WM_WP_ADDED, title))
    end
    return waypoint
end

local function GetSavedWaypointDetail(waypoint)
    if type(waypoint) ~= "table" then
        return ""
    end
    local mapName = GetMapName(waypoint.mapID)
    local coords = string.format(L.WM_WP_COORDS_FMT,
        SafeNumber(waypoint.x) or 0.5, SafeNumber(waypoint.y) or 0.5)
    local text = mapName .. " " .. coords
    local note = type(waypoint.note) == "string" and Trim(waypoint.note) or ""
    if note ~= "" then
        text = text .. " ? " .. note
    end
    return text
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

local InstallMapHooks

local worldMarker = {
    active = false,
    frame = nil,
    ctx = nil,
    navFrame = nil,
    hideNative = false,
    hooksInstalled = false,
    mode = nil,
}

local function GetNavigationFrame()
    if C_Navigation and type(C_Navigation.GetFrame) == "function" then
        local ok, frame = pcall(C_Navigation.GetFrame)
        if ok and frame then
            return frame
        end
    end
    local tracked = GetSuperTrackedFrame()
    if tracked and tracked.navFrame then
        return tracked.navFrame
    end
    return nil
end

local function ReadNavigationDistance()
    if C_Navigation and type(C_Navigation.GetDistance) == "function" then
        local ok, value = pcall(C_Navigation.GetDistance)
        if ok then
            return SafeNumber(value)
        end
    end
    return nil
end

local function InstallNativeArrowHooks()
    if worldMarker.hooksInstalled then
        return
    end
    local frame = GetSuperTrackedFrame()
    if not frame or type(hooksecurefunc) ~= "function" then
        return
    end
    worldMarker.hooksInstalled = true
    local function hideIfOwned()
        if worldMarker.hideNative then
            pcall(frame.Hide, frame)
        end
    end
    if type(frame.SetShown) == "function" then
        pcall(hooksecurefunc, frame, "SetShown", hideIfOwned)
    end
    if type(frame.Show) == "function" then
        pcall(hooksecurefunc, frame, "Show", hideIfOwned)
    end
end

local function SetNativeArrowHidden(hidden)
    local frame = GetSuperTrackedFrame()
    local shouldHide = hidden and true or false
    local wasHiding = worldMarker.hideNative
    worldMarker.hideNative = shouldHide
    if not frame then
        return
    end
    if shouldHide then
        InstallNativeArrowHooks()
        pcall(frame.Hide, frame)
    elseif wasHiding then
        if type(frame.CheckInitializeNavigationFrame) == "function" then
            pcall(frame.CheckInitializeNavigationFrame, frame)
        end
        if frame.navFrame and type(frame.SetShown) == "function" then
            pcall(frame.SetShown, frame, true)
        end
    end
end

local function HideWorldMarker()
    if worldMarker.frame and type(worldMarker.frame.Hide) == "function" then
        pcall(worldMarker.frame.Hide, worldMarker.frame)
    end
    worldMarker.applied = nil
    worldMarker.mode = nil
    SetNativeArrowHidden(false)
end

local function MigrateMarkerOptions(module)
    local db = module and module.db
    if type(db) ~= "table" then
        return
    end
    if (SafeNumber(db.markerModesVersion) or 0) >= 1 then
        return
    end
    local options = module.settings and module.settings.options
        and module.settings.options["waypoint.nativePin"]
    if type(options) == "table" and SafeNumber(options.pinpointDistance) == 30 then
        -- v2.0.0 stored the old 30 yd default for the single near overlay;
        -- the WaypointUI-aligned threshold is 325 yd on retail.
        options.pinpointDistance = 325
    end
    db.markerModesVersion = 1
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
    HideWorldMarker()
    RestoreNavigationMarker()
end

local function CreateMapPoint(mapID, x, y)
    if not UiMapPoint then
        return nil
    end
    if type(UiMapPoint.CreateFromVector2D) == "function"
        and type(CreateVector2D) == "function"
    then
        local okVector, position = pcall(CreateVector2D, x, y)
        if okVector and position then
            local okPoint, created = pcall(UiMapPoint.CreateFromVector2D, mapID, position)
            if okPoint and created then
                return created
            end
        end
    end
    if type(UiMapPoint.CreateFromCoordinates) == "function" then
        local okPoint, created = pcall(UiMapPoint.CreateFromCoordinates, mapID, x, y)
        if okPoint and created then
            return created
        end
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
    local mapID = waypoint and SafeNumber(waypoint.mapID or waypoint.mapId)
    if not mapID or mapID <= 0 then
        return false, "nomap"
    end
    local resolvedMap, x, y = ResolveWaypointCoordinates(mapID,
        Clamp01(waypoint and waypoint.x), Clamp01(waypoint and waypoint.y))
    if not resolvedMap then
        return false, "map"
    end
    if type(C_Map.CanSetUserWaypointOnMap) == "function" then
        local okCan, canSet = pcall(C_Map.CanSetUserWaypointOnMap, resolvedMap)
        if not okCan then
            return false, "unsupported"
        end
        if canSet == false then
            return false, "map"
        end
    end
    local point = CreateMapPoint(resolvedMap, x, y)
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
    local targetMap, tx, ty = ResolveWaypointCoordinates(
        waypoint.mapID or waypoint.mapId, waypoint.x, waypoint.y)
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

local function IsWaypointSuperTracked()
    if C_SuperTrack and type(C_SuperTrack.IsSuperTrackingUserWaypoint) == "function" then
        local ok, active = pcall(C_SuperTrack.IsSuperTrackingUserWaypoint)
        if ok and active == false then
            return false
        end
    end
    return true
end

local function IsNativeArrowVisible()
    local frame = GetSuperTrackedFrame()
    if not frame then
        return false
    end
    if type(frame.IsShown) == "function" then
        local ok, shown = pcall(frame.IsShown, frame)
        if ok and not shown then
            return false
        end
    elseif frame.shown == false then
        return false
    end
    if type(frame.GetAlpha) == "function" then
        local ok, alpha = pcall(frame.GetAlpha, frame)
        local value = ok and SafeNumber(alpha) or nil
        if value and value <= 0.05 then
            return false
        end
    end
    return true
end

local function EnumMember(enumName, key)
    local enum = type(Enum) == "table" and Enum[enumName] or nil
    if type(enum) ~= "table" then
        return nil
    end
    local value = enum[key]
    if IsSecret(value) then
        return nil
    end
    return SafeNumber(value)
end

local function CallNamespaceNumber(namespace, methodName, ...)
    if not namespace or type(namespace) ~= "table" and type(namespace) ~= "userdata" then
        return nil
    end
    local method = namespace[methodName]
    if type(method) ~= "function" then
        return nil
    end
    local ok, value = pcall(method, ...)
    if not ok then
        return nil
    end
    return SafeNumber(value)
end

local DEFAULT_CONTEXT_TEXTURE = "Interface\\AddOns\\WarbandMate\\media\\waypoint_marker.tga"

local function DefaultContextIconSpec()
    return { kind = "texture", path = DEFAULT_CONTEXT_TEXTURE, recolor = false }
end

local function GetQuestContextIconAtlas(questID)
    questID = SafeNumber(questID)
    if not questID then
        return nil
    end
    local id = math.floor(questID)
    local isCompleted, isActive = false, false
    if C_QuestLog and type(C_QuestLog.ReadyForTurnIn) == "function" then
        local ok, value = pcall(C_QuestLog.ReadyForTurnIn, id)
        isCompleted = ok and not IsSecret(value) and value == true
    end
    if C_QuestLog and type(C_QuestLog.IsOnQuest) == "function" then
        local ok, value = pcall(C_QuestLog.IsOnQuest, id)
        isActive = ok and not IsSecret(value) and value == true
    end
    if isCompleted then
        return "UI-QuestPoi-QuestBangTurnIn"
    elseif isActive then
        return "Quest-In-Progress-Icon-yellow"
    end
    return "Navigation-Tracked-Icon"
end

local function ResolveContextIconSpec()
    local superTrack = type(C_SuperTrack) == "table" and C_SuperTrack or nil
    local pinType = CallNamespaceNumber(superTrack, "GetHighestPrioritySuperTrackingType")
    local poiType, poiID = nil, nil
    if superTrack and type(superTrack.GetSuperTrackedMapPin) == "function" then
        local ok, first, second = pcall(superTrack.GetSuperTrackedMapPin)
        if ok then
            poiType = SafeNumber(first)
            poiID = SafeNumber(second)
        end
    end
    local questID = CallNamespaceNumber(superTrack, "GetSuperTrackedQuestID")
    local vignetteID = CallNamespaceNumber(superTrack, "GetSuperTrackedVignette")
    local poiInfo = nil
    if poiID and C_AreaPoiInfo and type(C_AreaPoiInfo.GetAreaPOIInfo) == "function" then
        local ok, info = pcall(C_AreaPoiInfo.GetAreaPOIInfo, nil, poiID)
        if ok and type(info) == "table" and not IsSecret(info) then
            poiInfo = info
        end
    end

    if pinType ~= nil and pinType == EnumMember("SuperTrackingType", "Quest") and questID then
        local worldQuest = false
        if C_QuestLog and type(C_QuestLog.IsWorldQuest) == "function" then
            local ok, value = pcall(C_QuestLog.IsWorldQuest, questID)
            worldQuest = ok and not IsSecret(value) and value == true
        end
        if worldQuest then
            return { kind = "atlas", path = "worldquest-icon", recolor = false }
        end
        local questAtlas = GetQuestContextIconAtlas(questID)
        if questAtlas then
            return { kind = "atlas", path = questAtlas, recolor = false }
        end
    end

    if pinType ~= nil and pinType == EnumMember("SuperTrackingType", "Corpse") then
        return { kind = "atlas", path = "Navigation-Tombstone-Icon", recolor = false }
    elseif poiType ~= nil and poiType == EnumMember("SuperTrackingMapPinType", "TaxiNode") then
        return { kind = "atlas", path = "Crosshair_Taxi_128", recolor = false }
    elseif poiInfo and type(poiInfo.atlasName) == "string" and poiInfo.atlasName ~= "" then
        return { kind = "atlas", path = poiInfo.atlasName, recolor = false }
    elseif pinType ~= nil and (pinType == EnumMember("SuperTrackingType", "UserWaypoint")
        or pinType == EnumMember("SuperTrackingType", "Content")) then
        return DefaultContextIconSpec()
    elseif poiType ~= nil and poiType == EnumMember("SuperTrackingMapPinType", "DigSite") then
        return { kind = "atlas", path = "ArchBlob", recolor = false }
    elseif poiType ~= nil and poiType == EnumMember("SuperTrackingMapPinType", "QuestOffer") then
        return DefaultContextIconSpec()
    elseif vignetteID ~= nil and vignetteID > 0 then
        return { kind = "atlas", path = "VignetteKill", recolor = false }
    end
    return DefaultContextIconSpec()
end

local function GetSuperTrackedTitle()
    if C_SuperTrack and type(C_SuperTrack.GetSuperTrackedItemName) == "function" then
        local ok, name, description = pcall(C_SuperTrack.GetSuperTrackedItemName)
        if ok and type(name) == "string" and name ~= "" and not IsSecret(name) then
            return name
        elseif ok and type(description) == "string" and description ~= "" and not IsSecret(description) then
            return description
        end
    end
    local questID = CallNamespaceNumber(C_SuperTrack, "GetSuperTrackedQuestID")
    if questID and C_QuestLog and type(C_QuestLog.GetTitleForQuestID) == "function" then
        local ok, title = pcall(C_QuestLog.GetTitleForQuestID, math.floor(questID))
        if ok and type(title) == "string" and title ~= "" and not IsSecret(title) then
            return title
        end
    end
    local _, poiID = nil, nil
    if C_SuperTrack and type(C_SuperTrack.GetSuperTrackedMapPin) == "function" then
        local ok, _, second = pcall(C_SuperTrack.GetSuperTrackedMapPin)
        if ok then
            poiID = SafeNumber(second)
        end
    end
    if poiID and C_AreaPoiInfo and type(C_AreaPoiInfo.GetAreaPOIInfo) == "function" then
        local ok, info = pcall(C_AreaPoiInfo.GetAreaPOIInfo, nil, poiID)
        if ok and type(info) == "table" and not IsSecret(info) then
            local okName, name = pcall(function() return info.name end)
            if okName and type(name) == "string" and name ~= "" and not IsSecret(name) then
                return name
            end
        end
    end
    return L.WM_WP_NONE
end

local function GetSuperTrackedDetail()
    if C_SuperTrack and type(C_SuperTrack.GetSuperTrackedItemName) == "function" then
        local ok, _, description = pcall(C_SuperTrack.GetSuperTrackedItemName)
        if ok and type(description) == "string" and description ~= ""
            and not IsSecret(description) then
            return description
        end
    end
    local questID = CallNamespaceNumber(C_SuperTrack, "GetSuperTrackedQuestID")
    local mapID = GetCurrentMapID()
    if questID and mapID and C_QuestLog and type(C_QuestLog.GetNextWaypointForMap) == "function" then
        local ok, x, y = pcall(C_QuestLog.GetNextWaypointForMap, math.floor(questID), mapID)
        x, y = ok and SafeNumber(x) or nil, ok and SafeNumber(y) or nil
        if x and y then
            return string.format(L.WM_WP_COORDS_FMT, Clamp01(x), Clamp01(y))
        end
    end
    return ""
end

local function ReadNavigationScreenState()
    local valid = true
    local clamped = false
    if C_Navigation then
        if type(C_Navigation.HasValidScreenPosition) == "function" then
            local ok, value = pcall(C_Navigation.HasValidScreenPosition)
            if ok and not IsSecret(value) and value == false then
                valid = false
            end
        end
        if type(C_Navigation.WasClampedToScreen) == "function" then
            local ok, value = pcall(C_Navigation.WasClampedToScreen)
            if ok and not IsSecret(value) and value == true then
                clamped = true
            end
        end
    end
    return valid, clamped
end

local function RefreshWorldMarker(ctx)
    local module = ctx and ctx.module
    local frame = worldMarker.frame
    if not worldMarker.active or not module or not NativePinEnabled(module) then
        HideWorldMarker()
        return false
    end
    MigrateMarkerOptions(module)
    local data = EnsureData(module)
    local savedWaypoint = data and data.trackedId ~= nil
        and FindWaypoint(data, data.trackedId) or nil
    local navFrame = GetNavigationFrame()
    local superTracked = IsAnySuperTracked()
    local savedValid = savedWaypoint ~= nil and IsNativePinShown(savedWaypoint)
        and IsWaypointSuperTracked()
    if not navFrame or (not superTracked and not savedValid) then
        HideWorldMarker()
        return false
    end
    local priorityType = CallNamespaceNumber(C_SuperTrack, "GetHighestPrioritySuperTrackingType")
    local userWaypointType = EnumMember("SuperTrackingType", "UserWaypoint")
    local useSaved = savedValid and (priorityType == nil or priorityType == userWaypointType)
    local title = useSaved and (savedWaypoint.title or L.WM_WP_NONE) or GetSuperTrackedTitle()
    local validScreen, clamped = ReadNavigationScreenState()
    if not validScreen or clamped then
        -- Mirrors WaypointUI's hidden/edge modes: hide the custom marker when
        -- there is no valid screen position or the target is clamped off-screen.
        -- HideWorldMarker restores Blizzard's native clamped edge arrow, so an
        -- off-screen target still gives direction even when hideNativeArrow is on.
        HideWorldMarker()
        return false
    end
    if not frame then
        if not UI or type(UI.CreateWorldMarker) ~= "function" then
            return false
        end
        local okCreate, created = pcall(UI.CreateWorldMarker, UI, UIParent, {
            name = "WarbandMateWaypointMarker",
        })
        if not okCreate or not created then
            return false
        end
        frame = created
        worldMarker.frame = frame
        worldMarker.applied = nil
    end
    local applied = worldMarker.applied
    if not applied then
        applied = {}
        worldMarker.applied = applied
    end
    local distance = ReadNavigationDistance()
    local showPinpointOption = OptionEnabled(ctx, "showPinpoint", true)
    local pinpointDistance = SafeNumber(GetOption(ctx, "pinpointDistance", 325)) or 325
    if pinpointDistance < 50 then
        pinpointDistance = 50
    elseif pinpointDistance > 500 then
        pinpointDistance = 500
    end
    local hideDistance = SafeNumber(GetOption(ctx, "hideDistance", 25)) or 25
    if hideDistance < 1 then
        hideDistance = 1
    elseif hideDistance > 100 then
        hideDistance = 100
    end
    -- WaypointUI-style distance modes:
    --   hidden   (<= hideDistance): hide the custom marker, restore native arrow
    --   pinpoint (< pinpointDistance): beam is replaced by the close-range frame
    --   waypoint (>= pinpointDistance): tall beam + marker + name/distance
    local markerMode = "waypoint"
    if distance and distance >= 0 then
        if distance <= hideDistance then
            markerMode = "hidden"
        elseif showPinpointOption and distance < pinpointDistance then
            markerMode = "pinpoint"
        end
    end
    if markerMode == "hidden" then
        HideWorldMarker()
        return false
    end
    worldMarker.mode = markerMode

    local scale = SafeNumber(GetOption(ctx, "markerScale", 1)) or 1
    if applied.scale ~= scale then
        frame:SetMarkerScale(scale)
        applied.scale = scale
    end
    local alpha = SafeNumber(GetOption(ctx, "markerAlpha", 1)) or 1
    if applied.alpha ~= alpha then
        frame:SetMarkerAlpha(alpha)
        applied.alpha = alpha
    end
    local beamColor = GetOption(ctx, "beamColor", "#FFF1B4")
    if type(beamColor) ~= "string" then
        beamColor = "#FFF1B4"
    end
    if applied.beamColor ~= beamColor then
        frame:SetBeamColor(beamColor)
        applied.beamColor = beamColor
    end
    local hideNative = OptionEnabled(ctx, "hideNativeArrow", true)
    if hideNative then
        SetNativeArrowHidden(true)
    else
        SetNativeArrowHidden(false)
    end
    local nativeVisible = (not hideNative) and IsNativeArrowVisible()
    local nativeFrame = nativeVisible and GetSuperTrackedFrame() or nil
    if applied.nativeMode ~= nativeVisible
        or (nativeVisible and applied.nativeFrame ~= nativeFrame) then
        frame:SetNativeArrowMode(nativeVisible, nativeFrame)
        applied.nativeMode = nativeVisible
        applied.nativeFrame = nativeFrame
    end
    -- Keep the beam geometry identical in both modes (constant -25 bottom
    -- offset and 500 px height). In pinpoint mode the beam is replaced by the
    -- close-range target frame; when the native arrow is visible only the beam
    -- stays behind it and the custom icon/info/target frame stay hidden.
    local beamForMode = markerMode == "waypoint" or nativeVisible
    local showBeam = OptionEnabled(ctx, "showBeam", true) and beamForMode
    if applied.showBeam ~= showBeam then
        frame:SetBeamShown(showBeam)
        applied.showBeam = showBeam
    end
    local showIcon = not nativeVisible
    if applied.showIcon ~= showIcon then
        frame:SetIconShown(showIcon)
        applied.showIcon = showIcon
    end
    local showInfo = (not nativeVisible) and OptionEnabled(ctx, "showInfo", true)
    if applied.showInfo ~= showInfo then
        frame:SetInfoShown(showInfo)
        applied.showInfo = showInfo
    end
    local anchor = nativeFrame or navFrame
    if applied.anchor ~= anchor then
        frame:AnchorTo(anchor)
        applied.anchor = anchor
    end
    frame:SetContextIcon(ResolveContextIconSpec())
    frame:SetTitle(title)
    if distance and distance >= 0 then
        frame:SetDistance(string.format(L.WM_WP_DISTANCE_FMT, math.floor(distance + 0.5)))
    else
        frame:SetDistance("")
    end
    local detailText = ""
    if showInfo and markerMode == "pinpoint" then
        if useSaved and savedWaypoint then
            detailText = GetSavedWaypointDetail(savedWaypoint)
        else
            detailText = GetSuperTrackedDetail()
        end
    end
    if applied.detailText ~= detailText then
        frame:SetDetail(detailText)
        applied.detailText = detailText
    end
    if type(frame.IsShown) == "function" then
        local okShown, shown = pcall(frame.IsShown, frame)
        if (not okShown or not shown) and type(frame.Show) == "function" then
            pcall(frame.Show, frame)
        end
    elseif type(frame.Show) == "function" then
        pcall(frame.Show, frame)
    end
    worldMarker.navFrame = navFrame
    return true
end

function Views.RefreshWorldMarker(ctx)
    return RefreshWorldMarker(ctx)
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
    RefreshNavigationMarker(ctx)
    RefreshWorldMarker(ctx)
    if not silent then
        ctx:Print(string.format(L.WM_WP_TRACKING, waypoint.title or L.WM_WP_NONE))
    end
    RequestRefresh()
end

local function ApplyTrackedPin(ctx)
    local module = ctx and ctx.module
    local data = EnsureData(module)
    if not data or data.trackedId == nil then
        RefreshWorldMarker(ctx)
        return false
    end
    local waypoint = FindWaypoint(data, data.trackedId)
    if not waypoint then
        RefreshWorldMarker(ctx)
        return false
    end
    if not NativePinEnabled(module) then
        RefreshWorldMarker(ctx)
        return true
    end
    -- Entering the world must not overwrite an active supertracked scenario
    -- task / world quest / map pin with the old saved waypoint. Only apply the
    -- saved pin automatically when nothing else is being tracked.
    local priorityType = CallNamespaceNumber(C_SuperTrack, "GetHighestPrioritySuperTrackingType")
    local userWaypointType = EnumMember("SuperTrackingType", "UserWaypoint")
    local otherTracked = priorityType ~= nil and priorityType ~= userWaypointType
    if not otherTracked then
        local questID = CallNamespaceNumber(C_SuperTrack, "GetSuperTrackedQuestID")
        if questID and questID > 0 then
            otherTracked = true
        end
    end
    if not otherTracked and C_SuperTrack
        and type(C_SuperTrack.GetSuperTrackedContent) == "function" then
        local ok, trackableType = pcall(C_SuperTrack.GetSuperTrackedContent)
        if ok and trackableType ~= nil then
            otherTracked = true
        end
    end
    if otherTracked then
        RefreshWorldMarker(ctx)
        return false, "supertracked"
    end
    EnsureNavigationCVar(ctx)
    local ok, reason = SetNativePin(waypoint)
    RefreshWorldMarker(ctx)
    return ok, reason
end

function Views.ActivateNativePin(ctx)
    MigrateMarkerOptions(ctx and ctx.module)
    worldMarker.active = true
    worldMarker.ctx = ctx
    EnsureNavigationCVar(ctx)
    if InstallMapHooks then
        InstallMapHooks()
    end
    if ctx and type(ctx.AddCleanup) == "function" then
        ctx:AddCleanup(function()
            worldMarker.active = false
            HideWorldMarker()
            worldMarker.ctx = nil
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
        RefreshWorldMarker(ctx)
        if InstallMapHooks then
            InstallMapHooks()
        end
    end
    RefreshNavigationMarker(ctx)
    apply()
    if ctx and type(ctx.RegisterEvent) == "function" then
        ctx:RegisterEvent("PLAYER_ENTERING_WORLD", apply)
        ctx:RegisterEvent("NAVIGATION_FRAME_CREATED", refreshMarker)
        ctx:RegisterEvent("NAVIGATION_FRAME_DESTROYED", refreshMarker)
        ctx:RegisterEvent("SUPER_TRACKING_CHANGED", refreshMarker)
        ctx:RegisterEvent("USER_WAYPOINT_UPDATED", refreshMarker)
    end
    if ctx and type(ctx.NewTicker) == "function" then
        ctx:NewTicker(0.25, function()
            if ctx and type(ctx.IsActive) == "function" and not ctx:IsActive() then
                return
            end
            RefreshWorldMarker(ctx)
        end)
    end
end

function Views.DeactivateNativePin(ctx)
    worldMarker.active = false
    HideWorldMarker()
    worldMarker.ctx = nil
    RestoreNavigationCVar(ctx)
    ClearNativePin()
end

Views.Waypoint = {
    EnsureData = EnsureData,
    SetNativePin = SetNativePin,
    ClearNativePin = ClearNativePin,
    ApplyTrackedPin = ApplyTrackedPin,
    IsNativePinShown = IsNativePinShown,
    RefreshWorldMarker = RefreshWorldMarker,
    PinFailureMessage = PinFailureMessage,
    GetPlayerPosition = GetPlayerPosition,
    ExportWaypoints = ExportWaypoints,
    AddWaypoint = AddWaypointRecord,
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
        RefreshWorldMarker(ctx)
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
    RefreshWorldMarker(ctx)
    ctx:Print(L.WM_WP_CLEARED)
    RequestRefresh()
end

local function ImportWaypoints(ctx, payload)
    local data = EnsureData(ctx and ctx.module)
    if not data or type(payload) ~= "string" or Trim(payload) == "" then
        return 0, 0, nil
    end
    local currentMapID = GetCurrentMapID() or 0
    local imported, failed, lastAdded = 0, 0, nil
    for chunk in payload:gmatch("[^;\r\n]+") do
        local text = Trim(chunk)
        if text ~= "" then
            local added
            if text:sub(1, 6) == "WMWP1|" then
                local fields = {}
                for part in (text .. "|"):gmatch("(.-)|") do
                    fields[#fields + 1] = part
                end
                local mapID = SafeNumber(fields[2])
                local x = ParseCoordinateValue(fields[3])
                local y = ParseCoordinateValue(fields[4])
                if mapID and mapID > 0 and x and y then
                    added = AddWaypointRecord(ctx, DecodeWaypointField(fields[5]),
                        mapID, x, y, DecodeWaypointField(fields[6]),
                        SafeNumber(fields[7]) or nil, true)
                end
            else
                local commandText = text:gsub("^%s*/?way%s+", ""):gsub("^%s*way%s+", "")
                local parsed = ParseWayArgs(commandText, currentMapID)
                if parsed then
                    added = AddWaypointRecord(ctx, parsed.title, parsed.mapID,
                        parsed.x, parsed.y, "", nil, true)
                end
            end
            if added then
                imported = imported + 1
                lastAdded = added
            else
                failed = failed + 1
            end
        end
    end
    if lastAdded then
        TrackWaypoint(ctx, lastAdded, true)
        RequestRefresh()
    end
    return imported, failed, lastAdded
end

local function PlaceWaypointAt(ctx, mapID, x, y)
    local waypoint = AddWaypointRecord(ctx, "", mapID, x, y, "", nil, true)
    if not waypoint then
        return false
    end
    ctx:Print(string.format(L.WM_WP_ADDED, waypoint.title))
    TrackWaypoint(ctx, waypoint, true)
    RequestRefresh()
    return true
end

function Views.HandleWayCommand(input)
    local ctx = worldMarker.ctx
    if not ctx or not worldMarker.active then
        local message = L.WM_WP_CMD_DISABLED
        if WarbandMateAPI and type(WarbandMateAPI.Print) == "function" then
            pcall(WarbandMateAPI.Print, WarbandMateAPI, message)
        else
            print(message)
        end
        return false
    end
    local text = Trim(input or "")
    local lower = text:lower()
    if lower == "help" or lower == "?" then
        ctx:Print(L.WM_WP_CMD_HELP)
        return true
    end
    if lower == "clear" or lower == "stop" then
        ClearTracking(ctx)
        return true
    end
    if lower == "export" then
        local payload = ExportWaypoints(EnsureData(ctx.module))
        if payload == "" then
            ctx:Print(L.WM_WP_CMD_EXPORT_EMPTY)
            return false
        end
        if UI and type(UI.ShowCopyDialog) == "function" then
            pcall(UI.ShowCopyDialog, UI, payload)
        elseif WarbandMateAPI and type(WarbandMateAPI.CopyText) == "function" then
            pcall(WarbandMateAPI.CopyText, WarbandMateAPI, payload)
        end
        ctx:Print(L.WM_WP_CMD_EXPORT_COPIED)
        return true
    end
    local importPrefix = lower:match("^import%s+(.*)$")
    if importPrefix then
        local payload = Trim(text:sub(7))
        if payload == "" then
            ctx:Print(L.WM_WP_CMD_IMPORT_EMPTY)
            return false
        end
        local imported, _, lastAdded = ImportWaypoints(ctx, payload)
        if imported <= 0 then
            ctx:Print(L.WM_WP_CMD_IMPORT_NONE)
            return false
        end
        ctx:Print(string.format(L.WM_WP_CMD_IMPORTED, imported))
        if lastAdded then
            TrackWaypoint(ctx, lastAdded, true)
        end
        RequestRefresh()
        return true
    end
    if lower == "import" then
        ctx:Print(L.WM_WP_CMD_IMPORT_EMPTY)
        return false
    end
    local parsed, err = ParseWayArgs(text, GetCurrentMapID())
    if not parsed then
        ctx:Print(err or L.WM_WP_CMD_USAGE)
        return false
    end
    local waypoint = AddWaypointRecord(ctx, parsed.title, parsed.mapID,
        parsed.x, parsed.y, "", nil, true)
    if not waypoint then
        ctx:Print(L.WM_WP_CMD_NO_MAP)
        return false
    end
    ctx:Print(string.format(L.WM_WP_ADDED, waypoint.title))
    TrackWaypoint(ctx, waypoint, true)
    RequestRefresh()
    return true
end

local function HandleWorldMapClick(mapCanvas, button, cursorX, cursorY)
    local ctx = worldMarker.ctx
    if not ctx or not worldMarker.active or button ~= "LeftButton"
        or not IsControlKeyDown() then
        return false
    end
    local mapID
    if mapCanvas and type(mapCanvas.GetMapID) == "function" then
        local ok, value = pcall(mapCanvas.GetMapID, mapCanvas)
        mapID = ok and SafeNumber(value) or nil
    end
    local x, y
    if mapCanvas and type(mapCanvas.GetNormalizedCursorPosition) == "function" then
        local ok, valueX, valueY = pcall(mapCanvas.GetNormalizedCursorPosition, mapCanvas)
        if ok then
            x, y = SafeNumber(valueX), SafeNumber(valueY)
        end
    end
    if not mapID or mapID <= 0 or not x or not y then
        return false
    end
    if PlaceWaypointAt(ctx, mapID, Clamp01(x), Clamp01(y)) then
        return true
    end
    return false
end

local function GetMinimapCursorCoordinates()
    local minimap = rawget(_G, "Minimap")
    if not minimap then
        return nil
    end
    local mapID, px, py = GetPlayerPosition()
    if not mapID or mapID <= 0 or not px or not py then
        return nil
    end
    local centerX, centerY
    if type(minimap.GetCenter) == "function" then
        local ok, valueX, valueY = pcall(minimap.GetCenter, minimap)
        if ok then
            centerX, centerY = SafeNumber(valueX), SafeNumber(valueY)
        end
    end
    if not centerX or not centerY then
        return nil
    end
    local scale = 1
    if type(minimap.GetEffectiveScale) == "function" then
        local ok, value = pcall(minimap.GetEffectiveScale, minimap)
        value = ok and SafeNumber(value) or nil
        if value and value > 0 then
            scale = value
        end
    end
    local mouseX, mouseY = GetCursorPosition()
    mouseX, mouseY = SafeNumber(mouseX), SafeNumber(mouseY)
    if not mouseX or not mouseY then
        return nil
    end
    local width = SafeNumber(minimap.GetWidth and minimap:GetWidth()) or 0
    local height = SafeNumber(minimap.GetHeight and minimap:GetHeight()) or width
    if width <= 0 or height <= 0 then
        return nil
    end
    local dx = (mouseX - centerX * scale) / scale
    local dy = (mouseY - centerY * scale) / scale
    local nx = dx / (width * 0.5)
    local ny = dy / (height * 0.5)
    if nx * nx + ny * ny > 1 then
        return nil
    end
    local radius = 100
    if C_Minimap and type(C_Minimap.GetViewRadius) == "function" then
        local ok, value = pcall(C_Minimap.GetViewRadius)
        value = ok and SafeNumber(value) or nil
        if value and value > 0 then
            radius = value
        end
    end
    local offsetX, offsetY = nx * radius, ny * radius
    if type(GetCVar) == "function" then
        local okRot, rotate = pcall(GetCVar, "rotateMinimap")
        if okRot and rotate == "1" and type(GetPlayerFacing) == "function" then
            local okFacing, facing = pcall(GetPlayerFacing)
            facing = okFacing and SafeNumber(facing) or nil
            if facing then
                local c, s = math.cos(facing), math.sin(facing)
                offsetX, offsetY = offsetX * c + offsetY * s, offsetY * c - offsetX * s
            end
        end
    end
    if not (C_Map and type(C_Map.GetWorldPosFromMapPos) == "function"
        and type(C_Map.GetMapPosFromWorldPos) == "function"
        and type(CreateVector2D) == "function") then
        return nil
    end
    local okVec, playerPos = pcall(CreateVector2D, px, py)
    if not okVec or not playerPos then
        return nil
    end
    local okWorld, continentID, worldPos = pcall(C_Map.GetWorldPosFromMapPos, mapID, playerPos)
    if not okWorld or not continentID or not worldPos then
        return nil
    end
    local wx, wy = ReadPosition(worldPos)
    if not wx or not wy then
        return nil
    end
    local okOffset, cursorWorld = pcall(CreateVector2D, wx - offsetX, wy - offsetY)
    if not okOffset or not cursorWorld then
        return nil
    end
    local okMap, _, mapPos = pcall(C_Map.GetMapPosFromWorldPos, continentID, cursorWorld, mapID)
    if not okMap or not mapPos then
        return nil
    end
    local x, y = ReadPosition(mapPos)
    if not x or not y then
        return nil
    end
    return mapID, Clamp01(x), Clamp01(y)
end

local function HandleMinimapClick(minimap, button)
    local ctx = worldMarker.ctx
    if not ctx or not worldMarker.active or button ~= "LeftButton"
        or not IsControlKeyDown() then
        return false
    end
    local mapID, x, y = GetMinimapCursorCoordinates()
    if not mapID then
        return false
    end
    return PlaceWaypointAt(ctx, mapID, x, y)
end

local worldMapHooksInstalled = false
local minimapHooksInstalled = false
InstallMapHooks = function()
    if not worldMapHooksInstalled then
        local worldMap = rawget(_G, "WorldMapFrame")
        if worldMap and type(worldMap.AddCanvasClickHandler) == "function" then
            local ok = pcall(worldMap.AddCanvasClickHandler, worldMap,
                function(mapCanvas, button, cursorX, cursorY)
                    return HandleWorldMapClick(mapCanvas, button, cursorX, cursorY)
                end, 100)
            if ok then
                worldMapHooksInstalled = true
            end
        end
    end
    if not minimapHooksInstalled then
        local minimap = rawget(_G, "Minimap")
        if minimap and type(minimap.SetScript) == "function" then
            local previous
            if type(minimap.GetScript) == "function" then
                local ok, script = pcall(minimap.GetScript, minimap, "OnMouseUp")
                if ok then
                    previous = script
                end
            end
            local ok = pcall(minimap.SetScript, minimap, "OnMouseUp",
                function(self, button, ...)
                    if HandleMinimapClick(self, button) then
                        return
                    end
                    if type(previous) == "function" then
                        pcall(previous, self, button, ...)
                    end
                end)
            if ok then
                minimapHooksInstalled = true
            end
        end
    end
end

if type(_G.SlashCmdList) == "table" then
    _G.SLASH_WARBANDMATEWAY1 = "/way"
    _G.SLASH_WARBANDMATEWAY2 = "/wmway"
    _G.SlashCmdList["WARBANDMATEWAY"] = function(message)
        Views.HandleWayCommand(message)
    end
end

Views.Waypoint.ImportWaypoints = ImportWaypoints
Views.Waypoint.HandleWayCommand = Views.HandleWayCommand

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
