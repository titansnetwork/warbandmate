local _, ns = ...

local Dungeon = ns.Dungeon or {}
ns.Dungeon = Dungeon

-- SavedInstances-inspired tracker definitions. These are compact factual game
-- identifiers (quests, currencies, recipes) used by Tracker.lua; display names
-- prefer the client API and fall back to the localized labels below.
local Data = {}

Data.currencies = {
    { key = "money", kind = "money", en = "Gold", zh = "金币", default = true },
    { key = "honor", kind = "currency", id = 1792, en = "Honor", zh = "荣誉", default = true, weekly = true },
    { key = "conquest", kind = "currency", id = 1602, en = "Conquest", zh = "征服", default = true, weekly = true },
    { key = "valorstones", kind = "currency", id = 3008, en = "Valorstones", zh = "神勇石", default = true },
    { key = "undercoin", kind = "currency", id = 2803, en = "Undercoin", zh = "晦幽铸币", default = true },
    { key = "resonance", kind = "currency", id = 2815, en = "Resonance Crystals", zh = "共鸣水晶", default = true },
    { key = "restoredCofferKey", kind = "currency", id = 3028, en = "Restored Coffer Key", zh = "修复的宝匣钥匙", default = true },
    { key = "cofferKeyShards", kind = "currency", id = 3310, en = "Coffer Key Shards", zh = "宝匣钥匙碎片", default = true },
    { key = "kej", kind = "currency", id = 3056, en = "Kej", zh = "刻基", default = true },
    { key = "timewarpedBadge", kind = "currency", id = 1166, en = "Timewarped Badge", zh = "时空扭曲徽章", default = true },
    { key = "marks", kind = "item", id = 137642, en = "Marks of Honor", zh = "荣誉印记", default = true },
    { key = "darkmoonTicket", kind = "currency", id = 515, en = "Darkmoon Prize Ticket", zh = "暗月奖券", default = true },
    { key = "apexis", kind = "currency", id = 823, en = "Apexis Crystal", zh = "埃匹希斯水晶", default = false },
    { key = "garrisonResources", kind = "currency", id = 824, en = "Garrison Resources", zh = "要塞资源", default = false },
    { key = "orderResources", kind = "currency", id = 1220, en = "Order Resources", zh = "职业大厅资源", default = false },
    { key = "warResources", kind = "currency", id = 1560, en = "War Resources", zh = "战争资源", default = false },
    { key = "sealBrokenFate", kind = "currency", id = 1273, en = "Seal of Broken Fate", zh = "破碎命运印记", default = false },
    { key = "sealWartornFate", kind = "currency", id = 1580, en = "Seal of Wartorn Fate", zh = "战痕命运印记", default = false },
}

Data.worldBosses = {
    { quest = 92123, expansion = 11 }, -- Cragpine
    { quest = 92560, expansion = 11 }, -- Lu'ashal
    { quest = 92636, expansion = 11 }, -- Predaxas
    { quest = 92034, expansion = 11 }, -- Thorm'belan
    { quest = 96295, expansion = 11 }, -- Imperator Pertinax (Normal)
    { quest = 96941, expansion = 11 }, -- Imperator Pertinax (Heroic)
    { quest = 96522, expansion = 11 }, -- Nexus-Captain Leth'ir (Normal)
    { quest = 96942, expansion = 11 }, -- Nexus-Captain Leth'ir (Heroic)
    { quest = 81624, expansion = 10 }, -- Orta, the Broken Mountain
    { quest = 82653, expansion = 10 }, -- Aggregation of Horrors
    { quest = 81653, expansion = 10 }, -- Shurrai, Atrocity of the Undersea
    { quest = 81630, expansion = 10 }, -- Kordac, the Dormant Protector
    { quest = 85088, expansion = 10 }, -- The Gobfather
    { quest = 87354, expansion = 10 }, -- Reshanor, the Untethered
    { quest = 69930, expansion = 9 }, -- Basrikron, The Shale Wing
    { quest = 69929, expansion = 9 }, -- Strunraan, The Sky's Misery
    { quest = 69927, expansion = 9 }, -- Bazual, The Dreaded Flame
    { quest = 69928, expansion = 9 }, -- Liskanoth, The Futurebane
    { quest = 74892, expansion = 9 }, -- The Zaqali Elders
    { quest = 76367, expansion = 9 }, -- Aurostor, The Hibernator
}

Data.dailyQuests = {
    39287, 39288, 39289, 39290, -- Tanaan oil bosses
    32961, 32962, -- Timeless Isle
    51982, 53701, 53711, 53883, 53885, 53939, -- BfA zone invasions
    54132, 54134, 54135, 54136, 54137, 54138,
    58168, 58155, 58151, 58167, 58156, -- Lesser Visions
    90962, 91966, -- Midnight daily events
    91970, 91980, 91982, 91998, 92010, 92012, 92013, -- Harandar wanted
}

Data.weeklyQuests = {
    32640, 32641, -- Champions of the Thunder King
    33334, 33338, -- MoP weekly
    48910, 48911, 48912, -- Argus weeklies
    53435, 53436, -- Island expeditions
    55121, 56969, 56050, -- Nazjatar
    57157, 56064, 55350, 57008, 57728, 56308, -- Assaults
    70533, -- Draught, Oiled Again
    93593, 93595, 93598, 93599, 93600, 93605, -- Current event weeklies
    93607, 93608, 93610, 93611, 93612, 93613, 93614, 93627, 93628, 93497, -- Timewalking
    93423, 93424, 93425, 93426, -- Sparks of War
    95520, 96995, -- The Coiled Isle
    45539, -- Pet Battle Challenge: Wailing Caverns (account weekly)
}

Data.specialGroups = {
    {
        id = "tanaan",
        titleEn = "Tanaan Jungle oil bosses",
        titleZh = "塔纳安丛林油井首领",
        entries = {
            { quest = 39287, en = "Deathtalon", zh = "恐爪" },
            { quest = 39288, en = "Terrorfist", zh = "恐拳" },
            { quest = 39289, en = "Doomroller", zh = "末日碾压者" },
            { quest = 39290, en = "Vengeance", zh = "复仇" },
        },
    },
    {
        id = "garrison",
        titleEn = "Garrison invasion rewards",
        titleZh = "要塞入侵奖励",
        entries = {
            { quest = 37638, en = "Bronze Defender", zh = "铜牌防御者" },
            { quest = 37639, en = "Silver Defender", zh = "银牌防御者" },
            { quest = 37640, en = "Golden Defender", zh = "金牌防御者" },
            { quest = 38482, en = "Platinum Defender", zh = "白金防御者" },
        },
    },
    {
        id = "timeless",
        titleEn = "Timeless Isle weekly special loot",
        titleZh = "永恒岛每周特殊战利品",
        entries = {
            { quest = 32962, en = "Zarhym", zh = "扎瑞姆" },
            { quest = 32961, en = "Scary Ghosts and Nice Sprites", zh = "吓人的幽灵和友善的精灵" },
            { quest = 32956, en = "Blackguard's Jetsam", zh = "黑卫的弃物" },
            { quest = 32957, en = "Sunken Treasure", zh = "沉没的宝藏" },
            { quest = 32970, en = "Gleaming Treasure Satchel", zh = "闪光的宝藏袋" },
            { quest = 32968, en = "Rope-Bound Treasure Chest", zh = "缚绳宝箱" },
            { quest = 32969, en = "Gleaming Treasure Chest", zh = "闪光的宝箱" },
            { quest = 32971, en = "Mist-Covered Treasure Chest", zh = "雾气笼罩的宝箱" },
        },
    },
    {
        id = "thunder",
        titleEn = "Isle of Thunder weekly special loot",
        titleZh = "雷神岛每周特殊战利品",
        entries = {
            { quest = 32609, en = "Trove of the Thunder King", zh = "雷神宝藏" },
            { quest = 32610, en = "Shan'ze Ritual Stone", zh = "山泽仪式石" },
            { quest = 32611, en = "Incantation of X", zh = "X的咒语" },
            { quest = 32626, en = "Key to the Palace of Lei Shen", zh = "雷神宫殿钥匙" },
        },
    },
}

Data.cooldowns = {
    { spell = 143011, en = "Celestial Cloth", zh = "天界布" },
    { spell = 114780, en = "Transmute: Living Steel", zh = "转化：活化钢" },
    { spell = 175880, en = "Secrets of Draenor Alchemy", zh = "德拉诺炼金术秘术" },
    { spell = 176090, en = "Secrets of Draenor Blacksmithing", zh = "德拉诺锻造秘术" },
    { spell = 177054, en = "Secrets of Draenor Engineering", zh = "德拉诺工程学秘术" },
    { spell = 176087, en = "Secrets of Draenor Jewelcrafting", zh = "德拉诺珠宝加工秘术" },
    { spell = 176089, en = "Secrets of Draenor Leatherworking", zh = "德拉诺制皮秘术" },
    { spell = 176058, en = "Secrets of Draenor Tailoring", zh = "德拉诺裁缝秘术" },
    { spell = 177043, en = "Secrets of Draenor Enchanting", zh = "德拉诺附魔秘术" },
    { spell = 177045, en = "Secrets of Draenor Inscription", zh = "德拉诺铭文秘术" },
    { spell = 168835, en = "Hexweave Cloth", zh = "妖纹布" },
    { spell = 125557, en = "Imperial Silk", zh = "帝王丝绸" },
    { spell = 56005, en = "Glacial Bag", zh = "冰川背包" },
    { spell = 139176, en = "Jard's Peculiar Energy Source", zh = "贾德的奇特能量源" },
    { spell = 169080, en = "Gearspring Parts", zh = "齿轮弹簧零件" },
    { spell = 171690, en = "Truesteel Ingot", zh = "真钢锭" },
    { spell = 430345, en = "Meticulous Experimentation", zh = "细致实验" },
}

local function AddQuest(seenQuest, id)
    if type(id) == "number" and id > 0 and not seenQuest[id] then
        seenQuest[id] = true
        return true
    end
    return false
end

function Data.AllQuestIDs()
    local seenQuest = {}
    local list = {}
    local function Add(questID)
        if AddQuest(seenQuest, questID) then
            list[#list + 1] = questID
        end
    end
    for _, entry in ipairs(Data.worldBosses) do
        Add(entry.quest)
    end
    for _, group in ipairs(Data.specialGroups) do
        for _, entry in ipairs(group.entries) do
            Add(entry.quest)
        end
    end
    for _, id in ipairs(Data.dailyQuests) do
        Add(id)
    end
    for _, id in ipairs(Data.weeklyQuests) do
        Add(id)
    end
    return list
end

function Data.SpecialGroup(id)
    for _, group in ipairs(Data.specialGroups) do
        if group.id == id then
            return group
        end
    end
    return nil
end

function Data.CurrencyDef(key)
    for _, def in ipairs(Data.currencies) do
        if def.key == key then
            return def
        end
    end
    return nil
end

Dungeon.TrackerData = Data
ns.TrackerData = Data
return Data
