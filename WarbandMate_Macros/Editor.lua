local addonName, ns = ...
local L = ns.L

local Editor = {}
ns.MacroEditor = Editor

local BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local function EscapePipes(text)
    return text:gsub("|", "||")
end

local function HighlightLine(line)
    local text = EscapePipes(line)
    if text:match("^%s*#show") then
        return "|cffffd100" .. text .. "|r"
    end
    if text:match("^%s*#") then
        return "|cff808080" .. text .. "|r"
    end
    text = text:gsub("(/%a[%w]*)", "|cff66ccff%1|r")
    text = text:gsub("(%[[^%]]*%])", "|cff66ff99%1|r")
    text = text:gsub("(@%a[%w]*)", "|cffff9933%1|r")
    return text
end

local function Highlight(text)
    local lines = {}
    local source = tostring(text or "") .. "\n"
    for line in source:gmatch("([^\n]*)\n") do
        lines[#lines + 1] = HighlightLine(line)
    end
    return table.concat(lines, "\n")
end

local function CountLines(text)
    return select(2, tostring(text or ""):gsub("\n", "\n")) + 1
end

StaticPopupDialogs["WARBANDMATE_OVERWRITE_MACRO_EDITOR"] = {
    text = L.WM_MACROS_OVERWRITE,
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, data)
        if data and data.entry and ns.MacroEditor then
            ns.MacroEditor:CreateEntry(data.entry, true)
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

function Editor:GetPanels()
    return WarbandMateAPI and WarbandMateAPI.GetPanels and WarbandMateAPI:GetPanels() or nil
end

function Editor:SavePosition()
    if not self.frame then
        return
    end
    local panels = self:GetPanels()
    if panels then
        panels:SaveFrame("window", "macroEditor", self.frame)
        return
    end
    if not ns.db then
        return
    end
    local point, _, _, x, y = self.frame:GetPoint(1)
    ns.db.editor.point = point or "CENTER"
    ns.db.editor.x = x or 0
    ns.db.editor.y = y or 0
end

function Editor:ApplyPosition()
    if not self.frame then
        return
    end
    local panels = self:GetPanels()
    if panels then
        panels:ApplyWindow("macroEditor")
        return
    end
    if not ns.db then
        return
    end
    local saved = ns.db.editor or {}
    self.frame:ClearAllPoints()
    self.frame:SetPoint(saved.point or "CENTER", UIParent, saved.point or "CENTER", saved.x or 0, saved.y or 0)
end

function Editor:UpdateText(text)
    if not self.frame then
        return
    end

    local length = #(text or "")
    self.count:SetText(string.format(L.WM_MACROS_EDITOR_COUNT, length))
    if length > 255 then
        self.count:SetText(L.WM_MACROS_EDITOR_TOO_LONG .. " (" .. length .. ")")
        self.count:SetTextColor(1, 0.25, 0.25)
    else
        self.count:SetTextColor(0.8, 0.8, 0.8)
    end

    self.preview:SetText(Highlight(text))
    self.previewChild:SetHeight(math.max(1, CountLines(text) * 16 + 24))

    local height = math.max(320, CountLines(text) * 16 + 16)
    if self.bodyBox:GetHeight() ~= height then
        self.bodyBox:SetHeight(height)
    end
end

function Editor:CreateEntry(entry, overwrite)
    local ok, result, action = ns.Macros:Create(entry, overwrite)
    if ok then
        local message = action == "updated"
            and string.format(L.WM_MACROS_UPDATED, ns.Macros:GetMacroName(entry))
            or string.format(L.WM_MACROS_CREATED, ns.Macros:GetMacroName(entry))
        ns:Print(message)
        if ns.UI and ns.UI.Macros and ns.UI.Macros.Refresh then
            ns.UI.Macros:Refresh()
        end
    else
        ns:Print(string.format(L.WM_MACROS_CREATE_FAILED, tostring(result or L.WM_MACROS_CREATE_FAILED)))
    end
end

function Editor:CreateFromEditor()
    if StaticPopup_Visible and StaticPopup_Visible("WARBANDMATE_OVERWRITE_MACRO_EDITOR") then
        return
    end
    local name = strtrim(self.nameBox:GetText() or "")
    local body = self.bodyBox:GetText() or ""
    if name == "" or body == "" then
        ns:Print(L.WM_MACROS_EDITOR_EMPTY)
        return
    end

    local entry = {
        id = "editor",
        name = name,
        macroName = name,
        body = body,
        icon = self.entry and self.entry.icon or "INV_Misc_QuestionMark",
    }

    local existing = ns.Macros:FindExisting(entry)
    if existing then
        StaticPopup_Show("WARBANDMATE_OVERWRITE_MACRO_EDITOR", name, nil, { entry = entry })
    else
        self:CreateEntry(entry, false)
    end
end

function Editor:InsertSnippet(text)
    if not self.bodyBox then
        return
    end
    if self.bodyBox.Insert then
        self.bodyBox:Insert(text)
    else
        self.bodyBox:SetText((self.bodyBox:GetText() or "") .. text)
    end
    self:UpdateText(self.bodyBox:GetText())
end

function Editor:CreateFrame()
    if self.frame then
        return self.frame
    end

    local UI = WarbandMateAPI:GetUI()
    if not UI then
        return nil
    end

    local frame = CreateFrame("Frame", "WarbandMateMacroEditorFrame", UIParent, "BackdropTemplate")
    frame:SetSize(720, 540)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetBackdrop(BACKDROP)
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(mover)
        mover:StopMovingOrSizing()
        Editor:SavePosition()
    end)

    local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 18, -14)
    title:SetText(L.WM_MACROS_EDITOR_TITLE)

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function()
        frame:Hide()
    end)

    local nameLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    nameLabel:SetPoint("TOPLEFT", 18, -46)
    nameLabel:SetText(L.WM_MACROS_EDITOR_NAME)

    local nameBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    nameBox:SetSize(330, 24)
    nameBox:SetPoint("TOPLEFT", 18, -66)
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(48)
    frame.nameBox = nameBox
    self.nameBox = nameBox

    local bodyLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    bodyLabel:SetPoint("TOPLEFT", 18, -100)
    bodyLabel:SetText(L.WM_MACROS_EDITOR_BODY)

    local snippetLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    snippetLabel:SetPoint("TOPLEFT", 18, -122)
    snippetLabel:SetText(L.WM_MACROS_EDITOR_SNIPPETS)

    local snippets = {
        { text = "#showtooltip", insert = "#showtooltip\n" },
        { text = "/cast", insert = "/cast " },
        { text = "[mod:shift]", insert = "[mod:shift] " },
        { text = "[target=]", insert = "[target=] " },
        { text = "/stopcasting", insert = "/stopcasting\n" },
        { text = "/use 13", insert = "/use 13\n" },
    }
    local snippetX = 116
    for _, snippet in ipairs(snippets) do
        local button = UI:CreateButton(frame, snippet.text, 82, 20, function()
            Editor:InsertSnippet(snippet.insert)
        end)
        button:SetPoint("TOPLEFT", snippetX, -118)
        snippetX = snippetX + 86
    end

    local bodyScroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    bodyScroll:SetPoint("TOPLEFT", 18, -146)
    bodyScroll:SetSize(400, 320)

    local bodyBox = CreateFrame("EditBox", nil, bodyScroll)
    bodyBox:SetMultiLine(true)
    bodyBox:SetAutoFocus(false)
    bodyBox:SetFontObject("ChatFontNormal")
    bodyBox:SetWidth(370)
    bodyBox:SetHeight(320)
    bodyBox:SetTextInsets(6, 6, 6, 6)
    bodyBox:SetMaxLetters(0)
    bodyBox:SetScript("OnTextChanged", function(box)
        Editor:UpdateText(box:GetText())
    end)
    bodyScroll:SetScrollChild(bodyBox)
    self.bodyBox = bodyBox

    local previewLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    previewLabel:SetPoint("TOPLEFT", 438, -100)
    previewLabel:SetText(L.WM_MACROS_EDITOR_PREVIEW)

    local previewScroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    previewScroll:SetPoint("TOPLEFT", 438, -122)
    previewScroll:SetSize(250, 344)

    local previewChild = CreateFrame("Frame", nil, previewScroll)
    previewChild:SetWidth(228)
    previewChild:SetHeight(1)

    local preview = previewChild:CreateFontString(nil, "ARTWORK", "ChatFontNormal")
    preview:SetPoint("TOPLEFT", 0, 0)
    preview:SetWidth(228)
    preview:SetJustifyH("LEFT")
    previewScroll:SetScrollChild(previewChild)
    self.preview = preview
    self.previewChild = previewChild

    local count = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    count:SetPoint("TOPLEFT", 18, -476)
    count:SetText("")
    self.count = count

    local copyButton = UI:CreateButton(frame, L.WM_MACROS_COPY, 110, 22, function()
        local text = bodyBox:GetText() or ""
        if text ~= "" and WarbandMateAPI:CopyText(text) then
            ns:Print(L.WM_MACROS_COPIED)
        end
    end)
    copyButton:SetPoint("BOTTOMLEFT", 18, 16)

    local createButton = UI:CreateButton(frame, L.WM_MACROS_CREATE, 110, 22, function()
        Editor:CreateFromEditor()
    end)
    createButton:SetPoint("LEFT", copyButton, "RIGHT", 8, 0)

    local closeButton = UI:CreateButton(frame, L.WM_MACROS_EDITOR_CLOSE, 90, 22, function()
        frame:Hide()
    end)
    closeButton:SetPoint("BOTTOMRIGHT", -18, 16)

    table.insert(UISpecialFrames, "WarbandMateMacroEditorFrame")

    local panels = self:GetPanels()
    if panels then
        panels:RegisterWindow("macroEditor", frame, {
            legacy = ns.db and ns.db.editor or nil,
            defaults = { point = "CENTER", x = 0, y = 0, width = 720, height = 540 },
        })
    end

    self.frame = frame
    frame:Hide()
    return frame
end

function Editor:Open(entry)
    local frame = self:CreateFrame()
    if not frame then
        return
    end

    self.entry = entry
    self.nameBox:SetText(entry and ns.Macros:GetMacroName(entry) or "")
    self.bodyBox:SetText(ns.Macros:GetBodyText(entry))
    self:UpdateText(self.bodyBox:GetText())
    self:ApplyPosition()
    frame:Show()
    self.bodyBox:SetFocus()
end
