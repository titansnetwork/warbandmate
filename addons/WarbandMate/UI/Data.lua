local addonName, ns = ...

local UI = ns.UI

-- Shared data resolvers and formatters. Modules should use these instead of
-- calling C_Item / C_Spell / class-color APIs directly, so unknown IDs and
-- missing APIs degrade to the same localized placeholders everywhere.
local Data = {}
UI.Data = Data

local itemCache = {}
local spellCache = {}
local toyCache = {}
local mountCache = {}
local petCache = {}
local transmogCache = {}

-- Bound shared resolver caches so long sessions and large warbands cannot
-- grow UI.Data memory without limit. Clearing on overflow keeps the hot recent
-- entries (the triggering item) and avoids per-write LRU bookkeeping.
Data.CACHE_LIMITS = {
    item = 4096,
    spell = 1024,
    toy = 2048,
    mount = 2048,
    pet = 4096,
    transmog = 2048,
}
local cacheSizes = setmetatable({}, { __mode = "k" })

local function CacheStore(cache, key, value, limit)
    if cache[key] == nil then
        cacheSizes[cache] = (cacheSizes[cache] or 0) + 1
    end
    cache[key] = value
    if limit and (cacheSizes[cache] or 0) > limit then
        for existing in pairs(cache) do
            cache[existing] = nil
        end
        cache[key] = value
        cacheSizes[cache] = 1
    end
end

local function SafeNumber(value)
    if type(value) == "number" then
        if value ~= value or value == math.huge or value == -math.huge then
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
    if type(value) == "string" and value ~= "" then
        return SafeNumber(tonumber(value))
    end
    return nil
end

local function SafeText(value)
    if type(value) ~= "string" or value == "" then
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

local function ItemIDFromValue(value)
    if type(value) == "number" then
        local number = SafeNumber(value)
        return number and number > 0 and math.floor(number) or nil
    end
    if type(value) == "string" then
        local id = value:match("item:(%d+)") or value:match("|Hitem:(%d+)") or value
        local number = SafeNumber(id)
        return number and number > 0 and math.floor(number) or nil
    end
    if type(value) == "table" then
        return ItemIDFromValue(value.itemID or value.itemId or value.id or value.link or value.hyperlink)
    end
    return nil
end

local FALLBACK_QUALITY = {
    [0] = { 0.62, 0.62, 0.62 },
    [1] = { 0.92, 0.92, 0.92 },
    [2] = { 0.22, 0.78, 0.25 },
    [3] = { 0.25, 0.55, 0.95 },
    [4] = { 0.72, 0.38, 0.95 },
    [5] = { 1.0, 0.58, 0.15 },
    [6] = { 0.95, 0.83, 0.45 },
    [7] = { 0.35, 0.78, 0.92 },
}

local CLASS_FALLBACK_COLORS = {
    WARRIOR = { 0.78, 0.61, 0.43 },
    PALADIN = { 0.96, 0.55, 0.73 },
    HUNTER = { 0.67, 0.83, 0.45 },
    ROGUE = { 1.00, 0.96, 0.41 },
    PRIEST = { 1.00, 1.00, 1.00 },
    DEATHKNIGHT = { 0.77, 0.12, 0.23 },
    SHAMAN = { 0.00, 0.44, 0.87 },
    MAGE = { 0.25, 0.78, 0.92 },
    WARLOCK = { 0.58, 0.51, 0.79 },
    MONK = { 0.00, 1.00, 0.59 },
    DRUID = { 1.00, 0.49, 0.04 },
    DEMONHUNTER = { 0.64, 0.19, 0.79 },
    EVOKER = { 0.20, 0.58, 0.50 },
}

local CLASS_NAMES = {
    WARRIOR = { en = "Warrior", zh = "战士" },
    PALADIN = { en = "Paladin", zh = "圣骑士" },
    HUNTER = { en = "Hunter", zh = "猎人" },
    ROGUE = { en = "Rogue", zh = "潜行者" },
    PRIEST = { en = "Priest", zh = "牧师" },
    DEATHKNIGHT = { en = "Death Knight", zh = "死亡骑士" },
    SHAMAN = { en = "Shaman", zh = "萨满祭司" },
    MAGE = { en = "Mage", zh = "法师" },
    WARLOCK = { en = "Warlock", zh = "术士" },
    MONK = { en = "Monk", zh = "武僧" },
    DRUID = { en = "Druid", zh = "德鲁伊" },
    DEMONHUNTER = { en = "Demon Hunter", zh = "恶魔猎手" },
    EVOKER = { en = "Evoker", zh = "唤魔师" },
}

local CLASS_BY_ID = {
    [1] = "WARRIOR", [2] = "PALADIN", [3] = "HUNTER", [4] = "ROGUE", [5] = "PRIEST",
    [6] = "DEATHKNIGHT", [7] = "SHAMAN", [8] = "MAGE", [9] = "WARLOCK", [10] = "MONK",
    [11] = "DRUID", [12] = "DEMONHUNTER", [13] = "EVOKER",
}

local QUALITY_NAMES = {
    [0] = { en = "Poor", zh = "劣质" },
    [1] = { en = "Common", zh = "普通" },
    [2] = { en = "Uncommon", zh = "优秀" },
    [3] = { en = "Rare", zh = "精良" },
    [4] = { en = "Epic", zh = "史诗" },
    [5] = { en = "Legendary", zh = "传说" },
    [6] = { en = "Artifact", zh = "神器" },
    [7] = { en = "Heirloom", zh = "传家宝" },
}

local PROFESSION_NAMES = {
    blacksmithing = { en = "Blacksmithing", zh = "锻造" },
    engineering = { en = "Engineering", zh = "工程学" },
    alchemy = { en = "Alchemy", zh = "炼金术" },
    enchanting = { en = "Enchanting", zh = "附魔" },
    herbalism = { en = "Herbalism", zh = "草药学" },
    mining = { en = "Mining", zh = "采矿" },
    leatherworking = { en = "Leatherworking", zh = "制皮" },
    tailoring = { en = "Tailoring", zh = "裁缝" },
    jewelcrafting = { en = "Jewelcrafting", zh = "珠宝加工" },
    inscription = { en = "Inscription", zh = "铭文" },
    skinning = { en = "Skinning", zh = "剥皮" },
    fishing = { en = "Fishing", zh = "钓鱼" },
    cooking = { en = "Cooking", zh = "烹饪" },
    archaeology = { en = "Archaeology", zh = "考古学" },
    classic = { en = "Classic", zh = "经典旧世" },
    tbc = { en = "The Burning Crusade", zh = "燃烧的远征" },
    wotlk = { en = "Wrath of the Lich King", zh = "巫妖王之怒" },
    cata = { en = "Cataclysm", zh = "大灾变" },
    mop = { en = "Mists of Pandaria", zh = "熊猫人之谜" },
    wod = { en = "Warlords of Draenor", zh = "德拉诺之王" },
    legion = { en = "Legion", zh = "军团再临" },
    bfa = { en = "Battle for Azeroth", zh = "争霸艾泽拉斯" },
    shadowlands = { en = "Shadowlands", zh = "暗影国度" },
    dragonflight = { en = "Dragonflight", zh = "巨龙时代" },
    tww = { en = "The War Within", zh = "地心之战" },
    midnight = { en = "Midnight", zh = "至暗之夜" },
    current = { en = "Current", zh = "当前" },
}

function Data.Localized(key, en, zh)
    if key == "item" then
        return ns.isZh and zh or en
    end
    return ns.T(en, zh)
end

function Data.QualityColor(quality)
    quality = tonumber(quality) or 1
    local color = FALLBACK_QUALITY[quality]
    if ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality] then
        local q = ITEM_QUALITY_COLORS[quality]
        if q.r and q.g and q.b then
            color = { q.r, q.g, q.b }
        end
    elseif C_Item and type(C_Item.GetItemQualityColor) == "function" then
        local ok, r, g, b = pcall(C_Item.GetItemQualityColor, quality)
        if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then
            color = { r, g, b }
        end
    end
    return color or FALLBACK_QUALITY[1]
end

function Data.QualityName(quality)
    local item = QUALITY_NAMES[tonumber(quality) or 1] or QUALITY_NAMES[1]
    return ns.T(item.en, item.zh)
end

function Data.ClassInfo(classFile, classID)
    local token = classFile
    if (type(token) ~= "string" or token == "") and classID then
        token = CLASS_BY_ID[tonumber(classID) or 0]
    end
    token = string.upper(tostring(token or ""))
    if token ~= "" and not CLASS_NAMES[token] then
        local numeric = tonumber(token)
        if numeric and CLASS_BY_ID[numeric] then
            token = CLASS_BY_ID[numeric]
        else
            local lowerToken = string.lower(token)
            for key, entry in pairs(CLASS_NAMES) do
                if string.lower(tostring(entry.en)) == lowerToken or entry.zh == token then
                    token = key
                    break
                end
            end
        end
    end
    if token == "" or token == "UNKNOWN" then
        return {
            token = "UNKNOWN",
            name = ns.T("Unknown", "未知"),
            color = { 0.62, 0.64, 0.68 },
            icon = "Interface\\Icons\\INV_Misc_QuestionMark",
        }
    end
    local entry = CLASS_NAMES[token]
    local name = entry and ns.T(entry.en, entry.zh) or token
    local color = CLASS_FALLBACK_COLORS[token] or { 0.62, 0.64, 0.68 }
    local classColor = nil
    if C_ClassColor and C_ClassColor.GetClassColor then
        local ok, c = pcall(C_ClassColor.GetClassColor, token)
        if ok and type(c) == "table" then
            classColor = { c.r or c[1] or color[1], c.g or c[2] or color[2], c.b or c[3] or color[3] }
        end
    elseif RAID_CLASS_COLORS and RAID_CLASS_COLORS[token] then
        local c = RAID_CLASS_COLORS[token]
        classColor = { c.r or c[1] or color[1], c.g or c[2] or color[2], c.b or c[3] or color[3] }
    end
    if classColor then
        color = classColor
    end
    -- Try the official API for localized class names if available.
    local okName = false
    if GetClassInfo and type(classID) == "number" then
        local ok, localized = pcall(GetClassInfo, classID)
        if ok and type(localized) == "string" and localized ~= "" then
            name = localized
            okName = true
        end
    end
    if not okName and C_ClassInfo and type(C_ClassInfo.GetClassInfo) == "function" and classID then
        local ok, info = pcall(C_ClassInfo.GetClassInfo, classID)
        if ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
            name = info.name
        end
    end
    return {
        token = token,
        name = name,
        color = color,
        icon = "Interface\\Icons\\ClassIcon_" .. string.lower(token),
    }
end

function Data.ClassIconTexture(classFile, classID)
    return Data.ClassInfo(classFile, classID).icon
end

function Data.ClassName(classFile, classID)
    return Data.ClassInfo(classFile, classID).name
end

local function ValidIconTexture(value)
    if type(value) == "string" then
        return value ~= ""
    end
    return type(value) == "number" and value > 0
end

function Data.IsAtlasAvailable(atlas)
    if type(atlas) ~= "string" or atlas == "" then
        return false
    end
    local namespace = rawget(_G, "C_Texture")
    local getter = type(namespace) == "table" and namespace.GetAtlasInfo or nil
    if type(getter) ~= "function" then
        return false
    end
    local ok, info = pcall(getter, atlas)
    if not ok or type(info) ~= "table" then
        return false
    end
    local width = tonumber(info.width)
    local height = tonumber(info.height)
    return width ~= nil and height ~= nil and width > 0 and height > 0
end

function Data.NormalizeIcon(spec)
    if spec == nil or spec == false then
        return nil
    end
    if ValidIconTexture(spec) then
        return { kind = "texture", path = spec }
    end
    if type(spec) ~= "table" then
        return nil
    end
    local kind = spec.kind
    local atlas = spec.atlas
    if atlas == nil and kind == "atlas" then
        atlas = spec.path
    end
    if type(atlas) == "string" and atlas ~= "" then
        return { kind = "atlas", path = atlas }
    end
    local texture = spec.texture
    if texture == nil and kind == "texture" then
        texture = spec.path
    end
    if texture == nil and spec.icon ~= nil and spec.icon ~= spec then
        return Data.NormalizeIcon(spec.icon)
    end
    if ValidIconTexture(texture) then
        return { kind = "texture", path = texture }
    end
    return nil
end

local RACE_ATLAS_ALIASES = {
    scourge = { "undead", "scourge" },
    zandalaritroll = { "zandalari" },
    highmountaintauren = { "highmountain" },
    lightforgeddraenei = { "lightforged" },
    earthendwarf = { "earthen" },
    earthen = { "earthen", "earthendwarf" },
    harronir = { "haranir" },
    haranir = { "haranir" },
    magharorc = { "magharorc", "maghar" },
    kultiran = { "kultiran", "kultiranhuman", "kultianhuman" },
    kulthiran = { "kultiran", "kultiranhuman", "kultianhuman" },
}

local RACE_ATLAS_FORMATS = {
    "raceicon128-%s-%s",
    "raceicon-%s-%s",
    "raceicon64-%s-%s",
    "raceicon128-%s%s",
    "raceicon-%s%s",
    "raceicon64-%s%s",
}

local raceAtlasCache = {}
local specIconCache = {}

local function NormalizeRaceKey(token)
    local key = string.lower(tostring(token or ""))
    key = key:gsub("[%s'%-_]", "")
    return key
end

local function ResolveRaceToken(token)
    if type(token) == "number" and token > 0 then
        local namespace = rawget(_G, "C_CreatureInfo")
        local getter = type(namespace) == "table" and namespace.GetRaceInfo or nil
        if type(getter) == "function" then
            local ok, info = pcall(getter, token)
            if ok and type(info) == "table" then
                token = info.clientFileString or info.clientFile or info.name
            end
        end
    end
    if type(token) == "table" then
        token = token.raceFile or token.token or token.clientFile or token.clientFileString or token.race
    end
    return type(token) == "string" and token or nil
end

local function FindRaceAtlas(token, gender)
    local key = NormalizeRaceKey(token)
    if key == "" then
        return nil
    end
    gender = gender == "female" and "female" or "male"
    local cacheKey = key .. "|" .. gender
    local cached = raceAtlasCache[cacheKey]
    if cached ~= nil then
        return cached or nil
    end
    local aliases = RACE_ATLAS_ALIASES[key]
    local candidates = {}
    if aliases then
        for _, alias in ipairs(aliases) do
            candidates[#candidates + 1] = alias
        end
    end
    local hasKey = false
    for _, alias in ipairs(candidates) do
        if alias == key then
            hasKey = true
            break
        end
    end
    if not hasKey then
        candidates[#candidates + 1] = key
    end
    for _, alias in ipairs(candidates) do
        for _, format in ipairs(RACE_ATLAS_FORMATS) do
            local atlas = string.format(format, alias, gender)
            if Data.IsAtlasAvailable(atlas) then
                raceAtlasCache[cacheKey] = atlas
                return atlas
            end
        end
    end
    raceAtlasCache[cacheKey] = false
    return nil
end

function Data.RaceIcon(raceToken, gender)
    local token = ResolveRaceToken(raceToken)
    if not token or token == "" then
        return nil
    end
    local atlas = FindRaceAtlas(token, gender)
    if atlas then
        return { kind = "atlas", path = atlas }
    end
    return nil
end

function Data.FactionIcon(faction)
    local atlas, fallback
    if faction == "Alliance" then
        atlas = "FactionIcon-Alliance"
        fallback = "Interface\\FriendsFrame\\PlusManz-Alliance"
    elseif faction == "Horde" then
        atlas = "FactionIcon-Horde"
        fallback = "Interface\\FriendsFrame\\PlusManz-Horde"
    else
        return nil
    end
    if Data.IsAtlasAvailable(atlas) then
        return { kind = "atlas", path = atlas }
    end
    return { kind = "texture", path = fallback }
end

function Data.SpecIcon(specID)
    specID = tonumber(specID)
    if not specID or specID <= 0 then
        return nil
    end
    local cached = specIconCache[specID]
    if cached ~= nil then
        return cached or nil
    end
    local icon
    local namespace = rawget(_G, "C_SpecializationInfo")
    local getter = type(namespace) == "table" and namespace.GetSpecializationInfoByID
        or rawget(_G, "GetSpecializationInfoByID")
    if type(getter) == "function" then
        local ok, _, _, _, value = pcall(getter, specID)
        if ok and ValidIconTexture(value) then
            icon = value
        end
    end
    if icon == nil then
        local getSpec = type(namespace) == "table" and namespace.GetSpecialization
            or rawget(_G, "GetSpecialization")
        local getInfo = type(namespace) == "table" and namespace.GetSpecializationInfo
            or rawget(_G, "GetSpecializationInfo")
        if type(getSpec) == "function" and type(getInfo) == "function" then
            local okIndex, index = pcall(getSpec)
            if okIndex and index then
                local okInfo, id, _, _, value = pcall(getInfo, index)
                if okInfo and tonumber(id) == specID and ValidIconTexture(value) then
                    icon = value
                end
            end
        end
    end
    if icon ~= nil then
        local result = { kind = "texture", path = icon }
        specIconCache[specID] = result
        return result
    end
    specIconCache[specID] = false
    return nil
end

-- Shared playable specialization catalog (Retail; class -> spec order matches
-- the client specialization list). API enumeration appends future specs.
local SPEC_DEFS = {
    { id = 71, class = "WARRIOR", nameZh = "武器", nameEn = "Arms", role = "DAMAGER" },
    { id = 72, class = "WARRIOR", nameZh = "狂怒", nameEn = "Fury", role = "DAMAGER" },
    { id = 73, class = "WARRIOR", nameZh = "防护", nameEn = "Protection", role = "TANK" },
    { id = 65, class = "PALADIN", nameZh = "神圣", nameEn = "Holy", role = "HEALER" },
    { id = 66, class = "PALADIN", nameZh = "防护", nameEn = "Protection", role = "TANK" },
    { id = 70, class = "PALADIN", nameZh = "惩戒", nameEn = "Retribution", role = "DAMAGER" },
    { id = 253, class = "HUNTER", nameZh = "野兽控制", nameEn = "Beast Mastery", role = "DAMAGER" },
    { id = 254, class = "HUNTER", nameZh = "射击", nameEn = "Marksmanship", role = "DAMAGER" },
    { id = 255, class = "HUNTER", nameZh = "生存", nameEn = "Survival", role = "DAMAGER" },
    { id = 259, class = "ROGUE", nameZh = "奇袭", nameEn = "Assassination", role = "DAMAGER" },
    { id = 260, class = "ROGUE", nameZh = "狂徒", nameEn = "Outlaw", role = "DAMAGER" },
    { id = 261, class = "ROGUE", nameZh = "敏锐", nameEn = "Subtlety", role = "DAMAGER" },
    { id = 256, class = "PRIEST", nameZh = "戒律", nameEn = "Discipline", role = "HEALER" },
    { id = 257, class = "PRIEST", nameZh = "神圣", nameEn = "Holy", role = "HEALER" },
    { id = 258, class = "PRIEST", nameZh = "暗影", nameEn = "Shadow", role = "DAMAGER" },
    { id = 250, class = "DEATHKNIGHT", nameZh = "鲜血", nameEn = "Blood", role = "TANK" },
    { id = 251, class = "DEATHKNIGHT", nameZh = "冰霜", nameEn = "Frost", role = "DAMAGER" },
    { id = 252, class = "DEATHKNIGHT", nameZh = "邪恶", nameEn = "Unholy", role = "DAMAGER" },
    { id = 262, class = "SHAMAN", nameZh = "元素", nameEn = "Elemental", role = "DAMAGER" },
    { id = 263, class = "SHAMAN", nameZh = "增强", nameEn = "Enhancement", role = "DAMAGER" },
    { id = 264, class = "SHAMAN", nameZh = "恢复", nameEn = "Restoration", role = "HEALER" },
    { id = 62, class = "MAGE", nameZh = "奥术", nameEn = "Arcane", role = "DAMAGER" },
    { id = 63, class = "MAGE", nameZh = "火焰", nameEn = "Fire", role = "DAMAGER" },
    { id = 64, class = "MAGE", nameZh = "冰霜", nameEn = "Frost", role = "DAMAGER" },
    { id = 265, class = "WARLOCK", nameZh = "痛苦", nameEn = "Affliction", role = "DAMAGER" },
    { id = 266, class = "WARLOCK", nameZh = "恶魔学识", nameEn = "Demonology", role = "DAMAGER" },
    { id = 267, class = "WARLOCK", nameZh = "毁灭", nameEn = "Destruction", role = "DAMAGER" },
    { id = 268, class = "MONK", nameZh = "酒仙", nameEn = "Brewmaster", role = "TANK" },
    { id = 270, class = "MONK", nameZh = "织雾", nameEn = "Mistweaver", role = "HEALER" },
    { id = 269, class = "MONK", nameZh = "踏风", nameEn = "Windwalker", role = "DAMAGER" },
    { id = 102, class = "DRUID", nameZh = "平衡", nameEn = "Balance", role = "DAMAGER" },
    { id = 103, class = "DRUID", nameZh = "野性", nameEn = "Feral", role = "DAMAGER" },
    { id = 104, class = "DRUID", nameZh = "守护", nameEn = "Guardian", role = "TANK" },
    { id = 105, class = "DRUID", nameZh = "恢复", nameEn = "Restoration", role = "HEALER" },
    { id = 577, class = "DEMONHUNTER", nameZh = "浩劫", nameEn = "Havoc", role = "DAMAGER" },
    { id = 581, class = "DEMONHUNTER", nameZh = "复仇", nameEn = "Vengeance", role = "TANK" },
    { id = 1480, class = "DEMONHUNTER", nameZh = "噬灭", nameEn = "Devourer", role = "DAMAGER" },
    { id = 1467, class = "EVOKER", nameZh = "湮灭", nameEn = "Devastation", role = "DAMAGER" },
    { id = 1468, class = "EVOKER", nameZh = "恩护", nameEn = "Preservation", role = "HEALER" },
    { id = 1473, class = "EVOKER", nameZh = "增辉", nameEn = "Augmentation", role = "DAMAGER" },
}

local specDefByID, specDefsByClass, specInfoCache = {}, {}, {}

local function IsZhLocale()
    if ns and ns.isZh ~= nil then
        return ns.isZh and true or false
    end
    local locale = type(GetLocale) == "function" and GetLocale() or "enUS"
    return locale == "zhCN" or locale == "zhTW"
end

local function SpecApi()
    local namespace = rawget(_G, "C_SpecializationInfo")
    return namespace, function(name)
        if type(namespace) == "table" and type(namespace[name]) == "function" then
            return namespace[name]
        end
        return rawget(_G, name)
    end
end

local function BuildSpecInfo(def, apiName, apiRole)
    local zh = IsZhLocale()
    local name = apiName
    if type(name) ~= "string" or name == "" or def then
        name = zh and def.nameZh or def.nameEn
    end
    local role = (type(apiRole) == "string" and apiRole ~= "" and apiRole) or def.role or "DAMAGER"
    return {
        id = def.id,
        classToken = def.class,
        name = tostring(name or def.nameEn or ""),
        nameZh = def.nameZh,
        nameEn = def.nameEn,
        role = role,
        icon = Data.SpecIcon(def.id),
    }
end

for _, def in ipairs(SPEC_DEFS) do
    specDefByID[def.id] = def
    specDefsByClass[def.class] = specDefsByClass[def.class] or {}
    specDefsByClass[def.class][#specDefsByClass[def.class] + 1] = def
end

function Data.SpecInfo(specID)
    specID = tonumber(specID)
    if not specID or specID <= 0 then
        return nil
    end
    local cached = specInfoCache[specID]
    if cached ~= nil then
        return cached or nil
    end
    local def = specDefByID[specID]
    local info
    if def then
        info = BuildSpecInfo(def, nil, nil)
    else
        local _, getter = SpecApi()
        local getterFn = getter("GetSpecializationInfoByID")
        if type(getterFn) == "function" then
            local ok, _, apiName, _, _, apiRole, apiClass = pcall(getterFn, specID)
            if ok and type(apiName) == "string" and apiName ~= "" then
                info = {
                    id = specID,
                    classToken = type(apiClass) == "string" and string.upper(apiClass) or nil,
                    name = apiName,
                    role = type(apiRole) == "string" and apiRole or "DAMAGER",
                    icon = Data.SpecIcon(specID),
                }
            end
        end
    end
    specInfoCache[specID] = info or false
    return info
end

function Data.SpecsForClass(classToken, classID)
    local token = type(classToken) == "string" and string.upper(classToken) or ""
    local result, seen = {}, {}
    for _, def in ipairs(specDefsByClass[token] or {}) do
        local info = Data.SpecInfo(def.id)
        if info then
            result[#result + 1] = info
            seen[def.id] = true
        end
    end
    local _, getter = SpecApi()
    local fn = getter("GetSpecializationInfoForClassID")
    if type(fn) == "function" and tonumber(classID) then
        for index = 1, 8 do
            local ok, id, apiName, _, _, apiRole, apiClass = pcall(fn, tonumber(classID), index)
            id = ok and tonumber(id) or nil
            if not id or id <= 0 then
                break
            end
            if not seen[id] then
                seen[id] = true
                local info = Data.SpecInfo(id)
                if not info and type(apiName) == "string" and apiName ~= "" then
                    info = {
                        id = id,
                        classToken = type(apiClass) == "string" and string.upper(apiClass) or token,
                        name = apiName,
                        role = type(apiRole) == "string" and apiRole or "DAMAGER",
                        icon = Data.SpecIcon(id),
                    }
                end
                if info then
                    result[#result + 1] = info
                end
            end
        end
    end
    return result
end

function Data.SpecName(specID)
    local info = Data.SpecInfo(specID)
    return info and info.name or ns.T("Unknown", "未知")
end

function Data.SpecRoleName(role)
    if role == "TANK" then
        return ns.T("Tank", "坦克")
    elseif role == "HEALER" then
        return ns.T("Healer", "治疗")
    elseif role == "DAMAGER" then
        return ns.T("Damage", "伤害输出")
    end
    return ns.T("Unknown", "未知")
end

local EXPANSION_LEVEL_KEYS = {
    vanilla = 0,
    classic = 0,
    wow = 0,
    tbc = 1,
    theburningcrusade = 1,
    burningcrusade = 1,
    wotlk = 2,
    wrathofthelichking = 2,
    wrath = 2,
    cata = 3,
    cataclysm = 3,
    mop = 4,
    mistsofpandaria = 4,
    wod = 5,
    warlordsofdraenor = 5,
    draenor = 5,
    legion = 6,
    bfa = 7,
    battleforazeroth = 7,
    shadowlands = 8,
    sl = 8,
    dragonflight = 9,
    df = 9,
    tww = 10,
    thewarwithin = 10,
    warwithin = 10,
    midnight = 11,
    mn = 11,
    lasttitan = 12,
}

local expansionDisplayCache = {}

function Data.ExpansionLevel(expansion)
    if type(expansion) == "number" then
        if expansion >= 0 and expansion == math.floor(expansion) then
            return expansion
        end
        return nil
    end
    if type(expansion) ~= "string" or expansion == "" then
        return nil
    end
    local numeric = tonumber(expansion)
    if numeric and numeric >= 0 and numeric == math.floor(numeric) then
        return numeric
    end
    local key = string.lower(expansion):gsub("[%s'%-_]", "")
    return EXPANSION_LEVEL_KEYS[key]
end

function Data.ExpansionDisplay(expansion)
    local level = Data.ExpansionLevel(expansion)
    if not level then
        return nil
    end
    local cached = expansionDisplayCache[level]
    if cached ~= nil then
        return cached or nil
    end
    local getter = rawget(_G, "GetExpansionDisplayInfo")
    if type(getter) ~= "function" then
        return nil
    end
    local ok, info = pcall(getter, level)
    if not ok or type(info) ~= "table" then
        local enum = rawget(_G, "Enum")
        local releaseType = type(enum) == "table" and type(enum.ReleaseType) == "table"
            and enum.ReleaseType.Original or nil
        if releaseType ~= nil then
            ok, info = pcall(getter, level, releaseType)
        else
            ok = false
        end
        if not ok or type(info) ~= "table" then
            -- Do not cache transient failures; retry on the next lookup.
            return nil
        end
    end
    local result
    local logo = ValidIconTexture(info.logo) and info.logo or nil
    local background = ValidIconTexture(info.highResBackgroundID) and info.highResBackgroundID or nil
    if not background and ValidIconTexture(info.lowResBackgroundID) then
        background = info.lowResBackgroundID
    end
    local banner = type(info.banner) == "string" and info.banner ~= ""
        and Data.IsAtlasAvailable(info.banner) and info.banner or nil
    if logo or background or banner then
        result = {
            level = level,
            logo = logo,
            background = background,
            banner = banner,
        }
        expansionDisplayCache[level] = result
    end
    return result
end

function Data.ResetExpansionDisplayCache()
    expansionDisplayCache = {}
end

local function ExpansionBannerReused(level, display)
    if not display or type(display.banner) ~= "string" or not level or level <= 0 then
        return false
    end
    local previous = Data.ExpansionDisplay(level - 1)
    return previous ~= nil and previous.banner == display.banner
end

function Data.ExpansionName(expansion, fallback)
    local level = Data.ExpansionLevel(expansion)
    if level ~= nil then
        local value = rawget(_G, "EXPANSION_NAME" .. tostring(level))
        if type(value) == "string" and value ~= "" then
            return value
        end
    end
    return fallback or ns.T("Unknown expansion", "未知资料片")
end

function Data.ExpansionIcon(expansion)
    local display = Data.ExpansionDisplay(expansion)
    if not display then
        return nil
    end
    if display.logo then
        return { kind = "texture", path = display.logo }
    end
    if display.banner and not ExpansionBannerReused(display.level, display) then
        return { kind = "atlas", path = display.banner }
    end
    return nil
end

-- Expansion key art (wide artwork) for cards/banners. Prefer the validated
-- texture atlas: raw expansion background fileIDs can resolve to green/missing
-- placeholders in the live client, while the atlas renders reliably. Some
-- expansions (Midnight) reuse the previous expansion's banner atlas, so fall
-- back to the validated logo texture rather than showing the wrong expansion.
function Data.ExpansionArt(expansion)
    local display = Data.ExpansionDisplay(expansion)
    if not display then
        return nil
    end
    if display.banner and not ExpansionBannerReused(display.level, display) then
        return { kind = "atlas", path = display.banner }
    end
    if display.logo then
        return { kind = "texture", path = display.logo }
    end
    return nil
end

local PROFESSION_ICONS = {
    blacksmithing = "Interface\\Icons\\Trade_BlackSmithing",
    engineering = "Interface\\Icons\\Trade_Engineering",
    alchemy = "Interface\\Icons\\Trade_Alchemy",
    enchanting = "Interface\\Icons\\Trade_Engraving",
    herbalism = "Interface\\Icons\\Trade_Herbalism",
    mining = "Interface\\Icons\\Trade_Mining",
    leatherworking = "Interface\\Icons\\Trade_LeatherWorking",
    tailoring = "Interface\\Icons\\Trade_Tailoring",
    jewelcrafting = "Interface\\Icons\\INV_Misc_Gem_01",
    inscription = "Interface\\Icons\\INV_Inscription_Tradeskill01",
    skinning = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
    fishing = "Interface\\Icons\\Trade_Fishing",
    cooking = "Interface\\Icons\\INV_Misc_Food_15",
    archaeology = "Interface\\Icons\\Trade_Archaeology",
}

function Data.ProfessionName(profId)
    local item = PROFESSION_NAMES[profId]
    if item then
        return ns.T(item.en, item.zh)
    end
    return tostring(profId or "")
end

function Data.ProfessionIcon(profId)
    local key = type(profId) == "string" and string.lower(profId) or nil
    if not key or key == "" then
        return nil
    end
    return PROFESSION_ICONS[key]
end

function Data.ResetItemCache(itemID)
    if itemID ~= nil then
        local id = ItemIDFromValue(itemID) or tonumber(itemID)
        if id and itemCache[id] ~= nil then
            itemCache[id] = nil
            cacheSizes[itemCache] = math.max(0, (cacheSizes[itemCache] or 1) - 1)
        end
        return
    end
    itemCache = {}
end

local function QueryItemInstant(query)
    local getter
    if C_Item and type(C_Item.GetItemInfoInstant) == "function" then
        getter = C_Item.GetItemInfoInstant
    elseif type(GetItemInfoInstant) == "function" then
        getter = GetItemInfoInstant
    end
    if not getter then
        return nil
    end
    local results = { pcall(getter, query) }
    if not results[1] then
        return nil
    end
    local first = results[2]
    if type(first) == "table" then
        return {
            itemID = SafeNumber(first.id or first.itemID),
            itemType = SafeText(first.itemType),
            itemSubType = SafeText(first.itemSubType),
            equipLoc = SafeText(first.equipLoc or first.itemEquipLoc),
            icon = first.icon or first.iconTexture,
            classID = SafeNumber(first.classID),
            subClassID = SafeNumber(first.subClassID or first.subclassID),
        }
    end
    return {
        itemID = SafeNumber(first),
        itemType = SafeText(results[3]),
        itemSubType = SafeText(results[4]),
        equipLoc = SafeText(results[5]),
        icon = results[6],
        classID = SafeNumber(results[7]),
        subClassID = SafeNumber(results[8]),
    }
end

-- Single source of truth for item metadata. Every module should consume this
-- profile (or Data.Item) instead of calling C_Item.GetItemInfo/GetItemInfoInstant
-- with its own field indexes and fallbacks.
function Data.ItemProfile(value, opts)
    opts = type(opts) == "table" and opts or {}
    local itemID = ItemIDFromValue(value)
    local fallbackIcon = "Interface\\Icons\\INV_Misc_QuestionMark"
    if not itemID then
        return {
            id = 0,
            itemID = 0,
            name = ns.T("Unknown Item", "未知物品"),
            link = nil,
            quality = 0,
            qualityColor = Data.QualityColor(0),
            icon = fallbackIcon,
            itemLevel = nil,
            displayItemLevel = nil,
            maxStack = nil,
            equipLoc = nil,
            itemType = nil,
            itemSubType = nil,
            classID = nil,
            subClassID = nil,
            bindType = nil,
            expansionID = nil,
            sellPrice = nil,
            resolved = false,
        }
    end
    local query = type(value) == "string" and value or itemID
    local cached = itemCache[itemID]
    if not cached or not cached._resolved then
        local profile = {
            id = itemID,
            itemID = itemID,
            imageQuery = query,
        }
        local cachedOnly = opts.cachedOnly == true
        local canQueryItem = true
        if cachedOnly and C_Item and type(C_Item.IsItemDataCachedByID) == "function" then
            local okCached, isCached = pcall(C_Item.IsItemDataCachedByID, itemID)
            canQueryItem = not okCached or isCached == true
        end
        local dataLoaded = false
        local getter
        if canQueryItem then
            if C_Item and type(C_Item.GetItemInfo) == "function" then
                getter = C_Item.GetItemInfo
            elseif type(GetItemInfo) == "function" then
                getter = GetItemInfo
            end
        end
        if getter then
            local results = { pcall(getter, query) }
            if results[1] then
                profile.name = SafeText(results[2])
                dataLoaded = profile.name ~= nil
                profile.link = SafeText(results[3])
                profile.quality = SafeNumber(results[4])
                profile.itemLevel = SafeNumber(results[5])
                profile.itemType = SafeText(results[7])
                profile.itemSubType = SafeText(results[8])
                profile.maxStack = SafeNumber(results[9])
                profile.equipLoc = SafeText(results[10])
                profile.icon = results[11]
                profile.sellPrice = SafeNumber(results[12])
                profile.classID = SafeNumber(results[13])
                profile.subClassID = SafeNumber(results[14])
                profile.bindType = SafeNumber(results[15])
                profile.expansionID = SafeNumber(results[16])
            end
        end
        local instant = QueryItemInstant(query)
        if instant then
            profile.itemID = instant.itemID or profile.itemID
            profile.itemType = profile.itemType or instant.itemType
            profile.itemSubType = profile.itemSubType or instant.itemSubType
            if type(instant.equipLoc) == "string" and profile.equipLoc == nil then
                profile.equipLoc = instant.equipLoc
            end
            if profile.icon == nil then
                profile.icon = instant.icon
            end
            profile.classID = profile.classID or instant.classID
            profile.subClassID = profile.subClassID or instant.subClassID
        end
        if profile.name == nil then
            local linkText = SafeText(opts.link or profile.link)
            if linkText then
                profile.name = SafeText(linkText:match("%[(.-)%]"))
            end
        end
        if canQueryItem and profile.icon == nil and C_Item then
            local iconGetter = C_Item.GetItemIconByID or C_Item.GetItemIcon
            if type(iconGetter) == "function" then
                local ok, icon = pcall(iconGetter, itemID)
                if ok then
                    profile.icon = icon
                end
            end
        end
        if canQueryItem and not profile.name and C_Item and type(C_Item.GetItemNameByID) == "function" then
            local ok, name = pcall(C_Item.GetItemNameByID, itemID)
            if ok then
                profile.name = SafeText(name) or profile.name
            end
        end
        if canQueryItem and profile.quality == nil and C_Item and type(C_Item.GetItemQualityByID) == "function" then
            local ok, quality = pcall(C_Item.GetItemQualityByID, itemID)
            if ok then
                profile.quality = SafeNumber(quality)
            end
        end
        if profile.link == nil and opts.link then
            profile.link = SafeText(opts.link)
        end
        if opts.detailedLevel ~= false then
            local detailedGetter = type(GetDetailedItemLevelInfo) == "function" and GetDetailedItemLevelInfo
                or (C_Item and type(C_Item.GetDetailedItemLevelInfo) == "function" and C_Item.GetDetailedItemLevelInfo)
            if detailedGetter then
                local ok, level = pcall(detailedGetter, profile.link or query)
                if ok then
                    profile.detailedItemLevel = SafeNumber(level)
                end
            end
        end
        profile.resolved = profile.name ~= nil and profile.name ~= ""
        profile._resolved = profile.resolved and dataLoaded
        profile.name = profile.name or string.format(ns.T("Item #%d", "物品 #%d"), itemID)
        profile.quality = SafeNumber(profile.quality) or 0
        local validIcon = type(profile.icon) == "string" and profile.icon ~= ""
            or type(profile.icon) == "number" and profile.icon > 0
        profile.icon = validIcon and profile.icon or fallbackIcon
        cached = profile
        CacheStore(itemCache, itemID, profile, Data.CACHE_LIMITS.item)
    end
    local result = {}
    for key, value in pairs(cached) do
        result[key] = value
    end
    result.id = itemID
    result.itemID = itemID
    if result.link == nil and opts.link then
        result.link = SafeText(opts.link)
    end
    if result.detailedItemLevel == nil and opts.detailedLevel == true then
        local detailedGetter = type(GetDetailedItemLevelInfo) == "function" and GetDetailedItemLevelInfo
            or (C_Item and type(C_Item.GetDetailedItemLevelInfo) == "function" and C_Item.GetDetailedItemLevelInfo)
        if detailedGetter then
            local ok, level = pcall(detailedGetter, result.link or query)
            if ok then
                result.detailedItemLevel = SafeNumber(level)
            end
        end
    end
    result.quality = SafeNumber(result.quality) or 0
    result.qualityColor = Data.QualityColor(result.quality)
    result.displayItemLevel = result.detailedItemLevel or result.itemLevel
    result.icon = result.icon or fallbackIcon
    return result
end

function Data.Item(itemID, extra)
    itemID = tonumber(itemID)
    local profile = Data.ItemProfile(itemID)
    if not itemID or itemID <= 0 then
        local fallback = {
            id = 0,
            name = ns.T("Unknown Item", "未知物品"),
            icon = profile.icon,
            quality = 0,
            count = (extra and tonumber(extra.count)) or 0,
        }
        return fallback
    end
    local result = {
        id = itemID,
        name = profile.name,
        link = profile.link,
        quality = profile.quality,
        qualityColor = profile.qualityColor,
        icon = profile.icon,
    }
    if extra then
        result.count = tonumber(extra.count) or 0
        if extra.name and (not profile.resolved) then
            result.name = extra.name
        end
        if extra.quality and not profile.resolved then
            result.quality = tonumber(extra.quality) or 0
            result.qualityColor = Data.QualityColor(result.quality)
        end
        if extra.icon and not profile.resolved then
            result.icon = extra.icon
        end
    end
    return result
end

function Data.Spell(spellID)
    spellID = tonumber(spellID)
    if not spellID or spellID <= 0 then
        return nil
    end
    local cached = spellCache[spellID]
    if cached then
        return cached
    end
    local name, icon
    if C_Spell and type(C_Spell.GetSpellInfo) == "function" then
        local ok, info = pcall(C_Spell.GetSpellInfo, spellID)
        if ok and type(info) == "table" then
            name = info.name
            icon = info.icon or info.texture
        end
    end
    if not name and type(GetSpellInfo) == "function" then
        local ok, rName, _, rIcon = pcall(GetSpellInfo, spellID)
        if ok then
            name = rName
            icon = rIcon
        end
    end
    if not icon then
        if C_Spell and type(C_Spell.GetSpellTexture) == "function" then
            local ok, texture = pcall(C_Spell.GetSpellTexture, spellID)
            if ok and type(texture) == "string" then
                icon = texture
            end
        elseif type(GetSpellTexture) == "function" then
            local ok, texture = pcall(GetSpellTexture, spellID)
            if ok and type(texture) == "string" then
                icon = texture
            end
        end
    end
    local resolved = {
        id = spellID,
        name = (type(name) == "string" and name ~= "") and name or (ns.isZh and ("法术 #" .. spellID) or ("Spell #" .. spellID)),
        icon = (type(icon) == "string" and icon ~= "") and icon or "Interface\\Icons\\INV_Misc_QuestionMark",
    }
    if type(name) == "string" and name ~= "" then
        CacheStore(spellCache, spellID, resolved, Data.CACHE_LIMITS.spell)
    end
    return resolved
end

function Data.Toy(itemID, extra)
    itemID = tonumber(itemID) or 0
    local cached = toyCache[itemID]
    if not cached then
        local name, icon, quality
        if C_ToyBox and type(C_ToyBox.GetToyInfo) == "function" then
            local results = { pcall(C_ToyBox.GetToyInfo, itemID) }
            if results[1] then
                local first = results[2]
                if type(first) == "table" then
                    name = first.name or first.toyName
                    icon = first.icon or first.iconTexture
                    quality = tonumber(first.quality or first.itemQuality)
                else
                    -- C_ToyBox.GetToyInfo(itemID) returns:
                    -- itemID, toyName, icon, isFavorite, hasFanfare, itemQuality
                    if type(results[3]) == "string" and results[3] ~= "" then
                        name = results[3]
                    end
                    if type(results[4]) == "string" or type(results[4]) == "number" then
                        icon = results[4]
                    end
                    if type(results[7]) == "number" then
                        quality = results[7]
                    end
                end
            end
        end
        local collected = false
        if C_ToyBox and type(C_ToyBox.IsToyOwned) == "function" then
            local ok, owned = pcall(C_ToyBox.IsToyOwned, itemID)
            collected = ok and owned == true
        elseif type(PlayerHasToy) == "function" then
            local ok, owned = pcall(PlayerHasToy, itemID)
            collected = ok and owned == true
        end
        local item = Data.Item(itemID, extra)
        if quality == nil then
            quality = item.quality
        end
        cached = {
            id = itemID,
            item = item,
            name = (type(name) == "string" and name ~= "") and name or item.name,
            icon = icon or item.icon,
            quality = quality,
            qualityColor = Data.QualityColor(quality),
            collected = collected and true or false,
        }
        CacheStore(toyCache, itemID, cached, Data.CACHE_LIMITS.toy)
    end
    return cached
end

function Data.Currency(currencyID, amount)
    currencyID = tonumber(currencyID) or 0
    amount = tonumber(amount) or 0
    local name
    if C_CurrencyInfo and type(C_CurrencyInfo.GetCurrencyInfo) == "function" then
        local ok, info = pcall(C_CurrencyInfo.GetCurrencyInfo, currencyID)
        if ok and type(info) == "table" then
            name = info.name
        end
    end
    return {
        id = currencyID,
        name = (type(name) == "string" and name ~= "") and name or (ns.isZh and ("货币 #" .. currencyID) or ("Currency #" .. currencyID)),
        amount = amount,
    }
end

local function PackCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local results = { pcall(fn, ...) }
    if not results[1] then
        return nil
    end
    return results
end

local function FirstString(results, startIndex)
    if not results then
        return nil
    end
    for index = startIndex or 2, #results do
        local value = results[index]
        if type(value) == "string" and value ~= "" then
            return value
        end
    end
    return nil
end

local function FindBoolean(results, startIndex)
    if not results then
        return nil
    end
    for index = startIndex or 2, #results do
        local value = results[index]
        if type(value) == "boolean" then
            return value
        end
    end
    return nil
end

local function LastBoolean(results)
    if not results then
        return nil
    end
    for index = #results, 2, -1 do
        local value = results[index]
        if type(value) == "boolean" then
            return value
        end
    end
    return nil
end

local function FirstIcon(results, startIndex)
    if not results then
        return nil
    end
    for index = startIndex or 2, #results do
        local value = results[index]
        if type(value) == "string" and value ~= "" then
            return value
        elseif type(value) == "number" and value > 0 then
            return value
        end
    end
    return nil
end

function Data.Mount(mountID, extra)
    extra = type(extra) == "table" and extra or nil
    mountID = tonumber(mountID) or (extra and tonumber(extra.mountID)) or 0
    local itemID = extra and tonumber(extra.itemID) or nil
    if mountID <= 0 and itemID and C_MountJournal and type(C_MountJournal.GetMountFromItem) == "function" then
        local results = PackCall(C_MountJournal.GetMountFromItem, itemID)
        mountID = results and tonumber(results[2]) or 0
    end
    if mountID <= 0 then
        return {
            id = 0,
            mountID = 0,
            itemID = itemID,
            name = (extra and extra.name) or ns.T("Unknown Mount", "未知坐骑"),
            icon = "Interface\\Icons\\INV_Misc_QuestionMark",
            collected = false,
        }
    end
    local cached = mountCache[mountID]
    if not cached then
        local name, icon, collected, spellID, sourceType, mountIDValue
        if C_MountJournal and type(C_MountJournal.GetMountInfoByID) == "function" then
            local results = PackCall(C_MountJournal.GetMountInfoByID, mountID)
            if results then
                local first = results[2]
                if type(first) == "table" then
                    name = type(first.name) == "string" and first.name or name
                    icon = first.icon or first.iconTexture or icon
                    collected = type(first.isCollected) == "boolean" and first.isCollected
                        or (type(first.collected) == "boolean" and first.collected) or collected
                    spellID = tonumber(first.spellID) or spellID
                    sourceType = tonumber(first.sourceType) or sourceType
                    mountIDValue = tonumber(first.mountID) or mountIDValue
                else
                    -- Retail signature: name, spellID, icon, isActive, isUsable,
                    -- sourceType, isFavorite, isFactionSpecific, faction,
                    -- shouldHideOnChar, isCollected, mountID, isSteadyFlight.
                    name = type(first) == "string" and first or name
                    spellID = tonumber(results[3]) or spellID
                    icon = results[4]
                    sourceType = tonumber(results[7]) or sourceType
                    if type(results[12]) == "boolean" then
                        collected = results[12]
                    else
                        collected = LastBoolean(results)
                    end
                    mountIDValue = tonumber(results[13]) or mountIDValue
                end
            end
        end
        cached = {
            id = mountID,
            mountID = mountIDValue or mountID,
            itemID = itemID,
            spellID = spellID,
            sourceType = sourceType,
            name = (type(name) == "string" and name ~= "") and name
                or (extra and extra.name)
                or ns.T("Mount #%d", "坐骑 #%d"):format(mountID),
            icon = icon or "Interface\\Icons\\INV_Misc_QuestionMark",
            collected = collected == true,
        }
        CacheStore(mountCache, mountID, cached, Data.CACHE_LIMITS.mount)
    end
    if extra and extra.name and cached.name and cached.name:find("#", 1, true) then
        cached.name = extra.name
    end
    return cached
end

function Data.Pet(speciesID, extra)
    extra = type(extra) == "table" and extra or nil
    speciesID = tonumber(speciesID) or (extra and tonumber(extra.speciesID)) or 0
    local itemID = extra and tonumber(extra.itemID) or nil
    if speciesID <= 0 and itemID and C_PetJournal and type(C_PetJournal.GetPetInfoByItemID) == "function" then
        local results = PackCall(C_PetJournal.GetPetInfoByItemID, itemID)
        speciesID = results and tonumber(results[2]) or 0
    end
    if speciesID <= 0 then
        return {
            id = 0,
            speciesID = 0,
            itemID = itemID,
            name = (extra and extra.name) or ns.T("Unknown Pet", "未知宠物"),
            icon = "Interface\\Icons\\INV_Misc_QuestionMark",
            collected = false,
            limit = 0,
        }
    end
    local cached = petCache[speciesID]
    if not cached then
        local name, icon, petTypeID, collected, limit, sourceText, description
        if C_PetJournal and type(C_PetJournal.GetPetInfoBySpeciesID) == "function" then
            local results = PackCall(C_PetJournal.GetPetInfoBySpeciesID, speciesID)
            if results then
                local first = results[2]
                if type(first) == "table" then
                    name = type(first.name) == "string" and first.name or name
                    icon = first.icon or first.iconTexture or icon
                    petTypeID = tonumber(first.petTypeID) or petTypeID
                    sourceText = type(first.sourceText) == "string" and first.sourceText or nil
                    description = type(first.description) == "string" and first.description or nil
                else
                    name = type(first) == "string" and first or name
                    icon = results[3]
                    petTypeID = tonumber(results[4])
                    sourceText = type(results[6]) == "string" and results[6] or nil
                    description = type(results[7]) == "string" and results[7] or nil
                end
            end
        end
        if C_PetJournal and type(C_PetJournal.GetNumCollectedInfo) == "function" then
            local results = PackCall(C_PetJournal.GetNumCollectedInfo, speciesID)
            if results then
                collected = (tonumber(results[2]) or 0) > 0
                limit = tonumber(results[3]) or 0
            end
        end
        cached = {
            id = speciesID,
            speciesID = speciesID,
            itemID = itemID,
            name = (type(name) == "string" and name ~= "") and name
                or (extra and extra.name)
                or ns.T("Pet #%d", "宠物 #%d"):format(speciesID),
            icon = icon or "Interface\\Icons\\INV_Misc_QuestionMark",
            petTypeID = petTypeID,
            collected = collected == true,
            limit = limit or 0,
            sourceText = sourceText,
            description = description,
        }
        CacheStore(petCache, speciesID, cached, Data.CACHE_LIMITS.pet)
    end
    if extra and extra.name and cached.name and cached.name:find("#", 1, true) then
        cached.name = extra.name
    end
    return cached
end

function Data.Transmog(itemID, extra)
    extra = type(extra) == "table" and extra or nil
    itemID = tonumber(itemID) or 0
    local item = Data.Item(itemID, extra)
    if itemID <= 0 then
        local fallbackName = (extra and type(extra.name) == "string" and extra.name ~= "" and extra.name)
            or item.name
        local fallbackIcon = (extra and extra.icon) or item.icon
        local fallbackQuality = (extra and tonumber(extra.quality)) or item.quality or 0
        return {
            id = 0,
            itemID = 0,
            item = item,
            name = fallbackName,
            icon = fallbackIcon,
            quality = fallbackQuality,
            qualityColor = Data.QualityColor(fallbackQuality),
            collected = false,
        }
    end
    local cached = transmogCache[itemID]
    if not cached then
        local appearanceID, collected
        if C_TransmogCollection then
            if type(C_TransmogCollection.GetItemInfo) == "function" then
                local results = PackCall(C_TransmogCollection.GetItemInfo, itemID)
                if results then
                    for index = 2, #results do
                        local value = results[index]
                        if type(value) == "number" and not appearanceID then
                            appearanceID = value
                        elseif type(value) == "boolean" then
                            collected = collected or value
                        end
                    end
                end
            end
            if collected == nil and appearanceID and type(C_TransmogCollection.GetAppearanceSources) == "function" then
                local results = PackCall(C_TransmogCollection.GetAppearanceSources, appearanceID)
                local sources = results and results[2]
                if type(sources) == "table" then
                    for _, source in ipairs(sources) do
                        if type(source) == "table" and source.isCollected == true then
                            collected = true
                            break
                        end
                    end
                end
            end
        end
        cached = {
            id = itemID,
            itemID = itemID,
            item = item,
            appearanceID = appearanceID,
            name = (extra and extra.name) or item.name,
            icon = (extra and extra.icon) or item.icon,
            quality = (extra and extra.quality) or item.quality,
            qualityColor = item.qualityColor or Data.QualityColor(item.quality),
            collected = collected == true,
        }
        CacheStore(transmogCache, itemID, cached, Data.CACHE_LIMITS.transmog)
    end
    return cached
end

-- Formatters ------------------------------------------------------------------
local function thousands(n)
    local sign = n < 0 and "-" or ""
    n = math.floor(math.abs(n) + 0.5)
    local formatted = tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if formatted:sub(1, 1) == "," then
        formatted = formatted:sub(2)
    end
    return sign .. formatted
end

function UI:FormatMoney(copper, opts)
    copper = math.floor(tonumber(copper) or 0)
    opts = opts or {}
    if opts.mode == "plain" then
        local gold = math.floor(math.abs(copper) / 10000)
        local silver = math.floor((math.abs(copper) % 10000) / 100)
        local rest = math.abs(copper) % 100
        local sign = copper < 0 and "-" or ""
        if ns.isZh then
            return string.format("%s%d金 %d银 %d铜", sign, gold, silver, rest)
        end
        return string.format("%s%dg %ds %dc", sign, gold, silver, rest)
    end
    if copper < 0 then
        return "-" .. self:FormatMoney(-copper, opts)
    end
    if copper == 0 then
        return "0"
    end
    if GetMoneyString then
        local ok, text = pcall(GetMoneyString, copper)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local rest = copper % 100
    if ns.isZh then
        return string.format("%d金 %d银 %d铜", gold, silver, rest)
    end
    return string.format("%dg %ds %dc", gold, silver, rest)
end

function UI:FormatNumber(value, opts)
    local n = tonumber(value) or 0
    opts = opts or {}
    if opts.raw then
        return thousands(n)
    end
    if math.abs(n) >= 1000000 then
        return string.format("%.1fM", n / 1000000)
    elseif math.abs(n) >= 10000 then
        return string.format("%.1fK", n / 1000)
    end
    if n == math.floor(n) then
        return tostring(math.floor(n))
    end
    return string.format("%.1f", n)
end

function UI:FormatDuration(seconds, opts)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    opts = opts or {}
    if opts.compact then
        local hours = math.floor(seconds / 3600)
        local minutes = math.floor((seconds % 3600) / 60)
        local secs = seconds % 60
        if hours > 0 then
            return string.format("%d:%02d:%02d", hours, minutes, secs)
        end
        return string.format("%d:%02d", minutes, secs)
    end
    if seconds < 60 then
        return ns.isZh and string.format("%d 秒", seconds) or string.format("%d sec", seconds)
    elseif seconds < 3600 then
        return ns.isZh and string.format("%d 分钟", math.floor(seconds / 60))
            or string.format("%d min", math.floor(seconds / 60))
    end
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    return ns.isZh and string.format("%d 小时 %d 分钟", hours, minutes)
        or string.format("%d hr %d min", hours, minutes)
end

function UI:FormatPercent(value, digits)
    value = tonumber(value) or 0
    local fmt = "%." .. tostring(tonumber(digits) or 0) .. "f%%"
    return string.format(fmt, value * 100)
end

function UI:FormatDateTime(timestamp)
    timestamp = tonumber(timestamp) or 0
    if timestamp <= 0 then
        return "--"
    end
    return (date and date("%Y-%m-%d %H:%M", timestamp)) or tostring(timestamp)
end

function UI:FormatRelativeTime(timestamp)
    timestamp = tonumber(timestamp) or 0
    if timestamp <= 0 then
        return ns.T("Never", "从未")
    end
    local diff = math.max(0, (time and time() or 0) - timestamp)
    if diff < 60 then
        return ns.T("Just now", "刚刚")
    elseif diff < 3600 then
        return string.format(ns.T("%d min ago", "%d 分钟前"), math.floor(diff / 60))
    elseif diff < 86400 then
        return string.format(ns.T("%d hr ago", "%d 小时前"), math.floor(diff / 3600))
    end
    return string.format(ns.T("%d days ago", "%d 天前"), math.floor(diff / 86400))
end
