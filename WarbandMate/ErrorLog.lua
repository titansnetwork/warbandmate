local addonName, ns = ...
local L = ns.L

local ErrorLog = {}
ns.ErrorLog = ErrorLog

ErrorLog.MAX_ENTRIES = 50
ErrorLog.pending = {}
ErrorLog.notified = {}

local function GetInterface()
    local _, _, _, interface = GetBuildInfo()
    return interface
end

function ErrorLog:GetStore()
    if ns.db then
        ns.db.errors = ns.db.errors or {}
        return ns.db.errors
    end
    return self.pending
end

function ErrorLog:Trim(store)
    while #store > self.MAX_ENTRIES do
        table.remove(store)
    end
end

function ErrorLog:Add(label, message, stack)
    if not message or message == "" then
        return
    end

    local store = self:GetStore()
    local record = {
        time = time(),
        label = tostring(label or "?"),
        message = tostring(message):sub(1, 1200),
        stack = tostring(stack or ""):sub(1, 4000),
        version = ns.version,
        interface = GetInterface(),
        zone = GetZoneText and GetZoneText() or "",
        inCombat = InCombatLockdown and InCombatLockdown() and true or false,
    }

    table.insert(store, 1, record)
    self:Trim(store)
    self:Notify(record)
end

-- Settings page failures depend on the client build and are expected on some
-- versions; they belong in the log, not in the chat frame.
local SILENT_PREFIXES = { "settings:", "tab:", "refresh:", "plugin:register:" }

local function IsSilentLabel(label)
    label = tostring(label or "")
    for _, prefix in ipairs(SILENT_PREFIXES) do
        if label:sub(1, #prefix) == prefix then
            return true
        end
    end
    return false
end

function ErrorLog:Notify(record)
    if IsSilentLabel(record.label) then
        return
    end

    -- One chat line per session at most: a broken module must not flood the
    -- chat frame with one line per failed label.
    if self.notified.session and not (ns.settings and ns.settings.debug) then
        return
    end
    self.notified.session = true
    ns:Print(string.format(L.WM_ERRORS_NOTIFY_ONCE, ns.errorCommand or "/errors"))
end

function ErrorLog:FlushPending()
    if not ns.db then
        return
    end
    ns.db.errors = ns.db.errors or {}
    for index = #self.pending, 1, -1 do
        table.insert(ns.db.errors, 1, self.pending[index])
    end
    self.pending = {}
    self:Trim(ns.db.errors)
end

function ErrorLog:Format()
    local store = self:GetStore()
    local lines = {
        string.format("%s %s | Interface %s | Schema %s | Entries %d",
            ns.name,
            ns.version,
            tostring(GetInterface() or "?"),
            tostring(ns.db and ns.db.schemaVersion or "?"),
            #store
        ),
    }

    for index, record in ipairs(store) do
        lines[#lines + 1] = string.format(
            "#%d %s [%s] %s (combat=%s, zone=%s)\n%s",
            index,
            date("%Y-%m-%d %H:%M:%S", record.time or time()),
            record.label or "?",
            record.message or "",
            tostring(record.inCombat),
            record.zone or "",
            record.stack or ""
        )
    end

    if #store == 0 then
        lines[#lines + 1] = L.WM_ERRORS_NONE
    end

    return table.concat(lines, "\n")
end

function ErrorLog:Clear()
    local store = self:GetStore()
    for index = #store, 1, -1 do
        store[index] = nil
    end
    self.pending = {}
end

function ErrorLog:Copy()
    local text = self:Format()
    if ns:CopyText(text) then
        ns:Print(L.WM_ERRORS_COPIED)
    else
        ns:Print(text)
    end
end

function ErrorLog:CreateWindow()
    if self.window then
        return self.window
    end

    local frame = ns.UI:CreateViewerWindow("WarbandMateErrorLogFrame", L.WM_ERRORS_WINDOW_TITLE, 760, 520, "errorLog")
    local edit = frame.edit
    edit:SetWidth(690)
    edit:SetHeight(420)

    local copy = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    copy:SetSize(110, 22)
    copy:SetPoint("BOTTOMLEFT", 16, 14)
    copy:SetText(L.WM_ERRORS_COPY)
    copy:SetScript("OnClick", function()
        ErrorLog:Copy()
    end)

    local clear = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    clear:SetSize(110, 22)
    clear:SetPoint("LEFT", copy, "RIGHT", 8, 0)
    clear:SetText(L.WM_ERRORS_CLEAR)
    clear:SetScript("OnClick", function()
        ErrorLog:Clear()
        ErrorLog:RefreshWindow()
        ns:Print(L.WM_ERRORS_CLEARED)
    end)

    frame:Hide()
    self.window = frame
    return frame
end

function ErrorLog:RefreshWindow()
    if not self.window then
        return
    end
    local text = self:Format()
    self.window.edit:SetText(text)
    local lines = select(2, text:gsub("\n", "\n")) + 1
    self.window.edit:SetHeight(math.max(420, lines * 16 + 20))
    self.window.edit:SetCursorPosition(0)
    self.window.scroll:SetVerticalScroll(0)
end

function ErrorLog:ShowWindow()
    local frame = self:CreateWindow()
    self:RefreshWindow()
    frame:Show()
    if frame.Raise then
        frame:Raise()
    end
end
