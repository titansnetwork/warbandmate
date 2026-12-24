local addonName, ns = ...

-- Lightweight performance diagnostics ------------------------------------------
-- Always-on threshold checks with rate-limited logging into the runtime error
-- log (`perf:<metric>` labels). No diagnostic data is persisted separately;
-- threshold breaches are stored by ErrorLog in WarbandMateDB.errors and can be
-- inspected with /wbm errors or tools\Get-WarbandMateLog.ps1.

local Diagnostics = {}
ns.Diagnostics = Diagnostics

local DEFAULT_THRESHOLDS = {
    frameMs = 100,
    frameSevereMs = 500,
    frameWorkMs = 5,
    frameWorkWindowMs = 1000,
    frameIgnoreMs = 2000,
    frameGraceSec = 10,
    eventMs = 12,
    timerMs = 12,
    listSetDataMs = 20,
    listNonVirtualEntries = 300,
    collectionSliceMs = 25,
    collectionBuildMs = 15000,
    collectionQueryMs = 30,
    snapshotMs = 50,
    memoryLuaKB = 256 * 1024,
    memoryGrowthKB = 96 * 1024,
    memoryRearmKB = 8 * 1024,
    memoryAddonKB = 64 * 1024,
    memorySampleSec = 5,
    addonMemorySampleTicks = 6,
    cooldownSec = 60,
    maxLogsPerSession = 30,
}
local MAX_PERF_LOG_ENTRIES = 50

local thresholds = {}
for key, value in pairs(DEFAULT_THRESHOLDS) do
    thresholds[key] = value
end
Diagnostics.thresholds = thresholds

local state = {
    startedAt = 0,
    lastLogAt = {},
    suppressed = {},
    loggedCount = 0,
    suppressedGlobal = 0,
    memAccum = 0,
    memTicks = 0,
    memoryBaselineKB = nil,
    memoryOverLimitLogged = false,
    luaKB = 0,
    addonKB = 0,
    lastFrameMs = 0,
    maxFrameMs = 0,
    frameCount = 0,
    slowFrameCount = 0,
    lastEvent = "",
    lastWorkMs = 0,
    lastWorkAt = nil,
    graceUntil = 0,
}

local function SafeNumber(value)
    local ok, number = pcall(tonumber, value)
    if ok and type(number) == "number" and number == number then
        return number
    end
    return nil
end

function Diagnostics:Now()
    if type(debugprofilestop) == "function" then
        local ok, value = pcall(debugprofilestop)
        local number = ok and SafeNumber(value) or nil
        if number then
            return number
        end
    end
    if type(GetTimePreciseSec) == "function" then
        local ok, value = pcall(GetTimePreciseSec)
        local number = ok and SafeNumber(value) or nil
        if number then
            return number * 1000
        end
    end
    if type(time) == "function" then
        return (SafeNumber(time()) or 0) * 1000
    end
    return 0
end

local function WallClockSeconds()
    if type(GetServerTime) == "function" then
        local ok, value = pcall(GetServerTime)
        local number = ok and SafeNumber(value) or nil
        if number and number > 0 then
            return number
        end
    end
    if type(time) == "function" then
        return SafeNumber(time()) or 0
    end
    return 0
end

local function CurrentZone()
    if type(GetZoneText) == "function" then
        local ok, zone = pcall(GetZoneText)
        if ok and type(zone) == "string" then
            return zone
        end
    end
    return "?"
end

local function InCombat()
    if type(InCombatLockdown) == "function" then
        local ok, value = pcall(InCombatLockdown)
        return ok and value and true or false
    end
    return false
end

local function ShortStack()
    if type(debugstack) == "function" then
        local ok, stack = pcall(debugstack, 5, 12, 1)
        if ok and type(stack) == "string" and stack ~= "" then
            return stack
        end
    end
    return ""
end

local function FormatNumber(value, digits)
    value = SafeNumber(value) or 0
    return string.format("%." .. tostring(digits or 1) .. "f", value)
end

local function ShouldLog(metric, key)
    local now = WallClockSeconds()
    if state.startedAt == 0 then
        state.startedAt = now
    end
    if state.loggedCount >= (thresholds.maxLogsPerSession or DEFAULT_THRESHOLDS.maxLogsPerSession) then
        state.suppressedGlobal = state.suppressedGlobal + 1
        return nil, 0
    end
    local id = tostring(metric) .. ":" .. tostring(key or "")
    local cooldown = tonumber(thresholds.cooldownSec) or DEFAULT_THRESHOLDS.cooldownSec
    local last = state.lastLogAt[id]
    if cooldown > 0 and last and (now - last) < cooldown then
        state.suppressed[id] = (state.suppressed[id] or 0) + 1
        return nil, 0
    end
    local suppressed = state.suppressed[id] or 0
    state.suppressed[id] = nil
    if suppressed > 0 then
        state.suppressedGlobal = state.suppressedGlobal + suppressed
    end
    state.lastLogAt[id] = now
    state.loggedCount = state.loggedCount + 1
    return id, suppressed
end

function Diagnostics:Log(metric, key, message)
    if type(metric) ~= "string" or metric == "" then
        return false
    end
    local id, suppressed = ShouldLog(metric, key)
    if not id then
        return false
    end
    local text = tostring(message or "")
    if suppressed and suppressed > 0 then
        text = text .. " suppressed=" .. tostring(suppressed)
    end
    local db = ns.db
    if type(db) ~= "table" then
        return false
    end
    if type(db.perfLog) ~= "table" then
        db.perfLog = {}
    end
    local now = WallClockSeconds()
    local interface
    if type(GetBuildInfo) == "function" then
        local ok, _, _, _, toc = pcall(GetBuildInfo)
        if ok then
            interface = tonumber(toc)
        end
    end
    local entry = {
        label = "perf:" .. metric,
        message = text,
        stack = ShortStack(),
        at = now,
        time = now,
        version = ns.version,
        interface = interface,
        zone = CurrentZone(),
        inCombat = InCombat(),
    }
    table.insert(db.perfLog, 1, entry)
    while #db.perfLog > MAX_PERF_LOG_ENTRIES do
        table.remove(db.perfLog)
    end
    if ns.Debug then
        ns:Debug("perf [" .. metric .. "] " .. text)
    end
    return true
end

-- Event / timer hooks ----------------------------------------------------------

function Diagnostics:AfterEvent(event, owner, elapsedMs)
    elapsedMs = SafeNumber(elapsedMs) or 0
    local eventName = tostring(event or "?")
    local ownerName = tostring(owner or "?")
    state.lastEvent = eventName .. ":" .. ownerName .. " " .. FormatNumber(elapsedMs) .. "ms"
    state.lastWorkMs = elapsedMs
    state.lastWorkAt = self:Now()
    local threshold = tonumber(thresholds.eventMs) or DEFAULT_THRESHOLDS.eventMs
    if elapsedMs >= threshold then
        self:Log("event", eventName .. "|" .. ownerName, string.format(
            "event=%s owner=%s handlerMs=%s threshold=%s",
            eventName, ownerName, FormatNumber(elapsedMs, 2), tostring(threshold)))
    end
end

function Diagnostics:AfterTimer(label, elapsedMs)
    elapsedMs = SafeNumber(elapsedMs) or 0
    state.lastWorkMs = elapsedMs
    state.lastWorkAt = self:Now()
    local labelName = tostring(label or "?")
    local threshold = tonumber(thresholds.timerMs) or DEFAULT_THRESHOLDS.timerMs
    if elapsedMs >= threshold then
        self:Log("timer", labelName, string.format(
            "timer=%s cbMs=%s threshold=%s",
            labelName, FormatNumber(elapsedMs, 2), tostring(threshold)))
    end
end

-- Lists ------------------------------------------------------------------------

function Diagnostics:AfterListSetData(name, entriesCount, virtual, elapsedMs, rowsCount)
    entriesCount = SafeNumber(entriesCount) or 0
    elapsedMs = SafeNumber(elapsedMs) or 0
    rowsCount = SafeNumber(rowsCount) or 0
    local listName = tostring(name or "list")
    local limit = tonumber(thresholds.listNonVirtualEntries) or DEFAULT_THRESHOLDS.listNonVirtualEntries
    local msLimit = tonumber(thresholds.listSetDataMs) or DEFAULT_THRESHOLDS.listSetDataMs
    if not virtual and entriesCount >= limit then
        self:Log("list", "nonvirtual|" .. listName, string.format(
            "list=%s entries=%d virtual=false rows=%d setDataMs=%s thresholdEntries=%s",
            listName, entriesCount, rowsCount, FormatNumber(elapsedMs, 2), tostring(limit)))
    elseif elapsedMs >= msLimit then
        self:Log("list", tostring(virtual) .. "|" .. listName, string.format(
            "list=%s entries=%d virtual=%s rows=%d setDataMs=%s threshold=%s",
            listName, entriesCount, virtual and "true" or "false", rowsCount,
            FormatNumber(elapsedMs, 2), tostring(msLimit)))
    end
end

-- Collection service -----------------------------------------------------------

function Diagnostics:AfterCollectionSlice(kind, elapsedMs, entriesCount)
    elapsedMs = SafeNumber(elapsedMs) or 0
    local threshold = tonumber(thresholds.collectionSliceMs) or DEFAULT_THRESHOLDS.collectionSliceMs
    if elapsedMs >= threshold then
        local kindName = tostring(kind or "build")
        self:Log("collection.slice", kindName, string.format(
            "kind=%s sliceMs=%s threshold=%s entries=%d",
            kindName, FormatNumber(elapsedMs, 1), tostring(threshold), SafeNumber(entriesCount) or 0))
    end
end

function Diagnostics:AfterCollectionBuild(data)
    if type(data) ~= "table" then
        return
    end
    local totalMs = SafeNumber(data.totalMs) or 0
    local maxSliceMs = SafeNumber(data.maxSliceMs) or 0
    local totalLimit = tonumber(thresholds.collectionBuildMs) or DEFAULT_THRESHOLDS.collectionBuildMs
    local sliceLimit = tonumber(thresholds.collectionSliceMs) or DEFAULT_THRESHOLDS.collectionSliceMs
    if totalMs >= totalLimit or maxSliceMs >= sliceLimit then
        local entries = type(data.entries) == "table" and data.entries or {}
        local parts = {}
        for _, kind in ipairs({ "mount", "pet", "toy", "transmog" }) do
            parts[#parts + 1] = string.format("%s:%d", kind, tonumber(entries[kind]) or 0)
        end
        self:Log("collection.build", "build", string.format(
            "totalMs=%s frames=%d maxSliceMs=%s snapshotMs=%s entries=%s thresholds=%s/%s",
            FormatNumber(totalMs, 1), tonumber(data.frames) or 0,
            FormatNumber(maxSliceMs, 1), FormatNumber(data.snapshotMs or 0, 1),
            table.concat(parts, ","), tostring(totalLimit), tostring(sliceLimit)))
    end
end

function Diagnostics:AfterCollectionQuery(elapsedMs, scanned, results, sortKey)
    elapsedMs = SafeNumber(elapsedMs) or 0
    local threshold = tonumber(thresholds.collectionQueryMs) or DEFAULT_THRESHOLDS.collectionQueryMs
    if elapsedMs >= threshold then
        local sortName = tostring(sortKey or "expansion")
        self:Log("collection.query", sortName, string.format(
            "sort=%s queryMs=%s threshold=%s scanned=%d results=%d",
            sortName, FormatNumber(elapsedMs, 1), tostring(threshold),
            SafeNumber(scanned) or 0, SafeNumber(results) or 0))
    end
end

function Diagnostics:AfterSnapshot(elapsedMs, kinds)
    elapsedMs = SafeNumber(elapsedMs) or 0
    local threshold = tonumber(thresholds.snapshotMs) or DEFAULT_THRESHOLDS.snapshotMs
    if elapsedMs >= threshold then
        local kindText = type(kinds) == "table" and table.concat(kinds, ",") or tostring(kinds or "")
        self:Log("snapshot", "snapshot", string.format(
            "snapshotMs=%s threshold=%s kinds=%s",
            FormatNumber(elapsedMs, 1), tostring(threshold), kindText))
    end
end

-- Frame / memory monitors ------------------------------------------------------

function Diagnostics:BeginGracePeriod()
    local grace = tonumber(thresholds.frameGraceSec) or DEFAULT_THRESHOLDS.frameGraceSec
    if grace > 0 then
        state.graceUntil = self:Now() + grace * 1000
    end
end

function Diagnostics:CheckFrame(elapsedMs)
    elapsedMs = SafeNumber(elapsedMs) or 0
    state.lastFrameMs = elapsedMs
    state.frameCount = state.frameCount + 1
    if elapsedMs > state.maxFrameMs then
        state.maxFrameMs = elapsedMs
    end
    local ignore = tonumber(thresholds.frameIgnoreMs) or DEFAULT_THRESHOLDS.frameIgnoreMs
    local threshold = tonumber(thresholds.frameMs) or DEFAULT_THRESHOLDS.frameMs
    if elapsedMs >= ignore then
        -- Loading screen, alt-tab or reload hitch; not a useful addon signal.
        return
    end
    if state.graceUntil > 0 and self:Now() < state.graceUntil then
        return
    end
    if elapsedMs >= threshold then
        state.slowFrameCount = state.slowFrameCount + 1
        local severe = tonumber(thresholds.frameSevereMs) or DEFAULT_THRESHOLDS.frameSevereMs
        local workLimit = tonumber(thresholds.frameWorkMs) or DEFAULT_THRESHOLDS.frameWorkMs
        local workWindow = tonumber(thresholds.frameWorkWindowMs)
            or DEFAULT_THRESHOLDS.frameWorkWindowMs
        local now = self:Now()
        local attributed = state.lastWorkAt ~= nil
            and (now - state.lastWorkAt) <= workWindow
            and state.lastWorkMs >= workLimit
        -- Mid-size client hitches (100-500 ms) with no recent addon handler work
        -- are usually GC/loading/alt-tab noise; log them only when attributable.
        if elapsedMs >= severe or attributed then
            self:Log("frame", "frame", string.format(
                "frameMs=%s threshold=%s lastEvent=%s workMs=%s zone=%s inCombat=%s",
                FormatNumber(elapsedMs, 1), tostring(threshold),
                state.lastEvent ~= "" and state.lastEvent or "-",
                FormatNumber(state.lastWorkMs, 1),
                CurrentZone(), InCombat() and "true" or "false"))
        end
    end
end

function Diagnostics:CheckMemory(luaKB, addonKB, addonParts)
    luaKB = SafeNumber(luaKB)
    addonKB = SafeNumber(addonKB)
    local suffix = type(addonParts) == "string" and addonParts ~= "" and (" addons=" .. addonParts) or ""
    if luaKB then
        state.luaKB = luaKB
        -- Keep a high-water baseline: do NOT lower it on GC dips or the
        -- normal ~50 MB heap sawtooth re-triggers the growth alert every GC.
        if state.memoryBaselineKB == nil then
            state.memoryBaselineKB = luaKB
        end
        local baseline = state.memoryBaselineKB or luaKB
        local delta = luaKB - baseline
        local limit = tonumber(thresholds.memoryLuaKB) or DEFAULT_THRESHOLDS.memoryLuaKB
        local growthLimit = tonumber(thresholds.memoryGrowthKB) or DEFAULT_THRESHOLDS.memoryGrowthKB
        local rearm = tonumber(thresholds.memoryRearmKB) or DEFAULT_THRESHOLDS.memoryRearmKB
        if state.memoryOverLimitLogged and luaKB <= limit - rearm then
            state.memoryOverLimitLogged = false
        end
        local overLimit = luaKB >= limit
        local growthBreach = delta >= growthLimit
        local shouldLog = (overLimit and not state.memoryOverLimitLogged) or growthBreach
        if shouldLog then
            local logged = self:Log("memory", "lua", string.format(
                "luaKB=%s deltaKB=%s baselineKB=%s addonKB=%s thresholdLuaKB=%s thresholdGrowthKB=%s%s",
                FormatNumber(luaKB, 0), FormatNumber(delta, 0),
                FormatNumber(baseline, 0),
                addonKB and FormatNumber(addonKB, 0) or "-",
                tostring(limit), tostring(growthLimit), suffix))
            if logged then
                if overLimit then
                    state.memoryOverLimitLogged = true
                end
                -- Rebase after a growth breach so the same ~50 MB client heap
                -- growth does not re-log every sample/cooldown for the session.
                if growthBreach then
                    state.memoryBaselineKB = luaKB
                end
            end
        end
    end
    if addonKB then
        state.addonKB = addonKB
        local limit = tonumber(thresholds.memoryAddonKB) or DEFAULT_THRESHOLDS.memoryAddonKB
        if addonKB >= limit then
            self:Log("memory", "addon", string.format(
                "addonKB=%s thresholdAddonKB=%s luaKB=%s%s",
                FormatNumber(addonKB, 0), tostring(limit), FormatNumber(state.luaKB, 0), suffix))
        end
    end
end

local function ReadAddonMemoryKB()
    if type(UpdateAddOnMemoryUsage) ~= "function" or type(GetAddOnMemoryUsage) ~= "function" then
        return nil, ""
    end
    pcall(UpdateAddOnMemoryUsage)
    local total
    local parts = {}
    local names = {
        "WarbandMate", "WarbandMate_Inventory", "WarbandMate_Fishing",
        "WarbandMate_Cooking", "WarbandMate_Archaeology", "WarbandMate_Leveling",
        "WarbandMate_Macros", "WarbandMate_Teleport", "WarbandMate_Waypoint",
        "WarbandMate_Dungeon",
    }
    for index = 1, #names do
        local ok, value = pcall(GetAddOnMemoryUsage, names[index])
        local number = ok and SafeNumber(value) or nil
        if number and number > 0 then
            total = (total or 0) + number
            parts[#parts + 1] = string.format("%s:%s", names[index], FormatNumber(number, 0))
        end
    end
    return total, table.concat(parts, ",")
end

function Diagnostics:SampleMemory()
    local luaKB
    if type(collectgarbage) == "function" then
        local ok, value = pcall(collectgarbage, "count")
        luaKB = ok and SafeNumber(value) or nil
    end
    state.memTicks = state.memTicks + 1
    local addonKB, addonParts
    local addonEvery = tonumber(thresholds.addonMemorySampleTicks)
        or DEFAULT_THRESHOLDS.addonMemorySampleTicks
    if addonEvery > 0 and state.memTicks % addonEvery == 0 then
        addonKB, addonParts = ReadAddonMemoryKB()
        state.addonParts = addonParts
    elseif state.addonKB and state.addonKB > 0 then
        addonKB = state.addonKB
        addonParts = state.addonParts
    end
    self:CheckMemory(luaKB, addonKB, addonParts)
end

function Diagnostics:OnUpdate(elapsed)
    elapsed = SafeNumber(elapsed) or 0
    if elapsed > 0 then
        self:CheckFrame(elapsed * 1000)
    else
        return
    end
    state.memAccum = state.memAccum + elapsed
    local interval = tonumber(thresholds.memorySampleSec) or DEFAULT_THRESHOLDS.memorySampleSec
    if interval > 0 and state.memAccum >= interval then
        state.memAccum = 0
        self:SampleMemory()
    end
end

-- Status / reset / commands ----------------------------------------------------

function Diagnostics:Reset()
    state.startedAt = WallClockSeconds()
    state.lastLogAt = {}
    state.suppressed = {}
    state.loggedCount = 0
    state.suppressedGlobal = 0
    state.memAccum = 0
    state.memTicks = 0
    state.memoryBaselineKB = nil
    state.memoryOverLimitLogged = false
    state.luaKB = 0
    state.addonKB = 0
    state.lastFrameMs = 0
    state.maxFrameMs = 0
    state.frameCount = 0
    state.slowFrameCount = 0
    state.lastEvent = ""
    state.lastWorkMs = 0
    state.lastWorkAt = nil
    state.graceUntil = 0
    state.addonParts = nil
end

function Diagnostics:ClearLog()
    local db = ns.db
    if type(db) == "table" then
        db.perfLog = {}
    end
end

function Diagnostics:GetLogText()
    local db = ns.db
    local entries = db and db.perfLog or {}
    if #entries == 0 then
        return ns.T("No performance diagnostics recorded.", "尚未记录性能诊断日志。")
    end
    local lines = {}
    for index, entry in ipairs(entries) do
        lines[#lines + 1] = string.format("#%d [%s] %s", index,
            tostring(entry.label or "perf:?"), tostring(entry.message or ""))
        if entry.stack and entry.stack ~= "" then
            lines[#lines + 1] = tostring(entry.stack)
        end
    end
    return table.concat(lines, "\n")
end

function Diagnostics:GetStatus()
    local suppressedTotal = state.suppressedGlobal
    for _, count in pairs(state.suppressed) do
        suppressedTotal = suppressedTotal + count
    end
    return {
        thresholds = thresholds,
        logged = state.loggedCount,
        suppressed = suppressedTotal,
        luaKB = state.luaKB,
        addonKB = state.addonKB,
        maxFrameMs = state.maxFrameMs,
        slowFrames = state.slowFrameCount,
        frames = state.frameCount,
        lastEvent = state.lastEvent,
    }
end

local function PrintStatus()
    local status = Diagnostics:GetStatus()
    local t = status.thresholds
    ns:Print(string.format(
        "Perf | logged %d suppressed %d | frame max %.1fms slow %d/%d | lua %.0fKB addon %.0fKB | thresholds frame=%s event=%s timer=%s list=%s slice=%s build=%s query=%s snapshot=%s mem=%sKW growth=%sKB",
        status.logged, status.suppressed, status.maxFrameMs, status.slowFrames, status.frames,
        status.luaKB, status.addonKB,
        tostring(t.frameMs), tostring(t.eventMs), tostring(t.timerMs),
        tostring(t.listSetDataMs), tostring(t.collectionSliceMs), tostring(t.collectionBuildMs),
        tostring(t.collectionQueryMs), tostring(t.snapshotMs), tostring(t.memoryLuaKB),
        tostring(t.memoryGrowthKB)))
    if status.lastEvent ~= "" then
        ns:Print("Perf last event: " .. status.lastEvent)
    end
end

local function HandlePerfCommand(rest)
    local sub = tostring(rest or ""):lower():match("^%s*(%S*)")
    if sub == "reset" then
        Diagnostics:Reset()
        ns:Print(ns.T("Performance diagnostics counters reset.", "性能诊断计数器已重置。"))
    elseif sub == "log" then
        if ns.UI and ns.UI.ShowViewerWindow then
            ns.UI:ShowViewerWindow(ns.T("Performance Diagnostics", "性能诊断日志"), Diagnostics:GetLogText())
        else
            ns:Print(Diagnostics:GetLogText())
        end
    elseif sub == "clear" then
        Diagnostics:ClearLog()
        ns:Print(ns.T("Performance diagnostics log cleared.", "性能诊断日志已清除。"))
    else
        PrintStatus()
    end
end

-- Hook the existing host event frame OnUpdate (no extra frame allocation).
if ns.frame and type(ns.frame.SetScript) == "function" then
    ns.frame:SetScript("OnUpdate", function(_, elapsed)
        Diagnostics:OnUpdate(elapsed)
    end)
end

if ns.Runtime and type(ns.Runtime.RegisterEvent) == "function" then
    local function GraceHandler()
        Diagnostics:BeginGracePeriod()
    end
    ns.Runtime:RegisterEvent("PLAYER_LOGIN", GraceHandler, "diagnostics")
    ns.Runtime:RegisterEvent("PLAYER_ENTERING_WORLD", GraceHandler, "diagnostics")
end

if ns.Runtime and type(ns.Runtime.RegisterCommand) == "function" then
    ns.Runtime:RegisterCommand("perf", {
        usage = "/wbm perf [status|reset|log|clear]",
        help = ns.T("Show, reset, view or clear runtime performance diagnostics.",
            "查看、重置、浏览或清除运行时性能诊断。"),
        run = HandlePerfCommand,
    })
end

local API = {
    Now = function() return Diagnostics:Now() end,
    AfterEvent = function(event, owner, elapsedMs) return Diagnostics:AfterEvent(event, owner, elapsedMs) end,
    AfterTimer = function(label, elapsedMs) return Diagnostics:AfterTimer(label, elapsedMs) end,
    AfterListSetData = function(name, entries, virtual, elapsedMs, rows)
        return Diagnostics:AfterListSetData(name, entries, virtual, elapsedMs, rows)
    end,
    AfterCollectionSlice = function(kind, elapsedMs, entries)
        return Diagnostics:AfterCollectionSlice(kind, elapsedMs, entries)
    end,
    AfterCollectionBuild = function(data) return Diagnostics:AfterCollectionBuild(data) end,
    AfterCollectionQuery = function(elapsedMs, scanned, results, sortKey)
        return Diagnostics:AfterCollectionQuery(elapsedMs, scanned, results, sortKey)
    end,
    AfterSnapshot = function(elapsedMs, kinds) return Diagnostics:AfterSnapshot(elapsedMs, kinds) end,
    CheckFrame = function(elapsedMs) return Diagnostics:CheckFrame(elapsedMs) end,
    CheckMemory = function(luaKB, addonKB) return Diagnostics:CheckMemory(luaKB, addonKB) end,
    SampleMemory = function() return Diagnostics:SampleMemory() end,
    Reset = function() return Diagnostics:Reset() end,
    GetStatus = function() return Diagnostics:GetStatus() end,
    Log = function(metric, key, message) return Diagnostics:Log(metric, key, message) end,
}

if ns.Services then
    ns.Services:Register("diagnostics", 1, API)
end
if ns.API and type(ns.API.RegisterService) == "function" then
    pcall(ns.API.RegisterService, ns.API, "diagnostics", 1, API)
end
