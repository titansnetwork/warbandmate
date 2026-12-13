local addonName, ns = ...
local L = ns.L

local ROLE_ORDER = { "All", "TANK", "HEALER", "DAMAGER" }

local function CreateGaps(panel)
    ns.UI.Gaps = panel

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetText(L.WM_GAPS_TITLE)

    panel.summary = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.summary:SetPoint("TOPLEFT", 0, -26)
    panel.summary:SetWidth(900)
    panel.summary:SetJustifyH("LEFT")

    panel.mode = "race"
    panel.factionFilter = "All"
    panel.classFilter = 0
    panel.roleFilter = "All"
    panel.page = 1
    panel.pageSize = 17

    local modeRace = ns.UI:CreateButton(panel, L.WM_GAPS_MODE_RACE_CLASS, 104, 22, function()
        panel.mode = "race"
        panel.page = 1
        panel:Refresh()
    end)
    modeRace:SetPoint("TOPLEFT", 0, -52)
    panel.modeRace = modeRace

    local modeSpec = ns.UI:CreateButton(panel, L.WM_GAPS_MODE_SPEC_ROLE, 104, 22, function()
        panel.mode = "spec"
        panel.page = 1
        panel:Refresh()
    end)
    modeSpec:SetPoint("LEFT", modeRace, "RIGHT", 6, 0)
    panel.modeSpec = modeSpec

    local factionAll = ns.UI:CreateButton(panel, L.WM_SHARED_ALL, 70, 22, function()
        panel.factionFilter = "All"
        panel.page = 1
        panel:Refresh()
    end)
    factionAll:SetPoint("LEFT", modeSpec, "RIGHT", 18, 0)
    panel.factionAll = factionAll

    local factionAlliance = ns.UI:CreateButton(panel, L.WM_SHARED_ALLIANCE, 80, 22, function()
        panel.factionFilter = "Alliance"
        panel.page = 1
        panel:Refresh()
    end)
    factionAlliance:SetPoint("LEFT", factionAll, "RIGHT", 6, 0)
    panel.factionAlliance = factionAlliance

    local factionHorde = ns.UI:CreateButton(panel, L.WM_SHARED_HORDE, 80, 22, function()
        panel.factionFilter = "Horde"
        panel.page = 1
        panel:Refresh()
    end)
    factionHorde:SetPoint("LEFT", factionAlliance, "RIGHT", 6, 0)
    panel.factionHorde = factionHorde

    local roleButton = ns.UI:CreateButton(panel, "", 110, 22, function()
        local nextIndex = 1
        for index, role in ipairs(ROLE_ORDER) do
            if role == panel.roleFilter then
                nextIndex = index + 1
                break
            end
        end
        if nextIndex > #ROLE_ORDER then
            nextIndex = 1
        end
        panel.roleFilter = ROLE_ORDER[nextIndex]
        panel.page = 1
        panel:Refresh()
    end)
    roleButton:SetPoint("LEFT", modeSpec, "RIGHT", 18, 0)
    roleButton:Hide()
    panel.roleButton = roleButton

    panel.classButton = ns.UI:CreateButton(panel, "", 140, 22, function()
        panel.classFilter = panel.classFilter + 1
        if panel.classFilter > #ns.Data.classes then
            panel.classFilter = 0
        end
        panel.page = 1
        panel:Refresh()
    end)
    panel.classButton:SetPoint("LEFT", factionHorde, "RIGHT", 18, 0)

    local headers = {
        { text = L.WM_GAPS_COL_RACE, x = 8, width = 180, justify = "LEFT" },
        { text = L.WM_GAPS_COL_CLASS, x = 210, width = 140, justify = "LEFT" },
        { text = L.WM_GAPS_COL_FACTION, x = 370, width = 100, justify = "LEFT" },
        { text = L.WM_GAPS_COL_STATUS, x = 500, width = 120, justify = "LEFT" },
    }
    for _, header in ipairs(headers) do
        local label = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        label:SetPoint("TOPLEFT", header.x, -80)
        label:SetWidth(header.width)
        label:SetJustifyH(header.justify)
        label:SetText(header.text)
        label:SetTextColor(0.75, 0.68, 0.5)
    end

    panel.rows = {}
    for index = 1, panel.pageSize do
        local row = CreateFrame("Frame", nil, panel)
        row:SetSize(900, 22)
        row:SetPoint("TOPLEFT", 0, -96 - (index - 1) * 23)

        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.03 or 0.06)
        row.bg = bg

        local race = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        race:SetPoint("LEFT", 8, 0)
        race:SetWidth(180)
        race:SetJustifyH("LEFT")
        row.race = race

        local class = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        class:SetPoint("LEFT", 210, 0)
        class:SetWidth(140)
        class:SetJustifyH("LEFT")
        row.class = class

        local faction = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        faction:SetPoint("LEFT", 370, 0)
        faction:SetWidth(100)
        faction:SetJustifyH("LEFT")
        row.faction = faction

        local hint = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        hint:SetPoint("LEFT", 500, 0)
        hint:SetText(L.WM_OVERVIEW_MISSING)
        row.hint = hint

        panel.rows[index] = row
    end

    panel.prev = ns.UI:CreateButton(panel, L.WM_SHARED_PREV, 70, 22, function()
        if panel.page > 1 then
            panel.page = panel.page - 1
            panel:Refresh()
        end
    end)
    panel.prev:SetPoint("BOTTOMLEFT", 0, 0)

    panel.next = ns.UI:CreateButton(panel, L.WM_SHARED_NEXT, 70, 22, function()
        panel.page = panel.page + 1
        panel:Refresh()
    end)
    panel.next:SetPoint("BOTTOMLEFT", 78, 0)

    panel.pageText = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.pageText:SetPoint("BOTTOMLEFT", 160, 6)
    panel.pageText:SetText("")

    function panel:GetMissing()
        local coverage = ns.Coverage:Get()
        local source = coverage.missing
        if self.factionFilter ~= "All" then
            source = coverage.factions[self.factionFilter].missing
        end

        local result = {}
        for _, entry in ipairs(source) do
            if self.classFilter == 0 or entry.class.id == self.classFilter then
                result[#result + 1] = entry
            end
        end
        return result
    end

    function panel:GetSpecEntries()
        local coverage = ns.Coverage:Get()
        local result = {}
        for _, spec in ipairs(ns.Data.specs or {}) do
            local class = ns.Data.classByToken[spec.class]
            local classMatches = self.classFilter == 0 or (class and class.id == self.classFilter)
            local roleMatches = self.roleFilter == "All" or spec.role == self.roleFilter
            if classMatches and roleMatches then
                result[#result + 1] = {
                    spec = spec,
                    class = class,
                    count = coverage.specCounts[spec.id] or 0,
                }
            end
        end
        return result
    end

    function panel:Refresh()
        if not self.rows then
            return
        end

        local coverage = ns.Coverage:Get()
        local isRace = self.mode == "race"
        local entries = isRace and self:GetMissing() or self:GetSpecEntries()

        self.factionAll:SetShown(isRace)
        self.factionAlliance:SetShown(isRace)
        self.factionHorde:SetShown(isRace)
        self.roleButton:SetShown(not isRace)

        self.classButton:ClearAllPoints()
        if isRace then
            self.classButton:SetPoint("LEFT", self.factionHorde, "RIGHT", 18, 0)
        else
            self.classButton:SetPoint("LEFT", self.roleButton, "RIGHT", 18, 0)
        end

        self.modeRace:SetButtonState(isRace and "PUSHED" or "NORMAL")
        self.modeSpec:SetButtonState(not isRace and "PUSHED" or "NORMAL")

        local pageCount = math.max(1, math.ceil(#entries / self.pageSize))
        if self.page > pageCount then
            self.page = pageCount
        end
        if self.page < 1 then
            self.page = 1
        end

        if isRace then
            self.summary:SetText(string.format("%s  |  %s", string.format(L.WM_GAPS_SUMMARY, #entries), L.WM_GAPS_TITLE))
        else
            self.summary:SetText(string.format(
                "%s  |  %s",
                string.format(L.WM_GAPS_SPEC_SUMMARY, coverage.coveredSpecCount, coverage.totalSpecCount),
                string.format(L.WM_GAPS_SPEC_MISSING, #coverage.missingSpecs)
            ))
        end

        self.pageText:SetText(string.format(L.WM_SHARED_PAGE_OF, self.page, pageCount))
        self.prev:SetEnabled(self.page > 1)
        self.next:SetEnabled(self.page < pageCount)

        if self.classFilter == 0 then
            self.classButton:SetText(string.format("%s: %s", L.WM_SHARED_CLASS, L.WM_SHARED_ALL))
        else
            self.classButton:SetText(string.format("%s: %s", L.WM_SHARED_CLASS, ns.Data:GetClassName(self.classFilter)))
        end

        local roleLabel = self.roleFilter == "All" and L.WM_SHARED_ALL or ns.Data:GetRoleName(self.roleFilter)
        self.roleButton:SetText(string.format("%s: %s", L.WM_SHARED_ROLE, roleLabel))

        self.factionAll:SetButtonState(self.factionFilter == "All" and "PUSHED" or "NORMAL")
        self.factionAlliance:SetButtonState(self.factionFilter == "Alliance" and "PUSHED" or "NORMAL")
        self.factionHorde:SetButtonState(self.factionFilter == "Horde" and "PUSHED" or "NORMAL")

        local startIndex = (self.page - 1) * self.pageSize + 1
        for index, row in ipairs(self.rows) do
            local entry = entries[startIndex + index - 1]
            if entry then
                if isRace then
                    row.race:SetText(ns.Data:GetRaceName(entry.race.token))
                    row.race:SetTextColor(1, 1, 1)
                    row.class:SetText(ns.Data:GetClassName(entry.class.id))
                    local color = ns.Data:GetClassColor(entry.class.id)
                    row.class:SetTextColor(color[1], color[2], color[3])
                    row.faction:SetText(entry.faction and ns.Data:GetFactionName(entry.faction) or ns.Data:GetFactionName(entry.race.faction))
                    row.hint:SetText(L.WM_OVERVIEW_MISSING)
                    row.hint:SetTextColor(0.55, 0.55, 0.55)
                else
                    row.race:SetText(ns.Data:GetSpecName(entry.spec.id))
                    local color = entry.class and entry.class.color or { 1, 1, 1 }
                    row.race:SetTextColor(color[1], color[2], color[3])
                    row.class:SetText(entry.class and ns.Data:GetClassName(entry.class.id) or "?")
                    row.class:SetTextColor(color[1], color[2], color[3])
                    row.faction:SetText(ns.Data:GetRoleName(entry.spec.role))
                    if entry.count > 0 then
                        row.hint:SetText(string.format(L.WM_OVERVIEW_TOOLTIP_COUNT, entry.count))
                        row.hint:SetTextColor(0.4, 0.9, 0.4)
                    else
                        row.hint:SetText(L.WM_OVERVIEW_MISSING)
                        row.hint:SetTextColor(0.55, 0.55, 0.55)
                    end
                end
                row:Show()
            else
                row:Hide()
            end
        end
    end

    panel.refresh = panel.Refresh
    panel:SetScript("OnShow", function(self)
        self:Refresh()
    end)
    panel:Refresh()
end

-- Gaps are covered by the overview race/class matrix; the tab is retired.
