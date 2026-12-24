local addonName, ns = ...

local T = ns.T

-- Weak-key tables mapping Blizzard-created frames to saved/overlay state.
local hiddenState = setmetatable({}, { __mode = "k" })
local worldMapCoordsByParent = setmetatable({}, { __mode = "k" })

local function GetGlobal(name)
    if type(name) == "string" and _G then
        return _G[name]
    end
    return nil
end

local function IsFrameObject(object)
    if object == nil then
        return false
    end
    local kind = type(object)
    return kind == "table" or kind == "userdata"
end

local function IsHideable(object)
    return IsFrameObject(object) and type(object.Hide) == "function"
end

local function ToNumber(value)
    if type(value) ~= "number" then
        return nil
    end
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if ok and secret then
            return nil
        end
    end
    return value
end

local function HideRegion(region)
    if not IsHideable(region) then
        return
    end
    if hiddenState[region] == nil then
        local shown = true
        if type(region.IsShown) == "function" then
            local ok, value = pcall(region.IsShown, region)
            if ok then
                shown = value and true or false
            end
        end
        hiddenState[region] = shown
    end
    pcall(region.Hide, region)
end

local function RestoreRegion(region)
    if not IsFrameObject(region) then
        return
    end
    local state = hiddenState[region]
    if state == nil then
        return
    end
    hiddenState[region] = nil
    if state and type(region.Show) == "function" then
        pcall(region.Show, region)
    elseif not state and type(region.Hide) == "function" then
        pcall(region.Hide, region)
    end
end

local function CreateOverlayText(parent, kind)
    if not IsFrameObject(parent) or type(parent.CreateFontString) ~= "function" then
        return nil
    end
    local UI = ns.UI
    if not UI or type(UI.CreateLabel) ~= "function" then
        return nil
    end
    local ok, text = pcall(UI.CreateLabel, UI, parent, {
        kind = kind or "value",
        text = "",
        point = "TOPLEFT",
        x = 0,
        y = 0,
        color = "value",
    })
    if not ok or not text then
        return nil
    end
    if type(text.ClearAllPoints) == "function" then
        pcall(text.ClearAllPoints, text)
    end
    return text
end

local function PositionToNumbers(pos)
    if not IsFrameObject(pos) then
        return nil, nil
    end
    local x, y
    if type(pos.GetXY) == "function" then
        local ok, px, py = pcall(pos.GetXY, pos)
        if ok then
            x, y = px, py
        end
    else
        local okX, px = pcall(function()
            return pos.x
        end)
        local okY, py = pcall(function()
            return pos.y
        end)
        if okX then
            x = px
        end
        if okY then
            y = py
        end
    end
    x, y = ToNumber(x), ToNumber(y)
    if x and y and (x ~= 0 or y ~= 0) then
        return x, y
    end
    return nil, nil
end

local function GetWorldMapCoords()
    local worldMap = GetGlobal("WorldMapFrame")
    local mapID = nil
    if worldMap and type(worldMap.GetMapID) == "function" then
        local ok, value = pcall(worldMap.GetMapID, worldMap)
        if ok then
            mapID = value
        end
    end
    if not mapID and C_Map and type(C_Map.GetBestMapForUnit) == "function" then
        local ok, value = pcall(C_Map.GetBestMapForUnit, "player")
        if ok then
            mapID = value
        end
    end
    if not mapID then
        return nil, nil
    end
    if C_Map and type(C_Map.GetPlayerMapPosition) == "function" then
        local ok, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
        if ok then
            local x, y = PositionToNumbers(pos)
            if x and y then
                return x, y
            end
        end
    end
    return nil, nil
end

local MINIMAP_CHROME_NAMES = {
    "MinimapBorder",
    "MinimapBorderTop",
    "MinimapZoomIn",
    "MinimapZoomOut",
    "MinimapNorthTag",
    "MinimapCompassTexture",
    "MinimapZoneText",
    "MinimapZoneTextButton",
    "GameTimeFrame",
    "MinimapTrackingButton",
    "MinimapTrackingShowAll",
    "MiniMapWorldMapButton",
    "MinimapBackdrop",
    "ExpansionLandingPageMinimapButton",
}

-- Module: minimap -------------------------------------------------------------
WarbandMateAPI:DefineModule({
    id = "minimap",
    api = 1,
    title = T("Minimap", "小地图"),
    description = T("Mouse wheel zoom and chrome hiding for the minimap.",
        "小地图鼠标滚轮缩放以及隐藏边框装饰。"),
    category = "interface",
    group = "maps",
    order = 60,
    keywords = { "minimap", "zoom", "chrome", "小地图", "缩放", "装饰" },
    owns = { "Minimap", "MinimapCluster" },
    features = {
        {
            id = "minimap.zoom",
            name = T("Mouse wheel zoom", "鼠标滚轮缩放"),
            description = T("Enables zooming the minimap with the mouse wheel and restores the original zoom when disabled.",
                "允许使用鼠标滚轮缩放小地图，关闭时恢复原缩放级别。"),
            group = T("Controls", "控制"),
            order = 30,
            default = false,
            activate = function(ctx)
                local minimap = GetGlobal("Minimap")
                if not IsFrameObject(minimap) then
                    return
                end
                local originalZoom = nil
                if type(minimap.GetZoom) == "function" then
                    local ok, value = pcall(minimap.GetZoom, minimap)
                    if ok then
                        originalZoom = ToNumber(value)
                    end
                end
                if type(minimap.EnableMouseWheel) == "function" then
                    pcall(minimap.EnableMouseWheel, minimap, true)
                end
                ctx:HookScript(minimap, "OnMouseWheel", function(_, delta)
                    delta = ToNumber(delta)
                    if not delta or delta == 0 then
                        return
                    end
                    local maxZoom = 5
                    if type(minimap.GetMaxZoom) == "function" then
                        local ok, value = pcall(minimap.GetMaxZoom, minimap)
                        value = ToNumber(value)
                        if ok and value then
                            maxZoom = value
                        end
                    end
                    local current = 0
                    if type(minimap.GetZoom) == "function" then
                        local ok, value = pcall(minimap.GetZoom, minimap)
                        value = ToNumber(value)
                        if ok and value then
                            current = value
                        end
                    end
                    if delta > 0 then
                        current = current - 1
                    else
                        current = current + 1
                    end
                    current = math.max(0, math.min(maxZoom, current))
                    if type(minimap.SetZoom) == "function" then
                        pcall(minimap.SetZoom, minimap, current)
                    end
                end)
                ctx:AddCleanup(function()
                    if originalZoom and type(minimap.SetZoom) == "function" then
                        pcall(minimap.SetZoom, minimap, originalZoom)
                    end
                end)
            end,
        },
        {
            id = "minimap.hideChrome",
            name = T("Hide minimap chrome", "隐藏小地图装饰"),
            description = T("Hides the minimap border, zoom buttons, zone text and related buttons, restoring their original visibility when disabled.",
                "隐藏小地图边框、缩放按钮、区域文字和相关按钮，关闭时恢复其原本显示状态。"),
            group = T("Appearance", "外观"),
            order = 40,
            default = false,
            activate = function(ctx)
                local touched = {}
                local seen = {}
                local function add(object)
                    if IsHideable(object) and not seen[object] then
                        seen[object] = true
                        touched[#touched + 1] = object
                        HideRegion(object)
                    end
                end
                for _, name in ipairs(MINIMAP_CHROME_NAMES) do
                    add(GetGlobal(name))
                end
                local minimap = GetGlobal("Minimap")
                if IsFrameObject(minimap) then
                    local fields = { "ZoomIn", "ZoomOut", "NorthTag" }
                    for _, field in ipairs(fields) do
                        local ok, object = pcall(function()
                            return minimap[field]
                        end)
                        if ok then
                            add(object)
                        end
                    end
                end
                local cluster = GetGlobal("MinimapCluster")
                if IsFrameObject(cluster) then
                    local fields = { "ZoneTextButton", "TrackingButton", "ZoomIn", "ZoomOut" }
                    for _, field in ipairs(fields) do
                        local ok, object = pcall(function()
                            return cluster[field]
                        end)
                        if ok then
                            add(object)
                        end
                    end
                end
                ctx:AddCleanup(function()
                    for index = #touched, 1, -1 do
                        RestoreRegion(touched[index])
                    end
                end)
            end,
        },
    },
})

-- Module: worldmap ------------------------------------------------------------
WarbandMateAPI:DefineModule({
    id = "worldmap",
    api = 1,
    title = T("World Map", "世界地图"),
    description = T("Player coordinates on the world map, removing the world map open fade and hiding unexplored map fog.",
        "在世界地图上显示玩家坐标，去除世界地图打开时的淡入效果，并可一键隐藏未探索区域迷雾。"),
    category = "interface",
    group = "maps",
    order = 65,
    keywords = { "worldmap", "world map", "map", "coords", "世界地图", "坐标" },
    owns = { "WorldMapFrame" },
    features = {
        {
            id = "worldmap.coords",
            name = T("Show player coordinates", "显示玩家坐标"),
            description = T("Shows the player's coordinates on the world map when viewing the current map.",
                "查看当前地图时在世界地图上显示玩家坐标。"),
            group = T("Display", "显示"),
            order = 10,
            default = false,
            activate = function(ctx)
                local parent = nil
                local worldMap = GetGlobal("WorldMapFrame")
                if IsFrameObject(worldMap) then
                    if type(worldMap.GetCanvasFrame) == "function" then
                        local ok, canvas = pcall(worldMap.GetCanvasFrame, worldMap)
                        if ok and IsFrameObject(canvas) then
                            parent = canvas
                        end
                    end
                    if not parent then
                        parent = worldMap
                    end
                end
                if not parent then
                    return
                end
                local overlay = worldMapCoordsByParent[parent]
                if not overlay then
                    overlay = CreateOverlayText(parent, "bodyStrong")
                    if not overlay then
                        return
                    end
                    pcall(overlay.SetPoint, overlay, "BOTTOMLEFT", parent, "BOTTOMLEFT", 10, 10)
                    worldMapCoordsByParent[parent] = overlay
                end
                local function Update()
                    local frame = GetGlobal("WorldMapFrame")
                    if IsFrameObject(frame) and type(frame.IsShown) == "function" then
                        local okShown, shown = pcall(frame.IsShown, frame)
                        if okShown and not shown then
                            return
                        end
                    end
                    local x, y = GetWorldMapCoords()
                    if x and y then
                        pcall(overlay.SetText, overlay, string.format("%.1f, %.1f", x * 100, y * 100))
                        pcall(overlay.Show, overlay)
                    else
                        pcall(overlay.SetText, overlay, "")
                    end
                end
                Update()
                ctx:RegisterEvent("PLAYER_ENTERING_WORLD", Update)
                ctx:RegisterEvent("WORLD_MAP_UPDATE", Update)
                ctx:NewTicker(0.5, Update)
                ctx:AddCleanup(function()
                    pcall(overlay.Hide, overlay)
                end)
            end,
        },
        {
            id = "worldmap.noFade",
            name = T("Remove open fade", "去除打开淡入"),
            description = T("Keeps the world map fully opaque while it opens and restores its original alpha when disabled.",
                "世界地图打开时保持完全不透明，关闭时恢复原本透明度。"),
            group = T("Display", "显示"),
            order = 20,
            default = false,
            activate = function(ctx)
                local frame = GetGlobal("WorldMapFrame")
                if not IsFrameObject(frame) then
                    return
                end
                local originalAlpha = nil
                if type(frame.GetAlpha) == "function" then
                    local ok, value = pcall(frame.GetAlpha, frame)
                    if ok and type(value) == "number" then
                        originalAlpha = value
                    end
                end
                local function ForceAlpha()
                    local target = GetGlobal("WorldMapFrame") or frame
                    if not IsFrameObject(target) or type(target.SetAlpha) ~= "function" then
                        return
                    end
                    local alpha = 1
                    if type(target.GetAlpha) == "function" then
                        local ok, value = pcall(target.GetAlpha, target)
                        if ok and type(value) == "number" then
                            alpha = value
                        end
                    end
                    if alpha < 1 then
                        pcall(target.SetAlpha, target, 1)
                    end
                end
                ForceAlpha()
                ctx:HookScript(frame, "OnShow", ForceAlpha)
                ctx:HookScript(frame, "OnUpdate", ForceAlpha)
                ctx:HookGlobal("WorldMapFrame_Show", ForceAlpha)
                ctx:AddCleanup(function()
                    local target = GetGlobal("WorldMapFrame") or frame
                    if originalAlpha and IsFrameObject(target) and type(target.SetAlpha) == "function" then
                        pcall(target.SetAlpha, target, originalAlpha)
                    end
                end)
            end,
        },
        {
            id = "worldmap.clearFog",
            name = T("Clear world map fog", "一键去迷雾"),
            description = T("Visually hides unexplored map fog on the world map without changing exploration state, achievements or server data. Restores the fog when disabled.",
                "仅视觉隐藏世界地图上的未探索区域迷雾，不改变真实探索状态、成就或服务器数据；关闭后恢复地图迷雾。"),
            group = T("Display", "显示"),
            order = 30,
            default = false,
            keywords = { "fog", "fog of war", "clear fog", "exploration", "map", "迷雾", "去迷雾", "探索", "世界地图" },
            activate = function(ctx)
                local mapPins = ns.MapPins
                if mapPins and type(mapPins.SetFogRemoval) == "function" then
                    mapPins:SetFogRemoval(true)
                end
                ctx:AddCleanup(function()
                    local pins = ns.MapPins
                    if pins and type(pins.SetFogRemoval) == "function" then
                        pins:SetFogRemoval(false)
                    end
                end)
            end,
        },
    },
})
