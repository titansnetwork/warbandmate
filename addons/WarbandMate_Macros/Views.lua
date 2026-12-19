local addonName, ns = ...
local L = ns.L
local UI = WarbandMateAPI and WarbandMateAPI:GetUI() or ns.UI

local Views = {}
ns.Views = Views

-- Runtime UI state shared by the list and editor views.
local State = {
    selectedKey = nil,
    editingIndex = nil,
    draft = nil,
    draftRev = 0,
    appliedRev = nil,
}

-- Helpers -------------------------------------------------------------------

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, a, b, c = pcall(fn, ...)
    if not ok then
        return nil
    end
    return a, b, c
end

local function Trim(text)
    if UI and UI.Trim then
        return UI.Trim(text)
    end
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function EnsureData(module)
    if type(module) ~= "table" then
        return nil
    end
    local db = module.db
    if type(db) ~= "table" then
        return nil
    end
    if type(db.data) ~= "table" then
        db.data = {}
    end
    local data = db.data
    if type(data.library) ~= "table" then
        data.library = {}
    end
    return data
end

local function RequestRefresh()
    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        WarbandMateAPI:RequestRefresh()
    end
end

local function OpenEditorTab(ctx)
    local module = ctx and ctx.module
    if not module then
        return false
    end
    local hostUI = WarbandMateAPI and WarbandMateAPI.GetUI and WarbandMateAPI:GetUI()
    if hostUI and hostUI.ShowModuleSubtab then
        local ok = pcall(hostUI.ShowModuleSubtab, hostUI, module, "macros.editor")
        return ok
    end
    return false
end

local function PreviewBody(body)
    local text = tostring(body or "")
    text = text:gsub("[\r\n]+", " ")
    text = text:gsub("%s+", " ")
    text = Trim(text)
    local maxChars = 90
    if utf8 and utf8.len and utf8.offset then
        local ok, len = pcall(utf8.len, text)
        if ok and type(len) == "number" then
            if len <= maxChars then
                return text
            end
            local endPos = utf8.offset(text, maxChars + 1)
            if endPos then
                return text:sub(1, endPos - 1) .. "…"
            end
        end
    end
    if #text > maxChars then
        return text:sub(1, maxChars) .. "…"
    end
    return text
end

-- Blizzard macro access -----------------------------------------------------

local function GetMacroInfoByID(id)
    if id == nil then
        return nil
    end
    if C_Macro and type(C_Macro.GetMacroInfo) == "function" then
        local info, second, third = SafeCall(C_Macro.GetMacroInfo, id)
        if type(info) == "table" then
            local name = info.name or info.macroName
            local body = info.body or info.text or info.macroText
            if body == nil and type(info.GetBody) == "function" then
                body = SafeCall(info.GetBody, info)
            end
            local isAccount = info.isAccountMacro
            if isAccount == nil then
                isAccount = info.isAccount
            end
            return name, body or "", isAccount
        elseif type(info) == "string" then
            local name = info
            local body, isAccount
            if type(second) == "number" then
                body = type(third) == "string" and third or ""
            elseif type(second) == "string" then
                body = second
            end
            return name, body or "", isAccount
        end
    end
    return nil
end

local function AppendRawMacros(raw, out, seen)
    if type(raw) ~= "table" then
        return
    end
    local function Add(item, key)
        if type(item) == "table" then
            local id = item.macroID or item.id or item.index
            local name = item.name or item.macroName
            if not name and type(item[1]) == "string" then
                name = item[1]
            end
            local body = item.body or item.text or item.macroText
            if body == nil and type(item[3]) == "string" then
                body = item[3]
            end
            local isAccount = item.isAccountMacro
            if isAccount == nil then
                isAccount = item.isAccount
            end
            if isAccount == nil then
                isAccount = item.account
            end
            if (name == nil or body == nil) and id ~= nil then
                local infoName, infoBody, infoAccount = GetMacroInfoByID(id)
                name = name or infoName
                if body == nil then
                    body = infoBody
                end
                if isAccount == nil then
                    isAccount = infoAccount
                end
            end
            if name ~= nil then
                local keyText = tostring(name) .. ":" .. tostring(body or "") .. ":" .. tostring(isAccount and true or false)
                if not seen[keyText] then
                    seen[keyText] = true
                    out[#out + 1] = {
                        name = tostring(name),
                        body = tostring(body or ""),
                        isAccount = isAccount and true or false,
                    }
                end
            end
        elseif type(item) == "number" then
            local name, body, isAccount = GetMacroInfoByID(item)
            if name ~= nil then
                local keyText = tostring(name) .. ":" .. tostring(body or "") .. ":" .. tostring(isAccount and true or false)
                if not seen[keyText] then
                    seen[keyText] = true
                    out[#out + 1] = {
                        name = tostring(name),
                        body = tostring(body or ""),
                        isAccount = isAccount and true or false,
                    }
                end
            end
        end
    end
    local count = #raw
    if count > 0 then
        for index = 1, count do
            Add(raw[index], index)
        end
    else
        for key, item in pairs(raw) do
            Add(item, key)
        end
    end
end

local function GetBlizzardMacros()
    local out = {}
    local seen = {}
    if type(GetMacros) == "function" then
        AppendRawMacros(SafeCall(GetMacros), out, seen)
    end
    if C_Macro and type(C_Macro.GetMacros) == "function" then
        AppendRawMacros(SafeCall(C_Macro.GetMacros), out, seen)
    end
    table.sort(out, function(a, b)
        if a.isAccount ~= b.isAccount then
            return a.isAccount and true or false
        end
        return string.lower(a.name or "") < string.lower(b.name or "")
    end)
    return out
end

local function GetSelectedEntry(panel)
    if not panel.entries or not State.selectedKey then
        return nil
    end
    for _, entry in ipairs(panel.entries) do
        if entry.key == State.selectedKey then
            return entry
        end
    end
    return nil
end

local function UpdateSelectionLabel(panel)
    if not panel.selectionLabel then
        return
    end
    local entry = GetSelectedEntry(panel)
    if entry then
        panel.selectionLabel:SetText(string.format(L.WM_MAC_SELECTED, entry.name or L.WM_MAC_UNNAMED))
    else
        panel.selectionLabel:SetText(L.WM_MAC_NO_SELECTION)
    end
end

-- List view -----------------------------------------------------------------

function Views.CreateMacroList(page, ctx)
    local panel = { ctx = ctx, entries = {} }

    panel.selectionLabel = UI:CreateLabel(page, {
        kind = "muted",
        text = L.WM_MAC_NO_SELECTION,
        x = 0,
        y = -8,
        width = 420,
    })

    local listHolder = UI:CreatePanel(page, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 0, -34 },
            { "BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0 },
        },
    })

    local listRowHeight = (UI.Style and UI.Style.sizes and UI.Style.sizes.rowPitchDouble) or 46
    local listView = UI:CreateList(listHolder, {
        name = "macros.list",
        rowHeight = listRowHeight,
        rowWidth = 880,
        emptyText = L.WM_MAC_EMPTY,
        onSelect = function(entry, index, row)
            if not entry then
                return
            end
            State.selectedKey = entry.key
            if entry.kind == "library" then
                local data = EnsureData(ctx.module)
                local item = data and data.library[entry.index]
                if item then
                    State.draft = {
                        index = entry.index,
                        name = item.name or "",
                        body = item.body or "",
                    }
                    State.draftRev = State.draftRev + 1
                    ctx:Print(string.format(L.WM_MAC_EDIT_HINT, item.name or L.WM_MAC_UNNAMED))
                    if OpenEditorTab(ctx) then
                        return
                    end
                end
            end
            panel:Refresh()
        end,
        onBind = function(row, entry, index)
            if not row.sourceText then
                row.sourceText = UI:CreateLabel(row, {
                    kind = "secondary",
                    color = "muted",
                    x = 8,
                    y = -16,
                    width = 72,
                    wrap = false,
                })
                row.nameText = UI:CreateLabel(row, {
                    kind = "bodyStrong",
                    color = "value",
                    x = 84,
                    y = -7,
                    width = 760,
                    wrap = false,
                })
                row.bodyText = UI:CreateLabel(row, {
                    kind = "secondary",
                    color = "muted",
                    x = 84,
                    y = -25,
                    width = 760,
                    wrap = false,
                })
            end
            if entry then
                row.sourceText:SetText(tostring(entry.sourceLabel or ""))
                row.nameText:SetText(tostring(entry.name or L.WM_MAC_UNNAMED))
                row.bodyText:SetText(PreviewBody(entry.body))
            else
                row.sourceText:SetText("")
                row.nameText:SetText("")
                row.bodyText:SetText("")
            end
        end,
    })
    panel.listView = listView

    local function AddTopButton(text, width, rightAnchor, offsetX, onClick, variant)
        return UI:CreateButton(page, {
            text = text,
            width = width,
            height = 22,
            variant = variant,
            point = "TOPRIGHT",
            relativeTo = rightAnchor,
            relativePoint = "TOPLEFT",
            x = offsetX,
            y = 0,
            onClick = onClick,
        })
    end

    local refreshButton = UI:CreateButton(page, {
        text = L.WM_MAC_BTN_REFRESH,
        width = 64,
        height = 22,
        variant = "ghost",
        point = "TOPRIGHT",
        relativeTo = page,
        relativePoint = "TOPRIGHT",
        x = -24,
        y = -2,
        onClick = function()
            panel:Refresh()
            RequestRefresh()
        end,
    })
    local deleteButton = AddTopButton(L.WM_MAC_BTN_DELETE, 64, refreshButton, -4, function()
        local entry = GetSelectedEntry(panel)
        if not entry then
            ctx:Print(L.WM_MAC_SELECT_FIRST)
            return
        end
        if entry.kind ~= "library" then
            ctx:Print(L.WM_MAC_DELETE_LIBRARY_ONLY)
            return
        end
        local data = EnsureData(ctx.module)
        local item = data and data.library[entry.index]
        if item then
            UI:ShowConfirmDialog({
                title = L.WM_MAC_BTN_DELETE,
                message = item.name or L.WM_MAC_UNNAMED,
                confirmText = L.WM_MAC_BTN_DELETE,
                danger = true,
                onConfirm = function()
                    local current = EnsureData(ctx.module)
                    if not current then
                        return
                    end
                    local removed = table.remove(current.library, entry.index)
                    if State.editingIndex == entry.index then
                        State.editingIndex = nil
                        State.draft = { name = "", body = "" }
                        State.draftRev = State.draftRev + 1
                    elseif State.editingIndex and State.editingIndex > entry.index then
                        State.editingIndex = State.editingIndex - 1
                    end
                    State.selectedKey = nil
                    ctx:Print(string.format(L.WM_MAC_DELETED, (removed and removed.name) or L.WM_MAC_UNNAMED))
                    panel:Refresh()
                    RequestRefresh()
                end,
            })
        end
    end, "destructive")
    local editButton = AddTopButton(L.WM_MAC_BTN_EDIT, 64, deleteButton, -4, function()
        local entry = GetSelectedEntry(panel)
        if not entry then
            ctx:Print(L.WM_MAC_SELECT_FIRST)
            return
        end
        if entry.kind ~= "library" then
            ctx:Print(L.WM_MAC_EDIT_LIBRARY_ONLY)
            return
        end
        local data = EnsureData(ctx.module)
        local item = data and data.library[entry.index]
        if item then
            State.draft = {
                index = entry.index,
                name = item.name or "",
                body = item.body or "",
            }
            State.draftRev = State.draftRev + 1
            ctx:Print(string.format(L.WM_MAC_EDIT_HINT, item.name or L.WM_MAC_UNNAMED))
        end
        if OpenEditorTab(ctx) then
            return
        end
        panel:Refresh()
    end)
    local newButton = AddTopButton(L.WM_MAC_BTN_NEW, 64, editButton, -4, function()
        State.selectedKey = nil
        State.draft = { index = nil, name = "", body = "" }
        State.draftRev = State.draftRev + 1
        ctx:Print(L.WM_MAC_NEW_HINT)
        if OpenEditorTab(ctx) then
            return
        end
        panel:Refresh()
    end, "primary")
    AddTopButton(L.WM_MAC_BTN_COPY, 64, newButton, -4, function()
        local entry = GetSelectedEntry(panel)
        if not entry then
            ctx:Print(L.WM_MAC_SELECT_FIRST)
            return
        end
        local body = entry.body or ""
        if Trim(body) == "" then
            ctx:Print(L.WM_MAC_BODY_REQUIRED)
            return
        end
        ctx:Copy(body)
        ctx:Print(L.WM_MAC_COPIED)
    end)

    function panel:Refresh()
        local data = EnsureData(ctx.module)
        local entries = {}
        local library = data and data.library or {}
        for index, item in ipairs(library) do
            if type(item) == "table" then
                entries[#entries + 1] = {
                    kind = "library",
                    index = index,
                    key = "lib:" .. tostring(index),
                    sourceLabel = L.WM_MAC_SOURCE_LIBRARY,
                    name = item.name or L.WM_MAC_UNNAMED,
                    body = item.body or "",
                }
            end
        end
        local blizzard = GetBlizzardMacros()
        for index, item in ipairs(blizzard) do
            local sourceKind = item.isAccount and "account" or "character"
            entries[#entries + 1] = {
                kind = sourceKind,
                key = "bz:" .. sourceKind .. ":" .. tostring(index) .. ":" .. tostring(item.name or ""),
                sourceLabel = item.isAccount and L.WM_MAC_SOURCE_ACCOUNT or L.WM_MAC_SOURCE_CHARACTER,
                name = item.name or L.WM_MAC_UNNAMED,
                body = item.body or "",
            }
        end
        panel.entries = entries
        if State.selectedKey then
            local found = false
            for _, entry in ipairs(entries) do
                if entry.key == State.selectedKey then
                    found = true
                    break
                end
            end
            if not found then
                State.selectedKey = nil
            end
        end
        panel.listView:SetData(entries)
        local selectedIndex
        for index, entry in ipairs(entries) do
            if entry.key == State.selectedKey then
                selectedIndex = index
                break
            end
        end
        panel.listView:Select(selectedIndex)
        UpdateSelectionLabel(panel)
    end

    page.__wmRefresh = function()
        panel:Refresh()
    end
    panel:Refresh()
end

function Views.RefreshMacroList(page, ctx)
    if page and page.__wmRefresh then
        page.__wmRefresh()
    end
end

-- Editor view ---------------------------------------------------------------

function Views.CreateMacroEditor(page, ctx)
    local panel = { ctx = ctx }

    UI:CreateLabel(page, {
        kind = "label",
        text = L.WM_MAC_NAME,
        x = 0,
        y = -8,
        width = 60,
    })
    local nameInput = UI:CreateInput(page, {
        x = 64,
        y = -4,
        width = 320,
        height = 22,
        placeholder = L.WM_MAC_NAME_PLACEHOLDER,
    })
    panel.nameInput = nameInput

    UI:CreateLabel(page, {
        kind = "label",
        text = L.WM_MAC_BODY,
        x = 0,
        y = -38,
        width = 120,
    })

    local bodyArea = UI:CreateTextArea(page, {
        x = 0,
        y = -58,
        width = 924,
        height = 170,
        maxLetters = 0,
    })
    panel.bodyArea = bodyArea
    panel.bodyScroll = bodyArea.scroll
    local bodyEdit = bodyArea.edit
    panel.bodyEdit = bodyEdit

    local function CurrentName()
        return Trim(nameInput:GetText() or "")
    end

    local function CurrentBody()
        return Trim(bodyArea:GetText() or "")
    end

    local function Save()
        local name = CurrentName()
        if name == "" then
            ctx:Print(L.WM_MAC_NAME_REQUIRED)
            return
        end
        local body = CurrentBody()
        if body == "" then
            ctx:Print(L.WM_MAC_BODY_REQUIRED)
            return
        end
        local data = EnsureData(ctx.module)
        if not data then
            return
        end
        local item
        if State.editingIndex and data.library[State.editingIndex] then
            item = data.library[State.editingIndex]
            item.name = name
            item.body = body
        else
            item = { name = name, body = body }
            data.library[#data.library + 1] = item
            State.editingIndex = #data.library
        end
        State.selectedKey = "lib:" .. tostring(State.editingIndex)
        State.draft = { index = State.editingIndex, name = name, body = body }
        State.appliedRev = State.draftRev
        nameInput:SetText(name)
        bodyArea:SetText(body)
        ctx:Print(string.format(L.WM_MAC_SAVED, name))
        panel:Refresh()
        RequestRefresh()
    end

    UI:CreateButton(page, {
        text = L.WM_MAC_BTN_SAVE,
        width = 84,
        height = 22,
        variant = "primary",
        x = 0,
        y = -236,
        onClick = Save,
    })

    UI:CreateButton(page, {
        text = L.WM_MAC_BTN_NEW,
        width = 84,
        height = 22,
        variant = "default",
        x = 90,
        y = -236,
        onClick = function()
            State.editingIndex = nil
            State.selectedKey = nil
            State.draft = nil
            nameInput:SetText("")
            bodyArea:SetText("")
            panel:Refresh()
        end,
    })

    UI:CreateButton(page, {
        text = L.WM_MAC_BTN_DELETE,
        width = 84,
        height = 22,
        variant = "destructive",
        x = 180,
        y = -236,
        onClick = function()
            local data = EnsureData(ctx.module)
            local index = State.editingIndex
            if not (data and index and data.library[index]) then
                ctx:Print(L.WM_MAC_SELECT_FIRST)
                return
            end
            local target = data.library[index]
            UI:ShowConfirmDialog({
                title = L.WM_MAC_BTN_DELETE,
                message = target.name or L.WM_MAC_UNNAMED,
                confirmText = L.WM_MAC_BTN_DELETE,
                danger = true,
                onConfirm = function()
                    local current = EnsureData(ctx.module)
                    if not (current and current.library[index]) then
                        return
                    end
                    local removed = table.remove(current.library, index)
                    State.editingIndex = nil
                    State.selectedKey = nil
                    State.draft = nil
                    nameInput:SetText("")
                    bodyArea:SetText("")
                    ctx:Print(string.format(L.WM_MAC_DELETED, (removed and removed.name) or L.WM_MAC_UNNAMED))
                    panel:Refresh()
                    RequestRefresh()
                end,
            })
        end,
    })

    UI:CreateButton(page, {
        text = L.WM_MAC_BTN_COPY,
        width = 84,
        height = 22,
        variant = "ghost",
        x = 270,
        y = -236,
        onClick = function()
            local body = CurrentBody()
            if body == "" then
                ctx:Print(L.WM_MAC_BODY_REQUIRED)
                return
            end
            ctx:Copy(body)
            ctx:Print(L.WM_MAC_COPIED)
        end,
    })

    panel.title = UI:CreateLabel(page, {
        kind = "sectionTitle",
        text = string.format(L.WM_MAC_LIBRARY_TITLE, 0),
        x = 0,
        y = -272,
        width = 560,
    })

    local listHolder = UI:CreatePanel(page, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 0, -294 },
            { "BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0 },
        },
    })

    local listView = UI:CreateList(listHolder, {
        rowHeight = 26,
        rowWidth = 880,
        emptyText = L.WM_MAC_LIBRARY_EMPTY,
        onSelect = function(entry, index, row)
            if not entry then
                return
            end
            local data = EnsureData(ctx.module)
            local item = data and data.library[entry.index]
            if not item then
                return
            end
            State.editingIndex = entry.index
            State.selectedKey = "lib:" .. tostring(entry.index)
            State.draft = {
                index = entry.index,
                name = item.name or "",
                body = item.body or "",
            }
            State.appliedRev = State.draftRev
            nameInput:SetText(item.name or "")
            bodyArea:SetText(item.body or "")
            ctx:Print(string.format(L.WM_MAC_LOADED, item.name or L.WM_MAC_UNNAMED))
            panel:Refresh()
        end,
        onBind = function(row, entry, index)
            if not row.nameText then
                row.nameText = UI:CreateLabel(row, {
                    kind = "value",
                    x = 8,
                    y = -6,
                    width = 220,
                })
                row.bodyText = UI:CreateLabel(row, {
                    kind = "muted",
                    x = 236,
                    y = -6,
                    width = 620,
                })
            end
            if entry then
                row.nameText:SetText(entry.name or L.WM_MAC_UNNAMED)
                row.bodyText:SetText(PreviewBody(entry.body))
            end
        end,
    })
    panel.listView = listView

    function panel:Refresh()
        local data = EnsureData(ctx.module)
        if State.draft and State.appliedRev ~= State.draftRev then
            State.appliedRev = State.draftRev
            State.editingIndex = State.draft.index
            nameInput:SetText(State.draft.name or "")
            bodyArea:SetText(State.draft.body or "")
        end
        local entries = {}
        local library = data and data.library or {}
        for index, item in ipairs(library) do
            if type(item) == "table" then
                entries[#entries + 1] = {
                    index = index,
                    name = item.name or L.WM_MAC_UNNAMED,
                    body = item.body or "",
                }
            end
        end
        if State.editingIndex and not library[State.editingIndex] then
            State.editingIndex = nil
        end
        panel.title:SetText(string.format(L.WM_MAC_LIBRARY_TITLE, #entries))
        panel.listView:SetData(entries)
        local selectedIndex
        if State.editingIndex then
            for entryIndex, entry in ipairs(entries) do
                if entry.index == State.editingIndex then
                    selectedIndex = entryIndex
                    break
                end
            end
        end
        panel.listView:Select(selectedIndex)
    end

    page.__wmRefresh = function()
        panel:Refresh()
    end
    panel:Refresh()
end

function Views.RefreshMacroEditor(page, ctx)
    if page and page.__wmRefresh then
        page.__wmRefresh()
    end
end
