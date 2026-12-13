local addonName, ns = ...
local L = ns.L

local Data = {}
ns.Data = Data

Data.version = "12.1.7"
Data.exportVersion = 1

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

Data.tasks = {
    { key = "world", nameZh = "世界任务", nameEn = "World quests" },
    { key = "raid", nameZh = "团本", nameEn = "Raid" },
    { key = "timewalking", nameZh = "时光漫游", nameEn = "Timewalking" },
    { key = "mplus", nameZh = "大秘境", nameEn = "Mythic+" },
    { key = "delves", nameZh = "地下堡", nameEn = "Delves" },
    { key = "weekly", nameZh = "周常", nameEn = "Weekly" },
}

Data.taskByKey = {}
for _, task in ipairs(Data.tasks) do
    Data.taskByKey[task.key] = task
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

function Data:GetTaskName(key)
    local task = self.taskByKey[key]
    if not task then
        return key
    end
    return GetLocale() == "zhCN" and task.nameZh or task.nameEn
end

Data.validComboCount = 0
for _, race in ipairs(Data.races) do
    for _, class in ipairs(Data.classes) do
        if race.classes[class.token] then
            Data.validComboCount = Data.validComboCount + 1
        end
    end
end

-- Playable specializations (Retail). role: TANK / HEALER / DAMAGER
Data.specs = {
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

    { id = 1467, class = "EVOKER", nameZh = "湮灭", nameEn = "Devastation", role = "DAMAGER" },
    { id = 1468, class = "EVOKER", nameZh = "恩护", nameEn = "Preservation", role = "HEALER" },
    { id = 1473, class = "EVOKER", nameZh = "增辉", nameEn = "Augmentation", role = "DAMAGER" },
}

Data.specByID = {}
Data.specsByClass = {}
Data.specsByRole = { TANK = {}, HEALER = {}, DAMAGER = {} }
for _, spec in ipairs(Data.specs) do
    Data.specByID[spec.id] = spec
    Data.specsByClass[spec.class] = Data.specsByClass[spec.class] or {}
    table.insert(Data.specsByClass[spec.class], spec)
    Data.specsByRole[spec.role] = Data.specsByRole[spec.role] or {}
    table.insert(Data.specsByRole[spec.role], spec)
end

function Data:GetSpecName(specID)
    local spec = self.specByID[specID]
    if not spec then
        return L.WM_SHARED_UNKNOWN
    end
    local locale = GetLocale()
    if locale == "zhCN" or locale == "zhTW" then
        return spec.nameZh
    end
    return spec.nameEn
end

function Data:GetSpecRole(specID)
    local spec = self.specByID[specID]
    return spec and spec.role or nil
end

function Data:GetRoleName(role)
    if role == "TANK" then
        return L.WM_SHARED_ROLE_TANK
    elseif role == "HEALER" then
        return L.WM_SHARED_ROLE_HEALER
    elseif role == "DAMAGER" then
        return L.WM_SHARED_ROLE_DAMAGER
    end
    return L.WM_SHARED_ROLE_NONE
end

-- Equipped slots captured by Snapshot.lua. Shirt (4) and tabard (19) are
-- intentionally skipped because they do not contribute to gear audits.
Data.slots = {
    { id = 1, key = "Head", nameZh = "头部", nameEn = "Head" },
    { id = 2, key = "Neck", nameZh = "颈部", nameEn = "Neck" },
    { id = 3, key = "Shoulder", nameZh = "肩部", nameEn = "Shoulder" },
    { id = 5, key = "Chest", nameZh = "胸部", nameEn = "Chest" },
    { id = 6, key = "Waist", nameZh = "腰部", nameEn = "Waist" },
    { id = 7, key = "Legs", nameZh = "腿部", nameEn = "Legs" },
    { id = 8, key = "Feet", nameZh = "脚部", nameEn = "Feet" },
    { id = 9, key = "Wrist", nameZh = "手腕", nameEn = "Wrist" },
    { id = 10, key = "Hands", nameZh = "手部", nameEn = "Hands" },
    { id = 11, key = "Finger0", nameZh = "戒指 1", nameEn = "Ring 1" },
    { id = 12, key = "Finger1", nameZh = "戒指 2", nameEn = "Ring 2" },
    { id = 13, key = "Trinket0", nameZh = "饰品 1", nameEn = "Trinket 1" },
    { id = 14, key = "Trinket1", nameZh = "饰品 2", nameEn = "Trinket 2" },
    { id = 15, key = "Back", nameZh = "背部", nameEn = "Back" },
    { id = 16, key = "MainHand", nameZh = "主手", nameEn = "Main hand" },
    { id = 17, key = "OffHand", nameZh = "副手", nameEn = "Off hand" },
}

Data.slotByKey = {}
for _, slot in ipairs(Data.slots) do
    Data.slotByKey[slot.key] = slot
end

function Data:GetSlotName(key)
    local slot = self.slotByKey[key]
    if not slot then
        return key or L.WM_SHARED_UNKNOWN
    end
    local locale = GetLocale()
    if locale == "zhCN" or locale == "zhTW" then
        return slot.nameZh
    end
    return slot.nameEn
end
