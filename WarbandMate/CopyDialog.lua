local addonName, ns = ...
local L = ns.L

local CopyDialog = {}
ns.CopyDialog = CopyDialog

local WIDTH = 680
local HEIGHT = 460
local FRAME_NAME = "WarbandMateCopyDialog"

function CopyDialog:Create()
    if self.frame then
        return self.frame
    end

    local frame = ns.UI:CreateViewerWindow(FRAME_NAME, L.WM_COPY_TITLE, WIDTH, HEIGHT, "copy", -58, true)
    local edit = frame.edit
    edit:SetWidth(WIDTH - 70)
    edit:SetHeight(HEIGHT - 110)

    local title = frame.title

    local hint = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    hint:SetWidth(600)
    hint:SetJustifyH("LEFT")
    hint:SetText(L.WM_COPY_HINT)
    frame.hint = hint

    local selectButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    selectButton:SetSize(110, 22)
    selectButton:SetPoint("BOTTOMLEFT", 18, 14)
    selectButton:SetText(L.WM_COPY_SELECT_ALL)
    selectButton:SetScript("OnClick", function()
        edit:SetFocus()
        edit:HighlightText()
    end)
    frame.selectButton = selectButton

    local closeButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    closeButton:SetSize(90, 22)
    closeButton:SetPoint("LEFT", selectButton, "RIGHT", 8, 0)
    closeButton:SetText(L.WM_COPY_CLOSE)
    closeButton:SetScript("OnClick", function()
        frame:Hide()
    end)
    frame.closeButton = closeButton

    frame:Hide()
    self.frame = frame
    return frame
end

function CopyDialog:Show(text, titleText)
    local frame = self:Create()
    if not frame then
        return false
    end

    frame.title:SetText(titleText or L.WM_COPY_TITLE)
    frame.edit:SetText(text or "")

    local lineCount = select(2, (text or ""):gsub("\n", "\n")) + 1
    frame.edit:SetHeight(math.max(HEIGHT - 110, lineCount * 16 + 16))
    frame.scroll:SetVerticalScroll(0)
    frame:Show()
    if frame.Raise then
        frame:Raise()
    end

    frame.edit:SetFocus()
    frame.edit:HighlightText()
    return true
end

function CopyDialog:Hide()
    if self.frame then
        self.frame:Hide()
    end
end
