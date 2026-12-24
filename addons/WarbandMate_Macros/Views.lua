local addonName, ns = ...
local L = ns.L
local UI = WarbandMateAPI and WarbandMateAPI:GetUI() or ns.UI

local Views = {}
ns.Views = Views

local GENERAL_SLOT_FIRST = 1
local GENERAL_SLOT_LAST = 120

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

local function RequestRefresh()
    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        WarbandMateAPI:RequestRefresh()
    end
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

local function CopyBody(ctx, body)
    if ctx and type(ctx.Copy) == "function" then
        ctx:Copy(body)
        return true
    end
    if WarbandMateAPI and type(WarbandMateAPI.CopyText) == "function" then
        local ok = pcall(WarbandMateAPI.CopyText, WarbandMateAPI, body)
        return ok
    end
    return false
end

-- General (account-wide) macro access --------------------------------------

local function ReadMacroSlot(slot)
    local getter = rawget(_G, "GetMacroInfo")
    if type(getter) == "function" then
        local name, icon, body = SafeCall(getter, slot)
        if type(name) == "string" and name ~= "" then
            return {
                name = name,
                icon = icon,
                body = type(body) == "string" and body or "",
            }
        end
    end
    local macroNs = rawget(_G, "C_Macro")
    if type(macroNs) == "table" and type(macroNs.GetMacroInfo) == "function" then
        local info, second, third = SafeCall(macroNs.GetMacroInfo, slot)
        if type(info) == "table" then
            local name = info.name or info.macroName
            local body = info.body or info.text or info.macroText
            if type(name) == "string" and name ~= "" then
                return {
                    name = name,
                    icon = info.icon,
                    body = type(body) == "string" and body or "",
                }
            end
        elseif type(info) == "string" and info ~= "" then
            local body = type(second) == "string" and second or type(third) == "string" and third or ""
            return { name = info, icon = nil, body = body }
        end
    end
    return nil
end

local function GetGeneralMacros()
    local entries = {}
    for slot = GENERAL_SLOT_FIRST, GENERAL_SLOT_LAST do
        local info = ReadMacroSlot(slot)
        if info then
            entries[#entries + 1] = {
                slot = slot,
                name = info.name,
                body = info.body or "",
                icon = info.icon,
            }
        end
    end
    return entries
end

local function FindGeneralMacroByName(name)
    if type(GetMacroIndexByName) == "function" then
        local index = SafeCall(GetMacroIndexByName, name)
        index = tonumber(index)
        if index and index >= GENERAL_SLOT_FIRST and index <= GENERAL_SLOT_LAST then
            return index
        end
    end
    for slot = GENERAL_SLOT_FIRST, GENERAL_SLOT_LAST do
        local info = ReadMacroSlot(slot)
        if info and info.name == name then
            return slot
        end
    end
    return nil
end

local function SaveGeneralMacro(name, body, icon, editingSlot)
    if type(InCombatLockdown) == "function" then
        local inCombat = SafeCall(InCombatLockdown)
        if inCombat then
            return false, L.WM_MAC_COMBAT_ERR
        end
    end
    if type(name) ~= "string" or name == "" then
        return false, L.WM_MAC_NAME_REQUIRED
    end
    if #name > 48 then
        return false, L.WM_MAC_NAME_TOO_LONG
    end
    if type(body) ~= "string" or body == "" then
        return false, L.WM_MAC_BODY_REQUIRED
    end
    if #body > 255 then
        return false, L.WM_MAC_BODY_TOO_LONG
    end
    icon = icon or "INV_Misc_QuestionMark"

    if editingSlot then
        if type(EditMacro) ~= "function" then
            return false, L.WM_MAC_CREATE_FAILED
        end
        local ok, result = pcall(EditMacro, editingSlot, name, icon, body)
        if ok and result ~= false then
            return true, editingSlot, "updated"
        end
        return false, L.WM_MAC_CREATE_FAILED
    end

    local existing = FindGeneralMacroByName(name)
    if existing then
        return false, "exists", existing
    end
    if type(CreateMacro) ~= "function" then
        return false, L.WM_MAC_CREATE_FAILED
    end
    local ok, result = pcall(CreateMacro, name, icon, body, false)
    result = ok and tonumber(result) or nil
    if result and result > 0 then
        return true, result, "created"
    end
    return false, L.WM_MAC_CREATE_FAILED
end

-- Common macro catalog helpers ----------------------------------------------

local function Catalog()
    return ns.Macros
end

local function Data()
    return ns.Data
end

local function T(en, zh)
    return ns.isZh and zh or en
end

local function CategoryLabel(key)
    local catalog = Catalog()
    return catalog and catalog:GetCategoryName(key) or key or ""
end

local function ClassLabel(token)
    if not token or token == "" then
        return T("All", "全部")
    end
    local data = Data()
    return data and data:GetClassName(nil, token) or token
end

local function ClassIconSpec(token)
    if not token or token == "" or not UI or not UI.Data or type(UI.Data.ClassInfo) ~= "function" then
        return nil
    end
    local ok, info = pcall(UI.Data.ClassInfo, token)
    return ok and type(info) == "table" and info.icon or nil
end

local function TagsText(entry)
    local parts = {}
    if entry.classes and #entry.classes > 0 then
        local names = {}
        for _, token in ipairs(entry.classes) do
            names[#names + 1] = ClassLabel(token)
        end
        parts[#parts + 1] = string.format(T("Class: %s", "职业：%s"), table.concat(names, " / "))
    end
    if #parts == 0 then
        return T("Any character", "任何角色")
    end
    return table.concat(parts, "  ·  ")
end


-- Shared page helpers --------------------------------------------------------

local DEFAULT_MACRO_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

local LEFT_WIDTH = 312
local RIGHT_X = 324
local RIGHT_WIDTH = 624
local LEFT_ROW_WIDTH = 292
local LIST_RIGHT_INSET = 20
local MACRO_CARD_WIDTH = 288
local MACRO_CARD_HEIGHT = 44
local MACRO_ROW_HEIGHT = 52
local QUICK_BUTTON_WIDTH = 196
local QUICK_BUTTON_HEIGHT = 22
local QUICK_BUTTON_GAP = 4

local QUICK_COMMAND_DEFS = {
    targets = {
        { label = "[@target]", insert = "[@target]" },
        { label = "[@focus]", insert = "[@focus]" },
        { label = "[@mouseover]", insert = "[@mouseover]" },
        { label = "[@player]", insert = "[@player]" },
        { label = "[@targettarget]", insert = "[@targettarget]" },
        { label = "[@party1]", insert = "[@party1]" },
        { label = "[@raid1]", insert = "[@raid1]" },
        { label = "[@arena1]", insert = "[@arena1]" },
        { label = "[@boss1]", insert = "[@boss1]" },
        { label = "[@pet]", insert = "[@pet]" },
        { label = "[@cursor]", insert = "[@cursor]" },
        { label = "[@none]", insert = "[@none]" },
    },
    conditions = {
        { label = "[harm]", insert = "[harm]" },
        { label = "[help]", insert = "[help]" },
        { label = "[exists]", insert = "[exists]" },
        { label = "[dead]", insert = "[dead]" },
        { label = "[nodead]", insert = "[nodead]" },
        { label = "[combat]", insert = "[combat]" },
        { label = "[nocombat]", insert = "[nocombat]" },
        { label = "[channeling]", insert = "[channeling]" },
        { label = "[stealth]", insert = "[stealth]" },
        { label = "[mounted]", insert = "[mounted]" },
        { label = "[indoors]", insert = "[indoors]" },
        { label = "[outdoors]", insert = "[outdoors]" },
    },
    commands = {
        { label = "/stopcasting", insert = "/stopcasting" },
        { label = "/startattack", insert = "/startattack" },
        { label = "/targetenemy [noharm][dead]", insert = "/targetenemy [noharm][dead]" },
        { label = "/cleartarget", insert = "/cleartarget" },
        { label = "/targetlasttarget", insert = "/targetlasttarget" },
        { label = "/focus [@mouseover,harm,nodead]", insert = "/focus [@mouseover,harm,nodead]" },
        { label = "/target [@mouseover,harm,nodead]", insert = "/target [@mouseover,harm,nodead]" },
        { label = "/cast [@mouseover,harm,nodead]", insert = "/cast [@mouseover,harm,nodead] " },
        { label = "/cast [@focus]", insert = "/cast [@focus] " },
        { label = "/petattack", insert = "/petattack" },
        { label = "/use 13", insert = "/use 13" },
        { label = "/use 14", insert = "/use 14" },
    },
}

local function InsertQuickSnippet(state, item)
    if not state or not state.bodyArea or type(item) ~= "table" then
        return false
    end
    local snippet = tostring(item.insert or item.label or "")
    if snippet == "" then
        return false
    end
    local body = tostring(state.bodyArea:GetText() or "")
    local edit = state.bodyEdit or (state.bodyArea and state.bodyArea.edit)
    local cursor
    if edit and type(edit.HasFocus) == "function" and type(edit.GetCursorPosition) == "function" then
        local okFocus, focused = pcall(edit.HasFocus, edit)
        if okFocus and focused then
            local okPos, pos = pcall(edit.GetCursorPosition, edit)
            if okPos and type(pos) == "number" and pos >= 0 and pos <= #body then
                cursor = pos
            end
        end
    end
    local nextText
    if cursor then
        nextText = body:sub(1, cursor) .. snippet .. body:sub(cursor + 1)
    else
        local isLine = snippet:sub(1, 1) == "/" or snippet:sub(1, 1) == "#"
        local prefix = ""
        if body ~= "" then
            if isLine then
                if not body:match("\n$") then
                    prefix = "\n"
                end
            else
                local last = body:sub(-1)
                if not last:match("%s") and not last:match("[%[,%(]") then
                    prefix = " "
                end
            end
        end
        nextText = body .. prefix .. snippet
    end
    state.bodyArea:SetText(nextText)
    if edit then
        if type(edit.SetCursorPosition) == "function" then
            local targetPos = cursor and (cursor + #snippet) or #nextText
            pcall(edit.SetCursorPosition, edit, targetPos)
        end
        if type(edit.SetFocus) == "function" then
            pcall(edit.SetFocus, edit)
        end
    end
    return true
end

local function RefreshQuickCommands(state)
    if not state then
        return
    end
    local list = QUICK_COMMAND_DEFS[state.quickCategory or "targets"] or QUICK_COMMAND_DEFS.targets
    for index, entry in ipairs(state.quickButtons or {}) do
        local item = list[index]
        entry.item = item
        local button = entry.button
        if button then
            if item then
                button:SetLabel(item.label)
                button:Show()
            else
                button:SetLabel("")
                button:Hide()
            end
        end
    end
    if state.quickTabs and UI and type(UI.HighlightSubTabButtons) == "function" then
        UI:HighlightSubTabButtons(state.quickTabs, state.quickCategory or "targets")
    end
end

local function UpdateMacroCardVisual(row, selected)
    local card = row and row.card
    if not card or not UI or type(UI.SetBackdropColors) ~= "function" then
        return
    end
    local hovered = row._macroHovered == true
    local bgKey = selected and "surfaceSelected" or hovered and "surfaceHover" or "surfacePanel"
    local borderKey = selected and "borderFocus" or hovered and "borderStrong" or "border"
    UI:SetBackdropColors(card, bgKey, borderKey)
end

local function RefreshMacroCardVisuals(list)
    if not list then
        return
    end
    local selectedIndex = list.selectedIndex
    for _, row in ipairs(list.rows or {}) do
        if row and row.card then
            UpdateMacroCardVisual(row, selectedIndex ~= nil and row.index == selectedIndex)
        end
    end
end

local function IconSpec(icon)
    if type(icon) == "number" and icon > 0 then
        return icon
    end
    if type(icon) == "string" and icon ~= "" then
        return icon
    end
    return DEFAULT_MACRO_ICON
end

local function EntryIcon(catalog, entry)
    if entry then
        if type(entry.icon) == "number" and entry.icon > 0 then
            return entry.icon
        end
        if type(entry.icon) == "string" and entry.icon ~= "" then
            return entry.icon
        end
    end
    if entry and catalog and type(catalog.GetEntryIcon) == "function" then
        local ok, icon = pcall(catalog.GetEntryIcon, catalog, entry)
        if ok then
            return IconSpec(icon)
        end
    end
    return DEFAULT_MACRO_ICON
end

local function EnableButton(button, enabled)
    if button and type(button.SetEnabled) == "function" then
        pcall(button.SetEnabled, button, enabled and true or false)
    end
end

local function ToggleFilterMenu(menu)
    if not menu then
        return
    end
    local shown = false
    if type(menu.IsShown) == "function" then
        local ok, value = pcall(menu.IsShown, menu)
        shown = ok and value == true
    end
    if shown then
        if type(menu.Hide) == "function" then
            pcall(menu.Hide, menu)
        end
    elseif type(menu.Show) == "function" then
        pcall(menu.Show, menu)
    end
end

local function AttachFilterTooltip(button)
    if button and UI and type(UI.AttachTooltip) == "function" then
        pcall(UI.AttachTooltip, UI, button, {
            title = L.WM_MAC_BTN_FILTER,
            description = L.WM_MAC_FILTER_TOOLTIP_DESC,
            width = 240,
        })
    end
end

local function CreateRowIcon(row, size, x, y)
    return UI:CreateIcon(row, {
        size = size,
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = x,
        y = y,
    })
end

local function CreateEditorPanel(ownerPage, ctx, state, opts)
    opts = opts or {}
    local mode = opts.mode or "general"
    local right = UI:CreatePanel(ownerPage, {
        variant = "panel",
        width = RIGHT_WIDTH,
        anchor = {
            { "TOPLEFT", ownerPage, "TOPLEFT", RIGHT_X, 0 },
            { "BOTTOMRIGHT", ownerPage, "BOTTOMRIGHT", 0, 0 },
        },
    })
    state.editorPanel = right
    local innerWidth = RIGHT_WIDTH - 28

    state.editorTitle = UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = L.WM_MAC_EDITOR_TITLE,
        x = 14,
        y = -10,
        width = 200,
        wrap = false,
    })
    state.sourceLabel = UI:CreateLabel(right, {
        kind = "secondary",
        color = "muted",
        text = "",
        point = "TOPRIGHT",
        relativeTo = right,
        relativePoint = "TOPRIGHT",
        x = -14,
        y = -10,
        width = 340,
        align = "right",
        wrap = false,
    })
    state.detailLabel = UI:CreateLabel(right, {
        kind = "secondary",
        color = "muted",
        text = "",
        x = 14,
        y = -34,
        width = innerWidth,
        wrap = false,
    })

    UI:CreateLabel(right, {
        kind = "label",
        text = L.WM_MAC_NAME,
        x = 14,
        y = -58,
        width = 48,
    })
    state.nameInput = UI:CreateInput(right, {
        x = 64,
        y = -54,
        width = innerWidth - 50,
        height = 22,
        placeholder = L.WM_MAC_NAME_PLACEHOLDER,
    })

    UI:CreateLabel(right, {
        kind = "label",
        text = L.WM_MAC_BODY,
        x = 14,
        y = -84,
        width = 120,
    })
    state.bodyArea = UI:CreateTextArea(right, {
        x = 14,
        y = -100,
        width = innerWidth,
        height = 146,
        maxLetters = 0,
    })
    state.bodyScroll = state.bodyArea.scroll
    state.bodyEdit = state.bodyArea.edit

    state.noteLabel = UI:CreateLabel(right, {
        kind = "secondary",
        color = "muted",
        text = "",
        x = 14,
        y = -252,
        width = innerWidth,
        wrap = true,
    })

    state.quickTitle = UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = L.WM_MAC_QUICK_TITLE,
        x = 14,
        y = -296,
        width = 200,
        wrap = false,
    })
    state.quickHint = UI:CreateLabel(right, {
        kind = "secondary",
        color = "muted",
        text = L.WM_MAC_QUICK_HINT,
        point = "TOPRIGHT",
        relativeTo = right,
        relativePoint = "TOPRIGHT",
        x = -14,
        y = -297,
        width = 320,
        align = "right",
        wrap = false,
    })

    state.quickCategory = "targets"
    state.quickTabs = UI:CreateTabs(right, {
        x = 14,
        y = -322,
        height = 24,
        gap = 4,
        tabs = {
            { id = "targets", label = L.WM_MAC_QUICK_TARGETS },
            { id = "conditions", label = L.WM_MAC_QUICK_CONDITIONS },
            { id = "commands", label = L.WM_MAC_QUICK_COMMANDS },
        },
        onSelect = function(key)
            state.quickCategory = key or "targets"
            RefreshQuickCommands(state)
        end,
    })

    local quickHolder = UI:CreatePanel(right, {
        variant = "transparent",
        width = innerWidth,
        height = 100,
        x = 14,
        y = -350,
    })
    state.quickHolder = quickHolder
    state.quickButtons = {}
    for index = 1, 12 do
        local column = (index - 1) % 3
        local gridRow = math.floor((index - 1) / 3)
        local quickButton = UI:CreateButton(quickHolder, {
            text = "",
            width = QUICK_BUTTON_WIDTH,
            height = QUICK_BUTTON_HEIGHT,
            variant = "default",
            x = column * (QUICK_BUTTON_WIDTH + QUICK_BUTTON_GAP),
            y = -gridRow * (QUICK_BUTTON_HEIGHT + QUICK_BUTTON_GAP),
            onClick = function()
                local entry = state.quickButtons[index]
                if entry and entry.item then
                    InsertQuickSnippet(state, entry.item)
                end
            end,
        })
        state.quickButtons[index] = { button = quickButton, item = nil }
        if UI and type(UI.AttachTooltip) == "function" then
            pcall(UI.AttachTooltip, UI, quickButton, function()
                local entry = state.quickButtons[index]
                if not entry or not entry.item then
                    return nil
                end
                return {
                    title = entry.item.label,
                    description = L.WM_MAC_QUICK_HINT,
                    width = 260,
                }
            end)
        end
    end
    RefreshQuickCommands(state)

    local function CopyEditorBody()
        local body = Trim(state.bodyArea:GetText() or "")
        if body == "" then
            ctx:Print(L.WM_MAC_BODY_REQUIRED)
            return
        end
        CopyBody(ctx, body)
        ctx:Print(L.WM_MAC_COPIED)
    end

    local function CreateCopyButton(x)
        return UI:CreateButton(right, {
            text = L.WM_MAC_BTN_COPY,
            width = 78,
            height = 22,
            variant = "ghost",
            point = "BOTTOMLEFT",
            relativeTo = right,
            relativePoint = "BOTTOMLEFT",
            x = x,
            y = 14,
            onClick = CopyEditorBody,
        })
    end

    if mode == "general" then
        state.saveButton = UI:CreateButton(right, {
            text = L.WM_MAC_BTN_SAVE,
            width = 78,
            height = 22,
            variant = "primary",
            point = "BOTTOMLEFT",
            relativeTo = right,
            relativePoint = "BOTTOMLEFT",
            x = 14,
            y = 14,
            onClick = function()
                local name = Trim(state.nameInput:GetText() or "")
                if name == "" then
                    ctx:Print(L.WM_MAC_NAME_REQUIRED)
                    return
                end
                local body = Trim(state.bodyArea:GetText() or "")
                if body == "" then
                    ctx:Print(L.WM_MAC_BODY_REQUIRED)
                    return
                end
                local editingSlot = state.selectedKind == "general" and state.selectedSlot or nil
                local icon = IconSpec(state.selectedIcon)

                local function Finish(ok, result)
                    if not ok then
                        ctx:Print(string.format(L.WM_MAC_CAT_FAILED, tostring(result or "")))
                        return
                    end
                    local savedSlot = tonumber(result)
                    state.selectedKind = "general"
                    state.selectedSlot = savedSlot
                    state.selectedCommonID = nil
                    state.selectedIcon = icon
                    state.sourceLabel:SetText(savedSlot
                        and string.format(L.WM_MAC_EDITOR_GENERAL_FMT, savedSlot)
                        or L.WM_MAC_EDITOR_NEW)
                    state.detailLabel:SetText(L.WM_MAC_EDITOR_GENERAL_DESC)
                    state.noteLabel:SetText("")
                    EnableButton(state.deleteButton, savedSlot ~= nil)
                    state.nameInput:SetText(name)
                    state.bodyArea:SetText(body)
                    ctx:Print(string.format(L.WM_MAC_SAVED, name))
                    if opts.refresh then
                        opts.refresh()
                    end
                    RequestRefresh()
                end

                local ok, result, existingSlot = SaveGeneralMacro(name, body, icon, editingSlot)
                if ok then
                    Finish(true, result)
                    return
                end
                if result == "exists" then
                    UI:ShowConfirmDialog({
                        title = L.WM_MAC_BTN_SAVE,
                        message = string.format(L.WM_MAC_CAT_OVERWRITE, name),
                        confirmText = L.WM_MAC_CAT_OVERWRITE_ACTION,
                        onConfirm = function()
                            local okOverwrite, overwriteResult = SaveGeneralMacro(name, body, icon, existingSlot)
                            Finish(okOverwrite, overwriteResult)
                        end,
                    })
                    return
                end
                Finish(false, result)
            end,
        })

        state.newButton = UI:CreateButton(right, {
            text = L.WM_MAC_BTN_NEW,
            width = 78,
            height = 22,
            variant = "default",
            point = "BOTTOMLEFT",
            relativeTo = right,
            relativePoint = "BOTTOMLEFT",
            x = 100,
            y = 14,
            onClick = function()
                if opts.clearEditor then
                    opts.clearEditor()
                end
                ctx:Print(L.WM_MAC_NEW_HINT)
            end,
        })

        state.deleteButton = UI:CreateButton(right, {
            text = L.WM_MAC_BTN_DELETE,
            width = 78,
            height = 22,
            variant = "destructive",
            point = "BOTTOMLEFT",
            relativeTo = right,
            relativePoint = "BOTTOMLEFT",
            x = 186,
            y = 14,
            onClick = function()
                local slot = state.selectedKind == "general" and state.selectedSlot or nil
                if not slot then
                    ctx:Print(L.WM_MAC_DELETE_GENERAL_ONLY)
                    return
                end
                local name = Trim(state.nameInput:GetText() or "")
                if name == "" then
                    name = L.WM_MAC_UNNAMED
                end
                UI:ShowConfirmDialog({
                    title = L.WM_MAC_BTN_DELETE,
                    message = name,
                    confirmText = L.WM_MAC_BTN_DELETE,
                    danger = true,
                    onConfirm = function()
                        if type(DeleteMacro) ~= "function" then
                            ctx:Print(string.format(L.WM_MAC_CAT_FAILED, L.WM_MAC_CREATE_FAILED))
                            return
                        end
                        local ok, result = pcall(DeleteMacro, slot)
                        if ok and result ~= false then
                            ctx:Print(string.format(L.WM_MAC_DELETED, name))
                            if opts.clearEditor then
                                opts.clearEditor()
                            end
                            if opts.refresh then
                                opts.refresh()
                            end
                            RequestRefresh()
                        else
                            ctx:Print(string.format(L.WM_MAC_CAT_FAILED, L.WM_MAC_CREATE_FAILED))
                        end
                    end,
                })
            end,
        })
        EnableButton(state.deleteButton, false)
        state.copyButton = CreateCopyButton(272)
    else
        state.importButton = UI:CreateButton(right, {
            text = L.WM_MAC_BTN_IMPORT,
            width = 78,
            height = 22,
            variant = "primary",
            point = "BOTTOMLEFT",
            relativeTo = right,
            relativePoint = "BOTTOMLEFT",
            x = 14,
            y = 14,
            onClick = function()
                local name = Trim(state.nameInput:GetText() or "")
                if name == "" then
                    ctx:Print(L.WM_MAC_NAME_REQUIRED)
                    return
                end
                local body = Trim(state.bodyArea:GetText() or "")
                if body == "" then
                    ctx:Print(L.WM_MAC_BODY_REQUIRED)
                    return
                end
                local icon = IconSpec(state.selectedIcon)

                local function Finish(ok, result)
                    if not ok then
                        ctx:Print(string.format(L.WM_MAC_CAT_FAILED, tostring(result or "")))
                        return
                    end
                    local savedSlot = tonumber(result)
                    state.importedSlot = savedSlot
                    ctx:Print(string.format(L.WM_MAC_IMPORTED, name))
                    if opts.onImported then
                        opts.onImported(savedSlot, name)
                    end
                    RequestRefresh()
                end

                local ok, result, existingSlot = SaveGeneralMacro(name, body, icon, nil)
                if ok then
                    Finish(true, result)
                    return
                end
                if result == "exists" then
                    UI:ShowConfirmDialog({
                        title = L.WM_MAC_BTN_IMPORT,
                        message = string.format(L.WM_MAC_CAT_OVERWRITE, name),
                        confirmText = L.WM_MAC_CAT_OVERWRITE_ACTION,
                        onConfirm = function()
                            local okOverwrite, overwriteResult = SaveGeneralMacro(name, body, icon, existingSlot)
                            Finish(okOverwrite, overwriteResult)
                        end,
                    })
                    return
                end
                Finish(false, result)
            end,
        })
        state.saveButton = state.importButton
        EnableButton(state.importButton, false)
        state.copyButton = CreateCopyButton(100)
    end
end

-- General macros page --------------------------------------------------------

function Views.CreateGeneral(page, ctx)
    local catalog = Catalog()
    local data = Data()
    if not catalog or not data then
        UI:CreateLabel(page, {
            kind = "muted",
            text = T("Macros are unavailable.", "宏数据不可用。"),
            x = 0,
            y = 0,
            width = 440,
        })
        return
    end

    local state = {
        selectedKind = nil,
        selectedSlot = nil,
        selectedCommonID = nil,
        selectedIcon = nil,
        generalEntries = {},
        generalQuery = "",
    }
    page.macrosState = state

    local LoadGeneral, ClearEditor, RefreshGeneral

    local left = UI:CreatePanel(page, {
        variant = "transparent",
        width = LEFT_WIDTH,
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 0, 0 },
            { "BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0 },
        },
    })
    state.leftPanel = left

    state.generalTitle = UI:CreateLabel(left, {
        kind = "sectionTitle",
        text = string.format(L.WM_MAC_GENERAL_TITLE, 0),
        x = 0,
        y = -4,
        width = 138,
        wrap = false,
    })

    state.generalSearch = UI:CreateSearchBox(left, {
        x = 144,
        y = -3,
        width = LEFT_WIDTH - 144,
        height = 22,
        placeholder = L.WM_MAC_FILTER_SEARCH,
        debounce = 0.15,
        onChange = function(text)
            state.generalQuery = tostring(text or "")
            if RefreshGeneral then
                RefreshGeneral()
            end
        end,
    })

    local generalHolder = UI:CreatePanel(left, {
        variant = "transparent",
        width = LEFT_WIDTH,
        anchor = {
            { "TOPLEFT", left, "TOPLEFT", 0, -32 },
            { "BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, 0 },
        },
    })
    state.generalHolder = generalHolder

    state.generalList = UI:CreateList(generalHolder, {
        name = "macros.general.list",
        rowHeight = MACRO_ROW_HEIGHT,
        rowWidth = LEFT_ROW_WIDTH,
        rightInset = LIST_RIGHT_INSET,
        rowBackground = false,
        emptyText = L.WM_MAC_GENERAL_EMPTY,
        emptyX = 6,
        emptyY = -10,
        emptyWidth = LEFT_WIDTH - 32,
        onSelect = function(entry, index)
            if not entry then
                return
            end
            if LoadGeneral then
                LoadGeneral(entry)
            end
            state.generalList:Select(index)
            RefreshMacroCardVisuals(state.generalList)
        end,
        onBind = function(row, entry)
            if not row.card then
                row.card = UI:CreatePanel(row, {
                    variant = "card",
                    width = MACRO_CARD_WIDTH,
                    height = MACRO_CARD_HEIGHT,
                    x = 0,
                    y = -4,
                })
                row.icon = UI:CreateIcon(row.card, {
                    size = 26,
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 10,
                    y = 0,
                })
                row.nameText = UI:CreateLabel(row.card, {
                    kind = "bodyStrong",
                    color = "text",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 46,
                    y = 0,
                    width = MACRO_CARD_WIDTH - 58,
                    wrap = false,
                })
                if row.HookScript then
                    row:HookScript("OnEnter", function(clicked)
                        clicked._macroHovered = true
                        RefreshMacroCardVisuals(state.generalList)
                    end)
                    row:HookScript("OnLeave", function(clicked)
                        clicked._macroHovered = false
                        RefreshMacroCardVisuals(state.generalList)
                    end)
                end
            end
            if entry then
                row.icon:SetIcon(EntryIcon(catalog, entry))
                row.nameText:SetText(tostring(entry.name or L.WM_MAC_UNNAMED))
            else
                row.icon:SetIcon(nil)
                row.nameText:SetText("")
            end
            UpdateMacroCardVisual(row,
                state.generalList and state.generalList.selectedIndex == row.index)
        end,
    })

    CreateEditorPanel(page, ctx, state, {
        mode = "general",
        clearEditor = function()
            if ClearEditor then
                ClearEditor()
            end
        end,
        refresh = function()
            if RefreshGeneral then
                RefreshGeneral()
            end
        end,
    })

    ClearEditor = function()
        state.selectedKind = "new"
        state.selectedSlot = nil
        state.selectedCommonID = nil
        state.selectedIcon = nil
        state.nameInput:SetText("")
        state.bodyArea:SetText("")
        state.sourceLabel:SetText(L.WM_MAC_EDITOR_NEW)
        state.detailLabel:SetText(L.WM_MAC_EDITOR_GENERAL_DESC)
        state.noteLabel:SetText("")
        EnableButton(state.deleteButton, false)
        if state.generalList and state.generalList.Select then
            state.generalList:Select(nil)
            RefreshMacroCardVisuals(state.generalList)
        end
    end

    LoadGeneral = function(entry)
        state.selectedKind = "general"
        state.selectedSlot = entry.slot
        state.selectedCommonID = nil
        state.selectedIcon = EntryIcon(catalog, entry)
        state.nameInput:SetText(entry.name or "")
        state.bodyArea:SetText(entry.body or "")
        state.sourceLabel:SetText(string.format(L.WM_MAC_EDITOR_GENERAL_FMT, entry.slot))
        state.detailLabel:SetText(L.WM_MAC_EDITOR_GENERAL_DESC)
        state.noteLabel:SetText("")
        EnableButton(state.deleteButton, true)
    end

    RefreshGeneral = function()
        local allEntries = GetGeneralMacros()
        local query = string.lower(Trim(state.generalQuery or ""))
        local entries = allEntries
        if query ~= "" then
            entries = {}
            for _, entry in ipairs(allEntries) do
                local name = string.lower(tostring(entry.name or ""))
                local body = string.lower(tostring(entry.body or ""))
                if name:find(query, 1, true) or body:find(query, 1, true) then
                    entries[#entries + 1] = entry
                end
            end
        end
        state.generalEntries = entries
        state.generalTitle:SetText(string.format(L.WM_MAC_GENERAL_TITLE, #entries))
        state.generalList:SetData(entries)
        if state.generalList.empty then
            if #entries == 0 and query ~= "" then
                state.generalList.empty:SetText(L.WM_MAC_CAT_EMPTY)
            else
                state.generalList.empty:SetText(L.WM_MAC_GENERAL_EMPTY)
            end
        end
        local selectedIndex
        if state.selectedKind == "general" and state.selectedSlot then
            for index, entry in ipairs(state.generalEntries) do
                if entry.slot == state.selectedSlot then
                    selectedIndex = index
                    break
                end
            end
            if not selectedIndex then
                state.selectedKind = nil
                state.selectedSlot = nil
            end
        end
        state.generalList:Select(selectedIndex)
        RefreshMacroCardVisuals(state.generalList)
    end

    page.macrosRefresh = function()
        RefreshGeneral()
    end

    page.__wmRefresh = function()
        page.macrosRefresh()
    end

    ClearEditor()
    RefreshGeneral()
    return state
end

-- Common macros page ---------------------------------------------------------

function Views.CreateCommon(page, ctx)
    local catalog = Catalog()
    local data = Data()
    if not catalog or not data then
        UI:CreateLabel(page, {
            kind = "muted",
            text = T("Macros are unavailable.", "宏数据不可用。"),
            x = 0,
            y = 0,
            width = 440,
        })
        return
    end

    local state = {
        selectedKind = nil,
        selectedSlot = nil,
        selectedCommonID = nil,
        selectedIcon = nil,
        classToken = nil,
        commonEntries = {},
    }
    page.macrosState = state

    local LoadCommon, ClearEditor, RefreshCommon

    local left = UI:CreatePanel(page, {
        variant = "transparent",
        width = LEFT_WIDTH,
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 0, 0 },
            { "BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0 },
        },
    })
    state.leftPanel = left

    state.commonTitle = UI:CreateLabel(left, {
        kind = "sectionTitle",
        text = string.format(L.WM_MAC_COMMON_TITLE_FMT, 0),
        x = 0,
        y = -4,
        width = 148,
        wrap = false,
    })

    local classDropdown
    classDropdown = UI:CreateDropdown(left, {
        width = LEFT_WIDTH - 154,
        height = 22,
        x = 154,
        y = -3,
        items = function()
            local items = {
                { value = "", text = T("All", "全部"), selected = state.classToken == nil },
            }
            for _, class in ipairs(data.classes or {}) do
                items[#items + 1] = {
                    value = class.token,
                    text = ns.isZh and class.nameZh or class.nameEn,
                    icon = ClassIconSpec(class.token),
                    selected = state.classToken == class.token,
                }
            end
            return items
        end,
        onChange = function(value)
            state.classToken = (type(value) == "string" and value ~= "") and value or nil
            classDropdown:SetText(L.WM_MAC_CAT_CLASS .. ClassLabel(state.classToken))
            if RefreshCommon then
                RefreshCommon()
            end
        end,
    })
    classDropdown:SetText(L.WM_MAC_CAT_CLASS .. ClassLabel(nil))
    state.classDropdown = classDropdown

    local commonHolder = UI:CreatePanel(left, {
        variant = "transparent",
        width = LEFT_WIDTH,
        anchor = {
            { "TOPLEFT", left, "TOPLEFT", 0, -32 },
            { "BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, 0 },
        },
    })
    state.commonHolder = commonHolder

    state.commonList = UI:CreateList(commonHolder, {
        name = "macros.common.list",
        rowHeight = MACRO_ROW_HEIGHT,
        rowWidth = LEFT_ROW_WIDTH,
        rightInset = LIST_RIGHT_INSET,
        rowBackground = false,
        emptyText = L.WM_MAC_CAT_EMPTY,
        emptyX = 6,
        emptyY = -10,
        emptyWidth = LEFT_WIDTH - 32,
        onSelect = function(entry, index)
            if not entry then
                return
            end
            if LoadCommon then
                LoadCommon(entry)
            end
            state.commonList:Select(index)
            RefreshMacroCardVisuals(state.commonList)
        end,
        onBind = function(row, entry)
            if not row.card then
                row.card = UI:CreatePanel(row, {
                    variant = "card",
                    width = MACRO_CARD_WIDTH,
                    height = MACRO_CARD_HEIGHT,
                    x = 0,
                    y = -4,
                })
                row.icon = UI:CreateIcon(row.card, {
                    size = 26,
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 10,
                    y = 0,
                })
                row.nameText = UI:CreateLabel(row.card, {
                    kind = "bodyStrong",
                    color = "text",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 46,
                    y = 0,
                    width = MACRO_CARD_WIDTH - 58,
                    wrap = false,
                })
                if row.HookScript then
                    row:HookScript("OnEnter", function(clicked)
                        clicked._macroHovered = true
                        RefreshMacroCardVisuals(state.commonList)
                    end)
                    row:HookScript("OnLeave", function(clicked)
                        clicked._macroHovered = false
                        RefreshMacroCardVisuals(state.commonList)
                    end)
                end
            end
            if entry then
                row.icon:SetIcon(EntryIcon(catalog, entry))
                row.nameText:SetText(tostring(entry.name or ""))
            else
                row.icon:SetIcon(nil)
                row.nameText:SetText("")
            end
            UpdateMacroCardVisual(row,
                state.commonList and state.commonList.selectedIndex == row.index)
        end,
    })

    CreateEditorPanel(page, ctx, state, {
        mode = "common",
        clearEditor = function()
            if ClearEditor then
                ClearEditor()
            end
        end,
    })

    ClearEditor = function()
        state.selectedKind = nil
        state.selectedSlot = nil
        state.selectedCommonID = nil
        state.selectedIcon = nil
        state.nameInput:SetText("")
        state.bodyArea:SetText("")
        state.sourceLabel:SetText("")
        state.detailLabel:SetText(L.WM_MAC_CAT_SELECT)
        state.noteLabel:SetText("")
        EnableButton(state.importButton, false)
        if state.commonList and state.commonList.Select then
            state.commonList:Select(nil)
            RefreshMacroCardVisuals(state.commonList)
        end
    end

    LoadCommon = function(entry)
        state.selectedKind = "common"
        state.selectedSlot = nil
        state.selectedCommonID = entry.id
        state.selectedIcon = EntryIcon(catalog, entry)
        state.nameInput:SetText(catalog:GetMacroName(entry))
        state.bodyArea:SetText(catalog:GetBodyText(entry) or "")
        state.sourceLabel:SetText(string.format(L.WM_MAC_EDITOR_COMMON_FMT, CategoryLabel(entry.category)))
        state.detailLabel:SetText(PreviewBody(entry.description or ""))
        local details = {}
        if entry.notes and entry.notes ~= "" then
            details[#details + 1] = L.WM_MAC_CAT_NOTES .. ": " .. tostring(entry.notes)
        end
        local tags = TagsText(entry)
        if tags ~= "" then
            details[#details + 1] = L.WM_MAC_CAT_TAGS .. ": " .. tags
        end
        state.noteLabel:SetText(table.concat(details, "\n"))
        EnableButton(state.importButton, true)
    end

    local function ComputeCommonEntries()
        return catalog:GetFiltered("all", state.classToken, nil, nil)
    end

    RefreshCommon = function()
        state.commonEntries = ComputeCommonEntries()
        state.commonList:SetData(state.commonEntries)
        state.commonTitle:SetText(string.format(L.WM_MAC_COMMON_TITLE_FMT, #state.commonEntries))
        local selectedIndex
        if state.selectedKind == "common" and state.selectedCommonID then
            for index, entry in ipairs(state.commonEntries) do
                if entry.id == state.selectedCommonID then
                    selectedIndex = index
                    break
                end
            end
        end
        state.commonList:Select(selectedIndex)
        RefreshMacroCardVisuals(state.commonList)
    end

    page.macrosRefresh = function()
        RefreshCommon()
    end

    page.__wmRefresh = function()
        page.macrosRefresh()
    end

    ClearEditor()
    RefreshCommon()
    return state
end

function Views.RefreshGeneral(page, ctx)
    if page and page.macrosRefresh then
        page.macrosRefresh()
    end
end

function Views.RefreshCommon(page, ctx)
    if page and page.macrosRefresh then
        page.macrosRefresh()
    end
end

-- Backwards-compatible aliases for callers of the former single workspace.
Views.CreateWorkspace = Views.CreateGeneral
Views.RefreshWorkspace = Views.RefreshGeneral
