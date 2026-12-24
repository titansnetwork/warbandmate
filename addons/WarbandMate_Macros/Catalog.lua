local addonName, ns = ...
local function T(en, zh) return ns.isZh and zh or en end

-- 常用宏库：按职业 / 专精 / 种族 / 场景组织。
-- 所有宏只保存为游戏内宏文本，不会自动执行。
local Macros = {}
ns.Macros = Macros

Macros.categories = {
    { key = "all", nameZh = "全部", nameEn = "All" },
    { key = "interrupt", nameZh = "打断", nameEn = "Interrupt" },
    { key = "focus", nameZh = "焦点", nameEn = "Focus" },
    { key = "burst", nameZh = "爆发", nameEn = "Burst" },
    { key = "cancel", nameZh = "取消 / 释放", nameEn = "Cancel / Release" },
    { key = "defensive", nameZh = "防御 / 解控", nameEn = "Defensive" },
    { key = "heal", nameZh = "治疗 / 驱散", nameEn = "Heal / Dispel" },
    { key = "utility", nameZh = "通用 / 位移", nameEn = "Utility" },
    { key = "assist", nameZh = "一键辅助", nameEn = "Assist" },
    { key = "dungeon", nameZh = "副本 / 刷本", nameEn = "Dungeon / Farm" },
    { key = "group", nameZh = "组队 / 社交", nameEn = "Group / Social" },
    { key = "race", nameZh = "种族技能", nameEn = "Racial" },
}

Macros.specs = ns.Data.specs
Macros.specByID = ns.Data.specByID

-- Macro bodies are stored with English spell names. On a zhCN client those
-- names do not resolve, so at display/copy time they are rewritten to the
-- client's localized spell names through this English-name -> spell-ID map
-- (longest names first so e.g. "Cleanse Spirit" wins over "Cleanse").
local SPELL_IDS = {
    ["Pummel"] = 6552,
    ["Rebuke"] = 96231,
    ["Kick"] = 1766,
    ["Counterspell"] = 2139,
    ["Mind Freeze"] = 47528,
    ["Wind Shear"] = 57994,
    ["Spear Hand Strike"] = 116705,
    ["Spell Lock"] = 200174,
    ["Silence"] = 15487,
    ["Disrupt"] = 183752,
    ["Quell"] = 351338,
    ["Muzzle"] = 207777,
    ["Skull Bash"] = 106839,
    ["Solar Beam"] = 78675,
    ["Blood Fury"] = 20572,
    ["Berserking"] = 26297,
    ["Arcane Torrent"] = 25046,
    ["Escape Artist"] = 20589,
    ["Stoneform"] = 20594,
    ["Shadowmeld"] = 20580,
    ["Rocket Jump"] = 69070,
    ["Darkflight"] = 68992,
    ["Gift of the Naaru"] = 59543,
    ["War Stomp"] = 20549,
    ["Quaking Palm"] = 107079,
    ["Haymaker"] = 291944,
    ["Fireblood"] = 265221,
    ["Ancestral Call"] = 274738,
    ["Bag of Tricks"] = 312411,
    ["Will of the Forsaken"] = 7744,
    ["Light's Judgment"] = 255647,
    ["Spatial Rift"] = 256948,
    ["Avatar"] = 107574,
    ["Colossus Smash"] = 167105,
    ["Recklessness"] = 1719,
    ["Warbreaker"] = 209803,
    ["Avenging Wrath"] = 31884,
    ["Crusade"] = 231895,
    ["Divine Toll"] = 375576,
    ["Holy Light"] = 82326,
    ["Cleanse"] = 4987,
    ["Flash Heal"] = 2061,
    ["Icy Veins"] = 12472,
    ["Pillar of Frost"] = 51271,
    ["Combustion"] = 190319,
    ["Living Flame"] = 172863,
    ["Arcane Pulse"] = 120954,
    ["Shadow Blades"] = 121471,
    ["Adrenaline Rush"] = 13750,
    ["Vendetta"] = 79140,
    ["Berserk"] = 50334,
    ["Celestial Alignment"] = 194223,
    ["Incarnation: Chosen of Elune"] = 102543,
    ["Incarnation: Guardian of Ursoc"] = 102558,
    ["Incarnation: King of the Jungle"] = 102560,
    ["Bestial Wrath"] = 19574,
    ["Trueshot"] = 288613,
    ["Feral Spirit"] = 51533,
    ["Stormkeeper"] = 191634,
    ["Storm, Earth, and Fire"] = 137639,
    ["Invoke Xuen, the White Tiger"] = 123904,
    ["Invoke Yu'lon, the Jade Serpent"] = 123945,
    ["Invoke Niuzao, the Black Ox"] = 123551,
    ["Vivify"] = 116670,
    ["Detox"] = 218164,
    ["Cleanse Spirit"] = 51886,
    ["Purify"] = 527,
    ["Remove Curse"] = 475,
    ["Riptide"] = 61295,
    ["Rejuvenation"] = 774,
    ["Nature's Cure"] = 88423,
    ["Dark Ascension"] = 191034,
    ["Void Eruption"] = 228260,
    ["Summon Darkglare"] = 205180,
    ["Summon Infernal"] = 1122,
    ["Summon Demonic Tyrant"] = 265187,
    ["Dancing Rune Weapon"] = 49028,
    ["Dark Transformation"] = 63560,
    ["Power Infusion"] = 10060,
    ["Ascendance"] = 114050,
    ["Single-Button Assistant"] = 1229376,
    ["Arcane Surge"] = 365350,
    ["Dragonrage"] = 375087,
    ["Incarnation: Tree of Life"] = 33891,
}

local sortedSpellNames = nil
local function GetSortedSpellNames()
    if sortedSpellNames then
        return sortedSpellNames
    end
    sortedSpellNames = {}
    for name in pairs(SPELL_IDS) do
        sortedSpellNames[#sortedSpellNames + 1] = name
    end
    table.sort(sortedSpellNames, function(a, b)
        return #a > #b
    end)
    return sortedSpellNames
end

local function ReplacePlain(text, from, to)
    local parts = {}
    local pos = 1
    while true do
        local startPos = text:find(from, pos, true)
        if not startPos then
            parts[#parts + 1] = text:sub(pos)
            break
        end
        parts[#parts + 1] = text:sub(pos, startPos - 1)
        parts[#parts + 1] = to
        pos = startPos + #from
    end
    return table.concat(parts)
end

local function LocalizedSpellName(english)
    if C_Spell and C_Spell.GetSpellName then
        local ok, name = pcall(C_Spell.GetSpellName, SPELL_IDS[english])
        if ok and type(name) == "string" and name ~= "" then
            return name
        end
    end
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, english)
        if ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
            return info.name
        end
    end
    return nil
end

-- Body text as shown/copied/created on this client: spell names localized
-- for zhCN, untouched otherwise. The stored body is never mutated.
function Macros:GetBodyText(entry)
    local body = entry and entry.body or ""
    if (type(GetLocale) == "function" and GetLocale() or "enUS") ~= "zhCN" or body == "" then
        return body
    end
    for _, english in ipairs(GetSortedSpellNames()) do
        if body:find(english, 1, true) then
            local localized = LocalizedSpellName(english)
            if localized and localized ~= english then
                body = ReplacePlain(body, english, localized)
            end
        end
    end
    if body:find("Hearthstone", 1, true) and C_Item and C_Item.GetItemInfo then
        local ok, itemName = pcall(C_Item.GetItemInfo, 6948)
        if ok and type(itemName) == "string" and itemName ~= "" then
            body = ReplacePlain(body, "Hearthstone", itemName)
        end
    end
    return body
end

Macros.entries = {
    {
        id = "stopcast",
        name = "停止施法",
        category = "cancel",
        body = "/stopcasting",
        description = "立即停止当前施法，不占 GCD。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 停止施法",
        notes = "常用于打断自己的读条、骗打断或紧急转向。",
    },
    {
        id = "stopattack",
        name = "停止攻击",
        category = "cancel",
        body = "/stopattack",
        description = "关闭自动攻击。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 停止攻击",
        notes = "适合需要脱战、控怪或防止误破羊/冰冻陷阱的场景。",
    },
    {
        id = "stopall",
        name = "停止施法并停手",
        category = "cancel",
        body = "/stopcasting\n/stopattack",
        description = "同时停止施法和自动攻击。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 停止施法攻击",
        notes = "保命、脱战、跳怪时常用。",
    },
    {
        id = "release",
        name = "释放灵魂",
        category = "cancel",
        body = "/release",
        description = "死亡后释放灵魂。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 释放灵魂",
        notes = "活着时使用无效；副本内会回到副本门口。",
    },
    {
        id = "dismount",
        name = "取消坐骑",
        category = "cancel",
        body = "/dismount",
        description = "取消当前坐骑。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 取消坐骑",
        notes = "进战斗、进室内或需要立刻施法时使用。",
    },
    {
        id = "leavevehicle",
        name = "离开载具",
        category = "cancel",
        body = "/leavevehicle",
        description = "离开当前载具。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 离开载具",
        notes = "部分任务载具不能主动离开，以任务限制为准。",
    },
    {
        id = "setfocus",
        name = "设置焦点",
        category = "focus",
        body = "/focus [@mouseover,harm,nodead][@target,harm,nodead]",
        description = "优先把鼠标指向的敌人设为焦点，否则把当前目标设为焦点。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 设置焦点",
        notes = "没有鼠标指向或敌对目标时不会设置焦点。",
    },
    {
        id = "clearfocus",
        name = "清除焦点",
        category = "focus",
        body = "/clearfocus",
        description = "清除当前焦点。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 清除焦点",
        notes = "配合焦点打断、焦点控制使用。",
    },
    {
        id = "focustargettarget",
        name = "焦点目标的目标",
        category = "focus",
        body = "/focus [@targettarget,harm,nodead]",
        description = "把当前目标的目标设为焦点。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 焦点目标",
        notes = "适合坦克/治疗快速关注当前目标正在攻击的单位。",
    },
    {
        id = "trinkets",
        name = "一键饰品",
        category = "burst",
        body = "/use 13\n/use 14",
        description = "使用两个饰品位。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 一键饰品",
        notes = "13/14 为饰品位；没有饰品或被动饰品时该行无效。",
    },
    {
        id = "racialburst",
        name = "种族爆发",
        category = "burst",
        body = "/use 13\n/use 14\n/cast [known:Blood Fury] Blood Fury\n/cast [known:Berserking] Berserking\n/cast [known:Ancestral Call] Ancestral Call\n/cast [known:Fireblood] Fireblood",
        description = "饰品 + 当前种族可用的主动爆发技能。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 种族爆发",
        notes = "只触发已学会的种族技能；其他种族行会自动跳过。",
    },
    {
        id = "randommount",
        name = "随机偏好坐骑",
        category = "utility",
        body = "/run C_MountJournal.SummonByID(0)",
        description = "召唤随机偏好坐骑。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 随机坐骑",
        notes = "需要先在坐骑手册中设置偏好坐骑。",
    },
    {
        id = "hearthstone",
        name = "炉石",
        category = "utility",
        body = "/use Hearthstone",
        description = "使用炉石。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 炉石",
        notes = "需要炉石在背包中。",
    },
    {
        id = "interrupt-warrior",
        name = "战士智能打断",
        category = "interrupt",
        body = "#showtooltip Pummel\n/stopcasting\n/cast [@mouseover,harm,nodead][@focus,harm,nodead][] Pummel",
        description = "鼠标指向 > 焦点 > 当前目标；先停止自己的读条，再打断。",
        classes = { "WARRIOR" },
        specs = nil,
        races = nil,
        macroName = "WM 战士打断",
        notes = "需要武器/狂怒/防护专精；战斗外也可用于打断 NPC 施法。",
    },
    {
        id = "interrupt-paladin",
        name = "骑士智能打断",
        category = "interrupt",
        body = "#showtooltip Rebuke\n/stopcasting\n/cast [@mouseover,harm,nodead][@focus,harm,nodead][] Rebuke",
        description = "鼠标指向 > 焦点 > 当前目标；先停止自己的读条，再打断。",
        classes = { "PALADIN" },
        specs = nil,
        races = nil,
        macroName = "WM 骑士打断",
        notes = "三系通用；射程 10 码。",
    },
    {
        id = "interrupt-hunter",
        name = "猎人智能打断",
        category = "interrupt",
        body = "#showtooltip Muzzle\n/stopcasting\n/cast [@mouseover,harm,nodead][@focus,harm,nodead][] Muzzle",
        description = "鼠标指向 > 焦点 > 当前目标；先停止自己的读条，再打断。",
        classes = { "HUNTER" },
        specs = nil,
        races = nil,
        macroName = "WM 猎人打断",
        notes = "三系通用；需要目标在射程内。",
    },
    {
        id = "interrupt-rogue",
        name = "盗贼智能打断",
        category = "interrupt",
        body = "#showtooltip Kick\n/stopcasting\n/cast [@mouseover,harm,nodead][@focus,harm,nodead][] Kick",
        description = "鼠标指向 > 焦点 > 当前目标；先停止自己的读条，再打断。",
        classes = { "ROGUE" },
        specs = nil,
        races = nil,
        macroName = "WM 盗贼打断",
        notes = "三系通用；需要能量。",
    },
    {
        id = "interrupt-deathknight",
        name = "死骑智能打断",
        category = "interrupt",
        body = "#showtooltip Mind Freeze\n/stopcasting\n/cast [@mouseover,harm,nodead][@focus,harm,nodead][] Mind Freeze",
        description = "鼠标指向 > 焦点 > 当前目标；先停止自己的读条，再打断。",
        classes = { "DEATHKNIGHT" },
        specs = nil,
        races = nil,
        macroName = "WM 死骑打断",
        notes = "三系通用；消耗符文能量。",
    },
    {
        id = "interrupt-shaman",
        name = "萨满智能打断",
        category = "interrupt",
        body = "#showtooltip Wind Shear\n/stopcasting\n/cast [@mouseover,harm,nodead][@focus,harm,nodead][] Wind Shear",
        description = "鼠标指向 > 焦点 > 当前目标；先停止自己的读条，再打断。",
        classes = { "SHAMAN" },
        specs = nil,
        races = nil,
        macroName = "WM 萨满打断",
        notes = "三系通用；远程打断。",
    },
    {
        id = "interrupt-mage",
        name = "法师智能打断",
        category = "interrupt",
        body = "#showtooltip Counterspell\n/stopcasting\n/cast [@mouseover,harm,nodead][@focus,harm,nodead][] Counterspell",
        description = "鼠标指向 > 焦点 > 当前目标；先停止自己的读条，再打断。",
        classes = { "MAGE" },
        specs = nil,
        races = nil,
        macroName = "WM 法师打断",
        notes = "三系通用；反制成功会锁定该系法术。",
    },
    {
        id = "interrupt-monk",
        name = "武僧智能打断",
        category = "interrupt",
        body = "#showtooltip Spear Hand Strike\n/stopcasting\n/cast [@mouseover,harm,nodead][@focus,harm,nodead][] Spear Hand Strike",
        description = "鼠标指向 > 焦点 > 当前目标；先停止自己的读条，再打断。",
        classes = { "MONK" },
        specs = nil,
        races = nil,
        macroName = "WM 武僧打断",
        notes = "三系通用；近战范围。",
    },
    {
        id = "interrupt-demonhunter",
        name = "恶魔猎手智能打断",
        category = "interrupt",
        body = "#showtooltip Disrupt\n/stopcasting\n/cast [@mouseover,harm,nodead][@focus,harm,nodead][] Disrupt",
        description = "鼠标指向 > 焦点 > 当前目标；先停止自己的读条，再打断。",
        classes = { "DEMONHUNTER" },
        specs = nil,
        races = nil,
        macroName = "WM DH打断",
        notes = "浩劫/复仇通用；近战范围。",
    },
    {
        id = "interrupt-evoker",
        name = "唤魔师智能打断",
        category = "interrupt",
        body = "#showtooltip Quell\n/stopcasting\n/cast [@mouseover,harm,nodead][@focus,harm,nodead][] Quell",
        description = "鼠标指向 > 焦点 > 当前目标；先停止自己的读条，再打断。",
        classes = { "EVOKER" },
        specs = nil,
        races = nil,
        macroName = "WM 唤魔师打断",
        notes = "湮灭/恩护通用；中距离。",
    },
    {
        id = "interrupt-priest",
        name = "暗牧沉默",
        category = "interrupt",
        body = "#showtooltip Silence\n/stopcasting\n/cast [@mouseover,harm,nodead][@focus,harm,nodead][] Silence",
        description = "暗影专精的远程沉默，优先鼠标指向、焦点、当前目标。",
        classes = { "PRIEST" },
        specs = { 258 },
        races = nil,
        macroName = "WM 暗牧沉默",
        notes = "只有暗影专精有 Silence；神圣/戒律没有常规打断。",
    },
    {
        id = "interrupt-druid-balance",
        name = "鸟德日光术",
        category = "interrupt",
        body = "#showtooltip Solar Beam\n/stopcasting\n/cast [@mouseover,harm,nodead][@focus,harm,nodead][] Solar Beam",
        description = "平衡专精的范围沉默，优先鼠标指向、焦点、当前目标。",
        classes = { "DRUID" },
        specs = { 102 },
        races = nil,
        macroName = "WM 鸟德打断",
        notes = "Solar Beam 是地面范围沉默，需要预判目标位置。",
    },
    {
        id = "interrupt-druid-feral",
        name = "野德/守护打断",
        category = "interrupt",
        body = "#showtooltip Skull Bash\n/stopcasting\n/cast [@mouseover,harm,nodead][@focus,harm,nodead][] Skull Bash",
        description = "野性/守护专精的 Skull Bash，优先鼠标指向、焦点、当前目标。",
        classes = { "DRUID" },
        specs = { 103, 104 },
        races = nil,
        macroName = "WM 野德打断",
        notes = "需要猫形态或熊形态；人形态无法使用。",
    },
    {
        id = "interrupt-druid-resto",
        name = "奶德猫形态打断",
        category = "interrupt",
        body = "#showtooltip Skull Bash\n/stopcasting\n/cast [form:1/2] Skull Bash",
        description = "恢复德在猫/熊形态下用 Skull Bash 打断。",
        classes = { "DRUID" },
        specs = { 105 },
        races = nil,
        macroName = "WM 奶德打断",
        notes = "治疗形态下不能打断；需要先变猫/熊。",
    },
    {
        id = "interrupt-warlock",
        name = "术士宠物打断",
        category = "interrupt",
        body = "#showtooltip Spell Lock\n/stopcasting\n/petattack [@mouseover,harm,nodead][@focus,harm,nodead]\n/cast Spell Lock",
        description = "让地狱犬攻击鼠标指向/焦点，再用 Spell Lock 打断。",
        classes = { "WARLOCK" },
        specs = nil,
        races = nil,
        macroName = "WM 术士打断",
        notes = "需要召唤地狱犬（Felhunter）；没有宠物时不会生效。",
    },
    {
        id = "burst-warrior",
        name = "战士一键爆发",
        category = "burst",
        body = "#showtooltip\n/use 13\n/use 14\n/cast [known:Recklessness] Recklessness\n/cast [known:Avatar] Avatar\n/cast [known:Colossus Smash] Colossus Smash\n/cast [known:Warbreaker] Warbreaker",
        description = "饰品 + 当前专精主要爆发技能；只触发已学会的技能。",
        classes = { "WARRIOR" },
        specs = nil,
        races = nil,
        macroName = "WM 战士爆发",
        notes = "武器/狂怒/防护按已学会技能触发；多个技能会依次施放。",
    },
    {
        id = "burst-paladin",
        name = "骑士一键爆发",
        category = "burst",
        body = "#showtooltip\n/use 13\n/use 14\n/cast [known:Avenging Wrath] Avenging Wrath\n/cast [known:Crusade] Crusade\n/cast [known:Divine Toll] Divine Toll",
        description = "饰品 + 当前专精主要爆发技能；只触发已学会的技能。",
        classes = { "PALADIN" },
        specs = nil,
        races = nil,
        macroName = "WM 骑士爆发",
        notes = "惩戒的 Crusade 与神圣/防护的 Avenging Wrath 只会触发已学会的那个。",
    },
    {
        id = "burst-hunter",
        name = "猎人一键爆发",
        category = "burst",
        body = "#showtooltip\n/use 13\n/use 14\n/cast [known:Bestial Wrath] Bestial Wrath\n/cast [known:Trueshot] Trueshot\n/cast [known:Coordinated Assault] Coordinated Assault",
        description = "饰品 + 当前专精主要爆发技能；只触发已学会的技能。",
        classes = { "HUNTER" },
        specs = nil,
        races = nil,
        macroName = "WM 猎人爆发",
        notes = "兽王/射击/生存按专精触发对应爆发。",
    },
    {
        id = "burst-rogue",
        name = "盗贼一键爆发",
        category = "burst",
        body = "#showtooltip\n/use 13\n/use 14\n/cast [known:Adrenaline Rush] Adrenaline Rush\n/cast [known:Vendetta] Vendetta\n/cast [known:Shadow Blades] Shadow Blades",
        description = "饰品 + 当前专精主要爆发技能；只触发已学会的技能。",
        classes = { "ROGUE" },
        specs = nil,
        races = nil,
        macroName = "WM 盗贼爆发",
        notes = "狂徒/奇袭/敏锐按已学会技能触发。",
    },
    {
        id = "burst-priest",
        name = "牧师一键爆发",
        category = "burst",
        body = "#showtooltip\n/use 13\n/use 14\n/cast [known:Void Eruption] Void Eruption\n/cast [known:Dark Ascension] Dark Ascension\n/cast [known:Power Infusion] Power Infusion",
        description = "饰品 + 当前专精主要爆发技能；只触发已学会的技能。",
        classes = { "PRIEST" },
        specs = nil,
        races = nil,
        macroName = "WM 牧师爆发",
        notes = "暗牧的虚空爆发/黑暗升华，以及任意专精可点的能量灌注。",
    },
    {
        id = "burst-deathknight",
        name = "死骑一键爆发",
        category = "burst",
        body = "#showtooltip\n/use 13\n/use 14\n/cast [known:Pillar of Frost] Pillar of Frost\n/cast [known:Dark Transformation] Dark Transformation\n/cast [known:Dancing Rune Weapon] Dancing Rune Weapon",
        description = "饰品 + 当前专精主要爆发技能；只触发已学会的技能。",
        classes = { "DEATHKNIGHT" },
        specs = nil,
        races = nil,
        macroName = "WM 死骑爆发",
        notes = "冰霜/邪恶/鲜血按已学会技能触发。",
    },
    {
        id = "burst-shaman",
        name = "萨满一键爆发",
        category = "burst",
        body = "#showtooltip\n/use 13\n/use 14\n/cast [known:Ascendance] Ascendance\n/cast [known:Stormkeeper] Stormkeeper\n/cast [known:Feral Spirit] Feral Spirit",
        description = "饰品 + 当前专精主要爆发技能；只触发已学会的技能。",
        classes = { "SHAMAN" },
        specs = nil,
        races = nil,
        macroName = "WM 萨满爆发",
        notes = "元素/增强/恢复按已学会技能触发；治疗萨的升腾也会被触发。",
    },
    {
        id = "burst-mage",
        name = "法师一键爆发",
        category = "burst",
        body = "#showtooltip\n/use 13\n/use 14\n/cast [known:Arcane Surge] Arcane Surge\n/cast [known:Combustion] Combustion\n/cast [known:Icy Veins] Icy Veins",
        description = "饰品 + 当前专精主要爆发技能；只触发已学会的技能。",
        classes = { "MAGE" },
        specs = nil,
        races = nil,
        macroName = "WM 法师爆发",
        notes = "奥术/火焰/冰霜按专精触发对应爆发。",
    },
    {
        id = "burst-warlock",
        name = "术士一键爆发",
        category = "burst",
        body = "#showtooltip\n/use 13\n/use 14\n/cast [known:Summon Infernal] Summon Infernal\n/cast [known:Summon Demonic Tyrant] Summon Demonic Tyrant\n/cast [known:Summon Darkglare] Summon Darkglare",
        description = "饰品 + 当前专精主要爆发技能；只触发已学会的技能。",
        classes = { "WARLOCK" },
        specs = nil,
        races = nil,
        macroName = "WM 术士爆发",
        notes = "毁灭/恶魔学识/痛苦按已学会技能触发。",
    },
    {
        id = "burst-evoker",
        name = "唤魔师一键爆发",
        category = "burst",
        body = "#showtooltip\n/use 13\n/use 14\n/cast [known:Dragonrage] Dragonrage\n/cast [known:Breath of Eons] Breath of Eons",
        description = "饰品 + 当前专精主要爆发技能；只触发已学会的技能。",
        classes = { "EVOKER" },
        specs = nil,
        races = nil,
        macroName = "WM 唤魔师爆发",
        notes = "湮灭专精爆发；恩护请改用治疗大招。",
    },
    {
        id = "burst-druid-balance",
        name = "鸟德爆发",
        category = "burst",
        body = "#showtooltip\n/use 13\n/use 14\n/cast [known:Celestial Alignment] Celestial Alignment\n/cast [known:Incarnation: Chosen of Elune] Incarnation: Chosen of Elune",
        description = "平衡专精：饰品 + 超凡之盟/化身。",
        classes = { "DRUID" },
        specs = { 102 },
        races = nil,
        macroName = "WM 鸟德爆发",
        notes = "如果同时学会超凡与化身，建议删掉其中一行。",
    },
    {
        id = "burst-druid-feral",
        name = "野德爆发",
        category = "burst",
        body = "#showtooltip\n/use 13\n/use 14\n/cast [known:Berserk] Berserk\n/cast [known:Incarnation: King of the Jungle] Incarnation: King of the Jungle",
        description = "野性专精：饰品 + 狂暴/化身。",
        classes = { "DRUID" },
        specs = { 103 },
        races = nil,
        macroName = "WM 野德爆发",
        notes = "如果同时学会狂暴与化身，建议删掉其中一行。",
    },
    {
        id = "burst-druid-guardian",
        name = "守护德爆发",
        category = "burst",
        body = "#showtooltip\n/use 13\n/use 14\n/cast [known:Incarnation: Guardian of Ursoc] Incarnation: Guardian of Ursoc\n/cast [known:Berserk] Berserk",
        description = "守护专精：饰品 + 化身/狂暴。",
        classes = { "DRUID" },
        specs = { 104 },
        races = nil,
        macroName = "WM 守护德爆发",
        notes = "坦克向爆发/减伤组合。",
    },
    {
        id = "burst-druid-resto",
        name = "奶德爆发",
        category = "burst",
        body = "#showtooltip\n/use 13\n/use 14\n/cast [known:Incarnation: Tree of Life] Incarnation: Tree of Life",
        description = "恢复专精：饰品 + 化身：生命之树。",
        classes = { "DRUID" },
        specs = { 105 },
        races = nil,
        macroName = "WM 奶德爆发",
        notes = "治疗向大招；按需配合万灵/宁静。",
    },
    {
        id = "burst-monk-windwalker",
        name = "踏风爆发",
        category = "burst",
        body = "#showtooltip\n/use 13\n/use 14\n/cast Invoke Xuen, the White Tiger\n/cast Storm, Earth, and Fire",
        description = "踏风专精：饰品 + 玄牛/白虎/风火雷电。",
        classes = { "MONK" },
        specs = { 269 },
        races = nil,
        macroName = "WM 踏风爆发",
        notes = "玄牛/白虎/风火雷电名称含逗号，单独成条避免条件解析问题。",
    },
    {
        id = "burst-monk-brewmaster",
        name = "酒仙爆发",
        category = "burst",
        body = "#showtooltip\n/use 13\n/use 14\n/cast Invoke Niuzao, the Black Ox",
        description = "酒仙专精：饰品 + 玄牛。",
        classes = { "MONK" },
        specs = { 268 },
        races = nil,
        macroName = "WM 酒仙爆发",
        notes = "坦克向爆发/减伤组合；玄牛也可作防御。",
    },
    {
        id = "burst-monk-mistweaver",
        name = "织雾爆发",
        category = "burst",
        body = "#showtooltip\n/use 13\n/use 14\n/cast Invoke Yu'lon, the Jade Serpent",
        description = "织雾专精：饰品 + 青龙。",
        classes = { "MONK" },
        specs = { 270 },
        races = nil,
        macroName = "WM 织雾爆发",
        notes = "治疗向大招；按需与还魂术/作茧缚命搭配。",
    },
    {
        id = "cancel-iceblock",
        name = "取消冰箱",
        category = "cancel",
        body = "/cancelaura Ice Block",
        description = "取消法师的寒冰屏障。",
        classes = { "MAGE" },
        specs = nil,
        races = nil,
        macroName = "WM 取消冰箱",
        notes = "用于提前结束免疫、继续输出或移动。",
    },
    {
        id = "cancel-divineshield",
        name = "取消圣盾",
        category = "cancel",
        body = "/cancelaura Divine Shield",
        description = "取消圣骑士的圣盾术。",
        classes = { "PALADIN" },
        specs = nil,
        races = nil,
        macroName = "WM 取消圣盾",
        notes = "提前取消免疫以继续输出/治疗。",
    },
    {
        id = "cancel-bop",
        name = "取消保护",
        category = "cancel",
        body = "/cancelaura Blessing of Protection",
        description = "取消保护祝福。",
        classes = { "PALADIN" },
        specs = nil,
        races = nil,
        macroName = "WM 取消保护",
        notes = "保护祝福会限制物理输出；需要时提前点掉。",
    },
    {
        id = "cancel-turtle",
        name = "取消龟壳",
        category = "cancel",
        body = "/cancelaura Aspect of the Turtle",
        description = "取消猎人的龟壳。",
        classes = { "HUNTER" },
        specs = nil,
        races = nil,
        macroName = "WM 取消龟壳",
        notes = "提前结束免疫，恢复输出。",
    },
    {
        id = "cancel-dispersion",
        name = "取消消散",
        category = "cancel",
        body = "/cancelaura Dispersion",
        description = "取消暗牧的消散。",
        classes = { "PRIEST" },
        specs = { 258 },
        races = nil,
        macroName = "WM 取消消散",
        notes = "消散期间不能行动；需要提前取消。",
    },
    {
        id = "cancel-form",
        name = "取消形态",
        category = "cancel",
        body = "/cancelform",
        description = "取消德鲁伊当前形态。",
        classes = { "DRUID" },
        specs = nil,
        races = nil,
        macroName = "WM 取消形态",
        notes = "用于快速回到人形态施放治疗/缠绕等。",
    },
    {
        id = "cancel-ghostwolf",
        name = "取消幽魂之狼",
        category = "cancel",
        body = "/cancelaura Ghost Wolf",
        description = "取消萨满的幽魂之狼。",
        classes = { "SHAMAN" },
        specs = nil,
        races = nil,
        macroName = "WM 取消狼形态",
        notes = "需要立刻施法时使用。",
    },
    {
        id = "cancel-cast-dismount",
        name = "停止施法并下坐骑",
        category = "cancel",
        body = "/stopcasting\n/dismount",
        description = "立即停止施法并取消坐骑。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 停止施法下坐骑",
        notes = "进战斗、进室内或需要立刻施法时使用；不会离开载具。",
    },
    {
        id = "heal-priest",
        name = "牧师鼠标指向治疗",
        category = "heal",
        body = "/cast [@mouseover,help,nodead][] Flash Heal",
        description = "优先治疗鼠标指向的队友，否则治疗当前目标。",
        classes = { "PRIEST" },
        specs = { 256, 257 },
        races = nil,
        macroName = "WM 牧师治疗",
        notes = "暗牧不建议使用；治疗专精可用。",
    },
    {
        id = "heal-paladin",
        name = "骑士鼠标指向治疗",
        category = "heal",
        body = "/cast [@mouseover,help,nodead][] Holy Light",
        description = "优先治疗鼠标指向的队友，否则治疗当前目标。",
        classes = { "PALADIN" },
        specs = { 65 },
        races = nil,
        macroName = "WM 骑士治疗",
        notes = "神圣专精；可按需替换为圣光闪现。",
    },
    {
        id = "heal-druid",
        name = "德鲁伊鼠标指向治疗",
        category = "heal",
        body = "/cast [@mouseover,help,nodead][] Rejuvenation",
        description = "优先给鼠标指向的队友回春，否则给当前目标。",
        classes = { "DRUID" },
        specs = { 105 },
        races = nil,
        macroName = "WM 小德治疗",
        notes = "恢复专精；可替换为愈合/野性成长。",
    },
    {
        id = "heal-shaman",
        name = "萨满鼠标指向治疗",
        category = "heal",
        body = "/cast [@mouseover,help,nodead][] Riptide",
        description = "优先给鼠标指向的队友激流，否则给当前目标。",
        classes = { "SHAMAN" },
        specs = { 264 },
        races = nil,
        macroName = "WM 萨满治疗",
        notes = "恢复专精；激流可触发后续治疗。",
    },
    {
        id = "heal-monk",
        name = "武僧鼠标指向治疗",
        category = "heal",
        body = "/cast [@mouseover,help,nodead][] Vivify",
        description = "优先治疗鼠标指向的队友，否则治疗当前目标。",
        classes = { "MONK" },
        specs = { 270 },
        races = nil,
        macroName = "WM 武僧治疗",
        notes = "织雾专精；可替换为活血术。",
    },
    {
        id = "heal-evoker",
        name = "唤魔师鼠标指向治疗",
        category = "heal",
        body = "/cast [@mouseover,help,nodead][] Living Flame",
        description = "优先对鼠标指向的队友使用活体烈焰，否则对当前目标。",
        classes = { "EVOKER" },
        specs = { 1468 },
        races = nil,
        macroName = "WM 唤魔师治疗",
        notes = "恩护专精；活体烈焰可伤害敌人或治疗友方。",
    },
    {
        id = "dispel-priest",
        name = "牧师鼠标指向驱散",
        category = "heal",
        body = "/cast [@mouseover,help,nodead][] Purify",
        description = "优先驱散鼠标指向的队友，否则驱散当前目标。",
        classes = { "PRIEST" },
        specs = { 256, 257 },
        races = nil,
        macroName = "WM 牧师驱散",
        notes = "神圣/戒律；暗牧没有 Purify。",
    },
    {
        id = "dispel-paladin",
        name = "骑士鼠标指向驱散",
        category = "heal",
        body = "/cast [@mouseover,help,nodead][] Cleanse",
        description = "优先驱散鼠标指向的队友，否则驱散当前目标。",
        classes = { "PALADIN" },
        specs = nil,
        races = nil,
        macroName = "WM 骑士驱散",
        notes = "按专精可用；惩戒如使用 Cleanse Toxins 请替换技能名。",
    },
    {
        id = "dispel-druid",
        name = "德鲁伊鼠标指向驱散",
        category = "heal",
        body = "/cast [@mouseover,help,nodead][] Nature's Cure",
        description = "优先驱散鼠标指向的队友，否则驱散当前目标。",
        classes = { "DRUID" },
        specs = { 105 },
        races = nil,
        macroName = "WM 小德驱散",
        notes = "恢复专精；可驱散诅咒/中毒。",
    },
    {
        id = "dispel-shaman",
        name = "萨满鼠标指向驱散",
        category = "heal",
        body = "/cast [@mouseover,help,nodead][] Cleanse Spirit",
        description = "优先驱散鼠标指向的队友，否则驱散当前目标。",
        classes = { "SHAMAN" },
        specs = { 264 },
        races = nil,
        macroName = "WM 萨满驱散",
        notes = "恢复专精；可驱散诅咒。",
    },
    {
        id = "dispel-monk",
        name = "武僧鼠标指向驱散",
        category = "heal",
        body = "/cast [@mouseover,help,nodead][] Detox",
        description = "优先驱散鼠标指向的队友，否则驱散当前目标。",
        classes = { "MONK" },
        specs = { 270 },
        races = nil,
        macroName = "WM 武僧驱散",
        notes = "织雾专精；可驱散中毒/疾病。",
    },
    {
        id = "dispel-evoker",
        name = "唤魔师鼠标指向驱散",
        category = "heal",
        body = "/cast [@mouseover,help,nodead][] Naturalize",
        description = "优先驱散鼠标指向的队友，否则驱散当前目标。",
        classes = { "EVOKER" },
        specs = { 1468 },
        races = nil,
        macroName = "WM 唤魔师驱散",
        notes = "恩护专精；可驱散中毒/疾病。",
    },
    {
        id = "dispel-mage",
        name = "法师鼠标指向解诅咒",
        category = "heal",
        body = "/cast [@mouseover,help,nodead][] Remove Curse",
        description = "优先解除鼠标指向队友的诅咒，否则解除当前目标。",
        classes = { "MAGE" },
        specs = nil,
        races = nil,
        macroName = "WM 法师解诅咒",
        notes = "三系通用；不能解除魔法以外的负面效果。",
    },
    {
        id = "race-bloodelf",
        name = "血精灵奥术洪流",
        category = "interrupt",
        body = "#showtooltip Arcane Torrent\n/cast Arcane Torrent",
        description = "种族主动技能：Arcane Torrent。",
        classes = nil,
        specs = nil,
        races = { "BloodElf" },
        macroName = "WM 血精灵沉默",
        notes = "范围沉默并回复资源；不是严格单体打断。",
    },
    {
        id = "race-tauren",
        name = "牛头人战争践踏",
        category = "race",
        body = "#showtooltip War Stomp\n/cast War Stomp",
        description = "种族主动技能：War Stomp。",
        classes = nil,
        specs = nil,
        races = { "Tauren" },
        macroName = "WM 牛头践踏",
        notes = "范围眩晕；适合接控/打断。",
    },
    {
        id = "race-pandaren",
        name = "熊猫人震掌",
        category = "race",
        body = "#showtooltip Quaking Palm\n/cast Quaking Palm",
        description = "种族主动技能：Quaking Palm。",
        classes = nil,
        specs = nil,
        races = { "Pandaren" },
        macroName = "WM 震掌",
        notes = "单体迷惑；会与部分控制共享递减。",
    },
    {
        id = "race-highmountaintauren",
        name = "至高岭冲锋",
        category = "race",
        body = "#showtooltip Bull Rush\n/cast Bull Rush",
        description = "种族主动技能：Bull Rush。",
        classes = nil,
        specs = nil,
        races = { "HighmountainTauren" },
        macroName = "WM 至高岭冲锋",
        notes = "冲锋并击倒目标；可作近身/控制。",
    },
    {
        id = "race-kultiran",
        name = "库尔提拉斯重拳",
        category = "race",
        body = "#showtooltip Haymaker\n/cast Haymaker",
        description = "种族主动技能：Haymaker。",
        classes = nil,
        specs = nil,
        races = { "KulTiran" },
        macroName = "WM 库人重拳",
        notes = "击晕并击退目标；注意不要把目标打出近战范围。",
    },
    {
        id = "race-dracthyr",
        name = "龙希尔扫尾",
        category = "race",
        body = "#showtooltip Tail Swipe\n/cast Tail Swipe",
        description = "种族主动技能：Tail Swipe。",
        classes = nil,
        specs = nil,
        races = { "Dracthyr" },
        macroName = "WM 龙希尔扫尾",
        notes = "击退周围敌人；可打断部分读条。",
    },
    {
        id = "race-nightborne",
        name = "夜之子奥术脉冲",
        category = "race",
        body = "#showtooltip Arcane Pulse\n/cast Arcane Pulse",
        description = "种族主动技能：Arcane Pulse。",
        classes = nil,
        specs = nil,
        races = { "Nightborne" },
        macroName = "WM 夜之子脉冲",
        notes = "范围减速；不是硬控。",
    },
    {
        id = "race-nightelf",
        name = "暗夜精灵影遁",
        category = "utility",
        body = "#showtooltip Shadowmeld\n/cast Shadowmeld",
        description = "种族主动技能：Shadowmeld。",
        classes = nil,
        specs = nil,
        races = { "NightElf" },
        macroName = "WM 影遁",
        notes = "进入潜行并脱离战斗（视情况）；可配合脱战。",
    },
    {
        id = "race-scourge",
        name = "亡灵意志",
        category = "defensive",
        body = "#showtooltip Will of the Forsaken\n/cast Will of the Forsaken",
        description = "种族主动技能：Will of the Forsaken。",
        classes = nil,
        specs = nil,
        races = { "Scourge" },
        macroName = "WM 亡灵意志",
        notes = "解除恐惧/魅惑/睡眠；PvP 常用。",
    },
    {
        id = "race-dwarf",
        name = "矮人石像形态",
        category = "defensive",
        body = "#showtooltip Stoneform\n/cast Stoneform",
        description = "种族主动技能：Stoneform。",
        classes = nil,
        specs = nil,
        races = { "Dwarf" },
        macroName = "WM 石像形态",
        notes = "解除中毒/疾病/流血并提高护甲。",
    },
    {
        id = "race-gnome",
        name = "侏儒逃脱大师",
        category = "utility",
        body = "#showtooltip Escape Artist\n/cast Escape Artist",
        description = "种族主动技能：Escape Artist。",
        classes = nil,
        specs = nil,
        races = { "Gnome" },
        macroName = "WM 逃脱大师",
        notes = "解除定身/减速。",
    },
    {
        id = "race-human",
        name = "人类生存意志",
        category = "defensive",
        body = "#showtooltip Will to Survive\n/cast Will to Survive",
        description = "种族主动技能：Will to Survive。",
        classes = nil,
        specs = nil,
        races = { "Human" },
        macroName = "WM 生存意志",
        notes = "解除昏迷；PvP 常用。",
    },
    {
        id = "race-draenei",
        name = "德莱尼纳鲁赐福",
        category = "heal",
        body = "#showtooltip Gift of the Naaru\n/cast Gift of the Naaru",
        description = "种族主动技能：Gift of the Naaru。",
        classes = nil,
        specs = nil,
        races = { "Draenei" },
        macroName = "WM 纳鲁赐福",
        notes = "持续治疗；可给自己或队友。",
    },
    {
        id = "race-worgen",
        name = "狼人黑暗飞行",
        category = "utility",
        body = "#showtooltip Darkflight\n/cast Darkflight",
        description = "种族主动技能：Darkflight。",
        classes = nil,
        specs = nil,
        races = { "Worgen" },
        macroName = "WM 黑暗飞行",
        notes = "短时间冲刺；可配合位移。",
    },
    {
        id = "race-goblin",
        name = "地精火箭跳",
        category = "utility",
        body = "#showtooltip Rocket Jump\n/cast Rocket Jump",
        description = "种族主动技能：Rocket Jump。",
        classes = nil,
        specs = nil,
        races = { "Goblin" },
        macroName = "WM 火箭跳",
        notes = "向前跳跃；可越过部分地形。",
    },
    {
        id = "race-voidelf",
        name = "虚空精灵空间裂隙",
        category = "utility",
        body = "#showtooltip Spatial Rift\n/cast Spatial Rift",
        description = "种族主动技能：Spatial Rift。",
        classes = nil,
        specs = nil,
        races = { "VoidElf" },
        macroName = "WM 空间裂隙",
        notes = "放置裂隙并传送；需要预判落点。",
    },
    {
        id = "race-lightforgeddraenei",
        name = "光铸德莱尼圣光裁决",
        category = "utility",
        body = "#showtooltip Light's Judgment\n/cast Light's Judgment",
        description = "种族主动技能：Light's Judgment。",
        classes = nil,
        specs = nil,
        races = { "LightforgedDraenei" },
        macroName = "WM 圣光裁决",
        notes = "地面范围伤害/治疗；可配合队友。",
    },
    {
        id = "race-darkirondwarf",
        name = "黑铁矮人烈焰之血",
        category = "defensive",
        body = "#showtooltip Fireblood\n/cast Fireblood",
        description = "种族主动技能：Fireblood。",
        classes = nil,
        specs = nil,
        races = { "DarkIronDwarf" },
        macroName = "WM 烈焰之血",
        notes = "解除中毒/疾病/流血/诅咒并提高主属性。",
    },
    {
        id = "race-orc",
        name = "兽人血性狂怒",
        category = "burst",
        body = "#showtooltip Blood Fury\n/cast Blood Fury",
        description = "种族主动技能：Blood Fury。",
        classes = nil,
        specs = nil,
        races = { "Orc" },
        macroName = "WM 血性狂怒",
        notes = "提高攻击强度/法术强度；爆发期使用。",
    },
    {
        id = "race-troll",
        name = "巨魔狂暴",
        category = "burst",
        body = "#showtooltip Berserking\n/cast Berserking",
        description = "种族主动技能：Berserking。",
        classes = nil,
        specs = nil,
        races = { "Troll" },
        macroName = "WM 巨魔狂暴",
        notes = "提高急速；爆发期使用。",
    },
    {
        id = "race-magharorc",
        name = "玛格汉先祖召唤",
        category = "burst",
        body = "#showtooltip Ancestral Call\n/cast Ancestral Call",
        description = "种族主动技能：Ancestral Call。",
        classes = nil,
        specs = nil,
        races = { "MagharOrc" },
        macroName = "WM 先祖召唤",
        notes = "提高主属性；爆发期使用。",
    },
    {
        id = "race-zandalaritroll",
        name = "赞达拉再生",
        category = "heal",
        body = "#showtooltip Regeneratin'\n/cast Regeneratin'",
        description = "种族主动技能：Regeneratin'。",
        classes = nil,
        specs = nil,
        races = { "ZandalariTroll" },
        macroName = "WM 赞达拉再生",
        notes = "持续回血；受到伤害会打断。",
    },
    {
        id = "race-vulpera",
        name = "狐人诡计袋",
        category = "utility",
        body = "#showtooltip Bag of Tricks\n/cast Bag of Tricks",
        description = "种族主动技能：Bag of Tricks。",
        classes = nil,
        specs = nil,
        races = { "Vulpera" },
        macroName = "WM 狐人诡计",
        notes = "造成伤害或治疗；按当前目标判定。",
    },
    {
        id = "race-mechagnome",
        name = "机械侏儒全息分身",
        category = "utility",
        body = "#showtooltip Hyper Organic Light Originator\n/cast Hyper Organic Light Originator",
        description = "种族主动技能：Hyper Organic Light Originator。",
        classes = nil,
        specs = nil,
        races = { "Mechagnome" },
        macroName = "WM 机械分身",
        notes = "制造分身吸引敌人；可配合脱战/保命。",
    },
    {
        id = "race-earthen",
        name = "土灵艾泽里特涌动",
        category = "utility",
        body = "#showtooltip Azerite Surge\n/cast Azerite Surge",
        description = "种族主动技能：Azerite Surge。",
        classes = nil,
        specs = nil,
        races = { "Earthen" },
        macroName = "WM 土灵涌动",
        notes = "引导伤害/治疗；注意引导期间不能做其他事。",
    },
    {
        id = "follow-mouseover",
        name = "选中指向目标并跟随",
        category = "group",
        body = "#showtooltip\n/target [@mouseover,help,exists,nodead]\n/follow",
        description = "选中鼠标指向的友方目标并开始跟随；未指向目标时跟随当前目标。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 指向跟随",
        notes = "只能跟随其他玩家；鼠标指向敌对、死亡或 NPC 时不会生效，战斗或移动时可能中断。",
    },
    {
        id = "follow-mouseover-direct",
        name = "直接跟随指向目标",
        category = "group",
        body = "#showtooltip\n/follow mouseover",
        description = "直接跟随鼠标指向的友方玩家，不改变当前目标。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 指向直接跟随",
        notes = "/follow 直接接受 mouseover 单位标记；鼠标需指向可跟随的友方玩家，无指向或指向无效目标时会提示未知目标/无法跟随。",
    },
    {
        id = "sba-basic",
        name = "一键辅助（保读条）",
        category = "assist",
        body = "#showtooltip Single-Button Assistant\n/startattack\n/cast [nochanneling] Single-Button Assistant",
        description = "官方一键辅助精简版：自动开启自动攻击，读条/引导期间不会被打断。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 一键辅助",
        notes = "需在法术书中拥有“一键辅助”（12.0 正式服）；一键辅助会额外增加约 25% 公共冷却，且只施放伤害循环，不包含爆发、打断、减伤和饰品，需手动补。",
    },
    {
        id = "sba-enhanced",
        name = "一键辅助增强",
        category = "assist",
        body = "#showtooltip Single-Button Assistant\n/targetenemy [noharm][dead]\n/startattack\n/stopmacro [channeling]\n/use 13\n/use 14\n/cast Single-Button Assistant",
        description = "自动选敌、开自动攻击、使用两个饰品，并在引导期间保护施法后按一键辅助。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 一键辅助增强",
        notes = "13/14 为上下饰品位，无主动饰品或未装备时自动跳过；不需要自动开饰品可删掉两行 /use。引导期间整段宏都不会执行。带宠物职业可在 /cast 前加 /petattack。",
    },
    {
        id = "delve-exit",
        name = "一键退出地下堡",
        category = "dungeon",
        body = "/run if C_PartyInfo.IsDelveInProgress() or C_PartyInfo.IsDelveComplete() then C_PartyInfo.DelveTeleportOut() else C_PartyInfo.LeaveParty() end",
        description = "在地下堡内直接传送出本；不在或已完成地下堡时改为退出队伍。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 退出地下堡",
        notes = "使用游戏自带的 C_PartyInfo.DelveTeleportOut / IsDelveInProgress / IsDelveComplete；战斗中或 Boss 战可能无法传送，以游戏限制为准。",
    },
    {
        id = "dungeon-leave-party",
        name = "一键退出队伍",
        category = "dungeon",
        body = "/leaveparty",
        description = "立即离开当前小队或团队。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 退出队伍",
        notes = "刷完时光/随机本后快速退队；在地下堡内使用只退队不会传出，退出地下堡请用“一键退出地下堡”。",
    },
    {
        id = "dungeon-follow-leader",
        name = "跟随小队1号",
        category = "dungeon",
        body = "/follow party1",
        description = "自动跟随小队 1 号队员（通常是队长/车头）。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 跟随1号",
        notes = "仅对友方玩家有效，战斗中、移动中或被阻挡可能中断；如果 1 号不是你要跟的人，把 party1 改成 party2/party3 或 raid1。",
    },
    {
        id = "dungeon-queue-event",
        name = "一键排时光本",
        category = "dungeon",
        body = "/run C_AddOns.LoadAddOn(\"Blizzard_GroupFinder\"); for i=1,GetNumRandomDungeons() do local t={GetLFGRandomDungeonInfo(i)} if IsLFGDungeonJoinable(t[1]) and (t[16] or t[19]) then LFDQueueFrame_SetType(t[1]) LFDQueueFrame_Join() break end end",
        description = "自动找到当前开放的时光漫游/节日随机本并开始排队。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 排时光本",
        notes = "需要先选好职责并达到等级/物品等级要求；没有可排的时光或节日活动时不会排队。首次使用会加载地下城查找器，建议非战斗时使用；若队列未启动，请手动打开地下城查找器确认职责。",
    },
    {
        id = "dungeon-queue-random",
        name = "一键排随机地下城",
        category = "dungeon",
        body = "/run C_AddOns.LoadAddOn(\"Blizzard_GroupFinder\") local id=GetRandomDungeonBestChoice() if id then LFDQueueFrame_SetType(id) LFDQueueFrame_Join() end",
        description = "选择当前角色最合适的随机地下城并自动排队。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 排随机本",
        notes = "需要先选好职责并满足等级/物品等级要求；会根据角色等级自动选择随机本。与“一键排时光本”不要同时使用；需要非战斗使用。",
    },
    {
        id = "dungeon-ready-accept",
        name = "一键接受就绪确认",
        category = "dungeon",
        body = "/click LFDRoleCheckPopupAcceptButton\n/click LFGDungeonReadyDialogEnterDungeonButton",
        description = "自动接受职责确认和地下城就绪弹窗。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 接受就绪",
        notes = "只在弹窗出现时生效；进本后仍需手动传送或使用“一键进出随机副本”。若想同时确认其他弹窗，可自行加一行 /click StaticPopup1Button1（注意它会点确认任意静态弹窗）。",
    },
    {
        id = "dungeon-enter-exit",
        name = "一键进出随机副本",
        category = "dungeon",
        body = "/run LFGTeleport(IsInLFGDungeon())",
        description = "在随机查找器副本内传出到副本外，在副本外再按传回副本。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 进出随机本",
        notes = "只对通过随机地下城查找器加入的副本有效；史诗钥石、地下堡、团队副本或战斗中可能无效；传送受游戏冷却与限制约束。",
    },
    {
        id = "dungeon-reset-instances",
        name = "重置所有副本",
        category = "dungeon",
        body = "/run ResetInstances()",
        description = "重置所有可重置的普通/英雄副本。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 重置副本",
        notes = "会弹出确认窗口，需要再点确认；只有队长可以使用；史诗钥石地下城、锁定进度或部分副本无法重置。",
    },
    {
        id = "dungeon-open-finder",
        name = "打开地下城查找器",
        category = "dungeon",
        body = "/dungeonfinder",
        description = "打开或关闭地下城查找器。",
        classes = nil,
        specs = nil,
        races = nil,
        macroName = "WM 地下城查找器",
        notes = "等同游戏内快捷键 I 或 /dungeonfinder，用于刷时光/随机本时快速打开排本界面。",
    },
}

function Macros:GetCategoryName(key)
    for _, category in ipairs(self.categories) do
        if category.key == key then
            local locale = type(GetLocale) == "function" and GetLocale() or "enUS"
            if locale == "zhCN" or locale == "zhTW" then
                return category.nameZh
            end
            return category.nameEn
        end
    end
    return key
end

function Macros:GetSpecName(specID)
    local spec = self.specByID[specID]
    if not spec then
        return tostring(specID or "?")
    end
    if (type(GetLocale) == "function" and GetLocale() or "enUS") == "zhCN" or (type(GetLocale) == "function" and GetLocale() or "enUS") == "zhTW" then
        return spec.nameZh
    end
    return spec.nameEn
end

function Macros:GetSpecsForClass(classToken)
    local result = {}
    for _, spec in ipairs(self.specs) do
        if spec.class == classToken then
            result[#result + 1] = spec
        end
    end
    return result
end

function Macros:Get(id)
    for _, entry in ipairs(self.entries) do
        if entry.id == id then
            return entry
        end
    end
    return nil
end

local function Contains(list, value)
    if not list then
        return true
    end
    for _, item in ipairs(list) do
        if item == value then
            return true
        end
    end
    return false
end

function Macros:IsCompatible(entry, classToken, specID, raceToken)
    if classToken and entry.classes and not Contains(entry.classes, classToken) then
        return false
    end
    if specID and specID ~= 0 and entry.specs and not Contains(entry.specs, specID) then
        return false
    end
    if raceToken and entry.races and not Contains(entry.races, raceToken) then
        return false
    end
    return true
end

function Macros:GetFiltered(category, classToken, specID, raceToken)
    local result = {}
    for _, entry in ipairs(self.entries) do
        local categoryOK = category == "all"
            or entry.category == category
            or (category == "race" and entry.races ~= nil)
        if categoryOK and self:IsCompatible(entry, classToken, specID, raceToken) then
            result[#result + 1] = entry
        end
    end
    return result
end

function Macros:GetPlayerContext()
    local classToken, raceToken, specID
    if type(UnitClass) == "function" then
        local ok, _, value = pcall(UnitClass, "player")
        if ok and type(value) == "string" then classToken = value end
    end
    if type(UnitRace) == "function" then
        local ok, _, value = pcall(UnitRace, "player")
        if ok and type(value) == "string" then raceToken = value end
    end
    if type(GetSpecialization) == "function" then
        local ok, index = pcall(GetSpecialization)
        if ok and index and type(GetSpecializationInfo) == "function" then
            local okInfo, value = pcall(GetSpecializationInfo, index)
            if okInfo and type(value) == "number" then specID = value end
        end
    end
    return classToken, specID, raceToken
end

function Macros:GetMacroName(entry)
    return entry.macroName or ("WM " .. entry.name)
end

local DEFAULT_MACRO_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local CATEGORY_FALLBACK_ICONS = {
    cancel = "Interface\\Icons\\INV_Misc_Note_01",
    focus = "Interface\\Icons\\INV_Misc_Map_01",
    burst = "Interface\\Icons\\INV_Misc_Gem_01",
    interrupt = "Interface\\Icons\\INV_Misc_Note_01",
    defensive = "Interface\\Icons\\INV_Misc_Note_01",
    heal = "Interface\\Icons\\INV_Misc_Note_01",
    utility = "Interface\\Icons\\INV_Misc_Note_01",
    assist = "Interface\\Icons\\INV_Misc_Book_09",
    dungeon = "Interface\\Icons\\INV_Misc_Map_01",
    group = "Interface\\Icons\\INV_Misc_Map_01",
    race = "Interface\\Icons\\INV_Misc_Note_01",
}
local ENTRY_FALLBACK_ICONS = {
    randommount = "Interface\\Icons\\Ability_Mount_RidingHorse",
    dismount = "Interface\\Icons\\Ability_Mount_RidingHorse",
    hearthstone = "Interface\\Icons\\Spell_Arcane_TeleportStormwind",
    leavevehicle = "Interface\\Icons\\INV_Misc_Map_01",
    release = "Interface\\Icons\\INV_Misc_Map_01",
    trinkets = "Interface\\Icons\\INV_Misc_Gem_01",
    racialburst = "Interface\\Icons\\INV_Misc_Gem_01",
}
local macroIconCache = {}

local function ValidIconSpec(icon)
    if type(icon) == "number" then
        return icon > 0
    end
    return type(icon) == "string" and icon ~= ""
end

local function ResolveSpellTexture(spellID, spellName)
    local ui = WarbandMateAPI and type(WarbandMateAPI.GetUI) == "function"
        and WarbandMateAPI:GetUI() or ns.UI
    local data = ui and type(ui.Data) == "table" and ui.Data or nil
    local spellNs = rawget(_G, "C_Spell")
    local getTexture = rawget(_G, "GetSpellTexture")
    if spellID then
        if type(spellNs) == "table" and type(spellNs.GetSpellTexture) == "function" then
            local ok, texture = pcall(spellNs.GetSpellTexture, spellID)
            if ok and ValidIconSpec(texture) then
                return texture
            end
        end
        if type(getTexture) == "function" then
            local ok, texture = pcall(getTexture, spellID)
            if ok and ValidIconSpec(texture) then
                return texture
            end
        end
        if data and type(data.Spell) == "function" then
            local ok, spell = pcall(data.Spell, spellID)
            if ok and type(spell) == "table" and ValidIconSpec(spell.icon) then
                return spell.icon
            end
        end
    end
    if type(spellName) == "string" and spellName ~= "" then
        if type(spellNs) == "table" and type(spellNs.GetSpellTexture) == "function" then
            local ok, texture = pcall(spellNs.GetSpellTexture, spellName)
            if ok and ValidIconSpec(texture) then
                return texture
            end
        end
        if type(getTexture) == "function" then
            local ok, texture = pcall(getTexture, spellName)
            if ok and ValidIconSpec(texture) then
                return texture
            end
        end
    end
    return nil
end

local function ExtractMacroSpellName(body)
    if type(body) ~= "string" or body == "" then
        return nil
    end
    local lines = {}
    for line in body:gmatch("[^\r\n]+") do
        lines[#lines + 1] = line:gsub("^%s+", ""):gsub("%s+$", "")
    end
    for _, line in ipairs(lines) do
        local tip = line:match("^#showtooltip%s+(.+)$")
        if tip and tip ~= "" then
            tip = tip:gsub("%[.-%]", "")
            tip = tip:match("^%s*(.-)%s*$") or ""
            if tip ~= "" then
                return tip
            end
        end
    end
    for _, line in ipairs(lines) do
        local rest = line:match("^/cast%s+(.+)$")
            or line:match("^/use%s+(.+)$")
            or line:match("^/cancelaura%s+(.+)$")
        if rest and rest ~= "" then
            rest = rest:gsub("%[.-%]", "")
            rest = rest:match("^%s*(.-)%s*$") or ""
            if rest ~= "" and not rest:match("^%d") and not rest:find("^item:") then
                return rest
            end
        end
    end
    return nil
end

function Macros:GetEntryIcon(entry)
    if type(entry) ~= "table" then
        return DEFAULT_MACRO_ICON
    end
    if ValidIconSpec(entry.icon) then
        return entry.icon
    end
    if type(entry.id) == "string" and macroIconCache[entry.id] then
        return macroIconCache[entry.id]
    end
    local spellName = ExtractMacroSpellName(entry.body)
    local spellID = spellName and SPELL_IDS[spellName] or nil
    local localizedName = nil
    if spellName and spellID then
        localizedName = LocalizedSpellName(spellName)
    end
    local icon = ResolveSpellTexture(spellID, localizedName or spellName)
    if not icon and spellName and localizedName == nil then
        icon = ResolveSpellTexture(nil, spellName)
    end
    if not icon then
        icon = ENTRY_FALLBACK_ICONS[entry.id]
            or CATEGORY_FALLBACK_ICONS[entry.category]
            or DEFAULT_MACRO_ICON
    end
    if type(entry.id) == "string" then
        macroIconCache[entry.id] = icon
    end
    return icon
end

function Macros:FindExisting(entry)
    local name = self:GetMacroName(entry)
    if type(GetMacroIndexByName) == "function" then
        local ok, index = pcall(GetMacroIndexByName, name)
        if ok and type(index) == "number" and index > 0 then
            return index
        end
    end
    return nil
end

function Macros:Create(entry, overwrite)
    if type(InCombatLockdown) == "function" then
        local okCombat, inCombat = pcall(InCombatLockdown)
        if okCombat and inCombat then
            return false, T("Macros cannot be created in combat.", "战斗中无法创建宏。")
        end
    end
    if not entry then
        return false, T("Invalid macro data.", "宏数据无效。")
    end
    local name = self:GetMacroName(entry)
    if #name > 48 then
        return false, T("Macro name is too long.", "宏名称过长。")
    end
    local body = entry.body or ""
    if #body > 255 then
        return false, T("Macro body exceeds 255 characters.", "宏内容超过 255 个字符。")
    end
    local icon = self:GetEntryIcon(entry)
    local existing = self:FindExisting(entry)
    if existing then
        if not overwrite then
            return false, T("The macro already exists.", "该宏已存在。"), existing
        end
        if type(EditMacro) ~= "function" then
            return false, T("Could not create macro.", "无法创建宏。")
        end
        local ok, result = pcall(EditMacro, existing, name, icon, body)
        if ok and result then
            return true, existing, "updated"
        end
        return false, T("Could not create macro.", "无法创建宏。")
    end
    if type(CreateMacro) ~= "function" then
        return false, T("Could not create macro.", "无法创建宏。")
    end
    local ok, result = pcall(CreateMacro, name, icon, body, false)
    if ok and type(result) == "number" and result > 0 then
        return true, result, "created"
    end
    return false, T("Could not create macro.", "无法创建宏。")
end

function Macros:Copy(entry)
    if not entry then
        return false
    end
    local body = self:GetBodyText(entry)
    if type(WarbandMateAPI) == "table" and type(WarbandMateAPI.CopyText) == "function" then
        local ok, result = pcall(WarbandMateAPI.CopyText, WarbandMateAPI, body)
        return ok and result ~= false
    end
    if type(ctx) == "table" and type(ctx.Copy) == "function" then
        ctx:Copy(body)
        return true
    end
    return false
end
