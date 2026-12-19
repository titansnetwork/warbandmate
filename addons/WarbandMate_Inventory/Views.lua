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

local function Notify(text)
    local api = _G.WarbandMateAPI
    if api and type(api.Print) == "function" then
        pcall(api.Print, api, tostring(text or ""))
    elseif ns.Print then
        ns:Print(tostring(text or ""))
    end
end

local function FormatMoney(copper)
    copper = math.floor(tonumber(copper) or 0)
    if type(GetMoneyString) == "function" then
        local ok, text = pcall(GetMoneyString, copper)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local rest = copper % 100
    return string.format("%dG %dS %dC", gold, silver, rest)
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
    panel.selectedItemID = panel.selectedItemID

    local selected = nil
    local searchBox, categoryDropdown, sortDropdown
    local statsLabel, listView, detail, addButton, statusLabel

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
        width = 356,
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
        y = -36,
        width = 146,
        align = "right",
        wrap = false,
    })
    left.statsLabel = statsLabel
    panel.searchStats = statsLabel

    local listHolder = UI:CreatePanel(left, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", left, "TOPLEFT", 0, -64 },
            { "BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, 0 },
        },
    })
    left.listHolder = listHolder

    local function SelectEntry(entry, index)
        selected = entry
        panel.selectedItemID = entry and entry.itemID or nil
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
                row.itemButton:SetItem({
                    id = entry.itemID,
                    name = entry.name,
                    icon = entry.icon,
                    quality = entry.quality,
                    count = entry.total,
                })
                row.nameText:SetText(tostring(entry.name or ("#" .. tostring(entry.itemID or ""))))
                UI:SetTextColor(row.nameText, GetQualityColor(UI, entry, entry.quality))
                row.countText:SetText(BigNumber(entry.total or 0))
                local kinds = BreakdownText(L, entry)
                row.locText:SetText(kinds ~= "" and kinds or (L.NO_LOCATIONS or "None"))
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
            local ok, target = service:AddShoppingItem(selected.itemID, 1)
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
            detail:SetLines({
                { text = L.WM_INV_SEARCH_SELECT or L.SELECT_ITEM_HINT, color = "muted" },
            })
            return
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
        if panel.selectedItemID then
            for index, entry in ipairs(entries) do
                if entry.itemID == panel.selectedItemID then
                    foundIndex = index
                    break
                end
            end
        end
        if foundIndex then
            selected = entries[foundIndex]
            listView:Select(foundIndex)
            ShowDetail(selected)
        elseif #entries > 0 then
            selected = entries[1]
            panel.selectedItemID = selected.itemID
            listView:Select(1)
            ShowDetail(selected)
        else
            selected = nil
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
        local lines = {
            { text = tostring(summary.name or ("#" .. tostring(summary.currencyID or ""))), color = "section" },
            { text = string.format(L.WM_INV_DETAIL_ID, tonumber(summary.currencyID) or 0) },
            { text = string.format(L.WM_INV_DETAIL_TOTAL, tonumber(summary.total) or 0), color = "good" },
        }
        if summary.accountWide then
            lines[#lines + 1] = {
                text = L.WM_INV_DETAIL_ACCOUNT_WIDE or L.DETAIL_ACCOUNT_WIDE,
                color = "accent",
            }
        end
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
            if not row.wideText then
                row.wideText = UI:CreateLabel(row, {
                    kind = "accent",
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
                row.nameText:SetText(tostring(entry.name or ("#" .. tostring(entry.currencyID or ""))))
                row.wideText:SetText(entry.accountWide and L.DETAIL_ACCOUNT_WIDE or "")
                row.countText:SetText(BigNumber(entry.total or 0))
            else
                row.entry = nil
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

    local itemHolder = UI:CreatePanel(right, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", right, "TOPLEFT", 16, -88 },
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
            detailText:SetText(L.WM_INV_GUILD_DETAIL_EMPTY or L.EMPTY_GUILD)
            itemList:SetData({})
            panel.guildItems = {}
            return
        end
        local label = tostring(selectedGuild.name or selectedGuild.key or "?")
        if selectedGuild.realm and selectedGuild.realm ~= "" then
            label = label .. "-" .. selectedGuild.realm
        end
        detailText:SetText(string.format(L.WM_INV_GUILD_DETAIL or "%s: %d",
            label, tonumber(selectedGuild.itemCount) or 0, FormatMoney(selectedGuild.money or 0)))
        local items = {}
        if service and service.GetGuildItems then
            local ok, result = pcall(service.GetGuildItems, service, guildKey)
            if ok and type(result) == "table" then
                items = result
            end
        end
        panel.guildItems = items
        local entries = {}
        for index, row in ipairs(items) do
            entries[#entries + 1] = { key = row.itemID or index, index = index, row = row }
        end
        itemList:SetData(entries)
    end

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
        local ok, target = service:AddShoppingItem(itemID, qty)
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
        local ok, target = service:AddShoppingItem(itemID, 1)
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
