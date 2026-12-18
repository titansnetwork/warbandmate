local addonName, ns = ...

-- Centralized client/game constants + persisted global snapshot.
-- Sources are official Blizzard APIs only; every call is guarded so Classic /
-- PTR / partial clients degrade to the last persisted values.

local GameInfo = {}
ns.GameInfo = GameInfo

local PROJECT_NAMES = {
    { constant = "WOW_PROJECT_MAINLINE", name = "mainline" },
    { constant = "WOW_PROJECT_CLASSIC", name = "classic" },
    { constant = "WOW_PROJECT_BURNING_CRUSADE_CLASSIC", name = "tbc" },
    { constant = "WOW_PROJECT_WRATH_CLASSIC", name = "wrath" },
    { constant = "WOW_PROJECT_CATACLYSM_CLASSIC", name = "cata" },
    { constant = "WOW_PROJECT_MISTS_CLASSIC", name = "mists" },
    { constant = "WOW_PROJECT_CAMELOT", name = "forever" },
    { constant = "WOW_PROJECT_WOWLABS", name = "wowlabs" },
}

local function Now()
    if type(time) == "function" then
        local ok, value = pcall(time)
        if ok and type(value) == "number" and value == value then
            return math.floor(value)
        end
    end
    return 0
end

local function ReadNumber(value, allowZero)
    if type(value) == "number" and type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if ok and secret then
            return nil
        end
    end
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then
        return nil
    end
    value = math.floor(value)
    if value < 0 or (value == 0 and not allowZero) then
        return nil
    end
    return value
end

local function CallNumber(func, allowZero, ...)
    if type(func) ~= "function" then
        return nil
    end
    local ok, value = pcall(func, ...)
    if not ok then
        return nil
    end
    return ReadNumber(value, allowZero)
end

local function ResolveProject()
    local projectID = ReadNumber(_G.WOW_PROJECT_ID, true) or 0
    local projectName
    if projectID > 0 then
        for _, entry in ipairs(PROJECT_NAMES) do
            local constant = ReadNumber(_G[entry.constant], true)
            if constant and constant == projectID then
                projectName = entry.name
                break
            end
        end
    end
    if not projectName and type(GetGameFamily) == "function" then
        local ok, family = pcall(GetGameFamily)
        if ok and type(family) == "string" and family ~= "" then
            projectName = family
        end
    end
    return projectID, projectName or "unknown"
end

local function ResolveExpansion()
    local current = CallNumber(GetExpansionLevel, true)
    if current == nil then
        current = ReadNumber(_G.LE_EXPANSION_LEVEL_CURRENT, true)
    end
    local maximum = CallNumber(GetMaximumExpansionLevel, true)
    if maximum == nil then
        maximum = current
    end
    return current or 0, maximum or 0
end

local function ResolveMaxLevel(expansionLevel, previous)
    local playerCap = CallNumber(GetMaxLevelForPlayerExpansion)
    local currentCap = CallNumber(GetMaxPlayerLevel)
    local latestCap = CallNumber(GetMaxLevelForLatestExpansion)
    local expansionCap
    if expansionLevel and type(GetMaxLevelForExpansionLevel) == "function" then
        expansionCap = CallNumber(GetMaxLevelForExpansionLevel, false, expansionLevel)
    end
    local constantCap = ReadNumber(_G.MAX_PLAYER_LEVEL)
    local legacyCap = CallNumber(GetMaxLevelForPlayer)

    local source
    local maxLevel = playerCap
    if maxLevel then
        source = "GetMaxLevelForPlayerExpansion"
    end
    if not maxLevel then
        maxLevel = currentCap
        source = maxLevel and "GetMaxPlayerLevel" or source
    end
    if not maxLevel then
        maxLevel = latestCap
        source = maxLevel and "GetMaxLevelForLatestExpansion" or source
    end
    if not maxLevel then
        maxLevel = expansionCap
        source = maxLevel and "GetMaxLevelForExpansionLevel" or source
    end
    if not maxLevel then
        maxLevel = constantCap
        source = maxLevel and "MAX_PLAYER_LEVEL" or source
    end
    if not maxLevel then
        maxLevel = legacyCap
        source = maxLevel and "GetMaxLevelForPlayer" or source
    end
    if not maxLevel and previous then
        maxLevel = ReadNumber(previous)
        source = maxLevel and "cached" or source
    end
    return {
        maxLevel = maxLevel or 0,
        latestMaxLevel = currentCap or latestCap or expansionCap or maxLevel or 0,
        playerExpansionMaxLevel = playerCap or maxLevel or 0,
        source = source or "unavailable",
    }
end

local function EnsureGlobal()
    local db = ns.db
    if type(db) ~= "table" then
        return nil
    end
    if type(db.global) ~= "table" then
        db.global = {}
    end
    local global = db.global
    if type(global.game) ~= "table" then
        global.game = {}
    end
    if type(global.characterSummary) ~= "table" then
        global.characterSummary = {}
    end
    return global
end

local function BuildConstants(reason, previous)
    local buildVersion, buildNumber, buildDate, interfaceVersion
    if type(GetBuildInfo) == "function" then
        local ok, a, b, c, d = pcall(GetBuildInfo)
        if ok then
            buildVersion = type(a) == "string" and a or ""
            buildNumber = type(b) == "string" and b or ""
            buildDate = type(c) == "string" and c or ""
            interfaceVersion = ReadNumber(d, true) or 0
        end
    end
    local projectID, projectName = ResolveProject()
    local expansionLevel, maxExpansionLevel = ResolveExpansion()
    if expansionLevel == 0 and previous then
        expansionLevel = ReadNumber(previous.expansionLevel, true) or 0
    end
    if maxExpansionLevel == 0 and previous then
        maxExpansionLevel = ReadNumber(previous.maxExpansionLevel, true) or 0
    end
    local maxInfo = ResolveMaxLevel(expansionLevel, previous and previous.maxLevel)
    return {
        addonVersion = tostring(ns.version or "?"),
        schemaVersion = ReadNumber(ns.db and ns.db.schemaVersion, true) or 0,
        clientVersion = buildVersion or "",
        buildNumber = buildNumber or "",
        buildDate = buildDate or "",
        interfaceVersion = interfaceVersion or 0,
        projectID = projectID,
        project = projectName,
        expansionLevel = expansionLevel,
        maxExpansionLevel = maxExpansionLevel,
        maxLevel = maxInfo.maxLevel,
        latestMaxLevel = maxInfo.latestMaxLevel,
        playerExpansionMaxLevel = maxInfo.playerExpansionMaxLevel,
        maxLevelSource = maxInfo.source,
        updatedAt = Now(),
        updatedReason = tostring(reason or ""),
    }
end

function GameInfo:RefreshConstants(reason)
    local global = EnsureGlobal()
    local previous = global and global.game or nil
    local constants = BuildConstants(reason or "refresh", previous)
    self.constants = constants
    if global then
        global.game = constants
    end
    return constants
end

function GameInfo:RefreshCharacterSummary(reason)
    local global = EnsureGlobal()
    local constants = self.constants or self:GetConstants()
    local cap = ReadNumber(constants and constants.maxLevel) or 0
    local db = ns.db
    local characters = db and type(db.characters) == "table" and db.characters or {}
    local total, maxLevelCount, highestLevel = 0, 0, 0
    for _, char in pairs(characters) do
        if type(char) == "table" then
            total = total + 1
            local level = ReadNumber(char.level, true) or 0
            if level > highestLevel then
                highestLevel = level
            end
            if cap > 0 and level >= cap then
                maxLevelCount = maxLevelCount + 1
            end
        end
    end
    local currentLevel = CallNumber(UnitLevel, false, "player") or 0
    local summary = {
        totalCharacters = total,
        maxLevel = cap,
        maxLevelCount = cap > 0 and maxLevelCount or nil,
        highestLevel = highestLevel,
        currentLevel = currentLevel,
        currentAtMaxLevel = cap > 0 and currentLevel >= cap or false,
        updatedAt = Now(),
        updatedReason = tostring(reason or ""),
    }
    self.characterSummary = summary
    if global then
        global.characterSummary = summary
    end
    return summary
end

function GameInfo:Refresh(reason)
    local constants = self:RefreshConstants(reason or "refresh")
    local summary = self:RefreshCharacterSummary(reason or "refresh")
    return constants, summary
end

function GameInfo:GetConstants()
    if not self.constants then
        return self:RefreshConstants("get")
    end
    return self.constants
end

function GameInfo:GetMaxLevel()
    local constants = self:GetConstants()
    return ReadNumber(constants and constants.maxLevel) or 0
end

function GameInfo:IsMaxLevel(level)
    local cap = self:GetMaxLevel()
    if cap <= 0 then
        return false
    end
    local value = ReadNumber(level, true)
    if value == nil then
        value = CallNumber(UnitLevel, false, "player") or 0
    end
    return value >= cap
end

function GameInfo:GetCharacterSummary()
    if not self.characterSummary then
        return self:RefreshCharacterSummary("get")
    end
    return self.characterSummary
end

-- Public API additions (host + companion add-ons) -----------------------------
local API = ns.API
if API then
    function API:GetGameInfo()
        return ns.GameInfo:GetConstants()
    end
    function API:GetGameConstants()
        return ns.GameInfo:GetConstants()
    end
    function API:GetMaxPlayerLevel()
        return ns.GameInfo:GetMaxLevel()
    end
    function API:IsMaxLevel(level)
        return ns.GameInfo:IsMaxLevel(level)
    end
    function API:GetCharacterSummary()
        return ns.GameInfo:GetCharacterSummary()
    end
end

if ns.Services then
    ns.Services:Register("game", 1, {
        GetInfo = function()
            return GameInfo:GetConstants()
        end,
        GetConstants = function()
            return GameInfo:GetConstants()
        end,
        GetMaxLevel = function()
            return GameInfo:GetMaxLevel()
        end,
        IsMaxLevel = function(level)
            return GameInfo:IsMaxLevel(level)
        end,
        GetCharacterSummary = function()
            return GameInfo:GetCharacterSummary()
        end,
        Refresh = function(reason)
            return GameInfo:Refresh(reason)
        end,
    })
end

-- Dynamic constants / roster events ------------------------------------------
local function RegisterRefreshEvents()
    if not ns.Runtime or type(ns.Runtime.RegisterEvent) ~= "function" then
        return
    end
    local handlers = {
        PLAYER_MAX_LEVEL_UPDATE = function()
            GameInfo:Refresh("PLAYER_MAX_LEVEL_UPDATE")
        end,
        UPDATE_EXPANSION_LEVEL = function()
            GameInfo:Refresh("UPDATE_EXPANSION_LEVEL")
        end,
        MAX_EXPANSION_LEVEL_UPDATED = function()
            GameInfo:Refresh("MAX_EXPANSION_LEVEL_UPDATED")
        end,
        PLAYER_ENTERING_WORLD = function()
            GameInfo:Refresh("PLAYER_ENTERING_WORLD")
        end,
        PLAYER_LEVEL_UP = function()
            GameInfo:RefreshCharacterSummary("PLAYER_LEVEL_UP")
        end,
        ZONE_CHANGED_NEW_AREA = function()
            GameInfo:RefreshCharacterSummary("ZONE_CHANGED_NEW_AREA")
        end,
    }
    for event, handler in pairs(handlers) do
        ns.Runtime:RegisterEvent(event, handler, "gameinfo")
    end
end
RegisterRefreshEvents()
