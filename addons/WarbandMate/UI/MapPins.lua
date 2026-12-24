local addonName, ns = ...
local UI = ns.UI

-- Shared native world-map pin provider and small map utilities.
-- The provider is a single MapCanvasDataProvider for WorldMapFrame; feature
-- modules register sources returning pin descriptors for a map ID.
local MapPins = {
    version = 1,
    sources = {},
    sourceByID = {},
    provider = nil,
    attached = false,
    activeDescriptors = {},
    fogRemoved = false,
    fogPins = setmetatable({}, { __mode = "k" }),
    fogOverlays = setmetatable({}, { __mode = "k" }),
    fogFramesHooked = setmetatable({}, { __mode = "k" }),
    fogTicker = nil,
    fogScanTimer = nil,
    pendingRefresh = false,
}
ns.MapPins = MapPins

local PIN_TEMPLATE = "WarbandMateWorldMapPinTemplate"
local DEFAULT_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

local function ReadNumber(value)
    if type(value) == "number" and value == value then
        return value
    end
    return nil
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

local function IsInCombat()
    local lockdown = rawget(_G, "InCombatLockdown")
    if type(lockdown) ~= "function" then
        return false
    end
    local ok, value = pcall(lockdown)
    return ok and value == true
end

local function HookedCall(fn, ...)
    if type(fn) ~= "function" then
        return false
    end
    local ok, err = pcall(fn, ...)
    if not ok and ns.LogError then
        pcall(ns.LogError, "mapPins", tostring(err))
    end
    return ok, err
end

-- Pin mixin and provider ------------------------------------------------------

local pinDescriptors = setmetatable({}, { __mode = "k" })
local pinConfigured = setmetatable({}, { __mode = "k" })
local pinLabels = setmetatable({}, { __mode = "k" })
local pinBadges = setmetatable({}, { __mode = "k" })

local function CreatePinBadge(pin)
    local badge = pinBadges[pin]
    if badge then
        return badge
    end
    if not UI or type(UI.CreateCircleBadge) ~= "function" then
        return nil
    end
    local frame = UI:CreateCircleBadge(pin, {
        size = 18,
        point = "TOPLEFT",
        relativeTo = pin,
        relativePoint = "TOPLEFT",
        x = -2,
        y = 2,
        borderWidth = 2,
        borderColor = "borderFocus",
        bgColor = "surfacePanel",
    })
    if not frame then
        return nil
    end
    if type(frame.SetFrameLevel) == "function" and type(pin.GetFrameLevel) == "function" then
        local level = tonumber((pin:GetFrameLevel())) or 1
        pcall(frame.SetFrameLevel, frame, level + 5)
    end
    badge = {
        frame = frame,
        label = frame.label,
        ring = frame.ring,
        fill = frame.fill,
    }
    pinBadges[pin] = badge
    return badge
end

local function ConfigurePin(pin)
    if pinConfigured[pin] then
        return
    end
    pinConfigured[pin] = true
    if type(pin.UseFrameLevelType) == "function" then
        pcall(pin.UseFrameLevelType, pin, "PIN_FRAME_LEVEL_AREA_POI")
    end
    if type(pin.SetMovable) == "function" then
        pcall(pin.SetMovable, pin, true)
    end
    if type(pin.SetScalingLimits) == "function" then
        pcall(pin.SetScalingLimits, pin, 1, 1.0, 1.2)
    end
end

local function ApplyPinDescriptor(pin, descriptor, animate)
    if not pin or type(descriptor) ~= "table" then
        return
    end
    local size = math.max(8, ReadNumber(descriptor.size) or 20)
    if type(pin.SetSize) == "function" then
        pcall(pin.SetSize, pin, size, size)
    end
    local alpha = ReadNumber(descriptor.alpha)
    if alpha == nil then
        alpha = 1
    end
    alpha = math.max(0, math.min(1, alpha))
    if type(pin.SetAlpha) == "function" then
        pcall(pin.SetAlpha, pin, alpha)
    end
    if type(pin.SetPosition) == "function" then
        pcall(pin.SetPosition, pin, Clamp01(descriptor.x), Clamp01(descriptor.y))
    end
    local texture = rawget(pin, "texture")
    if not texture and type(pin.CreateTexture) == "function" then
        texture = pin:CreateTexture(nil, "OVERLAY")
        if texture then
            if type(texture.SetAllPoints) == "function" then
                pcall(texture.SetAllPoints, texture)
            end
            pcall(rawset, pin, "texture", texture)
        end
    end
    local hideIcon = descriptor.hideIcon == true or descriptor.icon == false
    if texture then
        if hideIcon then
            if type(texture.Hide) == "function" then
                pcall(texture.Hide, texture)
            end
        else
            local icon = descriptor.icon or DEFAULT_ICON
            local applied = false
            if UI and type(UI.SetIconTexture) == "function" then
                local ok, result = pcall(UI.SetIconTexture, UI, texture, icon, { crop = true })
                applied = ok and result == true
            end
            if not applied and type(texture.SetTexture) == "function" then
                pcall(texture.SetTexture, texture, icon)
            end
            if type(texture.SetTexCoord) == "function" then
                pcall(texture.SetTexCoord, texture, 0.08, 0.92, 0.08, 0.92)
            end
            local color = type(descriptor.color) == "table" and descriptor.color or nil
            if color and type(texture.SetVertexColor) == "function" then
                pcall(texture.SetVertexColor, texture,
                    ReadNumber(color[1]) or 1, ReadNumber(color[2]) or 1,
                    ReadNumber(color[3]) or 1, ReadNumber(color[4]) or 1)
            elseif type(texture.SetVertexColor) == "function" then
                pcall(texture.SetVertexColor, texture, 1, 1, 1, 1)
            end
            if type(texture.Show) == "function" then
                pcall(texture.Show, texture)
            end
        end
    end
    local labelText = descriptor.label
    local label = pinLabels[pin]
    local badgeStyle = descriptor.labelStyle == "badge" or descriptor.badge == true
    local badge = pinBadges[pin]
    if labelText ~= nil and labelText ~= "" then
        if badgeStyle then
            badge = CreatePinBadge(pin)
            if label and type(label.Hide) == "function" then
                pcall(label.Hide, label)
            end
            if badge then
                if type(badge.label.SetText) == "function" then
                    pcall(badge.label.SetText, badge.label, tostring(labelText))
                end
                if badge.frame and type(badge.frame.Show) == "function" then
                    pcall(badge.frame.Show, badge.frame)
                end
                if type(badge.label.Show) == "function" then
                    pcall(badge.label.Show, badge.label)
                end
            end
        else
            if badge and badge.frame and type(badge.frame.Hide) == "function" then
                pcall(badge.frame.Hide, badge.frame)
            end
            if badge and type(badge.label.Hide) == "function" then
                pcall(badge.label.Hide, badge.label)
            end
            if not label and type(pin.CreateFontString) == "function" then
                label = pin:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                if label then
                    if type(label.SetPoint) == "function" then
                        pcall(label.SetPoint, label, "TOPRIGHT", pin, "TOPRIGHT", 2, 0)
                    end
                    if type(label.SetJustifyH) == "function" then
                        pcall(label.SetJustifyH, label, "RIGHT")
                    end
                    if type(label.SetTextColor) == "function" then
                        pcall(label.SetTextColor, label, 1, 0.9, 0.6, 1)
                    end
                    if type(label.SetShadowColor) == "function" then
                        pcall(label.SetShadowColor, label, 0, 0, 0, 0.9)
                    end
                    if type(label.SetShadowOffset) == "function" then
                        pcall(label.SetShadowOffset, label, 1, -1)
                    end
                    pinLabels[pin] = label
                end
            end
            if label then
                if type(label.SetText) == "function" then
                    pcall(label.SetText, label, tostring(labelText))
                end
                if type(label.Show) == "function" then
                    pcall(label.Show, label)
                end
            end
        end
    else
        if label and type(label.Hide) == "function" then
            pcall(label.Hide, label)
        end
        if badge and badge.frame and type(badge.frame.Hide) == "function" then
            pcall(badge.frame.Hide, badge.frame)
        end
        if badge and type(badge.label.Hide) == "function" then
            pcall(badge.label.Hide, badge.label)
        end
    end
    if animate and type(pin.Pulse) == "function" then
        local ok, err = pcall(pin.Pulse, pin)
        if not ok then
            ns.LogError("mapPins", tostring(err))
        end
    end
end

local function EnsurePinMixin()
    if _G.WarbandMateWorldMapPinMixin then
        return _G.WarbandMateWorldMapPinMixin
    end
    local base = _G.MapCanvasPinMixin
    if type(base) ~= "table" or type(_G.CreateFromMixins) ~= "function" then
        return nil
    end
    local mixin = _G.CreateFromMixins(base)
    _G.WarbandMateWorldMapPinMixin = mixin
    function mixin:OnLoad()
        if type(self.UseFrameLevelType) == "function" then
            pcall(self.UseFrameLevelType, self, "PIN_FRAME_LEVEL_AREA_POI")
        end
        if type(self.SetMovable) == "function" then
            pcall(self.SetMovable, self, true)
        end
        if type(self.SetScalingLimits) == "function" then
            pcall(self.SetScalingLimits, self, 1, 1.0, 1.2)
        end
    end
    function mixin:OnAcquired(descriptor)
        pinDescriptors[self] = descriptor
        if type(descriptor) == "table" then
            descriptor.pin = self
        end
        ConfigurePin(self)
        ApplyPinDescriptor(self, descriptor, false)
    end
    function mixin:OnReleased()
        local descriptor = pinDescriptors[self]
        if type(descriptor) == "table" and descriptor.pin == self then
            descriptor.pin = nil
        end
        pinDescriptors[self] = nil
    end
    function mixin:OnMouseEnter()
        local descriptor = pinDescriptors[self]
        if not descriptor then
            return
        end
        local spec = descriptor.tooltip
        if type(spec) == "function" then
            local ok, value = pcall(spec, descriptor)
            spec = ok and value or nil
        end
        if type(spec) == "table" and UI and type(UI.ShowStructuredTooltip) == "function" then
            pcall(UI.ShowStructuredTooltip, UI, self, spec)
        end
    end
    function mixin:OnMouseLeave()
        if UI and type(UI.HideStructuredTooltip) == "function" then
            pcall(UI.HideStructuredTooltip, UI, self)
        end
    end
    function mixin:OnMouseDown(button)
        local descriptor = pinDescriptors[self]
        if not descriptor then
            return
        end
        local callback
        if button == "RightButton" then
            callback = descriptor.onRightClick
        else
            callback = descriptor.onClick
        end
        if type(callback) == "function" then
            local ok, err = pcall(callback, descriptor, self)
            if not ok and ns.LogError then
                pcall(ns.LogError, "mapPins", tostring(err))
            end
        end
    end
    function mixin:OnMouseUp()
        -- Actions run on mouse down; no double dispatch.
    end
    -- Avoid the 10.1.5+ combat error from the pass-through setter while
    -- keeping right-click handling on native canvas pins.
    if type(base.SetPassThroughButtons) == "function" then
        mixin.SetPassThroughButtons = function() end
    end
    return mixin
end

local function BuildProvider()
    if type(_G.MapCanvasDataProviderMixin) ~= "table"
        or type(_G.CreateFromMixins) ~= "function" then
        return nil
    end
    local provider = _G.CreateFromMixins(_G.MapCanvasDataProviderMixin)
    function provider:RemoveAllData()
        local map = type(self.GetMap) == "function" and self:GetMap() or nil
        if not map or IsInCombat() then
            if IsInCombat() then
                MapPins.pendingRefresh = true
            end
            return
        end
        if type(map.RemoveAllPinsByTemplate) == "function" then
            pcall(map.RemoveAllPinsByTemplate, map, PIN_TEMPLATE)
        end
    end
    function provider:RefreshAllData(fromOnShow)
        local map = type(self.GetMap) == "function" and self:GetMap() or nil
        if not map then
            return
        end
        if IsInCombat() then
            -- Acquiring pins mutates protected map frames and Blizzard's
            -- passthrough check calls SetPassThroughButtons, which is blocked
            -- during combat lockdown. Defer until PLAYER_REGEN_ENABLED.
            MapPins.pendingRefresh = true
            return
        end
        self:RemoveAllData()
        MapPins.activeDescriptors = {}
        if type(map.GetMapID) ~= "function" or type(map.AcquirePin) ~= "function" then
            return
        end
        local okMap, mapID = pcall(map.GetMapID, map)
        mapID = okMap and ReadNumber(mapID) or nil
        if not mapID or mapID <= 0 then
            return
        end
        local descriptors = MapPins:GetPins(mapID)
        MapPins.activeDescriptors = descriptors
        for _, descriptor in ipairs(descriptors) do
            local ok, err = pcall(map.AcquirePin, map, PIN_TEMPLATE, descriptor)
            if not ok and ns.LogError then
                pcall(ns.LogError, "mapPins:acquire", tostring(err))
            end
        end
    end
    return provider
end

-- Public service API ----------------------------------------------------------

function MapPins:IsAvailable()
    return self.attached == true
end

function MapPins:EnsureAttached()
    if self.attached then
        return true
    end
    local worldMap = rawget(_G, "WorldMapFrame")
    if not worldMap or type(worldMap.AddDataProvider) ~= "function" then
        return false
    end
    local mixin = EnsurePinMixin()
    if not mixin then
        return false
    end
    if not self.provider then
        self.provider = BuildProvider()
        if not self.provider then
            return false
        end
    end
    local ok = pcall(worldMap.AddDataProvider, worldMap, self.provider)
    if not ok then
        return false
    end
    self.attached = true
    return true
end

local function SortSources()
    table.sort(MapPins.sources, function(a, b)
        if a.order ~= b.order then
            return a.order < b.order
        end
        return tostring(a.id) < tostring(b.id)
    end)
end

function MapPins:RegisterSource(id, source)
    if type(id) ~= "string" or id == "" or type(source) ~= "table" then
        return false
    end
    local entry = self.sourceByID[id]
    if not entry then
        entry = { id = id }
        self.sourceByID[id] = entry
        self.sources[#self.sources + 1] = entry
    end
    entry.source = source
    entry.order = ReadNumber(source.order) or 100
    entry.id = id
    SortSources()
    self:EnsureAttached()
    if self.attached then
        self:Refresh()
    end
    return true
end

function MapPins:UnregisterSource(id)
    local entry = self.sourceByID[id]
    if not entry then
        return false
    end
    self.sourceByID[id] = nil
    for index = #self.sources, 1, -1 do
        if self.sources[index] == entry or self.sources[index].id == id then
            table.remove(self.sources, index)
        end
    end
    if self.attached then
        self:Refresh()
    end
    return true
end

function MapPins:HasSource(id)
    return self.sourceByID[id] ~= nil
end

function MapPins:GetSourceIDs()
    local ids = {}
    for _, entry in ipairs(self.sources) do
        ids[#ids + 1] = entry.id
    end
    return ids
end

function MapPins:GetPins(mapID)
    mapID = ReadNumber(mapID)
    local result = {}
    if not mapID or mapID <= 0 then
        return result
    end
    for _, entry in ipairs(self.sources) do
        local source = entry.source
        if type(source) == "table" and type(source.GetPins) == "function" then
            local ok, pins = pcall(source.GetPins, source, mapID, self)
            if ok and type(pins) == "table" then
                for _, descriptor in ipairs(pins) do
                    if type(descriptor) == "table"
                        and ReadNumber(descriptor.x) ~= nil
                        and ReadNumber(descriptor.y) ~= nil then
                        descriptor.sourceID = entry.id
                        descriptor.order = descriptor.order or entry.order
                        descriptor.x = Clamp01(descriptor.x)
                        descriptor.y = Clamp01(descriptor.y)
                        result[#result + 1] = descriptor
                    end
                end
            end
        end
    end
    table.sort(result, function(a, b)
        local ao = ReadNumber(a.order) or 100
        local bo = ReadNumber(b.order) or 100
        if ao ~= bo then
            return ao < bo
        end
        if a.y ~= b.y then
            return a.y < b.y
        end
        if a.x ~= b.x then
            return a.x < b.x
        end
        return tostring(a.key or "") < tostring(b.key or "")
    end)
    return result
end

function MapPins:Refresh()
    if IsInCombat() then
        self.pendingRefresh = true
        return false
    end
    if not self:EnsureAttached() then
        return false
    end
    if self.provider and type(self.provider.RefreshAllData) == "function" then
        local ok, err = pcall(self.provider.RefreshAllData, self.provider, false)
        if not ok then
            if ns.LogError then
                pcall(ns.LogError, "mapPins:refresh", tostring(err))
            end
            -- Retry after a tiny delay; the world map canvas may be in transition.
            if C_Timer and type(C_Timer.After) == "function" then
                C_Timer.After(0.05, function()
                    if IsInCombat() then
                        MapPins.pendingRefresh = true
                        return
                    end
                    if MapPins.provider and type(MapPins.provider.RefreshAllData) == "function" then
                        local retryOk, retryErr = pcall(MapPins.provider.RefreshAllData, MapPins.provider, false)
                        if not retryOk and ns.LogError then
                            pcall(ns.LogError, "mapPins:refresh", tostring(retryErr))
                        end
                    end
                end)
            end
        end
        return ok
    end
    return false
end

function MapPins:RefreshSource(id)
    if not self.sourceByID[id] then
        return false
    end
    return self:Refresh()
end

function MapPins:GetActiveDescriptors()
    return self.activeDescriptors or {}
end

function MapPins:OpenMap(mapID)
    mapID = ReadNumber(mapID)
    if not mapID or mapID <= 0 then
        return false
    end
    local opened = false
    if C_Map and type(C_Map.OpenWorldMap) == "function" then
        local ok, result = pcall(C_Map.OpenWorldMap, mapID)
        opened = ok and result ~= false
    end
    if not opened then
        local worldMap = rawget(_G, "WorldMapFrame")
        if worldMap then
            if type(worldMap.SetMapID) == "function" then
                pcall(worldMap.SetMapID, worldMap, mapID)
            end
            if type(worldMap.Show) == "function" then
                pcall(worldMap.Show, worldMap)
                opened = true
            end
        end
    end
    return opened
end

-- Native user waypoint fallback (used when the Waypoint service is absent) ---

local function CreateMapPoint(mapID, x, y)
    if type(_G.UiMapPoint) ~= "table" then
        return nil
    end
    if type(_G.UiMapPoint.CreateFromVector2D) == "function"
        and type(_G.CreateVector2D) == "function" then
        local okVector, position = pcall(_G.CreateVector2D, x, y)
        if okVector and position then
            local okPoint, created = pcall(_G.UiMapPoint.CreateFromVector2D, mapID, position)
            if okPoint and created then
                return created
            end
        end
    end
    if type(_G.UiMapPoint.CreateFromCoordinates) == "function" then
        local okPoint, created = pcall(_G.UiMapPoint.CreateFromCoordinates, mapID, x, y)
        if okPoint and created then
            return created
        end
    end
    return nil
end

local function MapWaypointable(mapID)
    if C_Map and type(C_Map.CanSetUserWaypointOnMap) == "function" then
        local ok, canSet = pcall(C_Map.CanSetUserWaypointOnMap, mapID)
        if ok then
            return canSet ~= false
        end
    end
    return true
end

local function ResolveWaypointable(mapID, x, y)
    mapID = math.floor(ReadNumber(mapID) or 0)
    x, y = Clamp01(x), Clamp01(y)
    if mapID <= 0 then
        return nil
    end
    if MapWaypointable(mapID) then
        return mapID, x, y
    end
    if not (C_Map and type(C_Map.GetMapInfo) == "function"
        and type(C_Map.GetWorldPosFromMapPos) == "function"
        and type(C_Map.GetMapPosFromWorldPos) == "function"
        and type(_G.CreateVector2D) == "function") then
        return nil
    end
    local current = mapID
    for _ = 1, 6 do
        local okInfo, info = pcall(C_Map.GetMapInfo, current)
        local parent = okInfo and type(info) == "table" and ReadNumber(info.parentMapID) or nil
        if not parent or parent <= 0 then
            break
        end
        parent = math.floor(parent)
        local okVec, vec = pcall(_G.CreateVector2D, x, y)
        if not okVec or not vec then
            break
        end
        local okWorld, continentID, worldPos = pcall(C_Map.GetWorldPosFromMapPos, current, vec)
        if not okWorld or not continentID or not worldPos then
            break
        end
        local okPos, returnedMap, mapPos = pcall(C_Map.GetMapPosFromWorldPos, continentID, worldPos, parent)
        if not okPos or not mapPos then
            break
        end
        local px, py
        if type(mapPos.GetXY) == "function" then
            local okXY, vx, vy = pcall(mapPos.GetXY, mapPos)
            if okXY then
                px, py = ReadNumber(vx), ReadNumber(vy)
            end
        end
        if not px or not py then
            px = ReadNumber(mapPos.x)
            py = ReadNumber(mapPos.y)
        end
        if not px or not py then
            break
        end
        current, x, y = parent, Clamp01(px), Clamp01(py)
        if ReadNumber(returnedMap) and returnedMap ~= parent then
            break
        end
        if MapWaypointable(current) then
            return current, x, y
        end
    end
    return nil
end

function MapPins:SetUserWaypoint(mapID, x, y)
    if type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown() then
        return false, "combat"
    end
    if not (C_Map and type(C_Map.SetUserWaypoint) == "function") then
        return false, "unsupported"
    end
    local resolvedMap, nx, ny = ResolveWaypointable(mapID, x, y)
    if not resolvedMap then
        return false, "map"
    end
    local point = CreateMapPoint(resolvedMap, nx, ny)
    if not point then
        return false, "unsupported"
    end
    local ok, wasSet = pcall(C_Map.SetUserWaypoint, point)
    if not ok or wasSet == false then
        return false, "failed"
    end
    if C_SuperTrack and type(C_SuperTrack.SetSuperTrackedUserWaypoint) == "function" then
        pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    end
    return true
end

-- One-click fog removal (visual only) ----------------------------------------

local EXPLORATION_FRAME_NAMES = { "WorldMapFrame", "BattlefieldMapFrame", "AreaMapFrame" }

local function EnumerateFrameExplorationPins(frame, result, seen)
    if not frame or type(frame.EnumeratePinsByTemplate) ~= "function" then
        return
    end
    local ok, iter = pcall(frame.EnumeratePinsByTemplate, frame, "MapExplorationPinTemplate")
    if not ok or type(iter) ~= "function" then
        return
    end
    for pin in iter do
        if pin and not seen[pin] then
            seen[pin] = true
            result[#result + 1] = pin
        end
    end
end

local function EnumerateExplorationPins()
    local result = {}
    local seen = {}
    for _, name in ipairs(EXPLORATION_FRAME_NAMES) do
        local frame = rawget(_G, name)
        if frame then
            EnumerateFrameExplorationPins(frame, result, seen)
        end
    end
    return result
end

local function HookFogFrame(frame)
    if not frame or MapPins.fogFramesHooked[frame] then
        return
    end
    MapPins.fogFramesHooked[frame] = true
    if type(frame.HookScript) == "function" then
        frame:HookScript("OnShow", function()
            if MapPins.fogRemoved then
                MapPins:ProcessFogPins()
            end
        end)
        frame:HookScript("OnUpdate", function(_, elapsed)
            if not MapPins.fogRemoved then
                return
            end
            MapPins.fogScanTimer = (MapPins.fogScanTimer or 0) - (tonumber(elapsed) or 0)
            if MapPins.fogScanTimer <= 0 then
                MapPins.fogScanTimer = 0.1
                MapPins:ProcessFogPins()
            end
        end)
    end
    if type(_G.hooksecurefunc) == "function" then
        for _, method in ipairs({ "OnMapChanged", "SetMapID" }) do
            if type(frame[method]) == "function" then
                pcall(_G.hooksecurefunc, frame, method, function()
                    if MapPins.fogRemoved then
                        MapPins:ProcessFogPins()
                    end
                end)
            end
        end
    end
end

local function ApplyFogToPin(pin)
    if not MapPins.fogRemoved or not pin then
        return
    end
    local pool = rawget(pin, "overlayTexturePool")
    if not pool or type(pool.EnumerateActive) ~= "function" then
        return
    end
    local ok, iter = pcall(pool.EnumerateActive, pool)
    if not ok then
        return
    end
    -- EnumerateActive may return an iterator or the pool itself can be looped.
    local function HideOverlay(overlay)
        if not overlay or not overlay.SetAlpha then
            return
        end
        if MapPins.fogOverlays[overlay] == nil then
            local original = 1
            if type(overlay.GetAlpha) == "function" then
                local okAlpha, value = pcall(overlay.GetAlpha, overlay)
                value = okAlpha and ReadNumber(value) or nil
                if value then
                    original = value
                end
            end
            MapPins.fogOverlays[overlay] = original
        end
        pcall(overlay.SetAlpha, overlay, 0)
    end
    if type(iter) == "function" then
        for overlay in iter do
            HideOverlay(overlay)
        end
    else
        for overlay in pool:EnumerateActive() do
            HideOverlay(overlay)
        end
    end
end

function MapPins:ProcessFogPins()
    if not self.fogRemoved then
        return
    end
    for _, name in ipairs(EXPLORATION_FRAME_NAMES) do
        local frame = rawget(_G, name)
        if frame then
            HookFogFrame(frame)
        end
    end
    local pins = EnumerateExplorationPins()
    for _, pin in ipairs(pins) do
        if not self.fogPins[pin] then
            self.fogPins[pin] = true
            if type(pin.RefreshOverlays) == "function"
                and type(_G.hooksecurefunc) == "function" then
                pcall(_G.hooksecurefunc, pin, "RefreshOverlays", function(refreshed)
                    if MapPins.fogRemoved then
                        ApplyFogToPin(refreshed)
                    end
                end)
            end
        end
        ApplyFogToPin(pin)
    end
end

local function StopFogTicker()
    local ticker = MapPins.fogTicker
    MapPins.fogTicker = nil
    if ticker then
        if type(ticker.Cancel) == "function" then
            pcall(ticker.Cancel, ticker)
        end
    end
end

local function RestoreFogOverlays()
    for overlay, original in pairs(MapPins.fogOverlays) do
        if overlay and overlay.SetAlpha then
            pcall(overlay.SetAlpha, overlay, original or 1)
        end
    end
    for pin in pairs(MapPins.fogPins) do
        if pin and type(pin.RefreshOverlays) == "function" then
            pcall(pin.RefreshOverlays, pin, true)
        end
    end
    -- Restore again after RefreshOverlays recreates/mutates pooled textures.
    for overlay, original in pairs(MapPins.fogOverlays) do
        if overlay and overlay.SetAlpha then
            pcall(overlay.SetAlpha, overlay, original or 1)
        end
    end
    -- Clear keys (weak table; create a fresh one so stale entries do not leak).
    MapPins.fogOverlays = setmetatable({}, { __mode = "k" })
end

function MapPins:SetFogRemoval(enabled)
    enabled = enabled == true
    if enabled == self.fogRemoved then
        return self.fogRemoved
    end
    self.fogRemoved = enabled
    if enabled then
        self.fogScanTimer = 0
        self:ProcessFogPins()
        if not self.fogTicker and C_Timer and type(C_Timer.NewTicker) == "function" then
            self.fogTicker = C_Timer.NewTicker(0.25, function()
                if MapPins.fogRemoved then
                    MapPins:ProcessFogPins()
                end
            end)
        end
    else
        StopFogTicker()
        self.fogScanTimer = nil
        RestoreFogOverlays()
    end
    return self.fogRemoved
end

function MapPins:IsFogRemovalEnabled()
    return self.fogRemoved == true
end

function MapPins:ToggleFogRemoval()
    local desired = not self.fogRemoved
    if ns.Lifecycle and type(ns.Lifecycle.SetFeatureEnabled) == "function" then
        local ok = pcall(ns.Lifecycle.SetFeatureEnabled, ns.Lifecycle, "worldmap", "worldmap.clearFog", desired)
        if ok then
            return self.fogRemoved
        end
    end
    return self:SetFogRemoval(desired)
end

-- Ensure the pin mixin exists before the XML virtual template is parsed.
-- MapCanvasPinMixin is provided by Blizzard's map canvas code (HandyNotes
-- creates its pin mixin at file load the same way).
if _G.MapCanvasPinMixin and _G.CreateFromMixins then
    EnsurePinMixin()
end

-- Ensure the provider attaches once Blizzard's world map is available.
do
    local frame = ns.frame
    if frame and type(frame.HookScript) == "function" then
        frame:HookScript("OnEvent", function(_, event)
            if event == "ADDON_LOADED" or event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
                MapPins:EnsureAttached()
            elseif event == "PLAYER_REGEN_ENABLED" and MapPins.pendingRefresh then
                MapPins.pendingRefresh = false
                MapPins:Refresh()
            end
        end)
    end
end

if _G.WarbandMateAPI and type(_G.WarbandMateAPI.RegisterService) == "function" then
    pcall(_G.WarbandMateAPI.RegisterService, _G.WarbandMateAPI, "mapPins", 1, MapPins)
end

return MapPins
