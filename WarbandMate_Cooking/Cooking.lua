local addonName, ns = ...
local L = ns.L

local Cooking = {}
ns.Cooking = Cooking

local SCHEMA_VERSION = 1
local MAX_RECIPES = 600

local defaults = {
    schemaVersion = SCHEMA_VERSION,
    chars = {},
    lastScan = 0,
    lastChar = nil,
}

local function MergeDefaults(dst, src)
    for key, value in pairs(src) do
        if type(value) == "table" then
            if type(dst[key]) ~= "table" then
                dst[key] = {}
            end
            MergeDefaults(dst[key], value)
        elseif dst[key] == nil then
            dst[key] = value
        end
    end
end

local function GetCharKey()
    if WarbandMateAPI and WarbandMateAPI.GetCurrentCharacter then
        local char = WarbandMateAPI:GetCurrentCharacter()
        if char and char.key then
            return char.key, char
        end
    end
    local name, realm = UnitFullName("player")
    if not name then
        return nil, nil
    end
    realm = realm or GetRealmName() or ""
    local key = name .. "-" .. realm
    return key, { key = key, name = name, realm = realm }
end

local function IsCookingProfession()
    if not C_TradeSkillUI or not C_TradeSkillUI.GetBaseProfessionInfo then
        return false
    end
    local ok, info = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
    if not ok or type(info) ~= "table" then
        return false
    end
    local cooking = Enum and Enum.Profession and Enum.Profession.Cooking or 5
    if info.profession == cooking then
        return true
    end
    return false
end

local function GetRecipeSchematic(recipeID)
    if not C_TradeSkillUI or not C_TradeSkillUI.GetRecipeSchematic then
        return nil
    end
    local ok, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
    if not ok or type(schematic) ~= "table" then
        return nil
    end
    return schematic
end

local function GetRecipeReagents(recipeID)
    local schematic = GetRecipeSchematic(recipeID)
    if not schematic then
        return {}
    end

    local reagents = {}
    for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
        local quantity = slot.quantityRequired or 1
        local itemID
        for _, reagent in ipairs(slot.reagents or {}) do
            if reagent.itemID then
                itemID = reagent.itemID
                break
            end
        end
        if itemID then
            reagents[#reagents + 1] = {
                itemID = itemID,
                quantity = quantity,
                required = slot.required ~= false,
            }
        end
    end
    return reagents
end

local function GetCraftableCount(recipeID)
    if not C_TradeSkillUI or not C_TradeSkillUI.GetCraftableCount then
        return 0
    end
    local ok, count = pcall(C_TradeSkillUI.GetCraftableCount, recipeID)
    if ok and type(count) == "number" then
        return count
    end
    return 0
end

function Cooking:EnsureDB()
    if self.db then
        return self.db
    end
    local db = WarbandMate_CookingDB
    if type(db) ~= "table" then
        db = {}
        WarbandMate_CookingDB = db
    end
    MergeDefaults(db, defaults)
    db.schemaVersion = SCHEMA_VERSION
    self.db = db
    return db
end

function Cooking:IsCooking()
    return IsCookingProfession()
end

function Cooking:Scan()
    local db = self:EnsureDB()
    if not IsCookingProfession() then
        return false, L.WM_COOK_OPEN_PROFESSION
    end

    if not C_TradeSkillUI or not C_TradeSkillUI.GetAllRecipeIDs then
        return false, L.WM_COOK_OPEN_PROFESSION
    end

    local okIDs, recipeIDs = pcall(C_TradeSkillUI.GetAllRecipeIDs)
    if not okIDs or type(recipeIDs) ~= "table" or #recipeIDs == 0 then
        return false, L.WM_COOK_OPEN_PROFESSION
    end

    local key, char = GetCharKey()
    if not key then
        return false, L.WM_COOK_OPEN_PROFESSION
    end

    local recipes = {}
    for _, recipeID in ipairs(recipeIDs) do
        if #recipes >= MAX_RECIPES then
            break
        end

        local okInfo, info = pcall(C_TradeSkillUI.GetRecipeInfo, recipeID)
        if okInfo and type(info) == "table" and info.name then
            local recipe = {
                id = info.recipeID or recipeID,
                name = info.name,
                icon = info.icon,
                learned = info.learned and true or false,
                craftable = info.craftable and true or false,
                difficulty = info.relativeDifficulty,
                canSkillUp = info.canSkillUp and true or false,
                craftableCount = GetCraftableCount(recipeID),
                reagents = GetRecipeReagents(recipeID),
            }
            recipes[#recipes + 1] = recipe
        end
    end

    local skill, maxSkill
    local okBase, base = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
    if okBase and type(base) == "table" then
        skill = base.skillLevel
        maxSkill = base.maxSkillLevel
    end

    db.chars[key] = {
        key = key,
        name = char.name,
        realm = char.realm,
        updatedAt = time(),
        skill = skill,
        maxSkill = maxSkill,
        recipes = recipes,
        recipeCount = #recipes,
    }
    db.lastScan = time()
    db.lastChar = key

    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        WarbandMateAPI:RequestRefresh()
    end
    return true, #recipes
end

function Cooking:GetCharacter(key)
    local db = self:EnsureDB()
    return db.chars[key]
end

function Cooking:GetCharacters()
    local db = self:EnsureDB()
    local list = {}
    for _, char in pairs(db.chars) do
        list[#list + 1] = char
    end
    table.sort(list, function(a, b)
        return (a.updatedAt or 0) > (b.updatedAt or 0)
    end)
    return list
end

function Cooking:GetCurrent()
    self:EnsureDB()
    local key = GetCharKey()
    return key and self.db and self.db.chars[key] or nil
end

function Cooking:GetRecipes()
    local current = self:GetCurrent()
    return current and current.recipes or {}
end

function Cooking:GetLastScan()
    local db = self:EnsureDB()
    return db.lastScan or 0
end

function Cooking:GetReagentStatus(recipe)
    if not recipe then
        return {}
    end

    local items = WarbandMateAPI and WarbandMateAPI.GetService and WarbandMateAPI:GetService("items")
    local result = {}
    for _, reagent in ipairs(recipe.reagents or {}) do
        local have = items and items:Count(reagent.itemID) or nil
        local name
        local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        if getInfo then
            local ok, itemName = pcall(getInfo, reagent.itemID)
            if ok then
                name = itemName
            end
        end
        result[#result + 1] = {
            itemID = reagent.itemID,
            name = name,
            need = reagent.quantity or 1,
            have = have,
            missing = have and math.max(0, (reagent.quantity or 1) - have) or nil,
        }
    end
    return result
end

function Cooking:GetShoppingList(recipes)
    local items = WarbandMateAPI and WarbandMateAPI.GetService and WarbandMateAPI:GetService("items")
    if not items then
        return {}
    end

    local missing = {}
    for _, recipe in ipairs(recipes or {}) do
        for _, reagent in ipairs(recipe.reagents or {}) do
            local have = items:Count(reagent.itemID)
            local need = reagent.quantity or 1
            if have < need then
                local entry = missing[reagent.itemID]
                if not entry then
                    entry = { itemID = reagent.itemID, need = 0, have = have }
                    missing[reagent.itemID] = entry
                end
                entry.need = entry.need + (need - have)
            end
        end
    end

    local list = {}
    for _, entry in pairs(missing) do
        list[#list + 1] = entry
    end
    table.sort(list, function(a, b)
        return (a.need or 0) > (b.need or 0)
    end)
    return list
end

function Cooking:Search(text, mode)
    local needle = string.lower(text or "")
    local result = {}
    for _, recipe in ipairs(self:GetRecipes()) do
        local include = true
        if mode == "learned" and not recipe.learned then
            include = false
        elseif mode == "craftable" and not recipe.craftable then
            include = false
        end
        if include and needle ~= "" then
            local haystack = string.lower(string.format("%s %s", recipe.name or "", tostring(recipe.id or "")))
            include = string.find(haystack, needle, 1, true) ~= nil
        end
        if include then
            result[#result + 1] = recipe
        end
    end

    table.sort(result, function(a, b)
        if (a.craftableCount or 0) ~= (b.craftableCount or 0) then
            return (a.craftableCount or 0) > (b.craftableCount or 0)
        end
        return tostring(a.name or "") < tostring(b.name or "")
    end)
    return result
end

function Cooking:RegisterStream()
    if not WarbandMateAPI or not WarbandMateAPI.DataHub then
        return
    end
    WarbandMateAPI.DataHub:RegisterStream({
        id = "cooking.recipes",
        version = 1,
        title = L.WM_COOK_TITLE,
        poll = 30,
        collect = function(ctx)
            for _, recipe in ipairs(Cooking:GetRecipes()) do
                ctx.acquireRow({
                    id = recipe.id,
                    name = recipe.name,
                    learned = recipe.learned,
                    craftable = recipe.craftable,
                    craftableCount = recipe.craftableCount,
                })
            end
        end,
    })
end

function Cooking:RegisterService()
    if not WarbandMateAPI or not WarbandMateAPI.RegisterService then
        return
    end
    WarbandMateAPI:RegisterService("cooking", {
        Scan = function()
            return Cooking:Scan()
        end,
        GetRecipes = function()
            return Cooking:GetRecipes()
        end,
        GetShoppingList = function(_, recipes)
            return Cooking:GetShoppingList(recipes)
        end,
        IsCooking = function()
            return Cooking:IsCooking()
        end,
    })
end

function Cooking:QueueScan()
    if not IsCookingProfession() then
        return
    end
    if self.scanQueued then
        return
    end
    self.scanQueued = true
    C_Timer.After(1.0, function()
        Cooking.scanQueued = false
        if IsCookingProfession() then
            Cooking:Scan()
        end
    end)
end

if WarbandMateAPI and WarbandMateAPI.RegisterEvent then
    WarbandMateAPI:RegisterEvent("TRADE_SKILL_SHOW", function()
        Cooking:QueueScan()
    end)
    WarbandMateAPI:RegisterEvent("TRADE_SKILL_UPDATE", function()
        Cooking:QueueScan()
    end)
    WarbandMateAPI:RegisterEvent("SKILL_LINES_CHANGED", function()
        Cooking:QueueScan()
    end)
end

Cooking:RegisterStream()
Cooking:RegisterService()
