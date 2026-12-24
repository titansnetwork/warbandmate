local addonName, ns = ...

local API = _G.WarbandMateAPI
if not API then
    return
end

local function GetRosterService()
    local service = ns.RosterService
    if type(service) == "table" then
        return service
    end
    if type(API.GetService) == "function" then
        local ok, resolved = pcall(API.GetService, API, "roster")
        if ok and type(resolved) == "table" then
            return resolved
        end
    end
    return nil
end

local function GetItemsService()
    if type(API.GetService) == "function" then
        local ok, service = pcall(API.GetService, API, "items")
        if ok and type(service) == "table" then
            return service
        end
    end
    return nil
end

local function GetProfessionsService()
    if type(ns.Professions) == "table" then
        return ns.Professions
    end
    if type(API.GetService) == "function" then
        local ok, service = pcall(API.GetService, API, "professions")
        if ok and type(service) == "table" then
            return service
        end
    end
    return nil
end

local function GetDungeonService()
    if type(API.GetService) == "function" then
        local ok, service = pcall(API.GetService, API, "dungeon")
        if ok and type(service) == "table" then
            return service
        end
    end
    return nil
end

local function ClassInfo(token, classID)
    local UI = ns.UI
    if UI and UI.Data and type(UI.Data.ClassInfo) == "function" then
        local ok, info = pcall(UI.Data.ClassInfo, token, classID)
        if ok and type(info) == "table" then
            return info
        end
    end
    return nil
end

local function ClassLabel(token, classID)
    local info = ClassInfo(token, classID)
    if info and type(info.name) == "string" and info.name ~= "" then
        return info.name
    end
    return token or ""
end

local function RaceLabel(token)
    local game = ns.GameData or {}
    for _, race in ipairs(game.races or {}) do
        if race.token == token then
            return ns.isZh and race.nameZh or race.nameEn
        end
    end
    return token or ns.T("All", "全部")
end

local function FactionLabel(value)
    if value == "Alliance" then
        return ns.T("Alliance", "联盟")
    elseif value == "Horde" then
        return ns.T("Horde", "部落")
    end
    return ns.T("Unknown", "未知")
end

local function FormatIlvl(value)
    value = tonumber(value)
    if not value or value <= 0 then
        return "·"
    end
    if value == math.floor(value) then
        return tostring(math.floor(value))
    end
    return string.format("%.1f", value)
end

local function NormalizeFilter(value)
    if type(value) ~= "string" then
        return ""
    end
    return value
end

local function IsRealmCollapsed(state, realm)
    return type(state) == "table"
        and type(state.collapsedRealms) == "table"
        and state.collapsedRealms[realm] == true
end

local function RealmGroupHeader(entry, state, onToggle)
    local realm = entry and entry.realm or ns.T("Unknown Realm", "未知服务器")
    local collapsed = IsRealmCollapsed(state, realm)
    return {
        label = realm,
        color = "section",
        toggle = {
            text = collapsed and "+" or "-",
            onClick = function()
                if type(state) ~= "table" then
                    return
                end
                state.collapsedRealms = type(state.collapsedRealms) == "table"
                    and state.collapsedRealms or {}
                if state.collapsedRealms[realm] then
                    state.collapsedRealms[realm] = nil
                else
                    state.collapsedRealms[realm] = true
                end
                if type(onToggle) == "function" then
                    onToggle()
                end
            end,
        },
    }
end

local function FormatQuantity(UI, value)
    value = tonumber(value) or 0
    if UI and type(UI.FormatNumber) == "function" then
        local ok, text = pcall(UI.FormatNumber, UI, value, { raw = true })
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    return tostring(math.floor(value))
end

local EQUIPMENT_SLOTS = {
    { slot = 1, label = ns.T("Head", "头"), name = ns.T("Head", "头部") },
    { slot = 2, label = ns.T("Neck", "颈"), name = ns.T("Neck", "颈部") },
    { slot = 3, label = ns.T("Shld", "肩"), name = ns.T("Shoulder", "肩部") },
    { slot = 4, label = ns.T("Shirt", "衬"), name = ns.T("Shirt", "衬衣") },
    { slot = 5, label = ns.T("Chest", "胸"), name = ns.T("Chest", "胸部") },
    { slot = 6, label = ns.T("Waist", "腰"), name = ns.T("Waist", "腰部") },
    { slot = 7, label = ns.T("Legs", "腿"), name = ns.T("Legs", "腿部") },
    { slot = 8, label = ns.T("Feet", "脚"), name = ns.T("Feet", "脚部") },
    { slot = 9, label = ns.T("Wrist", "腕"), name = ns.T("Wrist", "手腕") },
    { slot = 10, label = ns.T("Hands", "手"), name = ns.T("Hands", "手部") },
    { slot = 11, label = ns.T("Ring", "戒"), name = ns.T("Finger 1", "手指 1") },
    { slot = 12, label = ns.T("Ring", "戒"), name = ns.T("Finger 2", "手指 2") },
    { slot = 13, label = ns.T("Trink", "饰"), name = ns.T("Trinket 1", "饰品 1") },
    { slot = 14, label = ns.T("Trink", "饰"), name = ns.T("Trinket 2", "饰品 2") },
    { slot = 15, label = ns.T("Back", "背"), name = ns.T("Back", "背部") },
    { slot = 16, label = ns.T("Main", "主"), name = ns.T("Main Hand", "主手") },
    { slot = 17, label = ns.T("Off", "副"), name = ns.T("Off Hand", "副手") },
    { slot = 18, label = ns.T("Rngd", "远"), name = ns.T("Ranged", "远程") },
    { slot = 19, label = ns.T("Tab", "袍"), name = ns.T("Tabard", "战袍") },
}

local function ReadItemInfo(state, itemID)
    local cached = state.itemCache[itemID]
    if cached then
        return cached
    end
    local Data = ns.UI and ns.UI.Data
    local info = { itemID = itemID }
    if Data and type(Data.ItemProfile) == "function" then
        local profile = Data.ItemProfile(itemID, { detailedLevel = false })
        if profile then
            info.itemID = profile.itemID or itemID
            if profile.resolved then
                info.name = profile.name
                info.link = profile.link
                info.quality = profile.quality
                info.itemLevel = profile.itemLevel
                info.icon = profile.icon
            else
                if profile.link then info.link = profile.link end
                if profile.quality and profile.quality > 0 then info.quality = profile.quality end
                if profile.itemLevel then info.itemLevel = profile.itemLevel end
                if profile.icon then info.icon = profile.icon end
            end
        end
    end
    if info.icon ~= nil then
        state.itemCache[itemID] = info
    end
    return info
end

local function BuildEquipmentView()
    local state = {
        panel = nil,
        ctx = nil,
        search = "",
        realms = {},
        factions = {},
        classTokens = {},
        raceTokens = {},
        onlyFavorites = false,
        sortColumn = "name",
        sortAscending = true,
        allEntries = {},
        entries = {},
        collapsedRealms = {},
        realmOptions = {},
        hiddenColumns = {},
        columns = nil,
        table = nil,
        itemCache = {},
    }

    local function GetEntries()
        local service = GetRosterService()
        if service and type(service.GetEntries) == "function" then
            local ok, entries = pcall(service.GetEntries, service)
            if ok and type(entries) == "table" then
                return entries
            end
        end
        return {}
    end

    local function CollectRealms(entries)
        local seen = {}
        local realms = {}
        for _, entry in ipairs(entries) do
            local realm = type(entry.realm) == "string" and entry.realm or ""
            if realm ~= "" and not seen[realm] then
                seen[realm] = true
                realms[#realms + 1] = realm
            end
        end
        table.sort(realms, function(a, b)
            return string.lower(a) < string.lower(b)
        end)
        return realms
    end

    local function EntryMatches(entry)
        if next(state.realms) ~= nil and not state.realms[entry.realm or ""] then
            return false
        end
        if next(state.factions) ~= nil and not state.factions[entry.faction or ""] then
            return false
        end
        if next(state.classTokens) ~= nil and not state.classTokens[entry.classToken or ""] then
            return false
        end
        if next(state.raceTokens) ~= nil and not state.raceTokens[entry.raceFile or ""] then
            return false
        end
        if state.onlyFavorites and not entry.favorite then
            return false
        end
        if state.search ~= "" then
            local haystack = string.lower(table.concat({
                tostring(entry.name or ""),
                tostring(entry.realm or ""),
                tostring(entry.class or ""),
                tostring(entry.raceName or ""),
            }, " "))
            if not haystack:find(string.lower(state.search), 1, true) then
                return false
            end
        end
        return true
    end

    local function FilterEntries(entries)
        local filtered = {}
        for _, entry in ipairs(entries) do
            if EntryMatches(entry) then
                filtered[#filtered + 1] = entry
            end
        end
        return filtered
    end

    local function CountWithEquipment(entries)
        local count = 0
        for _, entry in ipairs(entries) do
            local equipment = type(entry.equipment) == "table" and entry.equipment or nil
            if equipment then
                for slot = 1, 19 do
                    local itemID = tonumber(equipment[slot])
                    if itemID and itemID > 0 then
                        count = count + 1
                        break
                    end
                end
            end
        end
        return count
    end

    local function CompareEntries(a, b)
        local columnKey = state.sortColumn or "name"
        local va, vb
        if columnKey == "level" then
            va = tonumber(a.level) or 0
            vb = tonumber(b.level) or 0
        elseif columnKey == "ilvl" then
            va = tonumber(a.ilvl) or 0
            vb = tonumber(b.ilvl) or 0
        else
            va = string.lower(tostring(a.name or ""))
            vb = string.lower(tostring(b.name or ""))
        end
        if type(va) == "number" and type(vb) == "number" then
            if va ~= vb then
                if state.sortAscending then
                    return va < vb
                end
                return va > vb
            end
        elseif va ~= vb then
            if state.sortAscending then
                return va < vb
            end
            return va > vb
        end
        return string.lower(tostring(a.name or "")) < string.lower(tostring(b.name or ""))
    end

    local Refresh

    local function SortByColumn(panel, columnKey)
        if columnKey ~= "name" and columnKey ~= "level" and columnKey ~= "ilvl" then
            return
        end
        if state.sortColumn == columnKey then
            state.sortAscending = not state.sortAscending
        else
            state.sortColumn = columnKey
            state.sortAscending = true
        end
        if Refresh then
            Refresh(panel, ns.UI)
        end
    end

    local function BuildColumns(panel, UI)
        local dir = state.sortAscending and "asc" or "desc"
        local columns = {
            {
                key = "name",
                title = ns.T("Character", "角色"),
                label = ns.T("Character", "角色"),
                width = 128,
                minWidth = 104,
                maxWidth = 160,
                padding = 4,
                headerIndent = 24,
                align = "left",
                kind = "body",
                required = true,
                configurable = false,
                sortable = true,
                sortDir = state.sortColumn == "name" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "name")
                end,
                aggregate = "count",
                aggregateTitle = ns.T("Character", "角色"),
                aggregateDescription = ns.T(
                    "Number of characters after filters are applied.",
                    "当前筛选后的角色数量。"),
                tooltip = function()
                    return {
                        title = ns.T("Character", "角色"),
                        description = ns.T("Click to sort by character name.",
                            "点击按角色名称排序。"),
                        width = 220,
                    }
                end,
            },
            {
                key = "level",
                title = ns.T("Level", "等级"),
                label = ns.T("Level", "等级"),
                width = 46,
                minWidth = 42,
                maxWidth = 60,
                padding = 2,
                align = "right",
                color = "good",
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == "level" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "level")
                end,
                aggregate = "none",
                tooltip = function()
                    return {
                        title = ns.T("Level", "等级"),
                        description = ns.T(
                            "Character level from the latest snapshot. Click to sort.",
                            "最新角色快照中的等级。点击排序。"),
                        width = 240,
                    }
                end,
            },
            {
                key = "ilvl",
                title = ns.T("Item Level", "物品等级"),
                label = ns.T("Item Level", "物品等级"),
                width = 70,
                minWidth = 60,
                maxWidth = 84,
                padding = 2,
                align = "right",
                color = "warn",
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == "ilvl" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "ilvl")
                end,
                dataType = "average",
                aggregateValue = function(entry)
                    local value = tonumber(entry.ilvl)
                    if value and value > 0 then
                        return value
                    end
                    return nil
                end,
                aggregateFormat = function(value)
                    return FormatIlvl(value)
                end,
                aggregateTitle = ns.T("Item Level", "物品等级"),
                aggregateDescription = ns.T(
                    "Average over characters with an item level greater than 0.",
                    "仅统计物品等级大于 0 的角色。"),
                tooltip = function()
                    return {
                        title = ns.T("Item Level", "物品等级"),
                        description = ns.T(
                            "Average equipped item level from the latest snapshot. Click to sort.",
                            "最新角色快照中的平均装备物品等级。点击排序。"),
                        width = 240,
                    }
                end,
            },
        }
        for _, slot in ipairs(EQUIPMENT_SLOTS) do
            local slotRef = slot
            columns[#columns + 1] = {
                key = "slot" .. tostring(slotRef.slot),
                slot = slotRef.slot,
                title = slotRef.label,
                label = slotRef.label,
                width = 36,
                minWidth = 32,
                maxWidth = 48,
                padding = 2,
                align = "center",
                configurable = true,
                iconType = "item",
                iconSize = 22,
                aggregate = "count",
                aggregateValue = function(entry)
                    local equipment = type(entry.equipment) == "table"
                        and entry.equipment or nil
                    local itemID = equipment and tonumber(equipment[slotRef.slot]) or nil
                    if itemID and itemID > 0 then
                        return itemID
                    end
                    return nil
                end,
                aggregateFormat = function(value)
                    return tostring(math.floor(tonumber(value) or 0))
                end,
                aggregateTitle = slotRef.name,
                aggregateDescription = ns.T(
                    "Number of filtered characters with an item equipped in this slot.",
                    "当前筛选角色中该槽位已装备物品的角色数量。"),
                tooltip = function()
                    return {
                        title = slotRef.name,
                        description = string.format(ns.T(
                            "Slot %d of the character equipment snapshot.",
                            "角色装备快照中的第 %d 个槽位。"),
                            slotRef.slot),
                        width = 220,
                    }
                end,
            }
        end
        return columns
    end

    local function BuildFilterGroups(panel, UI)
        local factionOptions = {
            { value = "Alliance", text = ns.T("Alliance", "联盟") },
            { value = "Horde", text = ns.T("Horde", "部落") },
        }
        local factionText = {}
        for _, option in ipairs(factionOptions) do
            factionText[option.value] = option.text
        end
        local function ClassOptionText(token)
            local label = ClassLabel(token)
            return label ~= "" and label or token
        end
        local function RaceOptionText(token)
            return RaceLabel(token)
        end
        return {
            {
                key = "realm",
                title = ns.T("Realm", "服务器"),
                multiple = true,
                options = function()
                    local items = {}
                    for _, realm in ipairs(state.realmOptions) do
                        items[#items + 1] = { value = realm, text = realm }
                    end
                    return items
                end,
                getSelected = function()
                    return state.realms
                end,
                onChange = function(selected)
                    state.realms = selected
                    Refresh(panel, UI)
                end,
            },
            {
                key = "faction",
                title = ns.T("Faction", "阵营"),
                multiple = true,
                options = function()
                    return factionOptions
                end,
                getSelected = function()
                    return state.factions
                end,
                onChange = function(selected)
                    local filtered = {}
                    for value in pairs(selected or {}) do
                        if factionText[value] ~= nil then
                            filtered[value] = true
                        end
                    end
                    state.factions = filtered
                    Refresh(panel, UI)
                end,
            },
            {
                key = "class",
                title = ns.T("Class", "职业"),
                multiple = true,
                options = function()
                    local items = {}
                    local game = ns.GameData or {}
                    for _, class in ipairs(game.classes or {}) do
                        items[#items + 1] = {
                            value = class.token,
                            text = ClassOptionText(class.token),
                        }
                    end
                    return items
                end,
                getSelected = function()
                    return state.classTokens
                end,
                onChange = function(selected)
                    state.classTokens = selected
                    Refresh(panel, UI)
                end,
            },
            {
                key = "race",
                title = ns.T("Race", "种族"),
                multiple = true,
                options = function()
                    local items = {}
                    local game = ns.GameData or {}
                    for _, race in ipairs(game.races or {}) do
                        items[#items + 1] = {
                            value = race.token,
                            text = RaceOptionText(race.token),
                        }
                    end
                    return items
                end,
                getSelected = function()
                    return state.raceTokens
                end,
                onChange = function(selected)
                    state.raceTokens = selected
                    Refresh(panel, UI)
                end,
            },
            {
                key = "favorites",
                title = ns.T("Favorites", "收藏"),
                mode = "toggle",
                options = function()
                    return {
                        { value = "only", text = ns.T("Favorites only", "仅收藏") },
                    }
                end,
                getValue = function()
                    return state.onlyFavorites and "only" or ""
                end,
                onSelect = function(value)
                    state.onlyFavorites = value == "only"
                    Refresh(panel, UI)
                end,
            },
        }
    end

    local function GetCell(entry, column, UI)
        local char = entry and entry.type == "character" and entry.char or entry
        if column.key == "name" then
            local info = ClassInfo(char.classToken,
                char.raw and char.raw.classID or nil)
            return {
                text = char.name or "?",
                color = info and info.color or "text",
                icon = info and info.icon or nil,
                kind = "body",
            }
        elseif column.key == "level" then
            return {
                text = tostring(tonumber(char.level) or 0),
                color = "good",
            }
        elseif column.key == "ilvl" then
            return {
                text = FormatIlvl(char.ilvl),
                color = "warn",
            }
        end
        local equipment = type(char.equipment) == "table" and char.equipment or nil
        local itemID = equipment and tonumber(equipment[column.slot]) or nil
        if not itemID or itemID <= 0 then
            return { text = "·", color = "muted" }
        end
        local info = ReadItemInfo(state, itemID)
        if info.icon ~= nil then
            return {
                icon = info.icon,
                quality = tonumber(info.quality) or 1,
            }
        end
        return { text = tostring(itemID), color = "value" }
    end

    local function BuildEquipmentRows(entries)
        local byRealm = {}
        local realmNames = {}
        for _, entry in ipairs(entries) do
            local realm = type(entry.realm) == "string" and entry.realm ~= ""
                and entry.realm or ns.T("Unknown Realm", "未知服务器")
            local bucket = byRealm[realm]
            if not bucket then
                bucket = {}
                byRealm[realm] = bucket
                realmNames[#realmNames + 1] = realm
            end
            bucket[#bucket + 1] = entry
        end
        table.sort(realmNames, function(a, b)
            return string.lower(a) < string.lower(b)
        end)
        local rows = {}
        for _, realm in ipairs(realmNames) do
            local bucket = byRealm[realm]
            table.sort(bucket, CompareEntries)
            rows[#rows + 1] = {
                type = "realm",
                key = "realm:" .. realm,
                realm = realm,
                count = #bucket,
                members = bucket,
            }
            if not IsRealmCollapsed(state, realm) then
                for _, entry in ipairs(bucket) do
                    rows[#rows + 1] = {
                        type = "character",
                        key = "char:" .. tostring(entry.key or entry.name),
                        char = entry,
                    }
                end
            end
        end
        return rows
    end

    Refresh = function(panel, UI)
        if not panel then
            return
        end
        UI = UI or ns.UI
        if not UI then
            return
        end
        local allEntries = GetEntries()
        state.allEntries = allEntries
        state.realmOptions = CollectRealms(allEntries)
        local entries = FilterEntries(allEntries)
        table.sort(entries, CompareEntries)
        state.entries = entries
        local rows = BuildEquipmentRows(entries)
        state.matrixRows = rows
        panel.equipmentEntries = entries
        panel.equipmentMatrixRows = rows
        panel.equipmentAllEntries = allEntries
        if panel.equipmentBar then
            panel.equipmentBar:SetStat("")
        end
        local columns = BuildColumns(panel, UI)
        state.columns = columns
        panel.equipmentColumns = columns
        if state.table then
            state.table:Update(columns, rows, entries)
        end
    end

    local view = {
        id = "grids.equipment",
        title = ns.T("Equipment Grid", "装备矩阵"),
        keywords = { "equipment", "gear", "slots", "item level", "装备", "物品等级", "槽位" },
        create = function(panel, ctx)
            local UI = ns.UI
            if not UI then
                return
            end
            state.panel = panel
            state.ctx = ctx
            panel.equipmentState = state

            local bar = UI:CreateSectionBar(panel, {
                title = ns.T("Equipment Grid", "装备矩阵"),
                stat = "",
                width = 260,
                x = 0,
                y = 0,
            })
            panel.equipmentBar = bar

            state.table = UI:CreateDataTable(panel, {
                name = "equipmentMatrixGrid",
                width = 948,
                rowWidth = 928,
                topOffset = -32,
                bottomOffset = 10,
                toolbarY = 0,
                headerHeight = 26,
                footerHeight = 26,
                rowHeight = 28,
                columnConfig = true,
                hiddenColumns = state.hiddenColumns,
                emptyText = ns.T(
                    "No characters match these filters or no equipment snapshots exist yet. Log in on each character to refresh equipment.",
                    "没有符合筛选条件的角色，或尚未生成装备快照。请逐个登录角色以刷新装备记录。"),
                search = {
                    width = 190,
                    placeholder = ns.T("Search character", "搜索角色"),
                    value = state.search,
                    onChange = function(value)
                        state.search = NormalizeFilter(value)
                        Refresh(panel, UI)
                    end,
                },
                filters = function()
                    return BuildFilterGroups(panel, UI)
                end,
                onRefresh = function()
                    Refresh(panel, UI)
                end,
                getRowKind = function(entry)
                    if entry.type == "realm" then
                        return "group"
                    end
                    return "data"
                end,
                groupHeader = function(entry)
                    return RealmGroupHeader(entry, state, function()
                        Refresh(panel, UI)
                    end)
                end,
                getCell = function(entry, column)
                    return GetCell(entry, column, UI)
                end,
                cellTooltip = function(entry, column)
                    if not column.slot then
                        return nil
                    end
                    local char = entry and entry.type == "character"
                        and entry.char or entry
                    local equipment = type(char and char.equipment) == "table"
                        and char.equipment or nil
                    local itemID = equipment and tonumber(equipment[column.slot]) or nil
                    if itemID and itemID > 0 then
                        return { native = { kind = "item", itemID = itemID } }
                    end
                    return nil
                end,
                onRowClick = function(entry)
                    if entry and entry.type ~= "realm"
                        and type(UI.OpenTab) == "function" then
                        pcall(UI.OpenTab, UI, "characters")
                    end
                end,
            })
            panel.equipmentGrid = state.table
            panel.equipmentTable = state.table

            Refresh(panel, UI)
        end,
        refresh = function(panel, ctx)
            state.panel = panel
            state.ctx = ctx
            Refresh(panel, ns.UI)
        end,
    }
    view._state = state
    return view
end

local function BuildCurrencyView()
    local state = {
        panel = nil,
        ctx = nil,
        search = "",
        scope = "all",
        scopeSelection = { character = true, account = true },
        transferableOnly = false,
        sortColumn = "name",
        sortAscending = true,
        charEntries = {},
        charCurrencies = {},
        currencyRows = {},
        currencyByKey = {},
        matrixRows = {},
        collapsedRealms = {},
        hiddenColumns = {},
        columns = {},
        table = nil,
    }

    local function GetRosterEntries()
        local service = GetRosterService()
        if service and type(service.GetEntries) == "function" then
            local ok, entries = pcall(service.GetEntries, service)
            if ok and type(entries) == "table" then
                return entries
            end
        end
        return {}
    end

    local function GetCurrencyRows()
        local service = GetItemsService()
        if service and type(service.GetCurrencies) == "function" then
            local ok, rows = pcall(service.GetCurrencies, service)
            if ok and type(rows) == "table" then
                return rows
            end
        end
        return {}
    end

    local function CurrencyMatches(row)
        if state.scope == "character" and row.accountWide then
            return false
        end
        if state.scope == "account" and not row.accountWide then
            return false
        end
        if state.transferableOnly and not row.isAccountTransferable then
            return false
        end
        if state.search ~= "" then
            local needle = string.lower(state.search)
            local name = string.lower(tostring(row.name or ""))
            local id = tostring(row.currencyID or "")
            if not name:find(needle, 1, true) and not id:find(needle, 1, true) then
                return false
            end
        end
        return true
    end

    local function CharCurrencyInfo(charEntry, currencyID)
        local key = charEntry and (charEntry.key or charEntry.name) or nil
        if not key then
            return nil
        end
        local currencies = state.charCurrencies[key]
        if type(currencies) ~= "table" then
            return nil
        end
        local id = tonumber(currencyID)
        if not id then
            return nil
        end
        return currencies[id] or currencies[tostring(id)]
    end

    local function CompareCharacters(a, b)
        local columnKey = state.sortColumn or "name"
        local va, vb
        if columnKey == "level" then
            va = tonumber(a.level) or 0
            vb = tonumber(b.level) or 0
        else
            local idText = columnKey:match("^currency:(%d+)$")
            if idText then
                local id = tonumber(idText)
                local ia = CharCurrencyInfo(a, id)
                local ib = CharCurrencyInfo(b, id)
                va = ia and tonumber(ia.quantity) or 0
                vb = ib and tonumber(ib.quantity) or 0
            else
                va = string.lower(tostring(a.name or ""))
                vb = string.lower(tostring(b.name or ""))
            end
        end
        if type(va) == "number" and type(vb) == "number" then
            if va ~= vb then
                if state.sortAscending then
                    return va < vb
                end
                return va > vb
            end
        elseif va ~= vb then
            if state.sortAscending then
                return va < vb
            end
            return va > vb
        end
        return string.lower(tostring(a.name or "")) < string.lower(tostring(b.name or ""))
    end

    local Refresh

    local function SortByColumn(panel, columnKey)
        if columnKey ~= "name" and columnKey ~= "level"
            and not tostring(columnKey):match("^currency:%d+$") then
            return
        end
        if state.sortColumn == columnKey then
            state.sortAscending = not state.sortAscending
        else
            state.sortColumn = columnKey
            state.sortAscending = true
        end
        if Refresh then
            Refresh(panel, ns.UI)
        end
    end

    local function BuildCurrencyColumns(currencyRows, panel, UI)
        local dir = state.sortAscending and "asc" or "desc"
        local rowHeaderWidth = 128
        local levelWidth = 46
        local remaining = 928 - rowHeaderWidth - levelWidth
        local count = #currencyRows
        local minWidth, maxWidth = 56, 72
        local colWidth = count > 0 and math.floor(remaining / count) or minWidth
        if colWidth > maxWidth then
            colWidth = maxWidth
        elseif colWidth < minWidth then
            colWidth = minWidth
        end
        local iconSize = 18
        local columns = {
            {
                key = "name",
                title = ns.T("Character", "角色"),
                label = ns.T("Character", "角色"),
                width = rowHeaderWidth,
                padding = 4,
                headerIndent = 24,
                align = "left",
                kind = "body",
                required = true,
                configurable = false,
                sortable = true,
                sortDir = state.sortColumn == "name" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "name")
                end,
                aggregate = "count",
                aggregateTitle = ns.T("Character", "角色"),
                aggregateDescription = ns.T(
                    "Number of characters after filters are applied.",
                    "当前筛选后的角色数量。"),
                tooltip = function()
                    return {
                        title = ns.T("Character", "角色"),
                        description = ns.T("Click to sort by character name.",
                            "点击按角色名称排序。"),
                        width = 220,
                    }
                end,
            },
            {
                key = "level",
                title = ns.T("Level", "等级"),
                label = ns.T("Level", "等级"),
                width = levelWidth,
                padding = 2,
                align = "right",
                color = "good",
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == "level" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "level")
                end,
                aggregate = "none",
                tooltip = function()
                    return {
                        title = ns.T("Level", "等级"),
                        description = ns.T(
                            "Character level from the latest snapshot. Click to sort.",
                            "最新角色快照中的等级。点击排序。"),
                        width = 240,
                    }
                end,
            },
        }
        for _, currency in ipairs(currencyRows) do
            local currencyRef = currency
            local id = tonumber(currencyRef.currencyID) or 0
            local key = "currency:" .. tostring(id)
            columns[#columns + 1] = {
                key = key,
                currency = currencyRef,
                currencyID = id,
                title = currencyRef.name or ("#" .. tostring(id)),
                label = currencyRef.name or ("#" .. tostring(id)),
                configLabel = currencyRef.name or ("#" .. tostring(id)),
                icon = currencyRef.icon,
                width = colWidth,
                minWidth = minWidth,
                maxWidth = maxWidth,
                padding = 2,
                align = "right",
                iconSize = iconSize,
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == key and dir or nil,
                onClick = function()
                    SortByColumn(panel, key)
                end,
                aggregate = currencyRef.accountWide and "max" or "sum",
                aggregateValue = function(entry)
                    local info = CharCurrencyInfo(entry, id)
                    if type(info) == "table" then
                        return tonumber(info.quantity) or 0
                    end
                    return nil
                end,
                aggregateFormat = function(value)
                    return FormatQuantity(UI, value)
                end,
                aggregateTitle = currencyRef.name or ("#" .. tostring(id)),
                aggregateDescription = currencyRef.accountWide
                    and ns.T(
                        "Account-wide currencies use the account-wide value and are not summed across characters.",
                        "账号共享货币取账号数值，不按角色求和。")
                    or ns.T(
                        "Sum across all filtered characters.",
                        "按当前筛选后的全部角色求和。"),
                tooltip = function()
                    local fields = {
                        {
                            label = ns.T("Currency ID", "货币 ID"),
                            value = id > 0 and tostring(id) or "·",
                        },
                        {
                            label = ns.T("Warband total", "战团合计"),
                            value = FormatQuantity(UI, currencyRef.total),
                        },
                        {
                            label = ns.T("Characters tracked", "已记录角色"),
                            value = tostring(currencyRef.count or #(currencyRef.chars or {})),
                        },
                    }
                    local tags = {}
                    if currencyRef.accountWide then
                        tags[#tags + 1] = ns.T("Account-wide", "账号共享")
                    end
                    if currencyRef.isAccountTransferable then
                        tags[#tags + 1] = ns.T("Warband transferable", "可战团转移")
                    end
                    local description = #tags > 0
                        and table.concat(tags, " · ")
                        or ns.T("Per-character currency", "角色货币")
                    description = description
                        .. ns.T(" Click to sort by this currency.", " 点击按该货币排序。")
                    return {
                        title = currencyRef.name or ("#" .. tostring(id)),
                        description = description,
                        fields = fields,
                        width = 280,
                    }
                end,
            }
        end
        return columns
    end

    local function BuildCurrencyRows(entries)
        local byRealm = {}
        local realmNames = {}
        for _, entry in ipairs(entries) do
            local realm = type(entry.realm) == "string" and entry.realm ~= ""
                and entry.realm or ns.T("Unknown Realm", "未知服务器")
            local bucket = byRealm[realm]
            if not bucket then
                bucket = {}
                byRealm[realm] = bucket
                realmNames[#realmNames + 1] = realm
            end
            bucket[#bucket + 1] = entry
        end
        table.sort(realmNames, function(a, b)
            return string.lower(a) < string.lower(b)
        end)
        local rows = {}
        for _, realm in ipairs(realmNames) do
            local bucket = byRealm[realm]
            table.sort(bucket, CompareCharacters)
            rows[#rows + 1] = {
                type = "realm",
                key = "realm:" .. realm,
                realm = realm,
                count = #bucket,
                members = bucket,
            }
            if not IsRealmCollapsed(state, realm) then
                for _, entry in ipairs(bucket) do
                    rows[#rows + 1] = {
                        type = "character",
                        key = "char:" .. tostring(entry.key or entry.name),
                        char = entry,
                    }
                end
            end
        end
        return rows
    end

    local function SumMembers(members, currency)
        local sum, maxValue, hasData = 0, 0, false
        for _, member in ipairs(members or {}) do
            local info = CharCurrencyInfo(member, currency.currencyID)
            if type(info) == "table" then
                local qty = tonumber(info.quantity) or 0
                hasData = true
                sum = sum + qty
                if qty > maxValue then
                    maxValue = qty
                end
            end
        end
        return hasData, sum, maxValue
    end

    local function BuildCurrencyCell(entry, column, UI)
        if column.key == "name" then
            if entry.type == "subtotal" then
                return {
                    text = string.format(ns.T("Subtotal: %d", "小计：%d 个角色"),
                        entry.count or 0),
                    color = "muted",
                    kind = "body",
                }
            end
            local char = entry.char
            local info = ClassInfo(char.classToken,
                char.raw and char.raw.classID or nil)
            return {
                text = char.name or "?",
                color = info and info.color or "text",
                icon = info and info.icon or nil,
                kind = "body",
            }
        end
        if entry.type == "subtotal" then
            if column.key == "level" then
                return { text = "", color = "muted" }
            end
            local currency = column.currency
            if not currency then
                return { text = "·", color = "muted" }
            end
            if currency.accountWide then
                return { text = "·", color = "muted" }
            end
            local hasData, sum = SumMembers(entry.members, currency)
            if not hasData then
                return { text = "·", color = "muted" }
            end
            if sum <= 0 then
                return { text = "0", color = "muted" }
            end
            return { text = FormatQuantity(UI, sum), color = "value" }
        end
        local char = entry.char
        if column.key == "level" then
            return {
                text = tostring(tonumber(char and char.level) or 0),
                color = "good",
            }
        end
        local currency = column.currency
        if not currency then
            return { text = "·", color = "muted" }
        end
        local info = CharCurrencyInfo(char, currency.currencyID)
        if type(info) ~= "table" then
            return { text = "·", color = "muted" }
        end
        local qty = tonumber(info.quantity) or 0
        if qty <= 0 then
            return { text = "0", color = "muted" }
        end
        return {
            text = FormatQuantity(UI, qty),
            color = currency.accountWide and "accent" or "value",
        }
    end

    local function BuildFilterGroups(panel, UI)
        local scopeOptions = {
            { value = "character", text = ns.T("Character only", "仅角色货币") },
            { value = "account", text = ns.T("Account-wide only", "仅账号共享") },
        }
        return {
            {
                key = "scope",
                title = ns.T("Currency scope", "货币范围"),
                multiple = true,
                options = function()
                    return scopeOptions
                end,
                getSelected = function()
                    return state.scopeSelection
                end,
                onChange = function(selected)
                    local nextSelection = {}
                    local character = selected and selected.character == true or false
                    local account = selected and selected.account == true or false
                    if character then
                        nextSelection.character = true
                    end
                    if account then
                        nextSelection.account = true
                    end
                    state.scopeSelection = nextSelection
                    if character and not account then
                        state.scope = "character"
                    elseif account and not character then
                        state.scope = "account"
                    else
                        state.scope = "all"
                    end
                    Refresh(panel, UI)
                end,
            },
            {
                key = "transferable",
                title = ns.T("Warband transfer", "战团转移"),
                mode = "toggle",
                options = function()
                    return {
                        { value = "only", text = ns.T("Warband transferable only", "仅可战团转移") },
                    }
                end,
                getValue = function()
                    return state.transferableOnly and "only" or ""
                end,
                onSelect = function(value)
                    state.transferableOnly = value == "only"
                    Refresh(panel, UI)
                end,
            },
        }
    end

    Refresh = function(panel, UI)
        if not panel then
            return
        end
        UI = UI or ns.UI
        if not UI then
            return
        end
        local entries = GetRosterEntries()
        state.charEntries = entries
        local charCurrencies = {}
        local service = GetItemsService()
        if service and type(service.GetCharacterCurrencies) == "function" then
            for _, entry in ipairs(entries) do
                local key = entry.key or entry.name
                if key then
                    local ok, currencies = pcall(service.GetCharacterCurrencies,
                        service, key)
                    if ok and type(currencies) == "table" then
                        charCurrencies[key] = currencies
                    end
                end
            end
        end
        state.charCurrencies = charCurrencies

        local filtered = {}
        for _, row in ipairs(GetCurrencyRows()) do
            if CurrencyMatches(row) then
                filtered[#filtered + 1] = row
            end
        end
        table.sort(filtered, function(a, b)
            local ta, tb = tonumber(a.total) or 0, tonumber(b.total) or 0
            if ta ~= tb then
                return ta > tb
            end
            return string.lower(tostring(a.name or a.currencyID or ""))
                < string.lower(tostring(b.name or b.currencyID or ""))
        end)
        state.currencyRows = filtered
        state.currencyByKey = {}
        for _, row in ipairs(filtered) do
            state.currencyByKey["currency:" .. tostring(tonumber(row.currencyID) or 0)] = row
        end
        if state.sortColumn ~= "name" and state.sortColumn ~= "level"
            and not state.currencyByKey[state.sortColumn] then
            state.sortColumn = "name"
            state.sortAscending = true
        end

        local columns = BuildCurrencyColumns(filtered, panel, UI)
        state.columns = columns
        local rows = #filtered > 0 and BuildCurrencyRows(entries) or {}
        state.matrixRows = rows
        panel.currencyRows = filtered
        panel.currencyMatrixRows = rows
        panel.currencyColumns = columns
        if panel.currencyBar then
            panel.currencyBar:SetStat("")
        end
        if state.table then
            state.table:Update(columns, rows, entries)
        end
    end

    local view = {
        id = "grids.currencies",
        title = ns.T("Currency Grid", "货币矩阵"),
        keywords = { "currency", "currencies", "account-wide", "transferable", "货币", "账号共享", "可转移" },
        create = function(panel, ctx)
            local UI = ns.UI
            if not UI then
                return
            end
            state.panel = panel
            state.ctx = ctx
            panel.currencyState = state

            local bar = UI:CreateSectionBar(panel, {
                title = ns.T("Currency Grid", "货币矩阵"),
                stat = "",
                width = 260,
                x = 0,
                y = 0,
            })
            panel.currencyBar = bar

            state.table = UI:CreateDataTable(panel, {
                name = "currencyMatrixGrid",
                overscan = 0,
                width = 948,
                rowWidth = 928,
                topOffset = -32,
                bottomOffset = 10,
                toolbarY = 0,
                headerHeight = 26,
                footerHeight = 26,
                rowHeight = 28,
                columnConfig = true,
                hiddenColumns = state.hiddenColumns,
                emptyText = ns.T(
                    "No currency data matches these filters. Open the currency panel on a character to refresh currency snapshots.",
                    "没有符合筛选条件的货币数据。请在角色上打开货币面板以刷新货币快照。"),
                search = {
                    width = 190,
                    placeholder = ns.T("Search currency", "搜索货币"),
                    value = state.search,
                    onChange = function(value)
                        state.search = NormalizeFilter(value)
                        Refresh(panel, UI)
                    end,
                },
                filters = function()
                    return BuildFilterGroups(panel, UI)
                end,
                onRefresh = function()
                    Refresh(panel, UI)
                end,
                getRowKind = function(entry)
                    if entry.type == "realm" then
                        return "group"
                    elseif entry.type == "subtotal" then
                        return "subtotal"
                    end
                    return "data"
                end,
                groupHeader = function(entry)
                    return RealmGroupHeader(entry, state, function()
                        Refresh(panel, UI)
                    end)
                end,
                getCell = function(entry, column)
                    return BuildCurrencyCell(entry, column, UI)
                end,
                rowTooltip = function(entry)
                    if not entry then
                        return nil
                    end
                    if entry.type == "realm" then
                        return {
                            title = entry.realm or ns.T("Unknown Realm", "未知服务器"),
                            description = string.format(ns.T(
                                "%d characters on this realm. Column values use the same aggregation logic as the footer.",
                                "该服务器有 %d 个角色。各列数值按表尾相同的汇总逻辑计算。"),
                                entry.count or 0),
                            width = 320,
                        }
                    elseif entry.type == "subtotal" then
                        return {
                            title = ns.T("Realm Subtotal", "服务器小计"),
                            description = ns.T(
                                "Sum of per-character currencies for this realm. Account-wide currencies are not summed in realm subtotals.",
                                "该服务器角色货币的合计；账号共享货币不计入服务器小计。"),
                            width = 300,
                        }
                    end
                    local char = entry.char
                    if not char then
                        return nil
                    end
                    local info = ClassInfo(char.classToken,
                        char.raw and char.raw.classID or nil)
                    return {
                        title = string.format("%s - %s", char.name or "?", char.realm or "?"),
                        description = string.format(ns.T("Level %d · %s", "等级 %d · %s"),
                            tonumber(char.level) or 0,
                            info and info.name or ClassLabel(char.classToken,
                                char.raw and char.raw.classID or nil)),
                        width = 220,
                    }
                end,
                onRowClick = function(entry)
                    if entry and entry.type == "character"
                        and type(UI.OpenTab) == "function" then
                        pcall(UI.OpenTab, UI, "characters")
                    end
                end,
            })
            panel.currencyGrid = state.table
            panel.currencyTable = state.table

            Refresh(panel, UI)
        end,
        refresh = function(panel, ctx)
            state.panel = panel
            state.ctx = ctx
            Refresh(panel, ns.UI)
        end,
    }
    view._state = state
    return view
end

local function BuildProfessionsView()
    local state = {
        panel = nil,
        ctx = nil,
        search = "",
        expansion = nil,
        onlyKnown = false,
        sortColumn = "name",
        sortAscending = true,
        allDefs = {},
        charSkills = {},
        professionCounts = {},
        charEntries = {},
        professionRows = {},
        matrixRows = {},
        collapsedRealms = {},
        hiddenColumns = {},
        columns = {},
        table = nil,
    }

    local function GetRosterEntries()
        local service = GetRosterService()
        if service and type(service.GetEntries) == "function" then
            local ok, entries = pcall(service.GetEntries, service)
            if ok and type(entries) == "table" then
                return entries
            end
        end
        return {}
    end

    local function ResolveExpansion(service)
        if state.expansion and state.expansion ~= "" then
            return state.expansion
        end
        if service and type(service.GetCurrentExpansionKey) == "function" then
            local ok, key = pcall(service.GetCurrentExpansionKey, service)
            if ok and type(key) == "string" and key ~= "" then
                state.expansion = key
                return key
            end
        end
        state.expansion = "midnight"
        return state.expansion
    end

    local function ProfessionName(service, def)
        if service and type(service.GetProfessionName) == "function" then
            local ok, name = pcall(service.GetProfessionName, service, def.id)
            if ok and type(name) == "string" and name ~= "" then
                return name
            end
        end
        if ns.isZh and type(def.zh) == "string" and def.zh ~= "" then
            return def.zh
        end
        return tostring(def.en or def.id or "")
    end

    local function CharProfessionInfo(entry, profId)
        local key = entry and (entry.key or entry.name) or nil
        if not key then
            return nil
        end
        local skills = state.charSkills[key]
        if type(skills) ~= "table" then
            return nil
        end
        return skills[profId]
    end

    local function CompareCharacters(a, b)
        local columnKey = state.sortColumn or "name"
        local va, vb
        if columnKey == "level" then
            va = tonumber(a.level) or 0
            vb = tonumber(b.level) or 0
        else
            local profId = columnKey:match("^profession:(.+)$")
            if profId then
                local ia = CharProfessionInfo(a, profId)
                local ib = CharProfessionInfo(b, profId)
                va = ia and tonumber(ia.skill) or 0
                vb = ib and tonumber(ib.skill) or 0
            else
                va = string.lower(tostring(a.name or ""))
                vb = string.lower(tostring(b.name or ""))
            end
        end
        if type(va) == "number" and type(vb) == "number" then
            if va ~= vb then
                if state.sortAscending then
                    return va < vb
                end
                return va > vb
            end
        elseif va ~= vb then
            if state.sortAscending then
                return va < vb
            end
            return va > vb
        end
        return string.lower(tostring(a.name or "")) < string.lower(tostring(b.name or ""))
    end

    local Refresh

    local function SortByColumn(panel, columnKey)
        if columnKey ~= "name" and columnKey ~= "level"
            and not tostring(columnKey):match("^profession:.+$") then
            return
        end
        if state.sortColumn == columnKey then
            state.sortAscending = not state.sortAscending
        else
            state.sortColumn = columnKey
            state.sortAscending = true
        end
        if Refresh then
            Refresh(panel, ns.UI)
        end
    end

    local function BuildProfessionColumns(service, defs, panel, UI, expansion)
        local dir = state.sortAscending and "asc" or "desc"
        local rowHeaderWidth = 128
        local levelWidth = 46
        local remaining = 928 - rowHeaderWidth - levelWidth
        local count = #defs
        local minWidth, maxWidth = 52, 64
        local colWidth = count > 0 and math.floor(remaining / count) or minWidth
        if colWidth > maxWidth then
            colWidth = maxWidth
        elseif colWidth < minWidth then
            colWidth = minWidth
        end
        local iconSize = 18
        local columns = {
            {
                key = "name",
                title = ns.T("Character", "角色"),
                label = ns.T("Character", "角色"),
                width = rowHeaderWidth,
                padding = 4,
                headerIndent = 24,
                align = "left",
                kind = "body",
                required = true,
                configurable = false,
                sortable = true,
                sortDir = state.sortColumn == "name" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "name")
                end,
                aggregate = "count",
                aggregateTitle = ns.T("Character", "角色"),
                aggregateDescription = ns.T(
                    "Number of characters after filters are applied.",
                    "当前筛选后的角色数量。"),
                tooltip = function()
                    return {
                        title = ns.T("Character", "角色"),
                        description = ns.T("Click to sort by character name.",
                            "点击按角色名称排序。"),
                        width = 220,
                    }
                end,
            },
            {
                key = "level",
                title = ns.T("Level", "等级"),
                label = ns.T("Level", "等级"),
                width = levelWidth,
                padding = 2,
                align = "right",
                color = "good",
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == "level" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "level")
                end,
                aggregate = "none",
                tooltip = function()
                    return {
                        title = ns.T("Level", "等级"),
                        description = ns.T(
                            "Character level from the latest snapshot. Click to sort.",
                            "最新角色快照中的等级。点击排序。"),
                        width = 240,
                    }
                end,
            },
        }
        for _, def in ipairs(defs) do
            local defRef = def
            local profId = def.id
            local key = "profession:" .. tostring(profId)
            local name = ProfessionName(service, defRef)
            local icon = nil
            if service and type(service.GetProfessionIcon) == "function" then
                local ok, value = pcall(service.GetProfessionIcon, service, profId)
                if ok then
                    icon = value
                end
            end
            columns[#columns + 1] = {
                key = key,
                professionId = profId,
                profession = defRef,
                title = name,
                label = name,
                configLabel = name,
                icon = icon,
                width = colWidth,
                minWidth = minWidth,
                maxWidth = maxWidth,
                padding = 2,
                align = "right",
                iconSize = iconSize,
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == key and dir or nil,
                onClick = function()
                    SortByColumn(panel, key)
                end,
                aggregate = "count",
                aggregateValue = function(entry)
                    local info = CharProfessionInfo(entry, profId)
                    if type(info) == "table" then
                        local skill = tonumber(info.skill) or 0
                        if skill > 0 then
                            return skill
                        end
                    end
                    return nil
                end,
                aggregateTitle = name,
                aggregateDescription = ns.T(
                    "Number of filtered characters with skill in this profession.",
                    "当前筛选角色中已记录该专业的角色数量。"),
                tooltip = function()
                    local tracked = tonumber(state.professionCounts[profId]) or 0
                    local expansionName = expansion
                    if service and type(service.GetExpansionName) == "function" then
                        local ok, value = pcall(service.GetExpansionName, service, expansion)
                        if ok and type(value) == "string" and value ~= "" then
                            expansionName = value
                        end
                    end
                    return {
                        title = name,
                        description = ns.T(
                            "Profession skill recorded for the selected expansion. Click to sort.",
                            "所选资料片记录的专业技能等级。点击排序。"),
                        fields = {
                            {
                                label = ns.T("Expansion", "资料片"),
                                value = tostring(expansionName or "·"),
                            },
                            {
                                label = ns.T("Characters tracked", "已记录角色"),
                                value = tostring(tracked),
                            },
                        },
                        width = 280,
                    }
                end,
            }
        end
        return columns
    end

    local function BuildMatrixRows(filtered)
        local byRealm = {}
        local realmNames = {}
        for _, entry in ipairs(filtered) do
            local realm = type(entry.realm) == "string" and entry.realm ~= ""
                and entry.realm or ns.T("Unknown Realm", "未知服务器")
            local bucket = byRealm[realm]
            if not bucket then
                bucket = {}
                byRealm[realm] = bucket
                realmNames[#realmNames + 1] = realm
            end
            bucket[#bucket + 1] = entry
        end
        table.sort(realmNames, function(a, b)
            return string.lower(a) < string.lower(b)
        end)
        local rows = {}
        for _, realm in ipairs(realmNames) do
            local bucket = byRealm[realm]
            table.sort(bucket, CompareCharacters)
            rows[#rows + 1] = {
                type = "realm",
                key = "realm:" .. realm,
                realm = realm,
                count = #bucket,
                members = bucket,
            }
            if not IsRealmCollapsed(state, realm) then
                for _, entry in ipairs(bucket) do
                    rows[#rows + 1] = {
                        type = "character",
                        key = "char:" .. tostring(entry.key or entry.name),
                        char = entry,
                    }
                end
            end
        end
        return rows
    end

    local function CountMembers(members, profId)
        local count = 0
        for _, member in ipairs(members or {}) do
            local info = CharProfessionInfo(member, profId)
            if type(info) == "table" then
                count = count + 1
            end
        end
        return count
    end

    local function BuildProfessionsCell(entry, column, UI)
        if column.key == "name" then
            if entry.type == "subtotal" then
                return {
                    text = string.format(ns.T("Subtotal: %d", "小计：%d 个角色"),
                        entry.count or 0),
                    color = "muted",
                    kind = "body",
                }
            end
            local char = entry.char
            local info = ClassInfo(char.classToken,
                char.raw and char.raw.classID or nil)
            return {
                text = char.name or "?",
                color = info and info.color or "text",
                icon = info and info.icon or nil,
                kind = "body",
            }
        end
        if entry.type == "subtotal" then
            if column.key == "level" then
                return { text = "", color = "muted" }
            end
            local profId = column.professionId
            if not profId then
                return { text = "·", color = "muted" }
            end
            local count = CountMembers(entry.members, profId)
            if count <= 0 then
                return { text = "·", color = "muted" }
            end
            return { text = tostring(count), color = "muted" }
        end
        local char = entry.char
        if column.key == "level" then
            return {
                text = tostring(tonumber(char and char.level) or 0),
                color = "good",
            }
        end
        local profId = column.professionId
        if not profId then
            return { text = "·", color = "muted" }
        end
        local info = CharProfessionInfo(char, profId)
        if type(info) ~= "table" then
            return { text = "·", color = "muted" }
        end
        local skill = tonumber(info.skill) or 0
        local maxSkill = tonumber(info.maxSkill) or 0
        local color = "value"
        if skill <= 0 then
            color = "muted"
        elseif maxSkill > 0 and skill >= maxSkill then
            color = "good"
        end
        return {
            text = FormatQuantity(UI, skill),
            color = color,
        }
    end

    local function BuildFilterGroups(panel, UI)
        local expansionOptions = {}
        local service = GetProfessionsService()
        if service and type(service.GetExpansionDefs) == "function" then
            local ok, defs = pcall(service.GetExpansionDefs, service)
            if ok and type(defs) == "table" then
                for _, def in ipairs(defs) do
                    local text = tostring(def.en or def.key or "")
                    if service and type(service.GetExpansionName) == "function" then
                        local okName, name = pcall(service.GetExpansionName, service, def.key)
                        if okName and type(name) == "string" and name ~= "" then
                            text = name
                        end
                    end
                    expansionOptions[#expansionOptions + 1] = {
                        value = def.key,
                        text = text,
                    }
                end
            end
        end
        return {
            {
                key = "expansion",
                title = ns.T("Expansion", "资料片"),
                options = function()
                    return expansionOptions
                end,
                getValue = function()
                    return ResolveExpansion(GetProfessionsService())
                end,
                onSelect = function(value)
                    if type(value) == "string" and value ~= "" then
                        state.expansion = value
                        Refresh(panel, UI)
                    end
                end,
            },
            {
                key = "known",
                title = ns.T("Profession scope", "专业范围"),
                mode = "toggle",
                options = function()
                    return {
                        { value = "only", text = ns.T("Only known professions", "仅已学专业") },
                    }
                end,
                getValue = function()
                    return state.onlyKnown and "only" or ""
                end,
                onSelect = function(value)
                    state.onlyKnown = value == "only"
                    Refresh(panel, UI)
                end,
            },
        }
    end

    Refresh = function(panel, UI)
        if not panel then
            return
        end
        UI = UI or ns.UI
        if not UI then
            return
        end
        local service = GetProfessionsService()
        local expansion = ResolveExpansion(service)
        local entries = GetRosterEntries()
        state.charEntries = entries
        local allDefs = {}
        if service and type(service.GetProfessionDefs) == "function" then
            local ok, defs = pcall(service.GetProfessionDefs, service)
            if ok and type(defs) == "table" then
                for _, def in ipairs(defs) do
                    if type(def) == "table" and def.id then
                        allDefs[#allDefs + 1] = def
                    end
                end
            end
        end
        state.allDefs = allDefs

        local charSkills = {}
        local professionCounts = {}
        for _, def in ipairs(allDefs) do
            local profId = def.id
            professionCounts[profId] = 0
            if service and type(service.GetSkillEntries) == "function" then
                local ok, list = pcall(service.GetSkillEntries, service, profId, expansion)
                if ok and type(list) == "table" then
                    for _, skillEntry in ipairs(list) do
                        local ckey = type(skillEntry) == "table" and skillEntry.charKey or nil
                        if ckey then
                            local bucket = charSkills[ckey]
                            if not bucket then
                                bucket = {}
                                charSkills[ckey] = bucket
                            end
                            bucket[profId] = skillEntry
                            professionCounts[profId] = professionCounts[profId] + 1
                        end
                    end
                end
            end
        end
        state.charSkills = charSkills
        state.professionCounts = professionCounts

        local search = string.lower(state.search or "")
        local visibleDefs = {}
        if search ~= "" then
            for _, def in ipairs(allDefs) do
                local name = string.lower(ProfessionName(service, def))
                local id = string.lower(tostring(def.id or ""))
                local en = string.lower(tostring(def.en or ""))
                if name:find(search, 1, true) or id:find(search, 1, true)
                    or en:find(search, 1, true) then
                    visibleDefs[#visibleDefs + 1] = def
                end
            end
        end
        local professionSearchMatched = search ~= "" and #visibleDefs > 0
        if not professionSearchMatched then
            visibleDefs = {}
            for _, def in ipairs(allDefs) do
                visibleDefs[#visibleDefs + 1] = def
            end
        end

        local filtered = {}
        for _, entry in ipairs(entries) do
            local matches = true
            if search ~= "" and not professionSearchMatched then
                local haystack = string.lower(table.concat({
                    tostring(entry.name or ""),
                    tostring(entry.realm or ""),
                    tostring(entry.class or ""),
                    ClassLabel(entry.classToken, entry.raw and entry.raw.classID or nil),
                }, " "))
                matches = haystack:find(search, 1, true) ~= nil
            end
            if matches and state.onlyKnown then
                local any = false
                for _, def in ipairs(visibleDefs) do
                    local info = CharProfessionInfo(entry, def.id)
                    if type(info) == "table" then
                        any = true
                        break
                    end
                end
                matches = any
            end
            if matches then
                filtered[#filtered + 1] = entry
            end
        end

        local validSort = state.sortColumn == "name" or state.sortColumn == "level"
        if not validSort and type(state.sortColumn) == "string" then
            local profId = state.sortColumn:match("^profession:(.+)$")
            if profId then
                for _, def in ipairs(visibleDefs) do
                    if def.id == profId then
                        validSort = true
                        break
                    end
                end
            end
        end
        if not validSort then
            state.sortColumn = "name"
            state.sortAscending = true
        end

        local columns = BuildProfessionColumns(service, visibleDefs, panel, UI, expansion)
        state.columns = columns
        state.professionRows = filtered
        local rows = (#filtered > 0 and #visibleDefs > 0) and BuildMatrixRows(filtered) or {}
        state.matrixRows = rows
        panel.professionRows = filtered
        panel.professionDefs = visibleDefs
        panel.professionColumns = columns
        panel.professionMatrixRows = rows
        if panel.professionBar then
            panel.professionBar:SetStat("")
        end
        if state.table then
            state.table:Update(columns, rows, filtered)
        end
    end

    local view = {
        id = "grids.professions",
        title = ns.T("Profession Grid", "专业矩阵"),
        keywords = { "profession", "professions", "skills", "expansion", "专业", "技能", "熟练度", "资料片" },
        create = function(panel, ctx)
            local UI = ns.UI
            if not UI then
                return
            end
            state.panel = panel
            state.ctx = ctx
            panel.professionState = state

            local bar = UI:CreateSectionBar(panel, {
                title = ns.T("Profession Grid", "专业矩阵"),
                stat = "",
                width = 260,
                x = 0,
                y = 0,
            })
            panel.professionBar = bar

            state.table = UI:CreateDataTable(panel, {
                name = "professionMatrixGrid",
                width = 948,
                rowWidth = 928,
                topOffset = -32,
                bottomOffset = 10,
                toolbarY = 0,
                headerHeight = 26,
                footerHeight = 26,
                rowHeight = 28,
                columnConfig = true,
                hiddenColumns = state.hiddenColumns,
                emptyText = ns.T(
                    "No profession data matches these filters. Open a profession window on a character to refresh skill snapshots.",
                    "没有符合筛选条件的专业数据。请在角色上打开专业窗口以刷新技能快照。"),
                search = {
                    width = 190,
                    placeholder = ns.T("Search name or profession", "搜索角色或专业"),
                    value = state.search,
                    onChange = function(value)
                        state.search = NormalizeFilter(value)
                        Refresh(panel, UI)
                    end,
                },
                filters = function()
                    return BuildFilterGroups(panel, UI)
                end,
                onRefresh = function()
                    Refresh(panel, UI)
                end,
                getRowKind = function(entry)
                    if entry.type == "realm" then
                        return "group"
                    elseif entry.type == "subtotal" then
                        return "subtotal"
                    end
                    return "data"
                end,
                groupHeader = function(entry)
                    return RealmGroupHeader(entry, state, function()
                        Refresh(panel, UI)
                    end)
                end,
                getCell = function(entry, column)
                    return BuildProfessionsCell(entry, column, UI)
                end,
                rowTooltip = function(entry)
                    if not entry then
                        return nil
                    end
                    if entry.type == "realm" then
                        return {
                            title = entry.realm or ns.T("Unknown Realm", "未知服务器"),
                            description = string.format(ns.T(
                                "%d characters on this realm. Column values use the same aggregation logic as the footer.",
                                "该服务器有 %d 个角色。各列数值按表尾相同的汇总逻辑计算。"),
                                entry.count or 0),
                            width = 320,
                        }
                    elseif entry.type == "subtotal" then
                        return {
                            title = ns.T("Realm Subtotal", "服务器小计"),
                            description = ns.T(
                                "Number of characters on this realm with each profession recorded in the selected expansion.",
                                "该服务器在所选资料片中已记录各专业的角色数量。"),
                            width = 300,
                        }
                    end
                    local char = entry.char
                    if not char then
                        return nil
                    end
                    local service = GetProfessionsService()
                    local info = ClassInfo(char.classToken,
                        char.raw and char.raw.classID or nil)
                    local description = string.format(ns.T("Level %d · %s", "等级 %d · %s"),
                        tonumber(char.level) or 0,
                        info and info.name or ClassLabel(char.classToken,
                            char.raw and char.raw.classID or nil))
                    local learned = {}
                    for _, def in ipairs(state.allDefs or {}) do
                        local skillInfo = CharProfessionInfo(char, def.id)
                        if type(skillInfo) == "table" then
                            learned[#learned + 1] = string.format("%s %d/%d",
                                ProfessionName(service, def),
                                math.floor(tonumber(skillInfo.skill) or 0),
                                math.floor(tonumber(skillInfo.maxSkill) or 0))
                        end
                    end
                    if #learned > 0 then
                        description = description .. "\n" .. table.concat(learned, " · ")
                    else
                        description = description .. "\n"
                            .. ns.T("No professions recorded in this expansion.",
                                "该资料片未记录专业。")
                    end
                    return {
                        title = string.format("%s - %s", char.name or "?", char.realm or "?"),
                        description = description,
                        width = 320,
                    }
                end,
                onRowClick = function(entry)
                    if entry and entry.type == "character"
                        and type(UI.OpenTab) == "function" then
                        pcall(UI.OpenTab, UI, "characters")
                    end
                end,
            })
            panel.professionGrid = state.table
            panel.professionTable = state.table

            Refresh(panel, UI)
        end,
        refresh = function(panel, ctx)
            state.panel = panel
            state.ctx = ctx
            Refresh(panel, ns.UI)
        end,
    }
    view._state = state
    return view
end

local function BuildMythicPlusView()
    local state = {
        panel = nil,
        ctx = nil,
        search = "",
        vaultReadyOnly = false,
        sortColumn = "name",
        sortAscending = true,
        charEntries = {},
        mythicByKey = {},
        allMaps = {},
        maps = {},
        matrixRows = {},
        collapsedRealms = {},
        hiddenColumns = {},
        columns = {},
        table = nil,
        now = 0,
    }

    local function FormatRunTime(seconds)
        seconds = math.max(0, math.floor(tonumber(seconds) or 0))
        if seconds <= 0 then
            return "·"
        end
        return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
    end

    local function LevelText(level)
        level = tonumber(level)
        if not level or level <= 0 then
            return "·"
        end
        return string.format("+%d", math.floor(level))
    end

    local function ResolveMapInfo(mapID)
        local info = { mapID = mapID }
        local challenge = rawget(_G, "C_ChallengeMode")
        if type(challenge) == "table" and type(challenge.GetMapUIInfo) == "function" then
            local results = { pcall(challenge.GetMapUIInfo, mapID) }
            if results[1] then
                if type(results[2]) == "string" and results[2] ~= "" then
                    info.name = results[2]
                end
                if type(results[4]) == "number" or type(results[4]) == "string" then
                    info.icon = results[4]
                end
                if tonumber(results[3]) then
                    info.timeLimit = tonumber(results[3])
                end
            end
        end
        return info
    end

    local function MapDisplayName(entry, mapID)
        if type(entry) == "table" and type(entry.name) == "string" and entry.name ~= "" then
            return entry.name
        end
        local id = tonumber(entry and entry.mapID) or tonumber(mapID) or 0
        return string.format(ns.T("Dungeon #%d", "地下城 #%d"), id)
    end

    local function GetRosterEntries()
        local service = GetRosterService()
        if service and type(service.GetEntries) == "function" then
            local ok, entries = pcall(service.GetEntries, service)
            if ok and type(entries) == "table" then
                return entries
            end
        end
        return {}
    end

    local function GetTrackerSnapshots()
        local service = GetDungeonService()
        if service and type(service.GetTrackerCharacters) == "function" then
            local ok, list = pcall(service.GetTrackerCharacters, service)
            if ok and type(list) == "table" then
                return list
            end
        end
        return {}
    end

    local function GetMythic(entry)
        local key = entry and (entry.key or entry.name) or nil
        if not key then
            return nil
        end
        return state.mythicByKey[key]
    end

    local function WeeklyActive(mp, now)
        if type(mp) ~= "table" then
            return false
        end
        local reset = tonumber(mp.weeklyResetAt)
        if reset and reset > 0 and now and now >= reset then
            return false
        end
        return true
    end

    local function GetKeystone(mp)
        if type(mp) == "table" and type(mp.keystone) == "table" then
            return mp.keystone
        end
        return nil
    end

    local function GetBest(mp, mapID, now)
        if not WeeklyActive(mp, now) or type(mp.bests) ~= "table" then
            return nil
        end
        local best = mp.bests[mapID] or mp.bests[tostring(mapID)]
        if type(best) == "table" and (tonumber(best.level) or 0) > 0 then
            return best
        end
        return nil
    end

    local function BestList(mp, now)
        local list = {}
        if not WeeklyActive(mp, now) or type(mp.bests) ~= "table" then
            return list
        end
        for _, best in pairs(mp.bests) do
            if type(best) == "table" and (tonumber(best.level) or 0) > 0 then
                list[#list + 1] = best
            end
        end
        table.sort(list, function(a, b)
            local la, lb = tonumber(a.level) or 0, tonumber(b.level) or 0
            if la ~= lb then
                return la > lb
            end
            local da, db = tonumber(a.duration) or 0, tonumber(b.duration) or 0
            if da ~= db then
                return da < db
            end
            return MapDisplayName(a) < MapDisplayName(b)
        end)
        return list
    end

    local function GetVaultStats(mp, now)
        local active = WeeklyActive(mp, now)
        local activities = {}
        local available = false
        if active and type(mp.vault) == "table" then
            available = mp.vault.available == true
            if type(mp.vault.activities) == "table" then
                for _, activity in ipairs(mp.vault.activities) do
                    if type(activity) == "table" then
                        activities[#activities + 1] = activity
                    end
                end
            end
        end
        table.sort(activities, function(a, b)
            return (tonumber(a.index) or 0) < (tonumber(b.index) or 0)
        end)
        local unlocked = 0
        for _, activity in ipairs(activities) do
            local progress = tonumber(activity.progress) or 0
            local threshold = tonumber(activity.threshold) or 0
            if threshold > 0 and progress >= threshold then
                unlocked = unlocked + 1
            end
        end
        return {
            activities = activities,
            unlocked = unlocked,
            total = #activities,
            available = available,
            expired = type(mp) == "table" and not active,
        }
    end

    local function CompareCharacters(a, b)
        local columnKey = state.sortColumn or "name"
        local function SortValue(entry)
            if columnKey == "level" then
                return tonumber(entry.level) or 0
            end
            local mp = GetMythic(entry)
            if columnKey == "keystone" then
                local keystone = GetKeystone(mp)
                return keystone and tonumber(keystone.level) or 0
            elseif columnKey == "vault" then
                local stats = GetVaultStats(mp, state.now)
                return (stats.unlocked or 0) * 1000 + (stats.total or 0)
            end
            local mapIDText = columnKey:match("^map:(%d+)$")
            if mapIDText then
                local best = GetBest(mp, tonumber(mapIDText), state.now)
                return best and tonumber(best.level) or 0
            end
            return string.lower(tostring(entry.name or ""))
        end
        local va, vb = SortValue(a), SortValue(b)
        if type(va) == "number" and type(vb) == "number" then
            if va ~= vb then
                if state.sortAscending then
                    return va < vb
                end
                return va > vb
            end
        elseif va ~= vb then
            if state.sortAscending then
                return va < vb
            end
            return va > vb
        end
        return string.lower(tostring(a.name or "")) < string.lower(tostring(b.name or ""))
    end

    local Refresh

    local function SortByColumn(panel, columnKey)
        if columnKey ~= "name" and columnKey ~= "level"
            and columnKey ~= "keystone" and columnKey ~= "vault"
            and not tostring(columnKey):match("^map:%d+$") then
            return
        end
        if state.sortColumn == columnKey then
            state.sortAscending = not state.sortAscending
        else
            state.sortColumn = columnKey
            state.sortAscending = true
        end
        if Refresh then
            Refresh(panel, ns.UI)
        end
    end

    local function MaxMemberKeystone(entry)
        local maxLevel = 0
        for _, member in ipairs(entry.members or {}) do
            local keystone = GetKeystone(GetMythic(member))
            local level = keystone and tonumber(keystone.level) or 0
            if level > maxLevel then
                maxLevel = level
            end
        end
        return maxLevel
    end

    local function MaxMemberBest(entry, mapID)
        local maxLevel = 0
        for _, member in ipairs(entry.members or {}) do
            local best = GetBest(GetMythic(member), mapID, state.now)
            local level = best and tonumber(best.level) or 0
            if level > maxLevel then
                maxLevel = level
            end
        end
        return maxLevel
    end

    local function BuildMythicColumns(visibleMaps, panel, UI)
        local dir = state.sortAscending and "asc" or "desc"
        local rowHeaderWidth = 128
        local levelWidth = 46
        local keystoneWidth = 156
        local vaultWidth = 110
        local remaining = 928 - rowHeaderWidth - levelWidth - keystoneWidth - vaultWidth
        local minWidth, maxWidth = 52, 64
        local mapCount = #visibleMaps
        local colWidth = mapCount > 0 and math.floor(remaining / mapCount) or minWidth
        if colWidth > maxWidth then
            colWidth = maxWidth
        elseif colWidth < minWidth then
            colWidth = minWidth
        end
        local iconSize = 18
        local columns = {
            {
                key = "name",
                title = ns.T("Character", "角色"),
                label = ns.T("Character", "角色"),
                width = rowHeaderWidth,
                padding = 4,
                headerIndent = 24,
                align = "left",
                kind = "body",
                required = true,
                configurable = false,
                sortable = true,
                sortDir = state.sortColumn == "name" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "name")
                end,
                aggregate = "count",
                aggregateTitle = ns.T("Character", "角色"),
                aggregateDescription = ns.T(
                    "Number of characters after filters are applied.",
                    "当前筛选后的角色数量。"),
                tooltip = function()
                    return {
                        title = ns.T("Character", "角色"),
                        description = ns.T("Click to sort by character name.",
                            "点击按角色名称排序。"),
                        width = 220,
                    }
                end,
            },
            {
                key = "level",
                title = ns.T("Level", "等级"),
                label = ns.T("Level", "等级"),
                width = levelWidth,
                padding = 2,
                align = "right",
                color = "good",
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == "level" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "level")
                end,
                aggregate = "none",
                tooltip = function()
                    return {
                        title = ns.T("Level", "等级"),
                        description = ns.T(
                            "Character level from the latest snapshot. Click to sort.",
                            "最新角色快照中的等级。点击排序。"),
                        width = 240,
                    }
                end,
            },
            {
                key = "keystone",
                title = ns.T("Keystone", "钥石"),
                label = ns.T("Keystone", "钥石"),
                configLabel = ns.T("Keystone", "钥石"),
                width = keystoneWidth,
                padding = 4,
                align = "left",
                kind = "body",
                color = "value",
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == "keystone" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "keystone")
                end,
                aggregate = "max",
                aggregateValue = function(entry)
                    local keystone = GetKeystone(GetMythic(entry))
                    return keystone and tonumber(keystone.level) or nil
                end,
                aggregateFormat = function(value)
                    return LevelText(value)
                end,
                aggregateTitle = ns.T("Keystone", "钥石"),
                aggregateDescription = ns.T(
                    "Highest owned keystone level across filtered characters.",
                    "当前筛选角色中持有的最高钥石等级。"),
                tooltip = function()
                    return {
                        title = ns.T("Keystone", "钥石"),
                        description = ns.T(
                            "Owned Mythic+ keystone from the latest tracker snapshot. Click to sort.",
                            "最新追踪快照中持有的史诗钥石。点击排序。"),
                        width = 280,
                    }
                end,
            },
            {
                key = "vault",
                title = ns.T("Vault", "宝库"),
                label = ns.T("Vault", "宝库"),
                configLabel = ns.T("Great Vault", "宏伟宝库"),
                width = vaultWidth,
                padding = 2,
                align = "right",
                color = "value",
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == "vault" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "vault")
                end,
                aggregate = "count",
                aggregateValue = function(entry)
                    local stats = GetVaultStats(GetMythic(entry), state.now)
                    if stats.unlocked > 0 then
                        return stats.unlocked
                    end
                    return nil
                end,
                aggregateTitle = ns.T("Great Vault", "宏伟宝库"),
                aggregateDescription = ns.T(
                    "Number of filtered characters with at least one unlocked Great Vault slot.",
                    "当前筛选角色中至少解锁一个宏伟宝库槽位的角色数量。"),
                tooltip = function()
                    return {
                        title = ns.T("Great Vault", "宏伟宝库"),
                        description = ns.T(
                            "Unlocked Mythic+ slots from the latest weekly snapshot. Click to sort.",
                            "最新每周快照中已解锁的史诗钥石槽位。点击排序。"),
                        width = 290,
                    }
                end,
            },
        }
        for _, mapInfo in ipairs(visibleMaps) do
            local mapRef = mapInfo
            local mapID = tonumber(mapInfo.mapID) or 0
            local key = "map:" .. tostring(mapID)
            local name = MapDisplayName(mapRef)
            columns[#columns + 1] = {
                key = key,
                mapID = mapID,
                map = mapRef,
                title = name,
                label = name,
                configLabel = name,
                icon = mapInfo.icon,
                width = colWidth,
                minWidth = minWidth,
                maxWidth = maxWidth,
                padding = 2,
                align = "right",
                iconSize = iconSize,
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == key and dir or nil,
                onClick = function()
                    SortByColumn(panel, key)
                end,
                aggregate = "max",
                aggregateValue = function(entry)
                    local best = GetBest(GetMythic(entry), mapID, state.now)
                    return best and tonumber(best.level) or nil
                end,
                aggregateFormat = function(value)
                    return LevelText(value)
                end,
                aggregateTitle = name,
                aggregateDescription = ns.T(
                    "Highest weekly best key level across filtered characters.",
                    "当前筛选角色中该地下城的最高每周最佳层数。"),
                tooltip = function()
                    local fields = {}
                    if mapID > 0 then
                        fields[#fields + 1] = {
                            label = ns.T("Map ID", "地下城 ID"),
                            value = tostring(mapID),
                        }
                    end
                    if tonumber(mapRef.timeLimit) and tonumber(mapRef.timeLimit) > 0 then
                        fields[#fields + 1] = {
                            label = ns.T("Time limit", "限时"),
                            value = FormatRunTime(mapRef.timeLimit),
                        }
                    end
                    return {
                        title = name,
                        description = ns.T(
                            "Weekly best key level; completion time and details are in row tooltips. Click to sort.",
                            "每周最佳层数；完成时间与详情见行悬停提示。点击排序。"),
                        fields = fields,
                        width = 290,
                    }
                end,
            }
        end
        return columns
    end

    local function BuildMatrixRows(filtered)
        local byRealm = {}
        local realmNames = {}
        for _, entry in ipairs(filtered) do
            local realm = type(entry.realm) == "string" and entry.realm ~= ""
                and entry.realm or ns.T("Unknown Realm", "未知服务器")
            local bucket = byRealm[realm]
            if not bucket then
                bucket = {}
                byRealm[realm] = bucket
                realmNames[#realmNames + 1] = realm
            end
            bucket[#bucket + 1] = entry
        end
        table.sort(realmNames, function(a, b)
            return string.lower(a) < string.lower(b)
        end)
        local rows = {}
        for _, realm in ipairs(realmNames) do
            local bucket = byRealm[realm]
            table.sort(bucket, CompareCharacters)
            rows[#rows + 1] = {
                type = "realm",
                key = "realm:" .. realm,
                realm = realm,
                count = #bucket,
                members = bucket,
            }
            if not IsRealmCollapsed(state, realm) then
                for _, entry in ipairs(bucket) do
                    rows[#rows + 1] = {
                        type = "character",
                        key = "char:" .. tostring(entry.key or entry.name),
                        char = entry,
                    }
                end
            end
        end
        return rows
    end

    local function BuildMythicCell(entry, column, UI)
        if column.key == "name" then
            if entry.type == "subtotal" then
                return {
                    text = string.format(ns.T("Subtotal: %d", "小计：%d 个角色"),
                        entry.count or 0),
                    color = "muted",
                    kind = "body",
                }
            end
            local char = entry.char
            local info = ClassInfo(char.classToken,
                char.raw and char.raw.classID or nil)
            return {
                text = char.name or "?",
                color = info and info.color or "text",
                icon = info and info.icon or nil,
                kind = "body",
            }
        end
        if entry.type == "subtotal" then
            if column.key == "level" then
                return { text = "", color = "muted" }
            elseif column.key == "keystone" then
                local maxLevel = MaxMemberKeystone(entry)
                if maxLevel <= 0 then
                    return { text = "·", color = "muted" }
                end
                return { text = LevelText(maxLevel), color = "value" }
            elseif column.key == "vault" then
                return { text = "·", color = "muted" }
            end
            local mapID = column.mapID
            if mapID then
                local maxLevel = MaxMemberBest(entry, mapID)
                if maxLevel <= 0 then
                    return { text = "·", color = "muted" }
                end
                return { text = LevelText(maxLevel), color = "value" }
            end
            return { text = "·", color = "muted" }
        end
        local char = entry.char
        if column.key == "level" then
            return {
                text = tostring(tonumber(char and char.level) or 0),
                color = "good",
            }
        end
        local mp = GetMythic(char)
        if column.key == "keystone" then
            local keystone = GetKeystone(mp)
            if not keystone then
                return { text = "·", color = "muted" }
            end
            return {
                text = string.format("%s %s", LevelText(keystone.level),
                    MapDisplayName(keystone)),
                color = "value",
            }
        elseif column.key == "vault" then
            local stats = GetVaultStats(mp, state.now)
            if stats.expired or stats.total <= 0 then
                return { text = "·", color = "muted" }
            end
            local text
            if stats.available then
                text = string.format(ns.T("%d/%d ★", "%d/%d ★"),
                    stats.unlocked, stats.total)
            else
                text = string.format("%d/%d", stats.unlocked, stats.total)
            end
            local color = "muted"
            if stats.available then
                color = "good"
            elseif stats.unlocked > 0 then
                color = "value"
            end
            return { text = text, color = color }
        end
        local mapID = column.mapID
        if mapID then
            local best = GetBest(mp, mapID, state.now)
            if not best then
                return { text = "·", color = "muted" }
            end
            return { text = LevelText(best.level), color = "value" }
        end
        return { text = "·", color = "muted" }
    end

    local function BuildFilterGroups(panel, UI)
        return {
            {
                key = "vault",
                title = ns.T("Great Vault", "宏伟宝库"),
                mode = "toggle",
                options = function()
                    return {
                        { value = "only", text = ns.T("Unlocked rewards only", "仅宝库可领取") },
                    }
                end,
                getValue = function()
                    return state.vaultReadyOnly and "only" or ""
                end,
                onSelect = function(value)
                    state.vaultReadyOnly = value == "only"
                    Refresh(panel, UI)
                end,
            },
        }
    end

    Refresh = function(panel, UI)
        if not panel then
            return
        end
        UI = UI or ns.UI
        if not UI then
            return
        end
        local now = 0
        if type(time) == "function" then
            now = tonumber(time()) or 0
        end
        state.now = now

        local mythicByKey = {}
        for _, snapshot in ipairs(GetTrackerSnapshots()) do
            if type(snapshot) == "table" and snapshot.key
                and type(snapshot.mythicPlus) == "table" then
                mythicByKey[snapshot.key] = snapshot.mythicPlus
            end
        end
        state.mythicByKey = mythicByKey

        local mapInfoByID = {}
        local function AddMap(mapID, name, icon, timeLimit)
            mapID = tonumber(mapID)
            if not mapID or mapID <= 0 then
                return
            end
            local info = mapInfoByID[mapID]
            if not info then
                info = { mapID = mapID }
                mapInfoByID[mapID] = info
            end
            if type(name) == "string" and name ~= "" and not info.name then
                info.name = name
            end
            if icon ~= nil and info.icon == nil then
                info.icon = icon
            end
            if timeLimit ~= nil and info.timeLimit == nil then
                info.timeLimit = tonumber(timeLimit)
            end
        end
        for _, mp in pairs(mythicByKey) do
            if type(mp) == "table" then
                local keystone = GetKeystone(mp)
                if keystone then
                    AddMap(keystone.mapID, keystone.name, keystone.icon, keystone.timeLimit)
                end
                if WeeklyActive(mp, now) and type(mp.bests) == "table" then
                    for mapID, best in pairs(mp.bests) do
                        if type(best) == "table" and (tonumber(best.level) or 0) > 0 then
                            AddMap(best.mapID or mapID, best.name, best.icon, best.timeLimit)
                        end
                    end
                end
            end
        end
        local challenge = rawget(_G, "C_ChallengeMode")
        if type(challenge) == "table" and type(challenge.GetMapTable) == "function" then
            local ok, list = pcall(challenge.GetMapTable)
            if ok and type(list) == "table" then
                for _, rawID in ipairs(list) do
                    AddMap(rawID)
                end
            end
        end
        for mapID, info in pairs(mapInfoByID) do
            if not info.name or info.icon == nil or info.timeLimit == nil then
                local resolved = ResolveMapInfo(mapID)
                if not info.name and resolved.name then
                    info.name = resolved.name
                end
                if info.icon == nil and resolved.icon ~= nil then
                    info.icon = resolved.icon
                end
                if info.timeLimit == nil and resolved.timeLimit ~= nil then
                    info.timeLimit = resolved.timeLimit
                end
            end
            if not info.name or info.name == "" then
                info.name = string.format(ns.T("Dungeon #%d", "地下城 #%d"), mapID)
            end
        end
        local allMaps = {}
        for _, info in pairs(mapInfoByID) do
            allMaps[#allMaps + 1] = info
        end
        table.sort(allMaps, function(a, b)
            local na = string.lower(tostring(a.name or ""))
            local nb = string.lower(tostring(b.name or ""))
            if na ~= nb then
                return na < nb
            end
            return (tonumber(a.mapID) or 0) < (tonumber(b.mapID) or 0)
        end)
        state.allMaps = allMaps

        local search = string.lower(state.search or "")
        local visibleMaps = {}
        if search ~= "" then
            for _, info in ipairs(allMaps) do
                local name = string.lower(tostring(info.name or ""))
                local id = tostring(info.mapID or "")
                if name:find(search, 1, true) or id:find(search, 1, true) then
                    visibleMaps[#visibleMaps + 1] = info
                end
            end
        end
        local mapSearchMatched = search ~= "" and #visibleMaps > 0
        if not mapSearchMatched then
            visibleMaps = {}
            for _, info in ipairs(allMaps) do
                visibleMaps[#visibleMaps + 1] = info
            end
        end
        state.maps = visibleMaps

        local entries = GetRosterEntries()
        state.charEntries = entries
        local filtered = {}
        for _, entry in ipairs(entries) do
            local matches = true
            if search ~= "" and not mapSearchMatched then
                local haystack = string.lower(table.concat({
                    tostring(entry.name or ""),
                    tostring(entry.realm or ""),
                    tostring(entry.class or ""),
                    ClassLabel(entry.classToken, entry.raw and entry.raw.classID or nil),
                }, " "))
                matches = haystack:find(search, 1, true) ~= nil
            end
            if matches and state.vaultReadyOnly then
                local stats = GetVaultStats(GetMythic(entry), now)
                matches = stats.total > 0 and stats.available and true or false
            end
            if matches then
                filtered[#filtered + 1] = entry
            end
        end

        local validSort = state.sortColumn == "name" or state.sortColumn == "level"
            or state.sortColumn == "keystone" or state.sortColumn == "vault"
        if not validSort and type(state.sortColumn) == "string" then
            local mapIDText = state.sortColumn:match("^map:(%d+)$")
            if mapIDText then
                local mapID = tonumber(mapIDText)
                for _, info in ipairs(visibleMaps) do
                    if tonumber(info.mapID) == mapID then
                        validSort = true
                        break
                    end
                end
            end
        end
        if not validSort then
            state.sortColumn = "name"
            state.sortAscending = true
        end

        local columns = BuildMythicColumns(visibleMaps, panel, UI)
        state.columns = columns
        local rows = #filtered > 0 and BuildMatrixRows(filtered) or {}
        state.matrixRows = rows
        panel.mythicPlusRows = filtered
        panel.mythicPlusMaps = visibleMaps
        panel.mythicPlusColumns = columns
        panel.mythicPlusMatrixRows = rows
        if panel.mythicPlusBar then
            panel.mythicPlusBar:SetStat("")
        end
        if state.table then
            state.table:Update(columns, rows, filtered)
        end
    end

    local view = {
        id = "grids.mythicplus",
        title = ns.T("Mythic+ Grid", "史诗钥石矩阵"),
        keywords = { "mythic", "keystone", "vault", "weekly best", "钥石", "史诗钥石", "宏伟宝库", "每周最佳" },
        create = function(panel, ctx)
            local UI = ns.UI
            if not UI then
                return
            end
            state.panel = panel
            state.ctx = ctx
            panel.mythicPlusState = state

            local bar = UI:CreateSectionBar(panel, {
                title = ns.T("Mythic+ Grid", "史诗钥石矩阵"),
                stat = "",
                width = 260,
                x = 0,
                y = 0,
            })
            panel.mythicPlusBar = bar

            state.table = UI:CreateDataTable(panel, {
                name = "mythicPlusMatrixGrid",
                width = 948,
                rowWidth = 928,
                topOffset = -32,
                bottomOffset = 10,
                toolbarY = 0,
                headerHeight = 26,
                footerHeight = 26,
                rowHeight = 28,
                columnConfig = true,
                hiddenColumns = state.hiddenColumns,
                emptyText = ns.T(
                    "No Mythic+ data matches these filters. Log in on each character or refresh the dungeon tracker to record keystone, weekly best and Great Vault data.",
                    "没有符合筛选条件的史诗钥石数据。请逐个登录角色或刷新地下城追踪器，以记录钥石、每周最佳与宏伟宝库数据。"),
                search = {
                    width = 190,
                    placeholder = ns.T("Search character or dungeon", "搜索角色或地下城"),
                    value = state.search,
                    onChange = function(value)
                        state.search = NormalizeFilter(value)
                        Refresh(panel, UI)
                    end,
                },
                filters = function()
                    return BuildFilterGroups(panel, UI)
                end,
                onRefresh = function()
                    Refresh(panel, UI)
                end,
                getRowKind = function(entry)
                    if entry.type == "realm" then
                        return "group"
                    elseif entry.type == "subtotal" then
                        return "subtotal"
                    end
                    return "data"
                end,
                groupHeader = function(entry)
                    return RealmGroupHeader(entry, state, function()
                        Refresh(panel, UI)
                    end)
                end,
                getCell = function(entry, column)
                    return BuildMythicCell(entry, column, UI)
                end,
                rowTooltip = function(entry)
                    if not entry then
                        return nil
                    end
                    if entry.type == "realm" then
                        return {
                            title = entry.realm or ns.T("Unknown Realm", "未知服务器"),
                            description = string.format(ns.T(
                                "%d characters on this realm. Column values use the same aggregation logic as the footer.",
                                "该服务器有 %d 个角色。各列数值按表尾相同的汇总逻辑计算。"),
                                entry.count or 0),
                            width = 320,
                        }
                    elseif entry.type == "subtotal" then
                        return {
                            title = ns.T("Realm Subtotal", "服务器小计"),
                            description = ns.T(
                                "Highest owned keystone and weekly best level per column for this realm; Great Vault is not aggregated in realm subtotals.",
                                "该服务器各列中持有的最高钥石等级与最高每周最佳层数；宏伟宝库不计入服务器小计。"),
                            width = 320,
                        }
                    end
                    local char = entry.char
                    if not char then
                        return nil
                    end
                    local info = ClassInfo(char.classToken,
                        char.raw and char.raw.classID or nil)
                    local lines = {
                        string.format(ns.T("Level %d · %s", "等级 %d · %s"),
                            tonumber(char.level) or 0,
                            info and info.name or ClassLabel(char.classToken,
                                char.raw and char.raw.classID or nil)),
                    }
                    local mp = GetMythic(char)
                    if type(mp) ~= "table" then
                        lines[#lines + 1] = ns.T(
                            "No Mythic+ data recorded. Log in on this character or refresh the dungeon tracker.",
                            "尚未记录史诗钥石数据。请在该角色登录或刷新地下城追踪器。")
                    else
                        local keystone = GetKeystone(mp)
                        if keystone then
                            local keyLine = ns.T("Keystone: ", "钥石：")
                                .. string.format("%s %s", LevelText(keystone.level),
                                    MapDisplayName(keystone))
                            local timeLimit = tonumber(keystone.timeLimit)
                            if timeLimit and timeLimit > 0 then
                                keyLine = keyLine .. string.format(
                                    ns.T(" · Time limit %s", " · 限时 %s"),
                                    FormatRunTime(timeLimit))
                            end
                            lines[#lines + 1] = keyLine
                        else
                            lines[#lines + 1] = ns.T("Keystone: not owned", "钥石：未持有")
                        end
                        if not WeeklyActive(mp, state.now) then
                            lines[#lines + 1] = ns.T(
                                "Weekly data expired; log in on this character to refresh.",
                                "每周数据已过期；请在该角色登录以刷新。")
                        else
                            local bests = BestList(mp, state.now)
                            if #bests == 0 then
                                lines[#lines + 1] = ns.T("Weekly best: no record",
                                    "每周最佳：暂无记录")
                            else
                                local parts = {}
                                for _, best in ipairs(bests) do
                                    parts[#parts + 1] = string.format("%s %s (%s)",
                                        MapDisplayName(best), LevelText(best.level),
                                        FormatRunTime(best.duration))
                                end
                                lines[#lines + 1] = ns.T("Weekly best: ", "每周最佳：")
                                    .. table.concat(parts, " · ")
                            end
                            local stats = GetVaultStats(mp, state.now)
                            if stats.total <= 0 then
                                lines[#lines + 1] = ns.T("Great Vault: no progress",
                                    "宏伟宝库：暂无进度")
                            else
                                local header = ns.T("Great Vault: ", "宏伟宝库：")
                                    .. string.format("%d/%d", stats.unlocked, stats.total)
                                if stats.available then
                                    header = header .. " ★"
                                end
                                lines[#lines + 1] = header
                                for _, activity in ipairs(stats.activities) do
                                    lines[#lines + 1] = "  " .. string.format(
                                        ns.T("Slot %d: %d/%d · +%d", "槽位 %d：%d/%d · +%d"),
                                        math.floor(tonumber(activity.index) or 0),
                                        math.floor(tonumber(activity.progress) or 0),
                                        math.floor(tonumber(activity.threshold) or 0),
                                        math.floor(tonumber(activity.level) or 0))
                                end
                            end
                        end
                    end
                    return {
                        title = string.format("%s - %s", char.name or "?", char.realm or "?"),
                        description = table.concat(lines, "\n"),
                        width = 380,
                    }
                end,
                onRowClick = function(entry)
                    if entry and entry.type == "character"
                        and type(UI.OpenTab) == "function" then
                        pcall(UI.OpenTab, UI, "characters")
                    end
                end,
            })
            panel.mythicPlusGrid = state.table
            panel.mythicPlusTable = state.table

            Refresh(panel, UI)
        end,
        refresh = function(panel, ctx)
            state.panel = panel
            state.ctx = ctx
            Refresh(panel, ns.UI)
        end,
    }
    view._state = state
    return view
end

local REACTION_DEFS = {
    [1] = { en = "Hated", zh = "仇恨" },
    [2] = { en = "Hostile", zh = "敌对" },
    [3] = { en = "Unfriendly", zh = "冷淡" },
    [4] = { en = "Neutral", zh = "中立" },
    [5] = { en = "Friendly", zh = "友善" },
    [6] = { en = "Honored", zh = "尊敬" },
    [7] = { en = "Revered", zh = "崇敬" },
    [8] = { en = "Exalted", zh = "崇拜" },
}

local function ReactionLabel(reaction)
    reaction = math.floor(tonumber(reaction) or 0)
    local raw = rawget(_G, "FACTION_STANDING_LABEL" .. tostring(reaction))
    if type(raw) == "string" and raw ~= "" then
        return raw
    end
    local def = REACTION_DEFS[reaction]
    if def then
        return ns.T(def.en, def.zh)
    end
    return tostring(reaction)
end

local function ReactionColor(reaction, atWar)
    if atWar then
        return "warn"
    end
    reaction = tonumber(reaction) or 0
    if reaction >= 8 then
        return "good"
    elseif reaction >= 5 then
        return "value"
    end
    return "muted"
end

local function BuildReputationsView()
    local state = {
        panel = nil,
        ctx = nil,
        search = "",
        accountWideOnly = false,
        watchedOnly = false,
        sortColumn = "name",
        sortAscending = true,
        entries = {},
        factionDefs = {},
        rows = {},
        hiddenColumns = {},
        columns = {},
        table = nil,
    }

    local function GetRosterEntries()
        local service = GetRosterService()
        if service and type(service.GetEntries) == "function" then
            local ok, entries = pcall(service.GetEntries, service)
            if ok and type(entries) == "table" then
                return entries
            end
        end
        return {}
    end

    local function GetFactionDefinitions()
        local service = GetRosterService()
        if service and type(service.GetReputationFactions) == "function" then
            local ok, defs = pcall(service.GetReputationFactions, service)
            if ok and type(defs) == "table" then
                return defs
            end
        end
        return {}
    end

    local function GetAccountReputations()
        local service = GetRosterService()
        if service and type(service.GetAccountReputations) == "function" then
            local ok, reps = pcall(service.GetAccountReputations, service)
            if ok and type(reps) == "table" then
                return reps
            end
        end
        return {}
    end

    local function CharKeyOf(entry)
        return entry and (entry.key or entry.name) or nil
    end

    local function EntryReputation(row, entry)
        local key = CharKeyOf(entry)
        if not key or type(row.reps) ~= "table" then
            return nil
        end
        return row.reps[key]
    end

    local function FactionMatches(row)
        if state.accountWideOnly and not row.accountWide then
            return false
        end
        if state.watchedOnly and not row.watched then
            return false
        end
        if state.search ~= "" then
            local needle = string.lower(state.search)
            if not string.lower(tostring(row.name or "")):find(needle, 1, true)
                and not tostring(row.factionID or ""):find(needle, 1, true) then
                return false
            end
        end
        return true
    end

    local function CompareFactions(a, b)
        local columnKey = state.sortColumn or "name"
        local va, vb
        local charKey = columnKey:match("^char:(.+)$")
        if columnKey == "account" then
            local ra = a.accountWide and a.accountRep or nil
            local rb = b.accountWide and b.accountRep or nil
            va = type(ra) == "table" and tonumber(ra.standing) or -math.huge
            vb = type(rb) == "table" and tonumber(rb.standing) or -math.huge
        elseif charKey then
            local ra = type(a.reps) == "table" and a.reps[charKey] or nil
            local rb = type(b.reps) == "table" and b.reps[charKey] or nil
            va = ra and tonumber(ra.standing) or -math.huge
            vb = rb and tonumber(rb.standing) or -math.huge
        else
            va = string.lower(tostring(a.name or ""))
            vb = string.lower(tostring(b.name or ""))
        end
        if type(va) == "number" and type(vb) == "number" then
            if va ~= vb then
                if state.sortAscending then
                    return va < vb
                end
                return va > vb
            end
        elseif va ~= vb then
            if state.sortAscending then
                return va < vb
            end
            return va > vb
        end
        return string.lower(tostring(a.name or "")) < string.lower(tostring(b.name or ""))
    end

    local Refresh

    local function SortByColumn(panel, columnKey)
        if columnKey ~= "name" and columnKey ~= "account"
            and not tostring(columnKey):match("^char:.+$")
        then
            return
        end
        if state.sortColumn == columnKey then
            state.sortAscending = not state.sortAscending
        else
            state.sortColumn = columnKey
            state.sortAscending = true
        end
        if Refresh then
            Refresh(panel, ns.UI)
        end
    end

    local function BuildReputationColumns(entries, panel, UI)
        local dir = state.sortAscending and "asc" or "desc"
        local columns = {
            {
                key = "name",
                title = ns.T("Faction", "阵营"),
                label = ns.T("Faction", "阵营"),
                width = 220,
                minWidth = 160,
                maxWidth = 260,
                padding = 4,
                headerIndent = 4,
                align = "left",
                kind = "body",
                color = "value",
                required = true,
                configurable = false,
                sortable = true,
                sortDir = state.sortColumn == "name" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "name")
                end,
                aggregate = "count",
                aggregateTitle = ns.T("Faction", "阵营"),
                aggregateDescription = ns.T(
                    "Number of factions after filters are applied.",
                    "当前筛选后的阵营数量。"),
                tooltip = function()
                    return {
                        title = ns.T("Faction", "阵营"),
                        description = ns.T(
                            "Warband reputation factions. Click to sort by faction name.",
                            "战团声望阵营。点击按阵营名称排序。"),
                        width = 260,
                    }
                end,
            },
            {
                key = "account",
                title = ns.T("Account-wide", "账号共享"),
                label = ns.T("Account-wide", "账号共享"),
                width = 112,
                minWidth = 96,
                maxWidth = 132,
                padding = 2,
                align = "center",
                color = "value",
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == "account" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "account")
                end,
                aggregate = "count",
                aggregateValue = function(row)
                    if row and row.accountWide and type(row.accountRep) == "table" then
                        return tonumber(row.accountRep.standing) or 0
                    end
                    return nil
                end,
                aggregateFormat = function(value)
                    return tostring(math.floor(tonumber(value) or 0))
                end,
                aggregateTitle = ns.T("Account-wide", "账号共享"),
                aggregateDescription = ns.T(
                    "Number of account-wide factions recorded in the account-wide reputation store.",
                    "账号共享存储中已记录的账号共享阵营数量。"),
                tooltip = function()
                    return {
                        title = ns.T("Account-wide reputation", "账号共享声望"),
                        description = ns.T(
                            "Account-wide faction standing stored once for the whole warband. Click to sort by account-wide standing.",
                            "整个战团只保存一份的账号共享阵营声望。点击按共享声望数值排序。"),
                        width = 300,
                    }
                end,
            },
        }
        for _, entry in ipairs(entries) do
            local charRef = entry
            local charKey = CharKeyOf(entry)
            local key = "char:" .. tostring(charKey)
            local charName = tostring(entry.name or charKey or "?")
            local realm = tostring(entry.realm or "")
            local column = {
                key = key,
                charKey = charKey,
                char = charRef,
                title = charName,
                label = charName,
                configLabel = realm ~= "" and (charName .. " · " .. realm) or charName,
                width = 112,
                minWidth = 96,
                maxWidth = 132,
                padding = 2,
                align = "center",
                color = "value",
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == key and dir or nil,
                onClick = function()
                    SortByColumn(panel, key)
                end,
                aggregate = "count",
                aggregateValue = function(row)
                    local rep = row and type(row.reps) == "table" and charKey
                        and row.reps[charKey] or nil
                    if type(rep) == "table" then
                        return tonumber(rep.standing) or 0
                    end
                    return nil
                end,
                aggregateFormat = function(value)
                    return tostring(math.floor(tonumber(value) or 0))
                end,
                aggregateTitle = charName,
                aggregateDescription = string.format(ns.T(
                    "Number of tracked factions recorded for %s.",
                    "已记录 %s 的阵营数量。"), charName),
                tooltip = function()
                    local info = ClassInfo(charRef.classToken,
                        charRef.raw and charRef.raw.classID or nil)
                    return {
                        title = realm ~= "" and (charName .. " · " .. realm) or charName,
                        description = string.format(ns.T(
                            "Level %d · %s. Click to sort factions by this character's standing.",
                            "等级 %d · %s。点击按该角色的声望数值排序。"),
                            tonumber(charRef.level) or 0,
                            info and info.name or ClassLabel(charRef.classToken,
                                charRef.raw and charRef.raw.classID or nil)),
                        width = 300,
                    }
                end,
            }
            columns[#columns + 1] = column
        end
        return columns
    end

    local function BuildReputationCell(row, column, UI)
        if column.key == "name" then
            return {
                text = row.name or "?",
                color = "value",
                kind = "body",
            }
        end
        if column.key == "account" then
            local rep = row.accountWide and row.accountRep or nil
            if type(rep) ~= "table" then
                return { text = "·", color = "muted" }
            end
            local reaction = tonumber(rep.reaction) or 0
            return {
                text = ReactionLabel(reaction),
                color = ReactionColor(reaction, rep.atWar == true),
            }
        end
        if row.accountWide then
            return { text = "·", color = "muted" }
        end
        local rep = column.charKey and type(row.reps) == "table"
            and row.reps[column.charKey] or nil
        if type(rep) ~= "table" then
            return { text = "·", color = "muted" }
        end
        local reaction = tonumber(rep.reaction) or 0
        return {
            text = ReactionLabel(reaction),
            color = ReactionColor(reaction, rep.atWar == true),
        }
    end

    local function BuildFilterGroups(panel, UI)
        return {
            {
                key = "account",
                title = ns.T("Account-wide", "账号共享"),
                mode = "toggle",
                options = function()
                    return {
                        { value = "only", text = ns.T("Account-wide factions only", "仅账号共享阵营") },
                    }
                end,
                getValue = function()
                    return state.accountWideOnly and "only" or ""
                end,
                onSelect = function(value)
                    state.accountWideOnly = value == "only"
                    Refresh(panel, UI)
                end,
            },
            {
                key = "watched",
                title = ns.T("Watched", "已关注"),
                mode = "toggle",
                options = function()
                    return {
                        { value = "only", text = ns.T("Watched factions only", "仅已关注阵营") },
                    }
                end,
                getValue = function()
                    return state.watchedOnly and "only" or ""
                end,
                onSelect = function(value)
                    state.watchedOnly = value == "only"
                    Refresh(panel, UI)
                end,
            },
        }
    end

    Refresh = function(panel, UI)
        if not panel then
            return
        end
        UI = UI or ns.UI
        if not UI then
            return
        end
        local entries = GetRosterEntries()
        state.entries = entries
        local defs = GetFactionDefinitions()
        state.factionDefs = defs

        local accountReps = GetAccountReputations()
        local rowsByID = {}
        for rawID, rep in pairs(accountReps) do
            if type(rep) == "table" then
                local factionID = tonumber(rawID) or rawID
                if factionID ~= nil then
                    local def = defs[factionID] or defs[rawID] or {}
                    rowsByID[factionID] = {
                        type = "faction",
                        key = "faction:" .. tostring(factionID),
                        factionID = factionID,
                        name = def.name or ("#" .. tostring(factionID)),
                        accountWide = true,
                        watched = rep.watched == true,
                        reps = {},
                        accountRep = rep,
                    }
                end
            end
        end
        for _, entry in ipairs(entries) do
            local charKey = CharKeyOf(entry)
            local reps = type(entry.reputations) == "table" and entry.reputations or {}
            if charKey then
                for rawID, rep in pairs(reps) do
                    local factionID = tonumber(rawID) or rawID
                    if factionID ~= nil and type(rep) == "table" then
                        local def = defs[factionID] or defs[rawID] or {}
                        local scope = def.scope
                        if scope ~= "account" and scope ~= "character" then
                            scope = (def.accountWide == true or rep.accountWide == true)
                                and "account" or "character"
                        end
                        if scope ~= "account" then
                            local row = rowsByID[factionID]
                            if not row then
                                row = {
                                    type = "faction",
                                    key = "faction:" .. tostring(factionID),
                                    factionID = factionID,
                                    name = def.name or ("#" .. tostring(factionID)),
                                    accountWide = false,
                                    watched = false,
                                    reps = {},
                                }
                                rowsByID[factionID] = row
                            end
                            if rep.watched then
                                row.watched = true
                            end
                            row.reps[charKey] = rep
                        end
                    end
                end
            end
        end
        for rawID, def in pairs(defs) do
            local factionID = tonumber(rawID) or rawID
            local row = rowsByID[factionID]
            if row then
                if def.name and (not row.name or row.name:sub(1, 1) == "#") then
                    row.name = def.name
                end
                if def.scope == "account" or def.accountWide then
                    row.accountWide = true
                end
            end
        end
        local allRows = {}
        for _, row in pairs(rowsByID) do
            local filtered = true
            if not FactionMatches(row) then
                filtered = false
            end
            if filtered then
                allRows[#allRows + 1] = row
            end
        end
        table.sort(allRows, CompareFactions)
        state.rows = allRows

        local validSort = state.sortColumn == "name" or state.sortColumn == "account"
        if not validSort and type(state.sortColumn) == "string" then
            local charKey = state.sortColumn:match("^char:(.+)$")
            if charKey then
                for _, entry in ipairs(entries) do
                    if CharKeyOf(entry) == charKey then
                        validSort = true
                        break
                    end
                end
            end
        end
        if not validSort then
            state.sortColumn = "name"
            state.sortAscending = true
        end

        local columns = BuildReputationColumns(entries, panel, UI)
        state.columns = columns
        panel.reputationRows = allRows
        panel.reputationColumns = columns
        if panel.reputationBar then
            panel.reputationBar:SetStat("")
        end
        if state.table then
            state.table:Update(columns, allRows, allRows)
        end
    end

    local view = {
        id = "grids.reputations",
        title = ns.T("Reputation Grid", "声望矩阵"),
        keywords = { "reputation", "factions", "account-wide", "watched", "声望", "阵营", "账号共享", "已关注" },
        create = function(panel, ctx)
            local UI = ns.UI
            if not UI then
                return
            end
            state.panel = panel
            state.ctx = ctx
            panel.reputationState = state

            local bar = UI:CreateSectionBar(panel, {
                title = ns.T("Reputation Grid", "声望矩阵"),
                stat = "",
                width = 260,
                x = 0,
                y = 0,
            })
            panel.reputationBar = bar

            state.table = UI:CreateDataTable(panel, {
                name = "reputationMatrixGrid",
                overscan = 0,
                width = 948,
                rowWidth = 928,
                topOffset = -32,
                bottomOffset = 10,
                toolbarY = 0,
                headerHeight = 26,
                footerHeight = 26,
                rowHeight = 28,
                columnConfig = true,
                hiddenColumns = state.hiddenColumns,
                emptyText = ns.T(
                    "No reputation data matches these filters. Log in on each character to record faction standings.",
                    "没有符合筛选条件的声望数据。请逐个登录角色以记录阵营声望。"),
                search = {
                    width = 190,
                    placeholder = ns.T("Search faction", "搜索阵营"),
                    value = state.search,
                    onChange = function(value)
                        state.search = NormalizeFilter(value)
                        Refresh(panel, UI)
                    end,
                },
                filters = function()
                    return BuildFilterGroups(panel, UI)
                end,
                onRefresh = function()
                    Refresh(panel, UI)
                end,
                getCell = function(row, column)
                    return BuildReputationCell(row, column, UI)
                end,
                rowTooltip = function(row)
                    if type(row) ~= "table" then
                        return nil
                    end
                    local lines = {}
                    local tags = {}
                    if row.accountWide then
                        tags[#tags + 1] = ns.T("Account-wide", "账号共享")
                    end
                    if row.watched then
                        tags[#tags + 1] = ns.T("Watched", "已关注")
                    end
                    if #tags > 0 then
                        lines[#lines + 1] = table.concat(tags, " · ")
                    end
                    if row.accountWide then
                        local rep = row.accountRep
                        if type(rep) == "table" then
                            local reaction = tonumber(rep.reaction) or 0
                            local standing = FormatQuantity(UI, tonumber(rep.standing) or 0)
                            local nextThreshold = tonumber(rep.next)
                            local progress = standing
                            if nextThreshold and nextThreshold > 0 then
                                progress = string.format("%s / %s", standing,
                                    FormatQuantity(UI, nextThreshold))
                            end
                            local line = string.format(ns.T("Account-wide: %s (%s)",
                                "账号共享：%s（%s）"), ReactionLabel(reaction), progress)
                            local repTags = {}
                            if rep.atWar then
                                repTags[#repTags + 1] = ns.T("At war", "交战中")
                            end
                            if rep.bonus then
                                repTags[#repTags + 1] = ns.T("Bonus rep", "声望加成")
                            end
                            if rep.watched then
                                repTags[#repTags + 1] = ns.T("Watched", "已关注")
                            end
                            if #repTags > 0 then
                                line = line .. " [" .. table.concat(repTags, " · ") .. "]"
                            end
                            if rep.sourceCharKey then
                                local sourceName = tostring(rep.sourceCharKey)
                                for _, entry in ipairs(state.entries) do
                                    if CharKeyOf(entry) == rep.sourceCharKey then
                                        sourceName = tostring(entry.name or sourceName)
                                        if entry.realm and entry.realm ~= "" then
                                            sourceName = sourceName .. "-" .. entry.realm
                                        end
                                        break
                                    end
                                end
                                line = line .. " · " .. string.format(
                                    ns.T("updated by %s", "由 %s 更新"), sourceName)
                            end
                            lines[#lines + 1] = line
                        else
                            lines[#lines + 1] = ns.T(
                                "No account-wide reputation value recorded yet.",
                                "尚未记录账号共享声望数值。")
                        end
                    else
                        for _, entry in ipairs(state.entries) do
                            local rep = EntryReputation(row, entry)
                            local charName = tostring(entry.name or "?")
                            if type(rep) == "table" then
                                local reaction = tonumber(rep.reaction) or 0
                                local standing = FormatQuantity(UI, tonumber(rep.standing) or 0)
                                local nextThreshold = tonumber(rep.next)
                                local progress = standing
                                if nextThreshold and nextThreshold > 0 then
                                    progress = string.format("%s / %s", standing,
                                        FormatQuantity(UI, nextThreshold))
                                end
                                local line = string.format("%s: %s (%s)", charName,
                                    ReactionLabel(reaction), progress)
                                local repTags = {}
                                if rep.atWar then
                                    repTags[#repTags + 1] = ns.T("At war", "交战中")
                                end
                                if rep.bonus then
                                    repTags[#repTags + 1] = ns.T("Bonus rep", "声望加成")
                                end
                                if rep.watched then
                                    repTags[#repTags + 1] = ns.T("Watched", "已关注")
                                end
                                if #repTags > 0 then
                                    line = line .. " [" .. table.concat(repTags, " · ") .. "]"
                                end
                                lines[#lines + 1] = line
                            else
                                lines[#lines + 1] = string.format("%s: ·", charName)
                            end
                        end
                    end
                    if #lines == 0 then
                        lines[1] = ns.T("No reputation data recorded.", "尚未记录声望数据。")
                    end
                    return {
                        title = row.name or ("#" .. tostring(row.factionID or "?")),
                        description = table.concat(lines, "\n"),
                        width = 380,
                    }
                end,
            })
            panel.reputationGrid = state.table
            panel.reputationTable = state.table

            Refresh(panel, UI)
        end,
        refresh = function(panel, ctx)
            state.panel = panel
            state.ctx = ctx
            Refresh(panel, ns.UI)
        end,
    }
    view._state = state
    return view
end

local function FormatQuestSnapshotTime(timestamp)
    timestamp = tonumber(timestamp)
    if not timestamp or timestamp <= 0 then
        return "·"
    end
    if type(date) == "function" then
        local ok, text = pcall(date, "%Y-%m-%d %H:%M", timestamp)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    return tostring(math.floor(timestamp))
end

local function QuestLogCounts(entry)
    local questLog = entry and type(entry.questLog) == "table" and entry.questLog or nil
    local quests = questLog and type(questLog.quests) == "table" and questLog.quests or nil
    if not quests then
        return nil
    end
    local counts = {
        total = 0,
        daily = 0,
        weekly = 0,
        callings = 0,
        campaign = 0,
        other = 0,
        ready = 0,
    }
    for _, quest in pairs(quests) do
        if type(quest) == "table" then
            counts.total = counts.total + 1
            local classification = tonumber(quest.classification) or -1
            local frequency = tonumber(quest.frequency) or 0
            if classification == 3 then
                counts.callings = counts.callings + 1
            elseif classification == 2 then
                counts.campaign = counts.campaign + 1
            elseif frequency == 2 then
                counts.weekly = counts.weekly + 1
            elseif frequency == 1 then
                counts.daily = counts.daily + 1
            else
                counts.other = counts.other + 1
            end
            if quest.ready then
                counts.ready = counts.ready + 1
            end
        end
    end
    return counts
end

local function BuildQuestsView()
    local state = {
        panel = nil,
        ctx = nil,
        search = "",
        onlyKnown = false,
        sortColumn = "name",
        sortAscending = true,
        charEntries = {},
        matrixRows = {},
        collapsedRealms = {},
        hiddenColumns = {},
        columns = {},
        table = nil,
    }

    local questMetrics = {
        {
            key = "total",
            label = ns.T("Total", "任务总数"),
            color = "value",
            description = ns.T("Total quests in the character's recorded quest log.",
                "角色已记录任务日志中的任务总数。"),
        },
        {
            key = "daily",
            label = ns.T("Daily", "日常"),
            color = "value",
            description = ns.T("Daily quests (frequency Daily).",
                "日常任务（频率为日常）。"),
        },
        {
            key = "weekly",
            label = ns.T("Weekly", "周常"),
            color = "value",
            description = ns.T("Weekly quests (frequency Weekly).",
                "周常任务（频率为周常）。"),
        },
        {
            key = "callings",
            label = ns.T("Callings", "大使"),
            color = "accent",
            description = ns.T("Calling quests (classification Calling).",
                "大使任务（分类为召唤/大使）。"),
        },
        {
            key = "campaign",
            label = ns.T("Campaign", "战役"),
            color = "accent",
            description = ns.T("Campaign quests (classification Campaign).",
                "战役任务（分类为战役）。"),
        },
        {
            key = "other",
            label = ns.T("Other", "其他"),
            color = "muted",
            description = ns.T("Other recorded quests not in daily, weekly, callings or campaign.",
                "不属于日常、周常、大使或战役的其他已记录任务。"),
        },
        {
            key = "ready",
            label = ns.T("Ready", "可交付"),
            color = "good",
            description = ns.T("Quests marked ready to turn in.",
                "已标记为可交付的任务。"),
        },
    }

    local function GetRosterEntries()
        local service = GetRosterService()
        if service and type(service.GetEntries) == "function" then
            local ok, entries = pcall(service.GetEntries, service)
            if ok and type(entries) == "table" then
                return entries
            end
        end
        return {}
    end

    local function EntryMatches(entry)
        if state.onlyKnown and QuestLogCounts(entry) == nil then
            return false
        end
        if state.search ~= "" then
            local haystack = string.lower(table.concat({
                tostring(entry.name or ""),
                tostring(entry.realm or ""),
                tostring(entry.class or ""),
                ClassLabel(entry.classToken, entry.raw and entry.raw.classID or nil),
            }, " "))
            if not haystack:find(string.lower(state.search), 1, true) then
                return false
            end
        end
        return true
    end

    local function SortValue(entry, columnKey)
        if columnKey == "level" then
            return tonumber(entry.level) or 0
        end
        local counts = QuestLogCounts(entry)
        if counts and counts[columnKey] ~= nil then
            return counts[columnKey]
        end
        if counts == nil and columnKey ~= "name" then
            return -1
        end
        return string.lower(tostring(entry.name or ""))
    end

    local function CompareCharacters(a, b)
        local columnKey = state.sortColumn or "name"
        local va, vb = SortValue(a, columnKey), SortValue(b, columnKey)
        if type(va) == "number" and type(vb) == "number" then
            if va ~= vb then
                if state.sortAscending then
                    return va < vb
                end
                return va > vb
            end
        elseif va ~= vb then
            if state.sortAscending then
                return va < vb
            end
            return va > vb
        end
        return string.lower(tostring(a.name or "")) < string.lower(tostring(b.name or ""))
    end

    local Refresh

    local function SortByColumn(panel, columnKey)
        if columnKey ~= "name" and columnKey ~= "level" then
            local found = false
            for _, metric in ipairs(questMetrics) do
                if metric.key == columnKey then
                    found = true
                    break
                end
            end
            if not found then
                return
            end
        end
        if state.sortColumn == columnKey then
            state.sortAscending = not state.sortAscending
        else
            state.sortColumn = columnKey
            state.sortAscending = true
        end
        if Refresh then
            Refresh(panel, ns.UI)
        end
    end

    local function BuildQuestColumns(panel, UI)
        local dir = state.sortAscending and "asc" or "desc"
        local columns = {
            {
                key = "name",
                title = ns.T("Character", "角色"),
                label = ns.T("Character", "角色"),
                width = 160,
                minWidth = 128,
                maxWidth = 220,
                padding = 4,
                headerIndent = 24,
                align = "left",
                kind = "body",
                required = true,
                configurable = false,
                sortable = true,
                sortDir = state.sortColumn == "name" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "name")
                end,
                aggregate = "count",
                aggregateTitle = ns.T("Character", "角色"),
                aggregateDescription = ns.T(
                    "Number of characters after filters are applied.",
                    "当前筛选后的角色数量。"),
                tooltip = function()
                    return {
                        title = ns.T("Character", "角色"),
                        description = ns.T("Click to sort by character name.",
                            "点击按角色名称排序。"),
                        width = 220,
                    }
                end,
            },
            {
                key = "level",
                title = ns.T("Level", "等级"),
                label = ns.T("Level", "等级"),
                width = 46,
                padding = 2,
                align = "right",
                color = "good",
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == "level" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "level")
                end,
                aggregate = "none",
                tooltip = function()
                    return {
                        title = ns.T("Level", "等级"),
                        description = ns.T("Character level. Click to sort.",
                            "角色等级。点击排序。"),
                        width = 220,
                    }
                end,
            },
        }
        for _, metric in ipairs(questMetrics) do
            local metricRef = metric
            columns[#columns + 1] = {
                key = metricRef.key,
                title = metricRef.label,
                label = metricRef.label,
                configLabel = metricRef.label,
                width = 88,
                minWidth = 72,
                maxWidth = 112,
                padding = 2,
                align = "right",
                color = metricRef.color or "value",
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == metricRef.key and dir or nil,
                onClick = function()
                    SortByColumn(panel, metricRef.key)
                end,
                aggregate = "sum",
                aggregateValue = function(entry)
                    local counts = QuestLogCounts(entry)
                    if counts then
                        return counts[metricRef.key] or 0
                    end
                    return nil
                end,
                aggregateFormat = function(value)
                    return tostring(math.floor(tonumber(value) or 0))
                end,
                aggregateTitle = metricRef.label,
                aggregateDescription = metricRef.description,
                tooltip = function()
                    return {
                        title = metricRef.label,
                        description = metricRef.description
                            .. ns.T(" Click to sort.", " 点击排序。"),
                        width = 280,
                    }
                end,
            }
        end
        return columns
    end

    local function BuildMatrixRows(entries)
        local byRealm = {}
        local realmNames = {}
        for _, entry in ipairs(entries) do
            local realm = type(entry.realm) == "string" and entry.realm ~= ""
                and entry.realm or ns.T("Unknown Realm", "未知服务器")
            local bucket = byRealm[realm]
            if not bucket then
                bucket = {}
                byRealm[realm] = bucket
                realmNames[#realmNames + 1] = realm
            end
            bucket[#bucket + 1] = entry
        end
        table.sort(realmNames, function(a, b)
            return string.lower(a) < string.lower(b)
        end)
        local rows = {}
        for _, realm in ipairs(realmNames) do
            local bucket = byRealm[realm]
            table.sort(bucket, CompareCharacters)
            rows[#rows + 1] = {
                type = "realm",
                key = "realm:" .. realm,
                realm = realm,
                count = #bucket,
                members = bucket,
            }
            if not IsRealmCollapsed(state, realm) then
                for _, entry in ipairs(bucket) do
                    rows[#rows + 1] = {
                        type = "character",
                        key = "char:" .. tostring(entry.key or entry.name),
                        char = entry,
                    }
                end
            end
        end
        return rows
    end

    local function BuildQuestCell(entry, column, UI)
        if column.key == "name" then
            local char = entry.char
            local info = ClassInfo(char.classToken,
                char.raw and char.raw.classID or nil)
            return {
                text = char.name or "?",
                color = info and info.color or "text",
                icon = info and info.icon or nil,
                kind = "body",
            }
        end
        if column.key == "level" then
            local char = entry.char
            return {
                text = tostring(tonumber(char and char.level) or 0),
                color = "good",
            }
        end
        local counts = QuestLogCounts(entry.char)
        if not counts then
            return { text = "·", color = "muted" }
        end
        local value = tonumber(counts[column.key]) or 0
        local color = value > 0 and (column.color or "value") or "muted"
        return { text = tostring(math.floor(value)), color = color }
    end

    local function BuildFilterGroups(panel, UI)
        return {
            {
                key = "questlog",
                title = ns.T("Quest log", "任务日志"),
                mode = "toggle",
                options = function()
                    return {
                        { value = "only", text = ns.T(
                            "Only characters with quest log data",
                            "仅显示已记录任务日志的角色") },
                    }
                end,
                getValue = function()
                    return state.onlyKnown and "only" or ""
                end,
                onSelect = function(value)
                    state.onlyKnown = value == "only"
                    Refresh(panel, UI)
                end,
            },
        }
    end

    Refresh = function(panel, UI)
        if not panel then
            return
        end
        UI = UI or ns.UI
        if not UI then
            return
        end
        local entries = GetRosterEntries()
        state.charEntries = entries
        local filtered = {}
        for _, entry in ipairs(entries) do
            if EntryMatches(entry) then
                filtered[#filtered + 1] = entry
            end
        end
        local columns = BuildQuestColumns(panel, UI)
        state.columns = columns
        local rows = #filtered > 0 and BuildMatrixRows(filtered) or {}
        state.matrixRows = rows
        panel.questRows = filtered
        panel.questMatrixRows = rows
        panel.questColumns = columns
        if panel.questBar then
            panel.questBar:SetStat("")
        end
        if state.table then
            state.table:Update(columns, rows, filtered)
        end
    end

    local view = {
        id = "grids.quests",
        title = ns.T("Quest Grid", "任务矩阵"),
        keywords = { "quest", "quests", "daily", "weekly", "callings", "campaign", "任务", "日常", "周常", "大使", "战役" },
        create = function(panel, ctx)
            local UI = ns.UI
            if not UI then
                return
            end
            state.panel = panel
            state.ctx = ctx
            panel.questState = state

            local bar = UI:CreateSectionBar(panel, {
                title = ns.T("Quest Grid", "任务矩阵"),
                stat = "",
                width = 260,
                x = 0,
                y = 0,
            })
            panel.questBar = bar

            state.table = UI:CreateDataTable(panel, {
                name = "questMatrixGrid",
                width = 948,
                rowWidth = 928,
                topOffset = -32,
                bottomOffset = 10,
                toolbarY = 0,
                headerHeight = 26,
                footerHeight = 26,
                rowHeight = 28,
                columnConfig = true,
                hiddenColumns = state.hiddenColumns,
                emptyText = ns.T(
                    "No quest data matches these filters. Log in on each character to record quest log snapshots.",
                    "没有符合筛选条件的任务数据。请逐个登录角色以记录任务日志快照。"),
                search = {
                    width = 190,
                    placeholder = ns.T("Search character", "搜索角色"),
                    value = state.search,
                    onChange = function(value)
                        state.search = NormalizeFilter(value)
                        Refresh(panel, UI)
                    end,
                },
                filters = function()
                    return BuildFilterGroups(panel, UI)
                end,
                onRefresh = function()
                    Refresh(panel, UI)
                end,
                getRowKind = function(entry)
                    if entry.type == "realm" then
                        return "group"
                    end
                    return "data"
                end,
                groupHeader = function(entry)
                    return RealmGroupHeader(entry, state, function()
                        Refresh(panel, UI)
                    end)
                end,
                getCell = function(entry, column)
                    return BuildQuestCell(entry, column, UI)
                end,
                rowTooltip = function(entry)
                    if not entry then
                        return nil
                    end
                    if entry.type == "realm" then
                        return {
                            title = entry.realm or ns.T("Unknown Realm", "未知服务器"),
                            description = string.format(ns.T(
                                "%d characters on this realm. Column values use the same aggregation logic as the footer.",
                                "该服务器有 %d 个角色。各列数值按表尾相同的汇总逻辑计算。"),
                                entry.count or 0),
                            width = 320,
                        }
                    end
                    local char = entry.char
                    if not char then
                        return nil
                    end
                    local info = ClassInfo(char.classToken,
                        char.raw and char.raw.classID or nil)
                    local lines = {
                        string.format(ns.T("Level %d · %s", "等级 %d · %s"),
                            tonumber(char.level) or 0,
                            info and info.name or ClassLabel(char.classToken,
                                char.raw and char.raw.classID or nil)),
                    }
                    local counts = QuestLogCounts(char)
                    if not counts then
                        lines[#lines + 1] = ns.T(
                            "No quest log snapshot recorded for this character.",
                            "尚未记录该角色的任务日志快照。")
                    else
                        lines[#lines + 1] = string.format(ns.T(
                            "Total %d · Daily %d · Weekly %d · Callings %d · Campaign %d · Other %d · Ready %d",
                            "总数 %d · 日常 %d · 周常 %d · 大使 %d · 战役 %d · 其他 %d · 可交付 %d"),
                            counts.total, counts.daily, counts.weekly, counts.callings,
                            counts.campaign, counts.other, counts.ready)
                        local updated = type(char.questLog) == "table"
                            and tonumber(char.questLog.updatedAt) or nil
                        if updated then
                            lines[#lines + 1] = string.format(ns.T("Updated: %s", "更新时间：%s"),
                                FormatQuestSnapshotTime(updated))
                        end
                    end
                    return {
                        title = string.format("%s - %s", char.name or "?", char.realm or "?"),
                        description = table.concat(lines, "\n"),
                        width = 420,
                    }
                end,
                onRowClick = function(entry)
                    if entry and entry.type == "character"
                        and type(UI.OpenTab) == "function" then
                        pcall(UI.OpenTab, UI, "characters")
                    end
                end,
            })
            panel.questGrid = state.table
            panel.questTable = state.table

            Refresh(panel, UI)
        end,
        refresh = function(panel, ctx)
            state.panel = panel
            state.ctx = ctx
            Refresh(panel, ns.UI)
        end,
    }
    view._state = state
    return view
end

API:DefineModule({
    id = "grids",
    api = 1,
    title = ns.T("Warband Grids", "战团矩阵"),
    description = ns.T(
        "Compare warband equipment, currencies, professions, Mythic+ progress, reputations, quests and other character data in character-by-object grid views.",
        "以角色 × 项目矩阵对照战团装备、货币、专业、史诗钥石进度、声望、任务等角色数据。"),
    category = "character",
    group = "warband",
    order = 30,
    keywords = {
        "grids", "grid", "matrix", "equipment", "gear", "slots", "compare",
        "currency", "currencies", "gold", "warband", "filter", "level",
        "item level", "transferable", "profession", "professions", "skill",
        "tradeskill", "mythic+", "mythic plus", "keystone", "vault", "great vault",
        "reputation", "reputations", "faction", "factions",
        "quest", "quests", "daily", "weekly", "callings", "campaign", "quest log",
        "matrix", "矩阵", "网格", "对照", "装备",
        "槽位", "角色", "战团", "筛选", "等级", "物品等级", "货币", "金币",
        "可战团转移", "专业", "专业技能", "专业矩阵", "制造",
        "史诗钥石", "钥石", "宏伟宝库", "声望", "阵营", "声望矩阵",
        "任务", "任务日志", "任务矩阵", "日常", "周常", "大使", "战役",
    },
    requires = {
        { id = "items", min = 1, optional = true },
        { id = "professions", min = 1, optional = true },
        { id = "dungeon", min = 1, optional = true },
    },
    hasSettings = false,
    views = {
        BuildEquipmentView(),
        BuildCurrencyView(),
        BuildProfessionsView(),
        BuildMythicPlusView(),
        BuildReputationsView(),
        BuildQuestsView(),
    },
})
