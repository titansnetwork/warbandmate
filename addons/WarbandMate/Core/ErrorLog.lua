local addonName, ns = ...

local ErrorLog = {}
ns.ErrorLog = ErrorLog

local MAX_ENTRIES = 50
local notified = {}

local function Now()
    return time and time() or 0
end

local function ZoneName()
    if GetZoneText then
        local ok, zone = pcall(GetZoneText)
        if ok then
            return tostring(zone or "?")
        end
    end
    return "?"
end

function ErrorLog:Add(label, message, stack)
    label = tostring(label or "error")
    message = tostring(message or "")
    local db = ns.db
    if type(db) ~= "table" then
        if not self.pending then
            self.pending = {}
        end
        self.pending[#self.pending + 1] = { label = label, message = message, stack = stack, at = Now() }
        return
    end
    if type(db.errors) ~= "table" then
        db.errors = {}
    end
    local interface, inCombat = nil, false
    if type(GetBuildInfo) == "function" then
        local ok, _, _, _, toc = pcall(GetBuildInfo)
        if ok then
            interface = tonumber(toc)
        end
    end
    if type(InCombatLockdown) == "function" then
        local ok, value = pcall(InCombatLockdown)
        inCombat = ok and value and true or false
    end
    local now = Now()
    local entry = {
        label = label,
        message = message,
        stack = stack or "",
        at = now,
        time = now,
        version = ns.version,
        interface = interface,
        zone = ZoneName(),
        inCombat = inCombat,
    }
    table.insert(db.errors, 1, entry)
    while #db.errors > MAX_ENTRIES do
        table.remove(db.errors)
    end
    ns:Debug("error [" .. label .. "] " .. message)
    if not notified[label] then
        notified[label] = true
        local settings = ns:GetSettings()
        if settings and settings.debug then
            ns:Print("|cffff5555[" .. label .. "] " .. message .. "|r")
        end
    end
end

function ErrorLog:FlushPending()
    local pending = self.pending
    self.pending = nil
    if pending then
        for _, entry in ipairs(pending) do
            self:Add(entry.label, entry.message, entry.stack)
        end
    end
end

function ErrorLog:Clear()
    if ns.db then
        ns.db.errors = {}
    end
end

function ErrorLog:GetText()
    local db = ns.db
    local errors = db and db.errors or {}
    if #errors == 0 then
        return ns.T("No errors recorded.", "没有记录到错误。")
    end
    local lines = {}
    for index, entry in ipairs(errors) do
        lines[#lines + 1] = string.format("#%d  [%s]  %s  %s", index,
            tostring(entry.version or "?"),
            tostring(entry.label or "?"),
            tostring(entry.message or ""))
        if entry.stack and entry.stack ~= "" then
            lines[#lines + 1] = tostring(entry.stack)
        end
    end
    return table.concat(lines, "\n")
end

function ErrorLog:Copy()
    return ns.API:CopyText(self:GetText())
end

function ErrorLog:ShowWindow()
    if ns.UI and ns.UI.ShowViewerWindow then
        return ns.UI:ShowViewerWindow(ns.T("WarbandMate Errors", "WarbandMate 错误日志"), self:GetText())
    end
    ns:Print(self:GetText())
    return true
end
