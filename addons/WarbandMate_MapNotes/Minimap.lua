local addonName, ns = ...

local L = ns.L
local Catalog = ns.Catalog
local Pins = ns.Pins
local Actions = ns.Actions
local Module = ns.MapNotes

local Minimap = {
    active = false,
    ctx = nil,
    layer = nil,
    pins = {},
    options = { scale = 1, alpha = 0.9, maxPins = 24 },
    signature = nil,
    lastCount = 0,
    lastPositions = {},
}
ns.Minimap = Minimap

local DEFAULT_WIDTH = 140
local PIN_SIZE = 16
local TICKER_INTERVAL = 0.25

local function GetUI()
    if WarbandMateAPI and type(WarbandMateAPI.GetUI) == "function" then
        local ok, ui = pcall(WarbandMateAPI.GetUI, WarbandMateAPI)
        if ok and ui then
            return ui
        end
    end
    return nil
end

local function ReadNumber(value)
    if type(value) == "number" and value == value then
        return value
    end
    return nil
end

local function ReadPosition(position)
    if type(position) ~= "table" then
        return nil, nil
    end
    local x, y
    if type(position.GetXY) == "function" then
        local ok, px, py = pcall(position.GetXY, position)
        if ok then
            x, y = ReadNumber(px), ReadNumber(py)
        end
    end
    if not x or not y then
        x = x or ReadNumber(position.x)
        y = y or ReadNumber(position.y)
    end
    if not x or not y then
        x = x or ReadNumber(position[1])
        y = y or ReadNumber(position[2])
    end
    return x, y
end

local function GetPlayerMapAndPosition()
    if not (C_Map and type(C_Map.GetBestMapForUnit) == "function"
        and type(C_Map.GetPlayerMapPosition) == "function") then
        return nil
    end
    local okMap, mapID = pcall(C_Map.GetBestMapForUnit, "player")
    mapID = okMap and ReadNumber(mapID) or nil
    if not mapID or mapID <= 0 then
        return nil
    end
    mapID = math.floor(mapID)
    local okPos, position = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
    if not okPos then
        return nil
    end
    local x, y = ReadPosition(position)
    if not x or not y then
        return nil
    end
    return mapID, x, y
end

local function ToWorldPosition(mapID, x, y)
    if not (C_Map and type(C_Map.GetWorldPosFromMapPos) == "function"
        and type(CreateVector2D) == "function") then
        return nil
    end
    local okVec, vec = pcall(CreateVector2D, x, y)
    if not okVec or not vec then
        return nil
    end
    local okWorld, continentID, worldPos = pcall(C_Map.GetWorldPosFromMapPos, mapID, vec)
    if not okWorld or not continentID or not worldPos then
        return nil
    end
    local wx, wy = ReadPosition(worldPos)
    if not wx or not wy then
        return nil
    end
    return wx, wy, continentID
end

local function ReadOption(ctx, key, default)
    if ctx and type(ctx.GetOption) == "function" then
        local ok, value = pcall(ctx.GetOption, ctx, key)
        value = ok and ReadNumber(value) or nil
        if value ~= nil then
            return value
        end
    end
    return default
end

local function SyncOptions(ctx)
    Minimap.options.scale = math.max(0.5, math.min(1.6, ReadOption(ctx, "scale", 1)))
    Minimap.options.alpha = math.max(0.1, math.min(1, ReadOption(ctx, "alpha", 0.9)))
    Minimap.options.maxPins = math.max(1, math.min(80, math.floor(ReadOption(ctx, "maxPins", 24))))
end

local function GetMinimapFrame()
    return rawget(_G, "Minimap")
end

local function EnsureLayer()
    if Minimap.layer then
        if type(Minimap.layer.Show) == "function" then
            pcall(Minimap.layer.Show, Minimap.layer)
        end
        return Minimap.layer
    end
    local minimap = GetMinimapFrame()
    local ui = GetUI()
    if not minimap or not ui or type(ui.CreatePanel) ~= "function" then
        return nil
    end
    local width = (type(minimap.GetWidth) == "function" and ReadNumber(minimap:GetWidth())) or DEFAULT_WIDTH
    local height = (type(minimap.GetHeight) == "function" and ReadNumber(minimap:GetHeight())) or width
    local layer = ui:CreatePanel(minimap, {
        variant = "transparent",
        width = width,
        height = height,
        point = "CENTER",
        relativeTo = minimap,
        relativePoint = "CENTER",
    })
    if not layer then
        return nil
    end
    if type(layer.EnableMouse) == "function" then
        pcall(layer.EnableMouse, layer, false)
    end
    if type(layer.SetFrameLevel) == "function" and type(minimap.GetFrameLevel) == "function" then
        local level = ReadNumber(minimap:GetFrameLevel()) or 1
        pcall(layer.SetFrameLevel, layer, level + 5)
    end
    Minimap.layer = layer
    return layer
end

local function ReleasePins()
    for _, pin in ipairs(Minimap.pins) do
        if pin and type(pin.Hide) == "function" then
            pcall(pin.Hide, pin)
        end
    end
    Minimap.pins = {}
    Minimap.lastPositions = {}
    Minimap.lastCount = 0
end

local function EnsurePin(index)
    local pin = Minimap.pins[index]
    if pin then
        return pin
    end
    local layer = Minimap.layer
    local ui = GetUI()
    if not layer or not ui or type(ui.CreateButton) ~= "function" then
        return nil
    end
    pin = ui:CreateButton(layer, {
        width = PIN_SIZE,
        height = PIN_SIZE,
        variant = "link",
        icon = "Interface\\Icons\\INV_Misc_Note_01",
        iconSize = PIN_SIZE,
        point = "CENTER",
        relativeTo = layer,
        relativePoint = "CENTER",
        x = 0,
        y = 0,
        tooltip = function()
            return pin._wmMinimapTooltip
        end,
        onClick = function()
            local node = pin._wmMinimapNode
            if node then
                Actions.OpenNode(node)
            end
        end,
    })
    if not pin then
        return nil
    end
    if type(pin.HookScript) == "function" then
        pin:HookScript("OnMouseUp", function(clicked, button)
            if button == "RightButton" then
                local node = clicked._wmMinimapNode
                if node then
                    Actions.SetWaypoint(node)
                end
            end
        end)
    end
    if pin.icon and type(pin.icon.SetTexCoord) == "function" then
        pcall(pin.icon.SetTexCoord, pin.icon, 0.08, 0.92, 0.08, 0.92)
    end
    Minimap.pins[index] = pin
    return pin
end

function Minimap:Refresh(force)
    if not self.active then
        ReleasePins()
        return false
    end
    SyncOptions(self.ctx)
    local minimap = GetMinimapFrame()
    local layer = EnsureLayer()
    if not minimap or not layer then
        ReleasePins()
        return false
    end
    local mapID, px, py = GetPlayerMapAndPosition()
    if not mapID or not px or not py then
        ReleasePins()
        return false
    end
    local facing = 0
    local rotated = false
    if type(GetCVar) == "function" then
        local okRot, rotate = pcall(GetCVar, "rotateMinimap")
        if okRot and (rotate == "1" or rotate == 1 or rotate == true) then
            rotated = true
        end
    end
    if rotated and type(GetPlayerFacing) == "function" then
        local okFacing, value = pcall(GetPlayerFacing)
        facing = okFacing and ReadNumber(value) or 0
    end
    local width = (type(minimap.GetWidth) == "function" and ReadNumber(minimap:GetWidth())) or DEFAULT_WIDTH
    local height = (type(minimap.GetHeight) == "function" and ReadNumber(minimap:GetHeight())) or width
    if width <= 0 or height <= 0 then
        ReleasePins()
        return false
    end
    local radius = 100
    if C_Minimap and type(C_Minimap.GetViewRadius) == "function" then
        local okRadius, value = pcall(C_Minimap.GetViewRadius)
        value = okRadius and ReadNumber(value) or nil
        if value and value > 0 then
            radius = value
        end
    end
    local playerWorldX, playerWorldY = ToWorldPosition(mapID, px, py)
    local revision = Catalog:GetRevision()
    local signature = string.format("%d:%.4f:%.4f:%.3f:%s:%d:%d:%d:%d:%d:%d",
        mapID, px, py, facing, rotated and "1" or "0", revision,
        math.floor(self.options.scale * 1000 + 0.5), math.floor(self.options.alpha * 1000 + 0.5),
        self.options.maxPins, math.floor(width + 0.5), math.floor(height + 0.5))
    if not force and signature == self.signature then
        return true
    end
    self.signature = signature
    if not playerWorldX or not playerWorldY then
        ReleasePins()
        return false
    end
    local nodes = Catalog:GetVisibleNodes(mapID, "minimap")
    local visible = {}
    local radiusSq = radius * radius
    for _, node in ipairs(nodes) do
        local nodeWorldX, nodeWorldY = ToWorldPosition(mapID, node.x, node.y)
        if nodeWorldX and nodeWorldY then
            local dx = nodeWorldX - playerWorldX
            local dy = nodeWorldY - playerWorldY
            local distSq = dx * dx + dy * dy
            if distSq <= radiusSq then
                visible[#visible + 1] = { node = node, dx = dx, dy = dy, distSq = distSq }
            end
        end
    end
    table.sort(visible, function(a, b)
        if a.distSq ~= b.distSq then
            return a.distSq < b.distSq
        end
        return tostring(a.node.key) < tostring(b.node.key)
    end)
    local count = math.min(#visible, self.options.maxPins)
    self.lastPositions = {}
    for index = 1, count do
        local entry = visible[index]
        local node = entry.node
        local offsetX = entry.dx / radius
        local offsetY = entry.dy / radius
        if rotated then
            local c, s = math.cos(facing), math.sin(facing)
            offsetX, offsetY = offsetX * c + offsetY * s, offsetY * c - offsetX * s
        end
        local screenX = offsetX * width * 0.5
        local screenY = offsetY * height * 0.5
        local pin = EnsurePin(index)
        if pin then
            pin._wmMinimapNode = node
            pin._wmMinimapTooltip = Pins.GetNodeTooltip(node)
            local size = math.max(10, math.floor(PIN_SIZE * self.options.scale + 0.5))
            if type(pin.SetSize) == "function" then
                pcall(pin.SetSize, pin, size, size)
            end
            if pin.icon then
                local iconTexture = Catalog:GetNodeIcon(node)
                if type(pin.icon.SetTexture) == "function" then
                    pcall(pin.icon.SetTexture, pin.icon, iconTexture)
                end
                if type(pin.icon.SetSize) == "function" then
                    pcall(pin.icon.SetSize, pin.icon, size, size)
                end
                if type(pin.icon.SetTexCoord) == "function" then
                    pcall(pin.icon.SetTexCoord, pin.icon, 0.08, 0.92, 0.08, 0.92)
                end
            end
            if type(pin.SetAlpha) == "function" then
                pcall(pin.SetAlpha, pin, self.options.alpha)
            end
            if type(pin.ClearAllPoints) == "function" then
                pcall(pin.ClearAllPoints, pin)
            end
            if type(pin.SetPoint) == "function" then
                pcall(pin.SetPoint, pin, "CENTER", layer, "CENTER", screenX, screenY)
            end
            if type(pin.Show) == "function" then
                pcall(pin.Show, pin)
            end
            self.lastPositions[index] = {
                key = node.key,
                x = screenX,
                y = screenY,
                node = node,
            }
        end
    end
    for index = count + 1, #self.pins do
        local pin = self.pins[index]
        if pin then
            pin._wmMinimapNode = nil
            pin._wmMinimapTooltip = nil
            if type(pin.Hide) == "function" then
                pcall(pin.Hide, pin)
            end
        end
    end
    self.lastCount = count
    return true
end

function Minimap:Activate(ctx)
    self.ctx = ctx
    self.active = true
    self.signature = nil
    SyncOptions(ctx)
    if ctx and type(ctx.RegisterEvent) == "function" then
        local function RequestRefresh()
            if self.active then
                self:Refresh(true)
            end
        end
        ctx:RegisterEvent("ZONE_CHANGED_NEW_AREA", RequestRefresh)
        ctx:RegisterEvent("PLAYER_ENTERING_WORLD", RequestRefresh)
        ctx:RegisterEvent("CVAR_UPDATE", RequestRefresh)
    end
    if ctx and type(ctx.NewTicker) == "function" then
        ctx:NewTicker(TICKER_INTERVAL, function()
            if self.active then
                self:Refresh(false)
            end
        end)
    end
    self:Refresh(true)
end

function Minimap:Deactivate(ctx)
    self.active = false
    self.ctx = nil
    self.signature = nil
    self.lastPositions = {}
    ReleasePins()
    if self.layer and type(self.layer.Hide) == "function" then
        pcall(self.layer.Hide, self.layer)
    end
end

function Minimap:ApplyOption(ctx, key, value)
    self.ctx = ctx or self.ctx
    SyncOptions(self.ctx)
    self.signature = nil
    if self.active then
        self:Refresh(true)
    end
end

function Minimap:GetState()
    return {
        active = self.active,
        pinCount = self.lastCount,
        lastPositions = self.lastPositions,
        options = self.options,
    }
end

Module.RefreshMinimap = function()
    if Minimap.active then
        return Minimap:Refresh(true)
    end
    return false
end

Minimap.__tickerInterval = TICKER_INTERVAL

return Minimap
