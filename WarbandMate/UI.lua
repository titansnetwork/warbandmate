local addonName, ns = ...
local L = ns.L

local UI = {}
ns.UI = UI
ns:RegisterModule("UI", UI)

UI.frame = nil
UI.content = nil
UI.tabs = {}
UI.tabOrder = {}
UI.tabFrames = {}
UI.tabButtons = {}
UI.activeTab = nil
UI.refreshQueued = false
UI.selectedCharKey = nil
UI.tabRows = 1
UI.tabMaxWidth = 964

local TAB_MIN_WIDTH = 76
local TAB_MAX_WIDTH = 132
local TAB_HEIGHT = 24
local TAB_GAP = 4
local TAB_ROW_GAP = 4
local TAB_GROUP_GAP = 14

-- Tabs are grouped like the official settings categories and sorted by group
-- priority everywhere (main window tabs and ESC pages share this order):
-- Interface, Character, Quest, Profession, Other, Settings. See AGENTS.md.
local TAB_GROUP_RANK = {
    interface = 1,
    control = 2,
    character = 3,
    social = 4,
    quest = 5,
    profession = 6,
    other = 7,
    settings = 8,
}

local TAB_GROUP_LABEL_KEYS = {
    interface = "WM_GROUP_INTERFACE",
    control = "WM_GROUP_CONTROL",
    character = "WM_GROUP_CHARACTER",
    social = "WM_GROUP_SOCIAL",
    quest = "WM_GROUP_QUEST",
    profession = "WM_GROUP_PROFESSION",
    other = "WM_GROUP_OTHER",
    settings = "WM_GROUP_SETTINGS",
}

-- Host tabs declare their group here; plugin tabs carry `group` in their spec.
local TAB_GROUP_BY_ID = {
    overview = "interface",
    characters = "character",
    activities = "quest",
    names = "character",
    professions = "profession",
}

-- 12-column layout grid over the 948px content width (68px columns, 12px
-- gutters). Default split is 1:1 (6+6 columns = 468px each, one gutter
-- between); menu-style list+detail pages use 1:3 (3+9 = 228px / 708px).
-- See AGENTS.md ("Settings and tab organization").
UI.GRID = { columns = 12, unit = 68, gutter = 12, contentWidth = 948 }

function UI:GridSpan(startColumn, spanColumns)
    local x = (startColumn - 1) * (self.GRID.unit + self.GRID.gutter)
    local width = spanColumns * self.GRID.unit + (spanColumns - 1) * self.GRID.gutter
    return x, width
end

-- Visual standard tokens (see docs/UI_STANDARD.md): semantic fonts/colors on
-- top of Blizzard's GameFont objects. New code should take fonts and colors
-- from here instead of literals.
UI.Style = {
    colors = {
        section = { 0.85, 0.70, 0.35 },
        header = { 0.75, 0.68, 0.50 },
        label = { 0.82, 0.82, 0.82 },
        value = { 1, 0.94, 0.78 },
        muted = { 0.62, 0.62, 0.62 },
        good = { 0.4, 1, 0.6 },
        warn = { 1, 0.82, 0.2 },
        bad = { 1, 0.35, 0.35 },
        alliance = { 0.35, 0.65, 1 },
        horde = { 1, 0.35, 0.35 },
    },
    fonts = {
        pageTitle = "GameFontNormalLarge",
        subTitle = "GameFontNormal",
        sectionTitle = "GameFontNormalSmall",
        columnHeader = "GameFontNormalSmall",
        body = "GameFontHighlightSmall",
        bodyStrong = "GameFontHighlight",
        label = "GameFontNormalSmall",
        value = "GameFontHighlightSmall",
        secondary = "GameFontDisableSmall",
        emptyState = "GameFontDisable",
        edit = "ChatFontNormal",
    },
    -- Spacing scale in pixels (see docs/UI_STANDARD.md §3). Page-level
    -- offsets (rows at -36, -58, …) derive from these instead of literals.
    spacing = {
        subtitleOffset = 26,
        sectionGap = 18,
        statRowPitch = 22,
        classRowPitch = 18,
        listRowPitchDouble = 34,
        listRowHeightDouble = 32,
        tableRowPitch = 26,
        tableRowHeight = 24,
        matrixRowPitch = 14,
        detailPad = 14,
        midGutter = 24,
    },
}

local STYLE_KIND_COLORS = {
    sectionTitle = "section",
    columnHeader = "header",
    label = "label",
    value = "value",
    good = "good",
    warn = "warn",
    bad = "bad",
}

function UI:StyleText(fontString, kind)
    if not fontString then
        return fontString
    end
    local colorKey = STYLE_KIND_COLORS[kind]
    local color = colorKey and self.Style.colors[colorKey]
    if color and fontString.SetTextColor then
        fontString:SetTextColor(color[1], color[2], color[3])
    end
    return fontString
end

function UI:MakeLabel(parent, kind, x, y)
    local fontString = parent:CreateFontString(nil, "ARTWORK", self.Style.fonts[kind] or self.Style.fonts.body)
    fontString:SetPoint("TOPLEFT", x or 0, y or 0)
    return self:StyleText(fontString, kind)
end

-- Gold section heading with the standard 1px divider under it.
function UI:AddSectionTitle(parent, x, y, text, width)
    local title = self:MakeLabel(parent, "sectionTitle", x or 0, y or 0)
    title:SetText(text)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 1, 1, 0.14)
    line:SetSize(width or 440, 1)
    line:SetPoint("TOPLEFT", x or 0, (y or 0) - 16)
    return title
end

-- Width of the tab strip is derived from the longest label so translations do
-- not clip ("WarbandMate 战队伙伴" used to run past the window edge).
local function MeasureText(text)
    if not UI.measure then
        local measure = UIParent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        measure:Hide()
        UI.measure = measure
    end
    UI.measure:SetText(text or "")
    local width = UI.measure:GetStringWidth() or 0
    return width
end

function UI:RegisterTab(id, name, createFn, group)
    self.tabs[id] = {
        id = id,
        name = name,
        create = createFn,
        group = group or TAB_GROUP_BY_ID[id] or "other",
        seq = #self.tabOrder + 1,
    }
    self.tabOrder[#self.tabOrder + 1] = id
    if self.frame then
        self:CreateTabButton(self.tabs[id])
    end
end

function UI:GetTabRank(tab)
    return TAB_GROUP_RANK[tab.group] or TAB_GROUP_RANK.other
end

-- Tab ids sorted by group priority, then registration order.
function UI:GetSortedTabOrder()
    local sorted = {}
    for _, id in ipairs(self.tabOrder) do
        if self.tabs[id] then
            sorted[#sorted + 1] = id
        end
    end
    table.sort(sorted, function(a, b)
        local rankA, rankB = self:GetTabRank(self.tabs[a]), self:GetTabRank(self.tabs[b])
        if rankA ~= rankB then
            return rankA < rankB
        end
        return (self.tabs[a].seq or 999) < (self.tabs[b].seq or 999)
    end)
    return sorted
end

function UI:CreateLabel(parent, text, template, x, y)
    local label = parent:CreateFontString(nil, "ARTWORK", template or UI.Style.fonts.body)
    label:SetPoint("TOPLEFT", x or 0, y or 0)
    label:SetText(text or "")
    return label
end

-- Guard repeated clicks on buttons that start multi-step actions.
function UI:Throttle(key, seconds)
    self.throttleUntil = self.throttleUntil or {}
    local now = GetTime and GetTime() or 0
    local untilTime = self.throttleUntil[key]
    if untilTime and now < untilTime then
        return false
    end
    self.throttleUntil[key] = now + (seconds or 0.3)
    return true
end

function UI:CreateButton(parent, text, width, height, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width or 90, height or 22)
    button:SetText(text or "")
    button:SetScript("OnClick", onClick)
    return button
end

-- Multiline edit box inside a fixed viewport. Generated strings can be very
-- long; a plain multiline EditBox grows with its text and spills out of the
-- window, so keep the text in a scroll child and size only the child.
function UI:CreateScrollingEditBox(parent, x, y, width, height, backdrop, multiline)
    local holder = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    holder:SetSize(width, height)
    holder:SetPoint("TOPLEFT", x or 0, y or 0)
    if backdrop then
        holder:SetBackdrop(backdrop)
    end

    local scroll = CreateFrame("ScrollFrame", nil, holder, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", -28, 4)
    scroll:EnableMouseWheel(true)

    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(multiline ~= false)
    edit:SetAutoFocus(false)
    edit:SetFontObject("ChatFontNormal")
    edit:SetTextInsets(6, 6, 6, 6)
    edit:SetMaxLetters(0)
    edit:SetWidth(math.max(80, width - 42))
    edit:SetHeight(math.max(20, height - 10))
    edit:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    scroll:SetScrollChild(edit)

    local function Resize()
        local minHeight = math.max(20, height - 10)
        local textHeight
        if edit.GetStringHeight then
            local ok, value = pcall(edit.GetStringHeight, edit)
            if ok and type(value) == "number" then
                textHeight = value + 18
            end
        end
        if not textHeight then
            local text = edit:GetText() or ""
            local _, explicit = text:gsub("\n", "\n")
            local charsPerLine = math.max(20, math.floor((width - 46) / 7))
            local wrapped = math.ceil(#text / charsPerLine)
            textHeight = (explicit + wrapped) * 16 + 18
        end
        edit:SetHeight(math.max(minHeight, textHeight))
    end

    edit.Resize = Resize
    edit.holder = holder
    edit.scroll = scroll
    edit:SetScript("OnTextChanged", function(self)
        Resize()
        if self.onTextChanged then
            self.onTextChanged(self)
        end
    end)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        self:SetVerticalScroll(math.max(0, self:GetVerticalScroll() - delta * 24))
    end)

    return edit
end

function UI:CreateCheckbox(parent, text, checked, onClick)
    local checkbox = CreateFrame("CheckButton", nil, parent)
    checkbox:SetSize(22, 22)
    checkbox:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
    checkbox:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
    checkbox:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
    checkbox:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    checkbox:SetDisabledCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check-Disabled")
    checkbox:SetChecked(checked and true or false)

    local label = checkbox:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    label:SetPoint("LEFT", checkbox, "RIGHT", 4, 0)
    label:SetText(text or "")
    checkbox.label = label

    checkbox:SetScript("OnClick", function(self)
        if onClick then
            onClick(self, self:GetChecked() and true or false)
        end
    end)

    return checkbox
end


local nativeDropdownCounter = 0

-- Blizzard's native UIDropDownMenu (button, arrow, checkmarks and menu are
-- all stock UI). This is the only dropdown implementation.
local function CreateNativeDropdown(parent, width, getItems, onSelect)
    nativeDropdownCounter = nativeDropdownCounter + 1
    local dropdown = CreateFrame("Frame", "WarbandMateDropdown" .. nativeDropdownCounter, parent, "UIDropDownMenuTemplate")
    UIDropDownMenu_SetWidth(dropdown, math.max(40, (width or 150) - 40))
    UIDropDownMenu_Initialize(dropdown, function()
        local items = getItems() or {}
        for _, item in ipairs(items) do
            local value = item.value
            UIDropDownMenu_AddButton({
                text = item.text or tostring(value or ""),
                checked = item.selected and true or false,
                func = function()
                    if onSelect then
                        onSelect(value)
                    end
                end,
            })
        end
    end)

    -- Callers use the button-style API of the custom dropdown.
    dropdown.SetText = function(self, text)
        if UIDropDownMenu_SetText then
            UIDropDownMenu_SetText(self, text)
        end
    end
    dropdown.SetEnabled = function(self, enabled)
        if enabled then
            self:Enable()
        else
            self:Disable()
        end
        local button = _G[(self:GetName() or "") .. "Button"]
        if button then
            if enabled then
                button:Enable()
            else
                button:Disable()
            end
        end
    end
    dropdown:SetScript("OnHide", function()
        if CloseDropDownMenus then
            CloseDropDownMenus()
        end
    end)
    return dropdown
end

-- Compact combo box used by every filter row: a normal button that opens a
-- list under itself. getItems() is queried on open, so the list can follow the
-- current state (specs depend on class, cultures on data, ...).
-- Returns { { value = ..., text = ..., selected = true|false }, ... }.
function UI:CreateDropdown(parent, width, getItems, onSelect)
    return CreateNativeDropdown(parent, width, getItems, onSelect)
end

function UI:UpdateTabLayout()
    if not self.tabHolder or not self.content then
        return
    end

    local rows = math.max(1, self.tabRows or 1)
    local holderHeight = rows * ((self.tabButtonHeight or TAB_HEIGHT) + TAB_ROW_GAP)
    self.tabHolder:SetHeight(holderHeight)

    if self.contentScroll then
        self.contentScroll:ClearAllPoints()
        self.contentScroll:SetPoint("TOPLEFT", 18, -(40 + holderHeight + 8))
        -- Leave room for the status line and the dialog border.
        self.contentScroll:SetPoint("BOTTOMRIGHT", -34, 40)
        if self.activeTab then
            self:UpdateTabScroll(self.tabFrames[self.activeTab])
        end
    end
end

-- Reflow every tab button. Called whenever a tab is registered so late plugin
-- tabs get the same width and rows as the host tabs. Native tab buttons size
-- to their label via PanelTemplates_TabResize; the flow below wraps them into
-- at most two rows by shrinking the text padding first.
function UI:LayoutTabs()
    if not self.tabHolder then
        return
    end

    local available = self.tabHolder:GetWidth()
    if not available or available <= 1 then
        available = self.tabMaxWidth
    end

    local sortedOrder = self:GetSortedTabOrder()

    local function WidthFor(tab, padding)
        return math.min(TAB_MAX_WIDTH, math.max(TAB_MIN_WIDTH, MeasureText(tab.name) + padding))
    end

    local function EstimateRows(padding)
        local rows, x, previous = 1, 0, nil
        for _, id in ipairs(sortedOrder) do
            local tab = self.tabs[id]
            if tab then
                local w = WidthFor(tab, padding)
                local gap = 0
                if x > 0 then
                    gap = tab.group ~= previous and TAB_GROUP_GAP or TAB_GAP
                    if x + gap + w > available then
                        rows = rows + 1
                        x = 0
                        gap = 0
                    end
                end
                x = x + gap + w
                previous = tab.group
            end
        end
        return rows
    end

    local padding = 36
    while padding > 16 and EstimateRows(padding) > 2 do
        padding = padding - 4
    end

    local buttonHeight = self.tabButtonHeight or TAB_HEIGHT
    local rows, x, row, previousGroup = 1, 0, 0, nil
    for _, id in ipairs(sortedOrder) do
        local button = self.tabButtons[id]
        if button then
            local tab = self.tabs[id]
            local w = WidthFor(tab, padding)
            local gap = 0
            if x > 0 then
                gap = tab.group ~= previousGroup and TAB_GROUP_GAP or TAB_GAP
                if x + gap + w > available then
                    x = 0
                    gap = 0
                    row = row + 1
                end
            end
            PanelTemplates_TabResize(button, padding, TAB_MIN_WIDTH, TAB_MAX_WIDTH)
            w = button:GetWidth() or w
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", self.tabHolder, "TOPLEFT",
                x + gap, -row * (buttonHeight + TAB_ROW_GAP))
            x = x + gap + w
            previousGroup = tab.group
            rows = math.max(rows, row + 1)
        end
    end

    self.tabRows = rows
    self:UpdateTabLayout()
end

function UI:ClearPoints(frame)
    if frame and frame.ClearAllPoints then
        frame:ClearAllPoints()
    end
end

local function FindLowest(frame, depth)
    if not frame then
        return nil
    end
    local lowest = frame.GetBottom and frame:GetBottom() or nil

    local children = frame.GetChildren and frame:GetChildren() or nil
    if children then
        for _, child in ipairs(children) do
            local shown = not child.IsShown or child:IsShown()
            if shown then
                local bottom = child.GetBottom and child:GetBottom() or nil
                if bottom and (not lowest or bottom < lowest) then
                    lowest = bottom
                end
                if depth > 0 and child.GetChildren then
                    local nested = FindLowest(child, depth - 1)
                    if nested and (not lowest or nested < lowest) then
                        lowest = nested
                    end
                end
            end
        end
    end

    local regions = frame.GetRegions and frame:GetRegions() or nil
    if regions then
        for _, region in ipairs(regions) do
            local shown = not region.IsShown or region:IsShown()
            if shown then
                local bottom = region.GetBottom and region:GetBottom() or nil
                if bottom and (not lowest or bottom < lowest) then
                    lowest = bottom
                end
            end
        end
    end

    return lowest
end

function UI:UpdateTabScroll(panel, reset)
    if not self.contentScroll or not self.content or not panel then
        return
    end

    local scroll = self.contentScroll
    local previousScroll = (scroll.GetVerticalScroll and scroll:GetVerticalScroll()) or 0
    local viewportWidth = (scroll.GetWidth and scroll:GetWidth()) or 0
    local viewportHeight = (scroll.GetHeight and scroll:GetHeight()) or 0
    if viewportWidth <= 0 or viewportHeight <= 0 then
        return
    end

    self.content:SetSize(viewportWidth, viewportHeight)
    panel:SetAllPoints(self.content)

    if not panel.GetChildren then
        scroll:SetVerticalScroll(reset and 0 or previousScroll)
        return
    end

    local lowest = FindLowest(panel, 3)
    local overflow = 0
    if lowest and panel.GetBottom then
        local panelBottom = panel:GetBottom()
        if panelBottom and lowest < panelBottom then
            overflow = panelBottom - lowest
        end
    end

    if overflow > 1 then
        self.content:SetHeight(viewportHeight + overflow + 8)
    else
        self.content:SetHeight(viewportHeight)
    end
    scroll:SetVerticalScroll(reset and 0 or previousScroll)
end

-- Per-sub-page scroll memory for hub modules: the outer content scrollbar
-- belongs to the visible sub-page, so switching sub-tabs saves the old
-- page's offset and restores the new page's own offset (instead of carrying
-- one module-level offset across every sub-page).
function UI:SaveSubTabScroll(panel, key)
    if not (panel and key and panel.IsShown and panel:IsShown() and self.contentScroll) then
        return
    end
    panel.scrollBySub = panel.scrollBySub or {}
    panel.scrollBySub[key] = self.contentScroll:GetVerticalScroll() or 0
end

function UI:RestoreSubTabScroll(panel, key)
    self:UpdateTabScroll(panel)
    if not (panel and key and self.contentScroll and self.contentScroll.SetVerticalScroll) then
        return
    end
    local saved = panel.scrollBySub and panel.scrollBySub[key] or 0
    self.contentScroll:SetVerticalScroll(saved or 0)
end

-- Selected-tab highlight shared by the main strip and hub sub-tabs: gold
-- label plus the template's own selected state where available.
function UI:HighlightTabButton(button, active)
    if not button then
        return
    end
    local fontString = button.Text or (button.GetFontString and button:GetFontString())
    if fontString and fontString.SetTextColor then
        if active then
            fontString:SetTextColor(1, 0.85, 0.3)
        else
            fontString:SetTextColor(1, 1, 1)
        end
    end
    if active then
        PanelTemplates_SelectTab(button)
    else
        PanelTemplates_DeselectTab(button)
    end
end

-- Hub sub-tab button: the same native tab template as the main strip, so
-- every level of tabs looks identical. Width follows the label.
function UI:CreateSubTabButton(parent, label, onClick)
    local button = CreateFrame("Button", nil, parent, "PanelTabButtonTemplate")
    if button.Text and button.Text.SetText then
        button.Text:SetText(label)
    else
        button:SetText(label)
    end
    button:SetScript("OnClick", onClick)
    if PanelTemplates_TabResize then
        PanelTemplates_TabResize(button, 28, 76, 220)
    end
    return button
end

function UI:CreateTabButton(tab)
    if not self.tabHolder or self.tabButtons[tab.id] then
        return
    end

    -- Blizzard's native retail tab template, sized to its label.
    local button = CreateFrame("Button", "WarbandMateTab_" .. tab.id, self.tabHolder, "PanelTabButtonTemplate")
    if button.Text and button.Text.SetText then
        button.Text:SetText(tab.name)
    else
        button:SetText(tab.name)
    end
    button:SetScript("OnClick", function()
        UI:SelectTab(tab.id)
    end)

    local height = button:GetHeight()
    if height and height > 0 then
        self.tabButtonHeight = height
    end

    -- Labels are truncated by the button; the tooltip keeps the full name
    -- and its group, like the official category lists do. HookScript keeps
    -- the template's own enter/leave highlight working.
    local function OnEnter(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        local labelKey = TAB_GROUP_LABEL_KEYS[tab.group]
        local groupLabel = labelKey and L[labelKey] or nil
        if groupLabel and L.WM_GROUP_INTERFACE then
            GameTooltip:SetText(string.format("%s · %s", groupLabel, tab.name or tab.id or ""))
        else
            GameTooltip:SetText(tab.name or tab.id or "")
        end
        GameTooltip:Show()
    end
    local function OnLeave()
        GameTooltip:Hide()
    end
    if button.HookScript then
        button:HookScript("OnEnter", OnEnter)
        button:HookScript("OnLeave", OnLeave)
    else
        button:SetScript("OnEnter", OnEnter)
        button:SetScript("OnLeave", OnLeave)
    end

    self.tabButtons[tab.id] = button
    self:HighlightTabButton(button, UI.activeTab == tab.id)
    self:LayoutTabs()
    return button
end

local VIEWER_BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

-- Shared chrome for read-only text viewer windows (copy dialog, error log):
-- native dialog backdrop, title, close button, scrollable multiline edit
-- box and saved window geometry via Panels.
function UI:CreateViewerWindow(name, titleText, width, height, windowId, scrollTopY, escapeHides)
    local frame = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    frame:SetSize(width, height)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetBackdrop(VIEWER_BACKDROP)
    frame:SetBackdropColor(1, 1, 1, 0.97)
    frame:SetBackdropBorderColor(1, 1, 1, 1)
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if windowId and ns.Panels then
            ns.Panels:SaveFrame("window", windowId, self)
        end
    end)

    local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -14)
    title:SetText(titleText)
    frame.title = title

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)

    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 18, scrollTopY or -44)
    scroll:SetPoint("BOTTOMRIGHT", -34, 46)

    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject("ChatFontNormal")
    edit:SetTextInsets(6, 6, 6, 6)
    edit:SetMaxLetters(0)
    edit:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        if escapeHides then
            frame:Hide()
        end
    end)
    scroll:SetScrollChild(edit)
    frame.edit = edit
    frame.scroll = scroll

    if name then
        table.insert(UISpecialFrames, name)
    end
    if windowId and ns.Panels then
        ns.Panels:RegisterWindow(windowId, frame, {
            defaults = { point = "CENTER", x = 0, y = 0, width = width, height = height },
        })
    end
    return frame
end

function UI:ApplyWindowStyle()
    if not self.frame then
        return
    end
    local alpha = tonumber(ns.settings.windowAlpha) or 0.94
    alpha = math.max(0.2, math.min(1, alpha))
    local scale = tonumber(ns.settings.windowScale) or 1
    scale = math.max(0.8, math.min(1.3, scale))
    -- Template frames have no backdrop color API; fade the whole frame.
    self.frame:SetAlpha(alpha)
    self.frame:SetScale(scale)
end

function UI:EnsureFrame()
    if self.frame then
        return self.frame
    end

    -- Native character-panel chrome (portrait medallion, centered title,
    -- stone border, built-in close button) like the default UI frames.
    local frame = CreateFrame("Frame", "WarbandMateFrame", UIParent, "PortraitFrameTemplate")
    frame:SetSize(1000, 650)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    self.frame = frame
    self:ApplyWindowStyle()

    local titleText = frame.TitleText or _G["WarbandMateFrameTitleText"]
    if titleText and titleText.SetText then
        titleText:SetText(L.WM_CORE_ADDON_TITLE)
    end
    local portrait = frame.Portrait or _G["WarbandMateFramePortrait"]
    if portrait and portrait.SetTexture then
        portrait:SetTexture("Interface\\AddOns\\WarbandMate\\media\\icon.tga")
    end
    -- Template decoration frames (inset/title container) must not
    -- swallow clicks meant for our tabs and content; only the native
    -- close button keeps the mouse.
    local templateChildren = frame.GetChildren and frame:GetChildren() or {}
    for _, child in ipairs(templateChildren) do
        local childName = child.GetName and child:GetName() or ""
        if not childName:find("CloseButton", 1, true) and child.EnableMouse then
            child:EnableMouse(false)
        end
    end

    local saved = ns.db.settings.window or {}
    frame:SetPoint(saved.point or "CENTER", UIParent, saved.point or "CENTER", saved.x or 0, saved.y or 0)

    frame:SetScript("OnDragStart", function(self)
        self:StartMoving()
    end)

    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, _, x, y = self:GetPoint(1)
        ns.db.settings.window.point = point
        ns.db.settings.window.x = x
        ns.db.settings.window.y = y
    end)

    local tabHolder = CreateFrame("Frame", nil, frame)
    -- Start right of the portrait medallion so tabs clear it.
    tabHolder:SetPoint("TOPLEFT", 72, -40)
    tabHolder:SetPoint("TOPRIGHT", -18, -40)
    tabHolder:SetHeight(28)
    frame.tabHolder = tabHolder
    self.tabHolder = tabHolder

    local contentScroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    contentScroll:SetPoint("TOPLEFT", 18, -100)
    contentScroll:SetPoint("BOTTOMRIGHT", -34, 36)
    if contentScroll.EnableMouseWheel then
        contentScroll:EnableMouseWheel(true)
    end

    local content = CreateFrame("Frame", nil, contentScroll)
    content:SetSize(1, 1)
    contentScroll:SetScrollChild(content)
    frame.content = content
    frame.contentScroll = contentScroll
    self.content = content
    self.contentScroll = contentScroll

    local status = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    status:SetPoint("BOTTOMLEFT", 20, 14)
    status:SetPoint("BOTTOMRIGHT", -20, 14)
    status:SetJustifyH("LEFT")
    frame.status = status

    frame:SetScript("OnShow", function()
        UI:Refresh()
    end)

    frame:Hide()
    self.frame = frame

    for _, id in ipairs(self.tabOrder) do
        self:CreateTabButton(self.tabs[id])
    end
    self:UpdateTabLayout()

    if not self.closeRegistered then
        self.closeRegistered = true
        table.insert(UISpecialFrames, "WarbandMateFrame")
    end

    return frame
end

function UI:EnsureTab(id)
    if self.tabFrames[id] then
        return self.tabFrames[id]
    end

    local tab = self.tabs[id]
    if not tab or not self.content then
        return nil
    end

    local panel = CreateFrame("Frame", nil, self.content)
    panel:SetAllPoints(self.content)
    panel:Hide()
    self.tabFrames[id] = panel

    ns:SafeCall("tab:" .. id, tab.create, panel)
    return panel
end

function UI:SelectTab(id)
    self:EnsureFrame()
    if not self.tabs[id] then
        ns:PrintHelp()
        return
    end

    if self.activeTab == id and self.tabFrames[id] then
        self:Refresh()
        return
    end

    self.activeTab = id

    for tabID, button in pairs(self.tabButtons) do
        self:HighlightTabButton(button, tabID == id)
    end

    for _, otherID in ipairs(self.tabOrder) do
        if otherID ~= id and self.tabFrames[otherID] then
            self.tabFrames[otherID]:Hide()
        end
    end

    local panel = self:EnsureTab(id)
    if panel then
        panel:Show()
        self:UpdateTabScroll(panel, true)
    end
    self:Refresh()
end

function UI:Refresh()
    if not self.frame then
        return
    end

    local dataVersion = ns:GetDataVersion()
    local charCount = ns.Roster and ns.Roster:GetCharacterCount() or 0
    local errorCount = ns.db and ns.db.errors and #ns.db.errors or 0
    self.frame.status:SetText(string.format(
        "%s: %d  |  %s: %s  |  %s: %d",
        L.WM_OVERVIEW_TOTAL_CHARS,
        charCount,
        L.WM_SHARED_DATA_VERSION,
        tostring(dataVersion),
        L.WM_SHARED_ERROR_COUNT or "Errors",
        errorCount
    ))

    if not self.activeTab then
        return
    end

    local panel = self.tabFrames[self.activeTab]
    if panel and panel.refresh then
        ns:SafeCall("refresh:" .. self.activeTab, panel.refresh, panel)
    end
    if panel then
        self:UpdateTabScroll(panel)
    end
end

function UI:RequestRefresh()
    if self.refreshQueued then
        return
    end
    self.refreshQueued = true
    C_Timer.After(0.15, function()
        UI.refreshQueued = false
        if UI.frame and UI.frame:IsShown() then
            UI:Refresh()
        end
    end)
end

function UI:Show()
    local frame = self:EnsureFrame()
    if not self.activeTab then
        self:SelectTab(self:GetSortedTabOrder()[1])
    end
    frame:Show()
    self:Refresh()
end

function UI:Hide()
    if self.frame then
        self.frame:Hide()
    end
end

function UI:Toggle()
    if self.frame and self.frame:IsShown() then
        self.frame:Hide()
    else
        self:Show()
    end
end

function UI:ShowTab(id)
    self:EnsureFrame()
    self:SelectTab(id)
    self.frame:Show()
    self:Refresh()
end

function UI:ToggleTab(id)
    self:EnsureFrame()
    if self.frame:IsShown() and self.activeTab == id then
        self.frame:Hide()
        return false
    end
    self:ShowTab(id)
    return true
end

function UI:SetSelectedCharacter(charKey)
    self.selectedCharKey = charKey
    self:ShowTab("characters")
end

function UI:GetSelectedCharacter()
    return self.selectedCharKey
end

function UI:OnInitialize()
    -- Plugins that registered before UI.lua loaded are queued here.
    local pending = ns.pendingPluginTabs
    if pending and #pending > 0 then
        for _, tab in ipairs(pending) do
            self:RegisterTab(tab.id, tab.name or tab.id, tab.create, tab.group)
        end
        ns.pendingPluginTabs = {}
    end
end

function UI:OnEnable()
    if ns.settings.showOnLogin then
        self:Show()
    end
end

function UI:OnDisable()
    if self.frame then
        local point, _, _, x, y = self.frame:GetPoint(1)
        ns.db.settings.window.point = point
        ns.db.settings.window.x = x
        ns.db.settings.window.y = y
        self.frame:Hide()
    end
end
