local addonName, ns = ...

local L = ns.L

local Shout = {
    Config = {
        -- Ohn'ahran Plains (C_Map zone map ID) and the Nokhudon Hold farm
        -- area in its north-west corner (guides use around 35, 39).
        ZONE_MAP_ID = 2023,
        SPOT_CENTER_X = 0.35,
        SPOT_CENTER_Y = 0.39,
        SPOT_RADIUS = 0.08,

        -- Target level for this leveling spot and its "over level" rule.
        LEVEL_CAP = 70,
        OVER_LEVEL = 70,

        SCAN_INTERVAL = 3,
        SHOUT_COOLDOWN = 120,
        NEAR_DISTANCE_YARDS = 12,
        CHAT_CHANNEL = "YELL",
    },
    ctx = nil,
    ticker = nil,
    wasTriggered = false,
    lastSentAt = nil,
    sentCount = 0,
    lastTemplateIndex = nil,
}
ns.Shout = Shout

local function IsSecretValue(value)
    if type(issecretvalue) == "function" then
        local ok, result = pcall(issecretvalue, value)
        if ok and result then
            return true
        end
    end
    if type(_G.IsSecretValue) == "function" then
        local ok, result = pcall(_G.IsSecretValue, value)
        if ok and result then
            return true
        end
    end
    return false
end

local function NumberOf(value)
    if type(value) ~= "number" or IsSecretValue(value) then
        return nil
    end
    if value ~= value or value == math.huge or value == -math.huge then
        return nil
    end
    return value
end

local function CallValue(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, value = pcall(fn, ...)
    if not ok or IsSecretValue(value) then
        return nil
    end
    return value
end

local function CallNumber(fn, ...)
    return NumberOf(CallValue(fn, ...))
end

local function CallBool(fn, ...)
    local value = CallValue(fn, ...)
    if value == nil then
        return nil
    end
    return value and true or false
end

local function Now()
    local value = CallNumber(GetTime)
    if value then
        return value
    end
    value = CallNumber(time)
    return value or 0
end

local function ReadPosition(pos)
    if pos == nil or IsSecretValue(pos) then
        return nil, nil
    end
    local okX, x = pcall(function()
        return pos.x
    end)
    local okY, y = pcall(function()
        return pos.y
    end)
    x = okX and NumberOf(x) or nil
    y = okY and NumberOf(y) or nil
    if x and y then
        return x, y
    end
    local okGet, getXY = pcall(function()
        return pos.GetXY
    end)
    if okGet and type(getXY) == "function" then
        local ok, px, py = pcall(getXY, pos)
        if ok then
            px = NumberOf(px)
            py = NumberOf(py)
            if px and py then
                return px, py
            end
        end
    end
    return nil, nil
end

local function IsOwnGroupMember(unit)
    if type(UnitIsUnit) ~= "function" then
        return false
    end
    local ok, same = pcall(UnitIsUnit, unit, "player")
    if ok and same and not IsSecretValue(same) then
        return true
    end
    local inRaid = CallBool(IsInRaid)
    if inRaid then
        for index = 1, 40 do
            ok, same = pcall(UnitIsUnit, unit, "raid" .. index)
            if ok and same and not IsSecretValue(same) then
                return true
            end
        end
        return false
    end
    for index = 1, 4 do
        ok, same = pcall(UnitIsUnit, unit, "party" .. index)
        if ok and same and not IsSecretValue(same) then
            return true
        end
    end
    return false
end

function Shout:IsEnabled()
    local ctx = self.ctx
    return ctx ~= nil and (type(ctx.IsActive) ~= "function" or ctx:IsActive())
end

local function IsMapOrAncestor(mapID, targetMapID)
    local current = mapID
    for _ = 1, 12 do
        if current == targetMapID then
            return true
        end
        if not current or not (C_Map and type(C_Map.GetMapInfo) == "function") then
            return false
        end
        local info = CallValue(C_Map.GetMapInfo, current)
        if type(info) ~= "table" then
            return false
        end
        current = NumberOf(info.parentMapID)
        if not current or current == 0 then
            return false
        end
    end
    return false
end

function Shout:IsInSpot()
    if type(IsInInstance) == "function" then
        local ok, inInstance = pcall(IsInInstance)
        if ok and inInstance and not IsSecretValue(inInstance) then
            return false
        end
    end

    local config = self.Config
    local targetMapID = config.ZONE_MAP_ID
    local bestMapID = CallNumber(C_Map and C_Map.GetBestMapForUnit, "player")
    local inZone = false
    if bestMapID then
        inZone = IsMapOrAncestor(bestMapID, targetMapID)
    else
        local zoneText = CallValue(GetZoneText)
        inZone = type(zoneText) == "string" and zoneText == L.WM_LVL_ZONE_NAME
    end
    if not inZone then
        return false
    end

    local x, y
    if C_Map and type(C_Map.GetPlayerMapPosition) == "function" then
        local pos = CallValue(C_Map.GetPlayerMapPosition, targetMapID, "player")
        x, y = ReadPosition(pos)
        if (not x or not y) and bestMapID and bestMapID ~= targetMapID then
            pos = CallValue(C_Map.GetPlayerMapPosition, bestMapID, "player")
            x, y = ReadPosition(pos)
        end
    end
    if x and y and not (x == 0 and y == 0) then
        local dx = x - config.SPOT_CENTER_X
        local dy = y - config.SPOT_CENTER_Y
        return (dx * dx + dy * dy) <= (config.SPOT_RADIUS * config.SPOT_RADIUS)
    end
    -- Coordinates unavailable: degrade to the whole zone.
    return true
end

local function CallName(unit)
    local name = CallValue(UnitName, unit)
    if type(name) ~= "string" then
        return nil
    end
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then
        return nil
    end
    return name
end

function Shout:FindTrigger()
    if not (C_NamePlate and type(C_NamePlate.GetNamePlates) == "function") then
        return nil
    end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(plates) ~= "table" then
        return nil
    end

    local config = self.Config
    local maxDistanceSq = config.NEAR_DISTANCE_YARDS * config.NEAR_DISTANCE_YARDS
    local closeUnits = {}
    local overLevelLevel, overLevelName = nil, nil
    local seen = {}
    for index, plate in ipairs(plates) do
        local unit = nil
        if type(plate) == "table" then
            unit = plate.namePlateUnitToken or plate.unitToken or plate.namePlateUnit
            if IsSecretValue(unit) then
                unit = nil
            end
        end
        if type(unit) ~= "string" or unit == "" then
            unit = "nameplate" .. index
        end

        if not IsOwnGroupMember(unit) then
            local isPlayer = CallBool(UnitIsPlayer, unit)
            if isPlayer ~= false then
                local guid = CallValue(UnitGUID, unit)
                local key = type(guid) == "string" and guid or unit
                if not seen[key] then
                    seen[key] = true
                    local level = CallNumber(UnitLevel, unit)
                    if level and level > config.OVER_LEVEL then
                        if not overLevelLevel or level > overLevelLevel then
                            overLevelLevel = level
                            overLevelName = CallName(unit)
                        end
                    end
                    local distanceSq = CallNumber(UnitDistanceSquared, unit)
                    if distanceSq and distanceSq >= 0 and distanceSq <= maxDistanceSq then
                        closeUnits[#closeUnits + 1] = {
                            unit = unit,
                            name = CallName(unit),
                        }
                    end
                end
            end
        end
    end

    if overLevelLevel then
        return {
            kind = "overlevel",
            name = overLevelName,
            level = overLevelLevel,
        }
    end
    if #closeUnits >= 2 then
        local names = {}
        for index = 1, math.min(2, #closeUnits) do
            if closeUnits[index].name then
                names[#names + 1] = closeUnits[index].name
            end
        end
        local label = nil
        if #names > 0 then
            label = table.concat(names, L.WM_LVL_SHOUT_NAME_SEPARATOR or ", ")
        end
        return {
            kind = "grouped",
            name = label,
            count = #closeUnits,
        }
    end
    return nil
end

function Shout:DetectNearby()
    return self:FindTrigger() ~= nil
end

function Shout:Evaluate()
    if type(UnitIsDeadOrGhost) == "function" then
        local ok, dead = pcall(UnitIsDeadOrGhost, "player")
        if ok and dead and not IsSecretValue(dead) then
            return false, nil
        end
    end
    if not self:IsInSpot() then
        return false, nil
    end
    return true, self:FindTrigger()
end

local function CollectTemplates(kind)
    local prefix = kind == "grouped" and "WM_LVL_SHOUT_GROUPED_" or "WM_LVL_SHOUT_OVERLEVEL_"
    local templates = {}
    for index = 1, 8 do
        local text = rawget(L, prefix .. index)
        if type(text) ~= "string" or text == "" then
            break
        end
        templates[#templates + 1] = text
    end
    return templates
end

function Shout:PickMessage(trigger)
    local kind = trigger and trigger.kind == "grouped" and "grouped" or "overlevel"
    local templates = CollectTemplates(kind)
    if #templates == 0 then
        return L.WM_LVL_SHOUT_ALERT
    end
    local index = math.random(#templates)
    if #templates > 1 and index == self.lastTemplateIndex then
        index = index % #templates + 1
    end
    self.lastTemplateIndex = index
    local template = templates[index]
    local target = trigger and type(trigger.name) == "string" and trigger.name ~= ""
        and trigger.name or L.WM_LVL_SHOUT_TARGET_UNKNOWN
    local ok, formatted = pcall(string.format, template, target)
    if ok and type(formatted) == "string" then
        return formatted
    end
    return template
end

function Shout:Send(now, trigger)
    if type(InCombatLockdown) == "function" then
        local ok, combat = pcall(InCombatLockdown)
        if ok and combat == true then
            return false
        end
    end
    if type(IsInInstance) == "function" then
        local ok, inside = pcall(IsInInstance)
        if ok and inside == true then
            return false
        end
    end
    local chatInfo = rawget(_G, "C_ChatInfo")
    if type(chatInfo) == "table" and type(chatInfo.InChatMessagingLockdown) == "function" then
        local ok, locked = pcall(chatInfo.InChatMessagingLockdown)
        if ok and locked == true then
            return false
        end
    end
    local sender = chatInfo and rawget(chatInfo, "SendChatMessage") or nil
    if type(sender) ~= "function" then
        sender = rawget(_G, "SendChatMessage")
    end
    if type(sender) ~= "function" then
        return false
    end
    local message = self:PickMessage(trigger)
    local ok = pcall(sender, message, self.Config.CHAT_CHANNEL)
    if not ok then
        return false
    end
    self.lastSentAt = now
    self.sentCount = (self.sentCount or 0) + 1
    return true
end

function Shout:Tick()
    if not self:IsEnabled() then
        self.wasTriggered = false
        return false
    end
    local now = Now()
    local active, trigger = self:Evaluate()
    if not active or not trigger then
        self.wasTriggered = false
        return false
    end
    if self.wasTriggered then
        return false
    end
    self.wasTriggered = true
    if self.lastSentAt and (now - self.lastSentAt) < self.Config.SHOUT_COOLDOWN then
        return false
    end
    return self:Send(now, trigger)
end

function Shout:Activate(ctx)
    self.ctx = ctx
    self.ticker = nil
    self.wasTriggered = false
    self.lastSentAt = nil
    self.sentCount = 0
    self.lastTemplateIndex = nil
    if ctx and type(ctx.NewTicker) == "function" then
        self.ticker = ctx:NewTicker(self.Config.SCAN_INTERVAL, function()
            if self.ctx == ctx then
                self:Tick()
            end
        end)
    end
    if ctx and type(ctx.AddCleanup) == "function" then
        ctx:AddCleanup(function()
            if self.ctx == ctx then
                self.ctx = nil
                self.ticker = nil
                self.wasTriggered = false
                self.lastSentAt = nil
            end
        end)
    end
    return self
end
