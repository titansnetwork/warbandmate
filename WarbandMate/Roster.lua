local addonName, ns = ...
local L = ns.L

local Roster = {}
ns.Roster = Roster
ns:RegisterModule("Roster", Roster)

Roster.currentKey = nil
Roster.updateQueued = false
Roster.scanPending = false
Roster.scanDeferred = false

local function GetNormalizedRealm()
    if GetNormalizedRealmName then
        local normalized = GetNormalizedRealmName()
        if normalized and normalized ~= "" then
            return normalized
        end
    end
    return GetRealmName() or ""
end

function Roster:GetCharacterKey(name, realm)
    return (name or "") .. "-" .. (realm or GetNormalizedRealm())
end

function Roster:GetCurrentKey()
    local name, realm = UnitFullName("player")
    if not name then
        return nil
    end
    return self:GetCharacterKey(name, realm or GetNormalizedRealm())
end

function Roster:GetZoneName()
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if mapID then
        local info = C_Map.GetMapInfo(mapID)
        if info and info.name then
            return info.name
        end
    end
    return GetZoneText() or L.WM_SHARED_UNKNOWN
end

function Roster:GetProfessions()
    local result = {}
    if not GetProfessions or not GetProfessionInfo then
        return result
    end

    local professions = GetProfessions()
    if type(professions) ~= "table" then
        professions = { GetProfessions() }
    end

    for index = 1, 6 do
        local professionIndex = professions[index]
        if professionIndex then
            local name, icon, skill, maxSkill = GetProfessionInfo(professionIndex)
            if name then
                result[#result + 1] = {
                    name = name,
                    icon = icon,
                    skill = skill or 0,
                    maxSkill = maxSkill or 0,
                }
            end
        end
    end

    return result
end

function Roster:GetSpecInfo()
    local getSpec = C_SpecializationInfo and C_SpecializationInfo.GetSpecialization or GetSpecialization
    local getInfo = C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo or GetSpecializationInfo
    if not getSpec or not getInfo then
        return nil, nil, nil
    end

    local index = getSpec()
    if not index or index <= 0 then
        return nil, nil, nil
    end

    local specID, name, _, _, role = getInfo(index)
    return specID, name, role
end

function Roster:GetItemLevel()
    if not GetAverageItemLevel then
        return 0
    end
    local ok, overall, equipped = pcall(GetAverageItemLevel)
    if not ok then
        return 0
    end
    return equipped or overall or 0
end

function Roster:GetWeeklyKey()
    local seconds = 0
    if C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset then
        local ok, value = pcall(C_DateAndTime.GetSecondsUntilWeeklyReset)
        if ok and type(value) == "number" then
            seconds = value
        end
    end
    if seconds <= 0 then
        return date("%Y-%W")
    end
    return date("%Y-%m-%d", time() + seconds)
end

function Roster:EnsureWeekly(char)
    local weekKey = self:GetWeeklyKey()
    char.weekly = char.weekly or { key = weekKey, tasks = {} }
    if char.weekly.key ~= weekKey then
        char.weekly.key = weekKey
        char.weekly.tasks = {}
    end
    if type(char.weekly.tasks) ~= "table" then
        char.weekly.tasks = {}
    end
    return char.weekly
end

function Roster:RecordCurrentCharacter(reason)
    if not ns.db then
        return
    end

    local name, realm = UnitFullName("player")
    if not name then
        return
    end

    realm = realm or GetRealmName() or ""
    local key = self:GetCharacterKey(name, realm)
    local char = ns.db.chars[key] or {
        key = key,
        name = name,
        realm = realm,
        notes = "",
    }

    local faction = UnitFactionGroup("player")
    local raceName, raceFile, raceID = UnitRace("player")
    local className, classFile, classID = UnitClass("player")
    local specID, specName, role = self:GetSpecInfo()

    char.key = key
    char.name = name
    char.realm = realm
    char.faction = faction
    char.raceName = raceName
    char.raceFile = raceFile
    char.raceID = raceID
    char.className = className
    char.classFile = classFile
    char.classID = classID
    char.specID = specID
    char.specName = specName
    char.role = role
    char.level = UnitLevel("player") or 0
    char.ilvl = self:GetItemLevel()
    char.gold = GetMoney and GetMoney() or 0
    char.professions = self:GetProfessions()
    char.lastSeen = time()
    char.lastZone = self:GetZoneName()
    char.lastReason = reason
    char.notes = char.notes or ""
    char.favorite = char.favorite and true or false

    if ns.Snapshot then
        ns.Snapshot:Capture(char)
    end

    self:EnsureWeekly(char)

    ns.db.chars[key] = char
    self.currentKey = key

    if ns.Coverage then
        ns.Coverage:Invalidate()
    end
    if ns.UI then
        ns.UI:RequestRefresh()
    end
end

function Roster:QueueUpdate()
    if self.updateQueued then
        return
    end
    self.updateQueued = true
    C_Timer.After(1.0, function()
        Roster.updateQueued = false
        Roster:RecordCurrentCharacter("update")
    end)
end

function Roster:RequestLockoutScan()
    if self.scanPending then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        self.scanDeferred = true
        return
    end

    self.scanPending = true
    pcall(RequestRaidInfo)
    C_Timer.After(1.0, function()
        Roster.scanPending = false
        Roster:ScanLockouts()
    end)
end

function Roster:ScanLockouts()
    if not self.currentKey or not ns.db then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        self.scanDeferred = true
        return
    end
    local char = ns.db.chars[self.currentKey]
    if not char then
        return
    end

    local lockouts = {}
    local count = GetNumSavedInstances and GetNumSavedInstances() or 0
    for index = 1, count do
        local name, _, reset, _, locked, extended, _, isRaid, maxPlayers, difficultyName, numEncounters, encounterProgress =
            GetSavedInstanceInfo(index)

        if name and locked then
            lockouts[#lockouts + 1] = {
                name = name,
                reset = reset,
                difficulty = difficultyName,
                isRaid = isRaid,
                maxPlayers = maxPlayers,
                progress = encounterProgress or 0,
                total = numEncounters or 0,
                extended = extended,
            }
        end
    end

    char.lockouts = lockouts
    char.lockoutsUpdated = time()
    if ns.UI then
        ns.UI:RequestRefresh()
    end
end

function Roster:SetTask(charKey, taskKey, value)
    local char = ns.db and ns.db.chars[charKey]
    if not char then
        return
    end
    local weekly = self:EnsureWeekly(char)
    weekly.tasks[taskKey] = value and true or nil
    if ns.UI then
        ns.UI:RequestRefresh()
    end
end

function Roster:IsTaskDone(char, taskKey)
    if not char then
        return false
    end
    local weekly = self:EnsureWeekly(char)
    return weekly.tasks[taskKey] == true
end

function Roster:GetIncompleteTasks(char)
    local result = {}
    if not char then
        return result
    end
    for _, task in ipairs(ns.Data.tasks) do
        if not self:IsTaskDone(char, task.key) then
            result[#result + 1] = task.key
        end
    end
    return result
end

function Roster:UpdateNotes(charKey, notes)
    local char = ns.db and ns.db.chars[charKey]
    if char then
        char.notes = notes or ""
        if ns.UI then
            ns.UI:RequestRefresh()
        end
    end
end

function Roster:DeleteCharacter(charKey)
    if ns.db and ns.db.chars[charKey] then
        ns.db.chars[charKey] = nil
        if self.currentKey == charKey then
            self.currentKey = nil
        end
        if ns.Coverage then
            ns.Coverage:Invalidate()
        end
        if ns.UI then
            ns.UI:RequestRefresh()
        end
        ns:Print(L.WM_CHARACTERS_MSG_DELETED)
    end
end

function Roster:GetCharacter(charKey)
    return ns.db and ns.db.chars[charKey]
end

function Roster:GetAllCharacters()
    local list = {}
    for _, char in pairs(ns.db and ns.db.chars or {}) do
        list[#list + 1] = char
    end
    table.sort(list, function(a, b)
        if (a.level or 0) ~= (b.level or 0) then
            return (a.level or 0) > (b.level or 0)
        end
        if (a.ilvl or 0) ~= (b.ilvl or 0) then
            return (a.ilvl or 0) > (b.ilvl or 0)
        end
        if (a.lastSeen or 0) ~= (b.lastSeen or 0) then
            return (a.lastSeen or 0) > (b.lastSeen or 0)
        end
        return (a.name or "") < (b.name or "")
    end)
    return list
end

function Roster:GetCharacterCount()
    local count = 0
    for _ in pairs(ns.db and ns.db.chars or {}) do
        count = count + 1
    end
    return count
end

function Roster:OnEnable()
    self:RecordCurrentCharacter("login")
    self:RequestLockoutScan()

    ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
        Roster:RecordCurrentCharacter("entering_world")
        Roster:RequestLockoutScan()
    end)

    ns:RegisterEvent("PLAYER_LEVEL_UP", function()
        Roster:RecordCurrentCharacter("level_up")
    end)

    ns:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED", function(_, unit)
        if unit == "player" then
            Roster:RecordCurrentCharacter("spec_changed")
        end
    end)

    ns:RegisterEvent("SKILL_LINES_CHANGED", function()
        Roster:QueueUpdate()
    end)

    ns:RegisterEvent("PLAYER_MONEY", function()
        Roster:QueueUpdate()
    end)

    ns:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function()
        Roster:QueueUpdate()
    end)

    ns:RegisterEvent("UPDATE_INSTANCE_INFO", function()
        C_Timer.After(0.5, function()
            Roster:ScanLockouts()
        end)
    end)

    ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
        if Roster.scanDeferred then
            Roster.scanDeferred = false
            Roster:RequestLockoutScan()
        end
    end)

    ns:RegisterEvent("PLAYER_LOGOUT", function()
        Roster:RecordCurrentCharacter("logout")
    end)
end

function Roster:OnDisable()
    self:RecordCurrentCharacter("disable")
end
