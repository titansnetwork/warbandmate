local addonName, ns = ...
local L = ns.L

local CopyDialog = {}
ns.CopyDialog = CopyDialog

local BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local WIDTH = 680
local HEIGHT = 460
local FRAME_NAME = "WarbandMateCopyDialog"

function CopyDialog:Create()
    if self.frame then
        return self.frame
    end

    local frame = CreateFrame("Frame", FRAME_NAME, UIParent, "BackdropTemplate")
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetBackdrop(BACKDROP)
    frame:SetBackdropColor(1, 1, 1, 0.97)
    frame:SetBackdropBorderColor(1, 1, 1, 1)
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if ns.Panels then
            ns.Panels:SaveFrame("window", "copy", self)
        end
    end)

    local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -14)
    title:SetText(L.WM_COPY_TITLE)
    frame.title = title

    local hint = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    hint:SetWidth(600)
    hint:SetJustifyH("LEFT")
    hint:SetText(L.WM_COPY_HINT)
    frame.hint = hint

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)

    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 18, -58)
    scroll:SetPoint("BOTTOMRIGHT", -34, 46)

    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject("ChatFontNormal")
    edit:SetWidth(WIDTH - 70)
    edit:SetHeight(HEIGHT - 110)
    edit:SetTextInsets(6, 6, 6, 6)
    edit:SetMaxLetters(0)
    edit:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        frame:Hide()
    end)
    scroll:SetScrollChild(edit)
    frame.edit = edit
    frame.scroll = scroll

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

    table.insert(UISpecialFrames, FRAME_NAME)

    if ns.Panels then
        ns.Panels:RegisterWindow("copy", frame, {
            defaults = { point = "CENTER", x = 0, y = 0, width = WIDTH, height = HEIGHT },
        })
    end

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
