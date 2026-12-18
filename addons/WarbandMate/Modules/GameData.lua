local addonName, ns = ...

local Data = {}
ns.GameData = Data

local function Set(...)
    local result = {}
    for index = 1, select("#", ...) do
        result[select(index, ...)] = true
    end
    return result
end

Data.classes = {
    { id = 1, token = "WARRIOR", nameZh = "战士", nameEn = "Warrior", shortZh = "战", shortEn = "War", color = { 0.78, 0.61, 0.43 } },
    { id = 2, token = "PALADIN", nameZh = "圣骑士", nameEn = "Paladin", shortZh = "骑", shortEn = "Pal", color = { 0.96, 0.55, 0.73 } },
    { id = 3, token = "HUNTER", nameZh = "猎人", nameEn = "Hunter", shortZh = "猎", shortEn = "Hun", color = { 0.67, 0.83, 0.45 } },
    { id = 4, token = "ROGUE", nameZh = "潜行者", nameEn = "Rogue", shortZh = "贼", shortEn = "Rog", color = { 1.00, 0.96, 0.41 } },
    { id = 5, token = "PRIEST", nameZh = "牧师", nameEn = "Priest", shortZh = "牧", shortEn = "Pri", color = { 1.00, 1.00, 1.00 } },
    { id = 6, token = "DEATHKNIGHT", nameZh = "死亡骑士", nameEn = "Death Knight", shortZh = "死", shortEn = "DK", color = { 0.77, 0.12, 0.23 } },
    { id = 7, token = "SHAMAN", nameZh = "萨满祭司", nameEn = "Shaman", shortZh = "萨", shortEn = "Sha", color = { 0.00, 0.44, 0.87 } },
    { id = 8, token = "MAGE", nameZh = "法师", nameEn = "Mage", shortZh = "法", shortEn = "Mag", color = { 0.41, 0.80, 0.94 } },
    { id = 9, token = "WARLOCK", nameZh = "术士", nameEn = "Warlock", shortZh = "术", shortEn = "Loc", color = { 0.58, 0.51, 0.79 } },
    { id = 10, token = "MONK", nameZh = "武僧", nameEn = "Monk", shortZh = "僧", shortEn = "Mnk", color = { 0.00, 1.00, 0.59 } },
    { id = 11, token = "DRUID", nameZh = "德鲁伊", nameEn = "Druid", shortZh = "德", shortEn = "Dru", color = { 1.00, 0.49, 0.04 } },
    { id = 12, token = "DEMONHUNTER", nameZh = "恶魔猎手", nameEn = "Demon Hunter", shortZh = "瞎", shortEn = "DH", color = { 0.64, 0.19, 0.79 } },
    { id = 13, token = "EVOKER", nameZh = "唤魔师", nameEn = "Evoker", shortZh = "唤", shortEn = "Evo", color = { 0.20, 0.58, 0.50 } },
}

Data.classByID = {}
Data.classByToken = {}
for _, class in ipairs(Data.classes) do
    Data.classByID[class.id] = class
    Data.classByToken[class.token] = class
end

-- Valid race/class combinations for live 12.1.7.
-- 12.2 PTR adds paladins to Forsaken/Night Elf/Troll; update this table when
-- those changes reach the live client.
Data.races = {
    { token = "Human", nameZh = "人类", nameEn = "Human", faction = "Alliance", classes = Set("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "MAGE", "WARLOCK", "MONK") },
    { token = "Dwarf", nameZh = "矮人", nameEn = "Dwarf", faction = "Alliance", classes = Set("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK") },
    { token = "NightElf", nameZh = "暗夜精灵", nameEn = "Night Elf", faction = "Alliance", classes = Set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "MAGE", "WARLOCK", "MONK", "DRUID", "DEMONHUNTER") },
    { token = "Gnome", nameZh = "侏儒", nameEn = "Gnome", faction = "Alliance", classes = Set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "MAGE", "WARLOCK", "MONK") },
    { token = "Draenei", nameZh = "德莱尼", nameEn = "Draenei", faction = "Alliance", classes = Set("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK") },
    { token = "Worgen", nameZh = "狼人", nameEn = "Worgen", faction = "Alliance", classes = Set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "MAGE", "WARLOCK", "MONK", "DRUID") },
    { token = "VoidElf", nameZh = "虚空精灵", nameEn = "Void Elf", faction = "Alliance", classes = Set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "MAGE", "WARLOCK", "MONK", "DEMONHUNTER") },
    { token = "LightforgedDraenei", nameZh = "光铸德莱尼", nameEn = "Lightforged Draenei", faction = "Alliance", classes = Set("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "MAGE", "WARLOCK", "MONK") },
    { token = "DarkIronDwarf", nameZh = "黑铁矮人", nameEn = "Dark Iron Dwarf", faction = "Alliance", classes = Set("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK") },
    { token = "KulTiran", nameZh = "库尔提拉斯人", nameEn = "Kul Tiran", faction = "Alliance", classes = Set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK", "DRUID") },
    { token = "Mechagnome", nameZh = "机械侏儒", nameEn = "Mechagnome", faction = "Alliance", classes = Set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "MAGE", "WARLOCK", "MONK") },

    { token = "Orc", nameZh = "兽人", nameEn = "Orc", faction = "Horde", classes = Set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK") },
    { token = "Scourge", nameZh = "亡灵", nameEn = "Undead", faction = "Horde", classes = Set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "MAGE", "WARLOCK", "MONK") },
    { token = "Tauren", nameZh = "牛头人", nameEn = "Tauren", faction = "Horde", classes = Set("WARRIOR", "PALADIN", "HUNTER", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK", "DRUID") },
    { token = "Troll", nameZh = "巨魔", nameEn = "Troll", faction = "Horde", classes = Set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK", "DRUID") },
    { token = "BloodElf", nameZh = "血精灵", nameEn = "Blood Elf", faction = "Horde", classes = Set("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "MAGE", "WARLOCK", "MONK", "DEMONHUNTER") },
    { token = "Goblin", nameZh = "地精", nameEn = "Goblin", faction = "Horde", classes = Set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK") },
    { token = "Nightborne", nameZh = "夜之子", nameEn = "Nightborne", faction = "Horde", classes = Set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "MAGE", "WARLOCK", "MONK") },
    { token = "HighmountainTauren", nameZh = "至高岭牛头人", nameEn = "Highmountain Tauren", faction = "Horde", classes = Set("WARRIOR", "HUNTER", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK", "DRUID") },
    { token = "MagharOrc", nameZh = "玛格汉兽人", nameEn = "Mag'har Orc", faction = "Horde", classes = Set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK") },
    { token = "ZandalariTroll", nameZh = "赞达拉巨魔", nameEn = "Zandalari Troll", faction = "Horde", classes = Set("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK", "DRUID") },
    { token = "Vulpera", nameZh = "狐人", nameEn = "Vulpera", faction = "Horde", classes = Set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK") },

    { token = "Pandaren", nameZh = "熊猫人", nameEn = "Pandaren", faction = "Both", classes = Set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK") },
    { token = "Dracthyr", nameZh = "龙希尔", nameEn = "Dracthyr", faction = "Both", classes = Set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "MAGE", "WARLOCK", "EVOKER") },
    { token = "Earthen", nameZh = "土灵", nameEn = "Earthen", faction = "Both", classes = Set("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "MONK") },
    { token = "Haranir", nameZh = "哈拉尼尔", nameEn = "Haranir", faction = "Both", classes = Set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "MONK", "DRUID") },
}

Data.raceByToken = {}
for _, race in ipairs(Data.races) do
    Data.raceByToken[race.token] = race
end

function Data:GetClassName(classID, token)
    local class = classID and self.classByID[classID] or token and self.classByToken[token]
    if not class then
        return L.WM_SHARED_UNKNOWN
    end
    return GetLocale() == "zhCN" and class.nameZh or class.nameEn
end

function Data:GetClassShort(classID, token)
    local class = classID and self.classByID[classID] or token and self.classByToken[token]
    if not class then
        return "?"
    end
    return GetLocale() == "zhCN" and class.shortZh or class.shortEn
end

function Data:GetClassColor(classID, token)
    local class = classID and self.classByID[classID] or token and self.classByToken[token]
    return class and class.color or { 1, 1, 1 }
end

function Data:GetRaceName(token)
    local race = self.raceByToken[token]
    if not race then
        return L.WM_SHARED_UNKNOWN
    end
    return GetLocale() == "zhCN" and race.nameZh or race.nameEn
end

function Data:GetRace(token)
    return self.raceByToken[token]
end

function Data:IsValidCombo(raceToken, classToken)
    local race = self.raceByToken[raceToken]
    return race ~= nil and race.classes[classToken] == true
end

function Data:GetFactionName(faction)
    if faction == "Alliance" then
        return L.WM_SHARED_ALLIANCE
    elseif faction == "Horde" then
        return L.WM_SHARED_HORDE
    elseif faction == "Both" then
        return L.WM_SHARED_BOTH
    end
    return L.WM_SHARED_UNKNOWN
end

Data.validComboCount = 0
for _, race in ipairs(Data.races) do
    for _, class in ipairs(Data.classes) do
        if race.classes[class.token] then
            Data.validComboCount = Data.validComboCount + 1
        end
    end
end

