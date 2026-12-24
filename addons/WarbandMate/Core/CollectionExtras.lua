local addonName, ns = ...

local Extras = {}
ns.CollectionExtras = Extras

local Data = ns.CollectionExtrasData or {}

local function T(en, zh)
    return ns.T(en, zh)
end

local function IsSecretValue(value)
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if ok and secret then
            return true
        end
    end
    return false
end

local function ReadText(value)
    if type(value) ~= "string" or value == "" or IsSecretValue(value) then
        return nil
    end
    return value
end

local function ReadNumber(value)
    if type(value) == "number" and value == value and value ~= math.huge
        and value ~= -math.huge and not IsSecretValue(value) then
        return value
    end
    return tonumber(value)
end

local Unpack = table.unpack or unpack

local function Pack(...)
    return { n = select("#", ...), ... }
end

local function CallTable(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local args = Pack(...)
    local ok, result = pcall(function()
        return Pack(fn(Unpack(args, 1, args.n)))
    end)
    if not ok then
        return nil
    end
    return result
end

local GROUP_DEFS = {
    {
        key = "manuscripts",
        titleEn = "Dragonriding Manuscripts",
        titleZh = "驭龙术手稿",
        descEn = "All known dragonriding manuscript customizations, their sources and collected state.",
        descZh = "查看当前所有驭龙术手稿，分辨是否已收集并查找获取地点。",
        subType = "drake",
    },
    {
        key = "soulshape",
        titleEn = "Soulshapes",
        titleZh = "灵魂形态",
        descEn = "Night Fae soulshape forms and where to find them.",
        descZh = "法夜灵魂形态及获取方式。",
    },
    {
        key = "dirigible",
        titleEn = "Delver's Dirigible",
        titleZh = "发掘者飞艇",
        descEn = "Delver's Dirigible customization schematics.",
        descZh = "发掘者飞艇自定义图纸。",
    },
    {
        key = "pepe",
        titleEn = "Pepe Hats",
        titleZh = "佩佩帽子",
        descEn = "Pepe costume hats collected across the world.",
        descZh = "全球各地可收集的佩佩帽子。",
    },
    {
        key = "shapeshift",
        titleEn = "Druid Forms",
        titleZh = "德鲁伊变形皮肤",
        descEn = "Druid shapeshift appearance skins and their sources.",
        descZh = "德鲁伊变形外观皮肤及获取来源。",
    },
    {
        key = "warlock",
        titleEn = "Warlock Demon Skins",
        titleZh = "术士恶魔皮肤",
        descEn = "Warlock demon grimoire skins and their sources.",
        descZh = "术士恶魔雕文皮肤及获取来源。",
        subType = "warlock",
    },
    {
        key = "tametomes",
        titleEn = "Hunter Skill Books",
        titleZh = "猎人技能书",
        descEn = "Hunter taming tomes and manuals, their unlock families and sources.",
        descZh = "猎人驯服技能书与手册、对应宠物家族及获取来源。",
    },
}

local DRAKE_ORDER = { "cliffside", "highland", "renewed", "windborne", "winding", "grotto", "flourishing" }
local DRAKE_FALLBACK = {
    cliffside = { "Cliffside Wylderdrake", "崖边荒原龙" },
    highland = { "Highland Drake", "高地幼龙" },
    renewed = { "Renewed Proto-Drake", "新生的原始龙" },
    windborne = { "Windborne Velocidrake", "掠风迅捷龙" },
    winding = { "Winding Slitherdrake", "盘曲蜿龙" },
    grotto = { "Grotto Netherwing Drake", "岩洞灵翼幼龙" },
    flourishing = { "Flourishing Whimsydrake", "生机低语幼龙" },
}

local SHAPESHIFT_ORDER = { "bear", "cat", "moonkin", "tree", "travel", "aquatic", "flight", "other" }
local SHAPESHIFT_FALLBACK = {
    bear = { "Bear Form", "熊形态" },
    cat = { "Cat Form", "猎豹形态" },
    moonkin = { "Moonkin Form", "枭兽形态" },
    tree = { "Tree of Life", "生命之树" },
    travel = { "Travel Form", "旅行形态" },
    aquatic = { "Aquatic Form", "水生形态" },
    flight = { "Flight Form", "飞行形态" },
    other = { "Other", "其他" },
}

local WARLOCK_ORDER = { "imp", "voidwalker", "sayaad", "felhunter", "felguard", "infernal", "darkglare", "tyrant", "doomguard" }
local WARLOCK_FALLBACK = {
    imp = { "Imp", "小鬼" },
    voidwalker = { "Voidwalker", "虚空行者" },
    sayaad = { "Sayaad", "魅魔" },
    felhunter = { "Felhunter", "地狱猎犬" },
    felguard = { "Felguard", "恶魔卫士" },
    infernal = { "Infernal", "地狱火" },
    darkglare = { "Darkglare", "黑眼" },
    tyrant = { "Tyrant", "暴君" },
    doomguard = { "Doomguard", "末日守卫" },
}

local SOURCE_ORDER = {
    "rare", "reputation", "renown", "inscription", "dungeon", "raid", "hunt",
    "container", "dragonRacingContainer", "dragonRacingAchievement", "chest",
    "quest", "vendor", "worldEvent", "superbloom", "zoneDrop", "pvpSeason",
    "fyrakk", "achievement", "covenant", "profession", "loot", "npc", "artifact", "other", "unknown",
}
local SOURCE_LABELS = {
    rare = { "Rare Spawns", "稀有刷新" },
    reputation = { "Reputation", "声望" },
    renown = { "Renown", "名望" },
    inscription = { "Inscription", "铭文学" },
    dungeon = { "Dungeon", "地下城" },
    raid = { "Raid", "团队副本" },
    hunt = { "Grand Hunts", "狩猎" },
    container = { "Containers", "容器" },
    dragonRacingContainer = { "Dragon Racing Containers", "驭龙竞赛宝箱" },
    dragonRacingAchievement = { "Dragon Racing Achievements", "驭龙竞赛成就" },
    chest = { "Treasure Chest", "宝箱" },
    quest = { "Quest", "任务" },
    vendor = { "Vendor", "商人" },
    worldEvent = { "World Event", "世界事件" },
    superbloom = { "Superbloom", "超级绽放" },
    zoneDrop = { "Zone Drop", "区域掉落" },
    pvpSeason = { "PvP Season", "PvP 赛季" },
    fyrakk = { "Disciples of Fyrakk", "菲莱克的追随者" },
    achievement = { "Achievement", "成就" },
    covenant = { "Covenant", "盟约" },
    profession = { "Profession", "专业技能" },
    loot = { "Loot", "战利品" },
    npc = { "NPC", "NPC" },
    artifact = { "Artifact Appearance", "神器外观" },
    other = { "Other", "其他" },
    unknown = { "Unknown Source", "来源未知" },
}

local DRAKE_ITEM_IDS = Data.drakeItemIDs or {}
local SHAPESHIFT_SPELLS = Data.shapeshiftSpells or {}
local WARLOCK_SPELLS = Data.warlockSpells or {}

local nameCache = {}
local iconCache = {}
local zoneCache = {}
local factionCache = {}
local questCache = {}
local encounterCache = {}
local spellNameCache = {}
local artifactCache = {}
local barberChoices = {}
local barberHooksInstalled = false
local normalized = {}
local normalizedByGroup = {}
local normalizedByKey = {}
local progressCache = {}

local function ResolveItemName(itemID)
    itemID = ReadNumber(itemID)
    if not itemID or itemID <= 0 then
        return nil
    end
    if nameCache[itemID] then
        return nameCache[itemID]
    end
    local name
    local itemApi = _G.C_Item
    if itemApi then
        if type(itemApi.GetItemNameByID) == "function" then
            local ok, value = pcall(itemApi.GetItemNameByID, itemID)
            if ok then
                name = ReadText(value)
            end
        end
        if not name and type(itemApi.GetItemInfo) == "function" then
            local result = CallTable(itemApi.GetItemInfo, itemID)
            if result then
                name = ReadText(result[1])
            end
        end
    end
    if name then
        nameCache[itemID] = name
    end
    return name
end

local function ResolveItemIcon(itemID)
    itemID = ReadNumber(itemID)
    if not itemID or itemID <= 0 then
        return nil
    end
    if iconCache[itemID] then
        return iconCache[itemID]
    end
    local icon
    local itemApi = _G.C_Item
    if itemApi then
        if type(itemApi.GetItemIconByID) == "function" then
            local ok, value = pcall(itemApi.GetItemIconByID, itemID)
            if ok and (type(value) == "string" or type(value) == "number") then
                icon = value
            end
        end
        if not icon and type(itemApi.GetItemInfoInstant) == "function" then
            local result = CallTable(itemApi.GetItemInfoInstant, itemID)
            if result and type(result[5]) == "number" and result[5] > 0 then
                icon = result[5]
            end
        end
    end
    if icon then
        iconCache[itemID] = icon
    end
    return icon
end

local function ResolveZoneName(zoneID)
    zoneID = ReadNumber(zoneID)
    if not zoneID or zoneID <= 0 then
        return nil
    end
    if zoneCache[zoneID] ~= nil then
        return zoneCache[zoneID] or nil
    end
    local name
    local api = _G.C_Map
    if api and type(api.GetAreaInfo) == "function" then
        local ok, value = pcall(api.GetAreaInfo, zoneID)
        if ok then
            name = ReadText(value)
        end
    end
    zoneCache[zoneID] = name or false
    return name
end

local function ResolveFactionName(factionID)
    factionID = ReadNumber(factionID)
    if not factionID or factionID <= 0 then
        return nil
    end
    if factionCache[factionID] ~= nil then
        return factionCache[factionID] or nil
    end
    local name
    local api = _G.C_Reputation
    if api and type(api.GetFactionDataByID) == "function" then
        local ok, data = pcall(api.GetFactionDataByID, factionID)
        if ok and type(data) == "table" then
            name = ReadText(data.name)
        end
    end
    factionCache[factionID] = name or false
    return name
end

local function ResolveQuestName(questID)
    questID = ReadNumber(questID)
    if not questID or questID <= 0 then
        return nil
    end
    if questCache[questID] ~= nil then
        return questCache[questID] or nil
    end
    local name
    local api = _G.C_QuestLog
    if api and type(api.GetTitleForQuestID) == "function" then
        local ok, value = pcall(api.GetTitleForQuestID, questID)
        if ok then
            name = ReadText(value)
        end
    end
    questCache[questID] = name or false
    return name
end

local function ResolveEncounterName(encounterID)
    encounterID = ReadNumber(encounterID)
    if not encounterID or encounterID <= 0 then
        return nil
    end
    if encounterCache[encounterID] ~= nil then
        return encounterCache[encounterID] or nil
    end
    local name
    local fn = rawget(_G, "EJ_GetEncounterInfo")
    if type(fn) == "function" then
        local ok, value = pcall(fn, encounterID)
        if ok then
            name = ReadText(value)
        end
    end
    encounterCache[encounterID] = name or false
    return name
end

local function ResolveSpellName(spellID)
    spellID = ReadNumber(spellID)
    if not spellID or spellID <= 0 then
        return nil
    end
    if spellNameCache[spellID] ~= nil then
        return spellNameCache[spellID] or nil
    end
    local name
    local api = _G.C_Spell
    if api then
        if type(api.GetSpellName) == "function" then
            local ok, value = pcall(api.GetSpellName, spellID)
            if ok then
                name = ReadText(value)
            end
        end
        if not name and type(api.GetSpellInfo) == "function" then
            local ok, info = pcall(api.GetSpellInfo, spellID)
            if ok and type(info) == "table" then
                name = ReadText(info.name)
            end
        end
    end
    spellNameCache[spellID] = name or false
    return name
end

local function ResolveArtifact(artifactID)
    artifactID = ReadNumber(artifactID)
    if not artifactID or artifactID <= 0 then
        return nil
    end
    local cached = artifactCache[artifactID]
    if cached then
        return cached
    end
    local info = { unlocked = false }
    local api = _G.C_ArtifactUI
    if api and type(api.GetAppearanceInfoByID) == "function" then
        local result = CallTable(api.GetAppearanceInfoByID, artifactID)
        if result then
            info.unlocked = result[5] == true
            info.name = ReadText(result[3])
            local r, g, b = ReadNumber(result[8]), ReadNumber(result[9]), ReadNumber(result[10])
            if r and g and b then
                info.swatch = { r, g, b }
            end
        end
    end
    artifactCache[artifactID] = info
    return info
end

local function CaptureBarberShop()
    local api = rawget(_G, "C_BarberShop")
    if not api or type(api.GetAvailableCustomizations) ~= "function" then
        return
    end
    local result = CallTable(api.GetAvailableCustomizations)
    local categories = result and result[1]
    if type(categories) ~= "table" then
        return
    end
    for _, category in ipairs(categories) do
        if type(category) == "table" then
            for _, option in ipairs(category.options or {}) do
                for _, choice in ipairs(option.choices or {}) do
                    local id = ReadNumber(choice.id)
                    if id then
                        barberChoices[id] = choice.isLocked ~= true
                    end
                end
            end
        end
    end
end

function Extras.CaptureCustomizations()
    CaptureBarberShop()
end

function Extras.EnsureHooks()
    if barberHooksInstalled then
        return
    end
    barberHooksInstalled = true
    local api = rawget(_G, "C_BarberShop")
    if api and type(api.GetAvailableCustomizations) == "function" then
        if type(hooksecurefunc) == "function" then
            pcall(hooksecurefunc, api, "GetAvailableCustomizations", CaptureBarberShop)
        end
        pcall(CaptureBarberShop)
    end
end

function Extras.ClearCache()
    nameCache = {}
    iconCache = {}
    zoneCache = {}
    factionCache = {}
    questCache = {}
    encounterCache = {}
    spellNameCache = {}
    artifactCache = {}
    progressCache = {}
end

local function LocalizedField(raw, field)
    if ns.isZh and raw[field .. "Zh"] ~= nil then
        return raw[field .. "Zh"]
    end
    return raw[field]
end

local function SourceLabel(key)
    local entry = SOURCE_LABELS[key] or SOURCE_LABELS.other
    return T(entry[1], entry[2])
end

local function CategoryLabel(groupKey, category)
    if groupKey == "manuscripts" then
        if category == "all" then
            return T("All Dragon Isles Drakes", "全部龙岛幼龙")
        end
        local itemID = DRAKE_ITEM_IDS[category]
        local runtimeName = itemID and ResolveItemName(itemID) or nil
        if runtimeName then
            return runtimeName
        end
        local fallback = DRAKE_FALLBACK[category]
        if fallback then
            return T(fallback[1], fallback[2])
        end
    elseif groupKey == "shapeshift" then
        local spellID = SHAPESHIFT_SPELLS[category]
        local runtimeName = spellID and ResolveSpellName(spellID) or nil
        if runtimeName then
            return runtimeName
        end
        local fallback = SHAPESHIFT_FALLBACK[category]
        if fallback then
            return T(fallback[1], fallback[2])
        end
    elseif groupKey == "warlock" then
        local spellID = WARLOCK_SPELLS[category]
        local runtimeName = spellID and ResolveSpellName(spellID) or nil
        if runtimeName then
            return runtimeName
        end
        local fallback = WARLOCK_FALLBACK[category]
        if fallback then
            return T(fallback[1], fallback[2])
        end
    end
    return category and tostring(category) or ""
end

local function CategoryOrder(groupKey)
    if groupKey == "manuscripts" then
        return DRAKE_ORDER
    elseif groupKey == "shapeshift" then
        return SHAPESHIFT_ORDER
    elseif groupKey == "warlock" then
        return WARLOCK_ORDER
    end
    return nil
end

local function DeriveSources(groupKey, raw)
    local keys = {}
    local seen = {}
    local function add(key)
        if type(key) == "string" and key ~= "" and not seen[key] then
            seen[key] = true
            keys[#keys + 1] = key
        end
    end
    if type(raw.source) == "string" and raw.source ~= "" then
        add(raw.source)
    elseif raw.artifactID then
        add("artifact")
    elseif groupKey == "soulshape" then
        if raw.loot then add("loot") end
        if raw.quest or raw.campaignQuest or raw.worldQuest or raw.campaign then add("quest") end
        if raw.vendor then add("vendor") end
        if raw.npc then add("npc") end
        if raw.worldEvent then add("worldEvent") end
        if raw.profession then add("profession") end
        if raw.faction or raw.renown then add("renown") end
        if #keys == 0 then add("other") end
    else
        add("unknown")
    end
    return keys
end

local function IsUnobtainable(groupKey, raw)
    if raw.unobtainable == true then
        return true
    end
    if groupKey == "manuscripts" or groupKey == "dirigible" then
        return raw.source == nil and raw.artifactID == nil and raw.customizationID == nil
    end
    return false
end

local function BuildNormalized()
    normalized = {}
    normalizedByGroup = {}
    normalizedByKey = {}
    for _, def in ipairs(GROUP_DEFS) do
        local list = {}
        local rawList = Data[def.key] or {}
        for index = 1, #rawList do
            local raw = rawList[index]
            local entry = {
                key = def.key .. ":" .. tostring(index),
                groupKey = def.key,
                index = index,
                raw = raw,
                category = raw.category,
                sourceKeys = DeriveSources(def.key, raw),
                unobtainable = IsUnobtainable(def.key, raw),
            }
            list[#list + 1] = entry
            normalized[#normalized + 1] = entry
            normalizedByKey[entry.key] = entry
        end
        normalizedByGroup[def.key] = list
    end
end
BuildNormalized()

local function EntryCollected(entry)
    local raw = entry.raw
    local groupKey = entry.groupKey
    if raw.collected == true then
        return true
    end
    if raw.questID then
        local api = _G.C_QuestLog
        if api and type(api.IsQuestFlaggedCompleted) == "function" then
            local ok, done = pcall(api.IsQuestFlaggedCompleted, raw.questID)
            if ok and done == true then
                return true
            end
        end
    end
    if raw.accountQuestID then
        local api = _G.C_QuestLog
        if api and type(api.IsQuestFlaggedCompletedOnAccount) == "function" then
            local ok, done = pcall(api.IsQuestFlaggedCompletedOnAccount, raw.accountQuestID)
            if ok and done == true then
                return true
            end
        end
    end
    if raw.artifactID then
        local info = ResolveArtifact(raw.artifactID)
        if info and info.unlocked then
            return true
        end
    end
    if raw.customizationID and barberChoices[raw.customizationID] == true then
        return true
    end
    if raw.spellID and type(IsPlayerSpell) == "function" then
        local ok, known = pcall(IsPlayerSpell, raw.spellID)
        if ok and known == true then
            return true
        end
    end
    if groupKey == "soulshape" and not raw.questID and not raw.accountQuestID then
        return raw.collected == true
    end
    return false
end

local function EntryName(entry)
    local raw = entry.raw
    if raw.itemID then
        local runtimeName = ResolveItemName(raw.itemID)
        if runtimeName and runtimeName ~= "" and runtimeName ~= ("Item #" .. tostring(raw.itemID)) then
            return runtimeName
        end
    end
    if entry.groupKey == "shapeshift" and raw.artifactID then
        local info = ResolveArtifact(raw.artifactID)
        if info and info.name then
            return info.name
        end
        return string.format(T("Form #%d", "形态 #%d"), raw.artifactID)
    end
    local stored = LocalizedField(raw, "name")
    if type(stored) == "string" and stored ~= "" then
        return stored
    end
    if raw.itemID then
        local runtimeName = ResolveItemName(raw.itemID)
        if runtimeName then
            return runtimeName
        end
        return string.format(T("Item #%d", "物品 #%d"), raw.itemID)
    end
    if raw.spellID then
        return ResolveSpellName(raw.spellID) or string.format(T("Spell #%d", "法术 #%d"), raw.spellID)
    end
    return T("Unknown Entry", "未知条目")
end

local ResolveSpellIcon

local function EntryIcon(entry)
    local raw = entry.raw
    if raw.itemID then
        local icon = ResolveItemIcon(raw.itemID)
        if icon then
            return icon
        end
    end
    if raw.icon and (type(raw.icon) == "number" or type(raw.icon) == "string") then
        return raw.icon
    end
    if raw.artifactID then
        local spellID = entry.category and SHAPESHIFT_SPELLS[entry.category] or nil
        local spellIcon = spellID and ResolveSpellIcon(spellID) or nil
        if spellIcon then
            return spellIcon
        end
    end
    if entry.groupKey == "warlock" and entry.category then
        local spellID = WARLOCK_SPELLS[entry.category]
        local spellIcon = spellID and ResolveSpellIcon(spellID) or nil
        if spellIcon then
            return spellIcon
        end
    end
    if raw.spellID then
        local spellIcon = ResolveSpellIcon(raw.spellID)
        if spellIcon then
            return spellIcon
        end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

ResolveSpellIcon = function(spellID)
    spellID = ReadNumber(spellID)
    if not spellID or spellID <= 0 then
        return nil
    end
    local api = _G.C_Spell
    if api and type(api.GetSpellInfo) == "function" then
        local ok, info = pcall(api.GetSpellInfo, spellID)
        if ok and type(info) == "table" then
            if type(info.iconID) == "number" and info.iconID > 0 then
                return info.iconID
            end
            if type(info.icon) == "string" and info.icon ~= "" then
                return info.icon
            end
        end
    end
    return nil
end

local function AddDetail(fields, seen, label, value)
    if type(value) ~= "string" or value == "" then
        return
    end
    if seen[label] and seen[label] == value then
        return
    end
    seen[label] = value
    fields[#fields + 1] = { label = label, value = value }
end

local function BuildDetails(entry)
    local raw = entry.raw
    local groupKey = entry.groupKey
    local fields = {}
    local seen = {}
    local locationParts = {}

    AddDetail(fields, seen, T("Category", "分类"), CategoryLabel(groupKey, entry.category))

    for _, key in ipairs(entry.sourceKeys or {}) do
        AddDetail(fields, seen, T("Source", "来源"), SourceLabel(key))
    end

    local zoneName = ResolveZoneName(raw.zoneID)
    if zoneName then
        AddDetail(fields, seen, T("Location", "地点"), zoneName)
        locationParts[#locationParts + 1] = zoneName
    end

    if raw.vendorName then
        AddDetail(fields, seen, T("Vendor", "商人"), tostring(LocalizedField(raw, "vendorName")))
    end
    if raw.vendor and not raw.vendorName then
        AddDetail(fields, seen, T("Vendor", "商人"), tostring(LocalizedField(raw, "vendor")))
    end
    if raw.npc then
        AddDetail(fields, seen, T("NPC", "NPC"), tostring(LocalizedField(raw, "npc")))
    end
    if raw.rareName or raw.rareNames then
        local rare = LocalizedField(raw, "rareNames") or LocalizedField(raw, "rareName")
        AddDetail(fields, seen, T("Rare Spawns", "稀有刷新"), tostring(rare))
    end
    if raw.bossEncounterID then
        local boss = ResolveEncounterName(raw.bossEncounterID)
        AddDetail(fields, seen, T("Boss", "首领"), boss or string.format(T("Encounter #%d", "首领 #%d"), raw.bossEncounterID))
    elseif raw.bossName then
        AddDetail(fields, seen, T("Boss", "首领"), tostring(LocalizedField(raw, "bossName")))
    end
    if raw.chestName then
        AddDetail(fields, seen, T("Treasure Chest", "宝箱"), tostring(LocalizedField(raw, "chestName")))
    end
    if raw.containerID then
        local containerName = ResolveItemName(raw.containerID)
        AddDetail(fields, seen, T("Container", "容器"), containerName or string.format(T("Item #%d", "物品 #%d"), raw.containerID))
    end
    if raw.achievementID then
        local ok, _, achName = pcall(GetAchievementInfo, raw.achievementID)
        if type(ok) == "boolean" and type(achName) == "string" then
            AddDetail(fields, seen, T("Achievement", "成就"), achName)
        else
            AddDetail(fields, seen, T("Achievement", "成就"), string.format(T("Achievement #%d", "成就 #%d"), raw.achievementID))
        end
    end
    if raw.renownFaction or raw.reputation then
        local factionID = raw.renownFaction or raw.reputation
        local factionName = ResolveFactionName(factionID)
        AddDetail(fields, seen, T("Faction", "阵营"), factionName or string.format(T("Faction #%d", "阵营 #%d"), factionID))
    end
    if raw.reputations then
        AddDetail(fields, seen, T("Faction", "阵营"), tostring(LocalizedField(raw, "reputations")))
    end
    if raw.renownRank then
        AddDetail(fields, seen, T("Renown Rank", "名望等级"), tostring(raw.renownRank))
    end
    if raw.reputationRank then
        AddDetail(fields, seen, T("Required Rank", "所需声望等级"), tostring(raw.reputationRank))
    end
    if raw.friendshipRank then
        AddDetail(fields, seen, T("Required Friendship", "所需友谊等级"), tostring(raw.friendshipRank))
    end
    if raw.faction then
        AddDetail(fields, seen, T("Faction", "阵营"), tostring(LocalizedField(raw, "faction")))
    end
    if raw.covenantID then
        local api = _G.C_Covenants
        local name = nil
        if api and type(api.GetCovenantData) == "function" then
            local ok, data = pcall(api.GetCovenantData, raw.covenantID)
            if ok and type(data) == "table" then
                name = ReadText(data.name)
            end
        end
        AddDetail(fields, seen, T("Covenant", "盟约"), name or string.format(T("Covenant #%d", "盟约 #%d"), raw.covenantID))
    end
    if raw.covenantFeature then
        AddDetail(fields, seen, T("Covenant Feature", "盟约功能"), tostring(LocalizedField(raw, "covenantFeature")))
    end
    if raw.sourceQuestID then
        local questName = ResolveQuestName(raw.sourceQuestID)
        AddDetail(fields, seen, T("Quest", "任务"), questName or string.format(T("Quest #%d", "任务 #%d"), raw.sourceQuestID))
    end
    if raw.relatedQuestID then
        local questName = ResolveQuestName(raw.relatedQuestID)
        AddDetail(fields, seen, T("Related Quest", "相关任务"), questName or string.format(T("Quest #%d", "任务 #%d"), raw.relatedQuestID))
    end
    if raw.quest or raw.campaignQuest or raw.worldQuest or raw.campaign then
        local value = LocalizedField(raw, "quest") or LocalizedField(raw, "campaignQuest")
            or LocalizedField(raw, "worldQuest") or LocalizedField(raw, "campaign")
        AddDetail(fields, seen, T("Quest", "任务"), tostring(value))
    end
    if raw.loot then
        AddDetail(fields, seen, T("Loot", "战利品"), tostring(LocalizedField(raw, "loot")))
    end
    if raw.worldEvent then
        AddDetail(fields, seen, T("World Event", "世界事件"), tostring(LocalizedField(raw, "worldEvent")))
    end
    if raw.profession then
        AddDetail(fields, seen, T("Profession", "专业技能"), tostring(LocalizedField(raw, "profession")))
    end
    if raw.region then
        AddDetail(fields, seen, T("Region", "区域"), tostring(LocalizedField(raw, "region")))
    end
    if raw.difficulty then
        AddDetail(fields, seen, T("Difficulty", "难度"), tostring(LocalizedField(raw, "difficulty")))
    end
    if raw.otherDescription then
        AddDetail(fields, seen, T("Notes", "说明"), tostring(LocalizedField(raw, "otherDescription")))
    end
    if raw.recipeID then
        AddDetail(fields, seen, T("Recipe", "配方"), string.format(T("Recipe #%d", "配方 #%d"), raw.recipeID))
    end
    if raw.fyrakkType and raw.source == "fyrakk" then
        local label = raw.fyrakkType == 1 and T("Boss loot", "首领战利品") or T("Secured Shipment", "安全货箱")
        AddDetail(fields, seen, T("Fyrakk", "菲莱克"), label)
    end
    if raw.critter then
        AddDetail(fields, seen, T("Form Type", "形态类型"), T("Critter", "小动物"))
    end
    if entry.unobtainable then
        local reason = raw.unobtainable and T("Currently unobtainable", "当前不可获得")
            or T("No source information", "暂无来源信息")
        AddDetail(fields, seen, T("Status", "状态"), reason)
    end
    if raw.itemID then
        AddDetail(fields, seen, T("Item ID", "物品 ID"), tostring(raw.itemID))
    elseif raw.artifactID then
        AddDetail(fields, seen, T("Appearance ID", "外观 ID"), tostring(raw.artifactID))
    elseif raw.questID then
        AddDetail(fields, seen, T("Quest ID", "任务 ID"), tostring(raw.questID))
    end
    return fields
end

local function BuildSummary(entry, fields)
    if entry.unobtainable then
        return T("Currently unobtainable", "当前不可获得")
    end
    local parts = {}
    local used = {}
    local function add(part)
        if type(part) == "string" and part ~= "" and not used[part] and #parts < 3 then
            used[part] = true
            parts[#parts + 1] = part
        end
    end
    for _, key in ipairs(entry.sourceKeys or {}) do
        add(SourceLabel(key))
    end
    for _, field in ipairs(fields) do
        if field.label ~= T("Source", "来源") and field.label ~= T("Category", "分类")
            and field.label ~= T("Item ID", "物品 ID") and field.label ~= T("Quest ID", "任务 ID")
            and field.label ~= T("Appearance ID", "外观 ID") and field.label ~= T("Form Type", "形态类型") then
            add(field.value)
        end
    end
    return table.concat(parts, " · ")
end

local function EntryView(entry)
    local collected = EntryCollected(entry)
    local status = collected and "collected" or (entry.unobtainable and "unobtainable" or "uncollected")
    local fields = BuildDetails(entry)
    local sourceSummary = BuildSummary(entry, fields)
    local raw = entry.raw
    local name = EntryName(entry)
    return {
        key = entry.key,
        id = entry.index,
        kind = entry.groupKey,
        isSpecial = true,
        groupKey = entry.groupKey,
        raw = raw,
        category = entry.category,
        categoryLabel = CategoryLabel(entry.groupKey, entry.category),
        name = name,
        nameLower = string.lower(tostring(name or "")),
        icon = EntryIcon(entry),
        collected = collected,
        unobtainable = entry.unobtainable == true,
        status = status,
        statusLabel = status == "collected" and T("Collected", "已收集")
            or (status == "unobtainable" and T("Unobtainable", "不可获得") or T("Not collected", "未收集")),
        statusKind = status == "collected" and "good"
            or (status == "unobtainable" and "bad" or "muted"),
        sourceKeys = entry.sourceKeys,
        sourceLabel = table.concat((function()
            local labels = {}
            for _, key in ipairs(entry.sourceKeys or {}) do
                labels[#labels + 1] = SourceLabel(key)
            end
            return labels
        end)(), " · "),
        sourceSummary = sourceSummary,
        fields = fields,
    }
end

function Extras.GetGroups()
    local groups = {}
    for _, def in ipairs(GROUP_DEFS) do
        groups[#groups + 1] = {
            key = def.key,
            title = T(def.titleEn, def.titleZh),
            description = T(def.descEn, def.descZh),
            subType = def.subType,
        }
    end
    return groups
end

function Extras.GetGroupDefinition(groupKey)
    for _, def in ipairs(GROUP_DEFS) do
        if def.key == groupKey then
            return def
        end
    end
    return nil
end

function Extras.GetCategoryOptions(groupKey)
    local def = Extras.GetGroupDefinition(groupKey)
    local items = { { value = "all", text = T("All", "全部") } }
    if not def or not def.subType then
        return items
    end
    local order
    if def.subType == "drake" then
        order = DRAKE_ORDER
    elseif def.subType == "shapeshift" then
        order = SHAPESHIFT_ORDER
    elseif def.subType == "warlock" then
        order = WARLOCK_ORDER
    end
    local seen = {}
    if order then
        for _, key in ipairs(order) do
            if key ~= "all" then
                items[#items + 1] = { value = key, text = CategoryLabel(groupKey, key) }
                seen[key] = true
            end
        end
    end
    for _, entry in ipairs(normalizedByGroup[groupKey] or {}) do
        local key = entry.category
        if key and key ~= "all" and not seen[key] then
            seen[key] = true
            items[#items + 1] = { value = key, text = CategoryLabel(groupKey, key) }
        end
    end
    return items
end

function Extras.GetSourceOptions(groupKey)
    local items = { { value = "all", text = T("All sources", "全部来源") } }
    local seen = {}
    local keys = {}
    for _, entry in ipairs(normalizedByGroup[groupKey] or {}) do
        for _, key in ipairs(entry.sourceKeys or {}) do
            if not seen[key] then
                seen[key] = true
                keys[#keys + 1] = key
            end
        end
    end
    local rank = {}
    for index, key in ipairs(SOURCE_ORDER) do
        rank[key] = index
    end
    table.sort(keys, function(a, b)
        local ra, rb = rank[a] or 999, rank[b] or 999
        if ra == rb then
            return tostring(a) < tostring(b)
        end
        return ra < rb
    end)
    for _, key in ipairs(keys) do
        items[#items + 1] = { value = key, text = SourceLabel(key) }
    end
    return items
end

function Extras.GetEntryByKey(key)
    local entry = normalizedByKey[key]
    if not entry then
        return nil
    end
    return EntryView(entry)
end

function Extras.GetProgress(groupKey)
    if progressCache[groupKey] then
        return progressCache[groupKey]
    end
    local entries = normalizedByGroup[groupKey]
    if not entries then
        return nil
    end
    local progress = {
        group = groupKey,
        total = 0,
        collected = 0,
        uncollected = 0,
        unobtainable = 0,
        percent = 0,
    }
    for _, entry in ipairs(entries) do
        progress.total = progress.total + 1
        if EntryCollected(entry) then
            progress.collected = progress.collected + 1
        elseif entry.unobtainable then
            progress.unobtainable = progress.unobtainable + 1
        else
            progress.uncollected = progress.uncollected + 1
        end
    end
    if progress.total > 0 then
        progress.percent = progress.collected / progress.total
    end
    progressCache[groupKey] = progress
    return progress
end

function Extras.GetTotalProgress()
    local total = {
        total = 0,
        collected = 0,
        uncollected = 0,
        unobtainable = 0,
        percent = 0,
        groups = #GROUP_DEFS,
    }
    for _, def in ipairs(GROUP_DEFS) do
        local progress = Extras.GetProgress(def.key)
        if progress then
            total.total = total.total + progress.total
            total.collected = total.collected + progress.collected
            total.uncollected = total.uncollected + progress.uncollected
            total.unobtainable = total.unobtainable + progress.unobtainable
        end
    end
    if total.total > 0 then
        total.percent = total.collected / total.total
    end
    return total
end

function Extras.GetGroupIcon(groupKey)
    local list = normalizedByGroup[groupKey]
    if not list or #list == 0 then
        return nil
    end
    for index = 1, math.min(#list, 12) do
        local icon = EntryIcon(list[index])
        if type(icon) == "string" and icon ~= "Interface\\Icons\\INV_Misc_QuestionMark" then
            return icon
        end
    end
    return EntryIcon(list[1])
end

function Extras.Query(filters)
    filters = filters or {}
    local groupKey = filters.group or "manuscripts"
    local category = filters.category or "all"
    local statusFilter = filters.status or "all"
    local sourceFilter = filters.source or "all"
    local text = type(filters.text) == "string" and filters.text:lower() or ""
    local groupEntries = normalizedByGroup[groupKey] or {}
    local results = {}
    local meta = {
        group = groupKey,
        total = 0,
        collected = 0,
        uncollected = 0,
        unobtainable = 0,
        visible = 0,
    }
    local catOrder = CategoryOrder(groupKey)
    local catRank = {}
    if catOrder then
        for index, key in ipairs(catOrder) do
            catRank[key] = index
        end
    end
    local base = {}
    for _, entry in ipairs(groupEntries) do
        if category == "all" or entry.category == category then
            local view = EntryView(entry)
            local matches = true
            if text ~= "" then
                local searchParts = {
                    view.name, view.sourceSummary, view.categoryLabel, view.sourceLabel,
                    entry.raw.name, entry.raw.nameZh,
                }
                for _, field in ipairs(view.fields or {}) do
                    searchParts[#searchParts + 1] = field.value
                end
                local haystack = table.concat(searchParts, " "):lower()
                matches = haystack:find(text, 1, true) ~= nil
            end
            if matches and sourceFilter ~= "all" then
                local found = false
                for _, key in ipairs(entry.sourceKeys or {}) do
                    if key == sourceFilter then
                        found = true
                        break
                    end
                end
                matches = found
            end
            if matches then
                base[#base + 1] = { entry = entry, view = view, order = entry.index }
            end
        end
    end
    local sortKey = filters.sort or "category"
    if sortKey == "name" then
        table.sort(base, function(a, b)
            local an = a.view.nameLower or ""
            local bn = b.view.nameLower or ""
            if an ~= bn then
                return an < bn
            end
            return a.entry.index < b.entry.index
        end)
    else
        table.sort(base, function(a, b)
            local ca = catRank[a.entry.category or ""] or 99
            local cb = catRank[b.entry.category or ""] or 99
            if ca == cb then
                return a.entry.index < b.entry.index
            end
            return ca < cb
        end)
    end
    for _, item in ipairs(base) do
        local view = item.view
        meta.total = meta.total + 1
        if view.collected then
            meta.collected = meta.collected + 1
        elseif view.unobtainable then
            meta.unobtainable = meta.unobtainable + 1
        else
            meta.uncollected = meta.uncollected + 1
        end
        local include = true
        if statusFilter == "collected" then
            include = view.collected
        elseif statusFilter == "uncollected" then
            include = not view.collected and not view.unobtainable
        elseif statusFilter == "unobtainable" then
            include = not view.collected and view.unobtainable
        end
        if include then
            results[#results + 1] = view
        end
    end
    meta.visible = #results
    return results, meta
end

function Extras.GetSourceLabel(key)
    return SourceLabel(key)
end

function Extras.GetEntryTooltip(view)
    if not view then
        return nil
    end
    return {
        title = view.name,
        status = {
            text = view.statusLabel,
            kind = view.statusKind,
        },
        fields = view.fields,
        width = 360,
    }
end
