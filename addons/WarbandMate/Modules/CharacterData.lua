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
    copper = tonumber(copper) or 0
    if UI and type(UI.FormatMoney) == "function" then
        local ok, text = pcall(UI.FormatMoney, UI, copper)
        if ok and text ~= nil then
            return tostring(text)
        end
    end
    return string.format("%d%s", math.floor(copper), ns.T("c", "铜"))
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
    char.lastSeen = now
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
    ApplyCharacterInfo(char, info, now)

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
    ApplyCharacterInfo(char, info, now)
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
                lastSeen = tonumber(char.lastSeen) or 0,
                favorite = IsFavorite(char),
                notes = CharacterNotesText(char),
                raw = char,
                faction = type(char.faction) == "string" and char.faction or "",
                raceFile = type(char.raceFile) == "string" and char.raceFile or "",
                raceName = type(char.raceName) == "string" and char.raceName or "",
                classToken = type(char.classToken) == "string" and string.upper(char.classToken) or "",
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

local function MergeWeeklyEntry(key, base, weekly)
    base = type(base) == "table" and base or {}
    weekly = type(weekly) == "table" and weekly or {}
    local name = weekly.name or base.name
    if type(name) ~= "string" or name == "" then
        name = tostring(key)
    end
    local classText = weekly.class or weekly.className or base.class or base.className or base.classToken
    if type(classText) ~= "string" then
        classText = ""
    end
    local zone = weekly.zone or base.zone
    if type(zone) ~= "string" then
        zone = ""
    end
    local realm = weekly.realm or base.realm
    if type(realm) ~= "string" then
        realm = ""
    end
    return {
        key = key,
        name = name,
        realm = realm,
        class = classText,
        classFile = type(base.classFile) == "string" and base.classFile or nil,
        classToken = (type(base.classToken) == "string" and base.classToken)
            or (type(weekly.classToken) == "string" and weekly.classToken) or nil,
        classID = tonumber(weekly.classID or base.classID),
        level = tonumber(weekly.level or base.level) or 0,
        ilvl = tonumber(weekly.ilvl or base.ilvl) or 0,
        gold = tonumber(weekly.gold or base.gold) or 0,
        zone = zone,
        updated = tonumber(weekly.updated or weekly.lastSeen or weekly.timestamp or base.lastSeen) or 0,
    }
end

local function BuildWeeklyEntries(db)
    local list = {}
    local seen = {}
    local weeklyTable = type(db.weekly) == "table" and db.weekly or {}
    local characters = type(db.characters) == "table" and db.characters or {}
    for key, record in pairs(weeklyTable) do
        if type(record) == "table" then
            list[#list + 1] = MergeWeeklyEntry(key, characters[key], record)
            seen[key] = true
        end
    end
    for key, char in pairs(characters) do
        if not seen[key] and type(char) == "table" and type(char.weekly) == "table" then
            list[#list + 1] = MergeWeeklyEntry(key, char, char.weekly)
            seen[key] = true
        end
    end
    table.sort(list, function(a, b)
        if a.updated ~= b.updated then
            return a.updated > b.updated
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

local function CurrentWeeklyDisplay(db, entries)
    local identity = GetPlayerIdentity()
    local key = identity and identity.key
    if key then
        local char = type(db.characters) == "table" and db.characters[key] or nil
        local weekly = type(db.weekly) == "table" and db.weekly[key] or nil
        if type(char) == "table" or type(weekly) == "table" then
            return MergeWeeklyEntry(key, char, weekly)
        end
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
        combos = combos,
    }
end

-- Overview view ---------------------------------------------------------------
local function BuildOverviewView()
    local state = { values = {}, quickRows = {} }

    local view = {
        id = "overview",
        title = ns.T("Overview", "总览"),
        create = function(panel, ctx)
            local UI = ns.UI
            state.panel = panel
            state.ctx = ctx
            state.values = {}
            state.quickRows = {}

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
                text = ns.T("Account Overview", "账户总览"),
                x = 0,
                y = 0,
                width = 468,
            })
            local _, values, statLabels = CreateStatList(leftPanel, UI, {
                width = 468,
                x = 0,
                y = -26,
                rows = {
                    { key = "characters", label = ns.T("Characters", "角色数量") },
                    { key = "maxLevel", label = ns.T("Max Level Characters", "满级角色") },
                    { key = "avgIlvl", label = ns.T("Average iLvl", "平均物品等级") },
                    { key = "gold", label = ns.T("Total Gold", "金币总额"), money = true },
                    { key = "coverage", label = ns.T("Coverage", "组合覆盖率") },
                    { key = "alliance", label = ns.T("Alliance coverage", "联盟覆盖率") },
                    { key = "horde", label = ns.T("Horde coverage", "部落覆盖率") },
                },
            })
            state.values = values
            state.statLabels = statLabels

            UI:CreateLabel(leftPanel, {
                kind = "sectionTitle",
                text = ns.T("Class Distribution", "职业分布"),
                x = 0,
                y = -226,
                width = 468,
            })
            local classPanel = UI:CreatePanel(leftPanel, {
                width = 468,
                height = 36,
                x = 0,
                y = -252,
                variant = "inset",
            })
            state.classPanel = classPanel
            state.classSummary = UI:CreateLabel(classPanel, {
                kind = "body",
                text = "",
                x = 10,
                y = -10,
                width = 448,
                wrap = true,
            })

            local quickDefinitions = {
                {
                    title = ns.T("Panels", "面板"),
                    items = {
                        { moduleId = "statspanel", featureId = "statspanel.show",
                            description = ns.T("Compact movable character stats panel.", "紧凑可移动的角色属性面板。") },
                        { moduleId = "gearlv", featureId = "gearlv.panel",
                            description = ns.T("Follows the character panel with each slot's gear, enchant and sockets.", "跟随角色面板显示各部位装备、附魔与插槽状态。") },
                        { moduleId = "leveling", featureId = "leveling.hud",
                            description = ns.T("Movable experience progress bar.", "可移动的升级经验进度条。") },
                        { moduleId = "fishing", featureId = "fishing.hud",
                            description = ns.T("Movable fishing session statistics panel.", "可移动的钓鱼会话统计面板。") },
                    },
                },
                {
                    title = ns.T("Components", "组件"),
                    items = {
                        { moduleId = "gearlv", featureId = "gearlv.slotOverlay",
                            description = ns.T("Item level labels on character gear slots.", "在角色装备栏显示物品等级。") },
                        { moduleId = "resourcebars", featureId = "resourcebars.percent",
                            description = ns.T("Energy, experience and reputation percentages.", "在单位框架显示能量、经验与声望百分比。") },
                        { moduleId = "loot", featureId = "loot.toast",
                            description = ns.T("Toast when quality loot is picked up.", "拾取达标品质物品时在聊天框提示。") },
                    },
                },
            }
            UI:CreateLabel(panel, {
                kind = "sectionTitle",
                text = ns.T("Quick Actions", "快捷功能"),
                x = 492,
                y = 0,
                width = 456,
            })
            local quickPanel = UI:CreatePanel(panel, {
                width = 456,
                height = 40,
                x = 492,
                y = -26,
                variant = "inset",
            })
            state.quickPanel = quickPanel
            local quickY = -10
            local lifecycle = ns.Lifecycle
            for _, group in ipairs(quickDefinitions) do
                local entries = {}
                for _, item in ipairs(group.items) do
                    local module = ns.Registry and ns.Registry:GetModule(item.moduleId)
                    if not module and API and type(API.GetModule) == "function" then
                        module = API:GetModule(item.moduleId)
                    end
                    local feature = module and module.featuresByID and module.featuresByID[item.featureId]
                    if not feature and module then
                        for _, candidate in ipairs(module.features or {}) do
                            if candidate.id == item.featureId then
                                feature = candidate
                                break
                            end
                        end
                    end
                    if module and feature then
                        entries[#entries + 1] = { item = item, module = module, feature = feature }
                    end
                end
                if #entries > 0 then
                    UI:CreateLabel(quickPanel, {
                        kind = "columnHeader",
                        text = group.title,
                        x = 12,
                        y = quickY,
                        width = 432,
                    })
                    quickY = quickY - 20
                    for _, entry in ipairs(entries) do
                        local row = UI:CreatePanel(quickPanel, {
                            width = 432,
                            height = 42,
                            x = 12,
                            y = quickY,
                            variant = "transparent",
                        })
                        local checkbox
                        checkbox = UI:CreateCheckbox(row, {
                            size = 20,
                            x = 0,
                            y = -11,
                            checked = false,
                            tooltip = entry.feature.description,
                            onChange = function(checked)
                                local ok = false
                                if lifecycle and type(lifecycle.SetFeatureEnabled) == "function" then
                                    ok = lifecycle:SetFeatureEnabled(entry.module.id, entry.item.featureId, checked)
                                end
                                if not ok then
                                    checkbox:SetChecked(not checked)
                                    return
                                end
                                checkbox:SetChecked(checked)
                            end,
                        })
                        entry.checkbox = checkbox
                        UI:CreateLabel(row, {
                            kind = "bodyStrong",
                            text = entry.feature.name or entry.item.featureId,
                            x = 30,
                            y = -4,
                            width = 396,
                            wrap = false,
                        })
                        UI:CreateLabel(row, {
                            kind = "secondary",
                            text = entry.item.description,
                            x = 30,
                            y = -21,
                            width = 396,
                            wrap = false,
                        })
                        state.quickRows[#state.quickRows + 1] = {
                            moduleId = entry.module.id,
                            featureId = entry.item.featureId,
                            checkbox = checkbox,
                        }
                        quickY = quickY - 44
                    end
                    quickY = quickY - 6
                end
            end
            quickPanel:SetHeight(math.max(40, math.abs(quickY) + 6))

            local function Update()
                local UI2 = ns.UI
                local db = GetDB(ctx)
                local characters = BuildCharacterEntries(db)
                local data = CollectOverviewData(characters)
                SetLabelText(state.values.characters, tostring(#characters))
                if data.maxLevelCount ~= nil then
                    SetLabelText(state.values.maxLevel, tostring(data.maxLevelCount))
                    if state.statLabels and state.statLabels.maxLevel then
                        state.statLabels.maxLevel:SetText(ns.T("Max Level Characters", "满级角色"))
                    end
                else
                    SetLabelText(state.values.maxLevel, data.maxLevel > 0 and tostring(data.maxLevel) or "--")
                    if state.statLabels and state.statLabels.maxLevel then
                        state.statLabels.maxLevel:SetText(ns.T("Highest Level", "最高等级"))
                    end
                end
                SetMoneyValue(state.values.gold, data.totalGold, UI2)
                SetLabelText(state.values.coverage, string.format("%d / %d (%d%%)",
                    data.coverage.covered, data.coverage.total,
                    data.coverage.total > 0 and math.floor(data.coverage.covered / data.coverage.total * 100 + 0.5) or 0))
                SetLabelText(state.values.alliance, string.format("%d / %d (%d%%)",
                    data.alliance.covered, data.alliance.total,
                    data.alliance.total > 0 and math.floor(data.alliance.covered / data.alliance.total * 100 + 0.5) or 0))
                SetLabelText(state.values.horde, string.format("%d / %d (%d%%)",
                    data.horde.covered, data.horde.total,
                    data.horde.total > 0 and math.floor(data.horde.covered / data.horde.total * 100 + 0.5) or 0))
                SetLabelText(state.values.avgIlvl, data.avgIlvl and string.format("%.1f", data.avgIlvl) or "--")
                local classParts = {}
                local gameClasses = (ns.GameData and ns.GameData.classes) or {}
                for _, class in ipairs(gameClasses) do
                    local count = data.classCounts[class.token] or 0
                    if count > 0 then
                        classParts[#classParts + 1] = (ns.isZh and class.nameZh or class.nameEn) .. " " .. tostring(count)
                    end
                end
                if state.classSummary then
                    local summaryText = #classParts > 0 and table.concat(classParts, "  ·  ")
                        or ns.T("No characters recorded.", "暂无角色记录。")
                    state.classSummary:SetText(summaryText)
                    if state.classPanel and state.classPanel.SetHeight then
                        local lines = (UI2.EstimateTextLines and UI2.EstimateTextLines(summaryText, 448)) or 1
                        state.classPanel:SetHeight(math.max(36, 20 + lines * 16))
                    end
                end
                for _, quick in ipairs(state.quickRows) do
                    local quickModule = ns.Registry and ns.Registry:GetModule(quick.moduleId)
                    local active = quickModule and quickModule.settings and quickModule.settings.enabled
                        and quickModule.settings.enabled[quick.featureId] == true or false
                    if quick.checkbox and quick.checkbox.SetChecked then
                        quick.checkbox:SetChecked(active)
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

-- Class matrix view -------------------------------------------------------------
local function BuildMatrixView()
    local state = { cells = {}, headers = {}, raceLabels = {}, scrollStatus = {} }
    local ROW_HEIGHT = 20
    local ROW_GAP = 4
    local HEADER_HEIGHT = 22
    local HEADER_GAP = 4
    local COLUMN_GAP = 3

    local view = {
        id = "matrix",
        title = ns.T("Class Matrix", "职业矩阵"),
        create = function(panel, ctx)
            local UI = ns.UI
            state.panel = panel
            state.ctx = ctx
            state.cells = {}
            state.headers = {}
            state.raceLabels = {}

            local game = ns.GameData or {}
            local classes = game.classes or {}
            local races = game.races or {}
            local contentWidth = 924
            local gridWidth = contentWidth - 16
            local raceLabelWidth = ns.isZh and 92 or 128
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

            local totalHeight = HEADER_HEIGHT + HEADER_GAP
                + #races * (ROW_HEIGHT + ROW_GAP) - ROW_GAP + 8
            if totalHeight < HEADER_HEIGHT + HEADER_GAP + 8 then
                totalHeight = 60
            end
            local scroll, content = UI:CreateScrollFrame(tablePanel, {
                width = contentWidth,
                height = totalHeight,
                rightInset = 24,
                status = state.scrollStatus,
            })
            state.scroll = scroll
            state.content = content

            local gridX = 8
            local headerY = -4
            UI:CreateLabel(content, {
                kind = "columnHeader",
                text = ns.T("Race", "种族"),
                x = gridX,
                y = headerY,
                width = raceLabelWidth - 6,
                wrap = false,
            })
            for colIndex, class in ipairs(classes) do
                local header = UI:CreateLabel(content, {
                    kind = "columnHeader",
                    color = class.color,
                    text = ns.isZh and (class.nameZh or class.shortZh) or (class.shortEn or class.nameEn),
                    x = gridX + raceLabelWidth + (colIndex - 1) * (cellWidth + COLUMN_GAP),
                    y = headerY,
                    width = cellWidth,
                    align = "center",
                    wrap = false,
                })
                state.headers[class.token] = header
            end

            for rowIndex, race in ipairs(races) do
                local rowY = -(HEADER_HEIGHT + HEADER_GAP) - (rowIndex - 1) * (ROW_HEIGHT + ROW_GAP)
                local raceLabel = UI:CreateLabel(content, {
                    kind = "label",
                    text = ns.isZh and race.nameZh or race.nameEn,
                    x = gridX,
                    y = rowY - 4,
                    width = raceLabelWidth - 6,
                    wrap = false,
                })
                state.raceLabels[race.token] = raceLabel
                state.cells[race.token] = {}
                for colIndex, class in ipairs(classes) do
                    local cell = UI:CreateColorCell(content, {
                        width = cellWidth,
                        height = ROW_HEIGHT,
                        x = gridX + raceLabelWidth + (colIndex - 1) * (cellWidth + COLUMN_GAP),
                        y = rowY,
                        color = "surfaceInset",
                        alpha = 0.60,
                        text = "",
                    })
                    state.cells[race.token][class.token] = cell
                end
            end

            local function Update()
                local db = GetDB(ctx)
                local characters = BuildCharacterEntries(db)
                local data = CollectOverviewData(characters)
                local coverage = data.coverage or { total = 0, covered = 0 }
                if state.summary then
                    state.summary:SetText(string.format(
                        ns.T("%d characters recorded · %d / %d race-class combinations covered · darker cell colors mean more characters",
                            "已记录 %d 个角色 · 覆盖 %d / %d 个种族职业组合 · 单元格颜色越深表示角色数量越多"),
                        #characters, coverage.covered or 0, coverage.total or 0))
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
        faction = "All",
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
    local function FactionLabel(value)
        if value == "Alliance" then return ns.T("Alliance", "联盟") end
        if value == "Horde" then return ns.T("Horde", "部落") end
        return ns.T("All", "全部")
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
            if state.notesValue then
                state.notesValue:SetText(ns.T("Select a character from the list.", "请从列表中选择一个角色。"))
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
        SetLabelText(state.detailValues.name, entry.name)
        SetLabelText(state.detailValues.realm, entry.realm ~= "" and entry.realm or "--")
        SetLabelText(state.detailValues.class, entry.class ~= "" and entry.class or "--")
        SetLabelText(state.detailValues.faction, entry.faction ~= "" and FactionLabel(entry.faction) or "--")
        SetLabelText(state.detailValues.race, RaceLabel(entry))
        SetLabelText(state.detailValues.level, tostring(entry.level or 0))
        SetLabelText(state.detailValues.ilvl, FormatIlvl(entry.ilvl))
        SetMoneyValue(state.detailValues.gold, entry.gold, UI)
        SetLabelText(state.detailValues.zone, entry.zone ~= "" and entry.zone or "--")
        SetLabelText(state.detailValues.lastSeen, FormatTimestamp(entry.lastSeen, ns.T("Never", "从未")))
        SetLabelText(state.notesValue, entry.notes ~= "" and entry.notes or ns.T("No notes.", "暂无备注。"))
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
            local factionOK = state.faction == "All" or entry.faction == state.faction
            local classOK = not state.classToken or entry.classToken == state.classToken
            local favOK = not state.onlyFavorites or entry.favorite
            if factionOK and classOK and favOK then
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

            local factionDropdown = UI:CreateDropdown(panel, {
                width = 140,
                x = 0,
                y = -2,
                items = function()
                    local items = {}
                    for _, key in ipairs({ "All", "Alliance", "Horde" }) do
                        items[#items + 1] = {
                            value = key,
                            text = key == "All" and ns.T("All", "全部") or FactionLabel(key),
                            selected = state.faction == key,
                        }
                    end
                    return items
                end,
                onChange = function(value)
                    state.faction = value or "All"
                    factionDropdown:SetText(ns.T("Faction: ", "阵营：") ..
                        (state.faction == "All" and ns.T("All", "全部") or FactionLabel(state.faction)))
                    Update(panel, ctx)
                end,
            })
            factionDropdown:SetText(ns.T("Faction: ", "阵营：") .. ns.T("All", "全部"))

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
                rowHeight = 32,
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
                            height = 28,
                            x = 0,
                            y = -2,
                            nameWidth = 118,
                            metaWidth = 150,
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
                        row.character.metaLabel:SetText(tostring(entry.class or "--")
                            .. " · " .. ns.T("Lv ", "等级 ") .. tostring(entry.level or 0)
                            .. " · " .. ns.T("iLvl ", "物品等级 ") .. FormatIlvl(entry.ilvl))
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
            local detailLabels = {
                { key = "name", label = ns.T("Name", "名称") },
                { key = "realm", label = ns.T("Realm", "服务器") },
                { key = "class", label = ns.T("Class", "职业") },
                { key = "faction", label = ns.T("Faction", "阵营") },
                { key = "race", label = ns.T("Race", "种族") },
                { key = "level", label = ns.T("Level", "等级") },
                { key = "ilvl", label = ns.T("Item Level", "物品等级") },
                { key = "gold", label = ns.T("Gold", "金币"), money = true },
                { key = "zone", label = ns.T("Zone", "区域") },
                { key = "lastSeen", label = ns.T("Last Seen", "最近上线") },
            }
            local detailPadding = 10
            local detailRowHeight = 22
            local detailHeight = detailPadding * 2 + #detailLabels * detailRowHeight
            local detailPanel = UI:CreatePanel(panel, {
                width = 456,
                height = detailHeight,
                x = 492,
                y = -60,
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

            local notesY = -60 - detailHeight - 12
            UI:CreateLabel(panel, {
                kind = "sectionTitle",
                text = ns.T("Notes", "备注"),
                x = 492,
                y = notesY,
                width = 440,
            })
            local notesValue = UI:CreateLabel(panel, {
                kind = "body",
                color = "fieldValue",
                text = "",
                x = 492,
                y = notesY - 24,
                width = 440,
                wrap = true,
            })
            state.notesValue = notesValue

            state.favoriteButton = UI:CreateButton(panel, {
                text = ns.T("Favorite", "收藏"),
                width = 120,
                height = 22,
                x = 492,
                y = notesY - 70,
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
                y = notesY - 70,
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
            Update(panel, ctx)
        end,
        refresh = function(panel, ctx)
            state.panel = panel
            state.ctx = ctx
            if state.listView then
                Update(panel, ctx)
            end
        end,
    }
    return view
end

-- Name suggestions view -------------------------------------------------------

local NAME_RACES = {
    {
        id = "ANY", label = ns.T("Any Race", "任意种族"),
        starts = { "Ae", "Bran", "Cai", "Dor", "Ela", "Fen", "Gal", "Hal", "Iri", "Jor", "Kae", "Lor",
            "Mae", "Ner", "Ori", "Pel", "Quin", "Rae", "Syl", "Tor", "Ul", "Val", "Wen", "Xan", "Yor", "Zel" },
        ends = { "a", "an", "ar", "as", "el", "en", "ia", "in", "is", "on", "or", "ra", "ric", "riel", "rin",
            "ros", "sha", "sil", "thas", "wen", "wyn", "yn", "ys", "dor", "mir" },
    },
    {
        id = "HUMAN", label = ns.T("Human", "人类"),
        starts = { "Al", "Ed", "Row", "Is", "Mar", "Wyl", "Ger", "Ced", "El", "Thom", "Bran", "Os" },
        ends = { "ric", "win", "ard", "old", "mund", "bert", "on", "erick", "an", "rey", "ston", "ham" },
    },
    {
        id = "DWARF", label = ns.T("Dwarf", "矮人"),
        starts = { "Bryn", "Dur", "Thor", "Bal", "Gim", "Hilda", "Kaz", "Mor", "Bran", "Fen", "Thra", "Dag" },
        ends = { "ja", "din", "grim", "dur", "li", "ra", "nar", "sten", "dra", "gar", "rum", "bek" },
    },
    {
        id = "NIGHTELF", label = ns.T("Night Elf", "暗夜精灵"),
        starts = { "Ae", "Ela", "Fae", "Ily", "Lun", "Mae", "Nym", "Syl", "Thal", "Vae", "Ara", "Iri" },
        ends = { "lara", "riel", "ndra", "wyn", "thas", "mira", "sion", "drel", "nara", "sha", "lor", "dris" },
    },
    {
        id = "GNOME", label = ns.T("Gnome", "侏儒"),
        starts = { "Fizz", "Giz", "Mech", "Nim", "Pip", "Riz", "Spro", "Tin", "Wiz", "Zap", "Bix", "Tink" },
        ends = { "wick", "bolt", "gear", "spark", "tink", "pop", "cog", "nob", "fizz", "bix", "spanner", "vox" },
    },
    {
        id = "DRAENEI", label = ns.T("Draenei", "德莱尼"),
        starts = { "Aka", "Der", "Ela", "Haa", "Jin", "Mar", "Nuu", "Sha", "Tuu", "Vee", "Ata", "Kha" },
        ends = { "mos", "raan", "dori", "lun", "khan", "thar", "zaan", "ren", "sha", "dal", "men", "ruun" },
    },
    {
        id = "WORGEN", label = ns.T("Worgen", "狼人"),
        starts = { "Ald", "Bri", "Ced", "Fen", "Gil", "Lyc", "Mar", "Row", "Ul", "Wul", "Grey", "Howl" },
        ends = { "ous", "ric", "win", "old", "fur", "ton", "ard", "howl", "fen", "fang", "moor", "claw" },
    },
    {
        id = "ORC", label = ns.T("Orc", "兽人"),
        starts = { "Drak", "Gor", "Kro", "Mor", "Nar", "Rok", "Thra", "Ulg", "Zug", "Grom", "Gar", "Korg" },
        ends = { "thar", "nok", "grim", "zug", "gash", "mak", "rok", "dun", "gar", "khan", "ash", "gul" },
    },
    {
        id = "UNDEAD", label = ns.T("Undead", "亡灵"),
        starts = { "Mor", "Nec", "Syl", "Vex", "Lich", "Dus", "Gra", "Sep", "Vos", "Cry", "Nyx", "Bane" },
        ends = { "tus", "ren", "van", "thas", "morne", "grave", "bile", "shade", "lich", "moor", "wail", "dusk" },
    },
    {
        id = "TAUREN", label = ns.T("Tauren", "牛头人"),
        starts = { "Ahu", "Bri", "Cai", "Hul", "Kur", "Ma", "Nah", "Tah", "Wan", "Yul", "Tao", "Kai" },
        ends = { "hoof", "ne", "wani", "gar", "sta", "ka", "pe", "ta", "mane", "sha", "horn", "moo" },
    },
    {
        id = "TROLL", label = ns.T("Troll", "巨魔"),
        starts = { "Zul", "Jin", "Vok", "Ras", "Sen", "Tal", "Vol", "Xal", "Zala", "Zol", "Jala", "Kul" },
        ends = { "jin", "zul", "kan", "ra", "ne", "thul", "gan", "zil", "mbe", "shi", "tal", "vek" },
    },
    {
        id = "BLOODELF", label = ns.T("Blood Elf", "血精灵"),
        starts = { "Ae", "Bel", "Ela", "Fae", "Hal", "Kae", "Lor", "Mel", "Syl", "Thal", "Lir", "Ara" },
        ends = { "dris", "anna", "dor", "ion", "rin", "thas", "lien", "mira", "nor", "sara", "thiel", "vel" },
    },
    {
        id = "GOBLIN", label = ns.T("Goblin", "地精"),
        starts = { "Gaz", "Giz", "Kraz", "Nix", "Poz", "Raz", "Snik", "Vex", "Zig", "Wiz", "Rok", "Mob" },
        ends = { "low", "bob", "gob", "snap", "dab", "zil", "boom", "nix", "tock", "fizz", "cash", "wrench" },
    },
    {
        id = "PANDAREN", label = ns.T("Pandaren", "熊猫人"),
        starts = { "Bao", "Chen", "Hua", "Jin", "Lai", "Mei", "Po", "Shi", "Wei", "Xiao", "Tao", "Yun" },
        ends = { "bao", "chen", "feng", "he", "lin", "mei", "pao", "shan", "tai", "yu", "long", "zi" },
    },
}

local NAME_CLASSES = {
    { id = "ANY", label = ns.T("Any Class", "任意职业"), starts = {}, ends = {} },
    { id = "WARRIOR", label = ns.T("Warrior", "战士"), starts = { "War", "Gar", "Grim", "Bran", "Thor", "Kaz" }, ends = { "or", "grim", "gar", "dun", "ak", "var" } },
    { id = "PALADIN", label = ns.T("Paladin", "圣骑士"), starts = { "Lor", "Ael", "Dawn", "Cael", "Thal", "Val" }, ends = { "dan", "dris", "light", "mar", "iel", "or" } },
    { id = "HUNTER", label = ns.T("Hunter", "猎人"), starts = { "Fen", "Ayl", "Kae", "Ryn", "Tael", "Wil" }, ends = { "hawk", "rin", "wood", "ell", "ar", "en" } },
    { id = "ROGUE", label = ns.T("Rogue", "潜行者"), starts = { "Vex", "Sly", "Nyx", "Rav", "Kir", "Zan" }, ends = { "sil", "ven", "ix", "shade", "dris", "ra" } },
    { id = "PRIEST", label = ns.T("Priest", "牧师"), starts = { "Ael", "Lys", "Ser", "Iri", "Mal", "Ced" }, ends = { "iel", "ara", "ion", "thas", "wen", "ra" } },
    { id = "SHAMAN", label = ns.T("Shaman", "萨满祭司"), starts = { "Thra", "Kaz", "Nah", "Zul", "Hul", "Bri" }, ends = { "gul", "har", "ta", "zhal", "ka", "run" } },
    { id = "MAGE", label = ns.T("Mage", "法师"), starts = { "Ael", "Zan", "Lun", "Mys", "Ela", "Cael" }, ends = { "dor", "ly", "thas", "wen", "oriel", "ara" } },
    { id = "WARLOCK", label = ns.T("Warlock", "术士"), starts = { "Mor", "Vex", "Nyx", "Xal", "Dus", "Zul" }, ends = { "gath", "thul", "mor", "ren", "zil", "shade" } },
    { id = "MONK", label = ns.T("Monk", "武僧"), starts = { "Bao", "Chen", "Hua", "Jin", "Mei", "Shi" }, ends = { "feng", "shan", "bao", "lin", "yu", "he" } },
    { id = "DRUID", label = ns.T("Druid", "德鲁伊"), starts = { "Ae", "Fae", "Lun", "Nym", "Thal", "Ily" }, ends = { "lara", "riel", "thas", "mira", "wyn", "drel" } },
    { id = "DEMONHUNTER", label = ns.T("Demon Hunter", "恶魔猎手"), starts = { "Il", "Kae", "Vae", "Dae", "Nyx", "Syl" }, ends = { "dris", "thas", "lana", "ris", "ven", "dor" } },
    { id = "DEATHKNIGHT", label = ns.T("Death Knight", "死亡骑士"), starts = { "Mor", "Nec", "Dus", "Gra", "Sep", "Vor" }, ends = { "tus", "mor", "grave", "ren", "thul", "van" } },
    { id = "EVOKER", label = ns.T("Evoker", "唤魔师"), starts = { "Ael", "Dae", "Nym", "Syl", "Vae", "Thal" }, ends = { "dran", "thas", "iel", "mira", "rix", "wen" } },
}

local NAME_RACE_BY_ID = {}
for _, race in ipairs(NAME_RACES) do
    NAME_RACE_BY_ID[race.id] = race
end
local NAME_CLASS_BY_ID = {}
for _, class in ipairs(NAME_CLASSES) do
    NAME_CLASS_BY_ID[class.id] = class
end

local function GenerateNameSuggestions(raceId, classId, count)
    count = tonumber(count) or 24
    local race = NAME_RACE_BY_ID[raceId] or NAME_RACES[1]
    local class = NAME_CLASS_BY_ID[classId] or NAME_CLASSES[1]
    local seen = {}
    local out = {}
    local attempts = 0
    local maxAttempts = count * 20
    while #out < count and attempts < maxAttempts do
        attempts = attempts + 1
        local first = race.starts[math.random(1, #race.starts)]
        local second = race.ends[math.random(1, #race.ends)]
        if class.id ~= "ANY" and #class.starts > 0 and #class.ends > 0 and math.random() < 0.4 then
            if math.random() < 0.5 then
                first = class.starts[math.random(1, #class.starts)]
            else
                second = class.ends[math.random(1, #class.ends)]
            end
        end
        local name = tostring(first) .. tostring(second)
        if not seen[name] then
            seen[name] = true
            out[#out + 1] = {
                name = name,
                raceId = race.id,
                raceLabel = race.label,
                classId = class.id,
                classLabel = class.label,
            }
        end
    end
    return out
end

local function BuildNamesView()
    local catalog = ns.NameCatalog
    local state = {
        faction = "All",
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
    local function FilterEntries()
        if not catalog or type(catalog.GetFiltered) ~= "function" then
            return {}
        end
        return catalog:GetFiltered(state.faction, "All", state.classToken, "All")
    end

    local view = {
        id = "names",
        title = ns.T("Names", "名称"),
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
            local function UpdateDetail(entry)
                if not detail.title then
                    return
                end
                if not entry then
                    detail.title:SetText(ns.T("Select a name to see why it fits.", "选择一个名字查看推荐理由。"))
                    detail.sub:SetText("")
                    for _, value in ipairs(detail.values or {}) do
                        value:SetText("")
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
                    { ns.T("Suggested class", "推荐职业"), FormatClasses(entry) },
                    { ns.T("Organization", "组织"), entry.organization or ns.T("None", "无") },
                }
                for index, value in ipairs(detail.values or {}) do
                    local field = fields[index]
                    value:SetText(field and tostring(field[2] or "") or "")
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

            local factionDropdown = UI:CreateDropdown(panel, {
                width = 150,
                x = 0,
                y = -2,
                items = function()
                    local items = {}
                    for _, key in ipairs({ "All", "Alliance", "Horde" }) do
                        items[#items + 1] = {
                            value = key,
                            text = key == "All" and ns.T("All", "全部") or FactionLabel(key),
                            selected = state.faction == key,
                        }
                    end
                    return items
                end,
                onChange = function(value)
                    state.faction = value or "All"
                    factionDropdown:SetText(ns.T("Faction: ", "阵营：") ..
                        (state.faction == "All" and ns.T("All", "全部") or FactionLabel(state.faction)))
                    Refresh()
                end,
            })
            factionDropdown:SetText(ns.T("Faction: ", "阵营：") .. ns.T("All", "全部"))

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
                detail.values[index] = UI:CreateLabel(detail.panel, {
                    kind = "value",
                    text = "",
                    x = 122,
                    y = def[2],
                    width = 320,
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
    return view
end

-- Weekly progress view --------------------------------------------------------
local function BuildWeeklyView()
    local state = { values = {}, listView = nil, listHolder = nil, empty = nil }

    local function Update(panel, ctx)
        local UI = ns.UI
        local db = GetDB(ctx)
        local entries = BuildWeeklyEntries(db)
        local current = CurrentWeeklyDisplay(db, entries)

        SetLabelText(state.values.tracked, tostring(#entries))
        SetLabelText(state.values.current, current and current.name or "—")
        SetLabelText(state.values.level, current and current.level > 0 and tostring(current.level) or "—")
        SetLabelText(state.values.ilvl, current and FormatIlvl(current.ilvl) or "—")
        SetLabelText(state.values.zone, current and (current.zone ~= "" and current.zone or "—") or "—")
        SetLabelText(state.values.updated, current and FormatTimestamp(current.updated, "—") or "—")

        if state.weeklyList then
            state.weeklyList:SetData(entries)
        end
    end

    local view = {
        id = "weekly",
        title = ns.T("Weekly", "每周"),
        create = function(panel, ctx)
            local UI = ns.UI
            state.panel = panel
            state.ctx = ctx
            state.values = {}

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
                text = ns.T("Weekly Summary", "每周摘要"),
                x = 0,
                y = 0,
                width = 460,
            })
            local _, values = CreateStatList(leftPanel, UI, {
                width = 468,
                x = 0,
                y = -26,
                rows = {
                    { key = "tracked", label = ns.T("Characters Tracked", "已记录角色") },
                    { key = "current", label = ns.T("Current Character", "当前角色") },
                    { key = "level", label = ns.T("Current Level", "当前等级") },
                    { key = "ilvl", label = ns.T("Current Item Level", "当前物品等级") },
                    { key = "zone", label = ns.T("Current Zone", "当前区域") },
                    { key = "updated", label = ns.T("Last Updated", "最近更新") },
                },
            })
            state.values = values

            UI:CreateButton(leftPanel, {
                text = ns.T("Refresh Snapshot", "刷新快照"),
                width = 128,
                height = 22,
                x = 0,
                y = -202,
                onClick = function()
                    local recorded = RecordCharacterSnapshot({ source = "refresh" }, GetDB(ctx))
                    Update(panel, ctx)
                    if not recorded and ctx and ctx.Print then
                        ctx:Print(ns.T("Unable to read current character data.", "无法读取当前角色数据。"))
                    end
                    if type(API.RequestRefresh) == "function" then
                        API:RequestRefresh()
                    end
                end,
            })

            UI:CreateLabel(panel, {
                kind = "sectionTitle",
                text = ns.T("Character Progress", "角色进度"),
                x = 492,
                y = 0,
                width = 456,
            })
            local tableHolder = UI:CreatePanel(panel, {
                anchor = {
                    { "TOPLEFT", panel, "TOPLEFT", 492, -28 },
                    { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0 },
                },
                variant = "transparent",
            })
            state.listHolder = tableHolder

            local weeklyList = UI:CreateList(tableHolder, {
                rowHeight = 28,
                rowWidth = 436,
                rightInset = 20,
                emptyText = ns.T("No weekly records yet. Click Refresh Snapshot to record the current character.",
                    "尚无每周记录。请点击刷新快照以记录当前角色。"),
                emptyX = 6,
                emptyY = -10,
                emptyWidth = 420,
                onSelect = function(entry)
                    if entry then
                        OpenCharactersTab()
                    end
                end,
                onBind = function(row, entry)
                    if not row.character then
                        row.character = UI:CreateCharacterRow(row, {
                            width = 436,
                            height = 26,
                            x = 0,
                            y = -1,
                            showLevel = false,
                            showRealm = false,
                            showItemLevel = false,
                            showGold = false,
                            nameWidth = 110,
                            rightWidth = 90,
                        })
                        UI:AttachTooltip(row.character, function()
                            local current = row.character:GetCharacter()
                            local weeklyEntry = current and current._weeklyEntry
                            if not weeklyEntry then
                                return nil
                            end
                            return {
                                title = tostring(weeklyEntry.name or ""),
                                fields = {
                                    { label = ns.T("Class", "职业"), value = tostring(weeklyEntry.class or "--") },
                                    { label = ns.T("Level", "等级"), value = tostring(weeklyEntry.level or 0) },
                                    { label = ns.T("Item Level", "物品等级"), value = FormatIlvl(weeklyEntry.ilvl) },
                                    { label = ns.T("Gold", "金币"), value = FormatMoneyText(UI, weeklyEntry.gold) },
                                    { label = ns.T("Zone", "区域"), value = (weeklyEntry.zone ~= "" and weeklyEntry.zone or "--") },
                                    { label = ns.T("Updated", "更新"), value = FormatTimestamp(weeklyEntry.updated, "--") },
                                },
                                width = 300,
                            }
                        end)
                    end
                    if entry then
                        local meta = ns.T("Lv ", "等级 ") .. tostring(entry.level or 0)
                            .. " · " .. ns.T("iLvl ", "物品等级 ") .. FormatIlvl(entry.ilvl)
                            .. " · " .. FormatMoneyText(UI, entry.gold)
                        row.character:SetCharacter({
                            name = entry.name,
                            classFile = entry.classFile,
                            classToken = entry.classToken,
                            classID = entry.classID,
                            class = entry.class,
                            meta = meta,
                            rightText = FormatTimestamp(entry.updated, "--"),
                            _weeklyEntry = entry,
                        })
                    else
                        row.character:SetCharacter({ name = "", meta = "", rightText = "" })
                    end
                end,
            })
            state.weeklyList = weeklyList

            Update(panel, ctx)
        end,
        refresh = function(panel, ctx)
            state.panel = panel
            state.ctx = ctx
            if state.weeklyList then
                Update(panel, ctx)
            end
        end,
    }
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
        title = ns.T("Gold", "金币"),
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
                rowHeight = 28,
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
                            height = 26,
                            x = 0,
                            y = -1,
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

local function RegisterScannerEvents()
    if type(API.RegisterEvent) ~= "function" then
        return
    end
    local events = { "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_LEVEL_UP" }
    for _, event in ipairs(events) do
        if not scannerRegistered[event] then
            local ok, token = pcall(API.RegisterEvent, API, event, function()
                RecordCharacterSnapshot({ source = "event" })
                if type(API.RequestRefresh) == "function" then
                    pcall(API.RequestRefresh, API)
                end
            end)
            if ok and token then
                scannerRegistered[event] = token
                scannerTokens[#scannerTokens + 1] = token
            end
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

-- Module definitions ----------------------------------------------------------
API:DefineModule({
    id = "overview",
    api = 1,
    title = ns.T("Warband Overview", "战团总览"),
    description = ns.T("Review your warband's character counts, max-level status, item level, gold and coverage at a glance, with quick switches for panels and components.",
        "一眼查看战团角色数量、满级情况、物品等级、金币与覆盖率，并快捷开关常用面板与组件。"),
    category = "character",
    order = 10,
    keywords = { "overview", "warband", "quick", "总览", "战团", "快捷" },
    hasSettings = false,
    views = { BuildOverviewView() },
})

API:DefineModule({
    id = "matrix",
    api = 1,
    title = ns.T("Class Matrix", "职业矩阵"),
    description = ns.T("Explore race and class combinations with colored cells showing character counts and coverage.",
        "用颜色单元格查看各种族与职业组合的角色数量与覆盖情况。"),
    category = "character",
    order = 15,
    keywords = { "matrix", "class", "race", "coverage", "矩阵", "职业", "种族", "覆盖" },
    hasSettings = false,
    views = { BuildMatrixView() },
})

API:DefineModule({
    id = "characters",
    api = 1,
    title = ns.T("Warband Characters", "战团角色"),
    description = ns.T("Browse every character in your warband and inspect its stored details and notes.",
        "浏览战团中的每个角色并查看已保存的详细信息与备注。"),
    category = "character",
    order = 20,
    keywords = { "characters", "roster", "角色", "战团" },
    hasSettings = false,
    views = { BuildCharactersView() },
})

API:DefineModule({
    id = "names",
    api = 1,
    title = ns.T("Name Suggestions", "命名建议"),
    description = ns.T("Generate lore-flavored name ideas by race and class.",
        "按种族与职业生成带有世界观风格的命名建议。"),
    category = "character",
    order = 30,
    keywords = { "names", "name", "suggestions", "命名", "角色名" },
    hasSettings = false,
    views = { BuildNamesView() },
})

API:DefineModule({
    id = "weekly",
    api = 1,
    title = ns.T("Weekly Progress", "每周进度"),
    description = ns.T("Review weekly character snapshots and refresh the current character's progress.",
        "查看各角色的每周进度快照并刷新当前角色的进度记录。"),
    category = "character",
    order = 40,
    keywords = { "weekly", "progress", "每周", "进度" },
    hasSettings = false,
    views = { BuildWeeklyView() },
    OnEnable = function(module)
        RegisterScannerEvents()
        local recorded = RecordCharacterSnapshot({ source = "login" })
        if recorded and type(API.RequestRefresh) == "function" then
            pcall(API.RequestRefresh, API)
        end
    end,
    OnDisable = function(module)
        UnregisterScannerEvents()
    end,
})

API:DefineModule({
    id = "gold",
    api = 1,
    title = ns.T("Gold", "金币"),
    description = ns.T("Review warband gold totals and recent ledger entries.",
        "查看战团金币总额与最近的金币记录。"),
    category = "character",
    order = 50,
    keywords = { "gold", "money", "ledger", "金币", "记录" },
    hasSettings = false,
    views = { BuildGoldView() },
    OnEnable = function(module)
        RecordGoldSnapshot({ source = "login" })
    end,
})