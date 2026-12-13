local addonName, ns = ...
local L = ns.L

local PROFILE_BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

StaticPopupDialogs["WARBANDMATE_LOAD_PROFILE"] = {
    text = L.WM_PROFILE_LOAD_CONFIRM,
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, data)
        local called, ok, result, err = pcall(ns.Profile.LoadSaved, ns.Profile, data)
        if not called then
            ns:Print(tostring(ok))
        elseif ok then
            ns:Print(string.format(L.WM_PROFILE_IMPORT_DONE,
                result.actionBars.applied, result.bindings.applied,
                result.macros.created + result.macros.updated, result.skipped))
        else
            ns:Print(string.format(L.WM_PROFILE_IMPORT_FAILED, tostring(err or result)))
        end
        if ns.UI then
            ns.UI:RequestRefresh()
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["WARBANDMATE_DELETE_SAVED_PROFILE"] = {
    text = L.WM_PROFILE_DELETE_SAVED_CONFIRM,
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, data)
        ns.Profile:DeleteSaved(data)
        if ns.UI then
            ns.UI:RequestRefresh()
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["WARBANDMATE_ROLLBACK_PROFILE"] = {
    text = L.WM_PROFILE_ROLLBACK_CONFIRM,
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, data)
        local called, ok, result, err = pcall(ns.Profile.RestoreBackup, ns.Profile, data)
        if not called then
            ns:Print(tostring(ok))
        elseif ok then
            ns:Print(string.format(L.WM_PROFILE_ROLLBACK_DONE,
                result.actionBars.applied, result.bindings.applied,
                result.macros.created + result.macros.updated, result.skipped))
        else
            ns:Print(string.format(L.WM_PROFILE_IMPORT_FAILED, tostring(err or result)))
        end
        if ns.UI then
            ns.UI:RequestRefresh()
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["WARBANDMATE_DELETE_PROFILE_BACKUP"] = {
    text = L.WM_PROFILE_DELETE_BACKUP_CONFIRM,
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, data)
        ns.Profile:DeleteBackup(data)
        if ns.UI then
            ns.UI:RequestRefresh()
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["WARBANDMATE_RELOAD_PROFILE"] = {
    text = L.WM_PROFILE_RELOAD_CONFIRM,
    button1 = YES,
    button2 = NO,
    OnAccept = function()
        ReloadUI()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

local function CreateEditBox(parent, x, y, width, height, placeholder, multiline)
    local edit
    if multiline ~= false then
        -- Generated profile strings are long; keep them in a fixed viewport so
        -- the tab cannot grow past the main panel.
        edit = ns.UI:CreateScrollingEditBox(parent, x, y, width, height, PROFILE_BACKDROP, true)
        edit.onTextChanged = function(self)
            if self.hint then
                self.hint:SetShown((self:GetText() or "") == "")
            end
        end
    else
        edit = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
        edit:SetSize(width, height)
        edit:SetPoint("TOPLEFT", x, y)
        edit:SetMultiLine(false)
        edit:SetAutoFocus(false)
        edit:SetFontObject("ChatFontNormal")
        edit:SetTextInsets(8, 8, 8, 8)
        edit:SetBackdrop(PROFILE_BACKDROP)
        edit:SetMaxLetters(0)
        edit:SetScript("OnEscapePressed", function(self)
            self:ClearFocus()
        end)
        edit:SetScript("OnTextChanged", function(self)
            if self.hint then
                self.hint:SetShown((self:GetText() or "") == "")
            end
        end)
    end
    if placeholder then
        local hint = (edit.holder or edit):CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        hint:SetPoint("TOPLEFT", 8, -8)
        hint:SetWidth(width - 16)
        hint:SetJustifyH("LEFT")
        hint:SetText(placeholder)
        edit.hint = hint
    end
    return edit
end

local function SetEditText(edit, text)
    edit:SetText(text or "")
    if edit.hint then
        edit.hint:SetShown((text or "") == "")
    end
end

local function CreateCheck(parent, text, checked, x, y, onClick)
    local check = ns.UI:CreateCheckbox(parent, text, checked, onClick)
    check:SetPoint("TOPLEFT", x, y)
    return check
end

local function CreateRow(parent, index, top)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(468, 32)
    row:SetPoint("TOPLEFT", 0, top - (index - 1) * 34)

    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.025 or 0.05)
    row.bg = bg

    local title = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 8, -4)
    title:SetWidth(300)
    title:SetJustifyH("LEFT")
    row.title = title

    local sub = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    sub:SetPoint("TOPLEFT", 8, -18)
    sub:SetWidth(300)
    sub:SetJustifyH("LEFT")
    row.sub = sub

    local right = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    right:SetPoint("TOPRIGHT", -8, -4)
    right:SetWidth(130)
    right:SetJustifyH("RIGHT")
    row.right = right

    return row
end

local function FormatTime(timestamp)
    if not timestamp or timestamp <= 0 then
        return "--"
    end
    return date(L.WM_PROFILE_TIME_FORMAT, timestamp)
end

local function FormatSummary(summary)
    summary = summary or {}
    return string.format(L.WM_PROFILE_BACKUP_SUMMARY,
        summary.actions or 0, summary.bindings or 0, summary.macros or 0)
end

local function FormatCharacter(character)
    if not character then
        return L.WM_PROFILE_PREVIEW_UNKNOWN
    end
    local name = character.name or L.WM_PROFILE_PREVIEW_UNKNOWN
    local realm = character.realm
    if realm and realm ~= "" then
        return name .. "-" .. realm
    end
    return name
end

local function CreateTransferPage(host)
    local page = CreateFrame("Frame", nil, host)
    page:SetAllPoints(host)

    local exportTitle = ns.UI:MakeLabel(page, "sectionTitle", 0, 0)
    exportTitle:SetText(L.WM_PROFILE_EXPORT_TITLE)

    page.exportChecks = {}
    page.exportChecks.actionBars = CreateCheck(page, L.WM_PROFILE_SECTION_ACTIONBARS, true, 0, -28)
    page.exportChecks.bindings = CreateCheck(page, L.WM_PROFILE_SECTION_BINDINGS, true, 0, -52)
    page.exportChecks.macros = CreateCheck(page, L.WM_PROFILE_SECTION_MACROS, true, 0, -76)

    local generate = ns.UI:CreateButton(page, L.WM_PROFILE_GENERATE, 110, 22, function()
        page:Generate()
    end)
    generate:SetPoint("TOPLEFT", 0, -104)

    local copy = ns.UI:CreateButton(page, L.WM_PROFILE_COPY, 70, 22, function()
        page:Copy()
    end)
    copy:SetPoint("LEFT", generate, "RIGHT", 8, 0)

    page.exportBox = CreateEditBox(page, 0, -132, 450, 130, L.WM_PROFILE_EXPORT_PLACEHOLDER, true)

    local nameLabel = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    nameLabel:SetPoint("TOPLEFT", 0, -270)
    nameLabel:SetText(L.WM_PROFILE_SAVE_AS)

    page.nameBox = CreateEditBox(page, 0, -288, 250, 24, L.WM_PROFILE_NAME_PLACEHOLDER, false)

    local save = ns.UI:CreateButton(page, L.WM_PROFILE_SAVE_AS, 110, 22, function()
        page:Save()
    end)
    save:SetPoint("LEFT", page.nameBox, "RIGHT", 10, -1)

    page.exportStatus = page:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    page.exportStatus:SetPoint("TOPLEFT", 0, -320)
    page.exportStatus:SetWidth(450)
    page.exportStatus:SetJustifyH("LEFT")

    local importTitle = ns.UI:MakeLabel(page, "sectionTitle", 480, 0)
    importTitle:SetText(L.WM_PROFILE_IMPORT_TITLE)

    page.importBox = CreateEditBox(page, 480, -28, 450, 120, L.WM_PROFILE_IMPORT_PLACEHOLDER, true)

    page.importChecks = {}
    page.importChecks.actionBars = CreateCheck(page, L.WM_PROFILE_SECTION_ACTIONBARS, true, 480, -160)
    page.importChecks.bindings = CreateCheck(page, L.WM_PROFILE_SECTION_BINDINGS, true, 480, -184)
    page.importChecks.macros = CreateCheck(page, L.WM_PROFILE_SECTION_MACROS, true, 480, -208)

    page.overwriteMacros = CreateCheck(page, L.WM_PROFILE_OVERWRITE_MACROS, false, 480, -232)
    page.clearActions = CreateCheck(page, L.WM_PROFILE_CLEAR_ACTIONS, true, 480, -256)
    page.clearBindings = CreateCheck(page, L.WM_PROFILE_CLEAR_BINDINGS, false, 480, -280)

    local preview = ns.UI:CreateButton(page, L.WM_PROFILE_PREVIEW, 70, 22, function()
        page:Preview()
    end)
    preview:SetPoint("TOPLEFT", 480, -308)

    local import = ns.UI:CreateButton(page, L.WM_PROFILE_IMPORT, 80, 22, function()
        page:DoImport()
    end)
    import:SetPoint("LEFT", preview, "RIGHT", 8, 0)

    local reload = ns.UI:CreateButton(page, L.WM_PROFILE_RELOAD, 100, 22, function()
        if InCombatLockdown() then
            ns:Print(L.WM_PROFILE_COMBAT)
            return
        end
        StaticPopup_Show("WARBANDMATE_RELOAD_PROFILE")
    end)
    reload:SetPoint("LEFT", import, "RIGHT", 8, 0)

    page.importStatus = page:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    page.importStatus:SetPoint("TOPLEFT", 480, -342)
    page.importStatus:SetWidth(450)
    page.importStatus:SetJustifyH("LEFT")

    local warning = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    warning:SetPoint("TOPLEFT", 480, -372)
    warning:SetWidth(450)
    warning:SetJustifyH("LEFT")
    warning:SetText(L.WM_PROFILE_MACRO_WARNING)

    function page:GetSections()
        return {
            actionBars = self.exportChecks.actionBars:GetChecked() and true or false,
            bindings = self.exportChecks.bindings:GetChecked() and true or false,
            macros = self.exportChecks.macros:GetChecked() and true or false,
        }
    end

    function page:GetImportSections()
        return {
            actionBars = self.importChecks.actionBars:GetChecked() and true or false,
            bindings = self.importChecks.bindings:GetChecked() and true or false,
            macros = self.importChecks.macros:GetChecked() and true or false,
        }
    end

    function page:Generate()
        if ns.UI and not ns.UI:Throttle("profile:generate", 0.5) then
            return
        end
        local ok, text, summary, err = pcall(ns.Profile.ExportText, ns.Profile, self:GetSections())
        if not ok then
            self.exportStatus:SetTextColor(1, 0.35, 0.35)
            self.exportStatus:SetText(tostring(text))
            return
        end
        if not text then
            self.exportStatus:SetTextColor(1, 0.35, 0.35)
            self.exportStatus:SetText(tostring(err or L.WM_PROFILE_EXPORT_FAILED))
            return
        end
        SetEditText(self.exportBox, text)
        self.exportBox:SetCursorPosition(0)
        if self.exportBox.scroll then
            self.exportBox.scroll:SetVerticalScroll(0)
        end
        self.exportStatus:SetTextColor(0.4, 1, 0.6)
        local message = string.format(L.WM_PROFILE_EXPORT_READY,
            summary.actions or 0, summary.bindings or 0, summary.macros or 0)
        self.exportStatus:SetText(message)
        ns:Print(message)
    end

    function page:Copy()
        local text = self.exportBox:GetText()
        if not text or strtrim(text) == "" then
            self.exportStatus:SetTextColor(1, 0.35, 0.35)
            self.exportStatus:SetText(L.WM_PROFILE_EXPORT_EMPTY)
            return
        end
        if ns:CopyText(text) then
            self.exportStatus:SetTextColor(0.4, 1, 0.6)
            self.exportStatus:SetText(L.WM_SHARED_MSG_COPIED)
        else
            self.exportBox:SetFocus()
            self.exportBox:HighlightText()
        end
    end

    function page:Save()
        if ns.UI and not ns.UI:Throttle("profile:save", 0.6) then
            return
        end
        local name = strtrim(self.nameBox:GetText() or "")
        if name == "" then
            name = string.format("%s %d", L.WM_PROFILE_SUBTAB_SAVED, #ns.Profile:GetSavedProfiles() + 1)
        end
        local ok, record, err = pcall(ns.Profile.SaveCurrent, ns.Profile, name, self:GetSections())
        if not ok then
            self.exportStatus:SetTextColor(1, 0.35, 0.35)
            self.exportStatus:SetText(tostring(record))
            return
        end
        if not record then
            self.exportStatus:SetTextColor(1, 0.35, 0.35)
            self.exportStatus:SetText(tostring(err or L.WM_PROFILE_COMBAT))
            return
        end
        SetEditText(self.nameBox, "")
        self.exportStatus:SetTextColor(0.4, 1, 0.6)
        self.exportStatus:SetText(string.format(L.WM_PROFILE_SAVED, name))
        ns:Print(string.format(L.WM_PROFILE_SAVED, name))
        if ns.UI then
            ns.UI:RequestRefresh()
        end
    end

    function page:Preview()
        local text = self.importBox:GetText()
        if not text or strtrim(text) == "" then
            self.importStatus:SetTextColor(1, 0.35, 0.35)
            self.importStatus:SetText(L.WM_PROFILE_IMPORT_EMPTY)
            return
        end
        local ok, payload, summary, err = pcall(ns.Profile.Inspect, ns.Profile, text)
        if not ok then
            self.importStatus:SetTextColor(1, 0.35, 0.35)
            self.importStatus:SetText(tostring(payload))
            return
        end
        if not payload then
            self.importStatus:SetTextColor(1, 0.35, 0.35)
            self.importStatus:SetText(tostring(err or L.WM_PROFILE_IMPORT_BAD))
            return
        end
        self.importStatus:SetTextColor(0.4, 1, 0.6)
        self.importStatus:SetText(string.format(L.WM_PROFILE_PREVIEW_FORMAT,
            FormatCharacter(summary.character),
            summary.actions or 0, summary.bindings or 0, summary.macros or 0))
    end

    function page:DoImport()
        local text = self.importBox:GetText()
        if not text or strtrim(text) == "" then
            self.importStatus:SetTextColor(1, 0.35, 0.35)
            self.importStatus:SetText(L.WM_PROFILE_IMPORT_EMPTY)
            return
        end
        local options = self:GetImportSections()
        options.overwriteMacros = self.overwriteMacros:GetChecked() and true or false
        options.clearActionBars = self.clearActions:GetChecked() and true or false
        options.clearBindings = self.clearBindings:GetChecked() and true or false
        local called, ok, result, err = pcall(ns.Profile.ImportText, ns.Profile, text, options)
        if not called then
            self.importStatus:SetTextColor(1, 0.35, 0.35)
            self.importStatus:SetText(string.format(L.WM_PROFILE_IMPORT_FAILED, tostring(ok)))
            return
        end
        if not ok then
            self.importStatus:SetTextColor(1, 0.35, 0.35)
            self.importStatus:SetText(string.format(L.WM_PROFILE_IMPORT_FAILED,
                tostring(err or result or L.WM_PROFILE_IMPORT_BAD)))
            return
        end
        local message = string.format(L.WM_PROFILE_IMPORT_DONE,
            result.actionBars.applied or 0,
            result.bindings.applied or 0,
            (result.macros.created or 0) + (result.macros.updated or 0),
            result.skipped or 0)
        self.importStatus:SetTextColor(0.4, 1, 0.6)
        self.importStatus:SetText(message)
        ns:Print(message)
    end

    page.Refresh = function()
    end

    return page
end

local function CreateSavedPage(host)
    local page = CreateFrame("Frame", nil, host)
    page:SetAllPoints(host)

    local title = ns.UI:MakeLabel(page, "sectionTitle", 0, 0)
    title:SetText(L.WM_PROFILE_SAVED_TITLE)

    local list = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
    list:SetPoint("TOPLEFT", 0, -28)
    list:SetSize(468, 426)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(self, delta)
        local maxScroll = math.max(0, self:GetVerticalScrollRange() or 0)
        local value = (self:GetVerticalScroll() or 0) - delta * ns.UI.Style.spacing.listRowPitchDouble * 3
        self:SetVerticalScroll(math.min(maxScroll, math.max(0, value)))
    end)
    local listContent = CreateFrame("Frame", nil, list)
    listContent:SetSize(468, 1)
    list:SetScrollChild(listContent)
    page.list = list
    page.listContent = listContent

    page.rows = {}
    local function EnsureSavedRows(count)
        while #page.rows < count do
            local row = CreateRow(listContent, #page.rows + 1, 0)
            row:SetScript("OnClick", function(self)
                if self.entry then
                    page.selectedId = self.entry.id
                    page:Refresh()
                end
            end)
            row:SetScript("OnMouseWheel", function(self, delta)
                local maxScroll = math.max(0, list:GetVerticalScrollRange() or 0)
                local value = (list:GetVerticalScroll() or 0) - delta * ns.UI.Style.spacing.listRowPitchDouble * 3
                list:SetVerticalScroll(math.min(maxScroll, math.max(0, value)))
            end)
            page.rows[#page.rows + 1] = row
        end
    end
    page.EnsureRows = EnsureSavedRows

    local detail = CreateFrame("Frame", nil, page, "BackdropTemplate")
    detail:SetPoint("TOPLEFT", 492, -28)
    detail:SetSize(456, 426)
    detail:SetBackdrop(PROFILE_BACKDROP)
    page.detail = detail

    page.empty = detail:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    page.empty:SetPoint("CENTER", 0, 30)
    page.empty:SetText(L.WM_PROFILE_NO_SAVED)

    page.detailName = detail:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    page.detailName:SetPoint("TOPLEFT", 14, -14)
    page.detailName:SetWidth(420)
    page.detailName:SetJustifyH("LEFT")

    page.detailMeta = detail:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    page.detailMeta:SetPoint("TOPLEFT", 14, -44)
    page.detailMeta:SetWidth(420)
    page.detailMeta:SetJustifyH("LEFT")

    page.detailSummary = detail:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    page.detailSummary:SetPoint("TOPLEFT", 14, -90)
    page.detailSummary:SetWidth(420)
    page.detailSummary:SetJustifyH("LEFT")

    page.loadButton = ns.UI:CreateButton(detail, L.WM_PROFILE_LOAD, 80, 22, function()
        local record = page.selected
        if record then
            StaticPopup_Show("WARBANDMATE_LOAD_PROFILE", record.name, nil, record.id)
        end
    end)
    page.loadButton:SetPoint("BOTTOMLEFT", 14, 14)

    page.exportButton = ns.UI:CreateButton(detail, L.WM_PROFILE_EXPORT_SELECTED, 80, 22, function()
        local record = page.selected
        if not record then
            return
        end
        local text, err = ns.Profile:ExportSaved(record.id)
        if text then
            ns:CopyText(text)
            ns:Print(L.WM_SHARED_MSG_COPIED)
        else
            ns:Print(tostring(err or L.WM_PROFILE_EXPORT_FAILED))
        end
    end)
    page.exportButton:SetPoint("LEFT", page.loadButton, "RIGHT", 8, 0)

    page.deleteButton = ns.UI:CreateButton(detail, L.WM_PROFILE_DELETE, 80, 22, function()
        local record = page.selected
        if record then
            StaticPopup_Show("WARBANDMATE_DELETE_SAVED_PROFILE", record.name, nil, record.id)
        end
    end)
    page.deleteButton:SetPoint("LEFT", page.exportButton, "RIGHT", 8, 0)

    page.templateButton = ns.UI:CreateButton(detail, L.WM_PROFILE_TEMPLATE_SET, 130, 22, function()
        local record = page.selected
        if record and ns.Profile:MarkAsTemplate(record.id) then
            ns:Print(string.format(L.WM_PROFILE_TEMPLATE_META, ns.Data:GetClassName(nil, record.templateClass)))
            page:Refresh()
        end
    end)
    page.templateButton:SetPoint("LEFT", page.deleteButton, "RIGHT", 8, 0)

    page.selectedId = nil
    page.selected = nil

    function page:UpdateDetail(record)
        self.selected = record
        if not record then
            self.empty:Show()
            self.detailName:SetText("")
            self.detailMeta:SetText("")
            self.detailSummary:SetText("")
            self.loadButton:Hide()
            self.exportButton:Hide()
            self.deleteButton:Hide()
            self.templateButton:Hide()
            return
        end
        self.empty:Hide()
        self.detailName:SetText(record.name or "?")
        local meta = string.format("%s\n%s",
            FormatTime(record.time), FormatCharacter(record.character))
        if record.isTemplate then
            meta = meta .. "\n" .. string.format(L.WM_PROFILE_TEMPLATE_META,
                ns.Data:GetClassName(nil, record.templateClass))
        end
        self.detailMeta:SetText(meta)
        self.detailSummary:SetText(FormatSummary(record.summary))
        self.loadButton:Show()
        self.exportButton:Show()
        self.deleteButton:Show()
        self.templateButton:SetEnabled(not record.isTemplate)
        self.templateButton:Show()
    end

    function page:Refresh()
        local saved = ns.Profile:GetSavedProfiles()
        local rowCount = math.min(#saved, 40)
        self:EnsureRows(rowCount)
        self.listContent:SetHeight(math.max(1, rowCount * ns.UI.Style.spacing.listRowPitchDouble))
        local maxScroll = math.max(0, self.list:GetVerticalScrollRange() or 0)
        if (self.list:GetVerticalScroll() or 0) > maxScroll then
            self.list:SetVerticalScroll(maxScroll)
        end

        local selectedFound = false
        for index = 1, #saved do
            if self.selectedId and saved[index].id == self.selectedId then
                selectedFound = true
                break
            end
        end
        if not selectedFound then
            self.selectedId = saved[1] and saved[1].id or nil
        end

        for index, row in ipairs(self.rows) do
            local record = saved[index]
            if record then
                row.entry = record
                row.title:SetText(record.name or "?")
                row.sub:SetText(FormatSummary(record.summary))
                row.right:SetText(FormatTime(record.time) .. (record.isTemplate and (" · " .. L.WM_PROFILE_TEMPLATE_BADGE) or ""))
                if record.id == self.selectedId then
                    row.bg:SetColorTexture(0.2, 0.7, 0.45, 0.18)
                else
                    row.bg:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.025 or 0.05)
                end
                row:Show()
            else
                row.entry = nil
                row:Hide()
            end
        end

        self:UpdateDetail(ns.Profile:GetSaved(self.selectedId))
    end

    return page
end

local function CreateBackupsPage(host)
    local page = CreateFrame("Frame", nil, host)
    page:SetAllPoints(host)

    local title = ns.UI:MakeLabel(page, "sectionTitle", 0, 0)
    title:SetText(L.WM_PROFILE_BACKUP_TITLE)

    local settings = ns.Profile:GetSettings()

    page.autoBackup = CreateCheck(page, L.WM_PROFILE_AUTO_BACKUP, settings.autoBackup ~= false, 0, -28, function(_, checked)
        ns.Profile:GetSettings().autoBackup = checked and true or false
    end)
    page.autoBackupLogin = CreateCheck(page, L.WM_PROFILE_AUTO_BACKUP_LOGIN, settings.autoBackupOnLogin == true, 0, -52, function(_, checked)
        ns.Profile:GetSettings().autoBackupOnLogin = checked and true or false
    end)

    local backupNow = ns.UI:CreateButton(page, L.WM_PROFILE_BACKUP_NOW, 110, 22, function()
        local ok, record, err = pcall(ns.Profile.CreateBackup, ns.Profile, L.WM_PROFILE_REASON_MANUAL)
        if not ok then
            ns:Print(tostring(record))
        elseif record then
            ns:Print(L.WM_PROFILE_BACKUP_CREATED)
        else
            ns:Print(tostring(err or L.WM_PROFILE_COMBAT))
        end
        page:Refresh()
    end)
    backupNow:SetPoint("TOPLEFT", 300, -50)

    local list = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
    list:SetPoint("TOPLEFT", 0, -88)
    list:SetSize(468, 366)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(self, delta)
        local maxScroll = math.max(0, self:GetVerticalScrollRange() or 0)
        local value = (self:GetVerticalScroll() or 0) - delta * ns.UI.Style.spacing.listRowPitchDouble * 3
        self:SetVerticalScroll(math.min(maxScroll, math.max(0, value)))
    end)
    local listContent = CreateFrame("Frame", nil, list)
    listContent:SetSize(468, 1)
    list:SetScrollChild(listContent)
    page.list = list
    page.listContent = listContent

    page.rows = {}
    local function EnsureBackupRows(count)
        while #page.rows < count do
            local row = CreateRow(listContent, #page.rows + 1, 0)
            row:SetScript("OnClick", function(self)
                if self.entry then
                    page.selectedId = self.entry.id
                    page:Refresh()
                end
            end)
            row:SetScript("OnMouseWheel", function(self, delta)
                local maxScroll = math.max(0, list:GetVerticalScrollRange() or 0)
                local value = (list:GetVerticalScroll() or 0) - delta * ns.UI.Style.spacing.listRowPitchDouble * 3
                list:SetVerticalScroll(math.min(maxScroll, math.max(0, value)))
            end)
            page.rows[#page.rows + 1] = row
        end
    end
    page.EnsureRows = EnsureBackupRows

    local detail = CreateFrame("Frame", nil, page, "BackdropTemplate")
    detail:SetPoint("TOPLEFT", 492, -88)
    detail:SetSize(456, 366)
    detail:SetBackdrop(PROFILE_BACKDROP)
    page.detail = detail

    page.empty = detail:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    page.empty:SetPoint("CENTER", 0, 30)
    page.empty:SetText(L.WM_PROFILE_NO_BACKUPS)

    page.detailName = detail:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    page.detailName:SetPoint("TOPLEFT", 14, -14)
    page.detailName:SetWidth(420)
    page.detailName:SetJustifyH("LEFT")

    page.detailMeta = detail:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    page.detailMeta:SetPoint("TOPLEFT", 14, -44)
    page.detailMeta:SetWidth(420)
    page.detailMeta:SetJustifyH("LEFT")

    page.detailSummary = detail:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    page.detailSummary:SetPoint("TOPLEFT", 14, -96)
    page.detailSummary:SetWidth(420)
    page.detailSummary:SetJustifyH("LEFT")

    page.rollbackButton = ns.UI:CreateButton(detail, L.WM_PROFILE_ROLLBACK, 90, 22, function()
        local record = page.selected
        if record then
            StaticPopup_Show("WARBANDMATE_ROLLBACK_PROFILE", FormatTime(record.time), nil, record.id)
        end
    end)
    page.rollbackButton:SetPoint("BOTTOMLEFT", 14, 14)

    page.deleteButton = ns.UI:CreateButton(detail, L.WM_PROFILE_DELETE, 80, 22, function()
        local record = page.selected
        if record then
            StaticPopup_Show("WARBANDMATE_DELETE_PROFILE_BACKUP", FormatTime(record.time), nil, record.id)
        end
    end)
    page.deleteButton:SetPoint("LEFT", page.rollbackButton, "RIGHT", 8, 0)

    page.page = 1
    page.pageSize = nil
    page.selectedId = nil
    page.selected = nil

    function page:UpdateDetail(record)
        self.selected = record
        if not record then
            self.empty:Show()
            self.detailName:SetText("")
            self.detailMeta:SetText("")
            self.detailSummary:SetText("")
            self.rollbackButton:Hide()
            self.deleteButton:Hide()
            return
        end
        self.empty:Hide()
        self.detailName:SetText(FormatTime(record.time))
        self.detailMeta:SetText(string.format("%s\n%s",
            tostring(record.reason or "?"), FormatCharacter(record.character)))
        self.detailSummary:SetText(FormatSummary(record.summary))
        self.rollbackButton:Show()
        self.deleteButton:Show()
    end

    function page:Refresh()
        local settingsNow = ns.Profile:GetSettings()
        self.autoBackup:SetChecked(settingsNow.autoBackup ~= false)
        self.autoBackupLogin:SetChecked(settingsNow.autoBackupOnLogin == true)

        local backups = ns.Profile:GetBackups()
        local rowCount = math.min(#backups, 40)
        self:EnsureRows(rowCount)
        self.listContent:SetHeight(math.max(1, rowCount * ns.UI.Style.spacing.listRowPitchDouble))
        local maxScroll = math.max(0, self.list:GetVerticalScrollRange() or 0)
        if (self.list:GetVerticalScroll() or 0) > maxScroll then
            self.list:SetVerticalScroll(maxScroll)
        end

        local selectedFound = false
        for index = 1, #backups do
            if self.selectedId and backups[index].id == self.selectedId then
                selectedFound = true
                break
            end
        end
        if not selectedFound then
            self.selectedId = backups[1] and backups[1].id or nil
        end

        for index, row in ipairs(self.rows) do
            local record = backups[index]
            if record then
                row.entry = record
                row.title:SetText(FormatTime(record.time))
                row.sub:SetText(tostring(record.reason or "?") .. " · " .. FormatCharacter(record.character))
                row.right:SetText(FormatSummary(record.summary))
                if record.id == self.selectedId then
                    row.bg:SetColorTexture(0.2, 0.7, 0.45, 0.18)
                else
                    row.bg:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.025 or 0.05)
                end
                row:Show()
            else
                row.entry = nil
                row:Hide()
            end
        end

        self:UpdateDetail(ns.Profile:GetBackup(self.selectedId))
    end

    return page
end

local function CreateProfile(panel)
    ns.UI.Profile = panel

    local title = ns.UI:MakeLabel(panel, "sectionTitle", 0, 0)
    title:SetText(L.WM_PROFILE_TITLE)

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    subtitle:SetPoint("TOPLEFT", 0, -26)
    subtitle:SetWidth(940)
    subtitle:SetJustifyH("LEFT")
    subtitle:SetText(L.WM_PROFILE_SUBTITLE)

    local host = CreateFrame("Frame", nil, panel)
    host:SetPoint("TOPLEFT", 0, -84)
    host:SetSize(964, 456)

    panel.pages = {
        transfer = CreateTransferPage(host),
        saved = CreateSavedPage(host),
        backups = CreateBackupsPage(host),
    }
    panel.pageOrder = { "transfer", "saved", "backups" }
    panel.subtabs = {}
    panel.subtab = "transfer"

    local previous
    local labels = {
        transfer = L.WM_PROFILE_SUBTAB_TRANSFER,
        saved = L.WM_PROFILE_SUBTAB_SAVED,
        backups = L.WM_PROFILE_SUBTAB_BACKUPS,
    }
    for _, key in ipairs(panel.pageOrder) do
        local button = ns.UI:CreateButton(panel, labels[key], 110, 22, function()
            panel:ShowSubtab(key)
        end)
        if previous then
            button:SetPoint("LEFT", previous, "RIGHT", 6, 0)
        else
            button:SetPoint("TOPLEFT", 0, -52)
        end
        panel.subtabs[key] = button
        previous = button
    end

    function panel:ShowSubtab(key)
        self.subtab = key
        for id, page in pairs(self.pages) do
            page:SetShown(id == key)
        end
        for id, button in pairs(self.subtabs) do
            button:SetButtonState(id == key and "PUSHED" or "NORMAL")
        end
        local page = self.pages[key]
        if page and page.Refresh then
            page:Refresh()
        end
    end

    panel.refresh = function(self)
        local page = self.pages[self.subtab]
        if page and page.Refresh then
            page:Refresh()
        end
    end

    panel:SetScript("OnShow", function(self)
        self:ShowSubtab(self.subtab)
    end)

    panel:ShowSubtab("transfer")
end

ns.UI.CreateProfilePanel = CreateProfile
