local _, ns = ...

local L = ns.L
local Dungeon = ns.Dungeon
local Data = ns.TrackerData or {}
local Tracker = {
    active = false,
    runtime = {
        activeHistoryKey = nil,
        lastBoss = nil,
        lastBonusRollAt = nil,
    },
}
ns.Tracker = Tracker
Dungeon.Tracker = Tracker

local isZh = ns.isZh or (type(GetLocale) == "function" and GetLocale() == "zhCN")
local TIME_FORMAT_CACHE = os.date("%Y-%m")
local ALL_QUEST_IDS = Data.AllQuestIDs and Data.AllQuestIDs() or {}
local OPTION_KEYS = {
    showExpired = "dungeon.tracker.showExpired",
    showBonusRolls = "dungeon.tracker.showBonusRolls",
}

local function PackCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local function collect(...)
        return { n = select("#", ...), ... }
    end
    local ok, packed = pcall(function(...)
        return collect(fn(...))
    end, ...)
    if not ok or type(packed) ~= "table" then
        return nil
    end
    return packed
end

local function IsSecret(value)
    local fn = rawget(_G, "issecretvalue")
    if type(fn) == "function" then
        local ok, secret = pcall(fn, value)
        if ok and secret == true then
            return true
        end
    end
    return false
end

local function CallBool(fn, ...)
    if type(fn) ~= "function" then
        return false
    end
    local ok, value = pcall(fn, ...)
    if not ok or IsSecret(value) then
        return false
    end
    return value == true
end

local function ReadNumber(value)
    if IsSecret(value) then
        return nil
    end
    if type(value) == "number" and value == value then
        return value
    end
    if type(value) == "string" then
        return tonumber(value)
    end
    return nil
end

local function ReadText(value)
    if IsSecret(value) then
        return nil
    end
    if type(value) == "string" then
        return value
    end
    return nil
end

local function TrimText(text)
    if type(text) ~= "string" then
        return nil
    end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then
        return nil
    end
    return text
end

local function NormalizeName(text)
    if type(text) ~= "string" then
        return ""
    end
    return string.lower((text:gsub("^%s+", ""):gsub("%s+$", "")))
end

local function CopyTable(value)
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    for key, item in pairs(value) do
        out[key] = CopyTable(item)
    end
    return out
end

local function GetModule()
    local api = rawget(_G, "WarbandMateAPI")
    if type(api) == "table" and type(api.GetModule) == "function" then
        local ok, module = pcall(api.GetModule, api, "dungeon")
        if ok and type(module) == "table" then
            return module
        end
    end
    return nil
end

function Tracker:GetModule()
    return GetModule()
end

local function EnsureStore(module)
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
    local store = db.data.tracker
    if type(store) ~= "table" then
        store = {}
        db.data.tracker = store
    end
    if type(store.characters) ~= "table" then store.characters = {} end
    if type(store.favorites) ~= "table" then store.favorites = {} end
    if type(store.currencyVisibility) ~= "table" then store.currencyVisibility = {} end
    if type(store.history) ~= "table" then store.history = {} end
    if type(store.questTitles) ~= "table" then store.questTitles = {} end
    if type(store.historyGeneration) ~= "number" then store.historyGeneration = 0 end
    return store
end

function Tracker:GetStore()
    return EnsureStore(GetModule())
end

local function CurrentCharacterMeta()
    local name, realm
    if type(UnitFullName) == "function" then
        local ok, unitName, unitRealm = pcall(UnitFullName, "player")
        if ok then
            name = ReadText(unitName)
            realm = ReadText(unitRealm)
        end
    end
    if not name or name == "" then
        name = (type(UnitName) == "function" and UnitName("player")) or "Unknown"
    end
    if not realm or realm == "" then
        realm = (type(GetRealmName) == "function" and GetRealmName()) or ""
    end
    local key
    local api = rawget(_G, "WarbandMateAPI")
    if type(api) == "table" and type(api.GetCurrentCharacterKey) == "function" then
        local ok, value = pcall(api.GetCurrentCharacterKey, api)
        if ok and type(value) == "string" and value ~= "" then
            key = value
        end
    end
    if not key or key == "" then
        key = tostring(name) .. "-" .. tostring(realm)
    end
    local classDisplay, classToken
    if type(UnitClass) == "function" then
        local ok, localized, token = pcall(UnitClass, "player")
        if ok then
            classDisplay = localized
            classToken = token
        end
    end
    local level = 0
    if type(UnitLevel) == "function" then
        local ok, value = pcall(UnitLevel, "player")
        if ok then
            level = tonumber(value) or 0
        end
    end
    local faction
    if type(UnitFactionGroup) == "function" then
        local ok, value = pcall(UnitFactionGroup, "player")
        if ok then
            faction = value
        end
    end
    return {
        key = key,
        name = name,
        realm = realm,
        level = level,
        classToken = classToken,
        className = classDisplay or "",
        faction = faction or "",
    }
end

local function EnsureSnapshot(store, meta, now)
    local snapshot = store.characters[meta.key]
    if type(snapshot) ~= "table" then
        snapshot = {}
        store.characters[meta.key] = snapshot
    end
    snapshot.key = meta.key
    snapshot.name = meta.name
    snapshot.realm = meta.realm
    snapshot.level = meta.level
    snapshot.classToken = meta.classToken
    snapshot.className = meta.className
    snapshot.faction = meta.faction
    snapshot.lastSeen = now or time()
    return snapshot
end

local function IsQuestDone(questID)
    questID = tonumber(questID)
    if not questID then
        return false
    end
    local cql = rawget(_G, "C_QuestLog")
    if type(cql) == "table" then
        if type(cql.IsQuestFlaggedCompleted) == "function" then
            local ok, value = pcall(cql.IsQuestFlaggedCompleted, questID)
            if ok then
                return value == true
            end
        end
        if type(cql.IsQuestFlaggedCompletedOnAccount) == "function" then
            local ok, value = pcall(cql.IsQuestFlaggedCompletedOnAccount, questID)
            if ok and value == true then
                return true
            end
        end
    end
    if type(IsQuestFlaggedCompleted) == "function" then
        local ok, value = pcall(IsQuestFlaggedCompleted, questID)
        if ok then
            return value == true
        end
    end
    return false
end

local function RawQuestTitle(questID)
    questID = tonumber(questID)
    if not questID then
        return nil
    end
    local cql = rawget(_G, "C_QuestLog")
    if type(cql) == "table" and type(cql.GetTitleForQuestID) == "function" then
        local ok, value = pcall(cql.GetTitleForQuestID, questID)
        if ok then
            local title = TrimText(value)
            if title then
                return title
            end
        end
    end
    if type(GetQuestInfo) == "function" then
        local results = PackCall(GetQuestInfo, questID)
        if results then
            local title = TrimText(ReadText(results[1]))
            if title then
                return title
            end
        end
    end
    return nil
end

function Tracker:QuestName(questID, def, fallbackFmt)
    questID = tonumber(questID)
    if not questID then
        return ""
    end
    local store = self:GetStore()
    if store and type(store.questTitles[questID]) == "string" and store.questTitles[questID] ~= "" then
        return store.questTitles[questID]
    end
    local title = RawQuestTitle(questID)
    if title then
        if store then
            store.questTitles[questID] = title
        end
        return title
    end
    if type(def) == "table" then
        local localized = isZh and def.zh or def.en
        if type(localized) == "string" and localized ~= "" then
            return localized
        end
        if type(def.en) == "string" and def.en ~= "" then
            return def.en
        end
    end
    return string.format(fallbackFmt or L.WM_DG_TRACKER_QUEST_FALLBACK_FMT, questID)
end

function Tracker:FormatRemaining(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    if seconds <= 0 then
        return "0"
    end
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    if days > 0 then
        return string.format(L.WM_DG_TRACKER_DURATION_DH_FMT, days, hours)
    elseif hours > 0 then
        return string.format(L.WM_DG_TRACKER_DURATION_HM_FMT, hours, minutes)
    elseif minutes > 0 then
        return string.format(L.WM_DG_TRACKER_DURATION_M_FMT, minutes)
    end
    return string.format(L.WM_DG_TRACKER_DURATION_S_FMT, seconds)
end

local function GetHostUI()
    local api = rawget(_G, "WarbandMateAPI")
    if type(api) == "table" and type(api.GetUI) == "function" then
        local ok, ui = pcall(api.GetUI, api)
        if ok and type(ui) == "table" then
            return ui
        end
    end
    return nil
end

local MYTHIC_PLUS_VAULT_ACTIVITY_TYPE = 1
local MYTHIC_PLUS_MAX_MAPS = 24
local MYTHIC_PLUS_MAX_VAULT_ACTIVITIES = 12

local function FormatRunTime(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    if seconds <= 0 then
        return "·"
    end
    local minutes = math.floor(seconds / 60)
    local secs = seconds % 60
    return string.format("%d:%02d", minutes, secs)
end

function Tracker:FormatRunTime(seconds)
    return FormatRunTime(seconds)
end

local function ResolveChallengeMap(challengeApi, mapID)
    mapID = ReadNumber(mapID)
    if not mapID or mapID <= 0 then
        return nil
    end
    local info = { mapID = mapID }
    if type(challengeApi) == "table" and type(challengeApi.GetMapUIInfo) == "function" then
        local result = PackCall(challengeApi.GetMapUIInfo, mapID)
        if result then
            info.name = TrimText(ReadText(result[1]))
            info.timeLimit = ReadNumber(result[3])
            if result[4] ~= nil then
                info.icon = ReadNumber(result[4]) or ReadText(result[4])
            end
            info.mapID = ReadNumber(result[2]) or mapID
        end
    end
    return info
end

local function MythicMapName(entry, mapID)
    if type(entry) == "table" and type(entry.name) == "string" and entry.name ~= "" then
        return entry.name
    end
    local id = tonumber(entry and entry.mapID) or tonumber(mapID) or 0
    return string.format(L.WM_DG_TRACKER_MAP_FALLBACK_FMT, id)
end

local function MythicBestList(mp)
    local list = {}
    if type(mp) ~= "table" or type(mp.bests) ~= "table" then
        return list
    end
    for _, best in pairs(mp.bests) do
        if type(best) == "table" and (tonumber(best.level) or 0) > 0 then
            list[#list + 1] = best
        end
    end
    table.sort(list, function(a, b)
        local la, lb = tonumber(a.level) or 0, tonumber(b.level) or 0
        if la ~= lb then
            return la > lb
        end
        local da, db = tonumber(a.duration) or 0, tonumber(b.duration) or 0
        if da ~= db then
            return da < db
        end
        return MythicMapName(a) < MythicMapName(b)
    end)
    return list
end

local function MythicWeeklyActive(mp, now)
    if type(mp) ~= "table" then
        return false
    end
    local reset = tonumber(mp.weeklyResetAt)
    if reset and reset > 0 and now and now >= reset then
        return false
    end
    return true
end

local function MythicVaultStats(mp)
    local activities = {}
    if type(mp) == "table" and type(mp.vault) == "table"
        and type(mp.vault.activities) == "table" then
        for _, activity in ipairs(mp.vault.activities) do
            if type(activity) == "table" then
                activities[#activities + 1] = activity
            end
        end
    end
    table.sort(activities, function(a, b)
        return (tonumber(a.index) or 0) < (tonumber(b.index) or 0)
    end)
    local unlocked = 0
    for _, activity in ipairs(activities) do
        local progress = tonumber(activity.progress) or 0
        local threshold = tonumber(activity.threshold) or 0
        if threshold > 0 and progress >= threshold then
            unlocked = unlocked + 1
        end
    end
    return {
        activities = activities,
        unlocked = unlocked,
        total = #activities,
        available = type(mp) == "table" and type(mp.vault) == "table"
            and mp.vault.available == true,
    }
end

function Tracker:FormatMoney(copper)
    local ui = GetHostUI()
    if ui and type(ui.FormatMoney) == "function" then
        local ok, text = pcall(ui.FormatMoney, ui, copper)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    return tostring(math.floor(tonumber(copper) or 0))
end

function Tracker:FormatNumber(value)
    value = tonumber(value) or 0
    local ui = GetHostUI()
    if ui and type(ui.FormatNumber) == "function" then
        local ok, text = pcall(ui.FormatNumber, ui, value, { raw = true })
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    return tostring(math.floor(value))
end

function Tracker:GetOption(name, default)
    local module = GetModule()
    local values = module and module.settings and module.settings.values
    local key = OPTION_KEYS[name]
    if type(values) == "table" and key and values[key] ~= nil then
        return values[key] == true
    end
    return default and true or false
end

function Tracker:SetOption(name, value)
    local module = GetModule()
    local key = OPTION_KEYS[name]
    if type(module) ~= "table" or not key then
        return false
    end
    module.settings = module.settings or {}
    module.settings.values = module.settings.values or {}
    module.settings.values[key] = value and true or false
    return true
end

local function IsLfrLockout(entry)
    if type(entry) ~= "table" then
        return false
    end
    if tonumber(entry.difficultyId) == 17 then
        return true
    end
    local name = string.lower(tostring(entry.difficultyName or ""))
    return name:find("lfr", 1, true) ~= nil
        or name:find("looking for raid", 1, true) ~= nil
        or name:find("随机", 1, true) ~= nil
end

local function ReadHolidayBosses()
    local out = {}
    local countResult = PackCall(_G.GetNumRandomDungeons)
    local count = countResult and tonumber(countResult[1]) or 0
    for index = 1, math.min(count, 100) do
        local randomResult = PackCall(_G.GetLFGRandomDungeonInfo, index)
        local lfdID = randomResult and tonumber(randomResult[1]) or nil
        local randomName = randomResult and ReadText(randomResult[2]) or nil
        if lfdID and lfdID > 0 then
            local info = PackCall(_G.GetLFGDungeonInfo, lfdID)
            if info and info[15] == true then
                local reward = PackCall(_G.GetLFGDungeonRewards, lfdID) or {}
                local name = TrimText(ReadText(info[1])) or TrimText(randomName)
                    or string.format(L.WM_DG_TRACKER_QUEST_FALLBACK_FMT, lfdID)
                out[#out + 1] = {
                    id = lfdID,
                    name = name,
                    done = reward[1] == true,
                    money = tonumber(reward[2]) or 0,
                }
            end
        end
    end
    return out
end

function Tracker:RecordLockouts()
    local module = GetModule()
    local store = EnsureStore(module)
    if not store then
        return nil
    end
    local now = time()
    local snapshot = EnsureSnapshot(store, CurrentCharacterMeta(), now)
    local saved = (Dungeon.GetSavedLockouts and Dungeon:GetSavedLockouts()) or {}
    local active = {}
    local activeBaseKeys = {}
    for _, entry in ipairs(saved) do
        if type(entry) == "table" and entry.locked then
            local baseKey = NormalizeName(entry.name) .. "|" .. tostring(entry.difficultyId or "?")
            local key = baseKey .. "|" .. tostring(entry.lockoutId or "")
            if active[key] then
                key = baseKey .. "|" .. tostring(entry.lockoutId or "?") .. "|" .. tostring(entry.instanceId or "")
            end
            local record = CopyTable(entry)
            record.baseKey = baseKey
            record.key = key
            record.seenAt = now
            record.expiresAt = now + math.max(0, tonumber(entry.reset) or 0)
            record.expired = false
            active[key] = record
            activeBaseKeys[baseKey] = true
        end
    end
    local expired = {}
    for key, old in pairs(snapshot.expiredLockouts or {}) do
        if type(old) == "table" and old.expiredAt and now - old.expiredAt <= 30 * 86400
            and not active[key] and not activeBaseKeys[old.baseKey or ""] then
            expired[key] = old
        end
    end
    for key, old in pairs(snapshot.lockouts or {}) do
        if type(old) == "table" and old.locked and not active[key] then
            local baseKey = old.baseKey
                or (NormalizeName(old.name) .. "|" .. tostring(old.difficultyId or "?"))
            if not activeBaseKeys[baseKey] then
                local record = CopyTable(old)
                record.baseKey = baseKey
                record.expired = true
                record.expiredAt = old.expiresAt or now
                record.expiresAt = nil
                expired[key] = record
            end
        end
    end
    snapshot.lockouts = active
    snapshot.expiredLockouts = expired
    return snapshot
end

function Tracker:RecordCurrencies()
    local module = GetModule()
    local store = EnsureStore(module)
    if not store then
        return nil
    end
    local now = time()
    local snapshot = EnsureSnapshot(store, CurrentCharacterMeta(), now)
    local moneyResult = PackCall(_G.GetMoney)
    if moneyResult and tonumber(moneyResult[1]) then
        snapshot.money = math.floor(tonumber(moneyResult[1]) or 0)
    else
        snapshot.money = snapshot.money or 0
    end
    local currencies = {}
    local cci = rawget(_G, "C_CurrencyInfo")
    local ci = rawget(_G, "C_Item")
    for _, def in ipairs(Data.currencies or {}) do
        if def.kind == "currency" and def.id then
            local info
            if type(cci) == "table" and type(cci.GetCurrencyInfo) == "function" then
                local ok, value = pcall(cci.GetCurrencyInfo, def.id)
                if ok and type(value) == "table" then
                    info = value
                end
            end
            if info then
                local amount = ReadNumber(info.quantity) or 0
                local discovered = info.discovered
                if discovered == nil then
                    discovered = amount > 0 or (tonumber(info.maxQuantity) or 0) > 0
                        or info.iconFileID ~= nil
                end
                if discovered then
                    currencies[def.key] = {
                        amount = amount,
                        weeklyEarned = ReadNumber(info.quantityEarnedThisWeek) or 0,
                        weeklyMax = ReadNumber(info.maxWeeklyQuantity) or 0,
                        totalMax = ReadNumber(info.maxQuantity) or 0,
                        totalEarned = ReadNumber(info.totalEarned) or 0,
                        icon = ReadNumber(info.iconFileID),
                        name = TrimText(ReadText(info.name)),
                    }
                end
            end
        elseif def.kind == "item" and def.id then
            local amount = 0
            if type(ci) == "table" and type(ci.GetItemCount) == "function" then
                local ok, value = pcall(ci.GetItemCount, def.id)
                if ok then
                    amount = tonumber(value) or 0
                end
            elseif type(GetItemCount) == "function" then
                local ok, value = pcall(GetItemCount, def.id)
                if ok then
                    amount = tonumber(value) or 0
                end
            end
            currencies[def.key] = { amount = amount }
        end
    end
    snapshot.currencies = currencies
    return snapshot
end

function Tracker:RecordMythicPlus()
    local module = GetModule()
    local store = EnsureStore(module)
    if not store then
        return nil
    end
    local now = time()
    local snapshot = EnsureSnapshot(store, CurrentCharacterMeta(), now)
    local mp = rawget(_G, "C_MythicPlus")
    local challenge = rawget(_G, "C_ChallengeMode")
    local data = {
        capturedAt = now,
        weeklyResetAt = snapshot.weeklyResetAt,
        bests = {},
    }

    if type(mp) == "table" then
        local mapID
        if type(mp.GetOwnedKeystoneChallengeMapID) == "function" then
            local result = PackCall(mp.GetOwnedKeystoneChallengeMapID)
            mapID = result and ReadNumber(result[1]) or nil
        end
        local keystoneLevel
        if type(mp.GetOwnedKeystoneLevel) == "function" then
            local result = PackCall(mp.GetOwnedKeystoneLevel)
            keystoneLevel = result and ReadNumber(result[1]) or nil
        end
        if mapID and mapID > 0 and keystoneLevel and keystoneLevel > 0 then
            local info = ResolveChallengeMap(challenge, mapID)
            data.keystone = {
                mapID = mapID,
                level = math.floor(keystoneLevel),
                name = info and info.name or nil,
                icon = info and info.icon or nil,
                timeLimit = info and info.timeLimit or nil,
            }
        end

        if type(mp.GetWeeklyBestForMap) == "function" then
            local mapIDs = {}
            local seen = {}
            if type(challenge) == "table" and type(challenge.GetMapTable) == "function" then
                local result = PackCall(challenge.GetMapTable)
                local rawMaps = result and result[1] or nil
                if type(rawMaps) == "table" then
                    for _, rawID in ipairs(rawMaps) do
                        local id = ReadNumber(rawID)
                        if id and id > 0 and not seen[id] and #mapIDs < MYTHIC_PLUS_MAX_MAPS then
                            seen[id] = true
                            mapIDs[#mapIDs + 1] = id
                        end
                    end
                end
            end
            for _, id in ipairs(mapIDs) do
                local best = PackCall(mp.GetWeeklyBestForMap, id)
                if best then
                    local duration = ReadNumber(best[1]) or 0
                    local level = ReadNumber(best[2]) or 0
                    local score = ReadNumber(best[6]) or 0
                    if level > 0 then
                        local info = ResolveChallengeMap(challenge, id)
                        data.bests[id] = {
                            mapID = id,
                            level = math.floor(level),
                            duration = math.max(0, math.floor(duration)),
                            score = score > 0 and score or nil,
                            name = info and info.name or nil,
                            icon = info and info.icon or nil,
                            timeLimit = info and info.timeLimit or nil,
                        }
                    end
                end
            end
        end
    end

    local rewardsApi = rawget(_G, "C_WeeklyRewards")
    if type(rewardsApi) == "table" and type(rewardsApi.GetActivities) == "function" then
        local activityType = MYTHIC_PLUS_VAULT_ACTIVITY_TYPE
        local enum = rawget(_G, "Enum")
        if type(enum) == "table" and type(enum.WeeklyRewardChestThresholdType) == "table"
            and enum.WeeklyRewardChestThresholdType.Activities ~= nil then
            activityType = enum.WeeklyRewardChestThresholdType.Activities
        end
        local result = PackCall(rewardsApi.GetActivities, activityType)
        local rawActivities = result and result[1] or nil
        local activities = {}
        if type(rawActivities) == "table" then
            for index, activity in ipairs(rawActivities) do
                if type(activity) == "table" then
                    local threshold = ReadNumber(activity.threshold)
                    local progress = ReadNumber(activity.progress)
                    if threshold ~= nil or progress ~= nil then
                        activities[#activities + 1] = {
                            index = math.floor(ReadNumber(activity.index) or index),
                            threshold = math.max(0, math.floor(threshold or 0)),
                            progress = math.max(0, math.floor(progress or 0)),
                            level = math.max(0, math.floor(ReadNumber(activity.level) or 0)),
                            activityTierID = ReadNumber(activity.activityTierID),
                        }
                    end
                end
                if #activities >= MYTHIC_PLUS_MAX_VAULT_ACTIVITIES then
                    break
                end
            end
        end
        table.sort(activities, function(a, b)
            return (tonumber(a.index) or 0) < (tonumber(b.index) or 0)
        end)
        local available = false
        if type(rewardsApi.HasAvailableRewards) == "function" then
            available = CallBool(rewardsApi.HasAvailableRewards)
        end
        data.vault = {
            available = available,
            activities = activities,
        }
    end

    snapshot.mythicPlus = data
    return snapshot
end

function Tracker:RecordQuests()
    local module = GetModule()
    local store = EnsureStore(module)
    if not store then
        return nil
    end
    local now = time()
    local snapshot = EnsureSnapshot(store, CurrentCharacterMeta(), now)
    local quests = {}
    for _, questID in ipairs(ALL_QUEST_IDS) do
        quests[questID] = IsQuestDone(questID)
    end
    snapshot.quests = quests
    local dailyReset = PackCall(_G.GetQuestResetTime)
    if dailyReset then
        local seconds = tonumber(dailyReset[1])
        if seconds and seconds > 0 and seconds <= 86430 then
            snapshot.dailyResetAt = now + seconds
        end
    end
    local calendar = rawget(_G, "C_DateAndTime")
    if type(calendar) == "table" and type(calendar.GetSecondsUntilWeeklyReset) == "function" then
        local weeklyReset = PackCall(calendar.GetSecondsUntilWeeklyReset)
        local seconds = weeklyReset and tonumber(weeklyReset[1]) or nil
        if seconds and seconds > 0 then
            snapshot.weeklyResetAt = now + seconds
        end
    end
    local monthKey = os.date("%Y-%m")
    local darkmoon = {}
    for questID, info in pairs(snapshot.darkmoon or {}) do
        if type(info) == "table" and info.month == monthKey then
            darkmoon[questID] = info
        end
    end
    snapshot.darkmoon = darkmoon
    snapshot.holidayBosses = ReadHolidayBosses()
    return snapshot
end

function Tracker:RecordCooldowns()
    local module = GetModule()
    local store = EnsureStore(module)
    if not store then
        return nil
    end
    local now = time()
    local snapshot = EnsureSnapshot(store, CurrentCharacterMeta(), now)
    local cooldowns = {}
    local cts = rawget(_G, "C_TradeSkillUI")
    local ci = rawget(_G, "C_Item")
    for _, def in ipairs(Data.cooldowns or {}) do
        local spellID = def.spell
        local seconds = 0
        if type(cts) == "table" and type(cts.GetRecipeCooldown) == "function" then
            local result = PackCall(cts.GetRecipeCooldown, spellID)
            if result then
                seconds = tonumber(result[1]) or 0
            end
        end
        if seconds <= 0 and type(_G.GetTradeSkillCooldown) == "function" then
            local ok, value = pcall(_G.GetTradeSkillCooldown, spellID)
            if ok then
                seconds = tonumber(value) or 0
            end
        end
        if seconds > 0 then
            cooldowns[spellID] = { expiresAt = now + seconds }
        end
        if def.item and type(ci) == "table" and type(ci.GetItemCooldown) == "function" then
            local result = PackCall(ci.GetItemCooldown, def.item)
            if result then
                local start = tonumber(result[1]) or 0
                local duration = tonumber(result[2]) or 0
                local expiresAt = start + duration
                if expiresAt > now then
                    cooldowns[spellID] = { expiresAt = expiresAt }
                end
            end
        end
    end
    snapshot.cooldowns = cooldowns
    return snapshot
end

function Tracker:RecordCurrent()
    if self._recording then
        return nil
    end
    self._recording = true
    self:RecordLockouts()
    self:RecordCurrencies()
    self:RecordQuests()
    self:RecordMythicPlus()
    self:RecordCooldowns()
    local module = GetModule()
    local store = EnsureStore(module)
    self._recording = false
    if not store then
        return nil
    end
    local snapshot = EnsureSnapshot(store, CurrentCharacterMeta(), time())
    return snapshot
end

function Tracker:PruneHistory(now)
    local store = self:GetStore()
    if not store then
        return {}
    end
    now = now or time()
    local entries = {}
    local live = 0
    for key, entry in pairs(store.history) do
        if type(entry) ~= "table" or not entry.last then
            store.history[key] = nil
        elseif now > entry.last + 3600 or entry.last > now + 3600 then
            store.history[key] = nil
        else
            live = live + 1
            entries[#entries + 1] = {
                key = key,
                desc = entry.desc or key,
                first = entry.first or entry.last,
                last = entry.last,
                remaining = entry.last + 3600 - now,
            }
        end
    end
    table.sort(entries, function(a, b)
        if a.remaining ~= b.remaining then
            return a.remaining < b.remaining
        end
        return tostring(a.key) < tostring(b.key)
    end)
    return entries, live
end

function Tracker:UpdateHistory(force)
    local module = GetModule()
    local store = EnsureStore(module)
    if not store then
        return nil
    end
    local now = time()
    local meta = CurrentCharacterMeta()
    local info = PackCall(GetInstanceInfo)
    local instName = info and TrimText(ReadText(info[1])) or nil
    local instType = info and ReadText(info[2]) or "none"
    local diff = info and ReadNumber(info[3]) or 0
    local diffName = info and ReadText(info[4]) or ""
    local inInstance = instName and instType and instType ~= "none"
        and instType ~= "pvp" and instType ~= "arena"
    if inInstance and diff == 208 then
        inInstance = false -- delves are not counted by the account instance limit
    end
    if inInstance then
        local inLfg = CallBool(_G.IsInLFGDungeon) or CallBool(_G.IsInScenarioGroup)
        if inLfg and diff ~= 19 and diff ~= 17 then
            inInstance = false
        end
    end
    if inInstance and type(C_Garrison) == "table"
        and type(C_Garrison.IsOnGarrisonMap) == "function"
        and CallBool(C_Garrison.IsOnGarrisonMap) then
        inInstance = false
    end
    if inInstance and type(C_Housing) == "table"
        and type(C_Housing.IsOnNeighborhoodMap) == "function"
        and CallBool(C_Housing.IsOnNeighborhoodMap) then
        inInstance = false
    end
    self.runtime = self.runtime or {}
    if inInstance then
        local activeKey = self.runtime.activeHistoryKey
        local entry = activeKey and store.history[activeKey] or nil
        if not entry then
            local generation = (tonumber(store.historyGeneration) or 0) + 1
            store.historyGeneration = generation
            activeKey = string.format("%s:%s:%s:%s:%d",
                meta.key, instName, tostring(instType), tostring(diff), generation)
            local desc = tostring(meta.name or meta.key)
            if instName and instName ~= "" then
                desc = desc .. " - " .. instName
            end
            if diffName and diffName ~= "" then
                desc = desc .. " - " .. diffName
            end
            entry = { desc = desc, first = now, last = now, characterKey = meta.key }
            store.history[activeKey] = entry
            self.runtime.activeHistoryKey = activeKey
        else
            entry.last = now
        end
    else
        self.runtime.activeHistoryKey = nil
    end
    self:PruneHistory(now)
    return self:GetHistoryState()
end

function Tracker:GetHistoryState()
    local now = time()
    local entries, live = self:PruneHistory(now)
    local oldest = entries[1] and entries[1].remaining or 0
    return {
        limit = 10,
        count = live or 0,
        oldestRemaining = oldest,
        entries = entries,
    }
end

function Tracker:RecordTurnedInQuest(questID, forcedTitle)
    questID = tonumber(questID)
    if not questID then
        return false
    end
    if CallBool(_G.QuestIsDaily, questID) or CallBool(_G.QuestIsWeekly, questID) then
        return false
    end
    local title = TrimText(forcedTitle) or RawQuestTitle(questID)
    local lower = string.lower(tostring(title or ""))
    local isDarkmoon = lower:find("darkmoon", 1, true) ~= nil
        or lower:find("暗月", 1, true) ~= nil
    if not isDarkmoon then
        local cql = rawget(_G, "C_QuestLog")
        if type(cql) == "table" and type(cql.GetQuestRewardCurrencies) == "function" then
            local rewards = PackCall(cql.GetQuestRewardCurrencies, questID)
            if rewards then
                for index = 1, rewards.n or #rewards do
                    local reward = rewards[index]
                    if type(reward) == "table" and tonumber(reward.currencyID) == 515 then
                        isDarkmoon = true
                        break
                    end
                end
            end
        end
    end
    if not isDarkmoon then
        return false
    end
    local module = GetModule()
    local store = EnsureStore(module)
    if not store then
        return false
    end
    local snapshot = EnsureSnapshot(store, CurrentCharacterMeta(), time())
    snapshot.darkmoon = snapshot.darkmoon or {}
    snapshot.darkmoon[questID] = {
        name = title or string.format(L.WM_DG_TRACKER_QUEST_FALLBACK_FMT, questID),
        time = time(),
        month = os.date("%Y-%m"),
    }
    if store.questTitles and title then
        store.questTitles[questID] = title
    end
    return true
end

function Tracker:SetLastBoss(name)
    name = TrimText(name)
    if name then
        self.runtime = self.runtime or {}
        self.runtime.lastBoss = name
    end
end

function Tracker:RecordBonusRoll(rewardType, rewardLink, rewardQuantity, rewardSpecID, currencyID, forcedBoss)
    local module = GetModule()
    local store = EnsureStore(module)
    if not store then
        return false
    end
    local now = time()
    local snapshot = EnsureSnapshot(store, CurrentCharacterMeta(), now)
    local boss = TrimText(forcedBoss) or (self.runtime and self.runtime.lastBoss)
    if not boss then
        local subZone = PackCall(_G.GetSubZoneText)
        boss = subZone and TrimText(ReadText(subZone[1])) or nil
    end
    if not boss then
        local zone = PackCall(_G.GetRealZoneText)
        boss = zone and TrimText(ReadText(zone[1])) or nil
    end
    boss = boss or L.WM_DG_TRACKER_BONUS_ROLL_FALLBACK
    local reward
    if rewardType == "item" then
        reward = TrimText(ReadText(rewardLink)) or L.WM_DG_TRACKER_BONUS_RESULT_ITEM
    elseif rewardType == "money" then
        reward = string.format(L.WM_DG_TRACKER_BONUS_MONEY_FMT, self:FormatMoney(rewardQuantity or 0))
    elseif rewardType == "currency" then
        reward = string.format(L.WM_DG_TRACKER_BONUS_CURRENCY_FMT, tonumber(currencyID) or 0)
    else
        reward = L.WM_DG_TRACKER_BONUS_RESULT_ITEM
    end
    local rolls = snapshot.bonusRolls or {}
    table.insert(rolls, 1, {
        time = now,
        boss = boss,
        reward = reward,
        rewardType = rewardType,
        currencyID = tonumber(currencyID),
        rewardLink = rewardLink,
    })
    for index = #rolls, 11, -1 do
        rolls[index] = nil
    end
    snapshot.bonusRolls = rolls
    self.runtime = self.runtime or {}
    self.runtime.lastBonusRollAt = now
    return true
end

function Tracker:Activate(ctx)
    self.active = true
    self.ctx = ctx
    self.runtime = self.runtime or {}
    self:RecordCurrent()
    self:UpdateHistory(true)
    if type(ctx) == "table" and type(ctx.RegisterEvent) == "function" then
        ctx:RegisterEvent("PLAYER_ENTERING_WORLD", function()
            if not Tracker.active then return end
            Tracker:RecordLockouts()
            Tracker:RecordCurrencies()
            Tracker:RecordMythicPlus()
            Tracker:UpdateHistory()
        end)
        ctx:RegisterEvent("WEEKLY_REWARDS_UPDATE", function()
            if not Tracker.active then return end
            Tracker:RecordMythicPlus()
        end)
        ctx:RegisterEvent("CHALLENGE_MODE_COMPLETED", function()
            if not Tracker.active then return end
            Tracker:RecordMythicPlus()
        end)
        ctx:RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
            if not Tracker.active then return end
            Tracker:UpdateHistory()
        end)
        ctx:RegisterEvent("PLAYER_LOGIN", function()
            if not Tracker.active then return end
            Tracker:RecordCurrent()
            Tracker:UpdateHistory()
        end)
        ctx:RegisterEvent("PLAYER_LEVEL_UP", function()
            if not Tracker.active then return end
            Tracker:RecordCurrent()
        end)
        ctx:RegisterEvent("PLAYER_MONEY", function()
            if not Tracker.active then return end
            Tracker:RecordCurrencies()
        end)
        ctx:RegisterEvent("CURRENCY_DISPLAY_UPDATE", function()
            if not Tracker.active then return end
            Tracker:RecordCurrencies()
        end)
        ctx:RegisterEvent("BAG_UPDATE_DELAYED", function()
            if not Tracker.active then return end
            Tracker:RecordCurrencies()
        end)
        ctx:RegisterEvent("QUEST_TURNED_IN", function(_, questID)
            if not Tracker.active then return end
            Tracker:RecordTurnedInQuest(questID)
            Tracker:RecordQuests()
        end)
        ctx:RegisterEvent("UPDATE_INSTANCE_INFO", function()
            if not Tracker.active then return end
            Tracker:RecordLockouts()
        end)
        ctx:RegisterEvent("ENCOUNTER_END", function(_, encounterID, name)
            if not Tracker.active then return end
            Tracker:SetLastBoss(name)
            Tracker:RecordLockouts()
        end)
        ctx:RegisterEvent("BONUS_ROLL_RESULT", function(_, rewardType, rewardLink, rewardQuantity, rewardSpecID, _, _, bonusCurrencyID)
            if not Tracker.active then return end
            Tracker:RecordBonusRoll(rewardType, rewardLink, rewardQuantity, rewardSpecID, bonusCurrencyID)
        end)
    end
end

function Tracker:Deactivate(ctx)
    if self.ctx == ctx or ctx == nil then
        self.ctx = nil
    end
    self.active = false
end

function Tracker:GetCharacters()
    local store = self:GetStore()
    if not store then
        return {}
    end
    local currentKey = CurrentCharacterMeta().key
    local list = {}
    for key, snapshot in pairs(store.characters) do
        if type(snapshot) == "table" then
            local copy = CopyTable(snapshot)
            copy.isCurrent = key == currentKey
            list[#list + 1] = copy
        end
    end
    table.sort(list, function(a, b)
        if a.isCurrent ~= b.isCurrent then
            return a.isCurrent == true
        end
        local as = tonumber(a.lastSeen) or 0
        local bs = tonumber(b.lastSeen) or 0
        if as ~= bs then
            return as > bs
        end
        return tostring(a.name or a.key or "") < tostring(b.name or b.key or "")
    end)
    return list
end

function Tracker:CharacterName(snapshot, withRealm)
    if type(snapshot) ~= "table" then
        return ""
    end
    local name = tostring(snapshot.name or snapshot.key or "?")
    local realm = tostring(snapshot.realm or "")
    if withRealm and realm ~= "" then
        return string.format(L.WM_DG_TRACKER_CHAR_HEADER_FMT, name, realm)
    end
    return name
end

local function CharacterWithMeta(snapshot)
    local name = Tracker:CharacterName(snapshot, true)
    if type(snapshot) == "table" and snapshot.isCurrent then
        name = name .. L.WM_DG_TRACKER_CURRENT_TAG
    end
    if type(snapshot) == "table" and (tonumber(snapshot.level) or 0) > 0 then
        local className = tostring(snapshot.className or "")
        if className ~= "" then
            name = name .. " · " .. string.format(L.WM_DG_TRACKER_LEVEL_CLASS_FMT,
                math.floor(tonumber(snapshot.level) or 0), className)
        end
    end
    return name
end

function Tracker:SummarizeChars(chars, getText, maxCount)
    maxCount = maxCount or 4
    local parts = {}
    local total = 0
    for _, char in ipairs(chars) do
        local text = getText(char)
        if text ~= nil and text ~= "" then
            total = total + 1
            if total <= maxCount then
                parts[#parts + 1] = string.format(L.WM_DG_TRACKER_WEEKLY_VALUE_FMT,
                    Tracker:CharacterName(char, false), text)
            end
        end
    end
    if total > maxCount then
        parts[#parts + 1] = string.format("+%d", total - maxCount)
    end
    if #parts == 0 then
        return L.WM_DG_TRACKER_NO_CHAR_DATA
    end
    return table.concat(parts, " · ")
end

function Tracker:GetCurrencyName(def)
    if type(def) ~= "table" then
        return ""
    end
    if def.kind == "currency" and def.id then
        local cci = rawget(_G, "C_CurrencyInfo")
        if type(cci) == "table" and type(cci.GetCurrencyInfo) == "function" then
            local ok, info = pcall(cci.GetCurrencyInfo, def.id)
            if ok and type(info) == "table" then
                local name = TrimText(ReadText(info.name))
                if name then
                    return name
                end
            end
        end
    elseif def.kind == "item" and def.id then
        local ci = rawget(_G, "C_Item")
        local name
        if type(ci) == "table" and type(ci.GetItemNameByID) == "function" then
            local results = PackCall(ci.GetItemNameByID, def.id)
            if results then
                name = TrimText(ReadText(results[1]))
            end
        end
        if not name and type(GetItemInfo) == "function" then
            local results = PackCall(GetItemInfo, def.id)
            if results then
                name = TrimText(ReadText(results[1]))
            end
        end
        if name then
            return name
        end
    end
    local localized = isZh and def.zh or def.en
    return (type(localized) == "string" and localized ~= "") and localized or tostring(def.key or "")
end

function Tracker:IsCurrencyVisible(def)
    local key = type(def) == "table" and def.key or tostring(def or "")
    local store = self:GetStore()
    local visibility = store and store.currencyVisibility or nil
    if type(visibility) == "table" and visibility[key] ~= nil then
        return visibility[key] == true
    end
    if type(def) == "table" then
        return def.default ~= false
    end
    local dataDef = Data.CurrencyDef(key)
    return dataDef and dataDef.default ~= false or false
end

function Tracker:SetCurrencyVisible(key, visible)
    local module = GetModule()
    local store = EnsureStore(module)
    if not store then
        return false
    end
    store.currencyVisibility[key] = visible and true or false
    return true
end

function Tracker:GetCurrencyDisplayValue(snapshot, def)
    if type(snapshot) ~= "table" or type(def) ~= "table" then
        return nil
    end
    if def.kind == "money" then
        return {
            amount = tonumber(snapshot.money) or 0,
            text = self:FormatMoney(snapshot.money or 0),
            weekly = nil,
        }
    end
    local data = snapshot.currencies and snapshot.currencies[def.key]
    if type(data) ~= "table" then
        return nil
    end
    local amount = tonumber(data.amount) or 0
    local text
    if def.kind == "money" then
        text = self:FormatMoney(amount)
    else
        text = self:FormatNumber(amount)
    end
    local weekly
    if def.weekly or (tonumber(data.weeklyMax) or 0) > 0 then
        weekly = string.format(L.WM_DG_TRACKER_CURRENCY_WEEKLY_FMT,
            self:FormatNumber(data.weeklyEarned or 0),
            self:FormatNumber(data.weeklyMax or 0))
    end
    return {
        amount = amount,
        text = text,
        weekly = weekly,
        data = data,
    }
end

function Tracker:BuildCurrencyTooltip(entry)
    local lines = {}
    local chars = self:GetCharacters()
    for _, char in ipairs(chars) do
        local value = entry.values and entry.values[char.key]
        local text = value and value.text or L.WM_DG_TRACKER_CURRENCY_NO_DATA
        if value and value.weekly then
            text = string.format(L.WM_DG_TRACKER_CURRENCY_VALUE_FMT, text, value.weekly)
        end
        lines[#lines + 1] = string.format(L.WM_DG_TRACKER_BOSS_FMT,
            self:CharacterName(char, true), text)
    end
    if #lines == 0 then
        lines[1] = L.WM_DG_TRACKER_NO_CHAR_DATA
    end
    return {
        title = entry.name or "",
        description = table.concat(lines, "\n"),
        footer = L.WM_DG_TRACKER_CURRENCY_TOOLTIP_FOOTER,
        width = 400,
    }
end

function Tracker:GetCurrencyRows()
    local chars = self:GetCharacters()
    local rows = {}
    for _, def in ipairs(Data.currencies or {}) do
        if self:IsCurrencyVisible(def) then
            local entry = {
                kind = "currency",
                key = "currency:" .. tostring(def.key),
                def = def,
                name = self:GetCurrencyName(def),
                values = {},
            }
            for _, char in ipairs(chars) do
                local value = self:GetCurrencyDisplayValue(char, def)
                if value then
                    entry.values[char.key] = value
                end
            end
            entry.summary = self:SummarizeChars(chars, function(char)
                local value = entry.values[char.key]
                if not value then
                    return nil
                end
                if value.weekly then
                    return string.format(L.WM_DG_TRACKER_CURRENCY_VALUE_FMT, value.text, value.weekly)
                end
                return value.text
            end)
            entry.tooltipSpec = self:BuildCurrencyTooltip(entry)
            rows[#rows + 1] = entry
        end
    end
    return rows
end

local function FavoriteKeyForEntry(entry)
    local id = tonumber(entry and entry.instanceId)
    if not id or id <= 0 then
        id = tonumber(entry and entry.instanceIDMostSig)
    end
    if id and id > 0 then
        return tostring(math.floor(id))
    end
    return "name:" .. NormalizeName(entry and entry.name or "")
end

function Tracker:IsFavorite(instanceID, name)
    local store = self:GetStore()
    local favorites = store and store.favorites or {}
    if tonumber(instanceID) then
        if favorites[tostring(math.floor(tonumber(instanceID)))] then
            return true
        end
    end
    local nameKey = "name:" .. NormalizeName(name or "")
    return favorites[nameKey] == true
end

function Tracker:IsFavoriteEntry(entry)
    if type(entry) ~= "table" then
        return false
    end
    local store = self:GetStore()
    local favorites = store and store.favorites or {}
    if favorites[FavoriteKeyForEntry(entry)] then
        return true
    end
    return favorites["name:" .. NormalizeName(entry.name or "")] == true
end

function Tracker:ToggleFavorite(instanceID, name)
    local module = GetModule()
    local store = EnsureStore(module)
    if not store then
        return false
    end
    local key
    if tonumber(instanceID) and tonumber(instanceID) > 0 then
        key = tostring(math.floor(tonumber(instanceID)))
    else
        key = "name:" .. NormalizeName(name or "")
    end
    if store.favorites[key] then
        store.favorites[key] = nil
        return false
    end
    store.favorites[key] = true
    return true
end

function Tracker:BuildAccountTooltip(showExpired)
    local chars = self:GetCharacters()
    local now = time()
    local lines = {}
    if #chars == 0 then
        lines[1] = L.WM_DG_TRACKER_NO_CHAR_DATA
    else
        for _, char in ipairs(chars) do
            lines[#lines + 1] = CharacterWithMeta(char)
            local activeList = {}
            for _, entry in pairs(char.lockouts or {}) do
                if type(entry) == "table" and entry.locked then
                    activeList[#activeList + 1] = entry
                end
            end
            table.sort(activeList, function(a, b)
                local ar = a.expiresAt and (a.expiresAt - now) or tonumber(a.reset) or 0
                local br = b.expiresAt and (b.expiresAt - now) or tonumber(b.reset) or 0
                if ar ~= br then return ar < br end
                return tostring(a.name or "") < tostring(b.name or "")
            end)
            local any = false
            for _, entry in ipairs(activeList) do
                any = true
                local remaining = entry.expiresAt and math.max(0, entry.expiresAt - now)
                    or (tonumber(entry.reset) or 0)
                local killed, total = 0, tonumber(entry.numEncounters) or 0
                for _, encounter in ipairs(entry.encounters or {}) do
                    if encounter.killed then killed = killed + 1 end
                end
                if killed == 0 and entry.encounterProgress then
                    killed = tonumber(entry.encounterProgress) or 0
                end
                local status
                if entry.extended then
                    status = string.format(L.WM_DG_TRACKER_STATUS_EXTENDED_FMT, self:FormatRemaining(remaining))
                elseif remaining > 0 then
                    status = string.format(L.WM_DG_TRACKER_STATUS_LOCKED_FMT, self:FormatRemaining(remaining))
                else
                    status = L.WM_DG_TRACKER_STATUS_LOCKED
                end
                local progress = total > 0 and string.format(" (%d/%d)", killed, total) or ""
                lines[#lines + 1] = "  " .. string.format(L.WM_DG_TRACKER_BOSS_FMT,
                    tostring(entry.name or "?") .. " · " .. tostring(entry.difficultyName or ""),
                    status .. progress)
            end
            if showExpired then
                local expiredList = {}
                for _, entry in pairs(char.expiredLockouts or {}) do
                    if type(entry) == "table" then
                        expiredList[#expiredList + 1] = entry
                    end
                end
                table.sort(expiredList, function(a, b)
                    return tostring(a.name or "") < tostring(b.name or "")
                end)
                for _, entry in ipairs(expiredList) do
                    any = true
                    lines[#lines + 1] = "  " .. string.format(L.WM_DG_TRACKER_BOSS_FMT,
                        tostring(entry.name or "?") .. " · " .. tostring(entry.difficultyName or ""),
                        L.WM_DG_TRACKER_STATUS_EXPIRED)
                end
            end
            if not any then
                lines[#lines + 1] = "  " .. L.WM_DG_TRACKER_TOOLTIP_NO_LOCKOUTS_FOR_CHAR
            end
            local bits = {}
            if type(char.money) == "number" then
                bits[#bits + 1] = L.WM_DG_TRACKER_TOOLTIP_MONEY .. ": " .. self:FormatMoney(char.money)
            end
            local currencies = char.currencies or {}
            local currencyDefs = Data.currencies or {}
            for _, key in ipairs({ "honor", "conquest" }) do
                local def
                for _, candidate in ipairs(currencyDefs) do
                    if candidate.key == key then
                        def = candidate
                        break
                    end
                end
                local value = def and currencies[key] or nil
                if value then
                    local text = self:FormatNumber(value.amount or 0)
                    if def.weekly or (tonumber(value.weeklyMax) or 0) > 0 then
                        text = text .. " (" .. string.format(L.WM_DG_TRACKER_CURRENCY_WEEKLY_FMT,
                            self:FormatNumber(value.weeklyEarned or 0),
                            self:FormatNumber(value.weeklyMax or 0)) .. ")"
                    end
                    bits[#bits + 1] = self:GetCurrencyName(def) .. ": " .. text
                end
            end
            if #bits > 0 then
                lines[#lines + 1] = "  " .. table.concat(bits, " · ")
            end
        end
    end
    if not showExpired then
        lines[#lines + 1] = L.WM_DG_TRACKER_TOOLTIP_EXPIRED_HINT
    end
    return {
        title = L.WM_DG_TRACKER_TOOLTIP_ACCOUNT_TITLE,
        description = table.concat(lines, "\n"),
        footer = L.WM_DG_TRACKER_TOOLTIP_ACCOUNT_FOOTER,
        width = 440,
    }
end

function Tracker:GetLockoutRows(showExpired)
    local store = self:GetStore()
    if not store then
        return {}
    end
    local chars = self:GetCharacters()
    local now = time()
    local rows = {}
    local favoriteKeysSeen = {}
    for _, char in ipairs(chars) do
        for key, entry in pairs(char.lockouts or {}) do
            if type(entry) == "table" and entry.locked then
                local favorite = self:IsFavoriteEntry(entry)
                local favoriteKey = FavoriteKeyForEntry(entry)
                if favorite then
                    favoriteKeysSeen[favoriteKey] = true
                    favoriteKeysSeen["name:" .. NormalizeName(entry.name or "")] = true
                end
                rows[#rows + 1] = {
                    kind = "lockout",
                    key = "lockout:" .. tostring(char.key) .. ":" .. tostring(key),
                    name = entry.name or "?",
                    difficultyName = entry.difficultyName or "",
                    character = char,
                    lockout = entry,
                    expired = false,
                    favorite = favorite,
                    instanceId = entry.instanceId or entry.instanceIDMostSig,
                    resetSeconds = entry.expiresAt and math.max(0, entry.expiresAt - now)
                        or (tonumber(entry.reset) or 0),
                }
            end
        end
        if showExpired then
            for key, entry in pairs(char.expiredLockouts or {}) do
                if type(entry) == "table" then
                    local favorite = self:IsFavoriteEntry(entry)
                    local favoriteKey = FavoriteKeyForEntry(entry)
                    if favorite then
                        favoriteKeysSeen[favoriteKey] = true
                        favoriteKeysSeen["name:" .. NormalizeName(entry.name or "")] = true
                    end
                    rows[#rows + 1] = {
                        kind = "lockout",
                        key = "expired:" .. tostring(char.key) .. ":" .. tostring(key),
                        name = entry.name or "?",
                        difficultyName = entry.difficultyName or "",
                        character = char,
                        lockout = entry,
                        expired = true,
                        favorite = favorite,
                        instanceId = entry.instanceId or entry.instanceIDMostSig,
                        resetSeconds = 0,
                    }
                end
            end
        end
    end
    for favoriteKey, enabled in pairs(store.favorites or {}) do
        if enabled and not favoriteKeysSeen[favoriteKey] then
            local instanceID = tonumber(favoriteKey)
            local instance
            if instanceID then
                instance = Dungeon.GetInstance and Dungeon:GetInstance(instanceID) or nil
            else
                local name = tostring(favoriteKey):gsub("^name:", "")
                if Dungeon.FindInstanceByName and name ~= "" then
                    local ok, found = pcall(Dungeon.FindInstanceByName, Dungeon, name)
                    if ok then
                        instance = found
                    end
                end
            end
            local favoriteName = instance and instance.name or favoriteKey:gsub("^name:", "")
            rows[#rows + 1] = {
                kind = "lockout",
                key = "favorite:" .. tostring(favoriteKey),
                name = favoriteName,
                difficultyName = "",
                character = chars[1],
                lockout = nil,
                expired = false,
                favorite = true,
                shopping = true,
                instanceId = instanceID or (instance and instance.id) or nil,
                resetSeconds = 0,
            }
        end
    end
    for _, row in ipairs(rows) do
        if row.shopping then
            row.statusText = L.WM_DG_TRACKER_STATUS_SHOPPING
            row.statusColor = "good"
        elseif row.expired then
            row.statusText = L.WM_DG_TRACKER_STATUS_EXPIRED
            row.statusColor = "muted"
        else
            local entry = row.lockout or {}
            local remaining = math.max(0, tonumber(row.resetSeconds) or 0)
            if entry.extended then
                row.statusText = remaining > 0
                    and string.format(L.WM_DG_TRACKER_STATUS_EXTENDED_FMT, self:FormatRemaining(remaining))
                    or L.WM_DG_TRACKER_STATUS_LOCKED
            else
                row.statusText = remaining > 0
                    and string.format(L.WM_DG_TRACKER_STATUS_LOCKED_FMT, self:FormatRemaining(remaining))
                    or L.WM_DG_TRACKER_STATUS_LOCKED
            end
            row.statusColor = "warn"
        end
    end
    table.sort(rows, function(a, b)
        if a.favorite ~= b.favorite then
            return a.favorite == true
        end
        if a.expired ~= b.expired then
            return a.expired ~= true
        end
        local ashop, bshop = a.shopping == true, b.shopping == true
        if ashop ~= bshop then
            return ashop
        end
        if a.resetSeconds ~= b.resetSeconds then
            return (a.resetSeconds or 0) < (b.resetSeconds or 0)
        end
        local an = string.lower(tostring(a.name or ""))
        local bn = string.lower(tostring(b.name or ""))
        if an ~= bn then
            return an < bn
        end
        return tostring(a.key or "") < tostring(b.key or "")
    end)
    return rows
end

function Tracker:BuildLockoutTooltip(row)
    if type(row) ~= "table" then
        return nil
    end
    if row.shopping or not row.lockout then
        local lines = {
            L.WM_DG_TRACKER_TOOLTIP_SHOPPING,
            string.format("%s: %s", L.WM_DG_TRACKER_TOOLTIP_STATUS, L.WM_DG_TRACKER_STATUS_READY),
        }
        return {
            title = tostring(row.name or ""),
            description = table.concat(lines, "\n"),
            footer = L.WM_DG_TRACKER_TOOLTIP_LINK_FOOTER,
            width = 380,
        }
    end
    local entry = row.lockout
    local now = time()
    local lines = {}
    local title = tostring(entry.name or "?")
    if row.difficultyName and row.difficultyName ~= "" then
        title = title .. " · " .. row.difficultyName
    end
    lines[#lines + 1] = string.format("%s: %s", L.WM_DG_TRACKER_TOOLTIP_CHARACTER,
        CharacterWithMeta(row.character or {}))
    local statusText
    if row.expired then
        statusText = L.WM_DG_TRACKER_STATUS_EXPIRED
    elseif entry.extended and row.resetSeconds > 0 then
        statusText = string.format(L.WM_DG_TRACKER_STATUS_EXTENDED_FMT,
            self:FormatRemaining(row.resetSeconds))
    elseif row.resetSeconds > 0 then
        statusText = string.format(L.WM_DG_TRACKER_STATUS_LOCKED_FMT,
            self:FormatRemaining(row.resetSeconds))
    else
        statusText = L.WM_DG_TRACKER_STATUS_LOCKED
    end
    lines[#lines + 1] = string.format("%s: %s", L.WM_DG_TRACKER_TOOLTIP_STATUS, statusText)
    if row.expired and entry.expiredAt then
        lines[#lines + 1] = string.format("%s: %s", L.WM_DG_TRACKER_TOOLTIP_EXPIRED_AT,
            self:FormatRemaining(math.max(0, now - entry.expiredAt)))
    elseif not row.expired and row.resetSeconds > 0 then
        lines[#lines + 1] = string.format("%s: %s", L.WM_DG_TRACKER_TOOLTIP_REMAINING,
            self:FormatRemaining(row.resetSeconds))
    end
    local killed, total = 0, tonumber(entry.numEncounters) or 0
    local encounterLines = {}
    for _, encounter in ipairs(entry.encounters or {}) do
        if type(encounter) == "table" then
            if encounter.killed then
                killed = killed + 1
            end
            encounterLines[#encounterLines + 1] = string.format(L.WM_DG_TRACKER_BOSS_FMT,
                tostring(encounter.name or "?"),
                encounter.killed and L.WM_DG_TRACKER_TOOLTIP_BOSS_KILLED
                    or L.WM_DG_TRACKER_TOOLTIP_BOSS_AVAILABLE)
        end
    end
    if killed == 0 and entry.encounterProgress then
        killed = tonumber(entry.encounterProgress) or 0
    end
    if total > 0 then
        lines[#lines + 1] = string.format("%s: %d/%d", L.WM_DG_TRACKER_TOOLTIP_PROGRESS, killed, total)
    end
    if #encounterLines > 0 then
        lines[#lines + 1] = L.WM_DG_TRACKER_TOOLTIP_BOSSES .. ":"
        for _, line in ipairs(encounterLines) do
            lines[#lines + 1] = "  " .. line
        end
    elseif total > 0 or entry.isRaid then
        lines[#lines + 1] = L.WM_DG_TRACKER_TOOLTIP_NO_BOSS_DATA
    end
    if entry.link and entry.link ~= "" then
        lines[#lines + 1] = string.format("%s: %s", L.WM_DG_TRACKER_TOOLTIP_LINK, entry.link)
    end
    if row.favorite then
        lines[#lines + 1] = L.WM_DG_TRACKER_TOOLTIP_SHOPPING
    end
    return {
        title = title,
        description = table.concat(lines, "\n"),
        footer = L.WM_DG_TRACKER_TOOLTIP_LINK_FOOTER,
        width = 420,
    }
end

function Tracker:InsertChatLink(link, fallbackLabel)
    link = type(link) == "string" and link or ""
    if link == "" and type(fallbackLabel) == "string" then
        link = fallbackLabel
    end
    if link == "" then
        return false
    end
    local util = rawget(_G, "ChatFrameUtil")
    if type(util) == "table" then
        local active = false
        if type(util.GetActiveWindow) == "function" then
            local ok, window = pcall(util.GetActiveWindow)
            active = ok and window ~= nil
        end
        if active and type(util.InsertLink) == "function" then
            local ok, result = pcall(util.InsertLink, link)
            if ok and result ~= false then
                return true
            end
        elseif not active and type(util.OpenChat) == "function" then
            local ok, result = pcall(util.OpenChat, link, rawget(_G, "DEFAULT_CHAT_FRAME"))
            if ok and result ~= false then
                return true
            end
        end
    end
    if type(ChatEdit_InsertLink) == "function" then
        local ok, result = pcall(ChatEdit_InsertLink, link)
        if ok and result ~= false then
            return true
        end
    end
    local api = rawget(_G, "WarbandMateAPI")
    if type(api) == "table" and type(api.CopyText) == "function" then
        pcall(api.CopyText, api, link)
        if type(Dungeon.Notify) == "function" then
            pcall(Dungeon.Notify, Dungeon, L.WM_DG_TRACKER_LINK_COPY_HINT)
        end
        return true
    end
    return false
end

local function CompletedQuestNames(groupEntries, snapshot, self)
    local names = {}
    for _, entry in ipairs(groupEntries) do
        if snapshot.quests and snapshot.quests[entry.quest] then
            names[#names + 1] = self:QuestName(entry.quest, entry.def)
        end
    end
    return names
end

local function GroupEntries(group)
    local entries = {}
    for _, entry in ipairs(group.entries or {}) do
        entries[#entries + 1] = { quest = entry.quest, def = entry }
    end
    return entries
end

function Tracker:GetWeeklyRows(showBonusRolls)
    local module = GetModule()
    local store = EnsureStore(module)
    if not store then
        return {}
    end
    local chars = self:GetCharacters()
    local rows = {}
    local now = time()
    local function AddRow(id, title, getText, getDetail, accountWide, summaryText)
        local entry = {
            kind = "weekly",
            id = id,
            key = "weekly:" .. tostring(id),
            name = title,
            accountWide = accountWide == true,
            charValues = {},
        }
        local lines = {}
        if accountWide then
            entry.summary = summaryText or ""
            lines[1] = string.format("%s: %s", L.WM_DG_TRACKER_TOOLTIP_ACCOUNT_TITLE, title)
            if getDetail then
                local detail = getDetail(nil, entry)
                for _, line in ipairs(detail or {}) do
                    lines[#lines + 1] = line
                end
            end
        else
            for _, char in ipairs(chars) do
                local text = getText and getText(char) or nil
                if text == nil then
                    text = "--"
                end
                entry.charValues[char.key] = text
            end
            entry.summary = self:SummarizeChars(chars, function(char)
                return entry.charValues[char.key]
            end)
            for index, char in ipairs(chars) do
                local text = entry.charValues[char.key] or "--"
                lines[#lines + 1] = string.format(L.WM_DG_TRACKER_BOSS_FMT,
                    CharacterWithMeta(char), text)
                local detail = getDetail and getDetail(char, entry) or {}
                for _, line in ipairs(detail) do
                    lines[#lines + 1] = "  " .. line
                end
                if index < #chars then
                    lines[#lines + 1] = ""
                end
            end
            if #chars == 0 then
                lines[1] = L.WM_DG_TRACKER_NO_CHAR_DATA
            end
        end
        entry.tooltipSpec = {
            title = title,
            description = table.concat(lines, "\n"),
            width = 420,
        }
        rows[#rows + 1] = entry
        return entry
    end

    -- Account hourly instance limit -------------------------------------------------
    local history = self:GetHistoryState()
    local oldestText = history.count > 0
        and self:FormatRemaining(history.oldestRemaining)
        or L.WM_DG_TRACKER_HISTORY_NO_OLDEST
    AddRow("history", L.WM_DG_TRACKER_ROW_HISTORY, nil, function(_, entry)
        local detail = {}
        detail[#detail + 1] = string.format(L.WM_DG_TRACKER_HISTORY_SUMMARY_FMT,
            history.count, history.limit, oldestText)
        if history.count > 0 then
            for _, item in ipairs(history.entries) do
                detail[#detail + 1] = string.format(L.WM_DG_TRACKER_HISTORY_LINE_FMT,
                    tostring(item.desc or ""), self:FormatRemaining(item.remaining))
            end
        else
            detail[#detail + 1] = L.WM_DG_TRACKER_HISTORY_EMPTY
        end
        return detail
    end, true, string.format(L.WM_DG_TRACKER_HISTORY_SUMMARY_FMT,
        history.count, history.limit, oldestText))

    -- Mythic+ keystone, weekly bests and Great Vault --------------------------
    AddRow("mythicplus", L.WM_DG_TRACKER_ROW_MYTHICPLUS, function(char)
        local mp = char and char.mythicPlus
        local key = type(mp) == "table" and mp.keystone or nil
        if type(key) ~= "table" then
            return "·"
        end
        return string.format(L.WM_DG_TRACKER_MYTHIC_KEYSTONE_FMT,
            math.floor(tonumber(key.level) or 0), MythicMapName(key))
    end, function(char)
        local mp = char and char.mythicPlus
        if type(mp) ~= "table" then
            return { L.WM_DG_TRACKER_MYTHIC_NONE }
        end
        local key = mp.keystone
        if type(key) ~= "table" then
            return { L.WM_DG_TRACKER_MYTHIC_NO_KEYSTONE }
        end
        local lines = {
            string.format(L.WM_DG_TRACKER_MYTHIC_KEYSTONE_FMT,
                math.floor(tonumber(key.level) or 0), MythicMapName(key)),
        }
        local timeLimit = tonumber(key.timeLimit)
        if timeLimit and timeLimit > 0 then
            lines[#lines + 1] = string.format(L.WM_DG_TRACKER_MYTHIC_TIME_LIMIT_FMT,
                FormatRunTime(timeLimit))
        end
        return lines
    end)
    AddRow("mythicbest", L.WM_DG_TRACKER_ROW_MYTHICBEST, function(char)
        local mp = char and char.mythicPlus
        if not MythicWeeklyActive(mp, now) then
            return "·"
        end
        local list = MythicBestList(mp)
        local best = list[1]
        if not best then
            return "·"
        end
        return string.format(L.WM_DG_TRACKER_MYTHIC_BEST_FMT,
            math.floor(tonumber(best.level) or 0), FormatRunTime(best.duration))
    end, function(char)
        local mp = char and char.mythicPlus
        if type(mp) ~= "table" then
            return { L.WM_DG_TRACKER_MYTHIC_NONE }
        end
        if not MythicWeeklyActive(mp, now) then
            return { L.WM_DG_TRACKER_MYTHIC_EXPIRED }
        end
        local list = MythicBestList(mp)
        if #list == 0 then
            return { L.WM_DG_TRACKER_MYTHIC_NO_BEST }
        end
        local lines = {}
        for _, best in ipairs(list) do
            lines[#lines + 1] = string.format(L.WM_DG_TRACKER_MYTHIC_BEST_LINE_FMT,
                MythicMapName(best), math.floor(tonumber(best.level) or 0),
                FormatRunTime(best.duration))
        end
        return lines
    end)
    AddRow("vault", L.WM_DG_TRACKER_ROW_VAULT, function(char)
        local mp = char and char.mythicPlus
        if not MythicWeeklyActive(mp, now) then
            return "·"
        end
        local stats = MythicVaultStats(mp)
        if stats.total <= 0 then
            return "·"
        end
        if stats.available then
            return string.format(L.WM_DG_TRACKER_VAULT_READY_FMT, stats.unlocked, stats.total)
        end
        return string.format(L.WM_DG_TRACKER_VAULT_VALUE_FMT, stats.unlocked, stats.total)
    end, function(char)
        local mp = char and char.mythicPlus
        if type(mp) ~= "table" then
            return { L.WM_DG_TRACKER_MYTHIC_NONE }
        end
        if not MythicWeeklyActive(mp, now) then
            return { L.WM_DG_TRACKER_MYTHIC_EXPIRED }
        end
        local stats = MythicVaultStats(mp)
        if stats.total <= 0 then
            return { L.WM_DG_TRACKER_VAULT_NONE }
        end
        local lines = {}
        if stats.available then
            lines[#lines + 1] = L.WM_DG_TRACKER_VAULT_READY
        end
        for _, activity in ipairs(stats.activities) do
            lines[#lines + 1] = string.format(L.WM_DG_TRACKER_VAULT_SLOT_FMT,
                math.floor(tonumber(activity.index) or 0),
                math.floor(tonumber(activity.progress) or 0),
                math.floor(tonumber(activity.threshold) or 0),
                math.floor(tonumber(activity.level) or 0))
        end
        return lines
    end)

    -- Weekly world bosses ---------------------------------------------------------
    local function QuestDone(snapshot, questID, resetField)
        if not (snapshot and snapshot.quests and snapshot.quests[questID]) then
            return false
        end
        if resetField then
            local expires = tonumber(snapshot[resetField])
            if expires and now >= expires then
                return false
            end
        end
        return true
    end
    local currentExpansion
    if type(GetExpansionLevel) == "function" then
        local ok, value = pcall(GetExpansionLevel)
        if ok and tonumber(value) then
            currentExpansion = tonumber(value)
        end
    end
    local worldBossEntries = {}
    for _, def in ipairs(Data.worldBosses or {}) do
        if currentExpansion == nil or def.expansion == nil or def.expansion == currentExpansion then
            worldBossEntries[#worldBossEntries + 1] = { quest = def.quest, def = { en = nil, zh = nil } }
        end
    end
    if #worldBossEntries == 0 then
        for _, def in ipairs(Data.worldBosses or {}) do
            worldBossEntries[#worldBossEntries + 1] = { quest = def.quest, def = { en = nil, zh = nil } }
        end
    end
    AddRow("worldboss", L.WM_DG_TRACKER_ROW_WORLDBOSS, function(char)
        local done, total = 0, #worldBossEntries
        for _, item in ipairs(worldBossEntries) do
            if QuestDone(char, item.quest, "weeklyResetAt") then
                done = done + 1
            end
        end
        return string.format("%d/%d", done, total)
    end, function(char)
        local completed = {}
        for _, item in ipairs(worldBossEntries) do
            if QuestDone(char, item.quest, "weeklyResetAt") then
                completed[#completed + 1] = self:QuestName(item.quest, nil,
                    L.WM_DG_TRACKER_WORLD_BOSS_FALLBACK_FMT)
            end
        end
        return {
            string.format(L.WM_DG_TRACKER_COMPLETED_FMT,
                #completed > 0 and table.concat(completed, ", ") or L.WM_DG_TRACKER_NONE_COMPLETED),
        }
    end)

    -- Holiday bosses --------------------------------------------------------------
    local function HolidayList(char)
        local expires = tonumber(char and char.dailyResetAt)
        if expires and now >= expires then
            return {}
        end
        return (char and char.holidayBosses) or {}
    end
    AddRow("holiday", L.WM_DG_TRACKER_ROW_HOLIDAY, function(char)
        local list = HolidayList(char)
        if #list == 0 then
            return "--"
        end
        local done = 0
        for _, boss in ipairs(list) do
            if boss.done then done = done + 1 end
        end
        return string.format("%d/%d", done, #list)
    end, function(char)
        local list = HolidayList(char)
        if #list == 0 then
            return { L.WM_DG_TRACKER_NO_ACTIVE_HOLIDAYS }
        end
        local lines = {}
        for _, boss in ipairs(list) do
            lines[#lines + 1] = string.format(L.WM_DG_TRACKER_BOSS_FMT,
                tostring(boss.name or ""),
                boss.done and L.WM_DG_TRACKER_HOLIDAY_DONE or L.WM_DG_TRACKER_HOLIDAY_AVAILABLE)
        end
        return lines
    end)

    -- LFR looted bosses -------------------------------------------------------------
    AddRow("lfr", L.WM_DG_TRACKER_ROW_LFR, function(char)
        local lines = self:GetLfrDetails(char)
        return tostring(#lines)
    end, function(char)
        local lines = self:GetLfrDetails(char)
        if #lines == 0 then
            return { L.WM_DG_TRACKER_LFR_NONE }
        end
        return lines
    end)

    -- Daily quests ------------------------------------------------------------------
    local dailyIds = {}
    for _, id in ipairs(Data.dailyQuests or {}) do
        dailyIds[#dailyIds + 1] = { quest = id }
    end
    AddRow("daily", L.WM_DG_TRACKER_ROW_DAILY, function(char)
        local done = 0
        for _, item in ipairs(dailyIds) do
            if QuestDone(char, item.quest, "dailyResetAt") then done = done + 1 end
        end
        return tostring(done)
    end, function(char)
        local names = {}
        for _, item in ipairs(dailyIds) do
            if QuestDone(char, item.quest, "dailyResetAt") then
                names[#names + 1] = self:QuestName(item.quest)
            end
        end
        return { string.format(L.WM_DG_TRACKER_COMPLETED_FMT,
            #names > 0 and table.concat(names, ", ") or L.WM_DG_TRACKER_NONE_COMPLETED) }
    end)

    -- Weekly quests -----------------------------------------------------------------
    local weeklyIds = {}
    for _, id in ipairs(Data.weeklyQuests or {}) do
        weeklyIds[#weeklyIds + 1] = { quest = id }
    end
    AddRow("weekly", L.WM_DG_TRACKER_ROW_WEEKLY, function(char)
        local done = 0
        for _, item in ipairs(weeklyIds) do
            if QuestDone(char, item.quest, "weeklyResetAt") then done = done + 1 end
        end
        return tostring(done)
    end, function(char)
        local names = {}
        for _, item in ipairs(weeklyIds) do
            if QuestDone(char, item.quest, "weeklyResetAt") then
                names[#names + 1] = self:QuestName(item.quest)
            end
        end
        return { string.format(L.WM_DG_TRACKER_COMPLETED_FMT,
            #names > 0 and table.concat(names, ", ") or L.WM_DG_TRACKER_NONE_COMPLETED) }
    end)

    -- Special quest groups ----------------------------------------------------------
    local function AddSpecialGroup(groupId, title, resetField)
        local group = Data.SpecialGroup(groupId)
        if not group then
            return
        end
        local entries = GroupEntries(group)
        AddRow(groupId, title, function(char)
            local done = 0
            for _, item in ipairs(entries) do
                if QuestDone(char, item.quest, resetField) then done = done + 1 end
            end
            return string.format("%d/%d", done, #entries)
        end, function(char)
            local lines = {}
            for _, item in ipairs(entries) do
                local done = QuestDone(char, item.quest, resetField)
                lines[#lines + 1] = string.format(L.WM_DG_TRACKER_BOSS_FMT,
                    self:QuestName(item.quest, item.def),
                    done and L.WM_DG_TRACKER_STATE_DONE or L.WM_DG_TRACKER_STATE_TODO)
            end
            return lines
        end)
    end
    AddSpecialGroup("tanaan", self:SpecialTitle("tanaan"), "dailyResetAt")
    AddSpecialGroup("garrison", self:SpecialTitle("garrison"), "weeklyResetAt")
    AddSpecialGroup("timeless", self:SpecialTitle("timeless"), "weeklyResetAt")
    AddSpecialGroup("thunder", self:SpecialTitle("thunder"), "weeklyResetAt")

    -- Darkmoon monthly ----------------------------------------------------------------
    AddRow("darkmoon", L.WM_DG_TRACKER_ROW_DARKMOON, function(char)
        local count = 0
        for _ in pairs(char.darkmoon or {}) do count = count + 1 end
        return tostring(count)
    end, function(char)
        local names = {}
        local list = {}
        for _, info in pairs(char.darkmoon or {}) do
            if type(info) == "table" and info.name then
                list[#list + 1] = info
            end
        end
        table.sort(list, function(a, b)
            return (tonumber(a.time) or 0) > (tonumber(b.time) or 0)
        end)
        for _, info in ipairs(list) do
            names[#names + 1] = string.format(L.WM_DG_TRACKER_DARKMOON_DONE_FMT,
                tostring(info.name or ""), os.date("%m-%d", tonumber(info.time) or now))
        end
        if #names == 0 then
            return { L.WM_DG_TRACKER_DARKMOON_NONE }
        end
        return names
    end)

    -- Profession cooldowns -------------------------------------------------------------
    AddRow("cooldowns", L.WM_DG_TRACKER_ROW_COOLDOWNS, function(char)
        local count = 0
        for _, def in ipairs(Data.cooldowns or {}) do
            local info = char.cooldowns and char.cooldowns[def.spell]
            if type(info) == "table" and (tonumber(info.expiresAt) or 0) > now then
                count = count + 1
            end
        end
        return tostring(count)
    end, function(char)
        local lines = {}
        for _, def in ipairs(Data.cooldowns or {}) do
            local info = char.cooldowns and char.cooldowns[def.spell]
            local expiresAt = info and tonumber(info.expiresAt) or 0
            if expiresAt > now then
                lines[#lines + 1] = string.format(L.WM_DG_TRACKER_COOLDOWN_LINE_FMT,
                    self:CooldownName(def), self:FormatRemaining(expiresAt - now))
            end
        end
        if #lines == 0 then
            return { L.WM_DG_TRACKER_COOLDOWN_NONE }
        end
        return lines
    end)

    -- Bonus rolls (hidden by default) ---------------------------------------------------
    if showBonusRolls then
        AddRow("bonusrolls", L.WM_DG_TRACKER_ROW_BONUS, function(char)
            local rolls = char.bonusRolls or {}
            return tostring(#rolls)
        end, function(char)
            local rolls = char.bonusRolls or {}
            if #rolls == 0 then
                return { L.WM_DG_TRACKER_BONUS_NONE }
            end
            local lines = {}
            for index = 1, math.min(#rolls, 5) do
                local roll = rolls[index]
                lines[#lines + 1] = string.format(L.WM_DG_TRACKER_BONUS_ROLL_FMT,
                    tostring(roll.boss or L.WM_DG_TRACKER_BONUS_ROLL_FALLBACK),
                    tostring(roll.reward or ""))
            end
            return lines
        end)
    end

    return rows
end

function Tracker:SpecialTitle(groupId)
    local group = Data.SpecialGroup(groupId)
    if not group then
        return groupId
    end
    return isZh and group.titleZh or group.titleEn
end

function Tracker:GetLfrDetails(char)
    local lines = {}
    if type(char) ~= "table" then
        return lines
    end
    local lockouts = {}
    for _, entry in pairs(char.lockouts or {}) do
        if type(entry) == "table" and entry.locked and IsLfrLockout(entry) then
            lockouts[#lockouts + 1] = entry
        end
    end
    table.sort(lockouts, function(a, b)
        return tostring(a.name or "") < tostring(b.name or "")
    end)
    for _, entry in ipairs(lockouts) do
        local killed = {}
        for _, encounter in ipairs(entry.encounters or {}) do
            if type(encounter) == "table" and encounter.killed then
                killed[#killed + 1] = tostring(encounter.name or "?")
            end
        end
        if #killed > 0 then
            for _, name in ipairs(killed) do
                lines[#lines + 1] = string.format(L.WM_DG_TRACKER_BOSS_FMT,
                    tostring(entry.name or "?"), name)
            end
        else
            local progress = tonumber(entry.encounterProgress) or 0
            if progress > 0 then
                lines[#lines + 1] = string.format(L.WM_DG_TRACKER_BOSS_FMT,
                    tostring(entry.name or "?"), string.format("%d/%d", progress,
                        tonumber(entry.numEncounters) or 0))
            end
        end
    end
    return lines
end

function Tracker:CooldownName(def)
    local localized = isZh and def.zh or def.en
    if type(localized) == "string" and localized ~= "" then
        return localized
    end
    local spell = rawget(_G, "C_Spell")
    if type(spell) == "table" and type(spell.GetSpellName) == "function" then
        local ok, value = pcall(spell.GetSpellName, def.spell)
        if ok and type(value) == "string" and value ~= "" then
            return value
        end
    end
    return tostring(def.spell or "?")
end

function Tracker:BuildWeeklyTooltip(entry)
    if type(entry) ~= "table" then
        return nil
    end
    return entry.tooltipSpec or {
        title = tostring(entry.name or ""),
        description = tostring(entry.summary or ""),
        width = 420,
    }
end

Dungeon.GetTracker = function()
    return Tracker
end

return Tracker
