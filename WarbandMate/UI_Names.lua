local addonName, ns = ...
local L = ns.L

local DETAIL_BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local function CreateNameRow(parent, index)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(228, ns.UI.Style.spacing.listRowHeightDouble)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * ns.UI.Style.spacing.listRowPitchDouble)

    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.025 or 0.05)
    row.bg = bg

    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.06)

    local name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    name:SetPoint("TOPLEFT", 8, -4)
    name:SetWidth(118)
    name:SetWordWrap(false)
    name:SetJustifyH("LEFT")
    row.name = name

    local zh = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    zh:SetPoint("TOPLEFT", 8, -18)
    zh:SetWidth(104)
    zh:SetWordWrap(false)
    zh:SetJustifyH("LEFT")
    row.zh = zh

    -- Meaning rides on the zh line in the narrow menu column (see Refresh).
    local meaning = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    meaning:SetPoint("TOPLEFT", 166, -4)
    meaning:SetWidth(150)
    meaning:SetJustifyH("LEFT")
    meaning:Hide()
    row.meaning = meaning

    local culture = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    culture:SetPoint("TOPRIGHT", -8, -4)
    culture:SetWidth(90)
    culture:SetJustifyH("RIGHT")
    row.culture = culture

    local faction = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    faction:SetPoint("TOPRIGHT", -8, -18)
    faction:SetWidth(70)
    faction:SetJustifyH("RIGHT")
    row.faction = faction

    return row
end

local function CreateNames(panel)
    ns.UI.Names = panel

    panel.dimension = "All"
    panel.faction = "All"
    panel.culture = "All"
    panel.classFilter = 0
    panel.page = 1
    panel.pageSize = nil
    panel.selected = nil

    local title = ns.UI:MakeLabel(panel, "sectionTitle", 0, 0)
    title:SetText(L.WM_NAMES_TITLE)

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    subtitle:SetPoint("TOPLEFT", 0, -26)
    subtitle:SetWidth(940)
    subtitle:SetJustifyH("LEFT")
    subtitle:SetText(L.WM_NAMES_SUBTITLE)

    local dimensionKeys = { "All", "faction", "order", "lore", "class", "stealth" }
    panel.dimensionDropdown = ns.UI:CreateDropdown(panel, 150, function()
        local items = {}
        for _, key in ipairs(dimensionKeys) do
            items[#items + 1] = {
                value = key,
                text = key == "All" and L.WM_NAMES_DIM_ALL or ns.Names:GetDimensionLabel(key),
                selected = key == panel.dimension,
            }
        end
        return items
    end, function(value)
        panel.dimension = value
        panel.page = 1
        panel.selected = nil
        panel:Refresh()
    end)
    panel.dimensionDropdown:SetPoint("TOPLEFT", 0, -52)

    panel.factionDropdown = ns.UI:CreateDropdown(panel, 150, function()
        local items = {}
        for _, key in ipairs({ "All", "Alliance", "Horde" }) do
            items[#items + 1] = {
                value = key,
                text = key == "All" and L.WM_SHARED_ALL or ns.Data:GetFactionName(key),
                selected = key == panel.faction,
            }
        end
        return items
    end, function(value)
        panel.faction = value
        panel.page = 1
        panel.selected = nil
        panel:Refresh()
    end)
    panel.factionDropdown:SetPoint("LEFT", panel.dimensionDropdown, "RIGHT", 6, 0)

    panel.cultureDropdown = ns.UI:CreateDropdown(panel, 170, function()
        local items = {
            { value = "All", text = L.WM_NAMES_DIM_ALL, selected = panel.culture == "All" },
        }
        for _, culture in ipairs(ns.Names.cultures) do
            items[#items + 1] = {
                value = culture.key,
                text = ns.Names:GetCultureName(culture.key),
                selected = culture.key == panel.culture,
            }
        end
        return items
    end, function(value)
        panel.culture = value
        panel.page = 1
        panel.selected = nil
        panel:Refresh()
    end)
    panel.cultureDropdown:SetPoint("LEFT", panel.factionDropdown, "RIGHT", 6, 0)

    panel.classButton = ns.UI:CreateDropdown(panel, 170, function()
        local items = {
            { value = 0, text = L.WM_SHARED_ALL, selected = panel.classFilter == 0 },
        }
        for _, class in ipairs(ns.Data.classes) do
            items[#items + 1] = {
                value = class.id,
                text = ns.Data:GetClassName(class.id),
                selected = class.id == panel.classFilter,
            }
        end
        return items
    end, function(value)
        panel.classFilter = tonumber(value) or 0
        panel.page = 1
        panel.selected = nil
        panel:Refresh()
    end)
    panel.classButton:SetPoint("LEFT", panel.cultureDropdown, "RIGHT", 6, 0)

    local list = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    list:SetPoint("TOPLEFT", 0, -86)
    list:SetSize(228, 396)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(self, delta)
        local maxScroll = math.max(0, self:GetVerticalScrollRange() or 0)
        local value = (self:GetVerticalScroll() or 0) - delta * ns.UI.Style.spacing.listRowPitchDouble * 3
        self:SetVerticalScroll(math.min(maxScroll, math.max(0, value)))
    end)
    local listContent = CreateFrame("Frame", nil, list)
    listContent:SetSize(228, 1)
    list:SetScrollChild(listContent)
    panel.list = list
    panel.listContent = listContent

    panel.rows = {}
    local function EnsureRows(count)
        while #panel.rows < count do
            local row = CreateNameRow(listContent, #panel.rows + 1)
            row:SetScript("OnClick", function(self)
                if self.entry then
                    panel.selected = self.entry
                    panel:Refresh()
                end
            end)
            row:SetScript("OnMouseWheel", function(self, delta)
                local scroll = list
                local maxScroll = math.max(0, scroll:GetVerticalScrollRange() or 0)
                local value = (scroll:GetVerticalScroll() or 0) - delta * ns.UI.Style.spacing.listRowPitchDouble * 3
                scroll:SetVerticalScroll(math.min(maxScroll, math.max(0, value)))
            end)
            panel.rows[#panel.rows + 1] = row
        end
    end
    panel.EnsureRows = EnsureRows

    local detail = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    detail:SetPoint("TOPLEFT", 252, -86)
    detail:SetSize(696, 396)
    detail:SetBackdrop(DETAIL_BACKDROP)
    panel.detail = detail

    panel.detailEmpty = detail:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    panel.detailEmpty:SetPoint("CENTER", 0, 20)
    panel.detailEmpty:SetWidth(628)
    panel.detailEmpty:SetJustifyH("CENTER")
    panel.detailEmpty:SetText(L.WM_NAMES_SELECT)

    local content = CreateFrame("Frame", nil, detail)
    content:SetAllPoints(detail)
    panel.detailContent = content

    panel.detailName = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    panel.detailName:SetPoint("TOPLEFT", 14, -14)
    panel.detailName:SetWidth(668)
    panel.detailName:SetJustifyH("LEFT")

    panel.detailZh = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    panel.detailZh:SetPoint("TOPLEFT", 14, -40)
    panel.detailZh:SetWidth(668)
    panel.detailZh:SetJustifyH("LEFT")

    panel.detailMeta = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.detailMeta:SetPoint("TOPLEFT", 14, -62)
    panel.detailMeta:SetWidth(668)
    panel.detailMeta:SetJustifyH("LEFT")

    local reasonTitle = content:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    reasonTitle:SetPoint("TOPLEFT", 14, -166)
    reasonTitle:SetText(L.WM_NAMES_REASON)

    panel.detailReason = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.detailReason:SetPoint("TOPLEFT", 14, -186)
    panel.detailReason:SetWidth(668)
    panel.detailReason:SetJustifyH("LEFT")
    panel.detailReason:SetSpacing(2)

    panel.copyButton = ns.UI:CreateButton(content, L.WM_NAMES_COPY, 110, 22, function()
        local entry = panel.selected
        if entry then
            ns:CopyText(entry.name)
            ns:Print(string.format(L.WM_NAMES_COPIED, entry.name))
        end
    end)
    panel.copyButton:SetPoint("BOTTOMLEFT", 14, 14)

    local disclaimer = content:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    disclaimer:SetPoint("BOTTOMRIGHT", -14, 17)
    disclaimer:SetWidth(400)
    disclaimer:SetJustifyH("RIGHT")
    disclaimer:SetText(L.WM_NAMES_DISCLAIMER)

    function panel:UpdateDetail(entry)
        if not entry then
            self.detailContent:Hide()
            self.detailEmpty:Show()
            return
        end

        self.detailEmpty:Hide()
        self.detailContent:Show()

        local color = { 1, 1, 1 }
        if entry.classes and entry.classes[1] then
            color = ns.Data:GetClassColor(nil, entry.classes[1])
        end
        self.detailName:SetText(entry.name)
        self.detailName:SetTextColor(color[1], color[2], color[3])

        local meaning = entry.meaning and (" · " .. entry.meaning) or ""
        self.detailZh:SetText((entry.zh or "") .. meaning)

        local factionName = entry.faction and ns.Data:GetFactionName(entry.faction) or L.WM_SHARED_ANY
        local raceName = entry.race and ns.Data:GetRaceName(entry.race) or L.WM_SHARED_ANY
        local classes = {}
        for _, token in ipairs(entry.classes or {}) do
            classes[#classes + 1] = ns.Data:GetClassName(nil, token)
        end

        local cultureName = entry.culture and ns.Names:GetCultureName(entry.culture) or L.WM_SHARED_ANY
        local dimensionName = ns.Names:GetDimensionLabel(entry.dimension)
        local lines = {
            string.format("%s: %s    %s: %s", L.WM_NAMES_FACTION_LABEL, factionName, L.WM_NAMES_RACE_LABEL, raceName),
            string.format("%s: %s    %s: %s", L.WM_NAMES_CULTURE_LABEL, cultureName, L.WM_NAMES_DIMENSION_LABEL, dimensionName),
            string.format("%s: %s", L.WM_NAMES_CLASS_LABEL, #classes > 0 and table.concat(classes, " / ") or L.WM_SHARED_ANY),
        }
        if entry.organization then
            lines[#lines + 1] = string.format("%s: %s", L.WM_NAMES_ORGANIZATION_LABEL, entry.organization)
        end
        if entry.lore then
            lines[#lines + 1] = string.format("%s: %s", L.WM_NAMES_LORE_LABEL, entry.lore)
        end
        self.detailMeta:SetText(table.concat(lines, "\n"))

        self.detailReason:SetText(entry.reason or "")
    end

    function panel:Refresh()
        if not self.rows then
            return
        end

        local entries = ns.Names:GetFiltered(self.faction, self.dimension, self.classFilter, self.culture)
        local rowCount = math.min(#entries, 240)
        self:EnsureRows(rowCount)
        self.listContent:SetHeight(math.max(1, rowCount * ns.UI.Style.spacing.listRowPitchDouble))
        local maxScroll = math.max(0, self.list:GetVerticalScrollRange() or 0)
        if (self.list:GetVerticalScroll() or 0) > maxScroll then
            self.list:SetVerticalScroll(maxScroll)
        end

        local selectedFound = false
        if self.selected then
            for index = 1, #entries do
                if entries[index].name == self.selected.name then
                    selectedFound = true
                    break
                end
            end
        end
        if not selectedFound then
            self.selected = entries[1]
        end

        local dimensionLabel = self.dimension == "All" and L.WM_NAMES_DIM_ALL or ns.Names:GetDimensionLabel(self.dimension)
        self.dimensionDropdown:SetText(string.format("%s: %s", L.WM_NAMES_DIMENSION_LABEL, dimensionLabel))

        local factionLabel = self.faction == "All" and L.WM_SHARED_ALL or ns.Data:GetFactionName(self.faction)
        self.factionDropdown:SetText(string.format("%s: %s", L.WM_NAMES_FACTION_LABEL, factionLabel))

        local cultureLabel = self.culture == "All" and L.WM_NAMES_DIM_ALL or ns.Names:GetCultureName(self.culture)
        self.cultureDropdown:SetText(string.format("%s: %s", L.WM_NAMES_CULTURE_LABEL, cultureLabel))

        if self.classFilter == 0 then
            self.classButton:SetText(string.format("%s: %s", L.WM_SHARED_CLASS, L.WM_SHARED_ALL))
        else
            self.classButton:SetText(string.format("%s: %s", L.WM_SHARED_CLASS, ns.Data:GetClassName(self.classFilter)))
        end

        for index, row in ipairs(self.rows) do
            local entry = entries[index]
            if entry then
                row.entry = entry
                row.name:SetText(entry.name)
                row.zh:SetText((entry.zh or "") .. (entry.meaning and (" · " .. entry.meaning) or ""))
                row.meaning:SetText(entry.meaning or "")
                row.culture:SetText(ns.Names:GetCultureName(entry.culture))

                local color = { 1, 1, 1 }
                if entry.classes and entry.classes[1] then
                    color = ns.Data:GetClassColor(nil, entry.classes[1])
                end
                row.name:SetTextColor(color[1], color[2], color[3])

                row.faction:SetText(ns.Data:GetFactionName(entry.faction))
                local factionColors = ns.UI.Style.colors
                if entry.faction == "Alliance" then
                    row.faction:SetTextColor(factionColors.alliance[1], factionColors.alliance[2], factionColors.alliance[3])
                elseif entry.faction == "Horde" then
                    row.faction:SetTextColor(factionColors.horde[1], factionColors.horde[2], factionColors.horde[3])
                else
                    row.faction:SetTextColor(factionColors.warn[1], factionColors.warn[2], factionColors.warn[3])
                end

                if self.selected and entry.name == self.selected.name then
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

ns.UI.CreateNamesPanel = CreateNames
