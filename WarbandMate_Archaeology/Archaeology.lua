local addonName, ns = ...
local L = ns.L

local Archaeology = {}
ns.Archaeology = Archaeology

local SCHEMA_VERSION = 1
local MAX_RACES = 24

local defaults = {
    schemaVersion = SCHEMA_VERSION,
    lastScan = 0,
    lastMap = nil,
}

local function MergeDefaults(dst, src)
    for key, value in pairs(src) do
        if type(value) == "table" then
            if type(dst[key]) ~= "table" then
                dst[key] = {}
            end
            MergeDefaults(dst[key], value)
        elseif dst[key] == nil then
            dst[key] = value
        end
    end
end

local function GetMapID()
    if C_Map and C_Map.GetBestMapForUnit then
        local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
        if ok then
            return mapID
        end
    end
    return nil
end

local function GetMapName(mapID)
    if C_Map and C_Map.GetMapInfo and mapID then
        local ok, info = pcall(C_Map.GetMapInfo, mapID)
        if ok and type(info) == "table" then
            return info.name
        end
    end
    return GetZoneText and GetZoneText() or nil
end

function Archaeology:EnsureDB()
    if self.db then
        return self.db
    end
    local db = WarbandMate_ArchaeologyDB
    if type(db) ~= "table" then
        db = {}
        WarbandMate_ArchaeologyDB = db
    end
    MergeDefaults(db, defaults)
    db.schemaVersion = SCHEMA_VERSION
    self.db = db
    return db
end

function Archaeology:IsAvailable()
    if GetArchaeologyInfo then
        local ok, name = pcall(GetArchaeologyInfo)
        if ok and name and name ~= "" then
            return true
        end
    end
    return C_ResearchInfo ~= nil and C_ResearchInfo.GetDigSitesForMap ~= nil
end

function Archaeology:GetDigSites(mapID)
    if not C_ResearchInfo or not C_ResearchInfo.GetDigSitesForMap or not mapID then
        return {}
    end
    local ok, sites = pcall(C_ResearchInfo.GetDigSitesForMap, mapID)
    if not ok or type(sites) ~= "table" then
        return {}
    end
    return sites
end

function Archaeology:GetRaces()
    if not GetArchaeologyRaceInfo then
        return {}
    end

    local races = {}
    local misses = 0
    for index = 1, MAX_RACES do
        local ok, name, texture, itemID, collected, required, maxFragments = pcall(GetArchaeologyRaceInfo, index)
        if ok and name then
            misses = 0
            races[#races + 1] = {
                index = index,
                name = name,
                texture = texture,
                itemID = itemID,
                collected = collected or 0,
                required = required or 0,
                maxFragments = maxFragments or 0,
            }
        else
            misses = misses + 1
            if misses >= 2 then
                break
            end
        end
    end
    return races
end

function Archaeology:Scan()
    local db = self:EnsureDB()
    if not self:IsAvailable() then
        return false, L.WM_ARCH_UNAVAILABLE
    end

    local mapID = GetMapID()
    local sites = self:GetDigSites(mapID)
    local races = self:GetRaces()
    local mapName = GetMapName(mapID) or L.WM_ARCH_UNAVAILABLE

    self.snapshot = {
        at = time(),
        mapID = mapID,
        mapName = mapName,
        sites = sites,
        races = races,
    }

    db.lastScan = time()
    db.lastMap = mapName

    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        WarbandMateAPI:RequestRefresh()
    end
    return true, #sites
end

function Archaeology:GetSnapshot()
    return self.snapshot or {
        at = 0,
        mapName = nil,
        sites = {},
        races = {},
    }
end

function Archaeology:GetLastScan()
    local db = self:EnsureDB()
    return db.lastScan or 0
end

function Archaeology:RegisterStream()
    if not WarbandMateAPI or not WarbandMateAPI.DataHub then
        return
    end
    WarbandMateAPI.DataHub:RegisterStream({
        id = "archaeology.digSites",
        version = 1,
        title = L.WM_ARCH_TITLE,
        poll = 15,
        collect = function(ctx)
            local snapshot = Archaeology:GetSnapshot()
            for _, site in ipairs(snapshot.sites or {}) do
                ctx.acquireRow({
                    id = site.researchSiteID,
                    name = site.name,
                    mapID = snapshot.mapID,
                })
            end
        end,
    })
end

function Archaeology:RegisterService()
    if not WarbandMateAPI or not WarbandMateAPI.RegisterService then
        return
    end
    WarbandMateAPI:RegisterService("archaeology", {
        Scan = function()
            return Archaeology:Scan()
        end,
        GetSnapshot = function()
            return Archaeology:GetSnapshot()
        end,
        IsAvailable = function()
            return Archaeology:IsAvailable()
        end,
    })
end

function Archaeology:QueueScan()
    if self.scanQueued then
        return
    end
    self.scanQueued = true
    C_Timer.After(0.8, function()
        Archaeology.scanQueued = false
        if Archaeology:IsAvailable() then
            Archaeology:Scan()
        end
    end)
end

if WarbandMateAPI and WarbandMateAPI.RegisterEvent then
    WarbandMateAPI:RegisterEvent("PLAYER_ENTERING_WORLD", function()
        Archaeology:QueueScan()
    end)
    WarbandMateAPI:RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
        Archaeology:QueueScan()
    end)
    WarbandMateAPI:RegisterEvent("ARCHAEOLOGY_SURVEY_CAST", function()
        Archaeology:QueueScan()
    end)
    WarbandMateAPI:RegisterEvent("ARCHAEOLOGY_FIND_COMPLETE", function()
        Archaeology:QueueScan()
    end)
    WarbandMateAPI:RegisterEvent("ARTIFACT_DIGSITE_COMPLETE", function()
        Archaeology:QueueScan()
    end)
end

Archaeology:RegisterStream()
Archaeology:RegisterService()
