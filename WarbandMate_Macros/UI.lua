local addonName, ns = ...
local L = ns.L

local MACRO_BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

StaticPopupDialogs["WARBANDMATE_OVERWRITE_MACRO"] = {
    text = L.WM_MACROS_OVERWRITE,
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, data)
        local entry = ns.Macros:Get(data)
        if entry and ns.UI and ns.UI.Macros then
            ns.UI.Macros:CreateEntry(entry, true)
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

local function CreateBodyBox(parent, x, y, width, height)
    local edit = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
    edit:SetSize(width, height)
    edit:SetPoint("TOPLEFT", x, y)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject("ChatFontNormal")
    edit:SetTextInsets(8, 8, 8, 8)
    edit:SetBackdrop(MACRO_BACKDROP)
    edit:SetMaxLetters(0)
    edit:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    return edit
end

local function CreateMacroRow(parent, index)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(228, ns.UI.Style.spacing.listRowHeightDouble)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * ns.UI.Style.spacing.listRowPitchDouble)

    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.025 or 0.05)
    row.bg = bg

    local name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    name:SetPoint("TOPLEFT", 8, -4)
    name:SetWidth(108)
    name:SetWordWrap(false)
    name:SetJustifyH("LEFT")
    row.name = name

    local category = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    category:SetPoint("TOPRIGHT", -8, -4)
    category:SetWidth(84)
    category:SetJustifyH("RIGHT")
    row.category = category

    local tags = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    tags:SetPoint("TOPLEFT", 8, -18)
    tags:SetWidth(212)
    tags:SetWordWrap(false)
    tags:SetJustifyH("LEFT")
    row.tags = tags

    return row
end

local function ClassList()
    local result = {}
    for _, class in ipairs(ns.Data.classes) do
        result[#result + 1] = class.token
    end
    return result
end

local function CreateMacros(panel)
    ns.UI.Macros = panel

    panel.category = "all"
    panel.classToken = nil
    panel.specFilter = 0
    panel.onlyCurrent = true
    panel.page = 1
    panel.pageSize = 10
    panel.selected = nil

    local title = ns.UI:MakeLabel(panel, "pageTitle", 0, 0)
    title:SetText(L.WM_MACROS_TITLE)

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    subtitle:SetPoint("TOPLEFT", 0, -26)
    subtitle:SetWidth(940)
    subtitle:SetJustifyH("LEFT")
    subtitle:SetText(L.WM_MACROS_SUBTITLE)

    panel.categoryDropdown = ns.UI:CreateDropdown(panel, 200, function()
        local items = {}
        for _, category in ipairs(ns.Macros.categories) do
            items[#items + 1] = {
                value = category.key,
                text = ns.Macros:GetCategoryName(category.key),
                selected = category.key == panel.category,
            }
        end
        return items
    end, function(value)
        panel.category = value
        panel.page = 1
        panel.selected = nil
        panel:Refresh()
    end)
    panel.categoryDropdown:SetPoint("TOPLEFT", 0, -52)

    panel.classDropdown = ns.UI:CreateDropdown(panel, 170, function()
        local items = {
            { value = false, text = L.WM_SHARED_ALL, selected = not panel.classToken },
        }
        for _, token in ipairs(ClassList()) do
            items[#items + 1] = {
                value = token,
                text = ns.Data:GetClassName(nil, token),
                selected = token == panel.classToken,
            }
        end
        return items
    end, function(value)
        panel.classToken = value or nil
        panel.specFilter = 0
        panel.page = 1
        panel.selected = nil
        panel:Refresh()
    end)
    panel.classDropdown:SetPoint("LEFT", panel.categoryDropdown, "RIGHT", 8, 0)

    panel.specDropdown = ns.UI:CreateDropdown(panel, 170, function()
        local items = {
            { value = 0, text = L.WM_SHARED_ALL, selected = panel.specFilter == 0 },
        }
        for _, spec in ipairs(panel:GetSpecList()) do
            items[#items + 1] = {
                value = spec.id,
                text = ns.Macros:GetSpecName(spec.id),
                selected = spec.id == panel.specFilter,
            }
        end
        return items
    end, function(value)
        panel.specFilter = tonumber(value) or 0
        panel.page = 1
        panel.selected = nil
        panel:Refresh()
    end)
    panel.specDropdown:SetPoint("LEFT", panel.classDropdown, "RIGHT", 8, 0)

    panel.onlyCurrentCheck = ns.UI:CreateCheckbox(panel, L.WM_MACROS_ONLY_CURRENT, true, function(_, checked)
        panel.onlyCurrent = checked and true or false
        panel.page = 1
        panel.selected = nil
        panel:Refresh()
    end)
    panel.onlyCurrentCheck:SetPoint("TOPLEFT", 0, -80)

    panel.countText = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.countText:SetPoint("BOTTOMLEFT", 240, 6)
    panel.countText:SetWidth(220)
    panel.countText:SetJustifyH("LEFT")

    local list = CreateFrame("Frame", nil, panel)
    list:SetPoint("TOPLEFT", 0, -114)
    list:SetSize(228, 364)
    panel.list = list

    panel.rows = {}
    for index = 1, panel.pageSize do
        local row = CreateMacroRow(list, index)
        row:SetScript("OnClick", function(self)
            if self.entry then
                panel.selected = self.entry
                panel:Refresh()
            end
        end)
        panel.rows[index] = row
    end

    panel.prev = ns.UI:CreateButton(list, L.WM_SHARED_PREV, 70, 22, function()
        if panel.page > 1 then
            panel.page = panel.page - 1
            panel:Refresh()
        end
    end)
    panel.prev:SetPoint("BOTTOMLEFT", 0, 0)

    panel.next = ns.UI:CreateButton(list, L.WM_SHARED_NEXT, 70, 22, function()
        panel.page = panel.page + 1
        panel:Refresh()
    end)
    panel.next:SetPoint("BOTTOMLEFT", 78, 0)

    panel.pageText = list:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.pageText:SetPoint("BOTTOMLEFT", 160, 6)
    panel.pageText:SetText("")

    -- Unified pagination row: Prev | Next | Page n/m | Total n/m items.
    panel.countText:ClearAllPoints()
    panel.countText:SetPoint("LEFT", panel.pageText, "RIGHT", 12, 0)

    -- Left list : right detail = 1 : 3 of the content width.
    local detail = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    detail:SetPoint("TOPLEFT", 252, -114)
    detail:SetSize(696, 364)
    detail:SetBackdrop(MACRO_BACKDROP)
    panel.detail = detail

    panel.detailEmpty = detail:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    panel.detailEmpty:SetPoint("CENTER", 0, 20)
    panel.detailEmpty:SetWidth(628)
    panel.detailEmpty:SetJustifyH("CENTER")
    panel.detailEmpty:SetText(L.WM_MACROS_SELECT)

    local content = CreateFrame("Frame", nil, detail)
    content:SetAllPoints(detail)
    panel.detailContent = content

    panel.detailName = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    panel.detailName:SetPoint("TOPLEFT", 14, -14)
    panel.detailName:SetWidth(668)
    panel.detailName:SetJustifyH("LEFT")

    panel.detailTags = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.detailTags:SetPoint("TOPLEFT", 14, -40)
    panel.detailTags:SetWidth(668)
    panel.detailTags:SetJustifyH("LEFT")

    panel.detailDescription = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.detailDescription:SetPoint("TOPLEFT", 14, -62)
    panel.detailDescription:SetWidth(668)
    panel.detailDescription:SetJustifyH("LEFT")

    local bodyLabel = content:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    bodyLabel:SetPoint("TOPLEFT", 14, -108)
    bodyLabel:SetText(L.WM_MACROS_BODY_LABEL)

    panel.bodyBox = CreateBodyBox(content, 14, -126, 668, 150)

    panel.bodyCount = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.bodyCount:SetPoint("TOPRIGHT", -14, -108)
    panel.bodyCount:SetJustifyH("RIGHT")
    panel.bodyBox:SetScript("OnTextChanged", function()
        panel:UpdateBodyCount()
    end)

    function panel:UpdateBodyCount()
        local length = #(self.bodyBox:GetText() or "")
        self.bodyCount:SetText(string.format(L.WM_MACROS_EDITOR_COUNT, length))
        if length > 255 then
            self.bodyCount:SetTextColor(1, 0.25, 0.25)
        else
            self.bodyCount:SetTextColor(0.8, 0.8, 0.8)
        end
    end

    local notesLabel = content:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    notesLabel:SetPoint("TOPLEFT", 14, -286)
    notesLabel:SetText(L.WM_MACROS_NOTES_LABEL)

    panel.detailNotes = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.detailNotes:SetPoint("TOPLEFT", 14, -304)
    panel.detailNotes:SetWidth(668)
    panel.detailNotes:SetJustifyH("LEFT")

    panel.copyButton = ns.UI:CreateButton(content, L.WM_MACROS_COPY, 100, 22, function()
        local entry = panel.selected
        if entry then
            ns:CopyText(ns.Macros:GetBodyText(entry) or "")
            ns:Print(L.WM_MACROS_COPIED)
        end
    end)
    panel.copyButton:SetPoint("BOTTOMLEFT", 14, 14)

    panel.createButton = ns.UI:CreateButton(content, L.WM_MACROS_CREATE, 100, 22, function()
        local entry = panel.selected
        if not entry then
            return
        end
        if StaticPopup_Visible and StaticPopup_Visible("WARBANDMATE_OVERWRITE_MACRO") then
            return
        end
        local existing = ns.Macros:FindExisting(entry)
        if existing then
            StaticPopup_Show("WARBANDMATE_OVERWRITE_MACRO", ns.Macros:GetMacroName(entry), nil, entry.id)
        else
            panel:CreateEntry(entry, false)
        end
    end)
    panel.createButton:SetPoint("LEFT", panel.copyButton, "RIGHT", 8, 0)

    panel.editButton = ns.UI:CreateButton(content, L.WM_MACROS_EDIT, 100, 22, function()
        if panel.selected and ns.MacroEditor then
            ns.MacroEditor:Open(panel.selected)
        end
    end)
    panel.editButton:SetPoint("LEFT", panel.createButton, "RIGHT", 8, 0)

    function panel:GetSpecList()
        local classToken = self.classToken
        if self.onlyCurrent then
            local playerClass, _, _ = ns.Macros:GetPlayerContext()
            classToken = playerClass
        end
        if classToken then
            return ns.Macros:GetSpecsForClass(classToken)
        end
        return ns.Macros.specs
    end

    function panel:GetFilters()
        if self.onlyCurrent then
            return ns.Macros:GetPlayerContext()
        end
        return self.classToken, self.specFilter, nil
    end

    function panel:RefreshButtons()
        local playerClass, playerSpec, playerRace = ns.Macros:GetPlayerContext()
        self.categoryDropdown:SetText(string.format("%s: %s", L.WM_MACROS_CATEGORY,
            ns.Macros:GetCategoryName(self.category)))
        if self.onlyCurrent then
            self.classDropdown:SetText(string.format(L.WM_MACROS_CURRENT_CLASS, ns.Data:GetClassName(nil, playerClass)))
            self.specDropdown:SetText(string.format(L.WM_MACROS_CURRENT_SPEC, ns.Macros:GetSpecName(playerSpec)))
        else
            if self.classToken then
                self.classDropdown:SetText(string.format("%s: %s", L.WM_SHARED_CLASS, ns.Data:GetClassName(nil, self.classToken)))
            else
                self.classDropdown:SetText(string.format("%s: %s", L.WM_SHARED_CLASS, L.WM_SHARED_ALL))
            end
            if self.specFilter ~= 0 then
                self.specDropdown:SetText(string.format("%s: %s", L.WM_SHARED_SPEC, ns.Macros:GetSpecName(self.specFilter)))
            else
                self.specDropdown:SetText(string.format("%s: %s", L.WM_SHARED_SPEC, L.WM_SHARED_ALL))
            end
        end
        self.classDropdown:SetEnabled(not self.onlyCurrent)
        self.specDropdown:SetEnabled(not self.onlyCurrent)
        self.onlyCurrentCheck:SetChecked(self.onlyCurrent)
        self.countText:SetText(string.format(L.WM_SHARED_TOTAL_OF, #self.entries, #(ns.Macros.entries or {})))
    end

    function panel:UpdateDetail(entry)
        if not entry then
            self.detailContent:Hide()
            self.detailEmpty:Show()
            return
        end
        self.detailEmpty:Hide()
        self.detailContent:Show()

        self.detailName:SetText(entry.name)
        self.detailTags:SetText(self:FormatTags(entry))
        self.detailDescription:SetText(entry.description or "")
        self.bodyBox:SetText(ns.Macros:GetBodyText(entry))
        self:UpdateBodyCount()
        self.bodyBox:SetCursorPosition(0)
        self.detailNotes:SetText(entry.notes or "")
    end

    function panel:FormatTags(entry)
        local parts = {}
        if entry.classes then
            local names = {}
            for _, token in ipairs(entry.classes) do
                names[#names + 1] = ns.Data:GetClassName(nil, token)
            end
            parts[#parts + 1] = string.format(L.WM_MACROS_CLASS, table.concat(names, " / "))
        else
            parts[#parts + 1] = string.format(L.WM_MACROS_CLASS, L.WM_SHARED_ALL)
        end
        if entry.specs then
            local names = {}
            for _, specID in ipairs(entry.specs) do
                names[#names + 1] = ns.Macros:GetSpecName(specID)
            end
            parts[#parts + 1] = string.format(L.WM_MACROS_SPEC, table.concat(names, " / "))
        end
        if entry.races then
            local names = {}
            for _, token in ipairs(entry.races) do
                names[#names + 1] = ns.Data:GetRaceName(token)
            end
            parts[#parts + 1] = string.format(L.WM_MACROS_RACE, table.concat(names, " / "))
        end
        return table.concat(parts, "    ")
    end

    function panel:EnsureSelection(entries)
        if self.selected then
            for _, entry in ipairs(entries) do
                if entry.id == self.selected.id then
                    return self.selected
                end
            end
        end
        return entries[1]
    end

    function panel:CreateEntry(entry, overwrite)
        local actual = entry
        local body = self.bodyBox and self.bodyBox:GetText()
        if body ~= nil then
            actual = {}
            for key, value in pairs(entry) do
                actual[key] = value
            end
            actual.body = body
        end

        local ok, result, action = ns.Macros:Create(actual, overwrite)
        if ok then
            local message = action == "updated"
                and string.format(L.WM_MACROS_UPDATED, ns.Macros:GetMacroName(actual))
                or string.format(L.WM_MACROS_CREATED, ns.Macros:GetMacroName(actual))
            ns:Print(message)
        else
            ns:Print(string.format(L.WM_MACROS_CREATE_FAILED,
                tostring(result or L.WM_MACROS_CREATE_FAILED)))
        end
    end

    function panel:Refresh()
        local category = self.category
        local classToken, specID, raceToken = self:GetFilters()
        local entries = ns.Macros:GetFiltered(category, classToken, specID, raceToken)
        self.entries = entries
        local pageCount = math.max(1, math.ceil(#entries / self.pageSize))
        if self.page > pageCount then
            self.page = pageCount
        end
        if self.page < 1 then
            self.page = 1
        end

        local startIndex = (self.page - 1) * self.pageSize + 1
        local lastIndex = math.min(startIndex + self.pageSize - 1, #entries)
        local selectedOnPage = false
        if self.selected then
            for index = startIndex, lastIndex do
                if entries[index].id == self.selected.id then
                    selectedOnPage = true
                    break
                end
            end
        end
        if not selectedOnPage then
            self.selected = entries[startIndex]
        end

        self:RefreshButtons()
        self.pageText:SetText(string.format(L.WM_SHARED_PAGE_OF, self.page, pageCount))
        self.prev:SetEnabled(self.page > 1)
        self.next:SetEnabled(self.page < pageCount)

        for index, row in ipairs(self.rows) do
            local entry = entries[startIndex + index - 1]
            if entry then
                row.entry = entry
                row.name:SetText(entry.name)
                row.category:SetText(ns.Macros:GetCategoryName(entry.category))
                row.tags:SetText(self:FormatTags(entry))
                if self.selected and entry.id == self.selected.id then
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

        self:UpdateDetail(self.selected)
    end

    panel.refresh = panel.Refresh
    panel:SetScript("OnShow", function(self)
        self:Refresh()
    end)
    panel:Refresh()
end

ns.CreateMacrosTab = CreateMacros
