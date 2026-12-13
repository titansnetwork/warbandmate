local addonName, ns = ...
local L = ns.L

local SYNC_BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local function CreateEditBox(parent, y, height)
    -- Keep long export strings inside a fixed viewport; a bare multiline
    -- EditBox grows with its text and would push the tab past the window.
    return ns.UI:CreateScrollingEditBox(parent, 0, y, 900, height, SYNC_BACKDROP, true)
end

local function CreateSync(panel)
    ns.UI.Sync = panel

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetText(L.WM_SYNC_SYNC_TITLE)

    local help = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    help:SetPoint("TOPLEFT", 0, -28)
    help:SetWidth(900)
    help:SetJustifyH("LEFT")
    help:SetText(L.WM_SYNC_SYNC_HELP)

    local same = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    same:SetPoint("TOPLEFT", 0, -72)
    same:SetText(L.WM_SYNC_SYNC_SAME_ACCOUNT)
    same:SetTextColor(0.4, 1, 0.6)

    local cross = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    cross:SetPoint("TOPLEFT", 0, -92)
    cross:SetText(L.WM_SYNC_SYNC_CROSS_ACCOUNT)
    cross:SetTextColor(1, 0.82, 0.2)

    local exportButton = ns.UI:CreateButton(panel, L.WM_SYNC_EXPORT, 90, 22, function()
        panel:Generate()
    end)
    exportButton:SetPoint("TOPLEFT", 0, -118)

    panel.exportCount = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.exportCount:SetPoint("LEFT", exportButton, "RIGHT", 10, 0)
    panel.exportCount:SetText("")

    panel.exportBox = CreateEditBox(panel, -146, 126)
    panel.exportBox:SetText(L.WM_SYNC_EXPORT_PLACEHOLDER)

    local copyButton = ns.UI:CreateButton(panel, L.WM_SYNC_COPY, 70, 22, function()
        local text = panel.exportBox:GetText()
        if ns:CopyText(text) then
            ns:Print(L.WM_SYNC_MSG_EXPORT_COPIED)
        else
            panel.exportBox:SetFocus()
            panel.exportBox:HighlightText()
        end
    end)
    copyButton:SetPoint("TOPLEFT", 0, -280)

    local selectButton = ns.UI:CreateButton(panel, L.WM_SYNC_SELECT_ALL, 80, 22, function()
        panel.exportBox:SetFocus()
        panel.exportBox:HighlightText()
    end)
    selectButton:SetPoint("LEFT", copyButton, "RIGHT", 8, 0)

    local importLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    importLabel:SetPoint("TOPLEFT", 0, -314)
    importLabel:SetText(L.WM_SYNC_IMPORT)

    panel.importBox = CreateEditBox(panel, -336, 120)
    panel.importBox:SetText(L.WM_SYNC_IMPORT_PLACEHOLDER)

    -- Import is the primary action: it comes first, the overwrite option
    -- sits behind it, and the result line gets its own row below.
    local importButton = ns.UI:CreateButton(panel, L.WM_SYNC_IMPORT, 110, 22, function()
        if not ns.UI:Throttle("sync:import", 0.8) then
            return
        end
        panel:DoImport()
    end)
    importButton:SetPoint("TOPLEFT", 0, -464)

    panel.overwrite = ns.UI:CreateCheckbox(panel, L.WM_SYNC_OVERWRITE, false, nil)
    panel.overwrite:SetPoint("LEFT", importButton, "RIGHT", 12, 0)

    panel.status = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.status:SetPoint("TOPLEFT", 0, -494)
    panel.status:SetWidth(900)
    panel.status:SetJustifyH("LEFT")
    panel.status:SetText("")

    panel:SetScript("OnShow", function(self)
        self.exportCount:SetText(string.format(L.WM_SHARED_SHOWING_CHARS, ns.Roster:GetCharacterCount()))
    end)

    function panel:Generate()
        if not ns.UI:Throttle("sync:generate", 0.5) then
            return
        end
        local text, count, err = ns.Sync:ExportText()
        if not text then
            panel.exportCount:SetText(err or L.WM_SYNC_MSG_EXPORT_EMPTY)
            return
        end
        panel.exportBox:SetText(text)
        panel.exportBox:SetCursorPosition(0)
        if panel.exportBox.scroll then
            panel.exportBox.scroll:SetVerticalScroll(0)
        end
        panel.exportCount:SetText(string.format(L.WM_SYNC_EXPORT_COUNT, count))
        ns:Print(L.WM_SYNC_MSG_EXPORT_READY)
    end

    function panel:FocusImport()
        panel.importBox:SetFocus()
        panel.importBox:HighlightText()
    end

    function panel:DoImport()
        local text = panel.importBox:GetText()
        if not text or strtrim(text) == "" then
            ns:Print(L.WM_SYNC_MSG_IMPORT_EMPTY)
            return
        end

        local ok, added, updated, skipped, err = ns.Sync:Import(text, panel.overwrite:GetChecked() and true or false)
        if not ok then
            panel.status:SetText(string.format(L.WM_SYNC_MSG_IMPORT_FAILED, tostring(err)))
            panel.status:SetTextColor(1, 0.3, 0.3)
            return
        end

        panel.status:SetText(string.format(L.WM_SYNC_MSG_IMPORT_DONE, added or 0, updated or 0, skipped or 0))
        panel.status:SetTextColor(0.4, 1, 0.6)
        ns:Print(panel.status:GetText())
        panel.importBox:SetText("")
    end
end

ns.UI:RegisterTab("sync", L.WM_UI_TAB_SYNC, CreateSync)
