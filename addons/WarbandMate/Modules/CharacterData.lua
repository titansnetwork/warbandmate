local addonName, ns = ...

local API = _G.WarbandMateAPI
if not API then
    return
end

-- Safe call helpers -----------------------------------------------------------
local function SafeCallFunction(func, ...)
    if type(func) ~= "function" then
        return nil
    end
    local ok, a, b, c = pcall(func, ...)
    if not ok then
        return nil
    end
    return a, b, c
end

local function IsSecretValue(value)
    if type(value) ~= "string" and type(value) ~= "number" and type(value) ~= "boolean" then
        return false
    end
    local fn = rawget(_G, "issecretvalue")
    if type(fn) == "function" then
        local ok, secret = pcall(fn, value)
        if ok and secret == true then
            return true
        end
    end
    local canaccess = rawget(_G, "canaccessvalue")
    if type(canaccess) == "function" then
        local ok, accessible = pcall(canaccess, value)
        if ok and accessible == false then
            return true
        end
    end
    return false
end

local function SafeNumber(value)
    if IsSecretValue(value) then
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

local function SafeText(value)
    if type(value) ~= "string" then
        return nil
    end
    if IsSecretValue(value) then
        return nil
    end
    local text = value:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then
        return nil
    end
    return text
end

local function Now()
    local value = SafeCallFunction(time)
    if type(value) == "number" then
        return value
    end
    if os and type(os.time) == "function" then
        local ok, t = pcall(os.time)
        if ok and type(t) == "number" then
            return t
        end
    end
    return 0
end

local function FormatTimestamp(timestamp, emptyText)
    timestamp = tonumber(timestamp)
    if not timestamp or timestamp <= 0 then
        return emptyText or ns.T("Never", "从未")
    end
    if type(date) == "function" then
        local ok, text = pcall(date, "%Y-%m-%d %H:%M", timestamp)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    return tostring(math.floor(timestamp))
end

local function FormatIlvl(value)
    value = tonumber(value)
    if not value or value <= 0 then
        return "—"
    end
    if value == math.floor(value) then
        return tostring(math.floor(value))
    end
    return string.format("%.1f", value)
end

local function FormatMoneyText(UI, copper)
    if UI and type(UI.FormatMoney) == "function" then
        local ok, text = pcall(UI.FormatMoney, UI, copper)
        if ok and text ~= nil then
            return tostring(text)
        end
    end
    return tostring(math.floor(tonumber(copper) or 0))
end

local function ShowRegion(region, shown)
    if not region then
        return
    end
    shown = shown and true or false
    if region.SetShown then
        region:SetShown(shown)
    elseif shown then
        if region.Show then
            region:Show()
        end
    elseif region.Hide then
        region:Hide()
    end
end

local function SetLabelText(fontString, text)
    if fontString and fontString.SetText then
        fontString:SetText(tostring(text or ""))
    end
end

local function SetMoneyValue(control, copper, UI)
    if not control then
        return
    end
    copper = tonumber(copper) or 0
    if control.SetCopper then
        control:SetCopper(copper)
    else
        SetLabelText(control, FormatMoneyText(UI, copper))
    end
end

local STAT_PADDING = 10
local STAT_ROW_HEIGHT = 24

local function CreateStatList(parent, UI, opts)
    local rows = opts.rows or {}
    local width = opts.width or 468
    local valueWidth = opts.valueWidth or 160
    local panel = UI:CreatePanel(parent, {
        width = width,
        height = STAT_PADDING * 2 + #rows * STAT_ROW_HEIGHT,
        x = opts.x or 0,
        y = opts.y or 0,
        variant = "inset",
    })
    local values = {}
    local labels = {}
    for index, row in ipairs(rows) do
        local y = -STAT_PADDING - (index - 1) * STAT_ROW_HEIGHT
        labels[row.key] = UI:CreateLabel(panel, {
            kind = "label",
            text = row.label or "",
            x = STAT_PADDING,
            y = y,
            width = width - valueWidth - STAT_PADDING * 2,
        })
        if row.money then
            values[row.key] = UI:CreateMoneyFrame(panel, {
                width = valueWidth,
                height = 20,
                x = width - STAT_PADDING - valueWidth,
                y = y + 4,
                align = "right",
            })
        else
            values[row.key] = UI:CreateLabel(panel, {
                kind = "value",
                text = row.default or "—",
                x = width - STAT_PADDING - valueWidth,
                y = y,
                width = valueWidth,
                align = "right",
            })
        end
    end
    return panel, values, labels
end

local function OpenCharactersTab()
    if type(API.OpenTab) == "function" then
        API:OpenTab("characters")
    end
end

local function BuildCharacterDisplay(entry)
    local raw = type(entry.raw) == "table" and entry.raw or {}
    local prefix = entry.favorite and "★ " or ""
    return {
        name = prefix .. tostring(entry.name or ""),
        classFile = raw.classToken or raw.classFile or entry.classToken,
        classID = raw.classID or entry.classID,
        level = entry.level,
        realm = entry.realm,
        gold = entry.gold,
        zone = entry.zone,
        ilvl = entry.ilvl,
    }
end

-- Database and character helpers ---------------------------------------------
local function GetDB(ctx)
    if ctx and type(ctx.db) == "table" then
        return ctx.db
    end
    if type(ns.db) == "table" then
        return ns.db
    end
    return {}
end

local MigrateReputationScope

local function CopyReputationEntry(rep, updatedAt, sourceCharKey)
    if type(rep) ~= "table" then
        return nil
    end
    local entry = {
        standing = math.floor(tonumber(rep.standing) or 0),
        reaction = math.floor(tonumber(rep.reaction) or 0),
        current = math.floor(tonumber(rep.current) or 0),
        next = math.floor(tonumber(rep.next) or 0),
    }
    if rep.watched then entry.watched = true end
    if rep.atWar then entry.atWar = true end
    if rep.bonus then entry.bonus = true end
    if updatedAt then entry.updatedAt = updatedAt end
    if sourceCharKey then entry.sourceCharKey = sourceCharKey end
    return entry
end

local function ApplyReputationScopeMigration(db)
    if type(db.reputationFactions) ~= "table" then
        db.reputationFactions = {}
    end
    if type(db.accountReputations) ~= "table" then
        db.accountReputations = {}
    end
    if type(db.reputationScopeVersion) == "number" and db.reputationScopeVersion >= 2 then
        return false
    end
    for rawID, def in pairs(db.reputationFactions) do
        if type(def) == "table" then
            local scope = def.scope
            if scope ~= "account" and scope ~= "character" then
                scope = def.accountWide == true and "account" or "character"
            end
            def.scope = scope
            def.accountWide = scope == "account" and true or nil
            db.reputationFactions[rawID] = def
        end
    end
    for charKey, char in pairs(db.characters or {}) do
        if type(char) == "table" and type(char.reputations) == "table" then
            local seenAt = tonumber(char.lastSeen) or 0
            local kept = {}
            for rawID, rep in pairs(char.reputations) do
                if type(rep) == "table" then
                    local factionID = tonumber(rawID) or rawID
                    local def = db.reputationFactions[factionID] or db.reputationFactions[rawID]
                    local scope = type(def) == "table" and def.scope or nil
                    if rep.accountWide == true then
                        scope = "account"
                    elseif scope ~= "account" and scope ~= "character" then
                        scope = "character"
                    end
                    if scope == "account" then
                        local existing = db.accountReputations[factionID]
                        if not existing or (tonumber(existing.updatedAt) or 0) <= seenAt then
                            db.accountReputations[factionID] = CopyReputationEntry(rep, seenAt, charKey)
                        end
                        if type(def) == "table" then
                            def.scope = "account"
                            def.accountWide = true
                        end
                    else
                        kept[factionID] = CopyReputationEntry(rep)
                    end
                end
            end
            char.reputations = kept
        end
    end
    db.reputationScopeVersion = 2
    return true
end

MigrateReputationScope = function(db)
    if type(db) ~= "table" then
        return
    end
    if type(db.reputationFactions) ~= "table" then
        db.reputationFactions = {}
    end
    if type(db.accountReputations) ~= "table" then
        db.accountReputations = {}
    end
    local needsMigration = not (type(db.reputationScopeVersion) == "number"
        and db.reputationScopeVersion >= 2)
    if ns.Migrations and type(ns.Migrations.Run) == "function" then
        ns.Migrations:Run(db, "reputation.scope.v2", function()
            return ApplyReputationScopeMigration(db)
        end, { token = 2, force = needsMigration })
    else
        ApplyReputationScopeMigration(db)
    end
end

local function EnsureDB(db)
    db = db or ns.db
    if type(db) ~= "table" then
        return nil
    end
    if type(db.characters) ~= "table" then
        db.characters = {}
    end
    if type(db.weekly) ~= "table" then
        db.weekly = {}
    end
    if type(db.goldLedger) ~= "table" then
        db.goldLedger = {}
    end
    if type(db.goldLedger.entries) ~= "table" then
        db.goldLedger.entries = {}
    end
    if type(db.reputationFactions) ~= "table" then
        db.reputationFactions = {}
    end
    if type(db.accountReputations) ~= "table" then
        db.accountReputations = {}
    end
    if type(db.questTitles) ~= "table" then
        db.questTitles = {}
    end
    MigrateReputationScope(db)
    return db
end

local function GetPlayerIdentity()
    local name, unitRealm = SafeCallFunction(UnitFullName, "player")
    if type(name) ~= "string" or name == "" then
        name = SafeCallFunction(UnitName, "player")
    end
    if type(name) ~= "string" or name == "" then
        return nil
    end
    local keyRealm = type(unitRealm) == "string" and unitRealm or nil
    if not keyRealm then
        keyRealm = SafeCallFunction(GetNormalizedRealmName)
    end
    if type(keyRealm) ~= "string" or keyRealm == "" then
        keyRealm = SafeCallFunction(GetRealmName)
    end
    if type(keyRealm) ~= "string" then
        keyRealm = nil
    end

    local displayRealm = SafeCallFunction(GetRealmName)
    if type(displayRealm) ~= "string" or displayRealm == "" then
        displayRealm = keyRealm or ""
    end

    local key
    if type(API.GetCharacterKey) == "function" then
        local ok, result = pcall(API.GetCharacterKey, API, name, keyRealm)
        if ok and type(result) == "string" and result ~= "" then
            key = result
        end
    end
    if not key and type(ns.CharacterKey) == "function" then
        local ok, result = pcall(ns.CharacterKey, ns, name, keyRealm)
        if ok and type(result) == "string" and result ~= "" then
            key = result
        end
    end
    if not key then
        return nil
    end
    return { name = name, realm = displayRealm, key = key }
end

local function GetCurrentSpecID()
    local namespace = rawget(_G, "C_SpecializationInfo")
    local getSpec = type(namespace) == "table" and type(namespace.GetSpecialization) == "function"
        and namespace.GetSpecialization or rawget(_G, "GetSpecialization")
    local getInfo = type(namespace) == "table" and type(namespace.GetSpecializationInfo) == "function"
        and namespace.GetSpecializationInfo or rawget(_G, "GetSpecializationInfo")
    if type(getSpec) ~= "function" or type(getInfo) ~= "function" then
        return nil
    end
    local okIndex, index = pcall(getSpec)
    index = okIndex and tonumber(index) or nil
    if not index or index <= 0 then
        return nil
    end
    local okInfo, specID = pcall(getInfo, index)
    specID = okInfo and tonumber(specID) or nil
    if specID and specID > 0 then
        return specID
    end
    return nil
end

local function CollectCurrentReputations(info)
    local api = rawget(_G, "C_Reputation")
    if type(api) ~= "table" or type(api.GetNumFactions) ~= "function"
        or type(api.GetFactionDataByIndex) ~= "function" then
        return
    end
    local count = SafeNumber(SafeCallFunction(api.GetNumFactions))
    if not count or count <= 0 then
        return
    end
    local characterReps, accountReps, defs = {}, {}, {}
    for index = 1, math.min(math.floor(count), 400) do
        local data = SafeCallFunction(api.GetFactionDataByIndex, index)
        if type(data) == "table" and not data.isHeader and not data.isHeaderWithRep
            and not data.isChild then
            local factionID = SafeNumber(data.factionID)
            local name = SafeText(data.name)
            if factionID and factionID > 0 and name then
                local reaction = math.floor(SafeNumber(data.reaction) or 0)
                local standing = math.floor(SafeNumber(data.currentStanding) or 0)
                local watched = data.isWatched == true
                local atWar = data.atWarWith == true
                local bonus = data.hasBonusRepGain == true
                local accountWide = data.isAccountWide == true
                if type(api.IsAccountWideReputation) == "function" then
                    local ok, flag = pcall(api.IsAccountWideReputation, factionID)
                    if ok and flag == true then
                        accountWide = true
                    end
                end
                local scope = accountWide and "account" or "character"
                defs[factionID] = {
                    name = name,
                    scope = scope,
                    accountWide = accountWide and true or nil,
                }
                if watched or standing ~= 0 or atWar or bonus or accountWide then
                    local entry = {
                        standing = standing,
                        reaction = reaction,
                        current = math.floor(SafeNumber(data.currentReactionThreshold) or 0),
                        next = math.floor(SafeNumber(data.nextReactionThreshold) or 0),
                        watched = watched and true or nil,
                        atWar = atWar and true or nil,
                        bonus = bonus and true or nil,
                    }
                    if accountWide then
                        accountReps[factionID] = entry
                    else
                        characterReps[factionID] = entry
                    end
                end
            end
        end
    end
    info.characterReputations = characterReps
    info.accountReputations = accountReps
    info.reputationFactions = defs
end

local function CollectCurrentQuestLog(info)
    local api = rawget(_G, "C_QuestLog")
    if type(api) ~= "table" or type(api.GetInfo) ~= "function"
        or type(api.GetNumQuestLogEntries) ~= "function" then
        return
    end
    local shown = SafeNumber(SafeCallFunction(api.GetNumQuestLogEntries))
    if not shown then
        return
    end
    shown = math.min(math.max(0, math.floor(shown)), 200)
    local quests, titles = {}, {}
    local readyFn = type(api.ReadyForTurnIn) == "function" and api.ReadyForTurnIn or nil
    for index = 1, shown do
        local data = SafeCallFunction(api.GetInfo, index)
        if type(data) == "table" and not data.isHeader and not data.isHidden then
            local questID = SafeNumber(data.questID)
            if questID and questID > 0 then
                questID = math.floor(questID)
                local title = SafeText(data.title)
                if not title and type(api.GetTitleForQuestID) == "function" then
                    title = SafeText(SafeCallFunction(api.GetTitleForQuestID, questID))
                end
                if title then
                    titles[questID] = title
                end
                local entry = {
                    level = math.floor(SafeNumber(data.level) or 0),
                    difficulty = math.floor(SafeNumber(data.difficultyLevel) or 0),
                    group = math.floor(SafeNumber(data.suggestedGroup) or 0),
                    frequency = math.floor(SafeNumber(data.frequency) or 0),
                    classification = math.floor(SafeNumber(data.questClassification) or -1),
                }
                local campaignID = SafeNumber(data.campaignID)
                if campaignID and campaignID > 0 then
                    entry.campaignID = math.floor(campaignID)
                end
                if data.isBounty then entry.bounty = true end
                if data.isTask then entry.task = true end
                if data.isStory then entry.story = true end
                if readyFn then
                    local ok, ready = pcall(readyFn, questID)
                    if ok and ready == true then
                        entry.ready = true
                    end
                end
                quests[questID] = entry
            end
        end
    end
    info.questLog = {
        updatedAt = Now(),
        quests = quests,
    }
    info.questTitles = titles
end

local function CollectCurrentCharacter()
    local identity = GetPlayerIdentity()
    if not identity then
        return nil
    end
    local info = {
        key = identity.key,
        name = identity.name,
        realm = identity.realm,
    }
    local specID = GetCurrentSpecID()
    if specID then
        info.specID = specID
    end
    local rawLevel = SafeCallFunction(UnitLevel, "player")
    local level = tonumber(rawLevel)
    if level and level > 0 then
        info.level = level
    end
    local className, classToken, classID = SafeCallFunction(UnitClass, "player")
    if type(className) == "string" and className ~= "" then
        info.className = className
    end
    if type(classToken) == "string" and classToken ~= "" then
        info.classToken = classToken
    end
    if tonumber(classID) then
        info.classID = tonumber(classID)
    end
    local faction = SafeCallFunction(UnitFactionGroup, "player")
    if type(faction) == "string" and faction ~= "" then
        info.faction = faction
    end
    local raceName, raceFile, raceID = SafeCallFunction(UnitRace, "player")
    if type(raceName) == "string" and raceName ~= "" then
        info.raceName = raceName
    end
    if type(raceFile) == "string" and raceFile ~= "" then
        info.raceFile = raceFile
    end
    if tonumber(raceID) then
        info.raceID = tonumber(raceID)
    end
    local overallIlvl, equippedIlvl = SafeCallFunction(GetAverageItemLevel)
    local ilvl = tonumber(equippedIlvl) or tonumber(overallIlvl)
    if ilvl and ilvl > 0 then
        info.ilvl = math.floor(ilvl * 10 + 0.5) / 10
    end
    local rawGold = SafeCallFunction(GetMoney)
    local gold = tonumber(rawGold)
    if gold then
        info.gold = gold
    end
    local zone = SafeCallFunction(GetZoneText)
    if type(zone) == "string" and zone ~= "" then
        info.zone = zone
    end
    local subZone = SafeCallFunction(GetSubZoneText)
    if type(subZone) == "string" and subZone ~= "" then
        info.subZone = subZone
    end
    local hearthstone = SafeCallFunction(GetBindLocation)
    if type(hearthstone) == "string" and hearthstone ~= "" then
        info.hearthstone = hearthstone
    end
    local played = tonumber(SafeCallFunction(GetTimePlayed))
    if played and played >= 0 then
        info.played = math.floor(played + 0.5)
    end
    local restXP = tonumber(SafeCallFunction(GetXPExhaustion))
    if restXP and restXP >= 0 then
        info.restXP = math.floor(restXP + 0.5)
    end
    local restState, restStateName, restBonus = SafeCallFunction(GetRestState)
    restState = tonumber(restState)
    if restState then
        info.restState = restState
    end
    if type(restStateName) == "string" and restStateName ~= "" then
        info.restStateName = restStateName
    end
    restBonus = tonumber(restBonus)
    if restBonus then
        info.restBonus = restBonus
    end
    local guildName, guildRank, guildRankIndex = SafeCallFunction(GetGuildInfo, "player")
    if type(guildName) == "string" and guildName ~= "" then
        info.guildName = guildName
    end
    if type(guildRank) == "string" and guildRank ~= "" then
        info.guildRank = guildRank
    end
    guildRankIndex = tonumber(guildRankIndex)
    if guildRankIndex then
        info.guildRankIndex = guildRankIndex
    end
    if type(GetInventoryItemID) == "function" then
        local equipment = {}
        for slot = 1, 19 do
            local ok, itemID = pcall(GetInventoryItemID, "player", slot)
            itemID = ok and tonumber(itemID) or nil
            if itemID and itemID > 0 then
                equipment[slot] = itemID
            end
        end
        info.equipment = equipment
    end
    CollectCurrentReputations(info)
    CollectCurrentQuestLog(info)
    return info
end

local function ApplyCharacterInfo(char, info, now)
    if info.name and info.name ~= "" then
        char.name = info.name
    end
    if info.realm ~= nil then
        char.realm = info.realm
    end
    if info.className then
        char.class = info.className
    end
    if info.classToken then
        char.classToken = info.classToken
    end
    if info.classID then
        char.classID = info.classID
    end
    if info.specID then
        char.specID = info.specID
    end
    if info.faction then
        char.faction = info.faction
    end
    if info.raceName then
        char.raceName = info.raceName
    end
    if info.raceFile then
        char.raceFile = info.raceFile
    end
    if info.raceID then
        char.raceID = info.raceID
    end
    if info.level then
        char.level = info.level
    end
    if info.ilvl then
        char.ilvl = info.ilvl
    end
    if info.gold then
        char.gold = info.gold
    end
    if info.zone and info.zone ~= "" then
        char.zone = info.zone
    end
    if info.subZone and info.subZone ~= "" then
        char.subZone = info.subZone
    end
    if info.hearthstone and info.hearthstone ~= "" then
        char.hearthstone = info.hearthstone
    end
    if info.played then
        char.played = info.played
    end
    if info.restXP then
        char.restXP = info.restXP
    end
    if info.restState then
        char.restState = info.restState
    end
    if info.restStateName and info.restStateName ~= "" then
        char.restStateName = info.restStateName
    end
    if info.restBonus then
        char.restBonus = info.restBonus
    end
    if info.guildName and info.guildName ~= "" then
        char.guildName = info.guildName
    end
    if info.guildRank and info.guildRank ~= "" then
        char.guildRank = info.guildRank
    end
    if info.guildRankIndex then
        char.guildRankIndex = info.guildRankIndex
    end
    if type(info.equipment) == "table" then
        char.equipment = info.equipment
    end
    if type(info.characterReputations) == "table" then
        char.reputations = info.characterReputations
    elseif type(info.reputations) == "table" then
        char.reputations = info.reputations
    end
    if type(info.questLog) == "table" then
        char.questLog = info.questLog
    end
    char.lastSeen = now
end

local function MergeReputationDefinitions(db, info)
    if type(info.reputationFactions) ~= "table" then
        return
    end
    if type(db.reputationFactions) ~= "table" then
        db.reputationFactions = {}
    end
    for factionID, def in pairs(info.reputationFactions) do
        if type(def) == "table" then
            local scope = def.scope
            if scope ~= "account" and scope ~= "character" then
                scope = def.accountWide == true and "account" or "character"
            end
            def.scope = scope
            def.accountWide = scope == "account" and true or nil
            db.reputationFactions[factionID] = def
        end
    end
end

local function MergeAccountReputations(db, info, charKey, now)
    if type(info.accountReputations) ~= "table" then
        return
    end
    if type(db.accountReputations) ~= "table" then
        db.accountReputations = {}
    end
    for factionID, rep in pairs(info.accountReputations) do
        local entry = CopyReputationEntry(rep, now, charKey)
        if entry then
            db.accountReputations[factionID] = entry
        end
    end
end

local function MergeQuestTitles(db, info)
    if type(info.questTitles) ~= "table" then
        return
    end
    if type(db.questTitles) ~= "table" then
        db.questTitles = {}
    end
    for questID, title in pairs(info.questTitles) do
        if type(title) == "string" and title ~= "" then
            db.questTitles[questID] = title
        end
    end
end

local function RecordGoldLedger(db, key, char, source, force)
    local ledger = db.goldLedger
    local entries = ledger.entries
    local gold = tonumber(char.gold) or 0
    local lastForKey
    for index = #entries, 1, -1 do
        local entry = entries[index]
        if type(entry) == "table" and entry.key == key then
            lastForKey = entry
            break
        end
    end
    if lastForKey and not force and (tonumber(lastForKey.gold) or 0) == gold then
        return false
    end
    entries[#entries + 1] = {
        key = key,
        name = char.name or key,
        realm = char.realm or "",
        gold = gold,
        time = Now(),
        source = source or "login",
    }
    while #entries > 200 do
        table.remove(entries, 1)
    end
    return true
end

local lastSnapshotKey, lastSnapshotAt = nil, 0

local function RecordCharacterSnapshot(opts, db)
    opts = type(opts) == "table" and opts or {}
    db = EnsureDB(db)
    if not db then
        return nil
    end
    local info = CollectCurrentCharacter()
    if not info then
        return nil
    end
    local now = Now()
    local char = db.characters[info.key]
    if type(char) ~= "table" then
        char = {}
        db.characters[info.key] = char
    end
    MergeReputationDefinitions(db, info)
    MergeAccountReputations(db, info, info.key, now)
    MergeQuestTitles(db, info)
    ApplyCharacterInfo(char, info, now)
    lastSnapshotKey = info.key
    lastSnapshotAt = now
    db.revision = (tonumber(db.revision) or 0) + 1

    local weekly = db.weekly[info.key]
    if type(weekly) ~= "table" then
        weekly = {}
        db.weekly[info.key] = weekly
    end
    weekly.name = char.name
    weekly.realm = char.realm
    weekly.class = char.class
    weekly.classToken = char.classToken
    weekly.classID = char.classID
    weekly.level = char.level
    weekly.ilvl = char.ilvl
    weekly.gold = char.gold
    weekly.zone = char.zone
    weekly.updated = now

    RecordGoldLedger(db, info.key, char, opts.source or "login", opts.forceGold)
    if ns.GameInfo then
        ns.GameInfo:RefreshCharacterSummary("character_snapshot")
    end
    return char, info
end

local function RecordGoldSnapshot(opts, db)
    opts = type(opts) == "table" and opts or {}
    db = EnsureDB(db)
    if not db then
        return nil
    end
    local info = CollectCurrentCharacter()
    if not info then
        return nil
    end
    local now = Now()
    local char = db.characters[info.key]
    if type(char) ~= "table" then
        char = {}
        db.characters[info.key] = char
    end
    MergeReputationDefinitions(db, info)
    MergeAccountReputations(db, info, info.key, now)
    MergeQuestTitles(db, info)
    ApplyCharacterInfo(char, info, now)
    lastSnapshotKey = info.key
    lastSnapshotAt = now
    db.revision = (tonumber(db.revision) or 0) + 1
    RecordGoldLedger(db, info.key, char, opts.source or "refresh", opts.force)
    if ns.GameInfo then
        ns.GameInfo:RefreshCharacterSummary("gold_snapshot")
    end
    return char, info
end

local function IsFavorite(char)
    return char.favorite == true or char.isFavorite == true
end

local function CharacterClassText(char)
    if type(char) ~= "table" then
        return "—"
    end
    local text = char.class or char.className or char.classToken
    if type(text) ~= "string" or text == "" then
        return "—"
    end
    return text
end

local function CharacterNotesText(char)
    if type(char) ~= "table" then
        return ""
    end
    local notes = char.notes or char.note or ""
    if type(notes) ~= "string" then
        return ""
    end
    return notes
end

local function NormalizeCharacterTags(list)
    if type(list) ~= "table" then
        return {}
    end
    local result, seen = {}, {}
    for _, value in ipairs(list) do
        if type(value) == "string" then
            local tag = value:match("^%s*(.-)%s*$")
            if tag ~= "" and #tag <= 32 and not seen[tag] then
                seen[tag] = true
                result[#result + 1] = tag
                if #result >= 12 then
                    break
                end
            end
        end
    end
    table.sort(result)
    return result
end

local function CopyCharacterTags(value)
    if type(value) ~= "table" then
        return {}
    end
    local result = {}
    for index = 1, #value do
        if type(value[index]) == "string" then
            result[#result + 1] = value[index]
        end
    end
    return result
end

local function BuildCharacterEntries(db)
    local list = {}
    local characters = type(db.characters) == "table" and db.characters or {}
    for key, char in pairs(characters) do
        if type(char) == "table" then
            local name = char.name
            if type(name) ~= "string" or name == "" then
                name = tostring(key)
            end
            list[#list + 1] = {
                key = key,
                name = name,
                realm = type(char.realm) == "string" and char.realm or "",
                class = CharacterClassText(char),
                level = tonumber(char.level) or 0,
                ilvl = tonumber(char.ilvl) or 0,
                gold = tonumber(char.gold) or 0,
                zone = type(char.zone) == "string" and char.zone or "",
                subZone = type(char.subZone) == "string" and char.subZone or "",
                hearthstone = type(char.hearthstone) == "string" and char.hearthstone or "",
                played = tonumber(char.played) or 0,
                restXP = tonumber(char.restXP),
                restState = tonumber(char.restState),
                restStateName = type(char.restStateName) == "string" and char.restStateName or "",
                restBonus = tonumber(char.restBonus),
                guildName = type(char.guildName) == "string" and char.guildName or "",
                guildRank = type(char.guildRank) == "string" and char.guildRank or "",
                guildRankIndex = tonumber(char.guildRankIndex),
                equipment = type(char.equipment) == "table" and char.equipment or nil,
                reputations = type(char.reputations) == "table" and char.reputations or nil,
                questLog = type(char.questLog) == "table" and char.questLog or nil,
                lastSeen = tonumber(char.lastSeen) or 0,
                favorite = IsFavorite(char),
                notes = CharacterNotesText(char),
                altGroups = CopyCharacterTags(char.altGroups),
                bankTypes = CopyCharacterTags(char.bankTypes),
                raw = char,
                faction = type(char.faction) == "string" and char.faction or "",
                raceFile = type(char.raceFile) == "string" and char.raceFile or "",
                raceName = type(char.raceName) == "string" and char.raceName or "",
                classToken = type(char.classToken) == "string" and string.upper(char.classToken) or "",
                specID = tonumber(char.specID) or nil,
                favorite = IsFavorite(char),
            }
        end
    end
    table.sort(list, function(a, b)
        if a.favorite ~= b.favorite then
            return a.favorite
        end
        if a.level ~= b.level then
            return a.level > b.level
        end
        return string.lower(a.name) < string.lower(b.name)
    end)
    return list
end

local function GetLevelCap()
    if ns.GameInfo then
        local cap = ns.GameInfo:GetMaxLevel()
        if cap and cap > 0 then
            return cap
        end
    end
    if type(API.GetMaxPlayerLevel) == "function" then
        local ok, cap = pcall(API.GetMaxPlayerLevel, API)
        cap = tonumber(cap)
        if ok and cap and cap > 0 then
            return cap
        end
    end
    local rawCap = SafeCallFunction(GetMaxLevelForPlayerExpansion)
        or SafeCallFunction(GetMaxPlayerLevel)
        or SafeCallFunction(GetMaxLevelForPlayer)
    local cap = tonumber(rawCap)
    if cap and cap > 0 then
        return cap
    end
    if type(MAX_PLAYER_LEVEL) == "number" and MAX_PLAYER_LEVEL > 0 then
        return MAX_PLAYER_LEVEL
    end
    return nil
end

local function CollectOverviewData(characters)
    local game = ns.GameData or {}
    local races = game.races or {}
    local classes = game.classes or {}
    local classTokenByID = {}
    local classTokenByName = {}
    local classTokenSet = {}
    for _, class in ipairs(classes) do
        classTokenByID[class.id] = class.token
        classTokenSet[class.token] = true
        if type(class.nameZh) == "string" then
            classTokenByName[string.lower(class.nameZh)] = class.token
        end
        if type(class.nameEn) == "string" then
            classTokenByName[string.lower(class.nameEn)] = class.token
        end
    end
    local raceByToken = {}
    local raceTokenByName = {}
    for _, race in ipairs(races) do
        raceByToken[race.token] = race
        if type(race.nameZh) == "string" then
            raceTokenByName[string.lower(race.nameZh)] = race.token
        end
        if type(race.nameEn) == "string" then
            raceTokenByName[string.lower(race.nameEn)] = race.token
        end
    end

    local combos = {}
    local classCounts = {}
    local raceCounts = {}
    local specCounts = {}
    local totalGold = 0
    local totalIlvl, ilvlCount = 0, 0
    local maxLevel = 0
    for _, char in ipairs(characters) do
        totalGold = totalGold + (tonumber(char.gold) or 0)
        if (tonumber(char.ilvl) or 0) > 0 then
            totalIlvl = totalIlvl + tonumber(char.ilvl)
            ilvlCount = ilvlCount + 1
        end
        if (tonumber(char.level) or 0) > maxLevel then
            maxLevel = tonumber(char.level) or 0
        end

        local raw = type(char.raw) == "table" and char.raw or {}
        local classToken = char.classToken
        if type(classToken) ~= "string" or classToken == "" then
            classToken = classTokenByID[tonumber(raw.classID)] or nil
        end
        if type(classToken) ~= "string" or classToken == "" then
            local className = char.class or raw.className or raw.class
            if type(className) == "string" and className ~= "" then
                classToken = classTokenByName[string.lower(className)]
            end
        end
        classToken = type(classToken) == "string" and string.upper(classToken) or ""
        if classTokenSet[classToken] then
            classCounts[classToken] = (classCounts[classToken] or 0) + 1
        end
        local specID = tonumber(char.specID or raw.specID)
        if specID and specID > 0 then
            specCounts[specID] = (specCounts[specID] or 0) + 1
        end

        local raceToken = char.raceFile
        if type(raceToken) ~= "string" or raceToken == "" then
            raceToken = raw.raceFile
        end
        if type(raceToken) ~= "string" or raceToken == "" then
            local raceName = char.raceName or raw.raceName
            if type(raceName) == "string" and raceName ~= "" then
                raceToken = raceTokenByName[string.lower(raceName)]
            end
        end
        local raceEntry = type(raceToken) == "string" and raceByToken[raceToken] or nil
        if raceEntry then
            raceCounts[raceEntry.token] = (raceCounts[raceEntry.token] or 0) + 1
        end
        if raceEntry and classTokenSet[classToken]
            and raceEntry.classes and raceEntry.classes[classToken] then
            local row = combos[raceToken]
            if not row then
                row = {}
                combos[raceToken] = row
            end
            local bucket = row[classToken]
            if not bucket then
                bucket = { count = 0, factions = {} }
                row[classToken] = bucket
            end
            bucket.count = bucket.count + 1
            local faction = char.faction or raw.faction or ""
            if faction ~= "Alliance" and faction ~= "Horde" then
                if raceEntry.faction == "Alliance" then
                    faction = "Alliance"
                elseif raceEntry.faction == "Horde" then
                    faction = "Horde"
                else
                    faction = ""
                end
            end
            if faction == "Alliance" or faction == "Horde" then
                bucket.factions[faction] = true
            end
        end
    end

    local total, covered = 0, 0
    local allyTotal, allyCovered, hordeTotal, hordeCovered = 0, 0, 0, 0
    for _, race in ipairs(races) do
        local raceValid = race.classes or {}
        for _, class in ipairs(classes) do
            if raceValid[class.token] then
                local bucket = combos[race.token] and combos[race.token][class.token] or nil
                local isCovered = bucket ~= nil and bucket.count > 0
                total = total + 1
                if isCovered then
                    covered = covered + 1
                end
                local factions = race.faction == "Both" and { "Alliance", "Horde" } or { race.faction }
                for _, faction in ipairs(factions) do
                    if faction == "Alliance" then
                        allyTotal = allyTotal + 1
                        if bucket and bucket.factions.Alliance then
                            allyCovered = allyCovered + 1
                        end
                    elseif faction == "Horde" then
                        hordeTotal = hordeTotal + 1
                        if bucket and bucket.factions.Horde then
                            hordeCovered = hordeCovered + 1
                        end
                    end
                end
            end
        end
    end

    local cap = GetLevelCap()
    local maxLevelCount
    if cap and cap > 0 then
        maxLevelCount = 0
        for _, char in ipairs(characters) do
            if (tonumber(char.level) or 0) >= cap then
                maxLevelCount = maxLevelCount + 1
            end
        end
    end
    return {
        totalGold = totalGold,
        maxLevel = maxLevel,
        maxLevelCount = maxLevelCount,
        avgIlvl = ilvlCount > 0 and (totalIlvl / ilvlCount) or nil,
        ilvlCount = ilvlCount,
        coverage = { total = total, covered = covered },
        alliance = { total = allyTotal, covered = allyCovered },
        horde = { total = hordeTotal, covered = hordeCovered },
        classCounts = classCounts,
        raceCounts = raceCounts,
        specCounts = specCounts,
        combos = combos,
    }
end

-- Overview view ---------------------------------------------------------------
local function BuildOverviewView()
    local state = { classCards = {}, specCards = {} }

    local view = {
        id = "overview",
        title = ns.T("Class Distribution", "职业分布"),
        create = function(panel, ctx)
            local UI = ns.UI
            state.panel = panel
            state.ctx = ctx
            state.classCards = {}
            state.specCards = {}

            local summary = UI:CreateLabel(panel, {
                kind = "secondary",
                color = "muted",
                text = "",
                point = "TOPRIGHT",
                relativePoint = "TOPRIGHT",
                x = 0,
                y = -4,
                width = 680,
                align = "right",
                wrap = false,
            })
            state.summary = summary

            local classPanel = UI:CreatePanel(panel, {
                width = 948,
                anchor = {
                    { "TOPLEFT", panel, "TOPLEFT", 0, -28 },
                    { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0 },
                },
                variant = "transparent",
            })
            state.classPanel = classPanel

            local function FilterByClass(classToken)
                ns.RosterQuickFilter = {
                    raceToken = nil,
                    classToken = classToken,
                }
                if type(API.OpenTab) == "function" then
                    API:OpenTab("characters")
                end
            end

            local gameClasses = (ns.GameData and ns.GameData.classes) or {}
            local cardWidth, cardHeight, cardGapX, cardGapY = 228, 92, 10, 10
            local classIconSize = 20
            local classWatermarkSize = math.floor(classIconSize * 2.5)

            for index, class in ipairs(gameClasses) do
                local column = (index - 1) % 4
                local gridRow = math.floor((index - 1) / 4)
                local classInfo = UI.Data.ClassInfo(class.token)
                local classTitle = ns.isZh
                    and (class.nameZh or class.shortZh or class.token)
                    or string.upper(class.nameEn or class.shortEn or class.token)
                local fullName = ns.isZh and (class.nameZh or class.nameEn) or (class.nameEn or class.token)

                local card = UI:CreateCard(classPanel, {
                    width = cardWidth,
                    height = cardHeight,
                    x = column * (cardWidth + cardGapX),
                    y = -gridRow * (cardHeight + cardGapY),
                    tooltip = function()
                        local entry = state.classCards[class.token]
                        local count = entry and tonumber(entry.countLabel:GetText()) or 0
                        return {
                            title = tostring(fullName or classTitle),
                            description = ns.T("Click to filter the roster by this class.",
                                "点击筛选该职业的战团角色。"),
                            fields = {
                                { label = ns.T("Characters", "角色"), value = tostring(count) },
                            },
                            width = 240,
                        }
                    end,
                    onClick = function()
                        FilterByClass(class.token)
                    end,
                })

                local watermark = UI:CreateCardWatermark(card, {
                    size = classWatermarkSize,
                    point = "TOPRIGHT",
                    relativePoint = "TOPRIGHT",
                    x = 0,
                    y = 0,
                    icon = classInfo.icon,
                })

                local classIcon = UI:CreateIcon(card, {
                    size = classIconSize,
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = 12,
                    y = -10,
                })
                classIcon:SetIcon(classInfo.icon)

                local titleLabel = UI:CreateLabel(card, {
                    kind = "bodyStrong",
                    text = classTitle,
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = 40,
                    y = -12,
                    width = 150,
                    wrap = false,
                })
                UI:SetTextColor(titleLabel, "text")

                local classCount = UI:CreateLabel(card, {
                    kind = "bodyStrong",
                    text = "0",
                    point = "TOPRIGHT",
                    relativePoint = "TOPRIGHT",
                    x = -12,
                    y = -12,
                    width = 32,
                    align = "right",
                    wrap = false,
                })

                local specCards = {}
                local specs = UI.Data.SpecsForClass(class.token, class.id) or {}
                for specIndex = 1, math.min(#specs, 4) do
                    local spec = specs[specIndex]
                    local chip = UI:CreateIconValueChip(card, {
                        width = 44,
                        height = 28,
                        x = 12 + (specIndex - 1) * 50,
                        y = -44,
                        icon = spec.icon,
                        value = "0",
                        tooltip = function()
                            local specEntry = state.specCards[spec.id]
                            local count = specEntry and tonumber(specEntry.countLabel:GetText()) or 0
                            return {
                                title = tostring(spec.name or spec.id),
                                description = ns.T("Counts use each character's last recorded specialization.",
                                    "数量来自角色最近一次记录的专精，切换专精或登录后更新。"),
                                fields = {
                                    { label = ns.T("Class", "职业"), value = tostring(fullName or classTitle) },
                                    { label = ns.T("Role", "职责"), value = UI.Data.SpecRoleName(spec.role) },
                                    { label = ns.T("Characters", "角色"), value = tostring(count) },
                                },
                                width = 260,
                            }
                        end,
                        onClick = function()
                            FilterByClass(class.token)
                        end,
                    })
                    local specEntry = {
                        chip = chip,
                        icon = chip.icon,
                        countLabel = chip.valueLabel,
                        spec = spec,
                        classToken = class.token,
                    }
                    specCards[spec.id] = specEntry
                    state.specCards[spec.id] = specEntry
                end

                state.classCards[class.token] = {
                    card = card,
                    icon = classIcon,
                    watermark = watermark,
                    titleLabel = titleLabel,
                    countLabel = classCount,
                    specCards = specCards,
                }
            end

            local function Update()
                local db = GetDB(ctx)
                local characters = BuildCharacterEntries(db)
                local data = CollectOverviewData(characters)
                if state.summary then
                    state.summary:SetText(string.format(
                        ns.T("%d characters · click a card to filter",
                            "已记录 %d 个角色 · 点击卡片筛选角色"),
                        #characters))
                end
                for _, class in ipairs(gameClasses) do
                    local entry = state.classCards[class.token]
                    if entry then
                        local count = data.classCounts[class.token] or 0
                        entry.countLabel:SetText(tostring(count))
                        UI:SetTextColor(entry.countLabel, count > 0 and "accent" or "muted")
                        if entry.icon then
                            entry.icon:SetAlpha(count > 0 and 1 or 0.40)
                        end
                        if entry.watermark and entry.watermark.SetWatermarkAlpha then
                            entry.watermark:SetWatermarkAlpha(count > 0 and 0.24 or 0.10)
                        end
                        for specID, specEntry in pairs(entry.specCards) do
                            local specCount = data.specCounts[specID] or 0
                            specEntry.chip:SetChipData({
                                value = specCount,
                                dim = specCount <= 0,
                            })
                        end
                    end
                end
            end
            state.overviewUpdate = Update
            Update()
        end,
        refresh = function(panel, ctx)
            state.panel = panel
            state.ctx = ctx
            if state.overviewUpdate then
                state.overviewUpdate()
            end
        end,
    }
    view._state = state
    return view
end

-- Race distribution table view (race × class heatmap) ---------------------------
local function BuildMatrixView()
    local state = { cells = {}, headers = {}, raceLabels = {}, scrollStatus = {} }
    local ROW_HEIGHT = 20
    local ROW_GAP = 4
    local HEADER_HEIGHT = 22
    local HEADER_GAP = 4
    local COLUMN_GAP = 3

    local view = {
        id = "matrix",
        title = ns.T("Race Distribution", "种族分布"),
        create = function(panel, ctx)
            local UI = ns.UI
            state.panel = panel
            state.ctx = ctx
            state.cells = {}
            state.headers = {}
            state.raceLabels = {}
            state.headerIcons = {}
            state.raceIcons = {}

            local game = ns.GameData or {}
            local classes = game.classes or {}
            local races = game.races or {}
            local contentWidth = 924
            local gridWidth = contentWidth - 16
            local raceLabelWidth = ns.isZh and 148 or 176
            local classCount = #classes
            local availableWidth = math.max(1, gridWidth - raceLabelWidth)
            local minimumCellWidth = classCount > 0
                and math.floor((availableWidth - math.max(0, classCount - 1) * COLUMN_GAP) / classCount) or 24
            local cellWidth = math.max(24, minimumCellWidth)

            state.summary = UI:CreateLabel(panel, {
                kind = "secondary",
                text = "",
                x = 0,
                y = 0,
                width = 928,
                wrap = false,
            })
            UI:StyleText(state.summary, "muted")

            local tablePanel = UI:CreatePanel(panel, {
                anchor = {
                    { "TOPLEFT", panel, "TOPLEFT", 0, -34 },
                    { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0 },
                },
                variant = "inset",
            })
            state.tablePanel = tablePanel

            local headerPanelHeight = HEADER_HEIGHT + HEADER_GAP
            local totalHeight = #races * (ROW_HEIGHT + ROW_GAP) - ROW_GAP + 8
            if totalHeight < ROW_HEIGHT + 8 then
                totalHeight = ROW_HEIGHT + 8
            end
            local scroll, content = UI:CreateScrollFrame(tablePanel, {
                width = contentWidth,
                height = totalHeight,
                rightInset = 24,
                status = state.scrollStatus,
            })
            scroll:ClearAllPoints()
            scroll:SetPoint("TOPLEFT", tablePanel, "TOPLEFT", 0, -headerPanelHeight)
            scroll:SetPoint("BOTTOMRIGHT", tablePanel, "BOTTOMRIGHT", -24, 0)
            if scroll.UpdateScrollBar then
                scroll:UpdateScrollBar(true)
            end
            state.scroll = scroll
            state.content = content

            local headerPanel = UI:CreatePanel(tablePanel, {
                width = contentWidth,
                height = headerPanelHeight,
                x = 0,
                y = 0,
                variant = "transparent",
            })
            state.headerPanel = headerPanel
            UI:CreateDivider(headerPanel, {
                width = contentWidth - 16,
                x = 0,
                y = -(headerPanelHeight - 1),
                alpha = 0.18,
            })

            local gridX = 8
            local headerY = -4
            UI:CreateLabel(headerPanel, {
                kind = "columnHeader",
                text = ns.T("Race", "种族"),
                x = gridX,
                y = headerY,
                width = raceLabelWidth - 6,
                wrap = false,
            })
            for colIndex, class in ipairs(classes) do
                local classX = gridX + raceLabelWidth + (colIndex - 1) * (cellWidth + COLUMN_GAP)
                local fullName = ns.isZh and (class.nameZh or class.nameEn) or (class.nameEn or class.token)
                local headerIcon = UI:CreateIcon(headerPanel, {
                    size = 14,
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = classX + 3,
                    y = headerY - 1,
                    icon = UI.Data.ClassInfo(class.token).icon,
                })
                state.headerIcons[class.token] = headerIcon
                local header = UI:CreateLabel(headerPanel, {
                    kind = "columnHeader",
                    color = class.color,
                    text = ns.isZh and (class.shortZh or class.nameZh) or (class.shortEn or class.nameEn),
                    x = classX + 19,
                    y = headerY,
                    width = math.max(12, cellWidth - 20),
                    align = "left",
                    wrap = false,
                    tooltip = { title = fullName },
                })
                state.headers[class.token] = header
            end

            for rowIndex, race in ipairs(races) do
                local rowY = -(rowIndex - 1) * (ROW_HEIGHT + ROW_GAP)
                local fullRaceName = ns.isZh and race.nameZh or race.nameEn
                local raceIcon = UI:CreateIcon(content, {
                    size = 16,
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = gridX,
                    y = rowY - 3,
                    icon = UI.Data.RaceIcon(race.token or race.nameEn or race.nameZh),
                })
                state.raceIcons[race.token] = raceIcon
                local raceLabel = UI:CreateLabel(content, {
                    kind = "label",
                    text = fullRaceName or race.token,
                    x = gridX + 20,
                    y = rowY - 4,
                    width = math.max(20, raceLabelWidth - 24),
                    wrap = false,
                    tooltip = { title = tostring(fullRaceName or race.token or "") },
                })
                state.raceLabels[race.token] = raceLabel
                state.cells[race.token] = {}
                for colIndex, class in ipairs(classes) do
                    local raceRef, classRef = race, class
                    local cell
                    cell = UI:CreateColorCell(content, {
                        width = cellWidth,
                        height = ROW_HEIGHT,
                        x = gridX + raceLabelWidth + (colIndex - 1) * (cellWidth + COLUMN_GAP),
                        y = rowY,
                        color = "surfaceInset",
                        alpha = 0.60,
                        text = "",
                        tooltip = function()
                            local valid = raceRef.classes and raceRef.classes[classRef.token] or false
                            if not valid then
                                return {
                                    title = tostring((ns.isZh and raceRef.nameZh or raceRef.nameEn) or raceRef.token)
                                        .. " · " .. tostring((ns.isZh and classRef.nameZh or classRef.nameEn) or classRef.token),
                                    description = ns.T("This race cannot play this class.", "该种族无法选择该职业。"),
                                    width = 240,
                                }
                            end
                            local bucket = state.combos and state.combos[raceRef.token] and state.combos[raceRef.token][classRef.token]
                            local count = bucket and tonumber(bucket.count) or 0
                            return {
                                title = tostring((ns.isZh and raceRef.nameZh or raceRef.nameEn) or raceRef.token)
                                    .. " · " .. tostring((ns.isZh and classRef.nameZh or classRef.nameEn) or classRef.token),
                                description = ns.T("Click to view every character of this combination.",
                                    "点击查看该组合下的所有角色。"),
                                fields = {
                                    { label = ns.T("Characters", "角色"), value = tostring(count) },
                                },
                                width = 260,
                            }
                        end,
                        onClick = function()
                            ns.RosterQuickFilter = {
                                raceToken = raceRef.token,
                                classToken = classRef.token,
                            }
                            if type(API.OpenTab) == "function" then
                                API:OpenTab("characters")
                            end
                        end,
                    })
                    state.cells[race.token][class.token] = cell
                end
            end

            local function Update()
                local db = GetDB(ctx)
                local characters = BuildCharacterEntries(db)
                local data = CollectOverviewData(characters)
                state.combos = data.combos
                local coverage = data.coverage or { total = 0, covered = 0 }
                if state.summary then
                    state.summary:SetText(string.format(
                        ns.T("%d characters recorded · %d race-class combinations experienced · click a cell to view its characters",
                            "已记录 %d 个角色 · 已体验 %d 个种族职业组合 · 点击单元格查看对应角色"),
                        #characters, coverage.covered or 0))
                end
                local gameData = ns.GameData or {}
                for _, race in ipairs(gameData.races or {}) do
                    local raceCells = state.cells[race.token]
                    if raceCells then
                        for _, class in ipairs(gameData.classes or {}) do
                            local cell = raceCells[class.token]
                            if cell then
                                local valid = race.classes and race.classes[class.token] or false
                                local bucket = data.combos[race.token] and data.combos[race.token][class.token] or nil
                                local count = bucket and tonumber(bucket.count) or 0
                                if valid and count > 0 then
                                    local alpha = math.min(0.90, 0.36 + (count - 1) * 0.14)
                                    cell:SetColor(class.color, alpha)
                                    cell:SetText(tostring(count), "text")
                                    local rgb = class.color or {}
                                    local luminance = (tonumber(rgb[1]) or 0) * 0.299
                                        + (tonumber(rgb[2]) or 0) * 0.587
                                        + (tonumber(rgb[3]) or 0) * 0.114
                                    cell:SetTextColor(luminance > 0.56 and "accentText" or "text")
                                elseif valid then
                                    cell:SetColor(class.color, 0.13)
                                    cell:SetText("·", "muted")
                                else
                                    cell:SetColor("surfaceInset", 0.60)
                                    cell:SetText("", "muted")
                                end
                            end
                        end
                    end
                end
            end
            state.update = Update
            Update()
        end,
        refresh = function(panel, ctx)
            state.panel = panel
            state.ctx = ctx
            if state.update then
                state.update()
            end
        end,
    }
    view._state = state
    return view
end

-- Characters view -------------------------------------------------------------
local function BuildCharactersView()
    local state = {
        selectedKey = nil,
        values = {},
        detailValues = {},
        detailRegions = {},
        notesValue = nil,
        listView = nil,
        listHolder = nil,
        empty = nil,
        raceToken = nil,
        classToken = nil,
        sortMode = "default",
        onlyFavorites = false,
    }
    local sortLabels = {
        ["default"] = ns.T("Default", "默认"),
        name = ns.T("Name", "名称"),
        level = ns.T("Level", "等级"),
        ilvl = ns.T("Item Level", "物品等级"),
        gold = ns.T("Gold", "金币"),
        lastSeen = ns.T("Last Seen", "最近上线"),
    }
    local function ClassLabel(token)
        if type(token) ~= "string" or token == "" then
            return ns.T("Any", "不限")
        end
        local UI = ns.UI
        if UI and UI.Data and type(UI.Data.ClassInfo) == "function" then
            local ok, info = pcall(UI.Data.ClassInfo, token)
            if ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
                return info.name
            end
        end
        return token
    end
    local function RaceFilterLabel(token)
        if type(token) ~= "string" or token == "" then
            return ns.T("All", "全部")
        end
        local game = ns.GameData or {}
        for _, race in ipairs(game.races or {}) do
            if race.token == token then
                return ns.isZh and race.nameZh or race.nameEn
            end
        end
        return token
    end
    local function RaceIconSpecForFilter(token)
        local UI = ns.UI
        if UI and UI.Data and type(UI.Data.RaceIcon) == "function" and type(token) == "string" and token ~= "" then
            local ok, spec = pcall(UI.Data.RaceIcon, token)
            if ok then
                return spec
            end
        end
        return nil
    end
    local function FactionLabel(value)
        if value == "Alliance" then return ns.T("Alliance", "联盟") end
        if value == "Horde" then return ns.T("Horde", "部落") end
        return ns.T("All", "全部")
    end
    local function FactionIconSpec(value)
        local UI = ns.UI
        if UI and UI.Data and type(UI.Data.FactionIcon) == "function" then
            local ok, spec = pcall(UI.Data.FactionIcon, value)
            if ok then
                return spec
            end
        end
        return nil
    end
    local function ClassIconSpec(token, classID)
        local UI = ns.UI
        if UI and UI.Data and type(UI.Data.ClassInfo) == "function" then
            local ok, info = pcall(UI.Data.ClassInfo, token, classID)
            if ok and type(info) == "table" then
                return info.icon, info.color, info.name
            end
        end
        return nil
    end
    local function RaceLabel(entry)
        if type(entry.raceName) == "string" and entry.raceName ~= "" then
            return entry.raceName
        end
        local token = entry.raceFile
        if type(token) ~= "string" or token == "" then
            return "--"
        end
        local game = ns.GameData or {}
        for _, race in ipairs(game.races or {}) do
            if race.token == token then
                return ns.isZh and race.nameZh or race.nameEn
            end
        end
        return token
    end

    local function CharacterRowMetaText(entry)
        local level = math.floor(tonumber(entry.level) or 0)
        local parts = {
            string.format(ns.T("%d", "%d级"), level),
        }
        local UI = ns.UI
        local specID = tonumber(entry.specID)
        if specID and specID > 0 and UI and UI.Data
            and type(UI.Data.SpecName) == "function" then
            local ok, specName = pcall(UI.Data.SpecName, specID)
            local unknown = ns.T("Unknown", "未知")
            if ok and type(specName) == "string" and specName ~= ""
                and specName ~= unknown then
                parts[#parts + 1] = specName
            end
        end
        local token = entry.classToken ~= "" and entry.classToken or entry.classFile
        local classID = type(entry.raw) == "table" and tonumber(entry.raw.classID) or nil
        local _, _, className = ClassIconSpec(token, classID)
        if type(className) ~= "string" or className == "" then
            className = type(entry.class) == "string" and entry.class ~= "—"
                and entry.class or nil
        end
        if type(className) == "string" and className ~= "" then
            parts[#parts + 1] = className
        end
        return table.concat(parts, " ")
    end

    local function SaveNotes()
        local key = state.selectedKey
        local ctx = state.ctx
        local db = key and GetDB(ctx or {}) or nil
        local char = db and type(db.characters) == "table" and db.characters[key] or nil
        if type(char) ~= "table" then
            return false
        end
        local text = state.notesInput and state.notesInput:GetText() or ""
        text = tostring(text):gsub("^%s+", ""):gsub("%s+$", "")
        char.notes = text ~= "" and text or nil
        if state.notesInput then
            state.notesInput:SetText(text)
        end
        return true
    end

    local function SplitTags(text)
        local result, seen = {}, {}
        for token in tostring(text or ""):gmatch("[^,，]+") do
            token = token:gsub("^%s+", ""):gsub("%s+$", "")
            if token ~= "" and not seen[token] then
                seen[token] = true
                result[#result + 1] = token
            end
        end
        return result
    end

    local function SaveTags()
        local key = state.selectedKey
        local ctx = state.ctx
        local db = key and GetDB(ctx or {}) or nil
        local char = db and type(db.characters) == "table" and db.characters[key] or nil
        if type(char) ~= "table" then
            return false
        end
        local roster = ns.RosterService
        if not roster then
            local api = rawget(_G, "WarbandMateAPI")
            if api and type(api.GetService) == "function" then
                local ok, service = pcall(api.GetService, api, "roster")
                roster = ok and service or nil
            end
        end
        if type(roster) ~= "table" then
            return false
        end
        local altText = state.altTagsInput and state.altTagsInput:GetText() or ""
        local bankText = state.bankTagsInput and state.bankTagsInput:GetText() or ""
        if type(roster.SetAltGroups) == "function" then
            pcall(roster.SetAltGroups, roster, key, SplitTags(altText))
        end
        if type(roster.SetBankTypes) == "function" then
            pcall(roster.SetBankTypes, roster, key, SplitTags(bankText))
        end
        return true
    end

    local function UpdateDetail(entry)
        local UI = state.UI
        if not entry then
            for _, value in pairs(state.detailValues or {}) do
                if value.SetText then
                    if type(value.SetCopper) == "function" then
                        value:SetCopper(0)
                    else
                        value:SetText("--")
                    end
                end
            end
            if state.detailIcon then
                state.detailIcon:SetIcon(nil)
            end
            if state.detailName then
                state.detailName:SetText("--")
                UI:SetTextColor(state.detailName, "muted")
            end
            if state.detailSubtitle then
                state.detailSubtitle:SetText(ns.T("Select a character from the list.",
                    "请从列表中选择一个角色。"))
            end
            if state.detailBadge then
                state.detailBadge:SetText("--")
            end
            if state.notesInput then
                state.notesInput:SetText("")
                if state.notesInput.SetEnabled then
                    state.notesInput:SetEnabled(false)
                end
            end
            if state.notesSaveButton then
                state.notesSaveButton:SetEnabled(false)
            end
            if state.altTagsInput then
                state.altTagsInput:SetText("")
                if state.altTagsInput.SetEnabled then
                    state.altTagsInput:SetEnabled(false)
                end
            end
            if state.bankTagsInput then
                state.bankTagsInput:SetText("")
                if state.bankTagsInput.SetEnabled then
                    state.bankTagsInput:SetEnabled(false)
                end
            end
            if state.tagsSaveButton then
                state.tagsSaveButton:SetEnabled(false)
            end
            if state.favoriteButton then
                state.favoriteButton:SetLabel(ns.T("Favorite", "收藏"))
                state.favoriteButton:SetEnabled(false)
            end
            if state.deleteButton then
                state.deleteButton:SetEnabled(false)
            end
            return
        end
        local classInfo = UI.Data.ClassInfo(entry.classFile or entry.classToken, entry.classID)
        if state.detailIcon then
            state.detailIcon:SetIcon(classInfo.icon)
        end
        if state.detailName then
            state.detailName:SetText(tostring(entry.name or "--"))
            UI:SetTextColor(state.detailName, classInfo.color)
        end
        if state.detailSubtitle then
            local subtitleParts = {}
            local raceLabel = RaceLabel(entry)
            if raceLabel and raceLabel ~= "--" then
                subtitleParts[#subtitleParts + 1] = raceLabel
            end
            if entry.faction ~= "" then
                subtitleParts[#subtitleParts + 1] = FactionLabel(entry.faction)
            end
            if entry.class ~= "" then
                subtitleParts[#subtitleParts + 1] = entry.class
            else
                subtitleParts[#subtitleParts + 1] = classInfo.name
            end
            state.detailSubtitle:SetText(table.concat(subtitleParts, "  ·  "))
        end
        if state.detailBadge then
            state.detailBadge:SetText(string.format("%s %s", ns.T("Lv", "等级"), tostring(entry.level or 0)))
        end
        SetLabelText(state.detailValues.realm, entry.realm ~= "" and entry.realm or "--")
        SetLabelText(state.detailValues.level, tostring(entry.level or 0))
        SetLabelText(state.detailValues.ilvl, FormatIlvl(entry.ilvl))
        SetMoneyValue(state.detailValues.gold, entry.gold, UI)
        SetLabelText(state.detailValues.zone, entry.zone ~= "" and entry.zone or "--")
        SetLabelText(state.detailValues.lastSeen, FormatTimestamp(entry.lastSeen, ns.T("Never", "从未")))
        if state.notesInput then
            state.notesInput:SetText(entry.notes or "")
            if state.notesInput.SetEnabled then
                state.notesInput:SetEnabled(true)
            end
        end
        if state.notesSaveButton then
            state.notesSaveButton:SetEnabled(true)
        end
        if state.altTagsInput then
            state.altTagsInput:SetText(table.concat(entry.altGroups or {}, ", "))
            if state.altTagsInput.SetEnabled then
                state.altTagsInput:SetEnabled(true)
            end
        end
        if state.bankTagsInput then
            state.bankTagsInput:SetText(table.concat(entry.bankTypes or {}, ", "))
            if state.bankTagsInput.SetEnabled then
                state.bankTagsInput:SetEnabled(true)
            end
        end
        if state.tagsSaveButton then
            state.tagsSaveButton:SetEnabled(true)
        end
        if state.favoriteButton then
            state.favoriteButton:SetLabel(entry.favorite and ns.T("Unfavorite", "取消收藏") or ns.T("Favorite", "收藏"))
            state.favoriteButton:SetEnabled(true)
        end
        if state.deleteButton then
            state.deleteButton:SetEnabled(true)
        end
    end

    local function FilterAndSort(entries)
        local filtered = {}
        for _, entry in ipairs(entries) do
            local raceOK = not state.raceToken or entry.raceFile == state.raceToken
            local classOK = not state.classToken or entry.classToken == state.classToken
            local favOK = not state.onlyFavorites or entry.favorite
            if raceOK and classOK and favOK then
                filtered[#filtered + 1] = entry
            end
        end
        table.sort(filtered, function(a, b)
            if state.sortMode == "name" then
                return string.lower(a.name) < string.lower(b.name)
            elseif state.sortMode == "level" then
                if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
            elseif state.sortMode == "ilvl" then
                if (a.ilvl or 0) ~= (b.ilvl or 0) then return (a.ilvl or 0) > (b.ilvl or 0) end
            elseif state.sortMode == "gold" then
                if (a.gold or 0) ~= (b.gold or 0) then return (a.gold or 0) > (b.gold or 0) end
            elseif state.sortMode == "lastSeen" then
                if (a.lastSeen or 0) ~= (b.lastSeen or 0) then return (a.lastSeen or 0) > (b.lastSeen or 0) end
            else
                if a.favorite ~= b.favorite then return a.favorite end
                if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
            end
            return string.lower(a.name) < string.lower(b.name)
        end)
        return filtered
    end

    local function Update(panel, ctx)
        local db = GetDB(ctx)
        local entries = BuildCharacterEntries(db)
        local filtered = FilterAndSort(entries)
        if #entries == 0 then
            state.selectedKey = nil
            if state.listView then
                state.listView:SetData(filtered)
            end
            UpdateDetail(nil)
            return
        end
        local selected
        for _, entry in ipairs(filtered) do
            if entry.key == state.selectedKey then
                selected = entry
                break
            end
        end
        if not selected then
            selected = filtered[1]
            state.selectedKey = selected and selected.key or nil
        end
        if state.listView then
            state.listView:SetData(filtered)
        end
        UpdateDetail(selected)
    end

    local view = {
        id = "characters",
        title = ns.T("Characters", "角色"),
        create = function(panel, ctx)
            local UI = ns.UI
            state.panel = panel
            state.ctx = ctx
            state.UI = UI
            state.detailValues = {}
            state.detailRegions = {}

            local raceDropdown = UI:CreateDropdown(panel, {
                width = 140,
                x = 0,
                y = -2,
                items = function()
                    local items = { { value = "", text = ns.T("All", "全部"), selected = state.raceToken == nil } }
                    local game = ns.GameData or {}
                    for _, race in ipairs(game.races or {}) do
                        items[#items + 1] = {
                            value = race.token,
                            text = ns.isZh and race.nameZh or race.nameEn,
                            icon = RaceIconSpecForFilter(race.token),
                            selected = state.raceToken == race.token,
                        }
                    end
                    return items
                end,
                onChange = function(value)
                    state.raceToken = (type(value) == "string" and value ~= "") and value or nil
                    raceDropdown:SetText(ns.T("Race: ", "种族：") .. RaceFilterLabel(state.raceToken))
                    Update(panel, ctx)
                end,
            })
            raceDropdown:SetText(ns.T("Race: ", "种族：") .. ns.T("All", "全部"))
            state.raceDropdown = raceDropdown

            local classDropdown = UI:CreateDropdown(panel, {
                width = 140,
                x = 148,
                y = -2,
                items = function()
                    local items = { { value = "", text = ns.T("All", "全部"), selected = state.classToken == nil } }
                    local game = ns.GameData or {}
                    for _, class in ipairs(game.classes or {}) do
                        items[#items + 1] = {
                            value = class.token,
                            text = ns.isZh and class.nameZh or class.nameEn,
                            icon = ClassIconSpec(class.token, class.id),
                            selected = state.classToken == class.token,
                        }
                    end
                    return items
                end,
                onChange = function(value)
                    state.classToken = (type(value) == "string" and value ~= "") and value or nil
                    classDropdown:SetText(ns.T("Class: ", "职业：") ..
                        (state.classToken and ClassLabel(state.classToken) or ns.T("All", "全部")))
                    Update(panel, ctx)
                end,
            })
            classDropdown:SetText(ns.T("Class: ", "职业：") .. ns.T("All", "全部"))
            state.classDropdown = classDropdown

            local function ApplyQuickFilter()
                local quick = ns.RosterQuickFilter
                if type(quick) ~= "table" then
                    return
                end
                ns.RosterQuickFilter = nil
                state.raceToken = quick.raceToken
                state.raceDropdown:SetText(ns.T("Race: ", "种族：") .. RaceFilterLabel(state.raceToken))
                state.classToken = quick.classToken
                state.classDropdown:SetText(ns.T("Class: ", "职业：") .. (state.classToken and ClassLabel(state.classToken) or ns.T("All", "全部")))
            end
            state.applyQuickFilter = ApplyQuickFilter
            ApplyQuickFilter()

            local sortDropdown = UI:CreateDropdown(panel, {
                width = 150,
                x = 296,
                y = -2,
                items = function()
                    local items = {}
                    for _, key in ipairs({ "default", "name", "level", "ilvl", "gold", "lastSeen" }) do
                        items[#items + 1] = {
                            value = key,
                            text = sortLabels[key] or key,
                            selected = state.sortMode == key,
                        }
                    end
                    return items
                end,
                onChange = function(value)
                    state.sortMode = value or "default"
                    sortDropdown:SetText(ns.T("Sort: ", "排序：") .. (sortLabels[state.sortMode] or state.sortMode))
                    Update(panel, ctx)
                end,
            })
            sortDropdown:SetText(ns.T("Sort: ", "排序：") .. sortLabels[state.sortMode])

            UI:CreateCheckbox(panel, {
                x = 462,
                y = -3,
                checked = false,
                text = ns.T("Favorites only", "仅收藏"),
                labelWidth = 100,
                onChange = function(checked)
                    state.onlyFavorites = checked and true or false
                    Update(panel, ctx)
                end,
            })

            UI:CreateLabel(panel, {
                kind = "sectionTitle",
                text = ns.T("Characters", "角色列表"),
                x = 0,
                y = -38,
                width = 440,
            })
            local listHolder = UI:CreatePanel(panel, {
                width = 468,
                anchor = {
                    { "TOPLEFT", panel, "TOPLEFT", 0, -60 },
                    { "BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 0 },
                },
                variant = "transparent",
            })
            state.listHolder = listHolder

            local listView = UI:CreateList(listHolder, {
                rowHeight = 36,
                rowWidth = 448,
                rightInset = 20,
                emptyText = ns.T("No characters match these filters.", "没有符合筛选条件的角色。"),
                emptyX = 6,
                emptyY = -8,
                emptyWidth = 440,
                onSelect = function(entry)
                    if entry then
                        state.selectedKey = entry.key
                        UpdateDetail(entry)
                    end
                end,
                onBind = function(row, entry)
                    if not row.character then
                        row.character = UI:CreateCharacterRow(row, {
                            width = 448,
                            height = 32,
                            x = 0,
                            y = -2,
                            nameWidth = 108,
                            metaWidth = 174,
                            rightWidth = 118,
                            showLevel = true,
                            showRealm = false,
                            showItemLevel = false,
                            showGold = true,
                            onClick = function()
                                if row.currentEntry then
                                    state.selectedKey = row.currentEntry.key
                                    UpdateDetail(row.currentEntry)
                                end
                            end,
                        })
                    end
                    row.currentEntry = entry
                    if entry then
                        row.character:SetCharacter(BuildCharacterDisplay(entry))
                        row.character.metaLabel:SetText(CharacterRowMetaText(entry))
                        row.character.rightLabel:SetText(FormatMoneyText(UI, entry.gold))
                        row.character:SetSelected(entry.key == state.selectedKey)
                    end
                    row.onClick = function()
                        if row.currentEntry then
                            state.selectedKey = row.currentEntry.key
                            UpdateDetail(row.currentEntry)
                        end
                    end
                end,
            })
            state.listView = listView
            state.empty = listView.empty

            UI:CreateLabel(panel, {
                kind = "sectionTitle",
                text = ns.T("Character Details", "角色详情"),
                x = 492,
                y = -38,
                width = 440,
            })
            local heroHeight = 64
            local detailHero = UI:CreatePanel(panel, {
                width = 456,
                height = heroHeight,
                x = 492,
                y = -60,
                variant = "card",
            })
            state.detailHero = detailHero
            state.detailIcon = UI:CreateIcon(detailHero, {
                size = 36,
                point = "TOPLEFT",
                relativePoint = "TOPLEFT",
                x = 12,
                y = -14,
            })
            state.detailName = UI:CreateLabel(detailHero, {
                kind = "bodyStrong",
                text = "--",
                x = 62,
                y = -11,
                width = 300,
                wrap = false,
            })
            state.detailBadge = UI:CreateBadge(detailHero, {
                width = 68,
                height = 18,
                point = "TOPRIGHT",
                relativePoint = "TOPRIGHT",
                x = -12,
                y = -14,
                color = "accent",
            })
            state.detailBadge:SetText("--")
            state.detailSubtitle = UI:CreateLabel(detailHero, {
                kind = "secondary",
                color = "muted",
                text = "",
                x = 62,
                y = -33,
                width = 380,
                wrap = false,
            })
            local detailLabels = {
                { key = "realm", label = ns.T("Realm", "服务器") },
                { key = "level", label = ns.T("Level", "等级") },
                { key = "ilvl", label = ns.T("Item Level", "物品等级") },
                { key = "gold", label = ns.T("Gold", "金币"), money = true },
                { key = "zone", label = ns.T("Zone", "区域") },
                { key = "lastSeen", label = ns.T("Last Seen", "最近上线") },
            }
            local detailPadding = 10
            local detailRowHeight = 22
            local detailHeight = detailPadding * 2 + #detailLabels * detailRowHeight
            local detailY = -60 - heroHeight - 8
            local detailPanel = UI:CreatePanel(panel, {
                width = 456,
                height = detailHeight,
                x = 492,
                y = detailY,
                variant = "inset",
            })
            for index, item in ipairs(detailLabels) do
                local rowY = -detailPadding - (index - 1) * detailRowHeight
                UI:CreateLabel(detailPanel, {
                    kind = "label",
                    text = item.label,
                    x = detailPadding,
                    y = rowY,
                    width = 100,
                })
                if item.money then
                    state.detailValues[item.key] = UI:CreateMoneyFrame(detailPanel, {
                        width = 180,
                        height = 20,
                        x = 116,
                        y = rowY + 4,
                        align = "left",
                    })
                else
                    state.detailValues[item.key] = UI:CreateLabel(detailPanel, {
                        kind = "value",
                        text = "--",
                        x = 116,
                        y = rowY,
                        width = 320,
                    })
                end
            end

            local notesY = detailY - detailHeight - 12
            UI:CreateLabel(panel, {
                kind = "sectionTitle",
                text = ns.T("Notes", "备注"),
                x = 492,
                y = notesY,
                width = 440,
            })
            local notesInput
            notesInput = UI:CreateInput(panel, {
                width = 336,
                height = 22,
                x = 492,
                y = notesY - 28,
                placeholder = ns.T("Add a note, press Enter to save", "输入备注，按回车或保存按钮保存"),
                onEnter = function()
                    SaveNotes()
                end,
            })
            state.notesInput = notesInput
            state.notesSaveButton = UI:CreateButton(panel, {
                text = ns.T("Save Note", "保存备注"),
                width = 96,
                height = 22,
                x = 838,
                y = notesY - 28,
                onClick = function()
                    SaveNotes()
                end,
            })

            state.favoriteButton = UI:CreateButton(panel, {
                text = ns.T("Favorite", "收藏"),
                width = 120,
                height = 22,
                x = 492,
                y = notesY - 74,
                onClick = function()
                    local key = state.selectedKey
                    local db = GetDB(ctx)
                    local char = key and type(db.characters) == "table" and db.characters[key] or nil
                    if type(char) ~= "table" then
                        return
                    end
                    char.favorite = not IsFavorite(char)
                    state.selectedKey = key
                    Update(panel, ctx)
                end,
            })
            state.deleteButton = UI:CreateButton(panel, {
                text = ns.T("Remove Record", "删除记录"),
                width = 120,
                height = 22,
                x = 620,
                y = notesY - 74,
                onClick = function()
                    local key = state.selectedKey
                    local db = GetDB(ctx)
                    local char = key and type(db.characters) == "table" and db.characters[key] or nil
                    if type(char) ~= "table" then
                        return
                    end
                    UI:ShowConfirmDialog({
                        title = ns.T("Remove Record", "删除记录"),
                        message = string.format(ns.T("Remove %s from WarbandMate? This only deletes the local record.",
                            "要从 WarbandMate 中删除 %s 吗？这只会删除本地记录。"), tostring(char.name or key)),
                        confirmText = ns.T("Remove", "删除"),
                        danger = true,
                        onConfirm = function()
                            db.characters[key] = nil
                            if type(db.weekly) == "table" then
                                db.weekly[key] = nil
                            end
                            if ns.GameInfo then
                                ns.GameInfo:RefreshCharacterSummary("character_removed")
                            end
                            state.selectedKey = nil
                            Update(panel, ctx)
                        end,
                    })
                end,
            })
            state.altTagsInput = UI:CreateInput(panel, {
                width = 336,
                height = 22,
                x = 492,
                y = notesY - 108,
                placeholder = ns.T("Alt groups (comma separated)", "小号分组（逗号分隔）"),
                onEnter = function()
                    if SaveTags() then
                        Update(panel, ctx)
                    end
                end,
            })
            state.bankTagsInput = UI:CreateInput(panel, {
                width = 336,
                height = 22,
                x = 492,
                y = notesY - 136,
                placeholder = ns.T("Bank markers (comma separated)", "银行标记（逗号分隔）"),
                onEnter = function()
                    if SaveTags() then
                        Update(panel, ctx)
                    end
                end,
            })
            state.tagsSaveButton = UI:CreateButton(panel, {
                text = ns.T("Save Tags", "保存标签"),
                width = 96,
                height = 22,
                x = 838,
                y = notesY - 108,
                onClick = function()
                    if SaveTags() then
                        Update(panel, ctx)
                    end
                end,
            })
            Update(panel, ctx)
        end,
        refresh = function(panel, ctx)
            state.panel = panel
            state.ctx = ctx
            if state.applyQuickFilter then
                state.applyQuickFilter()
            end
            if state.listView then
                Update(panel, ctx)
            end
        end,
    }
    view._state = state
    return view
end

-- Name suggestions view -------------------------------------------------------

local function BuildNamesView()
    local catalog = ns.NameCatalog
    local state = {
        raceToken = nil,
        classToken = nil,
        selected = nil,
        entries = {},
    }
    local function RaceLabel(token)
        if type(token) ~= "string" or token == "" then
            return ns.T("Any", "不限")
        end
        local zhMap = {
            Human = "人类", Dwarf = "矮人", NightElf = "暗夜精灵", Gnome = "侏儒",
            Draenei = "德莱尼", Worgen = "狼人", Orc = "兽人", Undead = "亡灵",
            Tauren = "牛头人", Troll = "巨魔", BloodElf = "血精灵", Goblin = "地精",
            Pandaren = "熊猫人", DarkIronDwarf = "黑铁矮人", LightforgedDraenei = "光铸德莱尼",
            VoidElf = "虚空精灵", Nightborne = "夜之子", HighmountainTauren = "至高岭牛头人",
            MagharOrc = "玛格汉兽人", ZandalariTroll = "赞达拉巨魔", KulTiran = "库尔提拉斯人",
            Mechagnome = "机械侏儒", Vulpera = "狐人", Dracthyr = "龙希尔", Earthen = "土灵",
            Scourge = "被遗忘者",
        }
        if ns.isZh then
            return zhMap[token] or token
        end
        return token
    end
    local function FactionLabel(value)
        if value == "Alliance" then
            return ns.T("Alliance", "联盟")
        elseif value == "Horde" then
            return ns.T("Horde", "部落")
        elseif value == "Both" then
            return ns.T("Both", "双方")
        end
        return ns.T("Any", "不限")
    end
    local function ClassLabel(token)
        if type(token) ~= "string" or token == "" then
            return ns.T("Any", "不限")
        end
        local UI = ns.UI
        if UI and UI.Data and type(UI.Data.ClassInfo) == "function" then
            local ok, info = pcall(UI.Data.ClassInfo, token)
            if ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
                return info.name
            end
        end
        return token
    end
    local function FactionIconSpec(value)
        local UI = ns.UI
        if UI and UI.Data and type(UI.Data.FactionIcon) == "function" then
            local ok, spec = pcall(UI.Data.FactionIcon, value)
            if ok then
                return spec
            end
        end
        return nil
    end
    local function ClassIconSpec(token)
        local UI = ns.UI
        if UI and UI.Data and type(UI.Data.ClassInfo) == "function" then
            local ok, info = pcall(UI.Data.ClassInfo, token)
            if ok and type(info) == "table" then
                return info.icon
            end
        end
        return nil
    end
    local function RaceIconSpec(token)
        local UI = ns.UI
        if UI and UI.Data and type(UI.Data.RaceIcon) == "function" then
            local ok, spec = pcall(UI.Data.RaceIcon, token)
            if ok then
                return spec
            end
        end
        return nil
    end
    local function FormatClasses(entry)
        local parts = {}
        for _, token in ipairs(entry.classes or {}) do
            parts[#parts + 1] = ClassLabel(token)
        end
        if #parts == 0 then
            return ns.T("Any", "不限")
        end
        return table.concat(parts, " / ")
    end
    local function FormatClassesWithMarkup(entry)
        local UI = ns.UI
        local parts = {}
        for _, token in ipairs(entry.classes or {}) do
            local label = ClassLabel(token)
            local markup = UI and type(UI.IconMarkup) == "function"
                and UI:IconMarkup(ClassIconSpec(token), 14) or ""
            if markup ~= "" then
                parts[#parts + 1] = markup .. " " .. label
            else
                parts[#parts + 1] = label
            end
        end
        if #parts == 0 then
            return ns.T("Any", "不限")
        end
        return table.concat(parts, " / ")
    end
    local function FilterEntries()
        if not catalog or type(catalog.GetFiltered) ~= "function" then
            return {}
        end
        local entries = catalog:GetFiltered("All", "All", state.classToken, "All")
        if not state.raceToken then
            return entries
        end
        local filtered = {}
        for _, entry in ipairs(entries) do
            if entry.race == state.raceToken then
                filtered[#filtered + 1] = entry
            end
        end
        return filtered
    end

    local view = {
        id = "names",
        title = ns.T("Names", "起名"),
        create = function(panel, ctx)
            local UI = ns.UI
            local dimensionLabels = {
                All = ns.T("All", "全部"),
                faction = catalog and catalog:GetDimensionLabel("faction") or ns.T("Faction", "阵营"),
                order = catalog and catalog:GetDimensionLabel("order") or ns.T("Order", "关系"),
                lore = catalog and catalog:GetDimensionLabel("lore") or ns.T("Lore", "背景故事"),
                ["class"] = catalog and catalog:GetDimensionLabel("class") or ns.T("Class theme", "职业主题"),
                stealth = catalog and catalog:GetDimensionLabel("stealth") or ns.T("Stealth theme", "潜行寓意"),
            }
            local listView
            local detail = {}
            state.detail = detail
            local function UpdateDetail(entry)
                if not detail.title then
                    return
                end
                if not entry then
                    detail.title:SetText(ns.T("Select a name to see why it fits.", "选择一个名字查看推荐理由。"))
                    detail.sub:SetText("")
                    for index, value in ipairs(detail.values or {}) do
                        value:SetText("")
                        if detail.valueIcons and detail.valueIcons[index] then
                            detail.valueIcons[index]:SetIcon(nil)
                        end
                    end
                    detail.loreValue:SetText("")
                    detail.reasonValue:SetText("")
                    detail.copyButton:SetEnabled(false)
                    return
                end
                detail.title:SetText((entry.name or "") .. ((entry.zh and entry.zh ~= "") and ("  ·  " .. entry.zh) or ""))
                detail.sub:SetText(entry.meaning or "")
                local fields = {
                    { ns.T("Faction", "阵营"), FactionLabel(entry.faction) },
                    { ns.T("Suggested race", "推荐种族"), RaceLabel(entry.race) },
                    { ns.T("Culture", "文化"), catalog:GetCultureName(entry.culture or "") },
                    { ns.T("Theme", "主题"), dimensionLabels[entry.dimension] or entry.dimension or "" },
                    { ns.T("Suggested class", "推荐职业"), FormatClassesWithMarkup(entry) },
                    { ns.T("Organization", "组织"), entry.organization or ns.T("None", "无") },
                }
                for index, value in ipairs(detail.values or {}) do
                    local field = fields[index]
                    value:SetText(field and tostring(field[2] or "") or "")
                end
                if detail.valueIcons then
                    if detail.valueIcons[1] then
                        detail.valueIcons[1]:SetIcon(FactionIconSpec(entry.faction))
                    end
                    if detail.valueIcons[2] then
                        detail.valueIcons[2]:SetIcon(RaceIconSpec(entry.race))
                    end
                end
                detail.loreValue:SetText(entry.lore or ns.T("None", "无"))
                detail.reasonValue:SetText(entry.reason or "")
                detail.copyButton:SetEnabled(true)
            end
            local function Refresh()
                state.entries = FilterEntries()
                if listView then
                    listView:SetData(state.entries)
                end
                local selected = state.selected
                local found = false
                for _, entry in ipairs(state.entries) do
                    if selected and entry.name == selected.name then
                        found = true
                        break
                    end
                end
                if not found then
                    selected = state.entries[1]
                    state.selected = selected
                end
                UpdateDetail(selected)
                if detail.count then
                    detail.count:SetText(string.format(ns.T("%d names", "%d 个名字"), #state.entries))
                end
            end

            local raceDropdown = UI:CreateDropdown(panel, {
                width = 150,
                x = 0,
                y = -2,
                items = function()
                    local items = { { value = "", text = ns.T("All", "全部"), selected = state.raceToken == nil } }
                    local seenRaces, ordered = {}, {}
                    for _, entry in ipairs((catalog and catalog.entries) or {}) do
                        local token = entry.race
                        if type(token) == "string" and token ~= "" and not seenRaces[token] then
                            seenRaces[token] = true
                            ordered[#ordered + 1] = token
                        end
                    end
                    table.sort(ordered, function(a, b)
                        return string.lower(RaceLabel(a)) < string.lower(RaceLabel(b))
                    end)
                    for _, token in ipairs(ordered) do
                        items[#items + 1] = {
                            value = token,
                            text = RaceLabel(token),
                            icon = RaceIconSpec(token),
                            selected = state.raceToken == token,
                        }
                    end
                    return items
                end,
                onChange = function(value)
                    state.raceToken = (type(value) == "string" and value ~= "") and value or nil
                    raceDropdown:SetText(ns.T("Race: ", "种族：") ..
                        (state.raceToken and RaceLabel(state.raceToken) or ns.T("All", "全部")))
                    Refresh()
                end,
            })
            raceDropdown:SetText(ns.T("Race: ", "种族：") .. ns.T("All", "全部"))

            local classDropdown = UI:CreateDropdown(panel, {
                width = 160,
                x = 158,
                y = -2,
                items = function()
                    local items = { { value = "", text = ns.T("All", "全部"), selected = state.classToken == nil } }
                    for _, token in ipairs({
                        "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT",
                        "SHAMAN", "MAGE", "WARLOCK", "MONK", "DRUID", "DEMONHUNTER", "EVOKER",
                    }) do
                        items[#items + 1] = {
                            value = token,
                            text = ClassLabel(token),
                            icon = ClassIconSpec(token),
                            selected = state.classToken == token,
                        }
                    end
                    return items
                end,
                onChange = function(value)
                    state.classToken = (type(value) == "string" and value ~= "") and value or nil
                    classDropdown:SetText(ns.T("Class: ", "职业：") ..
                        (state.classToken and ClassLabel(state.classToken) or ns.T("All", "全部")))
                    Refresh()
                end,
            })
            classDropdown:SetText(ns.T("Class: ", "职业：") .. ns.T("All", "全部"))

            UI:CreateButton(panel, {
                text = ns.T("Copy All", "复制全部"),
                width = 100,
                height = 22,
                point = "TOPRIGHT",
                relativeTo = panel,
                relativePoint = "TOPRIGHT",
                x = 0,
                y = -2,
                onClick = function()
                    local names = {}
                    for _, entry in ipairs(state.entries) do
                        names[#names + 1] = tostring(entry.name or "")
                    end
                    if ctx and ctx.Copy and #names > 0 then
                        ctx:Copy(table.concat(names, "\n"))
                    end
                end,
            })
            detail.count = UI:CreateLabel(panel, {
                kind = "secondary",
                color = "muted",
                text = "",
                point = "TOPRIGHT",
                relativeTo = panel,
                relativePoint = "TOPRIGHT",
                x = -112,
                y = -8,
                width = 170,
                align = "right",
            })

            UI:CreateLabel(panel, {
                kind = "sectionTitle",
                text = ns.T("Name List", "名字列表"),
                x = 0,
                y = -42,
                width = 440,
            })
            local listHolder = UI:CreatePanel(panel, {
                width = 468,
                anchor = {
                    { "TOPLEFT", panel, "TOPLEFT", 0, -64 },
                    { "BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 0 },
                },
                variant = "transparent",
            })
            listView = UI:CreateList(listHolder, {
                rowHeight = 30,
                rowWidth = 448,
                rightInset = 20,
                emptyText = ns.T("No names match these filters.", "没有符合筛选条件的名字。"),
                emptyX = 6,
                emptyY = -10,
                emptyWidth = 420,
                onSelect = function(entry)
                    state.selected = entry
                    UpdateDetail(entry)
                end,
                onBind = function(row, entry)
                    if not row.name then
                        row.name = UI:CreateLabel(row, {
                            kind = "bodyStrong",
                            color = "value",
                            x = 8,
                            y = -7,
                            width = 120,
                            wrap = false,
                        })
                        row.meaning = UI:CreateLabel(row, {
                            kind = "secondary",
                            color = "muted",
                            x = 136,
                            y = -8,
                            width = 292,
                            wrap = false,
                        })
                    end
                    if entry then
                        row.name:SetText(tostring(entry.name or ""))
                        local zh = entry.zh and entry.zh ~= "" and (entry.zh .. " ") or ""
                        row.meaning:SetText(zh .. tostring(entry.meaning or ""))
                    else
                        row.name:SetText("")
                        row.meaning:SetText("")
                    end
                end,
            })

            detail.panel = UI:CreatePanel(panel, {
                width = 456,
                anchor = {
                    { "TOPLEFT", panel, "TOPLEFT", 492, -64 },
                    { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0 },
                },
                variant = "inset",
            })
            detail.title = UI:CreateLabel(detail.panel, {
                kind = "sectionTitle",
                text = "",
                x = 14,
                y = -12,
                width = 428,
                wrap = false,
            })
            detail.sub = UI:CreateLabel(detail.panel, {
                kind = "secondary",
                color = "muted",
                text = "",
                x = 14,
                y = -34,
                width = 428,
                wrap = true,
            })
            detail.values = {}
            detail.valueIcons = {}
            local fieldDefs = {
                { ns.T("Faction", "阵营"), -64 },
                { ns.T("Suggested race", "推荐种族"), -86 },
                { ns.T("Culture", "文化"), -108 },
                { ns.T("Theme", "主题"), -130 },
                { ns.T("Suggested class", "推荐职业"), -152 },
                { ns.T("Organization", "组织"), -174 },
            }
            for index, def in ipairs(fieldDefs) do
                UI:CreateLabel(detail.panel, {
                    kind = "label",
                    text = def[1],
                    x = 14,
                    y = def[2],
                    width = 100,
                    wrap = false,
                })
                local iconField = index == 1 or index == 2
                if iconField then
                    detail.valueIcons[index] = UI:CreateIcon(detail.panel, {
                        size = 16,
                        point = "TOPLEFT",
                        relativePoint = "TOPLEFT",
                        x = 122,
                        y = def[2] - 1,
                    })
                end
                detail.values[index] = UI:CreateLabel(detail.panel, {
                    kind = "value",
                    text = "",
                    x = iconField and 144 or 122,
                    y = def[2],
                    width = iconField and 298 or 320,
                    wrap = false,
                })
            end
            UI:CreateLabel(detail.panel, {
                kind = "label",
                text = ns.T("Lore", "背景故事"),
                x = 14,
                y = -202,
                width = 100,
            })
            detail.loreValue = UI:CreateLabel(detail.panel, {
                kind = "body",
                text = "",
                x = 14,
                y = -222,
                width = 428,
                wrap = true,
            })
            UI:CreateLabel(detail.panel, {
                kind = "label",
                text = ns.T("Reason", "推荐理由"),
                x = 14,
                y = -274,
                width = 100,
            })
            detail.reasonValue = UI:CreateLabel(detail.panel, {
                kind = "body",
                text = "",
                x = 14,
                y = -294,
                width = 428,
                wrap = true,
            })
            detail.copyButton = UI:CreateButton(detail.panel, {
                text = ns.T("Copy Name", "复制名字"),
                width = 120,
                height = 22,
                point = "BOTTOMLEFT",
                relativeTo = detail.panel,
                relativePoint = "BOTTOMLEFT",
                x = 14,
                y = 14,
                onClick = function()
                    local entry = state.selected
                    if entry and ctx and ctx.Copy then
                        ctx:Copy(tostring(entry.name or ""))
                    end
                end,
            })

            Refresh()
        end,
        refresh = function(panel, ctx)
            -- Filter state is local and refreshed on interaction.
        end,
    }
    view._state = state
    return view
end

-- Gold view -------------------------------------------------------------------
local function BuildGoldExportText(db, UI)
    local characters = BuildCharacterEntries(db)
    local totalGold = 0
    for _, char in ipairs(characters) do
        totalGold = totalGold + char.gold
    end
    local lines = {}
    lines[#lines + 1] = "WarbandMate - " .. ns.T("Gold Ledger", "金币记录")
    lines[#lines + 1] = ns.T("Total Gold: ", "金币总额：") .. FormatMoneyText(UI, totalGold)

    local identity = GetPlayerIdentity()
    if identity then
        local char = type(db.characters) == "table" and db.characters[identity.key] or nil
        if type(char) == "table" then
            lines[#lines + 1] = ns.T("Current Character: ", "当前角色：")
                .. tostring(char.name or identity.name)
                .. " (" .. FormatMoneyText(UI, char.gold or 0) .. ")"
        end
    end

    local ledger = type(db.goldLedger) == "table" and db.goldLedger or {}
    local entries = type(ledger.entries) == "table" and ledger.entries or {}
    lines[#lines + 1] = ""
    lines[#lines + 1] = ns.T("Recent Ledger Entries:", "最近记录：")
    if #entries == 0 then
        lines[#lines + 1] = ns.T("(none)", "（无）")
    else
        for index = #entries, 1, -1 do
            local entry = entries[index]
            if type(entry) == "table" then
                lines[#lines + 1] = string.format("%s | %s | %s",
                    FormatTimestamp(tonumber(entry.time) or 0, "—"),
                    tostring(entry.name or entry.key or "?"),
                    FormatMoneyText(UI, entry.gold))
            end
        end
    end
    return table.concat(lines, "\n")
end

local function BuildGoldView()
    local state = { values = {}, listView = nil, listHolder = nil, empty = nil }

    local function Update(panel, ctx)
        local UI = ns.UI
        local db = GetDB(ctx)
        local characters = BuildCharacterEntries(db)
        local totalGold = 0
        local richestName = nil
        local richestGold = -1
        local currentName = nil
        local currentGold = nil

        local identity = GetPlayerIdentity()
        local currentKey = identity and identity.key or nil
        if identity then
            currentName = identity.name
        end
        for _, char in ipairs(characters) do
            totalGold = totalGold + char.gold
            if char.gold > richestGold then
                richestGold = char.gold
                richestName = char.name
            end
            if currentKey and char.key == currentKey then
                currentName = char.name
                currentGold = char.gold
            end
        end
        if currentGold == nil and currentKey and type(db.characters) == "table" then
            local rawChar = db.characters[currentKey]
            if type(rawChar) == "table" then
                currentGold = tonumber(rawChar.gold)
                if not currentName and rawChar.name then
                    currentName = tostring(rawChar.name)
                end
            end
        end

        local ledger = type(db.goldLedger) == "table" and db.goldLedger or {}
        local rawEntries = type(ledger.entries) == "table" and ledger.entries or {}
        local entries = {}
        for index = #rawEntries, 1, -1 do
            local entry = rawEntries[index]
            if type(entry) == "table" then
                local rawChar = entry.key and type(db.characters) == "table" and db.characters[entry.key] or nil
                if type(rawChar) ~= "table" then
                    rawChar = nil
                end
                entries[#entries + 1] = {
                    key = entry.key,
                    name = tostring(entry.name or entry.key or "?"),
                    gold = tonumber(entry.gold) or 0,
                    time = tonumber(entry.time) or 0,
                    source = entry.source,
                    classFile = rawChar and rawChar.classFile or nil,
                    classToken = rawChar and rawChar.classToken or nil,
                    classID = rawChar and rawChar.classID or nil,
                    className = rawChar and rawChar.className or nil,
                }
            end
        end

        SetMoneyValue(state.values.total, totalGold, UI)
        SetLabelText(state.values.current, currentName or "—")
        if currentGold ~= nil then
            SetMoneyValue(state.values.currentGold, currentGold, UI)
        elseif state.values.currentGold and state.values.currentGold.label then
            SetLabelText(state.values.currentGold.label, "—")
        else
            SetLabelText(state.values.currentGold, "—")
        end
        SetLabelText(state.values.richest, richestName or "—")
        SetLabelText(state.values.tracked, tostring(#characters))
        SetLabelText(state.values.ledger, tostring(#entries))

        if state.listView then
            state.listView:SetData(entries)
        end
    end

    local view = {
        id = "gold",
        title = ns.T("Balance", "余额总览"),
        create = function(panel, ctx)
            local UI = ns.UI
            state.panel = panel
            state.ctx = ctx
            state.values = {}

            RecordGoldSnapshot({ source = "refresh" }, GetDB(ctx))

            local leftPanel = UI:CreatePanel(panel, {
                width = 468,
                anchor = {
                    { "TOPLEFT", panel, "TOPLEFT", 0, 0 },
                    { "BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 0 },
                },
                variant = "transparent",
            })
            UI:CreateLabel(leftPanel, {
                kind = "sectionTitle",
                text = ns.T("Warband Totals", "战团金币"),
                x = 0,
                y = 0,
                width = 460,
            })
            local _, values = CreateStatList(leftPanel, UI, {
                width = 468,
                x = 0,
                y = -26,
                rows = {
                    { key = "total", label = ns.T("Total Gold", "金币总额"), money = true },
                    { key = "current", label = ns.T("Current Character", "当前角色") },
                    { key = "currentGold", label = ns.T("Current Character Gold", "当前角色金币"), money = true },
                    { key = "richest", label = ns.T("Richest Character", "最富有角色") },
                    { key = "tracked", label = ns.T("Characters Tracked", "已记录角色") },
                    { key = "ledger", label = ns.T("Ledger Entries", "记录条数") },
                },
            })
            state.values = values

            UI:CreateButton(leftPanel, {
                text = ns.T("Refresh", "刷新"),
                width = 112,
                height = 22,
                x = 0,
                y = -202,
                onClick = function()
                    local recorded = RecordGoldSnapshot({ source = "manual", force = true }, GetDB(ctx))
                    Update(panel, ctx)
                    if not recorded and ctx and ctx.Print then
                        ctx:Print(ns.T("Unable to read current character data.", "无法读取当前角色数据。"))
                    end
                    if type(API.RequestRefresh) == "function" then
                        API:RequestRefresh()
                    end
                end,
            })
            UI:CreateButton(leftPanel, {
                text = ns.T("Export / Copy", "导出/复制"),
                width = 132,
                height = 22,
                x = 122,
                y = -202,
                onClick = function()
                    if ctx and ctx.Copy then
                        ctx:Copy(BuildGoldExportText(GetDB(ctx), UI))
                    end
                end,
            })

            UI:CreateLabel(panel, {
                kind = "sectionTitle",
                text = ns.T("Recent Ledger", "最近记录"),
                x = 492,
                y = 0,
                width = 440,
            })
            local listHolder = UI:CreatePanel(panel, {
                anchor = {
                    { "TOPLEFT", panel, "TOPLEFT", 492, -28 },
                    { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0 },
                },
                variant = "transparent",
            })
            state.listHolder = listHolder

            local listView = UI:CreateList(listHolder, {
                rowHeight = 36,
                rowWidth = 436,
                rightInset = 20,
                emptyText = ns.T("No gold records yet. Log in or click Refresh to record the current character.",
                    "尚无金币记录。请登录角色或点击刷新以记录当前角色。"),
                emptyX = 6,
                emptyY = -14,
                emptyWidth = 420,
                onBind = function(row, entry)
                    if not row.character then
                        row.character = UI:CreateCharacterRow(row, {
                            width = 436,
                            height = 32,
                            x = 0,
                            y = -2,
                            showLevel = false,
                            showRealm = false,
                            showItemLevel = false,
                            showGold = false,
                            nameWidth = 140,
                            rightWidth = 150,
                        })
                    end
                    if entry then
                        row.character:SetCharacter({
                            name = entry.name,
                            classFile = entry.classFile,
                            classToken = entry.classToken,
                            classID = entry.classID,
                            className = entry.className,
                            meta = FormatTimestamp(entry.time, "—"),
                            rightText = FormatMoneyText(UI, entry.gold),
                        })
                    else
                        row.character:SetCharacter({ name = "", meta = "", rightText = "" })
                    end
                end,
            })
            state.listView = listView
            state.empty = listView.empty

            Update(panel, ctx)
        end,
        refresh = function(panel, ctx)
            state.panel = panel
            state.ctx = ctx
            RecordGoldSnapshot({ source = "refresh" }, GetDB(ctx))
            if state.listView then
                Update(panel, ctx)
            end
        end,
    }
    return view
end

-- Snapshot scanner events -----------------------------------------------------
local scannerTokens = {}
local scannerRegistered = {}

local function OnScannerEvent(event)
    local now = Now()
    local identity = GetPlayerIdentity()
    local key = identity and identity.key or nil
    local coalesce = event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD"
        or event == "ZONE_CHANGED_NEW_AREA"
    if coalesce and key and key == lastSnapshotKey and now > 0 and lastSnapshotAt > 0
        and now - lastSnapshotAt >= 0 and now - lastSnapshotAt < 3 then
        return
    end
    local recorded = RecordCharacterSnapshot({ source = "event" })
    if recorded and type(API.RequestRefresh) == "function" then
        pcall(API.RequestRefresh, API)
    end
end

local function RegisterScannerEvents()
    if type(API.RegisterEvent) ~= "function" then
        return
    end
    local events = { "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_LEVEL_UP", "PLAYER_SPECIALIZATION_CHANGED" }
    for _, event in ipairs(events) do
        if not scannerRegistered[event] then
            local ok, token = pcall(API.RegisterEvent, API, event, OnScannerEvent)
            if ok and token then
                scannerRegistered[event] = token
                scannerTokens[#scannerTokens + 1] = token
            end
        end
    end
    if not scannerRegistered["QUEST_LOG_UPDATE"] then
        local ok, token = pcall(API.RegisterEvent, API, "QUEST_LOG_UPDATE", function()
            local db = EnsureDB(ns.db)
            if not db then
                return
            end
            local identity = GetPlayerIdentity()
            if not identity then
                return
            end
            local char = db.characters[identity.key]
            if type(char) ~= "table" then
                return
            end
            local info = {}
            CollectCurrentQuestLog(info)
            if type(info.questLog) ~= "table" then
                return
            end
            MergeQuestTitles(db, info)
            char.questLog = info.questLog
            if type(API.RequestRefresh) == "function" then
                pcall(API.RequestRefresh, API)
            end
        end)
        if ok and token then
            scannerRegistered["QUEST_LOG_UPDATE"] = token
            scannerTokens[#scannerTokens + 1] = token
        end
    end
end

local function UnregisterScannerEvents()
    if type(API.UnregisterEvent) == "function" then
        for _, token in ipairs(scannerTokens) do
            pcall(API.UnregisterEvent, API, token)
        end
    end
    scannerTokens = {}
    scannerRegistered = {}
end

-- Shared roster snapshot service (consumed by Summary and other roster views).
local RosterService = {
    GetEntries = function(self)
        local db = EnsureDB(ns.db)
        if not db then
            return {}
        end
        return ns.CopyTable(BuildCharacterEntries(db))
    end,
    GetCharacter = function(self, key)
        local db = EnsureDB(ns.db)
        local char = db and type(db.characters) == "table" and db.characters[key] or nil
        return char and ns.CopyTable(char) or nil
    end,
    Refresh = function(self, opts)
        return RecordCharacterSnapshot(type(opts) == "table" and opts or { source = "api" }, EnsureDB(ns.db))
    end,
    GetReputationFactions = function(self)
        local db = EnsureDB(ns.db)
        if db and type(db.reputationFactions) == "table" then
            return ns.CopyTable(db.reputationFactions)
        end
        return {}
    end,
    GetAccountReputations = function(self)
        local db = EnsureDB(ns.db)
        if db and type(db.accountReputations) == "table" then
            return ns.CopyTable(db.accountReputations)
        end
        return {}
    end,
    GetQuestTitles = function(self)
        local db = EnsureDB(ns.db)
        if db and type(db.questTitles) == "table" then
            return ns.CopyTable(db.questTitles)
        end
        return {}
    end,
    GetRevision = function(self)
        local db = EnsureDB(ns.db)
        return db and tonumber(db.revision or db.rosterRevision) or 0
    end,
    GetAltGroups = function(self, key)
        local db = EnsureDB(ns.db)
        local char = db and type(db.characters) == "table" and db.characters[key] or nil
        return CopyCharacterTags(char and char.altGroups)
    end,
    SetAltGroups = function(self, key, list)
        local db = EnsureDB(ns.db)
        local char = db and type(db.characters) == "table" and db.characters[key] or nil
        if type(char) ~= "table" then
            return false
        end
        local groups = NormalizeCharacterTags(list)
        char.altGroups = #groups > 0 and groups or nil
        char.tagsUpdatedAt = Now()
        db.revision = (tonumber(db.revision) or 0) + 1
        return true, CopyCharacterTags(char.altGroups)
    end,
    GetBankTypes = function(self, key)
        local db = EnsureDB(ns.db)
        local char = db and type(db.characters) == "table" and db.characters[key] or nil
        return CopyCharacterTags(char and char.bankTypes)
    end,
    SetBankTypes = function(self, key, list)
        local db = EnsureDB(ns.db)
        local char = db and type(db.characters) == "table" and db.characters[key] or nil
        if type(char) ~= "table" then
            return false
        end
        local types = NormalizeCharacterTags(list)
        char.bankTypes = #types > 0 and types or nil
        char.tagsUpdatedAt = Now()
        db.revision = (tonumber(db.revision) or 0) + 1
        return true, CopyCharacterTags(char.bankTypes)
    end,
}
API:RegisterService("roster", 1, RosterService)
ns.RosterService = RosterService

-- Module definitions ----------------------------------------------------------
API:DefineModule({
    id = "overview",
    api = 1,
    title = ns.T("Class Distribution", "职业分布"),
    description = ns.T("Class and specialization distribution across the warband, with character counts on every class card and specialization chip.",
        "展示战团的职业与专精分布，每张职业卡片和专精胶囊都显示角色数量。"),
    category = "character",
    group = "warband",
    order = 10,
    keywords = { "overview", "class", "distribution", "warband", "summary", "总览", "职业分布", "战团", "统计" },
    hasSettings = false,
    views = { BuildOverviewView() },
})

API:DefineModule({
    id = "matrix",
    api = 1,
    title = ns.T("Race Distribution", "种族分布"),
    description = ns.T("Explore race and class combinations and jump to every character of a combination; duplicates are counted.",
        "以种族与职业组合表格展示分布，点击单元格查看该组合下的所有角色；重复角色同样完整计入。"),
    category = "character",
    group = "warband",
    order = 15,
    keywords = { "matrix", "class", "race", "explore", "种族", "种族分布", "职业", "组合", "探索" },
    hasSettings = false,
    views = { BuildMatrixView() },
})

API:DefineModule({
    id = "characters",
    api = 1,
    title = ns.T("Warband Characters", "战团角色"),
    description = ns.T("Browse every character in your warband by race and class and inspect its stored details.",
        "按种族与职业浏览战团中的每个角色并查看详细信息。"),
    category = "character",
    order = 30,
    keywords = { "characters", "roster", "角色", "战团" },
    hasSettings = false,
    views = { BuildCharactersView() },
    OnEnable = function(module)
        RegisterScannerEvents()
        local function scanLogin()
            if module._enabled then
                OnScannerEvent("PLAYER_LOGIN")
            end
        end
        if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
            -- Defer the login snapshot out of the PLAYER_LOGIN frame; the
            -- PLAYER_ENTERING_WORLD event coalesces with this scan if it wins.
            C_Timer.After(1.0, scanLogin)
        else
            scanLogin()
        end
    end,
    OnDisable = function(module)
        UnregisterScannerEvents()
    end,
})

API:DefineModule({
    id = "names",
    api = 1,
    title = ns.T("Name Suggestions", "命名建议"),
    description = ns.T("Browse lore-flavored name ideas by race and class.",
        "按种族与职业浏览带有世界观风格的命名建议。"),
    category = "character",
    order = 50,
    keywords = { "names", "name", "suggestions", "命名", "角色名" },
    hasSettings = false,
    views = { BuildNamesView() },
})

API:DefineModule({
    id = "gold",
    api = 1,
    title = ns.T("Gold", "金币"),
    description = ns.T("Review warband gold balances and refresh the current character's balance snapshot.",
        "查看战团金币余额并刷新当前角色的余额快照。"),
    category = "items",
    group = "economy",
    order = 50,
    keywords = { "gold", "money", "balance", "金币", "余额" },
    hasSettings = false,
    views = { BuildGoldView() },
})