local addonName, ns = ...

-- Warband-wide profession data service shared by built-in and companion modules.
local Professions = {}
ns.Professions = Professions

local DEFS = {
    { id = "blacksmithing", en = "Blacksmithing", zh = "锻造", order = 20, line = 164 },
    { id = "engineering", en = "Engineering", zh = "工程学", order = 21, line = 202 },
    { id = "alchemy", en = "Alchemy", zh = "炼金术", order = 22, line = 171 },
    { id = "enchanting", en = "Enchanting", zh = "附魔", order = 23, line = 333 },
    { id = "herbalism", en = "Herbalism", zh = "草药学", order = 24, line = 182 },
    { id = "mining", en = "Mining", zh = "采矿", order = 25, line = 186 },
    { id = "leatherworking", en = "Leatherworking", zh = "制皮", order = 26, line = 165 },
    { id = "tailoring", en = "Tailoring", zh = "裁缝", order = 27, line = 197 },
    { id = "jewelcrafting", en = "Jewelcrafting", zh = "珠宝加工", order = 28, line = 755 },
    { id = "inscription", en = "Inscription", zh = "铭文", order = 29, line = 773 },
    { id = "skinning", en = "Skinning", zh = "剥皮", order = 30, line = 393 },
    { id = "fishing", en = "Fishing", zh = "钓鱼", order = 10, line = 356 },
    { id = "cooking", en = "Cooking", zh = "烹饪", order = 11, line = 185 },
    { id = "archaeology", en = "Archaeology", zh = "考古学", order = 12, line = 794 },
}

local DEF_BY_ID = {}
local DEF_BY_NAME = {}
local DEF_BY_LINE = {}
for _, def in ipairs(DEFS) do
    DEF_BY_ID[def.id] = def
    DEF_BY_NAME[string.lower(def.en)] = def.id
    DEF_BY_NAME[string.lower(def.zh)] = def.id
    if def.line then
        DEF_BY_LINE[def.line] = def.id
    end
end

local COMPANION_PROFESSIONS = {
    fishing = true,
    cooking = true,
    archaeology = true,
}

local GATHERING_PROFESSIONS = {
    herbalism = true,
    mining = true,
    skinning = true,
}

-- Profession knowledge is tracked per expansion since Dragonflight. Only
-- expansions that have independent profession skill lines are listed here.
local EXPANSIONS = {
    { key = "midnight", level = 11, tier = 11, en = "Midnight", zh = "至暗之夜" },
    { key = "warwithin", level = 10, tier = 10, en = "The War Within", zh = "地心之战" },
    { key = "dragonflight", level = 9, tier = 9, en = "Dragonflight", zh = "巨龙时代" },
}
local EXPANSION_BY_KEY = {}
local EXPANSION_BY_LEVEL = {}
for _, exp in ipairs(EXPANSIONS) do
    EXPANSION_BY_KEY[exp.key] = exp
    EXPANSION_BY_LEVEL[exp.level] = exp
end
local DEFAULT_EXPANSION_KEY = "midnight"

local EXPANSION_KEYWORDS = {
    midnight = { "midnight", "至暗之夜" },
    warwithin = { "war within", "warwithin", "khaz algar", "地心之战", "卡兹阿加" },
    dragonflight = { "dragonflight", "dragon isles", "dragonisles", "巨龙时代", "巨龙群岛" },
}

-- GetProfessions() positions: 1 primary, 2 primary, 3 archaeology (no
-- equipment slots), 4 fishing, 5 cooking. Inventory slot IDs are stable:
-- 20-22 / 23-25 primary tools+accessories, 26-27 cooking, 28-30 fishing.
local PROFESSION_TOOL_SLOTS = {
    [1] = { 20, 21, 22 },
    [2] = { 23, 24, 25 },
    [3] = {},
    [4] = { 28, 29, 30 },
    [5] = { 26, 27 },
}

local function CurrentGameExpansionKey()
    local level
    if type(GetExpansionLevel) == "function" then
        local ok, value = pcall(GetExpansionLevel)
        if ok then
            level = tonumber(value)
        end
    end
    if level then
        if level >= 11 then
            return "midnight"
        elseif level == 10 then
            return "warwithin"
        elseif level == 9 then
            return "dragonflight"
        end
    end
    return DEFAULT_EXPANSION_KEY
end

local function MatchExpansionKey(skillLineName)
    if type(skillLineName) == "string" and skillLineName ~= "" then
        local lower = string.lower(skillLineName)
        for _, exp in ipairs(EXPANSIONS) do
            local keywords = EXPANSION_KEYWORDS[exp.key] or {}
            for _, keyword in ipairs(keywords) do
                if lower:find(keyword, 1, true) then
                    return exp.key
                end
            end
        end
    end
    return nil
end

local function DetectExpansionKey(skillLineName)
    return MatchExpansionKey(skillLineName) or CurrentGameExpansionKey()
end

function Professions:GetExpansionDefs()
    return EXPANSIONS
end

function Professions:GetExpansionDef(key)
    if type(key) ~= "string" or key == "" then
        return nil
    end
    local lower = string.lower(key)
    local exact = EXPANSION_BY_KEY[lower]
    if exact then
        return exact
    end
    for _, exp in ipairs(EXPANSIONS) do
        if string.lower(exp.en) == lower or exp.zh == key then
            return exp
        end
    end
    return nil
end

function Professions:GetExpansionName(key)
    local exp = self:GetExpansionDef(key)
    if exp then
        return ns.T(exp.en, exp.zh)
    end
    return tostring(key or "")
end

function Professions:GetCurrentExpansionKey()
    return CurrentGameExpansionKey()
end

function Professions:NormalizeVersion(version)
    if type(version) == "number" then
        local exp = EXPANSION_BY_LEVEL[version]
        if exp then
            return exp.key
        end
    end
    if type(version) == "string" and version ~= "" and version ~= "current" then
        local lower = string.lower(version)
        if EXPANSION_BY_KEY[lower] then
            return lower
        end
        local direct = self:GetExpansionDef(version)
        if direct then
            return direct.key
        end
        local detected = DetectExpansionKey(version)
        if detected then
            return detected
        end
    end
    return CurrentGameExpansionKey()
end

function Professions:GetDef(profId)
    return DEF_BY_ID[profId]
end

function Professions:GetProfessionDefs()
    local list = {}
    for _, def in ipairs(DEFS) do
        list[#list + 1] = def
    end
    return list
end

function Professions:GetProfessionName(profId)
    local def = DEF_BY_ID[profId]
    if not def then
        return profId or ""
    end
    return ns.T(def.en, def.zh)
end

function Professions:GetVersionLabel(version)
    local key = self:NormalizeVersion(version)
    local exp = EXPANSION_BY_KEY[key]
    if exp then
        return ns.T(exp.en, exp.zh)
    end
    return tostring(version or "")
end

function Professions:GetProfessionIdByName(name)
    if type(name) ~= "string" or name == "" then
        return nil
    end
    local lower = string.lower(name)
    local exact = DEF_BY_NAME[lower]
    if exact then
        return exact
    end
    for _, def in ipairs(DEFS) do
        if lower:find(string.lower(def.en), 1, true)
            or (ns.isZh and lower:find(def.zh, 1, true))
        then
            return def.id
        end
    end
    return nil
end

local function IsSecretValue(value)
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if ok and secret then
            return true
        end
    end
    if type(canaccessvalue) == "function" then
        local ok, accessible = pcall(canaccessvalue, value)
        if ok and accessible == false then
            return true
        end
    end
    return false
end

local function ReadNumber(value)
    if type(value) ~= "number" then
        return nil
    end
    if IsSecretValue(value) then
        return nil
    end
    if value ~= value or value == math.huge or value == -math.huge then
        return nil
    end
    return value
end

local function ReadText(value)
    if type(value) ~= "string" then
        return nil
    end
    if IsSecretValue(value) then
        return nil
    end
    if value == "" then
        return nil
    end
    return value
end

local function ReadBoolean(value)
    if type(value) == "boolean" then
        if IsSecretValue(value) then
            return nil
        end
        return value
    end
    local number = ReadNumber(value)
    if number ~= nil then
        return number ~= 0
    end
    return nil
end

local function EnsureStore()
    local db = ns.db
    if not db then
        return nil
    end
    db.professions = db.professions or {}
    local store = db.professions
    store.skills = store.skills or {}
    store.icons = store.icons or {}
    store.recipes = store.recipes or {}
    store.records = store.records or {}
    store.concentration = store.concentration or {}
    store.configs = store.configs or {}
    store.tools = store.tools or {}
    return store
end

local function ReadBucket(storeTable, profId, version)
    local key = Professions:NormalizeVersion(version)
    local data = type(storeTable) == "table" and storeTable[profId] or nil
    if type(data) ~= "table" then
        return nil
    end
    if type(data[key]) == "table" then
        return data[key]
    end
    if key == CurrentGameExpansionKey() and type(data.current) == "table" then
        return data.current
    end
    return nil
end

local function WriteBucket(storeTable, profId, version)
    local key = Professions:NormalizeVersion(version)
    if type(storeTable[profId]) ~= "table" then
        storeTable[profId] = {}
    end
    if type(storeTable[profId][key]) ~= "table" then
        storeTable[profId][key] = {}
    end
    return storeTable[profId][key], key
end

local function ScanConcentration(store, profId, version, charKey, charName, line, now)
    if type(line) ~= "number" or line <= 0 then
        return nil
    end
    local tradeAPI = rawget(_G, "C_TradeSkillUI")
    local currencyAPI = rawget(_G, "C_CurrencyInfo")
    local getCurrencyID = type(tradeAPI) == "table" and tradeAPI.GetConcentrationCurrencyID or nil
    local getCurrencyInfo = type(currencyAPI) == "table" and currencyAPI.GetCurrencyInfo or nil
    if type(getCurrencyID) ~= "function" or type(getCurrencyInfo) ~= "function" then
        return nil
    end
    local okID, currencyID = pcall(getCurrencyID, line)
    currencyID = okID and tonumber(currencyID) or nil
    if not currencyID or currencyID <= 0 then
        return nil
    end
    local okInfo, info = pcall(getCurrencyInfo, currencyID)
    if not okInfo or type(info) ~= "table" then
        return nil
    end
    local amount = tonumber(info.quantity)
    local maxAmount = tonumber(info.maxQuantity)
    if amount == nil and maxAmount == nil then
        return nil
    end
    amount = amount or 0
    maxAmount = maxAmount or 0
    if maxAmount < amount then
        maxAmount = amount
    end
    local bucket = WriteBucket(store.concentration, profId, version)
    local entry = {
        charKey = charKey,
        charName = charName,
        amount = amount,
        max = maxAmount,
        currencyID = currencyID,
        at = now,
    }
    bucket[charKey] = entry
    return entry
end

local function ScanConfig(store, profId, version, charKey, charName, line, now)
    if type(line) ~= "number" or line <= 0 then
        return nil
    end
    local api = rawget(_G, "C_ProfSpecs")
    if type(api) ~= "table" then
        return nil
    end
    local hasAny = false
    local entry = {
        charKey = charKey,
        charName = charName,
        at = now,
    }
    if type(api.SkillLineHasSpecialization) == "function" then
        local ok, value = pcall(api.SkillLineHasSpecialization, line)
        if ok and value ~= nil then
            entry.hasSpecialization = value and true or false
            hasAny = true
        end
    end
    if type(api.GetCurrencyInfoForSkillLine) == "function" then
        local ok, info = pcall(api.GetCurrencyInfoForSkillLine, line)
        if ok and type(info) == "table" then
            local knowledge = tonumber(info.numAvailable)
            if knowledge ~= nil then
                entry.knowledge = knowledge
                if type(info.currencyName) == "string" and info.currencyName ~= "" then
                    entry.knowledgeName = info.currencyName
                end
                hasAny = true
            end
        end
    end
    local tabIDs
    if type(api.GetSpecTabIDsForSkillLine) == "function" then
        local ok, value = pcall(api.GetSpecTabIDsForSkillLine, line)
        if ok and type(value) == "table" then
            tabIDs = value
            hasAny = true
        end
    end
    if tabIDs and #tabIDs > 0 then
        local configID
        if type(api.GetConfigIDForSkillLine) == "function" then
            local ok, value = pcall(api.GetConfigIDForSkillLine, line)
            configID = ok and tonumber(value) or nil
        end
        local specs = {}
        for _, rawTabID in ipairs(tabIDs) do
            local tabID = tonumber(rawTabID)
            if tabID then
                local tab = { id = tabID, name = "", state = 0 }
                if type(api.GetTabInfo) == "function" then
                    local ok, info = pcall(api.GetTabInfo, tabID)
                    if ok and type(info) == "table" then
                        if type(info.name) == "string" and info.name ~= "" then
                            tab.name = info.name
                        end
                        if tonumber(info.rootNodeID) then
                            tab.rootNodeID = tonumber(info.rootNodeID)
                        end
                    end
                end
                if type(api.GetStateForTab) == "function" and configID then
                    local ok, state = pcall(api.GetStateForTab, tabID, configID)
                    if ok and tonumber(state) then
                        tab.state = tonumber(state)
                    end
                end
                specs[#specs + 1] = tab
            end
        end
        entry.specs = specs
        local unlocked, unlockable = 0, 0
        for _, tab in ipairs(specs) do
            if tab.state == 1 then
                unlocked = unlocked + 1
            elseif tab.state == 2 then
                unlockable = unlockable + 1
            end
        end
        entry.specUnlocked = unlocked
        entry.specUnlockable = unlockable
        entry.specTotal = #specs
    end
    if not hasAny then
        return nil
    end
    local bucket = WriteBucket(store.configs, profId, version)
    bucket[charKey] = entry
    return entry
end

local function ReadItemInfo(itemID)
    local Data = ns.UI and ns.UI.Data
    if not Data or type(Data.ItemProfile) ~= "function" then
        return {}
    end
    local profile = Data.ItemProfile(itemID, { detailedLevel = false })
    local info = {}
    if profile and profile.resolved then
        info.name = profile.name
        info.link = profile.link
        info.quality = profile.quality
        info.itemLevel = profile.itemLevel
        info.icon = profile.icon
    elseif profile and profile.itemID and profile.itemID > 0 then
        if profile.link then
            info.link = profile.link
        end
        if profile.itemLevel then
            info.itemLevel = profile.itemLevel
        end
        if profile.icon then
            info.icon = profile.icon
        end
    end
    return info
end

local function ScanTools(store, profId, version, charKey, charName, slots, now)
    if type(slots) ~= "table" or #slots == 0 then
        return nil
    end
    if type(GetInventoryItemID) ~= "function" then
        return nil
    end
    local items = {}
    for index, slot in ipairs(slots) do
        local ok, rawID = pcall(GetInventoryItemID, "player", slot)
        local itemID = ok and tonumber(rawID) or nil
        if itemID and itemID > 0 then
            local info = ReadItemInfo(itemID)
            local item = {
                slot = slot,
                itemID = itemID,
                role = index == 1 and "tool" or "accessory",
                name = info.name,
                link = info.link,
                quality = info.quality,
                itemLevel = info.itemLevel,
                icon = info.icon,
            }
            if item.icon == nil and type(GetInventoryItemTexture) == "function" then
                local okIcon, texture = pcall(GetInventoryItemTexture, "player", slot)
                if okIcon and texture ~= nil then
                    item.icon = texture
                end
            end
            items[#items + 1] = item
        end
    end
    local bucket = WriteBucket(store.tools, profId, version)
    local entry = {
        charKey = charKey,
        charName = charName,
        slots = items,
        at = now,
    }
    bucket[charKey] = entry
    return entry
end

local MAX_RECIPES_PER_SCAN = 600
local MAX_RECIPE_ENTRIES = 2400
local MAX_RECIPE_REAGENTS = 8
local RECIPE_SCAN_THROTTLE = 2
local recipeScanTimes = {}
local recipeUseCache = nil
local recipeCatalogCache = nil
local recipeKnowledgeCache = nil

local function InvalidateRecipeUseCache()
    recipeUseCache = nil
    recipeCatalogCache = nil
    recipeKnowledgeCache = nil
end

local function ScanRecipeReagents(schematic)
    if type(schematic) ~= "table" then
        return nil
    end
    local slots = schematic.reagentSlotSchematics
    if type(slots) ~= "table" then
        slots = schematic.reagents
    end
    if type(slots) ~= "table" then
        return nil
    end
    local parts = {}
    for _, slot in ipairs(slots) do
        if #parts >= MAX_RECIPE_REAGENTS then
            break
        end
        if type(slot) == "table" then
            local itemID
            if type(slot.reagents) == "table" then
                for _, reagent in ipairs(slot.reagents) do
                    if type(reagent) == "table" then
                        local id = ReadNumber(reagent.itemID or reagent.itemId)
                        if id and id > 0 then
                            itemID = id
                            break
                        end
                    end
                end
            end
            if not itemID then
                local id = ReadNumber(slot.itemID or slot.itemId)
                if id and id > 0 then
                    itemID = id
                end
            end
            if itemID then
                local quantity = ReadNumber(slot.quantityRequired)
                    or ReadNumber(slot.quantity)
                    or 1
                if quantity < 1 then
                    quantity = 1
                end
                parts[#parts + 1] = string.format("%d:%d",
                    math.floor(itemID), math.floor(quantity))
            end
        end
    end
    if #parts == 0 then
        return nil
    end
    return table.concat(parts, ",")
end

local function ParseRecipeReagents(raw)
    local list = {}
    local function add(itemID, quantity)
        if #list >= MAX_RECIPE_REAGENTS then
            return
        end
        local id = ReadNumber(itemID)
        if not id or id <= 0 then
            return
        end
        local qty = ReadNumber(quantity) or 1
        if qty < 1 then
            qty = 1
        end
        list[#list + 1] = {
            itemID = math.floor(id),
            quantity = math.floor(qty),
        }
    end
    if type(raw) == "string" then
        for part in raw:gmatch("[^,;]+") do
            if #list >= MAX_RECIPE_REAGENTS then
                break
            end
            local idText, qtyText = part:match("^%s*(%-?%d+)%s*:%s*(%-?%d+)%s*$")
            if idText then
                add(tonumber(idText), tonumber(qtyText))
            end
        end
    elseif type(raw) == "table" then
        if raw.itemID or raw.itemId or raw.id then
            add(raw.itemID or raw.itemId or raw.id,
                raw.quantity or raw.count or raw.qty or raw[2])
        else
            for _, item in ipairs(raw) do
                if #list >= MAX_RECIPE_REAGENTS then
                    break
                end
                if type(item) == "table" then
                    add(item.itemID or item.itemId or item.id or item[1],
                        item.quantity or item.count or item.qty or item[2])
                end
            end
        end
    end
    return list
end

local function RecipeReagentCount(recipe)
    if type(recipe) ~= "table" then
        return 0
    end
    local raw = recipe.reagents
    if type(raw) == "string" then
        local count = 0
        for _ in raw:gmatch("[^,;]+") do
            count = count + 1
        end
        if count > MAX_RECIPE_REAGENTS then
            count = MAX_RECIPE_REAGENTS
        end
        return count
    elseif type(raw) == "table" then
        if raw.itemID or raw.itemId or raw.id then
            return 1
        end
        local count = #raw
        if count > MAX_RECIPE_REAGENTS then
            count = MAX_RECIPE_REAGENTS
        end
        return count
    end
    return 0
end

local function StoreRecipeEntries(store, profId, version, charKey, recipes)
    if not store or not profId then
        return false
    end
    local bucket = WriteBucket(store.recipes, profId, version)
    local key = Professions:NormalizeVersion(version)
    local out = {}
    for _, recipe in ipairs(recipes or {}) do
        if type(recipe) == "table" then
            if charKey and recipe.charKey == nil then
                recipe.charKey = charKey
            end
            out[#out + 1] = recipe
        end
    end
    if charKey then
        local existing = store.recipes[profId] and store.recipes[profId][key]
        if type(existing) == "table" then
            for _, entry in ipairs(existing) do
                if type(entry) == "table" and entry.charKey ~= charKey then
                    out[#out + 1] = entry
                end
            end
        end
    end
    while #out > MAX_RECIPE_ENTRIES do
        table.remove(out)
    end
    store.recipes[profId][key] = out
    InvalidateRecipeUseCache()
    return bucket ~= nil
end

local function ScanRecipes(store, profId, expKey, charKey, charName, now)
    local api = rawget(_G, "C_TradeSkillUI")
    if type(api) ~= "table"
        or type(api.GetAllRecipeIDs) ~= "function"
        or type(api.GetRecipeInfo) ~= "function"
    then
        return
    end
    local version = Professions:NormalizeVersion(expKey)
    local throttleKey = tostring(profId) .. ":" .. version .. ":" .. tostring(charKey)
    local lastAt = recipeScanTimes[throttleKey]
    if lastAt and now and now > 0 and lastAt > 0
        and now >= lastAt and now - lastAt < RECIPE_SCAN_THROTTLE
    then
        return
    end
    local okIDs, ids = pcall(api.GetAllRecipeIDs)
    if not okIDs or type(ids) ~= "table" or #ids == 0 then
        return
    end
    recipeScanTimes[throttleKey] = now or 0
    local schematicFn = type(api.GetRecipeSchematic) == "function" and api.GetRecipeSchematic or nil
    local scanned = {}
    local seen = {}
    for index = 1, #ids do
        if #scanned >= MAX_RECIPES_PER_SCAN then
            break
        end
        local rawID = ids[index]
        local recipeID = ReadNumber(rawID)
        if recipeID and recipeID > 0 then
            recipeID = math.floor(recipeID)
            if not seen[recipeID] then
                seen[recipeID] = true
                local okInfo, info = pcall(api.GetRecipeInfo, recipeID)
                if okInfo and type(info) == "table" then
                    local name = ReadText(info.name)
                    if name then
                        local learned = ReadBoolean(info.learned) == true
                        local outputItemID, reagentsText
                        if learned and schematicFn then
                            local okSchematic, schematic = pcall(schematicFn, recipeID, false)
                            if okSchematic and type(schematic) == "table" then
                                local outID = ReadNumber(schematic.outputItemID)
                                if outID and outID > 0 then
                                    outputItemID = math.floor(outID)
                                end
                                reagentsText = ScanRecipeReagents(schematic)
                            end
                        end
                        if not outputItemID and learned and type(info.qualityItemIDs) == "table" then
                            local firstID = ReadNumber(info.qualityItemIDs[1])
                            if firstID and firstID > 0 then
                                outputItemID = math.floor(firstID)
                            end
                        end
                        local entry = {
                            recipeID = recipeID,
                            name = name,
                            learned = learned,
                            charKey = charKey,
                            charName = charName,
                        }
                        local icon = ReadNumber(info.icon)
                        if icon and icon > 0 then
                            entry.icon = math.floor(icon)
                        end
                        if outputItemID then
                            entry.itemID = outputItemID
                        end
                        if reagentsText then
                            entry.reagents = reagentsText
                        end
                        if ReadBoolean(info.canSkillUp) == true then
                            local skillUps = ReadNumber(info.numSkillUps)
                            entry.skillUp = (skillUps and skillUps > 0) and math.floor(skillUps) or 1
                        end
                        scanned[#scanned + 1] = entry
                    end
                end
            end
        end
    end
    if #scanned == 0 then
        return
    end
    StoreRecipeEntries(store, profId, version, charKey, scanned)
end

local function ScanOpenProfession(store, charKey, charName, now, skipRecipes)
    local api = rawget(_G, "C_TradeSkillUI")
    if type(api) ~= "table" or type(api.GetChildProfessionInfos) ~= "function" then
        return
    end
    local ok, infos = pcall(api.GetChildProfessionInfos)
    if not ok or type(infos) ~= "table" then
        return
    end
    local activeChildID
    if type(api.GetChildProfessionInfo) == "function" then
        local okChild, child = pcall(api.GetChildProfessionInfo)
        if okChild and type(child) == "table" then
            local childID = ReadNumber(child.professionID)
            activeChildID = childID and math.floor(childID) or nil
        end
    end
    local activeProfId, activeExpKey
    for _, info in ipairs(infos) do
        if type(info) == "table" then
            local parentLine = ReadNumber(info.parentProfessionID)
            local variantLine = ReadNumber(info.professionID)
            local profId = (parentLine and DEF_BY_LINE[parentLine])
                or Professions:GetProfessionIdByName(info.parentProfessionName)
                or Professions:GetProfessionIdByName(info.professionName)
            local expKey = MatchExpansionKey(info.professionName)
                or MatchExpansionKey(info.expansionName)
            if not expKey and variantLine and activeChildID and variantLine == activeChildID then
                expKey = CurrentGameExpansionKey()
            end
            if variantLine and activeChildID and variantLine == activeChildID then
                activeProfId = profId
                activeExpKey = expKey
            end
            local skill = ReadNumber(info.skillLevel)
            local maxSkill = ReadNumber(info.maxSkillLevel)
            if profId and expKey and variantLine and variantLine > 0
                and ((skill and skill > 0) or (maxSkill and maxSkill > 0))
            then
                local skillBucket = WriteBucket(store.skills, profId, expKey)
                local existing = type(skillBucket[charKey]) == "table" and skillBucket[charKey] or nil
                skillBucket[charKey] = {
                    charKey = charKey,
                    charName = charName,
                    skill = skill or (existing and existing.skill) or 0,
                    maxSkill = maxSkill or (existing and existing.maxSkill) or 0,
                    icon = existing and existing.icon or nil,
                    line = variantLine,
                    parentLine = parentLine,
                    skillLineName = type(info.professionName) == "string" and info.professionName or nil,
                    at = now,
                }
                ScanConcentration(store, profId, expKey, charKey, charName, variantLine, now)
                ScanConfig(store, profId, expKey, charKey, charName, variantLine, now)
            end
        end
    end
    if not activeProfId and type(api.GetBaseProfessionInfo) == "function" then
        local okBase, base = pcall(api.GetBaseProfessionInfo)
        if okBase and type(base) == "table" then
            local parentLine = ReadNumber(base.professionID)
            activeProfId = (parentLine and DEF_BY_LINE[parentLine])
                or Professions:GetProfessionIdByName(base.professionName)
            activeExpKey = MatchExpansionKey(base.professionName) or CurrentGameExpansionKey()
        end
    end
    if not skipRecipes and activeProfId and activeExpKey then
        ScanRecipes(store, activeProfId, activeExpKey, charKey, charName, now)
    end
end

function Professions:ScanCurrentCharacter(opts)
    opts = type(opts) == "table" and opts or {}
    local store = EnsureStore()
    if not store then
        return
    end
    local key = ns.API:GetCurrentCharacterKey()
    if not key then
        return
    end
    local char = ns.db.characters and ns.db.characters[key]
    local charName = char and char.name or tostring(key):match("^([^%-]+)") or key
    local now = time and time() or 0
    if type(GetProfessions) == "function" and type(GetProfessionInfo) == "function" then
        local okProf, i1, i2, i3, i4, i5 = pcall(GetProfessions)
        if okProf then
            local indices = { i1, i2, i3, i4, i5 }
            for position = 1, 5 do
                local index = indices[position]
                if index then
                    local okInfo, name, icon, rank, maxRank, numAbilities, spellOffset, line, skillModifier, specIndex, specOffset, skillLineName =
                        pcall(GetProfessionInfo, index)
                    if okInfo and (type(name) == "string" or type(line) == "number") then
                        local profId = (type(line) == "number" and DEF_BY_LINE[line])
                            or self:GetProfessionIdByName(name)
                            or self:GetProfessionIdByName(skillLineName)
                        if profId then
                            local expKey = DetectExpansionKey(skillLineName)
                            local bucket = WriteBucket(store.skills, profId, expKey)
                            bucket[key] = {
                                charKey = key,
                                charName = charName,
                                skill = tonumber(rank) or 0,
                                maxSkill = tonumber(maxRank) or 0,
                                icon = icon,
                                line = tonumber(line),
                                skillLineName = type(skillLineName) == "string" and skillLineName or nil,
                                at = now,
                            }
                            if type(icon) == "string" and icon ~= "" then
                                store.icons[profId] = icon
                            elseif type(icon) == "number" and icon > 0 then
                                store.icons[profId] = icon
                            end
                            if type(line) == "number" and line > 0 then
                                ScanConcentration(store, profId, expKey, key, charName, line, now)
                                ScanConfig(store, profId, expKey, key, charName, line, now)
                                local toolSlots = PROFESSION_TOOL_SLOTS[position]
                                if toolSlots and #toolSlots > 0 then
                                    ScanTools(store, profId, expKey, key, charName, toolSlots, now)
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    -- Opening a profession window exposes every expansion variant with its own
    -- variant skillLineID; use it to capture exact concentration/spec data.
    ScanOpenProfession(store, key, charName, now, opts.skipRecipes == true)
end

function Professions:GetVersionsWithData(profId, kind)
    local store = EnsureStore()
    local versions = {}
    if not store then
        return versions
    end
    local source
    if kind == "recipes" then
        source = store.recipes
    elseif kind == "concentration" then
        source = store.concentration
    elseif kind == "configs" then
        source = store.configs
    elseif kind == "tools" then
        source = store.tools
    else
        source = store.skills
    end
    local data = source and source[profId]
    local seen = {}
    if type(data) == "table" then
        for version, entries in pairs(data) do
            if type(entries) == "table" and next(entries) ~= nil then
                local key = self:NormalizeVersion(version)
                if not seen[key] then
                    seen[key] = true
                    versions[#versions + 1] = key
                end
            end
        end
    end
    table.sort(versions, function(a, b)
        local expA = EXPANSION_BY_KEY[a]
        local expB = EXPANSION_BY_KEY[b]
        local levelA = expA and expA.level or 0
        local levelB = expB and expB.level or 0
        return levelA > levelB
    end)
    if #versions == 0 then
        versions[1] = CurrentGameExpansionKey()
    end
    return versions
end

function Professions:GetCurrentProfessionVersion(profId)
    return CurrentGameExpansionKey()
end

function Professions:SetSelectedProfession(profId)
    if not DEF_BY_ID[profId] then
        return false
    end
    if ns.ProfessionsUI then
        ns.ProfessionsUI.selected = profId
    end
    return true
end

function Professions:GetProfessionIcon(profId)
    local store = EnsureStore()
    if store and type(store.icons) == "table" then
        local scanned = store.icons[profId]
        if scanned ~= nil and scanned ~= false and scanned ~= "" then
            return scanned
        end
    end
    local data = ns.UI and ns.UI.Data
    if data and type(data.ProfessionIcon) == "function" then
        return data.ProfessionIcon(profId)
    end
    return nil
end

local function CopyBucketEntries(bucket)
    local list = {}
    if type(bucket) ~= "table" then
        return list
    end
    for _, entry in pairs(bucket) do
        if type(entry) == "table" then
            list[#list + 1] = ns.CopyTable(entry)
        end
    end
    return list
end

local function SortByCharName(list, valueField)
    table.sort(list, function(a, b)
        if valueField then
            local va = tonumber(a[valueField]) or 0
            local vb = tonumber(b[valueField]) or 0
            if va ~= vb then
                return va > vb
            end
        end
        local nameA = tostring(a.charName or a.charKey or "")
        local nameB = tostring(b.charName or b.charKey or "")
        return nameA < nameB
    end)
    return list
end

function Professions:GetSkillEntries(profId, version)
    local store = EnsureStore()
    if not store then
        return {}
    end
    local list = CopyBucketEntries(ReadBucket(store.skills, profId, version))
    table.sort(list, function(a, b)
        if (tonumber(a.skill) or 0) ~= (tonumber(b.skill) or 0) then
            return (tonumber(a.skill) or 0) > (tonumber(b.skill) or 0)
        end
        return tostring(a.charName or "") < tostring(b.charName or "")
    end)
    return list
end

function Professions:GetConcentrationEntries(profId, version)
    local store = EnsureStore()
    if not store then
        return {}
    end
    return SortByCharName(CopyBucketEntries(ReadBucket(store.concentration, profId, version)), "amount")
end

function Professions:GetConcentrationEntry(profId, version, charKey)
    local store = EnsureStore()
    if not store or type(charKey) ~= "string" then
        return nil
    end
    local bucket = ReadBucket(store.concentration, profId, version)
    local entry = type(bucket) == "table" and bucket[charKey] or nil
    return type(entry) == "table" and ns.CopyTable(entry) or entry
end

function Professions:GetConfigEntries(profId, version)
    local store = EnsureStore()
    if not store then
        return {}
    end
    return SortByCharName(CopyBucketEntries(ReadBucket(store.configs, profId, version)), "knowledge")
end

function Professions:GetConfigEntry(profId, version, charKey)
    local store = EnsureStore()
    if not store or type(charKey) ~= "string" then
        return nil
    end
    local bucket = ReadBucket(store.configs, profId, version)
    local entry = type(bucket) == "table" and bucket[charKey] or nil
    return type(entry) == "table" and ns.CopyTable(entry) or entry
end

function Professions:GetToolEntries(profId, version)
    local store = EnsureStore()
    if not store then
        return {}
    end
    return SortByCharName(CopyBucketEntries(ReadBucket(store.tools, profId, version)))
end

function Professions:GetToolEntry(profId, version, charKey)
    local store = EnsureStore()
    if not store or type(charKey) ~= "string" then
        return nil
    end
    local bucket = ReadBucket(store.tools, profId, version)
    local entry = type(bucket) == "table" and bucket[charKey] or nil
    return type(entry) == "table" and ns.CopyTable(entry) or entry
end

function Professions:GetRecipeEntries(profId, version)
    local store = EnsureStore()
    if not store then
        return {}
    end
    local bucket = ReadBucket(store.recipes, profId, version)
    if type(bucket) ~= "table" then
        return {}
    end
    return ns.CopyTable(bucket)
end

function Professions:GetRecipeReagents(recipe)
    if type(recipe) ~= "table" then
        return {}
    end
    local parsed = ParseRecipeReagents(recipe.reagents)
    local result = {}
    for _, reagent in ipairs(parsed) do
        local info = ReadItemInfo(reagent.itemID)
        result[#result + 1] = {
            itemID = reagent.itemID,
            quantity = reagent.quantity,
            name = info.name or ("#" .. tostring(reagent.itemID)),
            icon = info.icon,
        }
    end
    return result
end

local function BuildRecipeCatalog(store)
    if recipeCatalogCache and recipeCatalogCache.store == store then
        return recipeCatalogCache.groups
    end
    local groupsByKey = {}
    local order = {}
    for profId, versions in pairs(store.recipes or {}) do
        if type(versions) == "table" then
            local professionName = Professions:GetProfessionName(profId)
            for versionKey, entries in pairs(versions) do
                if type(entries) == "table" then
                    local version = Professions:NormalizeVersion(versionKey)
                    for _, entry in ipairs(entries) do
                        if type(entry) == "table" then
                            local recipeID = ReadNumber(entry.recipeID or entry.id)
                            local recipeName = ReadText(entry.name)
                            if recipeName or recipeID then
                                local key = tostring(profId) .. ":" .. version .. ":"
                                    .. tostring(recipeID or recipeName)
                                local group = groupsByKey[key]
                                if not group then
                                    local icon = ReadNumber(entry.icon)
                                    local itemID = ReadNumber(entry.itemID)
                                    group = {
                                        _key = key,
                                        kind = "recipe",
                                        key = "recipe:" .. key,
                                        profId = profId,
                                        profession = professionName,
                                        version = version,
                                        recipeID = recipeID and math.floor(recipeID) or nil,
                                        name = recipeName or ("#" .. tostring(recipeID or "?")),
                                        icon = icon and math.floor(icon) or nil,
                                        itemID = itemID and math.floor(itemID) or nil,
                                        reagents = ReadText(entry.reagents),
                                        learned = 0,
                                        chars = {},
                                        _seen = {},
                                    }
                                    groupsByKey[key] = group
                                    order[#order + 1] = group
                                else
                                    if not group.icon then
                                        local icon = ReadNumber(entry.icon)
                                        if icon and icon > 0 then
                                            group.icon = math.floor(icon)
                                        end
                                    end
                                    if not group.itemID then
                                        local itemID = ReadNumber(entry.itemID)
                                        if itemID and itemID > 0 then
                                            group.itemID = math.floor(itemID)
                                        end
                                    end
                                    if not group.reagents then
                                        group.reagents = ReadText(entry.reagents)
                                    end
                                    if not group.recipeID and recipeID and recipeID > 0 then
                                        group.recipeID = math.floor(recipeID)
                                    end
                                end
                                if entry.learned == true then
                                    local charKey = ReadText(entry.charKey)
                                    if not charKey then
                                        charKey = ReadText(entry.charName) or "unknown"
                                    end
                                    if not group._seen[charKey] then
                                        group._seen[charKey] = true
                                        local char = ns.db and ns.db.characters
                                            and ns.db.characters[charKey] or nil
                                        local charName = ReadText(entry.charName)
                                            or (type(char) == "table" and ReadText(char.name))
                                            or charKey:match("^([^%-]+)")
                                            or charKey
                                        local charRealm = type(char) == "table"
                                            and ReadText(char.realm) or nil
                                        group.chars[#group.chars + 1] = {
                                            charKey = charKey,
                                            charName = charName,
                                            charRealm = charRealm,
                                        }
                                        group.learned = group.learned + 1
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    local catalog = {}
    for _, group in ipairs(order) do
        if group.learned > 0 then
            table.sort(group.chars, function(a, b)
                return string.lower(tostring(a.charName or a.charKey or ""))
                    < string.lower(tostring(b.charName or b.charKey or ""))
            end)
            group._seen = nil
            group._key = nil
            catalog[#catalog + 1] = group
        end
    end
    table.sort(catalog, function(a, b)
        if a.learned ~= b.learned then
            return a.learned > b.learned
        end
        local nameA, nameB = string.lower(tostring(a.name or "")), string.lower(tostring(b.name or ""))
        if nameA ~= nameB then
            return nameA < nameB
        end
        return tostring(a.profession or "") < tostring(b.profession or "")
    end)
    recipeCatalogCache = { store = store, groups = catalog }
    return catalog
end

function Professions:SearchRecipes(text, opts)
    local store = EnsureStore()
    if not store then
        return {}
    end
    local rawQuery = type(text) == "string" and text or ""
    local query = string.lower((rawQuery:gsub("^%s+", ""):gsub("%s+$", "")))
    if query == "" then
        return {}
    end
    opts = type(opts) == "table" and opts or {}
    local limit = tonumber(opts.limit) or 60
    if limit < 1 then
        limit = 1
    elseif limit > 200 then
        limit = 200
    end
    local catalog = BuildRecipeCatalog(store)
    local result = {}
    for _, group in ipairs(catalog) do
        local haystack = string.lower(tostring(group.name or "")) .. " "
            .. tostring(group.recipeID or "") .. " "
            .. string.lower(tostring(group.profession or ""))
        if haystack:find(query, 1, true) then
            local entry = {
                kind = "recipe",
                key = group.key,
                profId = group.profId,
                profession = group.profession,
                version = group.version,
                recipeID = group.recipeID,
                name = group.name,
                icon = group.icon,
                itemID = group.itemID,
                reagents = group.reagents,
                learned = #(group.chars or {}),
                chars = {},
            }
            for _, char in ipairs(group.chars or {}) do
                entry.chars[#entry.chars + 1] = {
                    charKey = char.charKey,
                    charName = char.charName,
                    charRealm = char.charRealm,
                }
            end
            result[#result + 1] = entry
            if #result >= limit then
                break
            end
        end
    end
    return result
end

function Professions:GetRecipeKnowledge(recipeID)
    local id = ReadNumber(recipeID)
    if not id or id <= 0 then
        return nil
    end
    id = math.floor(id)
    local store = EnsureStore()
    if not store then
        return nil
    end
    if not recipeKnowledgeCache or recipeKnowledgeCache.store ~= store then
        local byRecipe = {}
        for profId, versions in pairs(store.recipes or {}) do
            if type(versions) == "table" then
                local professionName = self:GetProfessionName(profId)
                for _, entries in pairs(versions) do
                    if type(entries) == "table" then
                        for _, entry in ipairs(entries) do
                            if type(entry) == "table" then
                                local entryID = ReadNumber(entry.recipeID or entry.id)
                                if entryID and entryID > 0 then
                                    entryID = math.floor(entryID)
                                    local record = byRecipe[entryID]
                                    if not record then
                                        record = {
                                            recipeID = entryID,
                                            name = ReadText(entry.name) or ("#" .. tostring(entryID)),
                                            profession = professionName,
                                            known = false,
                                            chars = {},
                                            _seen = {},
                                        }
                                        byRecipe[entryID] = record
                                    end
                                    if not record.name or record.name:sub(1, 1) == "#" then
                                        local name = ReadText(entry.name)
                                        if name then
                                            record.name = name
                                        end
                                    end
                                    if entry.learned == true then
                                        record.known = true
                                        local charKey = ReadText(entry.charKey)
                                        if not charKey then
                                            charKey = ReadText(entry.charName) or "unknown"
                                        end
                                        if not record._seen[charKey] then
                                            record._seen[charKey] = true
                                            local char = ns.db and ns.db.characters
                                                and ns.db.characters[charKey] or nil
                                            local charName = ReadText(entry.charName)
                                                or (type(char) == "table" and ReadText(char.name))
                                                or charKey:match("^([^%-]+)")
                                                or charKey
                                            local charRealm = type(char) == "table"
                                                and ReadText(char.realm) or nil
                                            record.chars[#record.chars + 1] = {
                                                charKey = charKey,
                                                charName = charName,
                                                charRealm = charRealm,
                                            }
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        for _, record in pairs(byRecipe) do
            table.sort(record.chars, function(a, b)
                return string.lower(tostring(a.charName or a.charKey or ""))
                    < string.lower(tostring(b.charName or b.charKey or ""))
            end)
            record._seen = nil
        end
        recipeKnowledgeCache = { store = store, byRecipe = byRecipe }
    end
    local record = recipeKnowledgeCache.byRecipe[id]
    if not record then
        return nil
    end
    local chars = {}
    for _, char in ipairs(record.chars) do
        chars[#chars + 1] = {
            charKey = char.charKey,
            charName = char.charName,
            charRealm = char.charRealm,
        }
    end
    return {
        recipeID = record.recipeID,
        name = record.name,
        profession = record.profession,
        known = record.known == true,
        chars = chars,
    }
end

function Professions:GetRecipeUses(itemID)
    local id = ReadNumber(itemID)
    if not id or id <= 0 then
        return {}
    end
    id = math.floor(id)
    local store = EnsureStore()
    if not store then
        return {}
    end
    if not recipeUseCache or recipeUseCache.store ~= store then
        local byItem = {}
        for profId, versions in pairs(store.recipes or {}) do
            if type(versions) == "table" then
                local professionName = self:GetProfessionName(profId)
                for versionKey, entries in pairs(versions) do
                    if type(entries) == "table" then
                        local version = self:NormalizeVersion(versionKey)
                        for _, entry in ipairs(entries) do
                            if type(entry) == "table" and entry.learned then
                                local outID = ReadNumber(entry.itemID)
                                local recipeID = ReadNumber(entry.recipeID or entry.id)
                                local recipeName = ReadText(entry.name)
                                if outID and outID > 0 and recipeID and recipeID > 0 and recipeName then
                                    outID = math.floor(outID)
                                    recipeID = math.floor(recipeID)
                                    local list = byItem[outID]
                                    if not list then
                                        list = {}
                                        byItem[outID] = list
                                    end
                                    local key = tostring(profId) .. ":" .. version .. ":" .. tostring(recipeID)
                                    local group
                                    for _, candidate in ipairs(list) do
                                        if candidate._key == key then
                                            group = candidate
                                            break
                                        end
                                    end
                                    if not group then
                                        group = {
                                            _key = key,
                                            profId = profId,
                                            profession = professionName,
                                            version = version,
                                            recipeID = recipeID,
                                            name = recipeName,
                                            chars = {},
                                            _seen = {},
                                        }
                                        list[#list + 1] = group
                                    end
                                    local charKey = ReadText(entry.charKey)
                                    if charKey and not group._seen[charKey] then
                                        group._seen[charKey] = true
                                        local char = ns.db and ns.db.characters and ns.db.characters[charKey]
                                        local charName = ReadText(entry.charName)
                                            or (type(char) == "table" and ReadText(char.name))
                                            or charKey:match("^([^%-]+)")
                                            or charKey
                                        local charRealm = type(char) == "table" and ReadText(char.realm) or nil
                                        group.chars[#group.chars + 1] = {
                                            charKey = charKey,
                                            charName = charName,
                                            charRealm = charRealm,
                                        }
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        for _, list in pairs(byItem) do
            table.sort(list, function(a, b)
                if a.profession ~= b.profession then
                    return tostring(a.profession) < tostring(b.profession)
                end
                if a.name ~= b.name then
                    return tostring(a.name) < tostring(b.name)
                end
                return tostring(a.recipeID) < tostring(b.recipeID)
            end)
            for _, group in ipairs(list) do
                table.sort(group.chars, function(a, b)
                    return tostring(a.charName or a.charKey or "") < tostring(b.charName or b.charKey or "")
                end)
                group._key = nil
                group._seen = nil
            end
        end
        recipeUseCache = { store = store, byItem = byItem }
    end
    local source = recipeUseCache.byItem[id]
    if type(source) ~= "table" then
        return {}
    end
    local result = {}
    for _, group in ipairs(source) do
        local chars = {}
        for _, char in ipairs(group.chars) do
            chars[#chars + 1] = {
                charKey = char.charKey,
                charName = char.charName,
                charRealm = char.charRealm,
            }
        end
        result[#result + 1] = {
            profId = group.profId,
            profession = group.profession,
            version = group.version,
            recipeID = group.recipeID,
            name = group.name,
            chars = chars,
        }
    end
    return result
end

function Professions:GetRecords(profId, limit)
    local store = EnsureStore()
    local list = {}
    if not store then
        return list
    end
    for _, record in ipairs(store.records[profId] or {}) do
        list[#list + 1] = ns.CopyTable(record)
    end
    local max = tonumber(limit) or 150
    while #list > max do
        table.remove(list)
    end
    return list
end

function Professions:AddRecord(profId, record)
    local store = EnsureStore()
    if not store then
        return false
    end
    store.records[profId] = store.records[profId] or {}
    table.insert(store.records[profId], 1, record)
    while #store.records[profId] > 150 do
        table.remove(store.records[profId])
    end
    return true
end

function Professions:RegisterRecipeScan(profId, charKey, version, recipes)
    local store = EnsureStore()
    if not store then
        return false
    end
    local list = {}
    for _, recipe in ipairs(recipes or {}) do
        if type(recipe) == "table" then
            if charKey and recipe.charKey == nil then
                recipe.charKey = charKey
            end
            list[#list + 1] = recipe
        end
    end
    return StoreRecipeEntries(store, profId, version, charKey, list)
end

WarbandMateAPI:RegisterService("professions", 1, Professions)

-- Shared profession hub UI ---------------------------------------------------
local CRAFT_DEFS = {}
for _, def in ipairs(DEFS) do
    if not COMPANION_PROFESSIONS[def.id] then
        CRAFT_DEFS[#CRAFT_DEFS + 1] = def
    end
end

local LEFT_WIDTH = 220
local RIGHT_X = 244
local RIGHT_WIDTH = 704
local LIST_WIDTH = 680
local EXPANSION_CARD_WIDTH = 196
local EXPANSION_CARD_HEIGHT = 54
local EXPANSION_ROW_HEIGHT = 58
local EXPANSION_ART_WIDTH = 112
local CHARACTER_DROPDOWN_WIDTH = 170
local DETAIL_RIGHT_X = 324
local DETAIL_RIGHT_WIDTH = 624
local DETAIL_ROW_WIDTH = 600

local ProfessionsUI = {
    selected = CRAFT_DEFS[1] and CRAFT_DEFS[1].id or "blacksmithing",
    expansion = nil,
    character = "",
}
ns.ProfessionsUI = ProfessionsUI

function ProfessionsUI:Select(profId)
    if not DEF_BY_ID[profId] then
        return false
    end
    self.selected = profId
    return true
end

function ProfessionsUI:GetExpansion()
    local service = ns.Professions
    local key = self.expansion
    if not key or not service or not service:GetExpansionDef(key) then
        key = service and service:GetCurrentExpansionKey() or DEFAULT_EXPANSION_KEY
        self.expansion = key
    end
    return key
end

function ProfessionsUI:SetExpansion(key)
    local service = ns.Professions
    local exp = service and service:GetExpansionDef(key) or nil
    if not exp then
        return false
    end
    self.expansion = exp.key
    return true
end

function ProfessionsUI:GetCharacter()
    return self.character or ""
end

function ProfessionsUI:SetCharacter(key)
    self.character = type(key) == "string" and key or ""
    return true
end

local function IsGatheringProfession(profId)
    return GATHERING_PROFESSIONS[profId] == true
end

local function SupportsConcentration(profId)
    return not GATHERING_PROFESSIONS[profId]
end

local function FindRosterCharacter(charKey)
    local db = ns.db
    local chars = type(db) == "table" and type(db.characters) == "table" and db.characters or nil
    return charKey and chars and chars[charKey] or nil
end

local function FormatRecordStamp(record)
    local at = tonumber(record and record.at) or 0
    if at <= 0 then
        return ""
    end
    if type(date) == "function" then
        local ok, text = pcall(date, "%m-%d %H:%M", at)
        if ok and type(text) == "string" then
            return text
        end
    end
    return ns.UI and type(ns.UI.FormatDateTime) == "function" and ns.UI:FormatDateTime(at) or ""
end

local function FormatDuration(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    local parts = {}
    if days > 0 then
        parts[#parts + 1] = string.format(ns.T("%dd", "%d天"), days)
    end
    if hours > 0 then
        parts[#parts + 1] = string.format(ns.T("%dh", "%d小时"), hours)
    end
    if #parts == 0 or (#parts < 2 and minutes > 0) then
        parts[#parts + 1] = string.format(ns.T("%dm", "%d分钟"), minutes)
    end
    return table.concat(parts, " ")
end

local function FormatRecordLine(record)
    local service = ns.Professions
    local versionLabel = service and type(service.GetVersionLabel) == "function"
        and service:GetVersionLabel(record.version) or tostring(record.version or "")
    if record.kind == "recipes" then
        return string.format(ns.T("%s recipes %d (learned %d)", "%s 配方 %d（已学 %d）"),
            versionLabel, tonumber(record.recipeCount) or 0, tonumber(record.learnedCount) or 0)
    end
    local delta = tonumber(record.delta) or 0
    if delta > 0 then
        return string.format(ns.T("%s skill %d/%d (+%d)", "%s 熟练度 %d/%d（+%d）"),
            versionLabel, tonumber(record.skill) or 0, tonumber(record.maxSkill) or 0, delta)
    end
    return string.format(ns.T("%s skill %d/%d", "%s 熟练度 %d/%d"),
        versionLabel, tonumber(record.skill) or 0, tonumber(record.maxSkill) or 0)
end

local function AllProfessionDefs()
    return DEFS
end

local function ExpansionArtSpec(exp)
    local UI = ns.UI
    local Data = UI and UI.Data
    if not Data or not exp then
        return nil
    end
    local level = tonumber(exp.level or exp.tier)
    if level then
        if type(Data.ExpansionArt) == "function" then
            local ok, icon = pcall(Data.ExpansionArt, level)
            if ok and icon then
                return icon
            end
        end
        if type(Data.ExpansionIcon) == "function" then
            local ok, icon = pcall(Data.ExpansionIcon, level)
            if ok and icon then
                return icon
            end
        end
    end
    return nil
end

local function GetKnownCharacters()
    local seen, list = {}, {}
    local function add(key, charName, realm)
        if type(key) ~= "string" or key == "" or seen[key] then
            return
        end
        seen[key] = true
        list[#list + 1] = { key = key, name = charName, realm = realm }
    end
    local db = ns.db
    if type(db) == "table" and type(db.characters) == "table" then
        for key, char in pairs(db.characters) do
            if type(key) == "string" then
                local charName = type(char) == "table" and char.name or nil
                local realm = type(char) == "table" and char.realm or nil
                add(key, charName, realm)
            end
        end
    end
    local store = EnsureStore()
    if store then
        local function addFromMap(map)
            for _, profData in pairs(type(map) == "table" and map or {}) do
                if type(profData) == "table" then
                    for _, bucket in pairs(profData) do
                        if type(bucket) == "table" then
                            for key, entry in pairs(bucket) do
                                if type(entry) == "table" and type(key) == "string" then
                                    add(key, entry.charName, nil)
                                end
                            end
                        end
                    end
                end
            end
        end
        addFromMap(store.skills)
        addFromMap(store.concentration)
        addFromMap(store.configs)
        addFromMap(store.tools)
    end
    table.sort(list, function(a, b)
        local nameA = string.lower(a.name or a.key)
        local nameB = string.lower(b.name or b.key)
        if nameA ~= nameB then
            return nameA < nameB
        end
        return a.key < b.key
    end)
    return list
end

local function CharacterLabelByKey(key, characters)
    if key == nil or key == "" then
        return ns.T("All characters", "全部角色")
    end
    for _, item in ipairs(characters or GetKnownCharacters()) do
        if item.key == key then
            return item.name and item.name ~= "" and item.name or item.key
        end
    end
    return key
end

local function FilterByCharacter(entries, charFilter)
    if not charFilter or charFilter == "" then
        return entries
    end
    local filtered = {}
    for _, entry in ipairs(entries or {}) do
        if type(entry) == "table" then
            local key = entry.charKey
            if key == charFilter or (key == nil and entry.charName == charFilter) then
                filtered[#filtered + 1] = entry
            end
        end
    end
    return filtered
end

local function FilterTaggedByCharacter(entries, charFilter)
    if not charFilter or charFilter == "" then
        return entries
    end
    local filtered = {}
    for _, entry in ipairs(entries or {}) do
        if type(entry) == "table" then
            if entry.charKey == nil or entry.charKey == charFilter then
                filtered[#filtered + 1] = entry
            end
        end
    end
    return filtered
end

local function FindSkillEntry(entries, charFilter)
    if not charFilter or charFilter == "" then
        return nil
    end
    for _, entry in ipairs(entries or {}) do
        if entry.charKey == charFilter then
            return entry
        end
    end
    return nil
end

local function BuildCharacterRowBinding(entry, opts)
    opts = opts or {}
    if not entry then
        return { name = "", meta = opts.meta or "", rightText = opts.rightText or "" }
    end
    local raw = FindRosterCharacter(entry.charKey)
    local fields = raw or entry
    return {
        name = tostring(entry.charName or entry.name or (raw and raw.name) or entry.charKey or "?"),
        classFile = fields.classFile or entry.classFile,
        classToken = fields.classToken or entry.classToken,
        classID = fields.classID or entry.classID,
        className = fields.className or entry.className,
        class = fields.class or entry.class,
        meta = opts.meta or "",
        rightText = opts.rightText or "",
    }
end

local function ItemDisplayName(item)
    return type(item) == "table" and type(item.name) == "string" and item.name ~= ""
        and item.name or ns.T("Equipped item", "已装备物品")
end

local function SplitToolItems(toolEntry)
    local tools, accessories = {}, {}
    local items = type(toolEntry) == "table" and toolEntry.slots or nil
    if type(items) ~= "table" then
        return tools, accessories
    end
    for _, item in ipairs(items) do
        if type(item) == "table" then
            if item.role == "tool" then
                tools[#tools + 1] = item
            else
                accessories[#accessories + 1] = item
            end
        end
    end
    return tools, accessories
end

local function AppendToolTooltipFields(fields, toolEntry)
    if type(toolEntry) ~= "table" then
        return
    end
    local toolItems, accessoryItems = SplitToolItems(toolEntry)
    if #toolItems == 0 and #accessoryItems == 0 then
        fields[#fields + 1] = {
            label = ns.T("Profession Tools & Accessories", "专业工具与配饰"),
            value = ns.T("None equipped", "未装备"),
        }
        return
    end
    for _, item in ipairs(toolItems) do
        fields[#fields + 1] = { label = ns.T("Tool", "工具"), value = ItemDisplayName(item) }
    end
    for _, item in ipairs(accessoryItems) do
        fields[#fields + 1] = { label = ns.T("Accessory", "配饰"), value = ItemDisplayName(item) }
    end
end

local function BuildCharacterMeta(profId, concentrationEntry, toolEntry, fallback)
    local parts = {}
    if concentrationEntry and SupportsConcentration(profId) then
        parts[#parts + 1] = string.format(ns.T("Concentration %d/%d", "专注值 %d/%d"),
            tonumber(concentrationEntry.amount) or 0, tonumber(concentrationEntry.max) or 0)
    end
    if type(toolEntry) == "table" then
        local tools, accessories = SplitToolItems(toolEntry)
        if #tools > 0 then
            local names = {}
            for _, item in ipairs(tools) do names[#names + 1] = ItemDisplayName(item) end
            parts[#parts + 1] = string.format(ns.T("Tool: %s", "工具：%s"),
                table.concat(names, ns.T(", ", "、")))
        end
        if #accessories > 0 then
            local names = {}
            for _, item in ipairs(accessories) do names[#names + 1] = ItemDisplayName(item) end
            parts[#parts + 1] = string.format(ns.T("Accessories: %s", "配饰：%s"),
                table.concat(names, ns.T(", ", "、")))
        end
    end
    if #parts == 0 then
        return fallback or ""
    end
    return table.concat(parts, " · ")
end

local function BuildToolsDisplayLines(toolEntry)
    if type(toolEntry) ~= "table" then
        return { ns.T("Not scanned yet", "尚未扫描") }
    end
    local tools, accessories = SplitToolItems(toolEntry)
    if #tools == 0 and #accessories == 0 then
        return { ns.T("No profession tools or accessories equipped", "未装备专业工具与配饰") }
    end
    local lines = {}
    for _, item in ipairs(tools) do
        lines[#lines + 1] = string.format(ns.T("%s: %s", "%s：%s"), ns.T("Tool", "工具"), ItemDisplayName(item))
    end
    for _, item in ipairs(accessories) do
        lines[#lines + 1] = string.format(ns.T("%s: %s", "%s：%s"), ns.T("Accessory", "配饰"), ItemDisplayName(item))
    end
    return lines
end

local function ConcentrationRefillText(entry)
    if type(entry) ~= "table" then
        return ns.T("Not scanned yet", "尚未扫描")
    end
    local amount = tonumber(entry.amount) or 0
    local maxAmount = tonumber(entry.max) or 0
    local remaining = math.max(0, maxAmount - amount)
    local stamp = FormatRecordStamp(entry)
    if remaining <= 0 then
        if stamp ~= "" then
            return string.format(ns.T("Full · scanned %s", "已回满 · 扫描于 %s"), stamp)
        end
        return ns.T("Full", "已回满")
    end
    local eta = FormatDuration(remaining * 6 * 60)
    if stamp ~= "" then
        return string.format(ns.T("Full in %s · scanned %s", "%s 后回满 · 扫描于 %s"), eta, stamp)
    end
    return string.format(ns.T("Full in %s", "%s 后回满"), eta)
end

local function RecipeEntryKey(recipe)
    if type(recipe) ~= "table" then
        return nil
    end
    local id = tonumber(recipe.recipeID or recipe.id)
    if id and id > 0 then
        return id
    end
    local name = recipe.name
    if type(name) == "string" and name ~= "" then
        return name
    end
    return nil
end

local function BuildRecipeCharacterEntries(recipeEntries, charFilter)
    local groups, order = {}, {}
    for _, recipe in ipairs(recipeEntries or {}) do
        if type(recipe) == "table" then
            local key = recipe.charKey or recipe.charName
            if key then
                local group = groups[key]
                if not group then
                    group = {
                        key = key,
                        charKey = recipe.charKey or key,
                        charName = recipe.charName or key,
                        learned = 0,
                        total = 0,
                    }
                    groups[key] = group
                    order[#order + 1] = group
                end
                group.total = group.total + 1
                if recipe.learned then
                    group.learned = group.learned + 1
                end
            end
        end
    end
    local result = {}
    for _, group in ipairs(order) do
        local matches = not charFilter or charFilter == ""
            or group.charKey == charFilter or group.charName == charFilter
        if matches then
            result[#result + 1] = group
        end
    end
    table.sort(result, function(a, b)
        local learnedA, learnedB = tonumber(a.learned) or 0, tonumber(b.learned) or 0
        if learnedA ~= learnedB then
            return learnedA > learnedB
        end
        local totalA, totalB = tonumber(a.total) or 0, tonumber(b.total) or 0
        if totalA ~= totalB then
            return totalA > totalB
        end
        return tostring(a.charName or a.charKey or "") < tostring(b.charName or b.charKey or "")
    end)
    return result
end

local function MakeExpansionEntry(exp, stats, selectedKey)
    return {
        value = exp.key,
        text = ns.T(exp.en, exp.zh),
        ordinal = tostring(exp.level),
        icon = ExpansionArtSpec(exp),
        selected = exp.key == selectedKey,
        stats = stats or {},
    }
end

local function CreateExpansionRail(parent, state, listName)
    local UI = ns.UI
    local title = UI:CreateLabel(parent, {
        kind = "muted",
        text = ns.T("Expansions", "资料片"),
        x = 0,
        y = -2,
        width = EXPANSION_CARD_WIDTH,
        wrap = false,
    })
    local railPanel = UI:CreatePanel(parent, {
        variant = "transparent",
        width = LEFT_WIDTH,
        anchor = {
            { "TOPLEFT", parent, "TOPLEFT", 0, -24 },
            { "BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0 },
        },
    })
    local list = UI:CreateList(railPanel, {
        rowHeight = EXPANSION_ROW_HEIGHT,
        rowWidth = EXPANSION_CARD_WIDTH,
        rightInset = 24,
        rowBackground = false,
        name = listName or "professionExpansionList",
        onSelect = function(entry)
            if not entry then
                return
            end
            if ProfessionsUI:SetExpansion(entry.value) then
                if state.Refresh then
                    state.Refresh()
                end
            end
        end,
        onBind = function(row, entry)
            if not row.card then
                row.card = UI:CreateArtworkCard(row, {
                    width = EXPANSION_CARD_WIDTH,
                    height = EXPANSION_CARD_HEIGHT,
                    x = 0,
                    y = -2,
                    artPoint = "RIGHT",
                    artWidth = EXPANSION_ART_WIDTH,
                    titleX = 12,
                    rightPadding = 10,
                    metaWidth = 24,
                    metaGap = 4,
                })
                row:HookScript("OnEnter", function(activeRow)
                    if activeRow.entry and activeRow.entry.selected then
                        activeRow.card:SetState("selected")
                    else
                        activeRow.card:SetState("hover")
                    end
                end)
                row:HookScript("OnLeave", function(activeRow)
                    if activeRow.entry and activeRow.entry.selected then
                        activeRow.card:SetState("selected")
                    else
                        activeRow.card:SetState("normal")
                    end
                end)
                UI:AttachTooltip(row.card, function()
                    local active = row.entry
                    if not active then
                        return nil
                    end
                    local stats = active.stats or {}
                    local fields = {
                        { label = ns.T("Characters", "角色"), value = tostring(stats.characters or 0) },
                    }
                    if stats.professions then
                        fields[#fields + 1] = {
                            label = ns.T("Professions", "专业"),
                            value = tostring(stats.professions),
                        }
                    end
                    fields[#fields + 1] = {
                        label = ns.T("Recipes", "配方"),
                        value = tostring(stats.recipes or 0),
                    }
                    return {
                        title = active.text,
                        description = ns.T("Profession data recorded in this expansion.",
                            "该资料片中已记录的专业数据。"),
                        fields = fields,
                        width = 240,
                    }
                end)
            end
            row.entry = entry
            row.card:SetArtwork(entry and entry.icon or nil)
            row.card:SetContent(entry and entry.text or "", entry and entry.ordinal or "")
            row.card:SetState(entry and entry.selected and "selected" or "normal")
        end,
    })
    state.expansionTitle = title
    state.expansionRail = railPanel
    state.expansionList = list
    return list
end

local function CreateCharacterDropdown(parent, state, refreshCallback)
    local UI = ns.UI
    local dropdown
    dropdown = UI:CreateDropdown(parent, {
        width = CHARACTER_DROPDOWN_WIDTH,
        height = 24,
        maxHeight = 240,
        point = "TOPRIGHT",
        relativePoint = "TOPRIGHT",
        x = 0,
        y = 0,
        items = function()
            local selectedKey = ProfessionsUI:GetCharacter()
            local items = {
                {
                    value = "",
                    text = ns.T("All characters", "全部角色"),
                    selected = selectedKey == "",
                },
            }
            for _, item in ipairs(GetKnownCharacters()) do
                items[#items + 1] = {
                    value = item.key,
                    text = item.name and item.name ~= "" and item.name or item.key,
                    selected = selectedKey == item.key,
                }
            end
            return items
        end,
        onChange = function(value)
            ProfessionsUI:SetCharacter(value or "")
            if refreshCallback then
                refreshCallback()
            end
        end,
    })
    state.characterDropdown = dropdown
    return dropdown
end

local function SyncCharacterDropdown(state, charFilter)
    if state.characterDropdown then
        local characters = GetKnownCharacters()
        state.characterDropdown:SetValue(charFilter, CharacterLabelByKey(charFilter, characters), false)
    end
end

local function ApplyExpansionEntries(state, entries, selectedIndex)
    state.expansionList:SetData(entries)
    if selectedIndex and type(state.expansionList.Select) == "function" then
        pcall(state.expansionList.Select, state.expansionList, selectedIndex)
    end
end

-- Profession overview page ---------------------------------------------------
local function ProfessionOverviewSummary(service, profId, expKey, charFilter)
    local seen = {}
    local characterCount = 0
    for _, entry in ipairs(service:GetSkillEntries(profId, expKey) or {}) do
        local key = entry.charKey or entry.charName or entry.name
        if key and not seen[key] and (not charFilter or charFilter == "" or key == charFilter) then
            seen[key] = true
            characterCount = characterCount + 1
        end
    end
    local recipeCount = 0
    for _, recipe in ipairs(service:GetRecipeEntries(profId, expKey) or {}) do
        if not charFilter or charFilter == "" or recipe.charKey == nil or recipe.charKey == charFilter then
            recipeCount = recipeCount + 1
        end
    end
    return characterCount, recipeCount
end

local function BuildOverviewExpansionEntries(service, selectedKey)
    local entries = {}
    local selectedIndex
    for _, exp in ipairs(EXPANSIONS) do
        local seen = {}
        local characterCount = 0
        local professionCount = 0
        local recipeCount = 0
        for _, def in ipairs(AllProfessionDefs()) do
            local skills = service:GetSkillEntries(def.id, exp.key) or {}
            if #skills > 0 then
                professionCount = professionCount + 1
            end
            for _, entry in ipairs(skills) do
                local key = entry.charKey or entry.charName
                if key and not seen[key] then
                    seen[key] = true
                    characterCount = characterCount + 1
                end
            end
            for _ in ipairs(service:GetRecipeEntries(def.id, exp.key) or {}) do
                recipeCount = recipeCount + 1
            end
        end
        local entry = MakeExpansionEntry(exp, {
            characters = characterCount,
            professions = professionCount,
            recipes = recipeCount,
        }, selectedKey)
        entries[#entries + 1] = entry
        if entry.selected then
            selectedIndex = #entries
        end
    end
    return entries, selectedIndex
end

local function OpenProfessionTab(def)
    if not def then
        return
    end
    local UI = ns.UI
    local service = ns.Professions
    if service and type(service.SetSelectedProfession) == "function" then
        service:SetSelectedProfession(def.id)
    end
    if UI and type(UI.OpenTab) == "function" then
        UI:OpenTab(def.id)
    end
    if UI and type(UI.RequestRefresh) == "function" then
        UI:RequestRefresh()
    end
end

local function BuildProfessionsOverview()
    local state = {
        cards = {},
        built = false,
    }
    local view = {
        id = "professions.overview",
        title = ns.T("Overview", "总览"),
        keywords = {
            "professions", "overview", "crafting", "recipes", "specializations",
            "concentration", "tools", "专业", "总览", "制造", "配方",
            "专注值", "专业配置", "专业工具", "钓鱼", "烹饪", "考古学",
        },
        create = function(panel, ctx)
            local UI = ns.UI
            local service = ns.Professions
            local module = ctx and ctx.module or nil

            state.panel = panel
            state.module = module
            state.cards = {}
            state.defs = AllProfessionDefs()
            state.mode = "overview"
            state.built = false
            state.expansionList = nil
            state.characterDropdown = nil
            panel.professionsOverviewState = state

            local function EnsureBuilt()
                if state.built then
                    return
                end
                state.built = true
                CreateExpansionRail(panel, state, "professions.overview.expansions")

                local right = UI:CreatePanel(panel, {
                    variant = "transparent",
                    width = RIGHT_WIDTH,
                    anchor = {
                        { "TOPLEFT", panel, "TOPLEFT", RIGHT_X, 0 },
                        { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0 },
                    },
                })
                state.rightPanel = right

                state.headerTitle = UI:CreateLabel(right, {
                    kind = "sectionTitle",
                    text = ns.T("Profession Overview", "专业总览"),
                    x = 0,
                    y = -6,
                    width = 240,
                    wrap = false,
                })
                state.summary = UI:CreateLabel(right, {
                    kind = "secondary",
                    color = "muted",
                    text = "",
                    point = "TOPRIGHT",
                    relativePoint = "TOPRIGHT",
                    x = -(CHARACTER_DROPDOWN_WIDTH + 10),
                    y = -6,
                    width = 290,
                    align = "right",
                    wrap = false,
                })
                CreateCharacterDropdown(right, state, function()
                    if state.Refresh then
                        state.Refresh()
                    end
                end)

                local grid = UI:CreatePanel(right, {
                    width = RIGHT_WIDTH,
                    variant = "transparent",
                    anchor = {
                        { "TOPLEFT", right, "TOPLEFT", 0, -34 },
                        { "BOTTOMRIGHT", right, "BOTTOMRIGHT", 0, 0 },
                    },
                })
                state.grid = grid

                local cardWidth, cardHeight, gapX, gapY = 226, 78, 12, 8
                for index, def in ipairs(state.defs) do
                    local column = (index - 1) % 3
                    local gridRow = math.floor((index - 1) / 3)
                    local live = { count = 0, recipes = 0 }
                    local displayName = ns.T(def.en, def.zh)
                    local isCompanion = COMPANION_PROFESSIONS[def.id] == true
                    local card = UI:CreateCard(grid, {
                        width = cardWidth,
                        height = cardHeight,
                        x = column * (cardWidth + gapX),
                        y = -gridRow * (cardHeight + gapY),
                        tooltip = function()
                            local fields = {
                                { label = ns.T("Characters", "角色"), value = tostring(live.count or 0) },
                                { label = ns.T("Recipes", "配方"), value = tostring(live.recipes or 0) },
                            }
                            return {
                                title = displayName,
                                description = isCompanion
                                    and ns.T("Click to open the companion profession page.",
                                        "点击打开该附属专业页面。")
                                    or ns.T("Click to open this profession page.",
                                        "点击打开该专业页面。"),
                                fields = fields,
                                width = 250,
                            }
                        end,
                        onClick = function()
                            OpenProfessionTab(def)
                        end,
                    })
                    local cardIconSize = 20
                    local cardWatermarkSize = math.floor(cardIconSize * 2.5)
                    local iconSpec = service:GetProfessionIcon(def.id)
                    local watermark = UI:CreateCardWatermark(card, {
                        size = cardWatermarkSize,
                        point = "TOPRIGHT",
                        relativePoint = "TOPRIGHT",
                        x = 0,
                        y = 0,
                        icon = iconSpec,
                    })
                    local cardIcon = UI:CreateIcon(card, {
                        size = cardIconSize,
                        point = "TOPLEFT",
                        relativePoint = "TOPLEFT",
                        x = 10,
                        y = -9,
                        icon = iconSpec,
                    })
                    local titleLabel = UI:CreateLabel(card, {
                        kind = "bodyStrong",
                        text = displayName,
                        point = "TOPLEFT",
                        relativePoint = "TOPLEFT",
                        x = 38,
                        y = -10,
                        width = 112,
                        wrap = false,
                    })
                    UI:SetTextColor(titleLabel, "text")
                    local countLabel = UI:CreateLabel(card, {
                        kind = "bodyStrong",
                        text = "0",
                        point = "TOPRIGHT",
                        relativePoint = "TOPRIGHT",
                        x = -10,
                        y = -10,
                        width = 66,
                        align = "right",
                        wrap = false,
                    })
                    local metaLabel = UI:CreateLabel(card, {
                        kind = "secondary",
                        color = "muted",
                        text = "",
                        point = "TOPLEFT",
                        relativePoint = "TOPLEFT",
                        x = 10,
                        y = -36,
                        width = 206,
                        wrap = false,
                    })
                    local progressBar = UI:CreateInlineProgress(card, {
                        point = "BOTTOMLEFT",
                        relativePoint = "BOTTOMLEFT",
                        x = 10,
                        y = 4,
                    })
                    progressBar:Hide()
                    state.cards[def.id] = {
                        card = card,
                        icon = cardIcon,
                        watermark = watermark,
                        titleLabel = titleLabel,
                        countLabel = countLabel,
                        metaLabel = metaLabel,
                        progressBar = progressBar,
                        live = live,
                        def = def,
                    }
                end
            end

            local function Refresh()
                EnsureBuilt()
                if type(service.ScanCurrentCharacter) == "function" then
                    pcall(service.ScanCurrentCharacter, service)
                end
                local expKey = ProfessionsUI:GetExpansion()
                local charFilter = ProfessionsUI:GetCharacter()
                state.expansionKey = expKey
                state.charFilter = charFilter
                local entries, selectedIndex = BuildOverviewExpansionEntries(service, expKey)
                ApplyExpansionEntries(state, entries, selectedIndex)
                SyncCharacterDropdown(state, charFilter)

                for _, entry in pairs(state.cards) do
                    local def = entry.def
                    if charFilter ~= "" then
                        local skillEntry = FindSkillEntry(service:GetSkillEntries(def.id, expKey), charFilter)
                        if skillEntry then
                            local skill = tonumber(skillEntry.skill) or 0
                            local maxSkill = tonumber(skillEntry.maxSkill) or 0
                            entry.countLabel:SetText("")
                            entry.countLabel:Hide()
                            entry.metaLabel:SetText(ns.T("Learned", "已学习"))
                            entry.live.count = 1
                            entry.live.recipes = ProfessionOverviewSummary(service, def.id, expKey, charFilter)
                            entry.icon:SetAlpha(1)
                            if entry.progressBar then
                                entry.progressBar:Show()
                                entry.progressBar:SetValue(skill, maxSkill)
                            end
                            if entry.watermark and entry.watermark.SetWatermarkAlpha then
                                entry.watermark:SetWatermarkAlpha(0.24)
                            end
                        else
                            entry.countLabel:SetText("—")
                            entry.countLabel:Show()
                            UI:SetTextColor(entry.countLabel, "muted")
                            entry.metaLabel:SetText(ns.T("Not learned in this expansion", "此资料片未学习"))
                            entry.live.count = 0
                            entry.live.recipes = 0
                            entry.icon:SetAlpha(0.40)
                            if entry.progressBar then
                                entry.progressBar:SetValue(0, 0, "")
                                entry.progressBar:Hide()
                            end
                            if entry.watermark and entry.watermark.SetWatermarkAlpha then
                                entry.watermark:SetWatermarkAlpha(0.10)
                            end
                        end
                    else
                        local count, recipes = ProfessionOverviewSummary(service, def.id, expKey, "")
                        entry.live.count = count
                        entry.live.recipes = recipes
                        entry.countLabel:Show()
                        entry.countLabel:SetText(tostring(count))
                        UI:SetTextColor(entry.countLabel, count > 0 and "accent" or "muted")
                        if entry.progressBar then
                            entry.progressBar:SetValue(0, 0, "")
                            entry.progressBar:Hide()
                        end
                        if entry.icon then
                            entry.icon:SetAlpha(count > 0 and 1 or 0.40)
                        end
                        if entry.watermark and entry.watermark.SetWatermarkAlpha then
                            entry.watermark:SetWatermarkAlpha(count > 0 and 0.24 or 0.10)
                        end
                        if count > 0 then
                            entry.metaLabel:SetText(string.format(
                                ns.T("%d characters · %d recipes", "%d 个角色 · %d 条配方"),
                                count, recipes))
                        else
                            entry.metaLabel:SetText(ns.T("No data yet · click to view", "暂无数据 · 点击查看"))
                        end
                    end
                end
                if state.summary then
                    local expName = service:GetExpansionName(expKey)
                    state.summary:SetText(string.format(
                        ns.T("%s · %d professions · click a card to view", "%s · 共 %d 个专业 · 点击卡片查看"),
                        expName, #state.defs))
                end
            end

            state.Refresh = Refresh
            state.SetExpansion = function(key)
                if ProfessionsUI:SetExpansion(key) then
                    Refresh()
                end
            end
            state.SetCharacter = function(key)
                ProfessionsUI:SetCharacter(key)
                Refresh()
            end
            panel.refresh = function()
                Refresh()
            end
            Refresh()
        end,
        refresh = function(panel)
            if panel and panel.refresh then
                panel.refresh()
            end
        end,
    }
    return view
end

-- Per-profession level-2 overview and level-3 character detail --------------
local function BuildProfessionView(def)
    local state = {
        def = def,
        lists = {},
        built = false,
    }
    local stateRef = state
    local view = {
        id = "professions." .. def.id,
        title = ns.T(def.en, def.zh),
        keywords = {
            "professions", def.id, string.lower(def.en), def.en, def.zh,
            "skills", "recipes", "concentration", "tools", "accessories",
            "熟练度", "配方", "专注值", "专业工具", "专业配饰", "记录",
        },
        create = function(panel, ctx)
            local UI = ns.UI
            local service = ns.Professions
            local st = stateRef
            local isGathering = IsGatheringProfession(def.id)
            local supportsConc = SupportsConcentration(def.id)
            st.panel = panel
            st.ctx = ctx
            st.built = false
            st.lists = {}
            st.skillList = nil
            st.recipeList = nil
            st.detailCharKey = nil
            st.detailHost = nil
            st.overviewHost = nil
            st.expansionList = nil
            st.characterDropdown = nil
            st.detailToolEntry = nil
            st.detailRecipeQuery = ""
            st.detailRecipeKnownOnly = false
            st.detailSelectedRecipeKey = nil
            st.detailMaterialsCard = nil
            st.detailMaterialLines = nil
            st.detailSearchInput = nil
            st.detailKnownCheckbox = nil
            ProfessionsUI:Select(def.id)

            panel.professionsState = st

            local function BuildExpansionEntriesForProfession(serviceObj, selectedKey)
                local entries = {}
                local selectedIndex
                for _, exp in ipairs(EXPANSIONS) do
                    local skills = serviceObj:GetSkillEntries(def.id, exp.key) or {}
                    local seen = {}
                    local characterCount = 0
                    for _, entry in ipairs(skills) do
                        local key = entry.charKey or entry.charName
                        if key and not seen[key] then
                            seen[key] = true
                            characterCount = characterCount + 1
                        end
                    end
                    local recipeCount = 0
                    for _ in ipairs(serviceObj:GetRecipeEntries(def.id, exp.key) or {}) do
                        recipeCount = recipeCount + 1
                    end
                    local entry = MakeExpansionEntry(exp, {
                        characters = characterCount,
                        recipes = recipeCount,
                    }, selectedKey)
                    entries[#entries + 1] = entry
                    if entry.selected then
                        selectedIndex = #entries
                    end
                end
                return entries, selectedIndex
            end

            local function DecorateCharacterEntries(list, concMap, toolMap)
                local out = {}
                for _, entry in ipairs(list or {}) do
                    if type(entry) == "table" then
                        local key = entry.charKey or entry.charName
                        local item = {}
                        for k, v in pairs(entry) do
                            item[k] = v
                        end
                        if key then
                            if supportsConc then
                                item.concentration = concMap[key]
                            end
                            item.tools = toolMap[key]
                        end
                        out[#out + 1] = item
                    end
                end
                return out
            end

            local RefreshDetail

            local function EnsureBuilt()
                if st.built then
                    return
                end
                st.built = true

                local overviewHost = UI:CreatePanel(panel, {
                    variant = "transparent",
                    width = 948,
                    anchor = {
                        { "TOPLEFT", panel, "TOPLEFT", 0, 0 },
                        { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0 },
                    },
                })
                st.overviewHost = overviewHost

                local function railRefresh()
                    local selectedKey = ProfessionsUI:GetExpansion()
                    local entries, selectedIndex = BuildExpansionEntriesForProfession(service, selectedKey)
                    ApplyExpansionEntries(st, entries, selectedIndex)
                end
                st._refreshExpansionRail = railRefresh
                CreateExpansionRail(overviewHost, st, "professions." .. def.id .. ".expansions")

                local right = UI:CreatePanel(overviewHost, {
                    variant = "transparent",
                    width = RIGHT_WIDTH,
                    anchor = {
                        { "TOPLEFT", overviewHost, "TOPLEFT", RIGHT_X, 0 },
                        { "BOTTOMRIGHT", overviewHost, "BOTTOMRIGHT", 0, 0 },
                    },
                })
                st.rightPanel = right

                st.profIcon = UI:CreateIcon(right, {
                    size = 20,
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = 0,
                    y = -4,
                })
                st.profIcon:SetIcon(service:GetProfessionIcon(def.id))
                st.headerTitle = UI:CreateLabel(right, {
                    kind = "sectionTitle",
                    text = ns.T("Character Overview", "角色总览"),
                    x = 26,
                    y = -6,
                    width = 240,
                    wrap = false,
                })
                st.headerMeta = UI:CreateLabel(right, {
                    kind = "secondary",
                    color = "muted",
                    text = "",
                    point = "TOPRIGHT",
                    relativePoint = "TOPRIGHT",
                    x = -(CHARACTER_DROPDOWN_WIDTH + 12),
                    y = -6,
                    width = 350,
                    align = "right",
                    wrap = false,
                })
                CreateCharacterDropdown(right, st, function()
                    if st.Refresh then
                        st.Refresh()
                    end
                end)

                local function AppendToolFields(fields, toolEntry)
                    AppendToolTooltipFields(fields, toolEntry)
                end

                local function BindCharacterRow(row, entry, kind)
                    if not row.characterRow then
                        row.characterRow = UI:CreateCharacterRow(row, {
                            width = LIST_WIDTH,
                            height = 48,
                            x = 0,
                            y = -1,
                            twoLine = true,
                            showLevel = false,
                            showRealm = false,
                            showItemLevel = false,
                            showGold = false,
                            nameWidth = 190,
                            metaWidth = 420,
                            rightWidth = 110,
                            onClick = function()
                                local activeRow = row.characterRow
                                local active = activeRow and activeRow._rowEntry
                                if active and active.charKey then
                                    if st.OpenCharacter then
                                        st.OpenCharacter(active.charKey)
                                    end
                                end
                            end,
                            tooltip = function()
                                local activeRow = row.characterRow
                                local active = activeRow and activeRow._rowEntry
                                if not active then
                                    return nil
                                end
                                local fields = {}
                                if kind == "recipe" then
                                    fields[#fields + 1] = {
                                        label = ns.T("Recipes learned", "已学配方"),
                                        value = string.format("%d/%d",
                                            tonumber(active.learned) or 0, tonumber(active.total) or 0),
                                    }
                                else
                                    fields[#fields + 1] = {
                                        label = ns.T("Skill", "熟练度"),
                                        value = string.format("%d/%d",
                                            tonumber(active.skill) or 0, tonumber(active.maxSkill) or 0),
                                    }
                                end
                                if active.concentration and supportsConc then
                                    fields[#fields + 1] = {
                                        label = ns.T("Concentration", "专注值"),
                                        value = string.format("%d/%d",
                                            tonumber(active.concentration.amount) or 0,
                                            tonumber(active.concentration.max) or 0),
                                    }
                                end
                                if type(active.tools) == "table" then
                                    AppendToolFields(fields, active.tools)
                                end
                                return {
                                    title = tostring(active.charName or active.charKey or "?"),
                                    description = isGathering
                                        and ns.T("Click to open this character's gathering details.",
                                            "点击打开该角色的采集详情。")
                                        or ns.T("Click to open this character's crafting details.",
                                            "点击打开该角色的生产详情。"),
                                    fields = fields,
                                    width = 280,
                                }
                            end,
                        })
                        row.progressBar = UI:CreateInlineProgress(row.characterRow, {
                            variant = kind == "skill" and "skill" or "pill",
                            color = kind == "skill" and "skillProgress" or "accent",
                            barHeight = kind == "skill" and 8 or 4,
                            point = "RIGHT",
                            relativePoint = "RIGHT",
                            x = -8,
                            y = 0,
                        })
                        if row.characterRow.rightLabel and row.characterRow.rightLabel.Hide then
                            row.characterRow.rightLabel:Hide()
                        end
                    end
                    if entry then
                        row.characterRow._rowEntry = entry
                        local raw = FindRosterCharacter(entry.charKey)
                        local fallback = raw and raw.realm or ""
                        local meta = BuildCharacterMeta(def.id, entry.concentration, entry.tools, fallback)
                        local rightText, current, maximum
                        if kind == "recipe" then
                            current = tonumber(entry.learned) or 0
                            maximum = tonumber(entry.total) or 0
                            rightText = string.format("%d/%d", current, maximum)
                        else
                            current = tonumber(entry.skill) or 0
                            maximum = tonumber(entry.maxSkill) or 0
                            rightText = maximum > 0
                                and string.format("%d/%d", current, maximum) or tostring(current)
                        end
                        row.characterRow:SetCharacter(BuildCharacterRowBinding(entry, {
                            meta = meta,
                            rightText = rightText,
                        }))
                        row.progressBar:SetValue(current, maximum, rightText)
                    else
                        row.characterRow._rowEntry = nil
                        row.characterRow:SetCharacter({ name = "", meta = "", rightText = "" })
                        row.progressBar:SetValue(0, 0, "")
                    end
                end

                -- Skill-by-character list -------------------------------------
                local skillBlock = UI:CreatePanel(right, {
                    variant = "transparent",
                    width = RIGHT_WIDTH,
                    height = 196,
                    x = 0,
                    y = -30,
                })
                st.skillBlock = skillBlock
                st.skillBar = UI:CreateSectionBar(skillBlock, {
                    title = ns.T("Skill by Character", "熟练度角色"),
                    stat = "",
                    width = RIGHT_WIDTH,
                    x = 0,
                    y = 0,
                })
                local skillHolder = UI:CreatePanel(skillBlock, {
                    variant = "transparent",
                    width = RIGHT_WIDTH,
                    height = 166,
                    x = 0,
                    y = -30,
                })
                st.skillHolder = skillHolder
                st.skillList = UI:CreateList(skillHolder, {
                    rowHeight = 50,
                    rowWidth = LIST_WIDTH,
                    rightInset = 22,
                    emptyText = ns.T("No skill data for this expansion yet. Log in on characters or open the profession window to scan.",
                        "该资料片暂无熟练度数据。登录角色或打开专业窗口即可扫描。"),
                    emptyX = 6,
                    emptyY = -12,
                    emptyWidth = RIGHT_WIDTH - 24,
                    onBind = function(row, entry)
                        BindCharacterRow(row, entry, "skill")
                    end,
                })
                st.lists.skills = st.skillList

                -- Recipe-by-character list -----------------------------------
                local recipeBlock = UI:CreatePanel(right, {
                    variant = "transparent",
                    width = RIGHT_WIDTH,
                    height = 244,
                    x = 0,
                    y = -234,
                })
                st.recipeBlock = recipeBlock
                st.recipeBar = UI:CreateSectionBar(recipeBlock, {
                    title = ns.T("Recipes by Character", "配方角色"),
                    stat = "",
                    width = RIGHT_WIDTH,
                    x = 0,
                    y = 0,
                })
                local recipeHolder = UI:CreatePanel(recipeBlock, {
                    variant = "transparent",
                    width = RIGHT_WIDTH,
                    height = 214,
                    x = 0,
                    y = -30,
                })
                st.recipeHolder = recipeHolder
                st.recipeList = UI:CreateList(recipeHolder, {
                    rowHeight = 50,
                    rowWidth = LIST_WIDTH,
                    rightInset = 22,
                    emptyText = ns.T("No recipe progress for characters in this expansion yet.",
                        "该资料片暂无角色配方进度记录。"),
                    emptyX = 6,
                    emptyY = -12,
                    emptyWidth = RIGHT_WIDTH - 24,
                    onBind = function(row, entry)
                        BindCharacterRow(row, entry, "recipe")
                    end,
                })
                st.lists.recipes = st.recipeList

                -- Level-3 character detail page ------------------------------
                local detailHost = UI:CreatePanel(panel, {
                    variant = "transparent",
                    width = 948,
                    anchor = {
                        { "TOPLEFT", panel, "TOPLEFT", 0, 0 },
                        { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0 },
                    },
                })
                detailHost:Hide()
                st.detailHost = detailHost

                st.backButton = UI:CreateButton(detailHost, {
                    text = ns.T("Back", "返回"),
                    width = 76,
                    height = 24,
                    x = 0,
                    y = 0,
                    variant = "default",
                    onClick = function()
                        if st.CloseDetail then
                            st.CloseDetail()
                        end
                    end,
                })
                UI:AttachTooltip(st.backButton, function()
                    return {
                        title = ns.T("Back to Character Overview", "返回角色总览"),
                        description = ns.T("Return to the skill and recipe character lists.",
                            "返回到熟练度与配方角色列表。"),
                    }
                end)
                st.detailTitle = UI:CreateLabel(detailHost, {
                    kind = "sectionTitle",
                    text = "",
                    x = 86,
                    y = -4,
                    width = 400,
                    wrap = false,
                })
                st.detailMeta = UI:CreateLabel(detailHost, {
                    kind = "secondary",
                    color = "muted",
                    text = "",
                    point = "TOPRIGHT",
                    relativePoint = "TOPRIGHT",
                    x = 0,
                    y = -6,
                    width = 420,
                    align = "right",
                    wrap = false,
                })

                local detailLeft = UI:CreatePanel(detailHost, {
                    variant = "transparent",
                    width = 300,
                    anchor = {
                        { "TOPLEFT", detailHost, "TOPLEFT", 0, -32 },
                        { "BOTTOMLEFT", detailHost, "BOTTOMLEFT", 0, 0 },
                    },
                })
                st.detailLeft = detailLeft

                st.detailCharRow = UI:CreateCharacterRow(detailLeft, {
                    width = 300,
                    height = 54,
                    x = 0,
                    y = 0,
                    twoLine = true,
                    showLevel = false,
                    showRealm = false,
                    showItemLevel = false,
                    showGold = false,
                    nameWidth = 160,
                    metaWidth = 200,
                    rightWidth = 86,
                })

                local skillCard = UI:CreatePanel(detailLeft, {
                    variant = "card",
                    width = 300,
                    height = 64,
                    x = 0,
                    y = -62,
                })
                st.detailSkillCard = skillCard
                UI:CreateLabel(skillCard, {
                    kind = "secondary",
                    color = "muted",
                    text = ns.T("Skill", "熟练度"),
                    x = 10,
                    y = -10,
                    width = 90,
                    wrap = false,
                })
                st.detailSkillBar = UI:CreateInlineProgress(skillCard, {
                    point = "TOPRIGHT",
                    relativePoint = "TOPRIGHT",
                    x = -10,
                    y = -6,
                })
                st.detailSkillValue = st.detailSkillBar.valueLabel
                st.detailSkillMeta = UI:CreateLabel(skillCard, {
                    kind = "secondary",
                    color = "muted",
                    text = "",
                    x = 10,
                    y = -36,
                    width = 280,
                    wrap = false,
                })

                local toolsY = supportsConc and -206 or -134
                if supportsConc then
                    local concCard = UI:CreatePanel(detailLeft, {
                        variant = "card",
                        width = 300,
                        height = 64,
                        x = 0,
                        y = -134,
                    })
                    st.detailConcCard = concCard
                    UI:CreateLabel(concCard, {
                        kind = "secondary",
                        color = "muted",
                        text = ns.T("Concentration", "专注值"),
                        x = 10,
                        y = -8,
                        width = 150,
                        wrap = false,
                    })
                    st.detailConcValue = UI:CreateLabel(concCard, {
                        kind = "value",
                        text = "",
                        point = "TOPRIGHT",
                        relativePoint = "TOPRIGHT",
                        x = -10,
                        y = -8,
                        width = 120,
                        align = "right",
                        wrap = false,
                    })
                    st.detailConcBar = UI:CreateProgressBar(concCard, {
                        width = 280,
                        height = 6,
                        variant = "pill",
                        color = "accent",
                        x = 10,
                        y = -30,
                    })
                    st.detailConcMeta = UI:CreateLabel(concCard, {
                        kind = "secondary",
                        color = "muted",
                        text = "",
                        x = 10,
                        y = -42,
                        width = 280,
                        wrap = false,
                    })
                end

                local toolsCard = UI:CreatePanel(detailLeft, {
                    variant = "card",
                    width = 300,
                    height = 106,
                    x = 0,
                    y = toolsY,
                })
                st.detailToolsCard = toolsCard
                UI:CreateLabel(toolsCard, {
                    kind = "secondary",
                    color = "muted",
                    text = ns.T("Profession Tools & Accessories", "专业工具与配饰"),
                    x = 10,
                    y = -8,
                    width = 280,
                    wrap = false,
                })
                st.detailToolLines = {}
                for index = 1, 3 do
                    st.detailToolLines[index] = UI:CreateLabel(toolsCard, {
                        kind = "secondary",
                        color = "text",
                        text = "",
                        x = 10,
                        y = -28 - (index - 1) * 22,
                        width = 280,
                        wrap = false,
                    })
                end
                UI:AttachTooltip(toolsCard, function()
                    local fields = {}
                    AppendToolTooltipFields(fields, st.detailToolEntry)
                    local title = ns.T("Profession Tools & Accessories", "专业工具与配饰")
                    return {
                        title = title,
                        description = ns.T("Profession tools and accessories recorded for this character.",
                            "该角色已记录的专业工具与配饰。"),
                        fields = fields,
                        width = 260,
                    }
                end)

                local function UpdateDetailMaterials(recipe)
                    if not st.detailMaterialsCard or not st.detailMaterialLines then
                        return
                    end
                    st.detailSelectedRecipe = type(recipe) == "table" and recipe or nil
                    for _, label in ipairs(st.detailMaterialLines) do
                        label:SetText("")
                    end
                    if type(recipe) ~= "table" then
                        st.detailMaterialLines[1]:SetText(ns.T("Select a recipe to view its reagents.",
                            "选择配方查看所需材料。"))
                        return
                    end
                    local reagents = {}
                    if type(service.GetRecipeReagents) == "function" then
                        local ok, result = pcall(service.GetRecipeReagents, service, recipe)
                        if ok and type(result) == "table" then
                            reagents = result
                        end
                    end
                    if #reagents == 0 then
                        st.detailMaterialLines[1]:SetText(ns.T("No reagent data recorded for this recipe.",
                            "未记录该配方的材料数据。"))
                        return
                    end
                    local limit = #reagents > 5 and 4 or 5
                    for index = 1, limit do
                        local reagent = reagents[index]
                        if reagent then
                            local name = tostring(reagent.name or ("#" .. tostring(reagent.itemID or "?")))
                            local quantity = math.floor(tonumber(reagent.quantity) or 1)
                            st.detailMaterialLines[index]:SetText(string.format("%s ×%d", name, quantity))
                        end
                    end
                    if #reagents > 5 then
                        st.detailMaterialLines[5]:SetText(string.format(ns.T("+%d more", "另有 %d 种"),
                            #reagents - 4))
                    end
                end

                if not isGathering then
                    local materialsCard = UI:CreatePanel(detailLeft, {
                        variant = "card",
                        width = 300,
                        height = 132,
                        x = 0,
                        y = toolsY - 114,
                    })
                    st.detailMaterialsCard = materialsCard
                    UI:CreateLabel(materialsCard, {
                        kind = "secondary",
                        color = "muted",
                        text = ns.T("Recipe Materials", "配方材料"),
                        x = 10,
                        y = -8,
                        width = 280,
                        wrap = false,
                    })
                    st.detailMaterialLines = {}
                    for index = 1, 5 do
                        st.detailMaterialLines[index] = UI:CreateLabel(materialsCard, {
                            kind = "secondary",
                            color = "text",
                            text = "",
                            x = 10,
                            y = -28 - (index - 1) * 20,
                            width = 280,
                            wrap = false,
                        })
                    end
                    UI:AttachTooltip(materialsCard, function()
                        local fields = {}
                        local recipe = st.detailSelectedRecipe
                        local title = ns.T("Recipe Materials", "配方材料")
                        if type(recipe) == "table" then
                            title = tostring(recipe.name or title)
                            if type(service.GetRecipeReagents) == "function" then
                                local ok, reagents = pcall(service.GetRecipeReagents, service, recipe)
                                if ok and type(reagents) == "table" then
                                    for _, reagent in ipairs(reagents) do
                                        fields[#fields + 1] = {
                                            label = tostring(reagent.name
                                                or ("#" .. tostring(reagent.itemID or "?"))),
                                            value = "×" .. tostring(math.floor(tonumber(reagent.quantity) or 1)),
                                        }
                                    end
                                end
                            end
                        end
                        if #fields == 0 then
                            return {
                                title = title,
                                description = ns.T("Select a recipe with recorded reagents to view materials.",
                                    "选择带材料数据的配方以查看所需材料。"),
                                width = 280,
                            }
                        end
                        return { title = title, fields = fields, width = 280 }
                    end)
                end
                st.UpdateDetailMaterials = UpdateDetailMaterials

                local detailRight = UI:CreatePanel(detailHost, {
                    variant = "transparent",
                    width = DETAIL_RIGHT_WIDTH,
                    anchor = {
                        { "TOPLEFT", detailHost, "TOPLEFT", DETAIL_RIGHT_X, -32 },
                        { "BOTTOMRIGHT", detailHost, "BOTTOMRIGHT", 0, 0 },
                    },
                })
                st.detailRight = detailRight
                st.detailBar = UI:CreateSectionBar(detailRight, {
                    title = "",
                    stat = "",
                    width = DETAIL_RIGHT_WIDTH,
                    x = 0,
                    y = 0,
                })
                if not isGathering then
                    st.detailSearchInput = UI:CreateInput(detailRight, {
                        width = 280,
                        height = 22,
                        x = 0,
                        y = -32,
                        placeholder = ns.T("Search recipe name or ID", "搜索配方名称或 ID"),
                        value = st.detailRecipeQuery or "",
                        onChange = function(text)
                            st.detailRecipeQuery = text or ""
                            if RefreshDetail then
                                RefreshDetail()
                            end
                        end,
                    })
                    st.detailKnownCheckbox = UI:CreateCheckbox(detailRight, {
                        size = 18,
                        x = 292,
                        y = -34,
                        text = ns.T("Known only", "仅已学"),
                        labelWidth = 110,
                        checked = st.detailRecipeKnownOnly == true,
                        onChange = function(checked)
                            st.detailRecipeKnownOnly = checked and true or false
                            if RefreshDetail then
                                RefreshDetail()
                            end
                        end,
                        tooltip = {
                            title = ns.T("Known only", "仅已学"),
                            description = ns.T("Only list recipes learned by this character.",
                                "仅列出该角色已学会的配方。"),
                            width = 240,
                        },
                    })
                end
                st.SetDetailRecipeQuery = function(text)
                    st.detailRecipeQuery = text or ""
                    if st.detailSearchInput and type(st.detailSearchInput.SetText) == "function" then
                        st.detailSearchInput:SetText(st.detailRecipeQuery)
                    end
                    if RefreshDetail then
                        RefreshDetail()
                    end
                end
                st.SetDetailRecipeKnownOnly = function(value)
                    st.detailRecipeKnownOnly = value and true or false
                    if st.detailKnownCheckbox and type(st.detailKnownCheckbox.SetChecked) == "function" then
                        st.detailKnownCheckbox:SetChecked(st.detailRecipeKnownOnly)
                    end
                    if RefreshDetail then
                        RefreshDetail()
                    end
                end
                local detailListHolder = UI:CreatePanel(detailRight, {
                    variant = "transparent",
                    width = DETAIL_RIGHT_WIDTH,
                    anchor = {
                        { "TOPLEFT", detailRight, "TOPLEFT", 0, isGathering and -30 or -62 },
                        { "BOTTOMRIGHT", detailRight, "BOTTOMRIGHT", 0, 0 },
                    },
                })
                st.detailListHolder = detailListHolder

                local detailRecipeHolder = UI:CreatePanel(detailListHolder, {
                    variant = "transparent",
                    width = DETAIL_RIGHT_WIDTH,
                    anchor = {
                        { "TOPLEFT", detailListHolder, "TOPLEFT", 0, 0 },
                        { "BOTTOMRIGHT", detailListHolder, "BOTTOMRIGHT", 0, 0 },
                    },
                })
                st.detailRecipeHolder = detailRecipeHolder
                st.detailRecipeList = UI:CreateList(detailRecipeHolder, {
                    rowHeight = 32,
                    rowWidth = DETAIL_ROW_WIDTH,
                    rightInset = 22,
                    emptyText = ns.T("No recipe data for this character in this expansion yet.",
                        "该角色在此资料片暂无配方记录。"),
                    emptyX = 6,
                    emptyY = -12,
                    emptyWidth = DETAIL_ROW_WIDTH - 16,
                    onSelect = function(entry)
                        if type(entry) == "table" then
                            local key = RecipeEntryKey(entry)
                            if key ~= nil then
                                st.detailSelectedRecipeKey = key
                            end
                            if st.UpdateDetailMaterials then
                                st.UpdateDetailMaterials(entry)
                            end
                        end
                    end,
                    onBind = function(row, entry)
                        if not row.recipeRow then
                            row.recipeRow = UI:CreateRecipeRow(row, {
                                width = DETAIL_ROW_WIDTH,
                                height = 30,
                                x = 0,
                                y = -1,
                            })
                        end
                        if entry then
                            local info = entry.info
                            if info == nil then
                                info = entry.learned and ns.T("Known", "已学") or ns.T("Unknown", "未学")
                            end
                            local reagentCount = RecipeReagentCount(entry)
                            if reagentCount > 0 then
                                info = info .. " · " .. string.format(
                                    ns.T("%d materials", "%d 种材料"), reagentCount)
                            end
                            row.recipeRow:SetRecipe({
                                name = entry.name or entry.charName,
                                learned = entry.learned,
                                info = info,
                                skillUp = entry.skillUp,
                                recipeID = entry.recipeID or entry.id,
                            })
                        end
                    end,
                })

                local detailRecordHolder = UI:CreatePanel(detailListHolder, {
                    variant = "transparent",
                    width = DETAIL_RIGHT_WIDTH,
                    anchor = {
                        { "TOPLEFT", detailListHolder, "TOPLEFT", 0, 0 },
                        { "BOTTOMRIGHT", detailListHolder, "BOTTOMRIGHT", 0, 0 },
                    },
                })
                st.detailRecordHolder = detailRecordHolder
                st.detailRecordList = UI:CreateList(detailRecordHolder, {
                    rowHeight = 46,
                    rowWidth = DETAIL_ROW_WIDTH,
                    rightInset = 22,
                    emptyText = ns.T("No gathering records for this character in this expansion yet.",
                        "该角色在此资料片暂无采集记录。"),
                    emptyX = 6,
                    emptyY = -12,
                    emptyWidth = DETAIL_ROW_WIDTH - 16,
                    onBind = function(row, entry)
                        if not row.characterRow then
                            row.characterRow = UI:CreateCharacterRow(row, {
                                width = DETAIL_ROW_WIDTH,
                                height = 42,
                                x = 0,
                                y = -2,
                                twoLine = true,
                                showLevel = false,
                                showRealm = false,
                                showItemLevel = false,
                                showGold = false,
                                nameWidth = 180,
                                metaWidth = 360,
                                rightWidth = 100,
                            })
                        end
                        if entry then
                            row.characterRow:SetCharacter(BuildCharacterRowBinding(entry, {
                                meta = FormatRecordLine(entry),
                                rightText = FormatRecordStamp(entry),
                            }))
                        else
                            row.characterRow:SetCharacter({ name = "", meta = "", rightText = "" })
                        end
                    end,
                })
            end

            RefreshDetail = function()
                if not st.detailHost or not st.detailCharKey then
                    return
                end
                local charKey = st.detailCharKey
                local expKey = st.expansionKey or ProfessionsUI:GetExpansion()
                local skillAll = service:GetSkillEntries(def.id, expKey) or {}
                local skill = FindSkillEntry(skillAll, charKey)
                local conc = supportsConc
                    and service:GetConcentrationEntry(def.id, expKey, charKey) or nil
                local tools = service:GetToolEntry(def.id, expKey, charKey)
                local raw = FindRosterCharacter(charKey)
                local charName = (skill and skill.charName) or (conc and conc.charName)
                    or (tools and tools.charName) or (raw and raw.name) or charKey
                local expName = service:GetExpansionName(expKey)
                st.detailTitle:SetText(string.format(ns.T("%s · %s", "%s · %s"),
                    charName, ns.T(def.en, def.zh)))
                st.detailMeta:SetText(string.format(ns.T("%s · %s", "%s · %s"), expName,
                    isGathering and ns.T("Gathering Details", "采集详情")
                    or ns.T("Crafting Details", "生产详情")))

                local bindingEntry = skill or { charKey = charKey, charName = charName }
                local skillText = "--"
                local skillCurrent, skillMaximum = 0, 0
                if skill then
                    skillCurrent = tonumber(skill.skill) or 0
                    skillMaximum = tonumber(skill.maxSkill) or 0
                    skillText = skillMaximum > 0
                        and string.format("%d/%d", skillCurrent, skillMaximum) or tostring(skillCurrent)
                end
                st.detailCharRow:SetCharacter(BuildCharacterRowBinding(bindingEntry, {
                    meta = expName,
                    rightText = skillText,
                }))
                st.detailSkillBar:SetValue(skillCurrent, skillMaximum, skillText)
                if skill then
                    local stamp = FormatRecordStamp(skill)
                    st.detailSkillMeta:SetText(stamp ~= ""
                        and string.format(ns.T("Scanned %s", "扫描于 %s"), stamp)
                        or ns.T("Scanned", "已扫描"))
                else
                    st.detailSkillMeta:SetText(ns.T("No skill data for this expansion yet.",
                        "该资料片暂无熟练度数据。"))
                end

                if supportsConc then
                    if conc then
                        local amount = tonumber(conc.amount) or 0
                        local maxAmount = tonumber(conc.max) or 0
                        st.detailConcValue:SetText(string.format("%d / %d", amount, maxAmount))
                        st.detailConcBar:SetValue(maxAmount > 0 and (amount / maxAmount) or 0, "")
                        st.detailConcMeta:SetText(ConcentrationRefillText(conc))
                    else
                        st.detailConcValue:SetText("--")
                        st.detailConcBar:SetValue(0, "")
                        st.detailConcMeta:SetText(ns.T("Not scanned yet", "尚未扫描"))
                    end
                end

                st.detailToolEntry = tools
                local lines = BuildToolsDisplayLines(tools)
                for index = 1, 3 do
                    local label = st.detailToolLines[index]
                    if label then
                        label:SetText(lines[index] or "")
                    end
                end

                if isGathering then
                    st.detailBar:SetTitle(ns.T("Gathering Details", "采集详情"))
                    local records = service:GetRecords(def.id, 150) or {}
                    local filtered = {}
                    for _, record in ipairs(records) do
                        if type(record) == "table"
                            and (record.charKey == charKey or record.charName == charName)
                        then
                            filtered[#filtered + 1] = record
                        end
                    end
                    st.detailRecordList:SetData(filtered)
                    st.detailBar:SetStat(string.format(ns.T("%d records", "%d 条记录"), #filtered))
                    st.detailRecipeHolder:Hide()
                    st.detailRecordHolder:Show()
                else
                    st.detailBar:SetTitle(ns.T("Crafting Details", "生产详情"))
                    local allRecipes = {}
                    local learned = 0
                    local source = st.recipeEntries or service:GetRecipeEntries(def.id, expKey) or {}
                    for _, recipe in ipairs(source) do
                        if type(recipe) == "table"
                            and (recipe.charKey == charKey or recipe.charName == charName)
                        then
                            allRecipes[#allRecipes + 1] = recipe
                            if recipe.learned then
                                learned = learned + 1
                            end
                        end
                    end
                    local query = string.lower(tostring(st.detailRecipeQuery or ""))
                    local knownOnly = st.detailRecipeKnownOnly == true
                    local recipes = {}
                    local selectedIndex
                    local selectedKey = st.detailSelectedRecipeKey
                    for _, recipe in ipairs(allRecipes) do
                        local matches = not knownOnly or recipe.learned == true
                        if matches and query ~= "" then
                            local name = string.lower(tostring(recipe.name or ""))
                            local idText = tostring(recipe.recipeID or recipe.id or "")
                            matches = name:find(query, 1, true) ~= nil
                                or idText:find(query, 1, true) ~= nil
                        end
                        if matches then
                            recipes[#recipes + 1] = recipe
                            local key = RecipeEntryKey(recipe)
                            if key ~= nil and key == selectedKey then
                                selectedIndex = #recipes
                            end
                        end
                    end
                    if not selectedIndex and #recipes > 0 then
                        selectedIndex = 1
                    end
                    local selectedRecipe = selectedIndex and recipes[selectedIndex] or nil
                    if selectedRecipe then
                        st.detailSelectedRecipeKey = RecipeEntryKey(selectedRecipe)
                    else
                        st.detailSelectedRecipeKey = nil
                    end
                    st.detailRecipeList:SetData(recipes)
                    if selectedIndex then
                        st.detailRecipeList:Select(selectedIndex)
                    end
                    if st.UpdateDetailMaterials then
                        st.UpdateDetailMaterials(selectedRecipe)
                    end
                    if #recipes ~= #allRecipes then
                        st.detailBar:SetStat(string.format(
                            ns.T("Showing %d / %d recipes · %d learned",
                                "显示 %d / %d 配方 · 已学 %d"),
                            #recipes, #allRecipes, learned))
                    else
                        st.detailBar:SetStat(string.format(ns.T("%d learned / %d recipes", "已学 %d / %d 配方"),
                            learned, #allRecipes))
                    end
                    st.detailRecipeHolder:Show()
                    st.detailRecordHolder:Hide()
                end
            end

            local function Refresh()
                EnsureBuilt()
                if type(service.ScanCurrentCharacter) == "function" then
                    pcall(service.ScanCurrentCharacter, service)
                end
                local expKey = ProfessionsUI:GetExpansion()
                local charFilter = ProfessionsUI:GetCharacter()
                st.expansionKey = expKey
                st.charFilter = charFilter

                if st._refreshExpansionRail then
                    st._refreshExpansionRail()
                end
                SyncCharacterDropdown(st, charFilter)

                local skillRaw = FilterByCharacter(service:GetSkillEntries(def.id, expKey) or {}, charFilter)
                local concRaw = supportsConc
                    and FilterByCharacter(service:GetConcentrationEntries(def.id, expKey) or {}, charFilter)
                    or {}
                local toolRaw = FilterByCharacter(service:GetToolEntries(def.id, expKey) or {}, charFilter)
                local concMap, toolMap = {}, {}
                for _, entry in ipairs(concRaw) do
                    if entry.charKey then
                        concMap[entry.charKey] = entry
                    end
                end
                for _, entry in ipairs(toolRaw) do
                    if entry.charKey then
                        toolMap[entry.charKey] = entry
                    end
                end
                local skillEntries = DecorateCharacterEntries(skillRaw, concMap, toolMap)
                local recipeEntries = service:GetRecipeEntries(def.id, expKey) or {}
                local recipeCharacters = BuildRecipeCharacterEntries(recipeEntries, charFilter)
                for _, entry in ipairs(recipeCharacters) do
                    local key = entry.charKey
                    if supportsConc then
                        entry.concentration = concMap[key]
                    end
                    entry.tools = toolMap[key]
                end

                st.rawSkillEntries = skillRaw
                st.skillEntries = skillEntries
                st.recipeEntries = recipeEntries
                st.recipeCharacterEntries = recipeCharacters

                st.skillList:SetData(skillEntries)
                st.recipeList:SetData(recipeCharacters)
                st.skillBar:SetStat(string.format(ns.T("%d characters", "%d 个角色"), #skillEntries))
                st.recipeBar:SetStat(string.format(ns.T("%d characters · %d recipes",
                    "%d 个角色 · %d 条配方"), #recipeCharacters, #recipeEntries))
                local expName = service:GetExpansionName(expKey)
                st.headerMeta:SetText(string.format(ns.T("%s · %d characters · %d recipes",
                    "%s · %d 个角色 · %d 条配方"), expName, #skillEntries, #recipeEntries))

                if st.detailCharKey then
                    if st.detailHost then st.detailHost:Show() end
                    if st.overviewHost then st.overviewHost:Hide() end
                    RefreshDetail()
                else
                    if st.detailHost then st.detailHost:Hide() end
                    if st.overviewHost then st.overviewHost:Show() end
                end
            end

            st.Refresh = Refresh
            st.OpenCharacter = function(charKey)
                if type(charKey) ~= "string" or charKey == "" then
                    return false
                end
                EnsureBuilt()
                st.detailCharKey = charKey
                st.detailSelectedRecipeKey = nil
                if st.detailHost then st.detailHost:Show() end
                if st.overviewHost then st.overviewHost:Hide() end
                Refresh()
                return true
            end
            st.CloseDetail = function()
                EnsureBuilt()
                st.detailCharKey = nil
                if st.detailHost then st.detailHost:Hide() end
                if st.overviewHost then st.overviewHost:Show() end
                Refresh()
                return true
            end
            st.SetExpansion = function(key)
                if ProfessionsUI:SetExpansion(key) then
                    Refresh()
                end
            end
            st.SetCharacter = function(key)
                ProfessionsUI:SetCharacter(key)
                Refresh()
            end
            panel.refresh = function()
                Refresh()
            end
            Refresh()
        end,
        refresh = function(panel)
            if panel and panel.refresh then
                panel.refresh()
            end
        end,
    }
    return view
end

local PROFESSION_COMMAND_ALIASES = {
    blacksmithing = { "bs" },
    engineering = { "eng" },
    alchemy = { "alch" },
    enchanting = { "ench" },
    herbalism = { "herb" },
    mining = { "mine" },
    leatherworking = { "lw" },
    tailoring = { "tailor" },
    jewelcrafting = { "jc" },
    inscription = { "insc" },
    skinning = { "skin" },
}

-- Runtime event scanning -----------------------------------------------------
local professionScanTokens = {}
local professionScanRegistered = {}
local professionScanActive = false
local professionRefreshScheduled = false

local RECIPE_SCAN_EVENTS = {
    TRADE_SKILL_SHOW = true,
    TRADE_SKILL_NAME_UPDATE = true,
    TRADE_SKILL_LIST_UPDATE = true,
    TRADE_SKILL_CLOSE = true,
}

local function RunProfessionScan(allowRecipes)
    if not professionScanActive then
        return
    end
    local service = ns.Professions
    if service and type(service.ScanCurrentCharacter) == "function" then
        pcall(service.ScanCurrentCharacter, service, { skipRecipes = not allowRecipes })
    end
    local ui = ns.UI
    if ui and type(ui.RequestRefresh) == "function" then
        pcall(ui.RequestRefresh, ui)
    end
end

local function ProfessionScanEvent(event)
    if not professionScanActive then
        return
    end
    if RECIPE_SCAN_EVENTS[event] then
        RunProfessionScan(true)
        return
    end
    if professionRefreshScheduled then
        return
    end
    professionRefreshScheduled = true
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(0.8, function()
            professionRefreshScheduled = false
            RunProfessionScan(false)
        end)
    else
        professionRefreshScheduled = false
        RunProfessionScan(false)
    end
end

local function RegisterProfessionScanEvents()
    local API = ns.API
    if not API or type(API.RegisterEvent) ~= "function" then
        return
    end
    local events = {
        "PLAYER_ENTERING_WORLD",
        "TRADE_SKILL_SHOW",
        "TRADE_SKILL_NAME_UPDATE",
        "TRADE_SKILL_LIST_UPDATE",
        "TRADE_SKILL_CLOSE",
        "CURRENCY_DISPLAY_UPDATE",
        "PROFESSION_EQUIPMENT_CHANGED",
        "SKILL_LINES_CHANGED",
        "SKILL_LINE_SPECS_RANKS_CHANGED",
        "SKILL_LINE_SPECS_UNLOCKED",
        "PLAYER_EQUIPMENT_CHANGED",
    }
    for _, event in ipairs(events) do
        if not professionScanRegistered[event] then
            local ok, token = pcall(API.RegisterEvent, API, event, ProfessionScanEvent)
            if ok and token then
                professionScanRegistered[event] = token
                professionScanTokens[#professionScanTokens + 1] = token
            end
        end
    end
end

local function UnregisterProfessionScanEvents()
    local API = ns.API
    if API and type(API.UnregisterEvent) == "function" then
        for _, token in ipairs(professionScanTokens) do
            pcall(API.UnregisterEvent, API, token)
        end
    end
    professionScanTokens = {}
    professionScanRegistered = {}
end

WarbandMateAPI:DefineModule({
    id = "professions",
    api = 1,
    title = ns.T("Professions", "专业总览"),
    description = ns.T("Expansion and character overview across all professions, with each profession on its own top tab.",
        "按资料片与角色查看所有专业的总览，各专业位于独立的顶部页签。"),
    category = "profession",
    order = 10,
    keywords = {
        "profession", "professions", "crafting", "recipes", "concentration", "specializations",
        "tools", "专业", "熟练度", "配方", "记录", "专注值", "专业配置", "专业工具",
        "blacksmithing", "engineering", "alchemy", "enchanting", "herbalism", "mining",
        "leatherworking", "tailoring", "jewelcrafting", "inscription", "skinning",
        "锻造", "工程学", "炼金术", "附魔", "草药学", "采矿", "制皮", "裁缝", "珠宝加工", "铭文", "剥皮",
    },
    hasSettings = false,
    views = { BuildProfessionsOverview() },
    OnEnable = function()
        professionScanActive = true
        RegisterProfessionScanEvents()
        RunProfessionScan(false)
    end,
    OnDisable = function()
        professionScanActive = false
        professionRefreshScheduled = false
        UnregisterProfessionScanEvents()
    end,
})

local function BuildProfessionModule(def)
    local aliases = PROFESSION_COMMAND_ALIASES[def.id]
    local displayName = ns.T(def.en, def.zh)
    local description
    if IsGatheringProfession(def.id) then
        description = string.format(ns.T("View %s skill progress, profession tools and accessories across your warband by expansion and character.",
            "按资料片与角色查看%s熟练度、专业工具与专业配饰。"), displayName)
    else
        description = string.format(ns.T("View %s skill progress, recipes, concentration, profession tools and accessories across your warband by expansion and character.",
            "按资料片与角色查看%s熟练度、配方、专注值、专业工具与专业配饰。"), displayName)
    end
    WarbandMateAPI:DefineModule({
        id = def.id,
        api = 1,
        title = displayName,
        description = description,
        category = "profession",
        order = def.order,
        keywords = {
            "profession", "professions", def.id, string.lower(def.en), def.en, def.zh,
            "skills", "recipes", "concentration", "tools", "accessories",
            "熟练度", "配方", "专注值", "专业工具", "专业配饰", "记录",
        },
        hasSettings = false,
        views = { BuildProfessionView(def) },
        commands = {
            {
                id = def.id,
                aliases = aliases,
                usage = "/wbm " .. def.id,
                help = ns.T("Open ", "打开") .. displayName,
                hidden = true,
                run = function()
                    if ns.ProfessionsUI then
                        pcall(ns.ProfessionsUI.Select, ns.ProfessionsUI, def.id)
                    end
                    if ns.UI and type(ns.UI.OpenTab) == "function" then
                        ns.UI:OpenTab(def.id)
                    end
                    if ns.UI and type(ns.UI.RequestRefresh) == "function" then
                        pcall(ns.UI.RequestRefresh, ns.UI)
                    end
                end,
            },
        },
    })
end

for _, def in ipairs(CRAFT_DEFS) do
    BuildProfessionModule(def)
end
