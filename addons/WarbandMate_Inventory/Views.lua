local addonName, ns = ...

local Views = {}
ns.Views = Views

local states = setmetatable({}, { __mode = "k" })

local CONTAINER_ORDER = {
    "bags", "reagent", "bank", "warband", "equipped", "mail", "auctions", "guild", "void",
}

local CONTAINER_LABELS = {
    bags = "WM_INV_LOC_BAGS",
    reagent = "WM_INV_LOC_REAGENT",
    bank = "WM_INV_LOC_BANK",
    warband = "WM_INV_LOC_WARBAND",
    equipped = "WM_INV_LOC_EQUIPPED",
    mail = "WM_INV_LOC_MAIL",
    auctions = "WM_INV_LOC_AUCTIONS",
    guild = "WM_INV_LOC_GUILD",
    void = "WM_INV_LOC_VOID",
}

local CATEGORY_ORDER = {
    "equipment", "consumable", "reagent", "quest", "container", "other", "junk",
}

local QUALITY_COLORS = {
    [0] = { 0.62, 0.62, 0.62 },
    [1] = { 0.92, 0.92, 0.92 },
    [2] = { 0.22, 0.78, 0.25 },
    [3] = { 0.25, 0.55, 0.95 },
    [4] = { 0.72, 0.38, 0.95 },
    [5] = { 1.0, 0.58, 0.15 },
    [6] = { 0.95, 0.83, 0.45 },
    [7] = { 0.35, 0.78, 0.92 },
}

local function GetL()
    return ns.L or {}
end

local function GetUI()
    local api = _G.WarbandMateAPI
    if api and api.GetUI then
        local ok, ui = pcall(api.GetUI, api)
        if ok and ui then
            return ui
        end
    end
    return ns.UI
end

local function GetService()
    local api = _G.WarbandMateAPI
    if api and type(api.GetService) == "function" then
        local ok, service = pcall(api.GetService, api, "items")
        if ok and service then
            return service
        end
    end
    return ns.ItemsService
end

local function GetPricesService()
    local api = _G.WarbandMateAPI
    if api and type(api.GetService) == "function" then
        local ok, service = pcall(api.GetService, api, "prices")
        if ok and service then
            return service
        end
    end
    return nil
end

local function GetProfessionsService()
    local api = _G.WarbandMateAPI
    if api and type(api.GetService) == "function" then
        local ok, service = pcall(api.GetService, api, "professions")
        if ok and service then
            return service
        end
    end
    return nil
end

local function GetItemDisplayName(itemID)
    itemID = tonumber(itemID)
    if not itemID or itemID <= 0 then
        return nil
    end
    local UI = GetUI()
    local Data = UI and UI.Data
    if Data and type(Data.ItemProfile) == "function" then
        local ok, profile = pcall(Data.ItemProfile, itemID, { detailedLevel = false })
        if ok and type(profile) == "table" and profile.resolved == true
            and type(profile.name) == "string" and profile.name ~= ""
        then
            return profile.name
        end
    end
    return nil
end

local function RecipeReagentSummary(recipe)
    local service = GetProfessionsService()
    if not service or type(service.GetRecipeReagents) ~= "function" then
        return nil
    end
    local ok, reagents = pcall(service.GetRecipeReagents, service, recipe)
    if not ok or type(reagents) ~= "table" or #reagents == 0 then
        return nil
    end
    local parts = {}
    local limit = 5
    local shown = math.min(#reagents, limit)
    for index = 1, shown do
        local reagent = reagents[index]
        if type(reagent) == "table" then
            parts[#parts + 1] = string.format("%s ×%d",
                tostring(reagent.name or ("#" .. tostring(reagent.itemID or "?"))),
                math.floor(tonumber(reagent.quantity) or 1))
        end
    end
    if #reagents > limit then
        parts[#parts + 1] = string.format("+%d", #reagents - limit)
    end
    if #parts == 0 then
        return nil
    end
    return table.concat(parts, ", ")
end

local function Notify(text)
    local api = _G.WarbandMateAPI
    if api and type(api.Print) == "function" then
        pcall(api.Print, api, tostring(text or ""))
    elseif ns.Print then
        ns:Print(tostring(text or ""))
    end
end

local function FormatMoney(copper)
    local hostUI = GetUI()
    if hostUI and type(hostUI.FormatMoney) == "function" then
        local ok, text = pcall(hostUI.FormatMoney, hostUI, copper)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    return tostring(math.floor(tonumber(copper) or 0))
end

local function ParsePositiveInt(text)
    local raw = tostring(text or ""):match("^%s*(.-)%s*$")
    if raw == "" then
        return nil
    end
    local value = tonumber(raw)
    if not value then
        return nil
    end
    value = math.floor(value)
    if value < 1 then
        return nil
    end
    return value
end

local function BigNumber(value)
    value = tonumber(value) or 0
    if value >= 100000000 then
        return string.format("%.2f亿", value / 100000000)
    end
    return tostring(math.floor(value + 0.5))
end

local function GetCursorItemID()
    if type(GetCursorInfo) ~= "function" then
        return nil
    end
    local ok, cursorType, first, second = pcall(GetCursorInfo)
    if not ok or cursorType ~= "item" then
        return nil
    end
    local function Extract(value)
        if type(value) == "number" and value > 0 then
            return math.floor(value)
        end
        if type(value) == "string" then
            local id = value:match("item:(%d+)")
            if id then
                return tonumber(id)
            end
            local numeric = tonumber(value)
            if numeric and numeric > 0 then
                return math.floor(numeric)
            end
        end
    end
    return Extract(first) or Extract(second)
end

local function GetQualityColor(UI, row, quality)
    if UI.Data and type(UI.Data.QualityColor) == "function" then
        local ok, color = pcall(UI.Data.QualityColor, tonumber(quality) or 1)
        if ok and type(color) == "table" and type(color[1]) == "number" then
            return color
        end
    end
    return QUALITY_COLORS[tonumber(quality) or 1] or QUALITY_COLORS[1]
end

local function ClassColor(classFile)
    local color = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if color and type(color.r) == "number" then
        return { color.r, color.g, color.b }
    end
    return nil
end

local function ExpansionName(id)
    local L = GetL()
    local numeric = tonumber(id)
    local fallback = string.format(
        L.WM_INV_EXPANSION_FALLBACK or "Expansion #%d", numeric or 0)
    local UI = GetUI()
    local Data = UI and UI.Data
    if Data and type(Data.ExpansionName) == "function" then
        local ok, text = pcall(Data.ExpansionName, numeric, fallback)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    return fallback
end

local REALM_COLOR_KEYS = { "accent", "good", "warn", "info" }

local function SearchRowColor(UI, row, colorByCharacter, colorByRealm, baseColor)
    if type(row) ~= "table" or row.kind == "recipe" then
        return baseColor
    end
    local chars = type(row.chars) == "table" and row.chars or nil
    if not chars or #chars == 0 then
        return baseColor
    end
    if colorByCharacter then
        local first = chars[1]
        local key = first.key or first.name
        local single = key ~= nil
        if single then
            for index = 2, #chars do
                local other = chars[index]
                if (other.key or other.name) ~= key then
                    single = false
                    break
                end
            end
        end
        if single then
            local color = ClassColor(first.classFile)
            if color then
                return color
            end
        end
    end
    if colorByRealm then
        local realm = chars[1].realm
        if type(realm) == "string" and realm ~= "" then
            local single = true
            for index = 2, #chars do
                if chars[index].realm ~= realm then
                    single = false
                    break
                end
            end
            if single then
                local hash = 0
                for index = 1, #realm do
                    hash = (hash * 31 + realm:byte(index)) % 1000003
                end
                local key = REALM_COLOR_KEYS[(hash % #REALM_COLOR_KEYS) + 1]
                local color = UI and UI:GetColor(key) or nil
                if color then
                    return color
                end
            end
        end
    end
    return baseColor
end

local function BreakdownText(L, entry)
    if type(entry) ~= "table" then
        return ""
    end
    local parts = {}
    for _, kind in ipairs(CONTAINER_ORDER) do
        local count = tonumber(entry[kind]) or 0
        if count > 0 then
            local key = CONTAINER_LABELS[kind]
            parts[#parts + 1] = string.format("%s %s", tostring(L[key] or kind), BigNumber(count))
        end
    end
    return table.concat(parts, ", ")
end

local function CurrencyIconMarkup(UI, entry, size)
    if not UI or type(UI.IconMarkup) ~= "function" or type(entry) ~= "table" then
        return ""
    end
    local icon = entry.icon or entry.iconFileID
    if icon == nil then
        return ""
    end
    local ok, markup = pcall(UI.IconMarkup, UI, icon, size or 16)
    if ok and type(markup) == "string" then
        return markup
    end
    return ""
end

local function CreateLineDetail(UI, parent, opts)
    opts = opts or {}
    local topOffset = opts.topOffset or 44
    local bottomOffset = opts.bottomOffset or 16
    local scroll, child = UI:CreateScrollFrame(parent, {
        rightInset = opts.rightInset or 20,
    })
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", parent, "TOPLEFT", opts.leftOffset or 16, -topOffset)
    scroll:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -(opts.rightInset or 24), bottomOffset)
    local width = opts.width or 404
    child:SetSize(width, 20)
    local detail = {
        scroll = scroll,
        content = child,
        labels = {},
        lines = {},
    }
    function detail:SetLines(lines)
        lines = lines or {}
        self.lines = lines
        local y = 0
        for index, line in ipairs(lines) do
            line = type(line) == "table" and line or { text = tostring(line) }
            local label = self.labels[index]
            if not label then
                label = UI:CreateLabel(child, {
                    kind = "body",
                    text = "",
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = 0,
                    y = 0,
                    width = width,
                    wrap = false,
                })
                self.labels[index] = label
            end
            label:ClearAllPoints()
            label:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
            label:SetWidth(width)
            label:SetText(tostring(line.text or ""))
            if line.color then
                UI:SetTextColor(label, line.color)
            else
                UI:SetTextColor(label, line.kind or "body")
            end
            label:Show()
            y = y + (tonumber(line.height) or 20)
        end
        for index = #lines + 1, #self.labels do
            self.labels[index]:Hide()
        end
        child:SetSize(width, math.max(20, y + 4))
        if scroll.SetVerticalScroll then
            scroll:SetVerticalScroll(0)
        end
    end
    return detail
end

-- 1. Item search view ---------------------------------------------------------
function Views.Search(panel, ctx)
    local UI = GetUI()
    local L = GetL()
    if not UI then
        return
    end

    panel.searchText = panel.searchText or ""
    panel.category = panel.category or "all"
    panel.sort = panel.sort or "count"
    panel.location = panel.location or "all"
    panel.minQuality = tonumber(panel.minQuality) or 0
    panel.equipLoc = panel.equipLoc or ""
    panel.minItemLevel = panel.minItemLevel or ""
    panel.maxItemLevel = panel.maxItemLevel or ""
    panel.includeRecipes = panel.includeRecipes == true
    panel.expansionFilter = tonumber(panel.expansionFilter)
    if panel.expansionFilter == nil then
        panel.expansionFilter = -1
    end
    panel.colorByCharacter = panel.colorByCharacter == true
    panel.colorByRealm = panel.colorByRealm == true
    panel.selectedItemID = panel.selectedItemID
    panel.selectedKey = panel.selectedKey

    local selected = nil
    local searchBox, categoryDropdown, sortDropdown
    local locationDropdown, qualityDropdown, slotDropdown, resetButton
    local minLevelInput, maxLevelInput, includeRecipesCheckbox
    local expansionDropdown, colorByCharacterCheckbox, colorByRealmCheckbox
    local statsLabel, listView, detail, addButton, statusLabel
    local expansionLabels = {}

    local left = UI:CreatePanel(panel, {
        variant = "transparent",
        width = 468,
        anchor = {
            { "TOPLEFT", panel, "TOPLEFT", 0, 0 },
            { "BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 0 },
        },
    })
    panel.left = left

    local right = UI:CreatePanel(panel, {
        variant = "panel",
        width = 456,
        x = 492,
        y = 0,
        point = "TOPLEFT",
        relativeTo = panel,
        relativePoint = "TOPLEFT",
        anchor = {
            { "TOPLEFT", panel, "TOPLEFT", 492, 0 },
            { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0 },
        },
    })
    panel.right = right

    local state = {}
    local function ApplyFilter()
        if state.apply then
            state.apply()
        end
    end

    searchBox = UI:CreateSearchBox(left, {
        width = 216,
        height = 24,
        x = 0,
        y = 0,
        placeholder = L.SEARCH_PLACEHOLDER,
        debounce = 0.08,
        onChange = function(text)
            panel.searchText = text or ""
            ApplyFilter()
        end,
        onEnter = function(text)
            panel.searchText = text or ""
            ApplyFilter()
        end,
    })
    left.searchInput = searchBox
    left.searchBox = searchBox
    panel.searchBox = searchBox

    local scanButton = UI:CreateButton(left, {
        text = L.RESCAN or L.WM_INV_SCAN,
        width = 96,
        height = 24,
        point = "TOPRIGHT",
        relativePoint = "TOPRIGHT",
        x = 0,
        y = 0,
        onClick = function()
            local service = GetService()
            if service and service.Scan then
                local okCall, scanOk, count = pcall(service.Scan, service)
                if okCall and scanOk and type(count) == "number" then
                    Notify(string.format(L.WM_INV_SCANNED or "%d", count))
                elseif not okCall or not scanOk then
                    Notify(string.format(L.WM_INV_SCAN_FAILED or "%s", tostring(okCall and count or scanOk)))
                end
            end
            ApplyFilter()
        end,
    })
    left.scanButton = scanButton
    panel.scanButton = scanButton

    local actionChoices = {
        { value = "tobank", text = L.WM_INV_ACTION_TO_BANK or L.WM_INV_TRANSFER_TO_BANK },
        { value = "frombank", text = L.WM_INV_ACTION_FROM_BANK or L.WM_INV_TRANSFER_FROM_BANK },
        { value = "towarband", text = L.WM_INV_ACTION_TO_WARBAND or L.WM_INV_TRANSFER_TO_WARBAND },
        { value = "fromwarband", text = L.WM_INV_ACTION_FROM_WARBAND or L.WM_INV_TRANSFER_FROM_WARBAND },
        { value = "toguild", text = L.WM_INV_ACTION_TO_GUILD or L.WM_INV_TRANSFER_TO_GUILD },
        { value = "fromguild", text = L.WM_INV_ACTION_FROM_GUILD or L.WM_INV_TRANSFER_FROM_GUILD },
        { value = "sortbags", text = L.WM_INV_ACTION_SORT_BAGS or L.WM_INV_SORT_BAGS },
        { value = "sortbank", text = L.WM_INV_ACTION_SORT_BANK or L.WM_INV_SORT_BANK },
        { value = "sortwarband", text = L.WM_INV_ACTION_SORT_WARBAND or L.WM_INV_SORT_WARBAND },
    }
    local actionDropdown
    actionDropdown = UI:CreateDropdown(left, {
        width = 132,
        height = 24,
        x = 224,
        y = 0,
        items = actionChoices,
        onChange = function(value)
            local actions = ns.InventoryActions
            if actions then
                if value == "sortbags" then
                    actions.Sort("bags")
                elseif value == "sortbank" then
                    actions.Sort("bank")
                elseif value == "sortwarband" then
                    actions.Sort("warband")
                elseif actions.Transfer then
                    actions.Transfer(value)
                end
            end
            if actionDropdown then
                actionDropdown:SetValue("__menu__", L.WM_INV_ACTION_MENU or L.WM_INV_SETTINGS_TRANSFER or "")
            end
        end,
    })
    actionDropdown:SetValue("__menu__", L.WM_INV_ACTION_MENU or L.WM_INV_SETTINGS_TRANSFER or "")
    left.actionDropdown = actionDropdown
    panel.actionDropdown = actionDropdown

    local function CategoryItems()
        local service = GetService()
        local items = {}
        items[#items + 1] = {
            value = "all",
            text = L.WM_INV_CATEGORY_ALL or "All",
        }
        for _, key in ipairs(CATEGORY_ORDER) do
            local label = service and service.GetCategoryLabel
                and service:GetCategoryLabel(key)
                or (L["WM_INV_CATEGORY_" .. string.upper(key)] or key)
            items[#items + 1] = { value = key, text = tostring(label) }
        end
        return items
    end

    categoryDropdown = UI:CreateDropdown(left, {
        width = 152,
        height = 24,
        x = 0,
        y = -32,
        items = CategoryItems,
        onChange = function(value)
            panel.category = value or "all"
            ApplyFilter()
        end,
    })
    local initialCategory = panel.category
    categoryDropdown:SetValue(initialCategory, initialCategory == "all"
        and (L.WM_INV_CATEGORY_ALL or "All")
        or tostring(GetService() and GetService().GetCategoryLabel
            and GetService():GetCategoryLabel(initialCategory) or initialCategory))
    left.categoryDropdown = categoryDropdown
    panel.categoryDropdown = categoryDropdown

    local sortChoices = {
        { value = "count", text = L.SORT_COUNT or "Count" },
        { value = "name", text = L.SORT_NAME or "Name" },
        { value = "quality", text = L.SORT_QUALITY or "Quality" },
        { value = "category", text = L.SORT_CATEGORY or "Category" },
        { value = "ilvl", text = L.SORT_ILVL or "Item level" },
    }
    local sortLabels = {}
    for _, choice in ipairs(sortChoices) do
        sortLabels[choice.value] = choice.text
    end
    sortDropdown = UI:CreateDropdown(left, {
        width = 160,
        height = 24,
        x = 158,
        y = -32,
        items = sortChoices,
        onChange = function(value)
            panel.sort = value or "count"
            ApplyFilter()
        end,
    })
    sortDropdown:SetValue(panel.sort, sortLabels[panel.sort] or L.SORT_COUNT or "Count")
    left.sortDropdown = sortDropdown
    panel.sortDropdown = sortDropdown

    statsLabel = UI:CreateLabel(left, {
        kind = "muted",
        text = "",
        x = 322,
        y = -38,
        width = 146,
        align = "right",
        wrap = false,
    })
    left.statsLabel = statsLabel
    panel.searchStats = statsLabel

    local locationOrder = { "all" }
    for _, kind in ipairs(CONTAINER_ORDER) do
        locationOrder[#locationOrder + 1] = kind
    end
    local locationLabels = {
        all = L.WM_INV_FILTER_ANY or L.WM_INV_CATEGORY_ALL or "Any",
    }
    local locationItems = {}
    for _, kind in ipairs(locationOrder) do
        local label = kind == "all"
            and (L.WM_INV_FILTER_ANY or L.WM_INV_CATEGORY_ALL or "Any")
            or tostring(L[CONTAINER_LABELS[kind]] or kind)
        locationLabels[kind] = label
        locationItems[#locationItems + 1] = { value = kind, text = label }
    end
    locationDropdown = UI:CreateDropdown(left, {
        width = 118,
        height = 24,
        x = 0,
        y = -64,
        items = locationItems,
        onChange = function(value)
            panel.location = value or "all"
            ApplyFilter()
        end,
    })
    locationDropdown:SetValue(panel.location, locationLabels[panel.location] or locationLabels.all)
    left.locationDropdown = locationDropdown
    panel.locationDropdown = locationDropdown

    local qualityChoices = {
        { value = 0, label = L.WM_INV_FILTER_ANY or L.WM_INV_CATEGORY_ALL or "Any" },
        { value = 2, label = L.WM_INV_QUALITY_2 or "Uncommon" },
        { value = 3, label = L.WM_INV_QUALITY_3 or "Rare" },
        { value = 4, label = L.WM_INV_QUALITY_4 or "Epic" },
        { value = 5, label = L.WM_INV_QUALITY_5 or "Legendary" },
        { value = 7, label = L.WM_INV_QUALITY_7 or "Heirloom" },
    }
    local qualityLabels = {}
    local qualityItems = {}
    for _, choice in ipairs(qualityChoices) do
        local text = choice.value == 0 and choice.label
            or string.format(L.WM_INV_FILTER_QUALITY_AT_LEAST or "Quality ≥ %s", choice.label)
        qualityLabels[choice.value] = text
        qualityItems[#qualityItems + 1] = { value = choice.value, text = text }
    end
    qualityDropdown = UI:CreateDropdown(left, {
        width = 106,
        height = 24,
        x = 124,
        y = -64,
        items = qualityItems,
        onChange = function(value)
            panel.minQuality = tonumber(value) or 0
            ApplyFilter()
        end,
    })
    qualityDropdown:SetValue(panel.minQuality, qualityLabels[panel.minQuality] or qualityLabels[0])
    left.qualityDropdown = qualityDropdown
    panel.qualityDropdown = qualityDropdown

    local slotOrder = {
        "", "HEAD", "SHOULDER", "CHEST", "WAIST", "LEGS", "FEET", "WRIST", "HANDS",
        "NECK", "BACK", "FINGER", "TRINKET", "MAINHAND", "OFFHAND", "HOLDABLE", "RANGED",
        "TABARD", "SHIRT",
    }
    local slotLabels = {
        [""] = L.WM_INV_FILTER_ANY or L.WM_INV_CATEGORY_ALL or "Any",
        HEAD = L.WM_INV_SLOT_HEAD or "Head",
        SHOULDER = L.WM_INV_SLOT_SHOULDER or "Shoulder",
        CHEST = L.WM_INV_SLOT_CHEST or "Chest",
        WAIST = L.WM_INV_SLOT_WAIST or "Waist",
        LEGS = L.WM_INV_SLOT_LEGS or "Legs",
        FEET = L.WM_INV_SLOT_FEET or "Feet",
        WRIST = L.WM_INV_SLOT_WRIST or "Wrist",
        HANDS = L.WM_INV_SLOT_HANDS or "Hands",
        NECK = L.WM_INV_SLOT_NECK or "Neck",
        BACK = L.WM_INV_SLOT_BACK or "Back",
        FINGER = L.WM_INV_SLOT_FINGER or "Finger",
        TRINKET = L.WM_INV_SLOT_TRINKET or "Trinket",
        MAINHAND = L.WM_INV_SLOT_MAINHAND or "Main hand",
        OFFHAND = L.WM_INV_SLOT_OFFHAND or "Off hand",
        HOLDABLE = L.WM_INV_SLOT_HOLDABLE or "Held in off-hand",
        RANGED = L.WM_INV_SLOT_RANGED or "Ranged",
        TABARD = L.WM_INV_SLOT_TABARD or "Tabard",
        SHIRT = L.WM_INV_SLOT_SHIRT or "Shirt",
    }
    local slotItems = {}
    for _, key in ipairs(slotOrder) do
        slotItems[#slotItems + 1] = { value = key, text = slotLabels[key] or key }
    end
    slotDropdown = UI:CreateDropdown(left, {
        width = 122,
        height = 24,
        x = 236,
        y = -64,
        items = slotItems,
        onChange = function(value)
            panel.equipLoc = type(value) == "string" and value or ""
            ApplyFilter()
        end,
    })
    slotDropdown:SetValue(panel.equipLoc, slotLabels[panel.equipLoc] or slotLabels[""])
    left.slotDropdown = slotDropdown
    panel.slotDropdown = slotDropdown

    minLevelInput = UI:CreateInput(left, {
        width = 130,
        height = 24,
        x = 0,
        y = -96,
        placeholder = L.WM_INV_FILTER_LEVEL_MIN or "Min item level",
        maxLetters = 4,
        value = panel.minItemLevel,
        onChange = function(text)
            panel.minItemLevel = text or ""
            ApplyFilter()
        end,
    })
    left.minLevelInput = minLevelInput
    panel.minLevelInput = minLevelInput

    maxLevelInput = UI:CreateInput(left, {
        width = 130,
        height = 24,
        x = 136,
        y = -96,
        placeholder = L.WM_INV_FILTER_LEVEL_MAX or "Max item level",
        maxLetters = 4,
        value = panel.maxItemLevel,
        onChange = function(text)
            panel.maxItemLevel = text or ""
            ApplyFilter()
        end,
    })
    left.maxLevelInput = maxLevelInput
    panel.maxLevelInput = maxLevelInput

    includeRecipesCheckbox = UI:CreateCheckbox(left, {
        size = 18,
        x = 274,
        y = -99,
        text = L.WM_INV_FILTER_RECIPES or "Include recipes",
        labelWidth = 120,
        checked = panel.includeRecipes == true,
        onChange = function(checked)
            panel.includeRecipes = checked and true or false
            ApplyFilter()
        end,
        tooltip = {
            title = L.WM_INV_FILTER_RECIPES or "Include recipes",
            description = L.WM_INV_FILTER_RECIPES_DESC
                or "Also list recipes learned by your warband when searching.",
            width = 260,
        },
    })
    left.includeRecipesCheckbox = includeRecipesCheckbox
    panel.includeRecipesCheckbox = includeRecipesCheckbox

    local expansionItems = {
        { value = -1, text = L.WM_INV_FILTER_ANY or L.WM_INV_CATEGORY_ALL or "Any" },
    }
    expansionLabels[-1] = expansionItems[1].text
    for expansionID = 0, 12 do
        local label = ExpansionName(expansionID)
        expansionLabels[expansionID] = label
        expansionItems[#expansionItems + 1] = {
            value = expansionID,
            text = label,
        }
    end
    expansionDropdown = UI:CreateDropdown(left, {
        width = 156,
        height = 24,
        x = 0,
        y = -128,
        items = expansionItems,
        onChange = function(value)
            panel.expansionFilter = tonumber(value) or -1
            ApplyFilter()
        end,
    })
    expansionDropdown:SetValue(panel.expansionFilter,
        expansionLabels[panel.expansionFilter] or expansionLabels[-1])
    left.expansionDropdown = expansionDropdown
    panel.expansionDropdown = expansionDropdown

    colorByCharacterCheckbox = UI:CreateCheckbox(left, {
        size = 18,
        x = 166,
        y = -131,
        text = L.WM_INV_FILTER_COLOR_CHARACTER or "Character colors",
        labelWidth = 126,
        checked = panel.colorByCharacter == true,
        onChange = function(checked)
            panel.colorByCharacter = checked and true or false
            ApplyFilter()
        end,
        tooltip = {
            title = L.WM_INV_FILTER_COLOR_CHARACTER or "Character colors",
            description = L.WM_INV_FILTER_COLOR_CHARACTER_DESC
                or "Color an item result by its holder's class when only one character holds it.",
            width = 280,
        },
    })
    left.colorByCharacterCheckbox = colorByCharacterCheckbox
    panel.colorByCharacterCheckbox = colorByCharacterCheckbox

    colorByRealmCheckbox = UI:CreateCheckbox(left, {
        size = 18,
        x = 300,
        y = -131,
        text = L.WM_INV_FILTER_COLOR_REALM or "Realm colors",
        labelWidth = 116,
        checked = panel.colorByRealm == true,
        onChange = function(checked)
            panel.colorByRealm = checked and true or false
            ApplyFilter()
        end,
        tooltip = {
            title = L.WM_INV_FILTER_COLOR_REALM or "Realm colors",
            description = L.WM_INV_FILTER_COLOR_REALM_DESC
                or "Color an item result by a stable realm color when all holders are on one realm.",
            width = 280,
        },
    })
    left.colorByRealmCheckbox = colorByRealmCheckbox
    panel.colorByRealmCheckbox = colorByRealmCheckbox

    resetButton = UI:CreateButton(left, {
        text = L.WM_INV_FILTER_RESET or L.SHOP_CLEAR or "Reset",
        width = 70,
        height = 24,
        x = 366,
        y = -64,
        onClick = function()
            panel.location = "all"
            panel.minQuality = 0
            panel.equipLoc = ""
            panel.minItemLevel = ""
            panel.maxItemLevel = ""
            panel.includeRecipes = false
            panel.expansionFilter = -1
            panel.colorByCharacter = false
            panel.colorByRealm = false
            panel.category = "all"
            panel.searchText = ""
            if searchBox and searchBox.SetText then
                searchBox:SetText("")
            end
            if categoryDropdown then
                categoryDropdown:SetValue("all", L.WM_INV_CATEGORY_ALL or "All")
            end
            if locationDropdown then
                locationDropdown:SetValue("all", locationLabels.all)
            end
            if qualityDropdown then
                qualityDropdown:SetValue(0, qualityLabels[0])
            end
            if slotDropdown then
                slotDropdown:SetValue("", slotLabels[""])
            end
            if minLevelInput then
                minLevelInput:SetText("")
            end
            if maxLevelInput then
                maxLevelInput:SetText("")
            end
            if includeRecipesCheckbox then
                includeRecipesCheckbox:SetChecked(false)
            end
            if expansionDropdown then
                expansionDropdown:SetValue(-1, expansionLabels[-1])
            end
            if colorByCharacterCheckbox then
                colorByCharacterCheckbox:SetChecked(false)
            end
            if colorByRealmCheckbox then
                colorByRealmCheckbox:SetChecked(false)
            end
            ApplyFilter()
        end,
    })
    left.resetFiltersButton = resetButton
    panel.resetFiltersButton = resetButton

    local listHolder = UI:CreatePanel(left, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", left, "TOPLEFT", 0, -162 },
            { "BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, 0 },
        },
    })
    left.listHolder = listHolder

    local function SelectEntry(entry, index)
        selected = entry
        panel.selectedKey = entry and entry.key or nil
        panel.selectedItemID = entry and entry.kind ~= "recipe" and entry.itemID or nil
        if entry and index and listView then
            listView:Select(index)
        end
        state.select(entry)
    end

    listView = UI:CreateList(listHolder, {
        name = "inventory.search",
        virtual = true,
        overscan = 4,
        rowHeight = 26,
        rowWidth = 440,
        emptyText = L.EMPTY_INVENTORY or L.WM_INV_SEARCH_EMPTY,
        onSelect = function(entry, index)
            SelectEntry(entry, index)
        end,
        onBind = function(row, entry, index)
            if not row.itemButton then
                row.itemButton = UI:CreateItemButton(row, {
                    size = 18,
                    showCount = false,
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 4,
                    y = 0,
                    onClick = function()
                        if row.entry then
                            local foundIndex = index
                            for i, candidate in ipairs(panel.searchResults or {}) do
                                if candidate == row.entry then
                                    foundIndex = i
                                    break
                                end
                            end
                            SelectEntry(row.entry, foundIndex)
                        end
                    end,
                })
            end
            if not row.nameText then
                row.nameText = UI:CreateLabel(row, {
                    kind = "value",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 26,
                    y = 0,
                    width = 208,
                    wrap = false,
                })
            end
            if not row.countText then
                row.countText = UI:CreateLabel(row, {
                    kind = "value",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 238,
                    y = 0,
                    width = 78,
                    align = "right",
                    wrap = false,
                })
                UI:SetTextColor(row.countText, "good")
            end
            if not row.locText then
                row.locText = UI:CreateLabel(row, {
                    kind = "secondary",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 324,
                    y = 0,
                    width = 112,
                    wrap = false,
                })
            end
            if entry then
                row.entry = entry
                if entry.kind == "recipe" then
                    row.itemButton:SetItem({
                        id = (tonumber(entry.itemID) and tonumber(entry.itemID) > 0) and entry.itemID or 0,
                        name = entry.name,
                        icon = entry.icon,
                        quality = entry.quality,
                        count = entry.learned,
                    })
                    row.nameText:SetText(tostring(entry.name or ("#" .. tostring(entry.recipeID or ""))))
                    UI:SetTextColor(row.nameText, "accent")
                    row.countText:SetText(tostring(tonumber(entry.learned) or #(entry.chars or {}) or 0))
                    row.locText:SetText(tostring(entry.profession
                        or L.WM_INV_SEARCH_RECIPE_META or "Recipe"))
                else
                    row.itemButton:SetItem({
                        id = entry.itemID,
                        name = entry.name,
                        icon = entry.icon,
                        quality = entry.quality,
                        count = entry.total,
                    })
                    row.nameText:SetText(tostring(entry.name or ("#" .. tostring(entry.itemID or ""))))
                    local baseColor = GetQualityColor(UI, entry, entry.quality)
                    UI:SetTextColor(row.nameText, SearchRowColor(UI, entry,
                        panel.colorByCharacter == true, panel.colorByRealm == true, baseColor))
                    row.countText:SetText(BigNumber(entry.total or 0))
                    local kinds = BreakdownText(L, entry)
                    row.locText:SetText(kinds ~= "" and kinds or (L.NO_LOCATIONS or "None"))
                end
            else
                row.entry = nil
            end
        end,
    })
    left.listView = listView
    panel.searchList = listView

    UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = L.WM_INV_SEARCH_DETAIL_TITLE or L.DETAIL_TITLE,
        x = 16,
        y = -14,
        width = 424,
        wrap = false,
    })

    detail = CreateLineDetail(UI, right, {
        topOffset = 44,
        bottomOffset = 58,
        leftOffset = 16,
        rightInset = 24,
        width = 400,
    })
    right.searchDetail = detail
    panel.searchDetail = detail

    addButton = UI:CreateButton(right, {
        text = L.ADD_SHOPPING,
        width = 148,
        height = 24,
        point = "BOTTOMLEFT",
        relativePoint = "BOTTOMLEFT",
        x = 16,
        y = 16,
        onClick = function()
            local service = GetService()
            if not service or not selected then
                return
            end
            local ok, target = service:AdjustShoppingTarget(selected.itemID, 1)
            if ok then
                local name = selected.name or ("#" .. tostring(selected.itemID))
                local message = string.format(L.WM_INV_SHOP_ADDED or "%s",
                    tostring(name), tonumber(target) or 1)
                statusLabel:SetText(message)
                UI:SetTextColor(statusLabel, "good")
            else
                statusLabel:SetText(L.SHOP_INVALID or "")
                UI:SetTextColor(statusLabel, "bad")
            end
        end,
    })
    right.addButton = addButton
    panel.searchAddButton = addButton

    statusLabel = UI:CreateLabel(right, {
        kind = "muted",
        text = "",
        point = "BOTTOMLEFT",
        relativePoint = "BOTTOMLEFT",
        x = 176,
        y = 22,
        width = 260,
        wrap = false,
    })
    right.statusLabel = statusLabel
    panel.searchStatus = statusLabel

    local function ShowDetail(row)
        if not row then
            if addButton and type(addButton.SetEnabled) == "function" then
                addButton:SetEnabled(true)
            end
            detail:SetLines({
                { text = L.WM_INV_SEARCH_SELECT or L.SELECT_ITEM_HINT, color = "muted" },
            })
            return
        end
        if row.kind == "recipe" then
            if addButton and type(addButton.SetEnabled) == "function" then
                addButton:SetEnabled(false)
            end
            local lines = {
                {
                    text = tostring(row.name or ("#" .. tostring(row.recipeID or ""))),
                    color = "accent",
                },
            }
            if row.recipeID then
                lines[#lines + 1] = {
                    text = string.format(L.WM_INV_SEARCH_RECIPE_ID or "Recipe ID: %d",
                        tonumber(row.recipeID) or 0),
                }
            end
            lines[#lines + 1] = {
                text = string.format(L.WM_INV_SEARCH_RECIPE_PROFESSION or "Profession: %s",
                    tostring(row.profession or "?")),
                color = "section",
            }
            if row.itemID then
                local outputName = GetItemDisplayName(row.itemID)
                lines[#lines + 1] = {
                    text = string.format(L.WM_INV_SEARCH_RECIPE_OUTPUT or "Output item: %s",
                        outputName or ("#" .. tostring(row.itemID))),
                }
            end
            local names = {}
            for _, char in ipairs(row.chars or {}) do
                if type(char) == "table" then
                    local name = tostring(char.charName or char.name or char.charKey or "?")
                    if char.charRealm and char.charRealm ~= "" then
                        name = name .. "-" .. char.charRealm
                    end
                    names[#names + 1] = name
                    if #names >= 6 then
                        break
                    end
                end
            end
            lines[#lines + 1] = {
                text = string.format(L.WM_INV_SEARCH_RECIPE_LEARNED or "Learned by: %s",
                    #names > 0 and table.concat(names, ", ")
                    or (L.WM_INV_SEARCH_RECIPE_EMPTY or "None")),
                color = #names > 0 and "text" or "muted",
            }
            local reagentText = RecipeReagentSummary(row)
            if reagentText then
                lines[#lines + 1] = {
                    text = string.format(L.WM_INV_SEARCH_RECIPE_REAGENTS or "Reagents: %s",
                        reagentText),
                    color = "muted",
                }
            end
            detail:SetLines(lines)
            return
        end
        if addButton and type(addButton.SetEnabled) == "function" then
            addButton:SetEnabled(true)
        end
        local quality = tonumber(row.quality) or 1
        local lines = {}
        lines[#lines + 1] = {
            text = tostring(row.name or ("#" .. tostring(row.itemID or ""))),
            color = GetQualityColor(UI, row, quality),
        }
        lines[#lines + 1] = { text = string.format(L.WM_INV_DETAIL_ID, tonumber(row.itemID) or 0) }
        lines[#lines + 1] = {
            text = string.format(L.WM_INV_DETAIL_TOTAL, tonumber(row.total) or 0),
            color = "good",
        }
        local breakdown = BreakdownText(L, row)
        if breakdown ~= "" then
            lines[#lines + 1] = { text = breakdown, color = "accent" }
        end
        local service = GetService()
        lines[#lines + 1] = {
            text = string.format(L.WM_INV_DETAIL_CATEGORY,
                service and service.GetCategoryLabel and service:GetCategoryLabel(row.category)
                or tostring(row.category or "other")),
        }
        lines[#lines + 1] = {
            text = string.format(L.WM_INV_DETAIL_QUALITY,
                service and service.GetQualityLabel and service:GetQualityLabel(row.quality)
                or tostring(row.quality or 0)),
        }
        if tonumber(row.expansionID) ~= nil then
            lines[#lines + 1] = {
                text = string.format(L.WM_INV_DETAIL_EXPANSION or "Expansion: %s",
                    ExpansionName(row.expansionID)),
            }
        end
        if tonumber(row.itemLevel) and tonumber(row.itemLevel) > 0 then
            lines[#lines + 1] = {
                text = string.format(L.WM_INV_DETAIL_ILVL, tonumber(row.itemLevel)),
            }
        end
        if tonumber(row.sellPrice) and tonumber(row.sellPrice) > 0 then
            lines[#lines + 1] = {
                text = string.format(L.WM_INV_DETAIL_SELL, FormatMoney(row.sellPrice)),
            }
        end
        local prices = GetPricesService()
        if prices and type(prices.Get) == "function" then
            local ok, entry = pcall(prices.Get, prices, row.itemID, nil)
            if ok and type(entry) == "table" and type(entry.price) == "number" and entry.price > 0 then
                local source = type(entry.source) == "string" and entry.source ~= ""
                    and entry.source or (L.DETAIL_MARKET_UNKNOWN or "?")
                lines[#lines + 1] = {
                    text = string.format(L.DETAIL_MARKET or "%s (%s)",
                        FormatMoney(entry.price), tostring(source)),
                    color = "accent",
                }
            end
        end
        lines[#lines + 1] = {
            text = L.WM_INV_DETAIL_CHARS or L.DETAIL_LOCATIONS,
            color = "section",
        }
        local chars = row.chars or {}
        if #chars == 0 then
            lines[#lines + 1] = { text = L.WM_INV_DETAIL_NO_CHARS, color = "muted" }
        else
            for _, char in ipairs(chars) do
                local name = tostring(char.name or char.key or "?")
                if char.realm and char.realm ~= "" then
                    name = name .. "-" .. char.realm
                end
                local parts = BreakdownText(L, char)
                local text
                if parts == "" then
                    text = string.format(L.WM_INV_DETAIL_CHAR_LINE_PLAIN,
                        name, tonumber(char.count) or 0)
                else
                    text = string.format(L.WM_INV_DETAIL_CHAR_LINE,
                        name, tonumber(char.count) or 0, parts)
                end
                lines[#lines + 1] = { text = text, color = ClassColor(char.classFile) }
            end
        end
        local guilds = row.guilds or {}
        if #guilds > 0 then
            lines[#lines + 1] = {
                text = L.WM_INV_DETAIL_GUILDS or L.GUILD_TITLE,
                color = "section",
            }
            for _, guild in ipairs(guilds) do
                local name = tostring(guild.name or guild.key or "?")
                if guild.realm and guild.realm ~= "" then
                    name = name .. "-" .. guild.realm
                end
                lines[#lines + 1] = {
                    text = string.format(L.WM_INV_DETAIL_GUILD_LINE,
                        name, tonumber(guild.count) or 0),
                }
            end
        end
        detail:SetLines(lines)
    end

    local function RefreshList()
        local service = GetService()
        local entries = {}
        if service and service.Query then
            local ok, result = pcall(service.Query, service, {
                search = panel.searchText or "",
                category = panel.category or "all",
                sort = panel.sort or "count",
                location = panel.location or "all",
                minQuality = tonumber(panel.minQuality) or 0,
                equipLoc = panel.equipLoc or "",
                minItemLevel = tonumber(panel.minItemLevel),
                maxItemLevel = tonumber(panel.maxItemLevel),
                expansionID = tonumber(panel.expansionFilter),
            })
            if ok and type(result) == "table" then
                entries = result
            end
        elseif service and service.Search then
            local ok, result = pcall(service.Search, service, panel.searchText or "")
            if ok and type(result) == "table" then
                entries = result
            end
        end
        local searchText = type(panel.searchText) == "string" and panel.searchText or ""
        local trimmedSearch = (searchText:gsub("^%s+", ""):gsub("%s+$", ""))
        if panel.includeRecipes and trimmedSearch ~= "" then
            local professions = GetProfessionsService()
            if professions and type(professions.SearchRecipes) == "function" then
                local okRecipes, recipes = pcall(professions.SearchRecipes, professions,
                    trimmedSearch, { limit = 60 })
                if okRecipes and type(recipes) == "table" then
                    for _, recipe in ipairs(recipes) do
                        entries[#entries + 1] = recipe
                    end
                end
            end
        end
        panel.searchResults = entries
        listView:SetData(entries)
        local totalTypes = 0
        if service and service.GetAggregatedList then
            local ok, all = pcall(service.GetAggregatedList, service)
            if ok and type(all) == "table" then
                totalTypes = #all
            end
        end
        statsLabel:SetText(string.format(L.SEARCH_STATS or "%d / %d", totalTypes, #entries))

        local foundIndex
        if panel.selectedKey then
            for index, entry in ipairs(entries) do
                if entry.key == panel.selectedKey then
                    foundIndex = index
                    break
                end
            end
        end
        if not foundIndex and panel.selectedItemID then
            for index, entry in ipairs(entries) do
                if entry.kind ~= "recipe" and entry.itemID == panel.selectedItemID then
                    foundIndex = index
                    break
                end
            end
        end
        if foundIndex then
            selected = entries[foundIndex]
            panel.selectedKey = selected.key
            panel.selectedItemID = selected.kind ~= "recipe" and selected.itemID or nil
            listView:Select(foundIndex)
            ShowDetail(selected)
        elseif #entries > 0 then
            selected = entries[1]
            panel.selectedKey = selected.key
            panel.selectedItemID = selected.kind ~= "recipe" and selected.itemID or nil
            listView:Select(1)
            ShowDetail(selected)
        else
            selected = nil
            panel.selectedKey = nil
            panel.selectedItemID = nil
            ShowDetail(nil)
        end
    end

    state = {
        apply = function()
            RefreshList()
        end,
        refresh = function()
            RefreshList()
        end,
        select = ShowDetail,
    }
    states[panel] = state

    ShowDetail(nil)
    RefreshList()
end

function Views.RefreshSearch(panel, ctx)
    local state = states[panel]
    if state and state.refresh then
        state.refresh()
    end
end

-- 2. Currency view ------------------------------------------------------------
function Views.Currency(panel, ctx)
    local UI = GetUI()
    local L = GetL()
    if not UI then
        return
    end

    panel.selectedCurrencyID = panel.selectedCurrencyID

    local statsLabel, listView, detail

    local left = UI:CreatePanel(panel, {
        variant = "transparent",
        width = 468,
        anchor = {
            { "TOPLEFT", panel, "TOPLEFT", 0, 0 },
            { "BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 0 },
        },
    })
    panel.currencyLeft = left

    local right = UI:CreatePanel(panel, {
        variant = "panel",
        width = 456,
        anchor = {
            { "TOPLEFT", panel, "TOPLEFT", 492, 0 },
            { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0 },
        },
    })
    panel.currencyRight = right

    statsLabel = UI:CreateLabel(left, {
        kind = "muted",
        text = "",
        x = 0,
        y = -6,
        width = 340,
        wrap = false,
    })
    panel.currencyStats = statsLabel

    local refreshButton = UI:CreateButton(left, {
        text = L.REFRESH or L.WM_INV_SCAN,
        width = 92,
        height = 24,
        point = "TOPRIGHT",
        relativePoint = "TOPRIGHT",
        x = 0,
        y = 0,
        onClick = function()
            local service = GetService()
            if service and service.ScanCurrencies then
                pcall(service.ScanCurrencies, service)
            end
            local state = states[panel]
            if state and state.refresh then
                state.refresh()
            end
        end,
    })
    panel.currencyRefresh = refreshButton

    local listHolder = UI:CreatePanel(left, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", left, "TOPLEFT", 0, -34 },
            { "BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, 0 },
        },
    })
    panel.currencyHolder = listHolder

    local function RefreshDetail()
        local service = GetService()
        local summary = service and service.GetCurrencySummary
            and panel.selectedCurrencyID
            and service:GetCurrencySummary(panel.selectedCurrencyID) or nil
        if not summary then
            detail:SetLines({
                { text = L.WM_INV_CURRENCY_SELECT or L.SELECT_ITEM_HINT, color = "muted" },
            })
            return
        end
        local currencyName = tostring(summary.name or ("#" .. tostring(summary.currencyID or "")))
        local iconMarkup = CurrencyIconMarkup(UI, summary, 16)
        if iconMarkup ~= "" then
            currencyName = iconMarkup .. " " .. currencyName
        end
        local lines = {
            { text = currencyName, color = "section" },
            { text = string.format(L.WM_INV_DETAIL_CURRENCY_ID or L.WM_INV_DETAIL_ID,
                tonumber(summary.currencyID) or 0) },
            { text = string.format(L.WM_INV_DETAIL_TOTAL, tonumber(summary.total) or 0), color = "good" },
        }
        if summary.accountWide then
            lines[#lines + 1] = {
                text = L.WM_INV_DETAIL_ACCOUNT_WIDE or L.DETAIL_ACCOUNT_WIDE,
                color = "info",
            }
        else
            lines[#lines + 1] = { text = L.WM_INV_DETAIL_CHARS or L.DETAIL_LOCATIONS, color = "section" }
            local chars = summary.chars or {}
            if #chars == 0 then
                lines[#lines + 1] = { text = L.WM_INV_DETAIL_NO_CHARS, color = "muted" }
            else
                for _, char in ipairs(chars) do
                    local name = tostring(char.name or char.key or "?")
                    if char.realm and char.realm ~= "" then
                        name = name .. "-" .. char.realm
                    end
                    lines[#lines + 1] = {
                        text = string.format(L.WM_INV_DETAIL_CHAR_LINE_PLAIN,
                            name, tonumber(char.quantity or char.count) or 0),
                        color = ClassColor(char.classFile),
                    }
                end
            end
        end
        detail:SetLines(lines)
    end

    UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = L.WM_INV_CURRENCY_DETAIL_TITLE or L.CURRENCY_TITLE,
        x = 16,
        y = -14,
        width = 424,
        wrap = false,
    })

    detail = CreateLineDetail(UI, right, {
        topOffset = 44,
        bottomOffset = 16,
        leftOffset = 16,
        rightInset = 24,
        width = 400,
    })
    right.currencyDetail = detail
    panel.currencyDetail = detail

    local function SelectCurrency(entry, index)
        if not entry then
            return
        end
        panel.selectedCurrencyID = entry.currencyID
        if index and listView then
            listView:Select(index)
        end
        RefreshDetail()
    end

    listView = UI:CreateList(listHolder, {
        rowHeight = 26,
        rowWidth = 440,
        emptyText = L.EMPTY_CURRENCIES or L.WM_INV_CURRENCY_EMPTY,
        onSelect = function(entry, index)
            SelectCurrency(entry, index)
        end,
        onBind = function(row, entry, index)
            if not row.icon then
                row.icon = UI:CreateIcon(row, {
                    size = 16,
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 8,
                    y = 0,
                })
            end
            if not row.nameText then
                row.nameText = UI:CreateLabel(row, {
                    kind = "value",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 30,
                    y = 0,
                    width = 248,
                    wrap = false,
                })
            end
            if not row.wideText then
                row.wideText = UI:CreateLabel(row, {
                    kind = "info",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 286,
                    y = 0,
                    width = 80,
                    align = "right",
                    wrap = false,
                })
            end
            if not row.countText then
                row.countText = UI:CreateLabel(row, {
                    kind = "value",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 374,
                    y = 0,
                    width = 62,
                    align = "right",
                    wrap = false,
                })
                UI:SetTextColor(row.countText, "good")
            end
            if entry then
                row.entry = entry
                row.icon:SetIcon(entry.icon or entry.iconFileID)
                row.nameText:SetText(tostring(entry.name or ("#" .. tostring(entry.currencyID or ""))))
                row.wideText:SetText(entry.accountWide
                    and (L.WM_INV_DETAIL_ACCOUNT_WIDE or L.DETAIL_ACCOUNT_WIDE) or "")
                row.countText:SetText(BigNumber(entry.total or 0))
            else
                row.entry = nil
                row.icon:SetIcon(nil)
                row.nameText:SetText("")
                row.wideText:SetText("")
                row.countText:SetText("")
            end
        end,
    })
    panel.currencyList = listView

    local function Refresh()
        local service = GetService()
        local entries = {}
        if service and service.GetCurrencies then
            local ok, currencies = pcall(service.GetCurrencies, service)
            if ok and type(currencies) == "table" then
                for _, row in ipairs(currencies) do
                    entries[#entries + 1] = row
                end
            end
        end
        table.sort(entries, function(a, b)
            if (tonumber(a.total) or 0) ~= (tonumber(b.total) or 0) then
                return (tonumber(a.total) or 0) > (tonumber(b.total) or 0)
            end
            return tostring(a.name or "") < tostring(b.name or "")
        end)
        panel.currencyResults = entries
        listView:SetData(entries)
        statsLabel:SetText(string.format(L.CURRENCY_STATS or "%d", #entries))
        local selectedIndex
        if panel.selectedCurrencyID then
            for index, row in ipairs(entries) do
                if row.currencyID == panel.selectedCurrencyID then
                    selectedIndex = index
                    break
                end
            end
        end
        if selectedIndex then
            listView:Select(selectedIndex)
        elseif #entries > 0 then
            panel.selectedCurrencyID = entries[1].currencyID
            listView:Select(1)
        else
            panel.selectedCurrencyID = nil
        end
        RefreshDetail()
    end

    states[panel] = { refresh = Refresh }
    Refresh()
end

function Views.RefreshCurrency(panel, ctx)
    local state = states[panel]
    if state and state.refresh then
        state.refresh()
    end
end

-- 3. Guild bank view ----------------------------------------------------------
function Views.Guild(panel, ctx)
    local UI = GetUI()
    local L = GetL()
    if not UI then
        return
    end

    panel.selectedGuildKey = panel.selectedGuildKey
    panel.guildMinQuality = tonumber(panel.guildMinQuality) or 0
    panel.guildSelectedTab = tonumber(panel.guildSelectedTab) or 0

    local function FormatVisitTime(timestamp)
        timestamp = tonumber(timestamp) or 0
        if timestamp <= 0 then
            return L.WM_INV_NEVER or "·"
        end
        if type(date) == "function" then
            local ok, text = pcall(date, "%Y-%m-%d %H:%M", timestamp)
            if ok and type(text) == "string" and text ~= "" then
                return text
            end
        end
        return tostring(math.floor(timestamp))
    end

    local statsLabel, guildList, itemList, detailText

    local left = UI:CreatePanel(panel, {
        variant = "transparent",
        width = 468,
        anchor = {
            { "TOPLEFT", panel, "TOPLEFT", 0, 0 },
            { "BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 0 },
        },
    })
    panel.guildLeft = left

    local right = UI:CreatePanel(panel, {
        variant = "panel",
        width = 456,
        anchor = {
            { "TOPLEFT", panel, "TOPLEFT", 492, 0 },
            { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0 },
        },
    })
    panel.guildRight = right

    statsLabel = UI:CreateLabel(left, {
        kind = "muted",
        text = "",
        x = 0,
        y = -6,
        width = 440,
        wrap = false,
    })
    panel.guildStats = statsLabel

    local listHolder = UI:CreatePanel(left, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", left, "TOPLEFT", 0, -34 },
            { "BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, 0 },
        },
    })
    panel.guildHolder = listHolder

    UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = L.WM_INV_GUILD_DETAIL_TITLE or L.GUILD_TITLE,
        x = 16,
        y = -14,
        width = 424,
        wrap = false,
    })

    detailText = UI:CreateLabel(right, {
        kind = "value",
        text = L.WM_INV_GUILD_DETAIL_EMPTY or L.EMPTY_GUILD,
        x = 16,
        y = -44,
        width = 424,
        wrap = true,
    })
    right.guildDetailText = detailText
    panel.guildDetailText = detailText

    local qualityChoices = {
        { value = 0, label = L.WM_INV_FILTER_ANY or L.WM_INV_CATEGORY_ALL or "Any" },
        { value = 2, label = L.WM_INV_QUALITY_2 or "Uncommon" },
        { value = 3, label = L.WM_INV_QUALITY_3 or "Rare" },
        { value = 4, label = L.WM_INV_QUALITY_4 or "Epic" },
        { value = 5, label = L.WM_INV_QUALITY_5 or "Legendary" },
        { value = 7, label = L.WM_INV_QUALITY_7 or "Heirloom" },
    }
    local qualityLabels = {}
    local qualityItems = {}
    for _, choice in ipairs(qualityChoices) do
        local text = choice.value == 0 and choice.label
            or string.format(L.WM_INV_FILTER_QUALITY_AT_LEAST or "Quality ≥ %s", choice.label)
        qualityLabels[choice.value] = text
        qualityItems[#qualityItems + 1] = { value = choice.value, text = text }
    end
    local qualityDropdown = UI:CreateDropdown(right, {
        width = 160,
        height = 24,
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = 16,
        y = -76,
        items = qualityItems,
        onChange = function(value)
            panel.guildMinQuality = tonumber(value) or 0
            if panel.RefreshGuildItems then
                panel.RefreshGuildItems()
            end
        end,
    })
    qualityDropdown:SetValue(panel.guildMinQuality,
        qualityLabels[panel.guildMinQuality] or qualityLabels[0])
    right.guildQualityDropdown = qualityDropdown
    panel.guildQualityDropdown = qualityDropdown
    if type(UI.AttachTooltip) == "function" then
        pcall(UI.AttachTooltip, UI, qualityDropdown, {
            title = L.WM_INV_FILTER_QUALITY or "Quality",
            description = L.WM_INV_GUILD_QUALITY_FILTER
                or "Filter guild bank items by quality.",
            width = 260,
        })
    end

    panel.guildTabItems = {
        { value = 0, text = L.WM_INV_GUILD_TAB_ALL or "All tabs" },
    }
    local tabDropdown = UI:CreateDropdown(right, {
        width = 200,
        height = 24,
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = 184,
        y = -76,
        items = function()
            return panel.guildTabItems or {}
        end,
        onChange = function(value)
            panel.guildSelectedTab = tonumber(value) or 0
            if panel.RefreshGuildItems then
                panel.RefreshGuildItems()
            end
        end,
    })
    tabDropdown:SetValue(0, L.WM_INV_GUILD_TAB_ALL or "All tabs")
    right.guildTabDropdown = tabDropdown
    panel.guildTabDropdown = tabDropdown
    if type(UI.AttachTooltip) == "function" then
        pcall(UI.AttachTooltip, UI, tabDropdown, {
            title = L.WM_INV_GUILD_TAB_FILTER_TITLE or "Guild bank tab",
            description = L.WM_INV_GUILD_TAB_FILTER
                or "Filter guild bank items by tab.",
            width = 260,
        })
    end

    local function UpdateGuildTabDropdown(selectedGuild)
        local allLabel = L.WM_INV_GUILD_TAB_ALL or "All tabs"
        local items = { { value = 0, text = allLabel } }
        local labels = { [0] = allLabel }
        local tabs = selectedGuild and type(selectedGuild.tabs) == "table"
            and selectedGuild.tabs or {}
        for position, tab in ipairs(tabs) do
            if type(tab) == "table" then
                local index = tonumber(tab.index) or position
                local name = type(tab.name) == "string" and tab.name or ""
                if name == "" then
                    name = string.format(L.WM_INV_GUILD_TAB or "Tab %d", index)
                end
                items[#items + 1] = { value = index, text = name }
                labels[index] = name
            end
        end
        local active = tonumber(panel.guildSelectedTab) or 0
        if not labels[active] then
            active = 0
            panel.guildSelectedTab = 0
        end
        panel.guildTabItems = items
        if tabDropdown then
            tabDropdown:SetValue(active, labels[active] or allLabel)
        end
    end

    local itemHolder = UI:CreatePanel(right, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", right, "TOPLEFT", 16, -112 },
            { "BOTTOMRIGHT", right, "BOTTOMRIGHT", -24, 16 },
        },
    })
    right.guildItemHolder = itemHolder

    local function RefreshGuildItems()
        local service = GetService()
        local guildKey = panel.selectedGuildKey
        local selectedGuild
        for _, guild in ipairs(panel.guildResults or {}) do
            if guild.key == guildKey then
                selectedGuild = guild
                break
            end
        end
        if not selectedGuild then
            UpdateGuildTabDropdown(nil)
            detailText:SetText(L.WM_INV_GUILD_DETAIL_EMPTY or L.EMPTY_GUILD)
            itemList:SetData({})
            panel.guildItems = {}
            return
        end
        UpdateGuildTabDropdown(selectedGuild)
        local label = tostring(selectedGuild.name or selectedGuild.key or "?")
        if selectedGuild.realm and selectedGuild.realm ~= "" then
            label = label .. "-" .. selectedGuild.realm
        end
        local tabCount = tonumber(selectedGuild.tabCount) or #(selectedGuild.tabs or {})
        local visitText = FormatVisitTime(selectedGuild.updatedAt)
        local detailFormat = L.WM_INV_GUILD_DETAIL_VISIT or L.WM_INV_GUILD_DETAIL or "%s: %d"
        detailText:SetText(string.format(detailFormat, label,
            tonumber(selectedGuild.itemCount) or 0,
            FormatMoney(selectedGuild.money or 0), tabCount, visitText))
        local items = {}
        if service and service.GetGuildItems then
            local selectedTab = tonumber(panel.guildSelectedTab) or 0
            local ok, result = pcall(service.GetGuildItems, service, guildKey, {
                minQuality = panel.guildMinQuality or 0,
                tab = selectedTab > 0 and selectedTab or nil,
            })
            if ok and type(result) == "table" then
                items = result
            end
        end
        panel.guildItems = items
        local entries = {}
        for index, row in ipairs(items) do
            entries[#entries + 1] = { key = row.itemID or index, index = index, row = row }
        end
        if itemList.empty and type(itemList.empty.SetText) == "function" then
            local selectedTab = tonumber(panel.guildSelectedTab) or 0
            if #entries == 0 and selectedTab > 0 then
                itemList.empty:SetText(L.WM_INV_GUILD_TAB_FILTER_EMPTY
                    or "No guild bank items in this tab match the quality filter.")
            elseif #entries == 0 and (tonumber(panel.guildMinQuality) or 0) > 0 then
                itemList.empty:SetText(L.WM_INV_GUILD_FILTER_EMPTY
                    or "No guild bank items match this quality filter.")
            else
                itemList.empty:SetText(L.WM_INV_GUILD_DETAIL_EMPTY or L.EMPTY_GUILD or "")
            end
        end
        itemList:SetData(entries)
    end
    panel.RefreshGuildItems = RefreshGuildItems

    local function SelectGuild(entry, index)
        if not entry then
            return
        end
        panel.selectedGuildKey = entry.key
        if index and guildList then
            guildList:Select(index)
        end
        RefreshGuildItems()
    end

    guildList = UI:CreateList(listHolder, {
        rowHeight = 26,
        rowWidth = 440,
        emptyText = L.EMPTY_GUILD or L.WM_INV_GUILD_EMPTY,
        onSelect = function(entry, index)
            SelectGuild(entry, index)
        end,
        onBind = function(row, entry, index)
            if not row.nameText then
                row.nameText = UI:CreateLabel(row, {
                    kind = "value",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 8,
                    y = 0,
                    width = 270,
                    wrap = false,
                })
            end
            if not row.countText then
                row.countText = UI:CreateLabel(row, {
                    kind = "value",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 286,
                    y = 0,
                    width = 82,
                    align = "right",
                    wrap = false,
                })
                UI:SetTextColor(row.countText, "good")
            end
            if not row.moneyText then
                row.moneyText = UI:CreateLabel(row, {
                    kind = "secondary",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 374,
                    y = 0,
                    width = 62,
                    align = "right",
                    wrap = false,
                })
            end
            if entry then
                row.entry = entry
                row.nameText:SetText(tostring(entry.label or entry.name or entry.key or "?"))
                row.countText:SetText(tostring(tonumber(entry.itemCount) or 0))
                row.moneyText:SetText(FormatMoney(entry.money or 0))
            else
                row.entry = nil
            end
        end,
    })
    panel.guildList = guildList

    itemList = UI:CreateList(itemHolder, {
        rowHeight = 26,
        rowWidth = 416,
        emptyText = L.WM_INV_GUILD_DETAIL_EMPTY or L.EMPTY_GUILD,
        onBind = function(row, entry)
            if not row.itemButton then
                row.itemButton = UI:CreateItemButton(row, {
                    size = 18,
                    showCount = false,
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 4,
                    y = 0,
                })
            end
            if not row.nameText then
                row.nameText = UI:CreateLabel(row, {
                    kind = "value",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 26,
                    y = 0,
                    width = 314,
                    wrap = false,
                })
            end
            if not row.countText then
                row.countText = UI:CreateLabel(row, {
                    kind = "value",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 348,
                    y = 0,
                    width = 62,
                    align = "right",
                    wrap = false,
                })
                UI:SetTextColor(row.countText, "good")
            end
            if entry and entry.row then
                local data = entry.row
                row.itemButton:SetItem({
                    id = data.itemID,
                    name = data.name,
                    icon = data.icon,
                    quality = data.quality,
                    count = data.count,
                })
                row.nameText:SetText(tostring(data.name or ("#" .. tostring(data.itemID or ""))))
                UI:SetTextColor(row.nameText, GetQualityColor(UI, data, data.quality))
                row.countText:SetText(BigNumber(data.count or 0))
            end
        end,
    })
    panel.guildItemList = itemList

    local function Refresh()
        local service = GetService()
        local guilds = {}
        if service and service.GetGuilds then
            local ok, result = pcall(service.GetGuilds, service)
            if ok and type(result) == "table" then
                guilds = result
            end
        end
        panel.guildResults = guilds
        local entries = {}
        for index, guild in ipairs(guilds) do
            local label = tostring(guild.name or guild.key or "?")
            if guild.realm and guild.realm ~= "" then
                label = label .. "-" .. guild.realm
            end
            entries[#entries + 1] = {
                key = guild.key or index,
                label = label,
                itemCount = guild.itemCount or 0,
                money = guild.money or 0,
                guild = guild,
            }
        end
        statsLabel:SetText(string.format(L.GUILD_STATS or "%d", #guilds))
        guildList:SetData(entries)
        local selectedIndex
        if panel.selectedGuildKey then
            for index, entry in ipairs(entries) do
                if entry.key == panel.selectedGuildKey then
                    selectedIndex = index
                    break
                end
            end
        end
        if selectedIndex then
            guildList:Select(selectedIndex)
        elseif #entries > 0 then
            panel.selectedGuildKey = entries[1].key
            guildList:Select(1)
        else
            panel.selectedGuildKey = nil
        end
        RefreshGuildItems()
    end

    states[panel] = { refresh = Refresh }
    Refresh()
end

function Views.RefreshGuild(panel, ctx)
    local state = states[panel]
    if state and state.refresh then
        state.refresh()
    end
end

-- 4. Shopping list view -------------------------------------------------------
function Views.Shop(panel, ctx)
    local UI = GetUI()
    local L = GetL()
    if not UI then
        return
    end

    local idInput, qtyInput, statusLabel, statsLabel, listView
    local AddFromInput, AddFromCursor

    idInput = UI:CreateInput(panel, {
        width = 120,
        height = 24,
        x = 0,
        y = 0,
        placeholder = L.SHOP_ID_PLACEHOLDER,
        onEnter = function()
            if AddFromInput then
                AddFromInput()
            end
        end,
    })
    panel.shopIdInput = idInput

    qtyInput = UI:CreateInput(panel, {
        width = 58,
        height = 24,
        x = 128,
        y = 0,
        value = "1",
        placeholder = L.SHOP_QTY_PLACEHOLDER,
        onEnter = function()
            if AddFromInput then
                AddFromInput()
            end
        end,
    })
    panel.shopQtyInput = qtyInput

    local addButton = UI:CreateButton(panel, {
        text = L.SHOP_ADD,
        width = 64,
        height = 24,
        x = 194,
        y = 0,
        onClick = function()
            if AddFromInput then
                AddFromInput()
            end
        end,
    })
    panel.shopAddButton = addButton

    local cursorButton = UI:CreateButton(panel, {
        text = L.SHOP_FROM_CURSOR,
        width = 132,
        height = 24,
        x = 266,
        y = 0,
        onClick = function()
            if AddFromCursor then
                AddFromCursor()
            end
        end,
    })
    panel.shopCursorButton = cursorButton

    local exportButton = UI:CreateButton(panel, {
        text = L.SHOP_EXPORT,
        width = 112,
        height = 24,
        x = 406,
        y = 0,
        onClick = function()
            local service = GetService()
            if not service or not service.CreateShoppingList then
                statusLabel:SetText(L.SHOP_EXPORT_FAILED or "")
                UI:SetTextColor(statusLabel, "bad")
                return
            end
            local entries = {}
            for _, row in ipairs((service and service.GetShoppingList and service:GetShoppingList()) or {}) do
                local need = tonumber(row.need) or 0
                if need > 0 then
                    entries[#entries + 1] = { itemID = row.itemID, quantity = need, name = row.name }
                end
            end
            if #entries == 0 then
                statusLabel:SetText(L.SHOP_EXPORT_EMPTY or "")
                UI:SetTextColor(statusLabel, "warn")
                return
            end
            local okCall, result, detail = pcall(service.CreateShoppingList, service,
                L.WM_INV_DEFAULT_AH_LIST or "WarbandMate", entries)
            if okCall and result then
                local count = tonumber(detail) or #entries
                local message = string.format(L.SHOP_EXPORT_OK or "%d", count)
                statusLabel:SetText(message)
                UI:SetTextColor(statusLabel, "good")
                Notify(message)
            elseif okCall and result == false and detail == "auctionator" then
                statusLabel:SetText(L.SHOP_EXPORT_NO_AH or "")
                UI:SetTextColor(statusLabel, "bad")
            elseif okCall and result == false and detail == "empty" then
                statusLabel:SetText(L.SHOP_EXPORT_EMPTY or "")
                UI:SetTextColor(statusLabel, "warn")
            else
                statusLabel:SetText(L.SHOP_EXPORT_FAILED or "")
                UI:SetTextColor(statusLabel, "bad")
            end
        end,
    })
    panel.shopExportButton = exportButton

    local clearButton = UI:CreateButton(panel, {
        text = L.SHOP_CLEAR,
        width = 66,
        height = 24,
        x = 526,
        y = 0,
        onClick = function()
            local service = GetService()
            if service and service.ClearShoppingList then
                pcall(service.ClearShoppingList, service)
            end
            statusLabel:SetText(L.WM_INV_SHOP_CLEARED or L.SHOP_CLEARED or "")
            UI:SetTextColor(statusLabel, "muted")
            local state = states[panel]
            if state and state.refresh then
                state.refresh()
            end
        end,
    })
    panel.shopClearButton = clearButton

    statusLabel = UI:CreateLabel(panel, {
        kind = "muted",
        text = "",
        x = 0,
        y = -30,
        width = 560,
        wrap = false,
    })
    panel.shopStatus = statusLabel

    statsLabel = UI:CreateLabel(panel, {
        kind = "muted",
        text = "",
        x = 568,
        y = -30,
        width = 380,
        align = "right",
        wrap = false,
    })
    panel.shopStats = statsLabel

    local listHolder = UI:CreatePanel(panel, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", panel, "TOPLEFT", 0, -56 },
            { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0 },
        },
    })
    panel.shopHolder = listHolder

    listView = UI:CreateList(listHolder, {
        rowHeight = 26,
        rowWidth = 900,
        emptyText = L.SHOP_EMPTY or L.WM_INV_SHOP_EMPTY,
        onBind = function(row, entry, index)
            if not row.itemButton then
                row.itemButton = UI:CreateItemButton(row, {
                    size = 18,
                    showCount = false,
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 4,
                    y = 0,
                })
            end
            if not row.nameText then
                row.nameText = UI:CreateLabel(row, {
                    kind = "value",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 28,
                    y = 0,
                    width = 330,
                    wrap = false,
                })
            end
            if not row.progressText then
                row.progressText = UI:CreateLabel(row, {
                    kind = "value",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 372,
                    y = 0,
                    width = 132,
                    align = "right",
                    wrap = false,
                })
            end
            if not row.priceText then
                row.priceText = UI:CreateLabel(row, {
                    kind = "value",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 522,
                    y = 0,
                    width = 132,
                    align = "right",
                    wrap = false,
                })
            end
            if not row.costText then
                row.costText = UI:CreateLabel(row, {
                    kind = "value",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 672,
                    y = 0,
                    width = 140,
                    align = "right",
                    wrap = false,
                })
                UI:SetTextColor(row.costText, "accent")
            end
            if not row.removeButton then
                row.removeButton = UI:CreateButton(row, {
                    text = L.SHOP_REMOVE,
                    width = 64,
                    height = 20,
                    point = "RIGHT",
                    relativePoint = "RIGHT",
                    x = -8,
                    y = 0,
                    onClick = function()
                        local item = row.entry
                        if not item then
                            return
                        end
                        local service = GetService()
                        if service and service.RemoveShoppingItem then
                            pcall(service.RemoveShoppingItem, service, item.itemID)
                        end
                        statusLabel:SetText(string.format(L.SHOP_REMOVED or "%s",
                            tostring(item.name or item.itemID or "")))
                        UI:SetTextColor(statusLabel, "muted")
                        local state = states[panel]
                        if state and state.refresh then
                            state.refresh()
                        end
                    end,
                })
            end
            if entry then
                row.entry = entry
                row.itemButton:SetItem({
                    id = entry.itemID,
                    name = entry.name,
                    icon = entry.icon,
                    quality = entry.quality,
                    count = entry.target,
                })
                row.nameText:SetText(tostring(entry.name or ("#" .. tostring(entry.itemID or ""))))
                UI:SetTextColor(row.nameText, GetQualityColor(UI, entry, entry.quality))
                local have = tonumber(entry.have) or 0
                local target = tonumber(entry.target) or 0
                row.progressText:SetText(string.format(L.WM_INV_SHOP_ROW_PROGRESS or "%d / %d",
                    have, target))
                row.priceText:SetText(entry.price and FormatMoney(entry.price) or "--")
                row.costText:SetText(entry.cost and FormatMoney(entry.cost) or "--")
                row.removeButton:SetShown(true)
            else
                row.entry = nil
                row.removeButton:SetShown(false)
            end
        end,
    })
    panel.shopList = listView
    panel.shopListScroll = listView

    local function Refresh()
        local service = GetService()
        local entries = {}
        if service and service.GetShoppingList then
            local ok, result = pcall(service.GetShoppingList, service)
            if ok and type(result) == "table" then
                entries = result
            end
        end
        panel.shopResults = entries
        listView:SetData(entries)
        local totalCost = 0
        local hasCost = false
        for _, row in ipairs(entries) do
            if type(row.cost) == "number" and row.cost > 0 then
                totalCost = totalCost + row.cost
                hasCost = true
            end
        end
        local summary = string.format(L.SHOP_STATS or "%d", #entries)
        if hasCost then
            summary = summary .. " · " .. string.format(L.SHOP_TOTAL_COST or "%s", FormatMoney(totalCost))
        end
        statsLabel:SetText(summary)
    end

    AddFromInput = function()
        local itemID = ParsePositiveInt(idInput and idInput:GetText() or "")
        local qtyText = qtyInput and qtyInput:GetText() or ""
        local qty = ParsePositiveInt(qtyText)
        if qtyText:match("^%s*$") then
            qty = 1
        end
        if not itemID or not qty then
            statusLabel:SetText(L.SHOP_INVALID or "")
            UI:SetTextColor(statusLabel, "bad")
            return
        end
        local service = GetService()
        if not service then
            return
        end
        local ok, target = service:AdjustShoppingTarget(itemID, qty)
        if ok then
            local row = service.Find and service:Find(itemID) or nil
            local name = row and row.name or ("#" .. tostring(itemID))
            local message = string.format(L.WM_INV_SHOP_ADDED or "%s", tostring(name), tonumber(target) or qty)
            statusLabel:SetText(message)
            UI:SetTextColor(statusLabel, "good")
            if idInput then
                idInput:SetText("")
            end
            Refresh()
        else
            statusLabel:SetText(L.SHOP_INVALID or "")
            UI:SetTextColor(statusLabel, "bad")
        end
    end

    AddFromCursor = function()
        local itemID = GetCursorItemID()
        if not itemID then
            statusLabel:SetText(L.SHOP_CURSOR_NONE or L.WM_INV_SHOP_CURSOR or "")
            UI:SetTextColor(statusLabel, "warn")
            return
        end
        local service = GetService()
        if not service then
            return
        end
        local ok, target = service:AdjustShoppingTarget(itemID, 1)
        if ok then
            local row = service.Find and service:Find(itemID) or nil
            local name = row and row.name or ("#" .. tostring(itemID))
            local message = string.format(L.WM_INV_SHOP_ADDED or "%s", tostring(name), tonumber(target) or 1)
            statusLabel:SetText(message)
            UI:SetTextColor(statusLabel, "good")
            Refresh()
        else
            statusLabel:SetText(L.SHOP_INVALID or "")
            UI:SetTextColor(statusLabel, "bad")
        end
    end

    states[panel] = { refresh = Refresh }
    Refresh()
end

function Views.RefreshShop(panel, ctx)
    local state = states[panel]
    if state and state.refresh then
        state.refresh()
    end
end
