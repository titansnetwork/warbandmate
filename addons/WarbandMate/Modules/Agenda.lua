local addonName, ns = ...

local API = _G.WarbandMateAPI
if not API then
    return
end

local URGENT_WINDOW = 48 * 3600
local CONCENTRATION_HORIZON = 7 * 86400
local MAX_REMINDERS = 200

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

local function GetNow()
    if type(time) == "function" then
        local ok, value = pcall(time)
        if ok then
            return math.floor(ReadNumber(value) or 0)
        end
    end
    return 0
end

local function GetService(name)
    if type(API.GetService) == "function" then
        local ok, service = pcall(API.GetService, API, name)
        if ok and type(service) == "table" then
            return service
        end
    end
    return nil
end

local function CharacterLabel(name, realm)
    name = tostring(name or "?")
    realm = tostring(realm or "")
    if realm ~= "" then
        return name .. "-" .. realm
    end
    return name
end

local function FormatDue(timestamp)
    timestamp = tonumber(timestamp) or 0
    if timestamp <= 0 then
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

local function FormatDuration(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    if seconds < 60 then
        return string.format(ns.T("%d seconds", "%d 秒"), seconds)
    elseif seconds < 3600 then
        return string.format(ns.T("%d minutes", "%d 分钟"), math.floor(seconds / 60))
    elseif seconds < 86400 then
        local hours = math.floor(seconds / 3600)
        local minutes = math.floor((seconds % 3600) / 60)
        return string.format(ns.T("%dh %dm", "%d 小时 %d 分钟"), hours, minutes)
    end
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    return string.format(ns.T("%dd %dh", "%d 天 %d 小时"), days, hours)
end

local function TypeLabel(kind)
    if kind == "mail" then
        return ns.T("Mail", "邮件")
    elseif kind == "auction" then
        return ns.T("Auction", "拍卖")
    elseif kind == "lockout" then
        return ns.T("Lockout", "副本锁定")
    elseif kind == "vault" then
        return ns.T("Great Vault", "宏伟宝库")
    elseif kind == "concentration" then
        return ns.T("Concentration", "专注值")
    elseif kind == "quest" then
        return ns.T("Quests", "任务")
    end
    return ns.T("Reminder", "提醒")
end

local function StatusLabel(status)
    if status == "expired" then
        return ns.T("Expired", "已过期")
    elseif status == "soon" then
        return ns.T("Soon", "即将到期")
    elseif status == "ready" then
        return ns.T("Ready", "已就绪")
    end
    return ns.T("Upcoming", "即将到来")
end

local function StatusColor(status)
    if status == "expired" then
        return "bad"
    elseif status == "soon" then
        return "warn"
    elseif status == "ready" then
        return "good"
    end
    return "muted"
end

local function MakeReminder(kind, key, title, charKey, charName, dueAt, now, extra)
    dueAt = tonumber(dueAt) or 0
    local remaining = dueAt > 0 and (dueAt - now) or 0
    local status
    if kind == "quest" or kind == "vault" then
        status = "ready"
    elseif kind == "mail" or kind == "auction" then
        if dueAt <= 0 then
            status = "upcoming"
        elseif remaining <= 0 then
            status = "expired"
        elseif remaining <= URGENT_WINDOW then
            status = "soon"
        else
            status = "upcoming"
        end
    elseif kind == "concentration" then
        if remaining <= 0 then
            status = "ready"
        elseif remaining <= URGENT_WINDOW then
            status = "soon"
        else
            status = "upcoming"
        end
    else
        if dueAt <= 0 then
            status = "upcoming"
        elseif remaining <= 0 then
            status = "ready"
        elseif remaining <= URGENT_WINDOW then
            status = "soon"
        else
            status = "upcoming"
        end
    end
    local row = {
        kind = kind,
        type = kind,
        key = kind .. ":" .. tostring(key),
        title = title,
        charKey = charKey,
        charName = charName,
        dueAt = dueAt,
        remaining = remaining,
        sortRemaining = remaining,
        status = status,
        typeLabel = TypeLabel(kind),
        statusLabel = StatusLabel(status),
        statusColor = StatusColor(status),
        target = extra and extra.target or nil,
    }
    if extra then
        for k, v in pairs(extra) do
            if row[k] == nil then
                row[k] = v
            end
        end
    end
    return row
end

local function CollectReminders(now)
    local reminders = {}
    local function Add(row)
        if #reminders < MAX_REMINDERS then
            reminders[#reminders + 1] = row
        end
    end

    local items = GetService("items")
    if items and type(items.GetActivities) == "function" then
        local ok, activities = pcall(items.GetActivities, items)
        if ok and type(activities) == "table" then
            for _, entry in ipairs(activities) do
                if type(entry) == "table" then
                    local charName = CharacterLabel(entry.name or entry.key, entry.realm)
                    local charKey = entry.key
                    local activity = type(entry.activity) == "table" and entry.activity or {}
                    local mail = type(activity.mail) == "table" and activity.mail or nil
                    local mailExpiry = mail and ReadNumber(mail.earliestExpiry) or nil
                    if mail and mailExpiry and mailExpiry > 0 then
                        local count = math.floor(ReadNumber(mail.count) or 0)
                        local title = count > 0
                            and string.format(ns.T("%d mail expiring", "%d 封邮件即将到期"), count)
                            or ns.T("Mail expiring", "邮件即将到期")
                        Add(MakeReminder("mail", charKey, title, charKey, charName,
                            mailExpiry, now, { target = "inventory", detailCount = count }))
                    end
                    local auctions = type(activity.auctions) == "table" and activity.auctions or nil
                    local auctionExpiry = auctions and ReadNumber(auctions.earliestExpiry) or nil
                    if auctions and auctionExpiry and auctionExpiry > 0 then
                        local count = math.floor(ReadNumber(auctions.count) or 0)
                        local title = count > 0
                            and string.format(ns.T("%d auctions expiring", "%d 件拍卖即将到期"), count)
                            or ns.T("Auctions expiring", "拍卖即将到期")
                        Add(MakeReminder("auction", charKey, title, charKey, charName,
                            auctionExpiry, now, { target = "inventory", detailCount = count }))
                    end
                end
            end
        end
    end

    local dungeon = GetService("dungeon")
    if dungeon then
        if type(dungeon.GetTrackerLockouts) == "function" then
            local ok, lockouts = pcall(dungeon.GetTrackerLockouts, dungeon, false)
            if ok and type(lockouts) == "table" then
                for _, lockout in ipairs(lockouts) do
                    local resetSeconds = type(lockout) == "table"
                        and math.max(0, ReadNumber(lockout.resetSeconds) or 0) or 0
                    if type(lockout) == "table" and not lockout.expired
                        and not lockout.shopping and type(lockout.lockout) == "table"
                        and resetSeconds > 0
                    then
                        local character = type(lockout.character) == "table" and lockout.character or {}
                        local charName = CharacterLabel(character.name or character.key, character.realm)
                        local baseName = ReadText(lockout.name) or ns.T("Instance", "副本")
                        local difficulty = ReadText(lockout.difficultyName)
                        if difficulty then
                            baseName = baseName .. " · " .. difficulty
                        end
                        local dueAt = now + resetSeconds
                        local title = string.format(ns.T("%s lockout resets", "%s 锁定重置"), baseName)
                        Add(MakeReminder("lockout", lockout.key or charName .. ":" .. baseName,
                            title, character.key, charName, dueAt, now, { target = "dungeon" }))
                    end
                end
            end
        end
        if type(dungeon.GetTrackerCharacters) == "function" then
            local ok, chars = pcall(dungeon.GetTrackerCharacters, dungeon)
            if ok and type(chars) == "table" then
                for _, entry in ipairs(chars) do
                    if type(entry) == "table" then
                        local mp = entry.mythicPlus
                        if type(mp) == "table" and type(mp.vault) == "table"
                            and mp.vault.available == true
                        then
                            local reset = ReadNumber(mp.weeklyResetAt)
                            if not reset or reset <= 0 or reset > now then
                                local charName = CharacterLabel(entry.name or entry.key, entry.realm)
                                Add(MakeReminder("vault", entry.key,
                                    ns.T("Great Vault rewards available", "宏伟宝库奖励可领取"),
                                    entry.key, charName, reset or 0, now, { target = "dungeon" }))
                            end
                        end
                    end
                end
            end
        end
    end

    local roster = GetService("roster")
    if roster and type(roster.GetEntries) == "function" then
        local ok, entries = pcall(roster.GetEntries, roster)
        if ok and type(entries) == "table" then
            for _, entry in ipairs(entries) do
                if type(entry) == "table" then
                    local charKey = entry.key or entry.name
                    local charName = CharacterLabel(entry.name or charKey, entry.realm)
                    local questLog = type(entry.questLog) == "table" and entry.questLog or nil
                    local quests = questLog and type(questLog.quests) == "table" and questLog.quests or nil
                    if quests then
                        local readyCount = 0
                        for _, quest in pairs(quests) do
                            if type(quest) == "table" and quest.ready == true then
                                readyCount = readyCount + 1
                            end
                        end
                        if readyCount > 0 then
                            Add(MakeReminder("quest", charKey,
                                string.format(ns.T("%d quests ready to turn in",
                                    "%d 个任务可交付"), readyCount),
                                charKey, charName, 0, now, { target = "quest" }))
                        end
                    end
                end
            end
        end
    end

    local professions = GetService("professions")
    if professions and type(professions.GetProfessionDefs) == "function"
        and type(professions.GetExpansionDefs) == "function"
        and type(professions.GetConcentrationEntries) == "function"
    then
        local okDefs, defs = pcall(professions.GetProfessionDefs, professions)
        local okExps, expansions = pcall(professions.GetExpansionDefs, professions)
        if okDefs and type(defs) == "table" and okExps and type(expansions) == "table" then
            for _, def in ipairs(defs) do
                if type(def) == "table" and def.id then
                    local professionName = professions.GetProfessionName
                        and professions:GetProfessionName(def.id) or tostring(def.id)
                    for _, exp in ipairs(expansions) do
                        if type(exp) == "table" and exp.key then
                            local okEntries, entries = pcall(professions.GetConcentrationEntries,
                                professions, def.id, exp.key)
                            if okEntries and type(entries) == "table" then
                                for _, entry in ipairs(entries) do
                                    if type(entry) == "table" then
                                        local amount = ReadNumber(entry.amount) or 0
                                        local maxAmount = ReadNumber(entry.max) or 0
                                        local stamp = ReadNumber(entry.at) or 0
                                        if maxAmount > 0 and stamp > 0 then
                                            local charKey = entry.charKey or entry.charName
                                            local charName = CharacterLabel(entry.charName or charKey, nil)
                                            local dueAt
                                            if amount >= maxAmount then
                                                dueAt = now
                                            else
                                                dueAt = stamp + (maxAmount - amount) * 6 * 60
                                                if dueAt - now > CONCENTRATION_HORIZON then
                                                    dueAt = nil
                                                end
                                            end
                                            if dueAt then
                                                local title = string.format(ns.T("%s concentration full",
                                                    "%s 专注值回满"), tostring(professionName))
                                                Add(MakeReminder("concentration",
                                                    tostring(def.id) .. ":" .. tostring(exp.key)
                                                        .. ":" .. tostring(charKey),
                                                    title, charKey, charName, dueAt, now,
                                                    { target = "professions" }))
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    return reminders
end

local function BuildAgendaView()
    local state = {
        panel = nil,
        ctx = nil,
        search = "",
        urgentOnly = false,
        sortColumn = "due",
        sortAscending = true,
        rows = {},
        columns = {},
        hiddenColumns = {},
        table = nil,
        now = 0,
    }

    local function RowMatches(row)
        if state.urgentOnly and row.status == "upcoming" then
            return false
        end
        if state.search ~= "" then
            local haystack = string.lower(table.concat({
                tostring(row.title or ""),
                tostring(row.typeLabel or ""),
                tostring(row.charName or ""),
            }, " "))
            if not haystack:find(string.lower(state.search), 1, true) then
                return false
            end
        end
        return true
    end

    local function SortValue(row, columnKey)
        if columnKey == "due" then
            local value = tonumber(row.sortRemaining) or 0
            if row.status == "ready" then
                return -1
            end
            return value
        elseif columnKey == "type" then
            return string.lower(tostring(row.typeLabel or ""))
        elseif columnKey == "character" then
            return string.lower(tostring(row.charName or ""))
        elseif columnKey == "status" then
            local order = { expired = 1, ready = 2, soon = 3, upcoming = 4 }
            return order[row.status] or 5
        end
        return string.lower(tostring(row.title or ""))
    end

    local function CompareRows(a, b)
        local columnKey = state.sortColumn or "due"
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
        return string.lower(tostring(a.title or "")) < string.lower(tostring(b.title or ""))
    end

    local Refresh

    local function SortByColumn(panel, columnKey)
        if columnKey ~= "type" and columnKey ~= "name" and columnKey ~= "character"
            and columnKey ~= "due" and columnKey ~= "status"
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

    local function BuildColumns(panel, UI)
        local dir = state.sortAscending and "asc" or "desc"
        return {
            {
                key = "type",
                title = ns.T("Type", "类型"),
                label = ns.T("Type", "类型"),
                width = 104,
                minWidth = 84,
                maxWidth = 140,
                padding = 2,
                align = "left",
                kind = "secondary",
                color = "section",
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == "type" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "type")
                end,
                aggregate = "none",
                tooltip = function()
                    return {
                        title = ns.T("Type", "类型"),
                        description = ns.T("Reminder type. Click to sort.",
                            "提醒类型。点击排序。"),
                        width = 240,
                    }
                end,
            },
            {
                key = "name",
                title = ns.T("Reminder", "提醒"),
                label = ns.T("Reminder", "提醒"),
                width = 350,
                minWidth = 220,
                maxWidth = 520,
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
                aggregateTitle = ns.T("Reminder", "提醒"),
                aggregateDescription = ns.T("Number of reminders after filters are applied.",
                    "当前筛选后的提醒数量。"),
                tooltip = function()
                    return {
                        title = ns.T("Reminder", "提醒"),
                        description = ns.T("Upcoming agenda reminders. Click to sort by title.",
                            "即将到来的日程提醒。点击按标题排序。"),
                        width = 260,
                    }
                end,
            },
            {
                key = "character",
                title = ns.T("Character", "角色"),
                label = ns.T("Character", "角色"),
                width = 150,
                minWidth = 110,
                maxWidth = 220,
                padding = 2,
                align = "left",
                kind = "secondary",
                color = "text",
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == "character" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "character")
                end,
                aggregate = "none",
                tooltip = function()
                    return {
                        title = ns.T("Character", "角色"),
                        description = ns.T("Character this reminder belongs to. Click to sort.",
                            "提醒所属角色。点击排序。"),
                        width = 260,
                    }
                end,
            },
            {
                key = "due",
                title = ns.T("Due", "时间"),
                label = ns.T("Due", "时间"),
                width = 150,
                minWidth = 120,
                maxWidth = 200,
                padding = 2,
                align = "left",
                kind = "secondary",
                color = "value",
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == "due" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "due")
                end,
                aggregate = "none",
                tooltip = function()
                    return {
                        title = ns.T("Due", "时间"),
                        description = ns.T("When this reminder expires or becomes ready. Click to sort.",
                            "提醒到期或就绪的时间。点击排序。"),
                        width = 280,
                    }
                end,
            },
            {
                key = "status",
                title = ns.T("Status", "状态"),
                label = ns.T("Status", "状态"),
                width = 100,
                minWidth = 84,
                maxWidth = 140,
                padding = 2,
                align = "center",
                kind = "value",
                color = "value",
                configurable = true,
                sortable = true,
                sortDir = state.sortColumn == "status" and dir or nil,
                onClick = function()
                    SortByColumn(panel, "status")
                end,
                aggregate = "none",
                tooltip = function()
                    return {
                        title = ns.T("Status", "状态"),
                        description = ns.T("Current reminder urgency. Click to sort.",
                            "当前提醒紧急程度。点击排序。"),
                        width = 260,
                    }
                end,
            },
        }
    end

    local function BuildCell(row, column)
        if column.key == "type" then
            return { text = tostring(row.typeLabel or "?"), color = "section" }
        elseif column.key == "character" then
            return { text = tostring(row.charName or "·"), color = "text" }
        elseif column.key == "due" then
            local text = FormatDue(row.dueAt)
            if row.status == "expired" then
                text = ns.T("Expired", "已过期")
            elseif row.status == "ready" then
                text = ns.T("Ready", "已就绪")
            elseif row.remaining and row.remaining > 0 then
                text = FormatDue(row.dueAt)
            end
            return { text = text, color = row.statusColor or "value" }
        elseif column.key == "status" then
            return { text = tostring(row.statusLabel or "?"), color = row.statusColor or "value" }
        end
        return { text = tostring(row.title or "?"), color = "value", kind = "body" }
    end

    local function BuildFilterGroups(panel, UI)
        return {
            {
                key = "urgency",
                title = ns.T("Urgency", "紧急程度"),
                mode = "toggle",
                options = function()
                    return {
                        { value = "only", text = ns.T("Only actionable reminders",
                            "仅显示需处理提醒") },
                    }
                end,
                getValue = function()
                    return state.urgentOnly and "only" or ""
                end,
                onSelect = function(value)
                    state.urgentOnly = value == "only"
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
        local now = GetNow()
        state.now = now
        local allRows = CollectReminders(now)
        local filtered = {}
        for _, row in ipairs(allRows) do
            if RowMatches(row) then
                filtered[#filtered + 1] = row
            end
        end
        table.sort(filtered, CompareRows)
        state.rows = filtered
        local columns = BuildColumns(panel, UI)
        state.columns = columns
        panel.agendaRows = filtered
        panel.agendaColumns = columns
        if panel.agendaBar then
            panel.agendaBar:SetStat("")
        end
        if state.table then
            state.table:Update(columns, filtered, filtered)
        end
    end

    local view = {
        id = "agenda.reminders",
        title = ns.T("Reminders", "提醒列表"),
        keywords = { "reminder", "reminders", "mail", "auction", "lockout", "vault", "concentration", "quest", "提醒", "日程", "邮件", "拍卖", "锁定", "宝库", "专注值", "任务" },
        create = function(panel, ctx)
            local UI = ns.UI
            if not UI then
                return
            end
            state.panel = panel
            state.ctx = ctx
            panel.agendaState = state

            local bar = UI:CreateSectionBar(panel, {
                title = ns.T("Reminders", "提醒列表"),
                stat = "",
                width = 260,
                x = 0,
                y = 0,
            })
            panel.agendaBar = bar

            state.table = UI:CreateDataTable(panel, {
                name = "agendaReminderTable",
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
                    "No reminders match these filters. Log in on characters and open mail, auctions, professions or dungeon progress to record snapshots.",
                    "没有符合筛选条件的提醒。请登录角色并打开邮件、拍卖、专业或副本进度以记录快照。"),
                search = {
                    width = 190,
                    placeholder = ns.T("Search reminders", "搜索提醒"),
                    value = state.search,
                    onChange = function(value)
                        state.search = type(value) == "string" and value or ""
                        Refresh(panel, UI)
                    end,
                },
                filters = function()
                    return BuildFilterGroups(panel, UI)
                end,
                onRefresh = function()
                    local roster = GetService("roster")
                    if roster and type(roster.Refresh) == "function" then
                        pcall(roster.Refresh, roster, { source = "agenda_refresh" })
                    end
                    Refresh(panel, UI)
                end,
                getCell = function(row, column)
                    return BuildCell(row, column)
                end,
                rowTooltip = function(row)
                    if type(row) ~= "table" then
                        return nil
                    end
                    local lines = {
                        string.format(ns.T("Type: %s", "类型：%s"), tostring(row.typeLabel or "?")),
                        string.format(ns.T("Character: %s", "角色：%s"),
                            tostring(row.charName or "?")),
                        string.format(ns.T("Status: %s", "状态：%s"),
                            tostring(row.statusLabel or "?")),
                    }
                    if row.dueAt and row.dueAt > 0 then
                        lines[#lines + 1] = string.format(ns.T("Due: %s", "时间：%s"),
                            FormatDue(row.dueAt))
                    end
                    if row.remaining and row.remaining > 0 then
                        lines[#lines + 1] = string.format(ns.T("Remaining: %s", "剩余：%s"),
                            FormatDuration(row.remaining))
                    end
                    return {
                        title = tostring(row.title or "?"),
                        description = table.concat(lines, "\n"),
                        width = 320,
                    }
                end,
                onRowClick = function(row)
                    if row and type(row.target) == "string" and type(UI.OpenTab) == "function" then
                        pcall(UI.OpenTab, UI, row.target)
                    end
                end,
            })
            panel.agendaTable = state.table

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

local function IsLeapYear(year)
    return (year % 4 == 0 and year % 100 ~= 0) or year % 400 == 0
end

local function DaysInMonth(year, month)
    local days = { 31, IsLeapYear(year) and 29 or 28, 31, 30, 31, 30,
        31, 31, 30, 31, 30, 31 }
    return days[month] or 30
end

local function DateKey(year, month, day)
    return string.format("%04d-%02d-%02d", year, month, day)
end

local function GetDateParts(timestamp)
    if type(date) ~= "function" then
        return nil
    end
    local ok, parts = pcall(date, "*t", timestamp)
    if ok and type(parts) == "table" then
        return parts
    end
    return nil
end

local function MondayWeekdayIndex(wday)
    wday = tonumber(wday) or 1
    return ((wday + 5) % 7) + 1
end

local function CalendarReminderMeta(row)
    local bits = {
        tostring(row.typeLabel or row.kind or "?"),
        tostring(row.charName or "?"),
        tostring(row.statusLabel or "?"),
    }
    return table.concat(bits, " · ")
end

local function CalendarTooltipText(dayRows, dateLabel)
    local lines = {}
    for index, row in ipairs(dayRows or {}) do
        if index > 6 then
            lines[#lines + 1] = string.format(ns.T("  ... +%d more", "  ……另有 %d 项"), #dayRows - 6)
            break
        end
        lines[#lines + 1] = string.format("%s: %s (%s)",
            tostring(row.typeLabel or row.kind or "?"),
            tostring(row.title or "?"),
            tostring(row.statusLabel or "?"))
    end
    if #lines == 0 then
        lines[1] = ns.T("No reminders on this day.", "这一天没有提醒。")
    end
    return {
        title = dateLabel,
        description = table.concat(lines, "\n"),
        width = 320,
    }
end

local function BuildAgendaCalendarView()
    local state = {
        panel = nil,
        ctx = nil,
        now = 0,
        year = nil,
        month = nil,
        selectedDay = nil,
        cells = {},
        cellDays = {},
        cellRows = {},
        reminders = {},
        byDay = {},
        undated = 0,
        monthCount = 0,
        list = nil,
    }

    local function SelectedKey()
        return DateKey(state.year or 1970, state.month or 1, state.selectedDay or 1)
    end

    local function CurrentDayColor(rows)
        local priority = { bad = 4, warn = 3, good = 2, accent = 1 }
        local bestKey, bestRank = "muted", 0
        for _, row in ipairs(rows or {}) do
            local key = row.statusColor or "accent"
            local rank = priority[key] or 1
            if rank > bestRank then
                bestKey, bestRank = key, rank
            end
        end
        return bestKey
    end

    local Refresh

    local function ShiftMonth(delta)
        local month = (state.month or 1) + delta
        local year = state.year or 1970
        while month < 1 do
            month = month + 12
            year = year - 1
        end
        while month > 12 do
            month = month - 12
            year = year + 1
        end
        state.year = year
        state.month = month
        state.selectedDay = 1
        if Refresh then
            Refresh(state.panel, ns.UI)
        end
    end

    local function GoToday()
        local parts = GetDateParts(state.now or GetNow())
        if parts then
            state.year = parts.year
            state.month = parts.month
            state.selectedDay = parts.day
        end
        if Refresh then
            Refresh(state.panel, ns.UI)
        end
    end

    Refresh = function(panel, UI)
        if not panel then
            return
        end
        UI = UI or ns.UI
        if not UI then
            return
        end
        local now = GetNow()
        state.now = now
        local nowParts = GetDateParts(now)
        if not state.year or not state.month then
            state.year = nowParts and nowParts.year or 1970
            state.month = nowParts and nowParts.month or 1
            state.selectedDay = nowParts and nowParts.day or 1
        end
        local year, month = state.year, state.month
        local days = DaysInMonth(year, month)
        if not state.selectedDay or state.selectedDay < 1 or state.selectedDay > days then
            state.selectedDay = 1
        end

        local reminders = CollectReminders(now)
        local byDay = {}
        local undated = 0
        for _, row in ipairs(reminders) do
            local due = tonumber(row.dueAt) or 0
            local parts = due > 0 and GetDateParts(due) or nil
            if parts then
                local key = DateKey(parts.year, parts.month, parts.day)
                local bucket = byDay[key]
                if not bucket then
                    bucket = {}
                    byDay[key] = bucket
                end
                bucket[#bucket + 1] = row
            else
                undated = undated + 1
            end
        end
        local monthCount = 0
        for key, rows in pairs(byDay) do
            if key:sub(1, 7) == string.format("%04d-%02d", year, month) then
                monthCount = monthCount + #rows
            end
            table.sort(rows, function(a, b)
                local ta, tb = tonumber(a.dueAt) or 0, tonumber(b.dueAt) or 0
                if ta ~= tb then
                    return ta < tb
                end
                return string.lower(tostring(a.title or ""))
                    < string.lower(tostring(b.title or ""))
            end)
        end
        state.reminders = reminders
        state.byDay = byDay
        state.undated = undated
        state.monthCount = monthCount

        local firstParts
        if type(time) == "function" then
            local ok, stamp = pcall(time, { year = year, month = month, day = 1, hour = 12 })
            if ok then
                firstParts = GetDateParts(stamp)
            end
        end
        local firstWeekday = MondayWeekdayIndex(firstParts and firstParts.wday or 2)
        local todayKey = nowParts and DateKey(nowParts.year, nowParts.month, nowParts.day) or ""
        local selectedKey = SelectedKey()

        for index = 1, 42 do
            local cell = state.cells[index]
            local day = index - firstWeekday + 1
            if cell then
                if day < 1 or day > days then
                    state.cellDays[index] = nil
                    state.cellRows[index] = nil
                    cell:Hide()
                else
                    local key = DateKey(year, month, day)
                    local rows = byDay[key] or {}
                    state.cellDays[index] = day
                    state.cellRows[index] = rows
                    if cell.dayLabel then
                        cell.dayLabel:SetText(tostring(day))
                        local dayColor = "text"
                        if key == todayKey then
                            dayColor = "accent"
                        elseif day == state.selectedDay then
                            dayColor = "value"
                        end
                        UI:SetTextColor(cell.dayLabel, dayColor)
                    end
                    if cell.metaLabel then
                        if #rows > 0 then
                            cell.metaLabel:SetText(string.format(
                                ns.T("%d reminders", "%d 项提醒"), #rows))
                            UI:SetTextColor(cell.metaLabel, CurrentDayColor(rows))
                        else
                            cell.metaLabel:SetText("")
                        end
                    end
                    cell:SetSelected(key == selectedKey)
                    cell:Show()
                end
            end
        end

        if panel.agendaCalendarMonthLabel then
            panel.agendaCalendarMonthLabel:SetText(string.format("%04d-%02d", year, month))
        end
        if panel.agendaCalendarSelectedLabel then
            panel.agendaCalendarSelectedLabel:SetText(selectedKey)
        end
        if panel.agendaCalendarUndatedLabel then
            if undated > 0 then
                panel.agendaCalendarUndatedLabel:SetText(string.format(
                    ns.T("Undated reminders: %d (see Reminders)", "未定日期提醒：%d（见提醒列表）"),
                    undated))
                panel.agendaCalendarUndatedLabel:Show()
            else
                panel.agendaCalendarUndatedLabel:SetText("")
                panel.agendaCalendarUndatedLabel:Hide()
            end
        end
        local selectedRows = byDay[selectedKey] or {}
        state.selectedRows = selectedRows
        panel.agendaCalendarRows = selectedRows
        panel.agendaCalendarByDay = byDay
        if state.list then
            state.list:SetData(selectedRows)
        end
        if panel.agendaCalendarBar then
            panel.agendaCalendarBar:SetStat(string.format(
                ns.T("%d this month", "本月 %d 项"), monthCount))
        end
    end

    local view = {
        id = "agenda.calendar",
        title = ns.T("Calendar", "日历"),
        keywords = { "calendar", "month", "date", "schedule", "日历", "月历", "日期", "日程" },
        create = function(panel, ctx)
            local UI = ns.UI
            if not UI then
                return
            end
            state.panel = panel
            state.ctx = ctx
            panel.agendaCalendarState = state

            local bar = UI:CreateSectionBar(panel, {
                title = ns.T("Calendar", "日历"),
                stat = "",
                width = 260,
                x = 0,
                y = 0,
            })
            panel.agendaCalendarBar = bar
            panel.agendaCalendarMonthLabel = UI:CreateLabel(panel, {
                kind = "sectionTitle",
                text = "",
                x = 280,
                y = -6,
                width = 180,
                align = "center",
                wrap = false,
            })
            panel.agendaCalendarPrevButton = UI:CreateButton(panel, {
                text = "<",
                width = 28,
                height = 22,
                x = 468,
                y = -4,
                onClick = function()
                    ShiftMonth(-1)
                end,
            })
            panel.agendaCalendarNextButton = UI:CreateButton(panel, {
                text = ">",
                width = 28,
                height = 22,
                x = 500,
                y = -4,
                onClick = function()
                    ShiftMonth(1)
                end,
            })
            panel.agendaCalendarTodayButton = UI:CreateButton(panel, {
                text = ns.T("Today", "今天"),
                width = 64,
                height = 22,
                x = 532,
                y = -4,
                onClick = GoToday,
            })

            local calendarPanel = UI:CreatePanel(panel, {
                variant = "panel",
                width = 660,
                anchor = {
                    { "TOPLEFT", panel, "TOPLEFT", 0, -32 },
                    { "BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 0 },
                },
            })
            panel.agendaCalendarPanel = calendarPanel
            local weekdays = {
                ns.T("Mon", "周一"), ns.T("Tue", "周二"), ns.T("Wed", "周三"),
                ns.T("Thu", "周四"), ns.T("Fri", "周五"), ns.T("Sat", "周六"),
                ns.T("Sun", "周日"),
            }
            for column = 1, 7 do
                UI:CreateLabel(calendarPanel, {
                    kind = "muted",
                    text = weekdays[column],
                    x = 4 + (column - 1) * 94,
                    y = -6,
                    width = 90,
                    align = "center",
                    wrap = false,
                })
            end
            state.cells = {}
            for index = 1, 42 do
                local row = math.floor((index - 1) / 7)
                local column = (index - 1) % 7
                local cell = UI:CreateButton(calendarPanel, {
                    width = 90,
                    height = 64,
                    x = 4 + column * 94,
                    y = -28 - row * 68,
                    text = "",
                    onClick = function()
                        local day = state.cellDays[index]
                        if day then
                            state.selectedDay = day
                            Refresh(panel, UI)
                        end
                    end,
                })
                if cell.label then
                    cell.label:Hide()
                end
                cell.dayLabel = UI:CreateLabel(cell, {
                    kind = "bodyStrong",
                    text = "",
                    x = 6,
                    y = -5,
                    width = 60,
                    align = "left",
                    wrap = false,
                })
                cell.metaLabel = UI:CreateLabel(cell, {
                    kind = "secondary",
                    text = "",
                    x = 6,
                    y = -34,
                    width = 78,
                    align = "left",
                    wrap = false,
                    color = "muted",
                })
                if type(UI.AttachTooltip) == "function" then
                    pcall(UI.AttachTooltip, UI, cell, function()
                        local day = state.cellDays[index]
                        if not day then
                            return nil
                        end
                        local key = DateKey(state.year or 1970, state.month or 1, day)
                        return CalendarTooltipText(state.cellRows[index] or {}, key)
                    end)
                end
                state.cells[index] = cell
            end
            panel.agendaCalendarCells = state.cells

            local right = UI:CreatePanel(panel, {
                variant = "panel",
                width = 264,
                anchor = {
                    { "TOPLEFT", panel, "TOPLEFT", 676, -32 },
                    { "BOTTOMLEFT", panel, "BOTTOMLEFT", 676, 0 },
                },
            })
            panel.agendaCalendarRight = right
            UI:CreateLabel(right, {
                kind = "sectionTitle",
                text = ns.T("Selected day", "选中日期"),
                x = 12,
                y = -10,
                width = 240,
                wrap = false,
            })
            panel.agendaCalendarSelectedLabel = UI:CreateLabel(right, {
                kind = "muted",
                text = "",
                x = 12,
                y = -34,
                width = 240,
                wrap = false,
            })
            panel.agendaCalendarUndatedLabel = UI:CreateLabel(right, {
                kind = "muted",
                text = "",
                x = 12,
                y = -52,
                width = 240,
                wrap = true,
            })

            local listHolder = UI:CreatePanel(right, {
                variant = "transparent",
                plain = true,
                width = 240,
                anchor = {
                    { "TOPLEFT", right, "TOPLEFT", 12, -78 },
                    { "BOTTOMRIGHT", right, "BOTTOMRIGHT", -12, 8 },
                },
            })
            panel.agendaCalendarListHolder = listHolder
            state.list = UI:CreateList(listHolder, {
                name = "agendaCalendarList",
                virtual = true,
                rowHeight = 44,
                rowWidth = 222,
                rightInset = 16,
                overscan = 0,
                emptyWidth = 204,
                emptyX = 4,
                emptyY = -6,
                emptyText = ns.T("No reminders on this day.", "这一天没有提醒。"),
                onSelect = function(entry)
                    if type(entry) == "table" and type(entry.target) == "string"
                        and type(UI.OpenTab) == "function" then
                        pcall(UI.OpenTab, UI, entry.target)
                    end
                end,
                onBind = function(row, entry)
                    if not row.titleLabel then
                        row.titleLabel = UI:CreateLabel(row, {
                            kind = "body",
                            text = "",
                            x = 4,
                            y = -6,
                            width = 214,
                            wrap = false,
                        })
                        row.metaLabel = UI:CreateLabel(row, {
                            kind = "secondary",
                            text = "",
                            x = 4,
                            y = -24,
                            width = 214,
                            wrap = false,
                            color = "muted",
                        })
                    end
                    if entry then
                        row.titleLabel:SetText(tostring(entry.title or "?"))
                        row.metaLabel:SetText(CalendarReminderMeta(entry))
                    else
                        row.titleLabel:SetText("")
                        row.metaLabel:SetText("")
                    end
                end,
            })
            panel.agendaCalendarList = state.list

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
    id = "agenda",
    api = 1,
    title = ns.T("Agenda", "日程提醒"),
    description = ns.T("Review upcoming reminders from mail, auctions, lockouts, Great Vault, concentration and ready quests.",
        "汇总邮件、拍卖、副本锁定、宏伟宝库、专注值与可交付任务等日程提醒。"),
    category = "adventure",
    order = 60,
    keywords = {
        "agenda", "reminder", "reminders", "calendar", "schedule", "due",
        "mail", "auction", "lockout", "vault", "concentration", "quest",
        "日程", "提醒", "日历", "到期", "邮件", "拍卖", "锁定", "宝库", "专注值", "任务",
    },
    requires = {
        { id = "items", min = 1, optional = true },
        { id = "dungeon", min = 1, optional = true },
        { id = "roster", min = 1, optional = true },
        { id = "professions", min = 1, optional = true },
    },
    hasSettings = false,
    views = { BuildAgendaView(), BuildAgendaCalendarView() },
})
