local addonName, ns = ...

local L = ns.L

local Views = {}
ns.Views = Views

local refreshers = setmetatable({}, { __mode = "k" })

local COOKING_SKILL_LINE = 185
local MAX_RECIPES = 200
local SAMPLE_LIMIT = 5

local function GetUI()
    if type(WarbandMateAPI) == "table" and type(WarbandMateAPI.GetUI) == "function" then
        local ok, ui = pcall(WarbandMateAPI.GetUI, WarbandMateAPI)
        if ok and type(ui) == "table" then
            return ui
        end
    end
    return nil
end

local function PrepareViewData(ctx)
    if type(ctx) ~= "table" then
        return
    end
    local module = ctx.module
    if type(module) == "table" then
        if type(module.db) ~= "table" and type(ctx.db) == "table" then
            module.db = ctx.db
        end
        if type(module.db) == "table" then
            if type(module.db.data) ~= "table" then
                module.db.data = {}
            end
            if type(ctx.db) ~= "table" then
                ctx.db = module.db
            end
        end
    end
    if type(ctx.db) == "table" and type(ctx.db.data) ~= "table" then
        ctx.db.data = {}
    end
end

local function ParseSkillInfo(info)
    if type(info) ~= "table" then
        return nil
    end
    local rank = tonumber(info.rank or info.skillRank or info.currentRank or info.skillLevel or info.rankValue)
    if rank == nil then
        return nil
    end
    local maxRank = tonumber(info.maxRank or info.skillMaxRank or info.maxSkillLevel or info.maxRankValue) or 0
    local modifier = tonumber(info.modifier or info.skillModifier) or 0
    return rank, maxRank, modifier
end

local function SkillFromProfessions(slot)
    if type(GetProfessions) ~= "function" or type(GetProfessionInfo) ~= "function" then
        return nil
    end
    local ok, prof1, prof2, archaeology, fishing, cooking = pcall(GetProfessions)
    if not ok then
        return nil
    end
    local slots = { prof1, prof2, archaeology, fishing, cooking }
    local index = slot and slots[slot] or nil
    if type(index) ~= "number" then
        return nil
    end
    local okInfo, name, icon, skillLevel, maxSkillLevel, numAbilities, spellOffset, skillLine, skillModifier = pcall(GetProfessionInfo, index)
    if not okInfo then
        return nil
    end
    if type(name) ~= "string" and type(skillLevel) ~= "number" then
        return nil
    end
    return tonumber(skillLevel) or 0, tonumber(maxSkillLevel) or 0, tonumber(skillModifier) or 0
end

local function SkillFromCGame(skillLineID, fallbackName)
    local info = C_SkillInfo
    if type(info) ~= "table" then
        return nil
    end
    if type(info.GetSkillLineInfoByID) == "function" then
        local ok, value = pcall(info.GetSkillLineInfoByID, skillLineID)
        if ok then
            local rank, maxRank, modifier = ParseSkillInfo(value)
            if rank then
                return rank, maxRank, modifier
            end
        end
    end
    if type(info.GetNumSkillLines) == "function" and type(info.GetSkillLineInfo) == "function" then
        local okCount, count = pcall(info.GetNumSkillLines)
        if okCount and type(count) == "number" then
            for index = 1, count do
                local ok, value = pcall(info.GetSkillLineInfo, index)
                if ok and type(value) == "table" then
                    local id = tonumber(value.skillLine or value.skillLineID or value.skillID or value.id)
                    if id == skillLineID or (type(fallbackName) == "string" and value.name == fallbackName) then
                        local rank, maxRank, modifier = ParseSkillInfo(value)
                        if rank then
                            return rank, maxRank, modifier
                        end
                    end
                end
            end
        end
    end
    return nil
end

local function SkillFromLegacy(fallbackName)
    if type(GetNumSkillLines) ~= "function" or type(GetSkillLineInfo) ~= "function" then
        return nil
    end
    local okCount, count = pcall(GetNumSkillLines)
    if not okCount or type(count) ~= "number" then
        return nil
    end
    for index = 1, count do
        local ok, name, header, isExpanded, skillRank, numTempPoints, skillModifier, skillMaxRank = pcall(GetSkillLineInfo, index)
        if ok and type(name) == "string" and name == fallbackName then
            return tonumber(skillRank) or 0, tonumber(skillMaxRank) or 0, tonumber(skillModifier) or 0
        end
    end
    return nil
end

local function SkillFromService(professionID)
    local api = WarbandMateAPI
    if type(api) ~= "table" or type(api.GetService) ~= "function" then
        return nil
    end
    local ok, service = pcall(api.GetService, api, "professions")
    if not ok or type(service) ~= "table" or type(service.GetSkill) ~= "function" then
        return nil
    end
    local okSkill, rank, maxRank, modifier = pcall(service.GetSkill, service, professionID)
    if okSkill and type(rank) == "number" then
        return rank, type(maxRank) == "number" and maxRank or 0, type(modifier) == "number" and modifier or 0
    end
    return nil
end

local function GetSkill(skillLineID, professionSlot, professionID, fallbackName)
    local rank, maxRank, modifier = SkillFromProfessions(professionSlot)
    if rank then
        return rank, maxRank, modifier
    end
    rank, maxRank, modifier = SkillFromCGame(skillLineID, fallbackName)
    if rank then
        return rank, maxRank, modifier
    end
    rank, maxRank, modifier = SkillFromLegacy(fallbackName)
    if rank then
        return rank, maxRank, modifier
    end
    return SkillFromService(professionID)
end

local function FormatSkillValue(rank, maxRank)
    if type(rank) ~= "number" then
        return L.VALUE_NOT_LEARNED
    end
    if type(maxRank) == "number" and maxRank > 0 then
        return string.format(L.SKILL_FORMAT, rank, maxRank)
    end
    return tostring(rank)
end

local function FormatBonus(modifier)
    modifier = tonumber(modifier) or 0
    if modifier > 0 then
        return string.format(L.BONUS_FORMAT, modifier)
    end
    return L.VALUE_NONE
end

local function ReadCookingBaseInfo()
    local api = C_TradeSkillUI
    if type(api) ~= "table" or type(api.GetBaseProfessionInfo) ~= "function" then
        return nil
    end
    local ok, info = pcall(api.GetBaseProfessionInfo)
    if not ok or type(info) ~= "table" then
        return nil
    end
    local cookingEnum = 5
    if type(Enum) == "table" and type(Enum.Profession) == "table" and type(Enum.Profession.Cooking) == "number" then
        cookingEnum = Enum.Profession.Cooking
    end
    if info.profession == cookingEnum or info.professionID == cookingEnum then
        return info
    end
    if info.skillLine == COOKING_SKILL_LINE or info.skillLineID == COOKING_SKILL_LINE then
        return info
    end
    if type(info.professionName) == "string"
        and (info.professionName == L.SKILL_NAME or info.professionName == "Cooking")
    then
        return info
    end
    return nil
end

local function IsCookingProfessionOpen()
    local api = C_TradeSkillUI
    if type(api) ~= "table" then
        return false
    end
    if type(api.GetBaseProfessionInfo) == "function" then
        return ReadCookingBaseInfo() ~= nil
    end
    return type(api.GetAllRecipeIDs) == "function" and type(api.GetRecipeInfo) == "function"
end

local function GetCookingSkill()
    local info = ReadCookingBaseInfo()
    if info then
        local rank = tonumber(info.skillLevel or info.rank)
        if rank ~= nil then
            local maxRank = tonumber(info.maxSkillLevel or info.maxRank) or 0
            local modifier = tonumber(info.skillModifier or info.modifier) or 0
            return rank, maxRank, modifier
        end
    end
    return GetSkill(COOKING_SKILL_LINE, 5, "cooking", L.SKILL_NAME)
end

local function QueryCookingRecipes()
    local recipes = {}
    if not IsCookingProfessionOpen() then
        return recipes, false
    end
    local api = C_TradeSkillUI
    if type(api) ~= "table"
        or type(api.GetAllRecipeIDs) ~= "function"
        or type(api.GetRecipeInfo) ~= "function"
    then
        return recipes, false
    end
    local okIDs, ids = pcall(api.GetAllRecipeIDs)
    if not okIDs or type(ids) ~= "table" then
        return recipes, false
    end
    for index = 1, #ids do
        if #recipes >= MAX_RECIPES then
            break
        end
        local recipeID = ids[index]
        if recipeID ~= nil then
            local okInfo, info = pcall(api.GetRecipeInfo, recipeID)
            if okInfo and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
                recipes[#recipes + 1] = {
                    id = info.recipeID or recipeID,
                    name = info.name,
                    learned = info.learned and true or false,
                    canSkillUp = info.canSkillUp and true or false,
                }
            end
        end
    end
    return recipes, true
end

local function AddStatPair(UI, parent, x, y, labelWidth, valueWidth, label, value, wrapValue)
    local labelText = UI:CreateLabel(parent, {
        kind = "secondary",
        text = label,
        x = x,
        y = y,
        width = labelWidth,
        wrap = false,
    })
    local valueText = UI:CreateLabel(parent, {
        kind = "value",
        text = value,
        x = x + labelWidth,
        y = y,
        width = valueWidth,
        wrap = wrapValue and true or false,
    })
    return labelText, valueText
end

function Views.CreateOverview(parent, ctx)
    PrepareViewData(ctx)
    local UI = GetUI()
    if not UI then
        return
    end

    local left = UI:CreatePanel(parent, {
        variant = "panel",
        width = 468,
        height = 164,
        x = 0,
        y = 0,
        point = "TOPLEFT",
        relativeTo = parent,
        relativePoint = "TOPLEFT",
    })
    local right = UI:CreatePanel(parent, {
        variant = "panel",
        width = 456,
        height = 164,
        x = 492,
        y = 0,
        point = "TOPLEFT",
        relativeTo = parent,
        relativePoint = "TOPLEFT",
    })

    UI:CreateLabel(left, {
        kind = "sectionTitle",
        text = L.SECTION_SKILL,
        x = 16,
        y = -14,
        width = 260,
        wrap = false,
    })
    local skillLabel, skillValue = AddStatPair(UI, left, 16, -42, 140, 280, L.LABEL_SKILL, L.VALUE_NOT_LEARNED)
    local bonusLabel, bonusValue = AddStatPair(UI, left, 16, -66, 140, 280, L.LABEL_SKILL_BONUS, L.VALUE_NONE)
    local statusLabel, statusValue = AddStatPair(UI, left, 16, -90, 140, 280, L.LABEL_STATUS, L.VALUE_NOT_LEARNED)

    local skillBar = UI:CreateProgressBar(left, {
        width = 436,
        height = 14,
        value = 0,
        text = "",
        x = 16,
        y = -112,
    })

    UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = L.SECTION_RECIPES,
        x = 16,
        y = -14,
        width = 260,
        wrap = false,
    })
    local totalLabel, totalValue = AddStatPair(UI, right, 16, -42, 150, 270, L.LABEL_TOTAL, L.VALUE_NOT_AVAILABLE)
    local learnedLabel, learnedValue = AddStatPair(UI, right, 16, -66, 150, 270, L.LABEL_LEARNED, L.VALUE_NOT_AVAILABLE)
    local skillUpLabel, skillUpValue = AddStatPair(UI, right, 16, -90, 150, 270, L.LABEL_SKILLUP, L.VALUE_NOT_AVAILABLE)
    local sampleLabel, sampleValue = AddStatPair(UI, right, 16, -114, 150, 270, L.LABEL_SAMPLE, L.VALUE_NONE, true)

    local empty = UI:CreateEmptyState(parent, {
        text = L.RECIPES_UNAVAILABLE,
        x = 0,
        y = -190,
        width = 900,
    })

    local refresh
    local refreshButton = UI:CreateButton(right, {
        text = L.BUTTON_REFRESH,
        width = 90,
        height = 22,
        point = "TOPRIGHT",
        relativeTo = right,
        relativePoint = "TOPRIGHT",
        x = -16,
        y = -10,
        onClick = function()
            if refresh then
                refresh()
            end
        end,
    })

    refresh = function()
        local rank, maxRank, modifier = GetCookingSkill()
        skillValue:SetText(FormatSkillValue(rank, maxRank))
        if type(rank) == "number" and type(maxRank) == "number" and maxRank > 0 then
            skillBar:SetValue(math.max(0, math.min(1, rank / maxRank)), FormatSkillValue(rank, maxRank))
        else
            skillBar:SetValue(0, FormatSkillValue(rank, maxRank))
        end
        bonusValue:SetText(FormatBonus(modifier))
        statusValue:SetText(type(rank) == "number" and L.LEARNED or L.VALUE_NOT_LEARNED)
        UI:SetTextColor(statusValue, type(rank) == "number" and "good" or "muted")

        local recipes, available = QueryCookingRecipes()
        if not available or #recipes == 0 then
            local emptyValue = available and "0" or L.VALUE_NOT_AVAILABLE
            totalValue:SetText(emptyValue)
            learnedValue:SetText(emptyValue)
            skillUpValue:SetText(emptyValue)
            sampleValue:SetText(L.VALUE_NONE)
            empty:SetText(L.RECIPES_UNAVAILABLE)
            empty:Show()
            return
        end

        local learnedCount = 0
        local skillUpCount = 0
        local samples = {}
        for index = 1, #recipes do
            local recipe = recipes[index]
            if recipe.learned then
                learnedCount = learnedCount + 1
            end
            if recipe.canSkillUp then
                skillUpCount = skillUpCount + 1
            end
            if #samples < SAMPLE_LIMIT then
                samples[#samples + 1] = recipe.name
            end
        end
        totalValue:SetText(tostring(#recipes))
        learnedValue:SetText(tostring(learnedCount))
        skillUpValue:SetText(tostring(skillUpCount))
        sampleValue:SetText(#samples > 0 and table.concat(samples, L.LIST_SEPARATOR) or L.VALUE_NONE)
        empty:Hide()
    end

    refreshers[parent] = refresh
    refresh()
end

function Views.CreateRecipes(parent, ctx)
    PrepareViewData(ctx)
    local UI = GetUI()
    if not UI then
        return
    end

    local recipes = {}
    local UpdateList

    local search = UI:CreateSearchBox(parent, {
        width = 280,
        height = 22,
        x = 0,
        y = 0,
        placeholder = L.SEARCH_PLACEHOLDER,
        debounce = 0.08,
        onChange = function()
            if UpdateList then
                UpdateList()
            end
        end,
        onEnter = function()
            if UpdateList then
                UpdateList()
            end
        end,
    })

    local countLabel = UI:CreateLabel(parent, {
        kind = "muted",
        text = "",
        x = 296,
        y = -5,
        width = 320,
        wrap = false,
    })

    local refreshAll
    local refreshButton = UI:CreateButton(parent, {
        text = L.BUTTON_REFRESH,
        width = 90,
        height = 22,
        point = "TOPRIGHT",
        relativeTo = parent,
        relativePoint = "TOPRIGHT",
        x = -24,
        y = 0,
        onClick = function()
            if refreshAll then
                refreshAll()
            end
        end,
    })

    UI:CreateLabel(parent, {
        kind = "columnHeader",
        text = L.COLUMN_RECIPE,
        x = 8,
        y = -30,
        width = 500,
        wrap = false,
    })

    UI:CreateLabel(parent, {
        kind = "columnHeader",
        text = L.COLUMN_SKILLUP,
        x = 540,
        y = -30,
        width = 300,
        wrap = false,
    })

    local function BindRecipeRow(row, entry)
        if not row.recipeRow then
            row.recipeRow = UI:CreateRecipeRow(row, {
                width = 900,
                height = 24,
                x = 0,
                y = -1,
            })
        end
        if type(entry) ~= "table" then
            entry = {}
        end
        local statusText, color
        if entry.canSkillUp then
            statusText, color = L.SKILLUP_YES, "good"
        elseif entry.learned then
            statusText, color = L.LEARNED, "muted"
        else
            statusText, color = L.UNLEARNED, "label"
        end
        row.recipeRow:SetRecipe({
            name = tostring(entry.name or ""),
            info = statusText,
            learned = entry.learned,
            recipeID = entry.recipeID or entry.id or entry.spellID,
            spellID = entry.spellID,
        })
        if row.recipeRow.statusLabel then
            UI:SetTextColor(row.recipeRow.statusLabel, color)
        end
        if row.recipeRow.skillLabel then
            row.recipeRow.skillLabel:SetText("")
        end
    end

    local listHolder = UI:CreatePanel(parent, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", parent, "TOPLEFT", 0, -52 },
            { "BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0 },
        },
    })

    local list = UI:CreateList(listHolder, {
        rowHeight = 26,
        rowWidth = 900,
        emptyText = L.EMPTY_NO_DATA,
        onBind = BindRecipeRow,
    })

    UpdateList = function()
        local needle = string.lower(search:GetText() or "")
        local filtered = {}
        if needle == "" then
            for index = 1, #recipes do
                filtered[index] = recipes[index]
            end
        else
            for index = 1, #recipes do
                local recipe = recipes[index]
                local name = string.lower(recipe.name or "")
                if string.find(name, needle, 1, true) then
                    filtered[#filtered + 1] = recipe
                end
            end
        end
        countLabel:SetText(string.format(L.COUNT_FORMAT, #filtered, #recipes))
        if list.empty then
            list.empty:SetText(#recipes == 0 and L.EMPTY_NO_DATA or L.EMPTY_NO_MATCH)
        end
        list:SetData(filtered)
    end

    refreshAll = function()
        local loaded = QueryCookingRecipes()
        recipes = loaded
        UpdateList()
    end

    refreshers[parent] = refreshAll
    refreshAll()
end

function Views.RefreshOverview(page, ctx)
    local refresh = page and refreshers[page]
    if refresh then
        refresh()
    end
end

function Views.RefreshRecipes(page, ctx)
    local refresh = page and refreshers[page]
    if refresh then
        refresh()
    end
end
