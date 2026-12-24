local addonName, ns = ...

local API = _G.WarbandMateAPI
if not API then
    return
end

local Achievements = {}
ns.Achievements = Achievements

local MAX_CATEGORIES = 200
local MAX_CATEGORY_ACHIEVEMENTS = 3000
local ACHIEVEMENT_SCAN_CHUNK = 25
local SCAN_THROTTLE = 60

local scanRuntime = nil
local scanToken = 0
local lastScanAt = {}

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

local function GetNow()
    if type(time) == "function" then
        local ok, value = pcall(time)
        if ok then
            return math.floor(ReadNumber(value) or 0)
        end
    end
    return 0
end

local function EnsureDB()
    local db = ns.db
    if type(db) ~= "table" then
        return nil
    end
    if type(db.achievements) ~= "table" then
        db.achievements = {}
    end
    local store = db.achievements
    if type(store.categories) ~= "table" then
        store.categories = {}
    end
    if type(store.characters) ~= "table" then
        store.characters = {}
    end
    return store
end

local function GetCurrentCharacterKey()
    if API and type(API.GetCurrentCharacterKey) == "function" then
        local ok, key = pcall(API.GetCurrentCharacterKey, API)
        if ok and type(key) == "string" and key ~= "" then
            return key
        end
    end
    return nil
end

local function GetCharacterName(key)
    local db = ns.db
    local char = type(db) == "table" and type(db.characters) == "table"
        and db.characters[key] or nil
    local name = type(char) == "table" and ReadText(char.name) or nil
    if name then
        return name
    end
    if type(key) == "string" then
        return key:match("^([^%-]+)") or key
    end
    return tostring(key or "?")
end

local function NotifyRefresh()
    if API and type(API.RequestRefresh) == "function" then
        pcall(API.RequestRefresh, API)
    end
end

local function ReadCategoryList()
    local getList = rawget(_G, "GetCategoryList")
    if type(getList) ~= "function" then
        return {}
    end
    local ok, raw = pcall(getList)
    if not ok or type(raw) ~= "table" then
        return {}
    end
    local seen = {}
    local list = {}
    for _, rawID in ipairs(raw) do
        local id = ReadNumber(rawID)
        if id and id > 0 then
            id = math.floor(id)
            if not seen[id] then
                seen[id] = true
                list[#list + 1] = id
                if #list >= MAX_CATEGORIES then
                    break
                end
            end
        end
    end
    table.sort(list)
    return list
end

local function ReadCategoryInfo(catID)
    local getInfo = rawget(_G, "GetCategoryInfo")
    if type(getInfo) ~= "function" then
        return { parent = -1 }
    end
    local ok, title, parentCategoryID = pcall(getInfo, catID)
    if not ok then
        return { parent = -1 }
    end
    local parent = ReadNumber(parentCategoryID)
    return {
        name = ReadText(title),
        parent = parent and math.floor(parent) or -1,
    }
end

local function QueryCategoryTotal(catID)
    local fn = rawget(_G, "GetCategoryNumAchievements")
    if type(fn) ~= "function" then
        return 0
    end
    local ok, total = pcall(fn, catID, true)
    total = ok and ReadNumber(total) or nil
    if not total or total <= 0 then
        ok, total = pcall(fn, catID)
        total = ok and ReadNumber(total) or nil
    end
    if not total or total <= 0 then
        return 0
    end
    return math.min(math.floor(total), MAX_CATEGORY_ACHIEVEMENTS)
end

local function ScanAchievement(catID, index)
    local getInfo = rawget(_G, "GetAchievementInfo")
    if type(getInfo) ~= "function" then
        return nil
    end
    local results = { pcall(getInfo, catID, index) }
    if not results[1] then
        return nil
    end
    local id = ReadNumber(results[2])
    if not id or id <= 0 then
        return nil
    end
    local flags = ReadNumber(results[10]) or 0
    local isGuild = ReadBoolean(results[13]) == true
    if isGuild then
        return nil
    end
    if flags > 0 and math.floor(flags / 0x4000) % 2 == 1 then
        return nil
    end
    if ReadBoolean(results[16]) == true then
        return nil
    end
    local points = ReadNumber(results[4]) or 0
    if points < 0 then
        points = 0
    end
    return {
        id = math.floor(id),
        points = math.floor(points),
        earned = ReadBoolean(results[14]) == true,
    }
end

local function PeekDB()
    local db = ns.db
    if type(db) ~= "table" or type(db.achievements) ~= "table" then
        return nil
    end
    return db.achievements
end

local function StoreCategory(store, scan, current)
    local stats = current.stats
    if not stats or stats.total <= 0 then
        return
    end
    store.categories[current.catID] = {
        id = current.catID,
        name = current.def.name,
        parent = current.def.parent,
        total = stats.total,
        totalPoints = stats.totalPoints,
    }
    scan.categories[current.catID] = {
        completed = stats.completed,
        points = stats.earnedPoints,
    }
    scan.points = (scan.points or 0) + stats.earnedPoints
end

local function FinishScan(store, scan)
    local char = store.characters[scan.key]
    if type(char) ~= "table" then
        char = { categories = {} }
        store.characters[scan.key] = char
    end
    char.categories = scan.categories or {}
    for catID in pairs(store.categories) do
        if char.categories[catID] == nil and scan.categoryIDs[catID] ~= true then
            store.categories[catID] = nil
        end
    end
    char.name = scan.charName
    char.updatedAt = scan.now
    char.points = math.floor(scan.points or 0)
    local getPoints = rawget(_G, "GetTotalAchievementPoints")
    if type(getPoints) == "function" then
        local ok, value = pcall(getPoints)
        local points = ok and ReadNumber(value) or nil
        if points and points >= 0 then
            char.accountPoints = math.floor(points)
        end
    end
    if scanRuntime == scan then
        scanRuntime = nil
    end
    lastScanAt[scan.key] = scan.now
    NotifyRefresh()
end

local function ProcessScan(scan, budget)
    if scanRuntime ~= scan then
        return true
    end
    local store = EnsureDB()
    if not store then
        if scanRuntime == scan then
            scanRuntime = nil
        end
        return true
    end
    local processed = 0
    while scan.catIndex <= #scan.catIDs and processed < budget do
        local current = scan.current
        if not current then
            local catID = scan.catIDs[scan.catIndex]
            local def = ReadCategoryInfo(catID)
            local limit = QueryCategoryTotal(catID)
            current = {
                catID = catID,
                def = def,
                limit = limit,
                index = 0,
                stats = {
                    total = 0,
                    completed = 0,
                    earnedPoints = 0,
                    totalPoints = 0,
                },
            }
            scan.current = current
            if limit <= 0 then
                scan.current = nil
                scan.catIndex = scan.catIndex + 1
            end
        else
            while current.index < current.limit and processed < budget do
                current.index = current.index + 1
                local achievement = ScanAchievement(current.catID, current.index)
                if achievement then
                    current.stats.total = current.stats.total + 1
                    current.stats.totalPoints = current.stats.totalPoints + achievement.points
                    if achievement.earned then
                        current.stats.completed = current.stats.completed + 1
                        current.stats.earnedPoints = current.stats.earnedPoints + achievement.points
                    end
                end
                processed = processed + 1
            end
            if current.index >= current.limit then
                StoreCategory(store, scan, current)
                scan.current = nil
                scan.catIndex = scan.catIndex + 1
            end
        end
    end
    if scan.catIndex > #scan.catIDs then
        FinishScan(store, scan)
        return true
    end
    return false
end

function Achievements:ScanCurrentCharacter(opts)
    opts = type(opts) == "table" and opts or {}
    local store = EnsureDB()
    if not store then
        return false
    end
    local key = GetCurrentCharacterKey()
    if not key then
        return false
    end
    local now = GetNow()
    local sync = opts.immediate == true or opts.sync == true
    if not sync and not opts.force then
        local last = lastScanAt[key]
        if last and now > 0 and last > 0 and now >= last and now - last < SCAN_THROTTLE then
            return false
        end
        if scanRuntime and scanRuntime.key == key then
            return false
        end
    end
    scanToken = scanToken + 1
    local categoryIDs = ReadCategoryList()
    if #categoryIDs == 0 then
        return false
    end
    local categorySet = {}
    for _, catID in ipairs(categoryIDs) do
        categorySet[catID] = true
    end
    local scan = {
        token = scanToken,
        key = key,
        charName = GetCharacterName(key),
        catIDs = categoryIDs,
        categoryIDs = categorySet,
        categories = {},
        catIndex = 1,
        current = nil,
        points = 0,
        now = now,
    }
    scanRuntime = scan
    local timer = rawget(_G, "C_Timer")
    if sync or type(timer) ~= "table" or type(timer.After) ~= "function" then
        ProcessScan(scan, math.huge)
        return true
    end
    local function Step()
        if scanRuntime ~= scan then
            return
        end
        local done = ProcessScan(scan, ACHIEVEMENT_SCAN_CHUNK)
        if not done and scanRuntime == scan then
            local ok = pcall(timer.After, 0, Step)
            if not ok then
                ProcessScan(scan, math.huge)
            end
        end
    end
    local ok = pcall(timer.After, 0, Step)
    if not ok then
        ProcessScan(scan, math.huge)
    end
    return true
end

function Achievements:GetCategories()
    local store = PeekDB()
    return store and ns.CopyTable(store.categories or {}) or {}
end

function Achievements:GetCharacters()
    local store = PeekDB()
    return store and ns.CopyTable(store.characters or {}) or {}
end

function Achievements:GetCharacter(key)
    local store = PeekDB()
    if not store or type(key) ~= "string" or type(store.characters[key]) ~= "table" then
        return nil
    end
    return ns.CopyTable(store.characters[key])
end

API:RegisterService("achievements", 1, Achievements)

-- View helpers ---------------------------------------------------------------

local function GetRosterService()
    if type(ns.RosterService) == "table" then
        return ns.RosterService
    end
    if type(API.GetService) == "function" then
        local ok, service = pcall(API.GetService, API, "roster")
        if ok and type(service) == "table" then
            return service
        end
    end
    return nil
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

local function CharKeyOf(entry)
    return entry and (entry.key or entry.name or entry.charKey) or nil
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

local function NormalizeSearch(value)
    if type(value) ~= "string" then
        return ""
    end
    return string.lower(value)
end

local function FormatSnapshotTime(timestamp)
    timestamp = tonumber(timestamp) or 0
    if timestamp <= 0 then
        return ns.T("Never", "从未")
    end
    if type(date) == "function" then
        local ok, text = pcall(date, "%Y-%m-%d %H:%M", timestamp)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    return tostring(math.floor(timestamp))
end

local function BuildAchievementsView()
    local state = {
        panel = nil,
        ctx = nil,
        search = "",
        onlyProgress = false,
        sortColumn = "name",
        sortAscending = true,
        charEntries = {},
        rows = {},
        hiddenColumns = {},
        columns = {},
        table = nil,
    }

    local function RowMatches(row)
        if state.onlyProgress and not row.hasProgress then
            return false
        end
        if state.search ~= "" then
            local haystack = string.lower(tostring(row.name or ""))
                .. " " .. tostring(row.categoryID or "")
            if not haystack:find(string.lower(state.search), 1, true) then
                return false
            end
        end
        return true
    end

    local function CompareRows(a, b)
        local columnKey = state.sortColumn or "name"
        local va, vb
        local charKey = columnKey:match("^char:(.+)$")
        if charKey then
            local sa = type(a.cats) == "table" and a.cats[charKey] or nil
            local sb = type(b.cats) == "table" and b.cats[charKey] or nil
            va = sa and tonumber(sa.completed) or -1
            vb = sb and tonumber(sb.completed) or -1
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
        return tostring(a.categoryID or "") < tostring(b.categoryID or "")
    end

    local Refresh

    local function SortByColumn(panel, columnKey)
        if columnKey ~= "name" and not tostring(columnKey):match("^char:.+$") then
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

    local function BuildColumns(entries, panel, UI)
        local dir = state.sortAscending and "asc" or "desc"
        local columns = {
            {
                key = "name",
                title = ns.T("Category", "分类"),
                label = ns.T("Category", "分类"),
                width = 240,
                minWidth = 180,
                maxWidth = 360,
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
                aggregateTitle = ns.T("Category", "分类"),
                aggregateDescription = ns.T("Number of achievement categories after filters.",
                    "当前筛选后的成就分类数量。"),
                tooltip = function()
                    return {
                        title = ns.T("Category", "分类"),
                        description = ns.T("Achievement categories. Click to sort by category name.",
                            "成就分类。点击按分类名称排序。"),
                        width = 260,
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
            columns[#columns + 1] = {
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
                aggregate = "sum",
                aggregateValue = function(row)
                    local snap = row and type(row.cats) == "table" and row.cats[charKey] or nil
                    if type(snap) == "table" then
                        return tonumber(snap.completed) or 0
                    end
                    return nil
                end,
                aggregateFormat = function(value)
                    return tostring(math.floor(tonumber(value) or 0))
                end,
                aggregateTitle = charName,
                aggregateDescription = string.format(ns.T(
                    "Total completed achievements recorded for %s.",
                    "已记录 %s 的已完成成就总数。"), charName),
                tooltip = function()
                    local info = ClassInfo(charRef.classToken,
                        charRef.raw and charRef.raw.classID or nil)
                    local lines = {
                        string.format(ns.T("Level %d · %s",
                            "等级 %d · %s"),
                            tonumber(charRef.level) or 0,
                            info and info.name or ClassLabel(charRef.classToken,
                                charRef.raw and charRef.raw.classID or nil)),
                    }
                    local snapshot = Achievements:GetCharacter(charKey)
                    if type(snapshot) == "table" then
                        lines[#lines + 1] = string.format(ns.T(
                            "Recorded points: %d · Account points: %d · Updated: %s",
                            "已记录点数：%d · 账号点数：%d · 更新时间：%s"),
                            tonumber(snapshot.points) or 0,
                            tonumber(snapshot.accountPoints) or tonumber(snapshot.points) or 0,
                            FormatSnapshotTime(snapshot.updatedAt))
                    else
                        lines[#lines + 1] = ns.T("No achievement snapshot recorded yet.",
                            "尚未记录该角色的成就快照。")
                    end
                    lines[#lines + 1] = ns.T("Click to sort categories by this character's completed achievements.",
                        "点击按该角色已完成成就数量排序分类。")
                    return {
                        title = realm ~= "" and (charName .. " · " .. realm) or charName,
                        description = table.concat(lines, "\n"),
                        width = 340,
                    }
                end,
            }
        end
        return columns
    end

    local function BuildCell(row, column)
        if column.key == "name" then
            local total = tonumber(row.total) or 0
            local suffix = total > 0
                and string.format(ns.T(" (%d achievements)", "（%d 项成就）"), total)
                or ""
            return {
                text = tostring(row.name or ("#" .. tostring(row.categoryID or ""))) .. suffix,
                color = "value",
                kind = "body",
            }
        end
        local snap = column.charKey and type(row.cats) == "table"
            and row.cats[column.charKey] or nil
        if type(snap) ~= "table" then
            return { text = "·", color = "muted" }
        end
        local completed = math.max(0, math.floor(tonumber(snap.completed) or 0))
        local total = math.max(0, math.floor(tonumber(row.total) or 0))
        if total <= 0 then
            return { text = tostring(completed), color = completed > 0 and "accent" or "muted" }
        end
        local color = completed >= total and "good" or (completed > 0 and "accent" or "muted")
        return {
            text = string.format("%d/%d", completed, total),
            color = color,
        }
    end

    local function BuildFilterGroups(panel, UI)
        return {
            {
                key = "progress",
                title = ns.T("Progress", "进度"),
                mode = "toggle",
                options = function()
                    return {
                        { value = "only", text = ns.T("Only categories with progress",
                            "仅显示已有进度的分类") },
                    }
                end,
                getValue = function()
                    return state.onlyProgress and "only" or ""
                end,
                onSelect = function(value)
                    state.onlyProgress = value == "only"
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
        local store = Achievements
        local categoryDefs = store:GetCategories()
        local snapshots = store:GetCharacters()
        local allRows = {}
        local rowKeys = {}
        for rawID, def in pairs(categoryDefs) do
            local catID = tonumber(rawID) or rawID
            if catID ~= nil and not rowKeys[catID] then
                rowKeys[catID] = true
                allRows[#allRows + 1] = {
                    type = "category",
                    key = "category:" .. tostring(catID),
                    categoryID = catID,
                    name = type(def) == "table" and def.name or nil,
                    total = type(def) == "table" and tonumber(def.total) or 0,
                    totalPoints = type(def) == "table" and tonumber(def.totalPoints) or 0,
                    cats = {},
                    hasProgress = false,
                }
            end
        end
        for _, entry in ipairs(entries) do
            local charKey = CharKeyOf(entry)
            local snapshot = charKey and snapshots[charKey] or nil
            if type(snapshot) == "table" and type(snapshot.categories) == "table" then
                for rawID, cat in pairs(snapshot.categories) do
                    local catID = tonumber(rawID) or rawID
                    if catID ~= nil then
                        local row = nil
                        for _, candidate in ipairs(allRows) do
                            if candidate.categoryID == catID then
                                row = candidate
                                break
                            end
                        end
                        if not row and not rowKeys[catID] then
                            rowKeys[catID] = true
                            row = {
                                type = "category",
                                key = "category:" .. tostring(catID),
                                categoryID = catID,
                                name = nil,
                                total = tonumber(cat.total) or 0,
                                totalPoints = 0,
                                cats = {},
                                hasProgress = false,
                            }
                            allRows[#allRows + 1] = row
                        end
                        if row and charKey and type(cat) == "table" then
                            row.cats[charKey] = {
                                completed = tonumber(cat.completed) or 0,
                                points = tonumber(cat.points) or 0,
                            }
                            if (tonumber(cat.completed) or 0) > 0 then
                                row.hasProgress = true
                            end
                        end
                    end
                end
            end
        end
        for _, row in ipairs(allRows) do
            if not row.name or row.name == "" then
                row.name = string.format(ns.T("Category #%d", "分类 #%d"),
                    tonumber(row.categoryID) or 0)
            end
            if not row.total or row.total <= 0 then
                local def = categoryDefs[row.categoryID] or categoryDefs[tostring(row.categoryID)]
                if type(def) == "table" then
                    row.total = tonumber(def.total) or 0
                    row.totalPoints = tonumber(def.totalPoints) or row.totalPoints or 0
                    if def.name and def.name ~= "" then
                        row.name = def.name
                    end
                end
            end
        end
        local filtered = {}
        for _, row in ipairs(allRows) do
            if RowMatches(row) then
                filtered[#filtered + 1] = row
            end
        end
        table.sort(filtered, CompareRows)
        state.rows = filtered

        local validSort = state.sortColumn == "name"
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

        local columns = BuildColumns(entries, panel, UI)
        state.columns = columns
        panel.achievementRows = filtered
        panel.achievementColumns = columns
        panel.achievementCharacters = entries
        if panel.achievementBar then
            panel.achievementBar:SetStat("")
        end
        if state.table then
            state.table:Update(columns, filtered, filtered)
        end
    end

    local view = {
        id = "achievements.matrix",
        title = ns.T("Achievement Matrix", "成就矩阵"),
        keywords = { "achievement", "achievements", "progress", "matrix", "points", "成就", "进度", "矩阵", "点数" },
        create = function(panel, ctx)
            local UI = ns.UI
            if not UI then
                return
            end
            state.panel = panel
            state.ctx = ctx
            panel.achievementState = state

            local bar = UI:CreateSectionBar(panel, {
                title = ns.T("Achievement Matrix", "成就矩阵"),
                stat = "",
                width = 260,
                x = 0,
                y = 0,
            })
            panel.achievementBar = bar

            state.table = UI:CreateDataTable(panel, {
                name = "achievementMatrixGrid",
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
                    "No achievement data matches these filters. Log in on characters to record achievement snapshots.",
                    "没有符合筛选条件的成就数据。请逐个登录角色以记录成就快照。"),
                search = {
                    width = 190,
                    placeholder = ns.T("Search category", "搜索分类"),
                    value = state.search,
                    onChange = function(value)
                        state.search = NormalizeSearch(value)
                        Refresh(panel, UI)
                    end,
                },
                filters = function()
                    return BuildFilterGroups(panel, UI)
                end,
                onRefresh = function()
                    local service = ns.Achievements
                    if service and type(service.ScanCurrentCharacter) == "function" then
                        pcall(service.ScanCurrentCharacter, service, { force = true })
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
                        string.format(ns.T(
                            "Total %d achievements · %d available points",
                            "共 %d 项成就 · 可获 %d 点"),
                            tonumber(row.total) or 0,
                            tonumber(row.totalPoints) or 0),
                    }
                    for _, entry in ipairs(state.charEntries) do
                        local charKey = CharKeyOf(entry)
                        local charName = tostring(entry.name or charKey or "?")
                        local snap = charKey and row.cats[charKey] or nil
                        if type(snap) == "table" then
                            lines[#lines + 1] = string.format(ns.T(
                                "%s: %d/%d (%d points)",
                                "%s：%d/%d（%d 点）"),
                                charName, tonumber(snap.completed) or 0,
                                tonumber(row.total) or 0, tonumber(snap.points) or 0)
                        else
                            lines[#lines + 1] = string.format("%s: ·", charName)
                        end
                    end
                    return {
                        title = tostring(row.name or "?"),
                        description = table.concat(lines, "\n"),
                        width = 340,
                    }
                end,
            })
            panel.achievementGrid = state.table
            panel.achievementTable = state.table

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

-- Module lifecycle ----------------------------------------------------------

local achievementTokens = {}
local achievementRegistered = {}
local achievementActive = false
local achievementRefreshScheduled = false

local function RunAchievementScan(delay, force)
    local function run()
        if not achievementActive then
            return
        end
        local service = ns.Achievements
        if service and type(service.ScanCurrentCharacter) == "function" then
            pcall(service.ScanCurrentCharacter, service, force and { force = true } or nil)
        end
        local ui = ns.UI
        if ui and type(ui.RequestRefresh) == "function" then
            pcall(ui.RequestRefresh, ui)
        end
    end
    if delay and delay > 0 and type(C_Timer) == "table"
        and type(C_Timer.After) == "function" then
        C_Timer.After(delay, run)
    else
        run()
    end
end

local function AchievementEvent(event)
    if not achievementActive or event ~= "ACHIEVEMENT_EARNED" then
        return
    end
    if achievementRefreshScheduled then
        return
    end
    achievementRefreshScheduled = true
    local function run()
        achievementRefreshScheduled = false
        RunAchievementScan(0, true)
    end
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(2.0, run)
    else
        run()
    end
end

local function RegisterAchievementEvents()
    if type(API.RegisterEvent) ~= "function" then
        return
    end
    local events = { "ACHIEVEMENT_EARNED" }
    for _, event in ipairs(events) do
        if not achievementRegistered[event] then
            local ok, token = pcall(API.RegisterEvent, API, event, AchievementEvent)
            if ok and token then
                achievementRegistered[event] = token
                achievementTokens[#achievementTokens + 1] = token
            end
        end
    end
end

local function UnregisterAchievementEvents()
    if type(API.UnregisterEvent) == "function" then
        for _, token in ipairs(achievementTokens) do
            pcall(API.UnregisterEvent, API, token)
        end
    end
    achievementTokens = {}
    achievementRegistered = {}
end

API:DefineModule({
    id = "achievements",
    api = 1,
    title = ns.T("Achievements", "成就"),
    description = ns.T(
        "Track achievement category completion and earned points across your warband with sharded snapshots.",
        "通过分片扫描记录角色成就分类完成度与已获点数，并在战团矩阵中对比。"),
    category = "character",
    group = "warband",
    order = 35,
    keywords = {
        "achievement", "achievements", "points", "category", "categories",
        "completion", "matrix", "warband",
        "成就", "点数", "分类", "完成度", "矩阵", "战团",
    },
    requires = {
        { id = "roster", min = 1, optional = true },
    },
    hasSettings = false,
    views = { BuildAchievementsView() },
    OnEnable = function()
        achievementActive = true
        RegisterAchievementEvents()
        RunAchievementScan(1.2, false)
    end,
    OnDisable = function()
        achievementActive = false
        achievementRefreshScheduled = false
        UnregisterAchievementEvents()
    end,
})
