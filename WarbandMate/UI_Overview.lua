local addonName, ns = ...
local L = ns.L

local function CreateStatRow(parent, label, y)
    local left = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    left:SetPoint("TOPLEFT", 0, y)
    left:SetText(label)

    local right = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    -- Anchor to the left column's top-right corner. A "RIGHT" (center) point
    -- would offset from the frame's vertical center and push every value
    -- half a panel too low.
    right:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -8, y)
    right:SetWidth(170)
    right:SetJustifyH("RIGHT")
    right:SetText("--")
    return right
end

local function CreateOverview(panel)
    local left = CreateFrame("Frame", nil, panel)
    left:SetPoint("TOPLEFT", 0, 0)
    -- 12-column grid: left/right halves are 6 columns (468px) each.
    left:SetSize(468, 479)
    panel.left = left

    local title = left:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetText(L.WM_UI_TAB_OVERVIEW)

    panel.total = CreateStatRow(left, L.WM_OVERVIEW_TOTAL_CHARS, -36)
    panel.maxLevel = CreateStatRow(left, L.WM_OVERVIEW_MAX_LEVEL_CHARS, -58)
    panel.coverage = CreateStatRow(left, L.WM_OVERVIEW_COVERAGE, -80)
    panel.allianceCoverage = CreateStatRow(left, L.WM_OVERVIEW_ALLIANCE_COVERAGE, -102)
    panel.hordeCoverage = CreateStatRow(left, L.WM_OVERVIEW_HORDE_COVERAGE, -124)
    panel.totalGold = CreateStatRow(left, L.WM_OVERVIEW_TOTAL_GOLD, -146)
    panel.avgIlvl = CreateStatRow(left, L.WM_OVERVIEW_AVG_ILVL, -168)
    panel.vaultReady = CreateStatRow(left, L.WM_OVERVIEW_VAULT_READY, -190)
    panel.roleDistribution = CreateStatRow(left, L.WM_OVERVIEW_ROLE_DISTRIBUTION, -212)

    local classTitle = left:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    classTitle:SetPoint("TOPLEFT", 0, -244)
    classTitle:SetText(L.WM_OVERVIEW_CLASS_DISTRIBUTION)

    panel.classRows = {}
    for index, class in ipairs(ns.Data.classes) do
        local y = -274 - (index - 1) * 16
        local swatch = left:CreateTexture(nil, "ARTWORK")
        swatch:SetSize(10, 10)
        swatch:SetPoint("TOPLEFT", 0, y - 2)
        swatch:SetColorTexture(class.color[1], class.color[2], class.color[3], 1)

        local name = left:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        name:SetPoint("LEFT", swatch, "RIGHT", 5, 0)
        name:SetText(ns.Data:GetClassName(class.id))

        local alliance = left:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        alliance:SetPoint("TOPRIGHT", left, "TOPRIGHT", -66, y)
        alliance:SetWidth(34)
        alliance:SetJustifyH("RIGHT")
        alliance:SetText("0")

        local horde = left:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        horde:SetPoint("TOPRIGHT", left, "TOPRIGHT", -8, y)
        horde:SetWidth(34)
        horde:SetJustifyH("RIGHT")
        horde:SetText("0")

        panel.classRows[class.id] = {
            alliance = alliance,
            horde = horde,
        }
    end

    local legendA = left:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    legendA:SetPoint("TOPRIGHT", left, "TOPRIGHT", -66, -258)
    legendA:SetWidth(34)
    legendA:SetJustifyH("RIGHT")
    legendA:SetText("A")
    legendA:SetTextColor(0.3, 0.6, 1)

    local legendH = left:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    legendH:SetPoint("TOPRIGHT", left, "TOPRIGHT", -8, -258)
    legendH:SetWidth(34)
    legendH:SetJustifyH("RIGHT")
    legendH:SetText("H")
    legendH:SetTextColor(1, 0.35, 0.35)

    local dataVersion = left:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    dataVersion:SetPoint("BOTTOMLEFT", 0, 0)
    dataVersion:SetText(string.format("%s: %s", L.WM_SHARED_DATA_VERSION, ns.Data.version))
    panel.dataVersion = dataVersion



    -- Narrower matrix: slimmer race label column and 26px class columns
    -- (24x12 cells) keep the whole grid inside the content viewport.
    local raceLabelWidth = 120
    local cellWidth = 26
    local cellHeight = 12
    local rowHeight = 14

    local right = CreateFrame("Frame", nil, panel)
    right:SetPoint("TOPLEFT", 480, 0)
    right:SetSize(raceLabelWidth + #ns.Data.classes * cellWidth + 10, 44 + #ns.Data.races * 14 + 12)
    panel.right = right

    local divider = panel:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(1, 1, 1, 0.08)
    divider:SetPoint("TOPLEFT", right, "TOPLEFT", -6, -50)
    divider:SetSize(1, 44 + #ns.Data.races * 14)
    panel.divider = divider

    local gridTitle = right:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    gridTitle:SetPoint("TOPLEFT", 0, 0)
    gridTitle:SetText(L.WM_OVERVIEW_RACE_CLASS_MATRIX)

    local headerY = -26

    panel.gridCells = {}

    for classIndex, class in ipairs(ns.Data.classes) do
        local header = right:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        header:SetPoint("TOPLEFT", raceLabelWidth + (classIndex - 1) * cellWidth, headerY)
        header:SetWidth(cellWidth)
        header:SetJustifyH("CENTER")
        header:SetText(ns.Data:GetClassShort(class.id))
        header:SetTextColor(class.color[1], class.color[2], class.color[3])
    end

    for raceIndex, race in ipairs(ns.Data.races) do
        local y = headerY - 18 - (raceIndex - 1) * rowHeight
        local raceLabel = right:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        raceLabel:SetPoint("TOPLEFT", 0, y)
        raceLabel:SetWidth(raceLabelWidth - 4)
        raceLabel:SetJustifyH("LEFT")
        raceLabel:SetText(ns.Data:GetRaceName(race.token))
        if race.faction == "Alliance" then
            raceLabel:SetTextColor(0.35, 0.65, 1)
        elseif race.faction == "Horde" then
            raceLabel:SetTextColor(1, 0.35, 0.35)
        else
            raceLabel:SetTextColor(1, 0.82, 0.2)
        end

        panel.gridCells[race.token] = {}
        for classIndex, class in ipairs(ns.Data.classes) do
            local cell = CreateFrame("Frame", nil, right)
            cell:SetSize(cellWidth - 2, cellHeight)
            cell:SetPoint("TOPLEFT", raceLabelWidth + (classIndex - 1) * cellWidth, y + 1)
            cell:EnableMouse(true)

            local bg = cell:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(0.1, 0.1, 0.1, 0.6)
            cell.bg = bg

            local text = cell:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            text:SetPoint("CENTER")
            text:SetText("")
            cell.text = text

            cell.race = race
            cell.class = class

            cell:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(string.format(L.WM_OVERVIEW_TOOLTIP_RACE_CLASS, ns.Data:GetRaceName(race.token), ns.Data:GetClassName(class.id)))

                if not race.classes[class.token] then
                    GameTooltip:AddLine(L.WM_OVERVIEW_TOOLTIP_INVALID, 1, 0.3, 0.3, true)
                else
                    local bucket = ns.Coverage:GetCell(race.token, class.token)
                    local count = bucket and bucket.count or 0
                    GameTooltip:AddLine(string.format(L.WM_OVERVIEW_TOOLTIP_COUNT, count), 1, 1, 1)

                    if bucket then
                        for index = 1, math.min(#bucket.chars, 8) do
                            local char = bucket.chars[index]
                            local color = ns.Data:GetClassColor(char.classID, char.classFile)
                            GameTooltip:AddLine(string.format(
                                "%s - %s (%s)",
                                char.name or "?",
                                char.realm or "",
                                char.specName or L.WM_SHARED_NONE
                            ), color[1], color[2], color[3])
                        end
                        if #bucket.chars > 8 then
                            GameTooltip:AddLine("...", 0.7, 0.7, 0.7)
                        end
                    else
                        GameTooltip:AddLine(L.WM_OVERVIEW_TOOLTIP_NO_CHARS, 0.8, 0.8, 0.8)
                    end

                    if bucket then
                        GameTooltip:AddLine(L.WM_OVERVIEW_TOOLTIP_CLICK, 0.7, 0.7, 0.7)
                    end
                end
                GameTooltip:Show()
            end)

            cell:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)

            cell:SetScript("OnMouseUp", function(_, button)
                if button ~= "LeftButton" then
                    return
                end
                local bucket = ns.Coverage:GetCell(race.token, class.token)
                if bucket and bucket.chars[1] then
                    ns.UI:SetSelectedCharacter(bucket.chars[1].key)
                end
            end)

            panel.gridCells[race.token][class.token] = cell
        end
    end

    panel.refresh = function(self)
        local coverage = ns.Coverage:Get()
        local maxLevel = GetMaxPlayerLevel and GetMaxPlayerLevel() or 0
        local maxLevelCount = 0
        for _, char in ipairs(ns.Roster:GetAllCharacters()) do
            if maxLevel > 0 and (char.level or 0) >= maxLevel then
                maxLevelCount = maxLevelCount + 1
            end
        end

        self.total:SetText(tostring(coverage.characterCount))
        self.maxLevel:SetText(tostring(maxLevelCount))
        self.coverage:SetText(string.format(
            L.WM_OVERVIEW_COVERAGE_FORMAT,
            coverage.covered,
            coverage.total,
            ns.Coverage:GetCoveragePercent(coverage)
        ))
        self.allianceCoverage:SetText(string.format(
            L.WM_OVERVIEW_COVERAGE_FORMAT,
            coverage.factions.Alliance.covered,
            coverage.factions.Alliance.total,
            ns.Coverage:GetCoveragePercent(coverage.factions.Alliance)
        ))
        self.hordeCoverage:SetText(string.format(
            L.WM_OVERVIEW_COVERAGE_FORMAT,
            coverage.factions.Horde.covered,
            coverage.factions.Horde.total,
            ns.Coverage:GetCoveragePercent(coverage.factions.Horde)
        ))

        local totalGold = 0
        local ilvlSum = 0
        local ilvlCount = 0
        local vaultReady = 0
        for _, char in ipairs(ns.Roster:GetAllCharacters()) do
            totalGold = totalGold + (char.gold or 0)
            local snapshot = char.snapshot
            local ilvl = snapshot and snapshot.gear and snapshot.gear.equippedIlvl or char.ilvl
            if (ilvl or 0) > 0 then
                ilvlSum = ilvlSum + ilvl
                ilvlCount = ilvlCount + 1
            end
            if snapshot and snapshot.vault and snapshot.vault.hasRewards then
                vaultReady = vaultReady + 1
            end
        end

        self.totalGold:SetText(ns:FormatMoney(totalGold))
        if ilvlCount > 0 then
            self.avgIlvl:SetText(string.format("%.1f", ilvlSum / ilvlCount))
        else
            self.avgIlvl:SetText(L.WM_OVERVIEW_NO_SNAPSHOT)
        end
        self.vaultReady:SetText(string.format(L.WM_OVERVIEW_VAULT_READY_FORMAT, vaultReady))

        local roleCounts = coverage.roleCounts and coverage.roleCounts.All or { TANK = 0, HEALER = 0, DAMAGER = 0 }
        self.roleDistribution:SetText(string.format(
            "%s · %s · %s",
            string.format(L.WM_OVERVIEW_ROLE_FORMAT, ns.Data:GetRoleName("TANK"), roleCounts.TANK or 0),
            string.format(L.WM_OVERVIEW_ROLE_FORMAT, ns.Data:GetRoleName("HEALER"), roleCounts.HEALER or 0),
            string.format(L.WM_OVERVIEW_ROLE_FORMAT, ns.Data:GetRoleName("DAMAGER"), roleCounts.DAMAGER or 0)
        ))

        for _, class in ipairs(ns.Data.classes) do
            local row = self.classRows[class.id]
            if row then
                local alliance = coverage.classCounts.Alliance and coverage.classCounts.Alliance[class.id] or 0
                local horde = coverage.classCounts.Horde and coverage.classCounts.Horde[class.id] or 0
                row.alliance:SetText(tostring(alliance))
                row.horde:SetText(tostring(horde))
            end
        end

        for raceToken, cells in pairs(self.gridCells) do
            local race = ns.Data:GetRace(raceToken)
            for classToken, cell in pairs(cells) do
                local class = ns.Data.classByToken[classToken]
                if race and class and race.classes[classToken] then
                    local bucket = coverage.cells[raceToken] and coverage.cells[raceToken][classToken]
                    if bucket and bucket.count > 0 then
                        cell.bg:SetColorTexture(class.color[1], class.color[2], class.color[3], 0.35)
                        cell.text:SetText(tostring(bucket.count))
                        cell.text:SetTextColor(1, 1, 1)
                    else
                        cell.bg:SetColorTexture(0.35, 0.12, 0.12, 0.8)
                        cell.text:SetText("")
                    end
                else
                    cell.bg:SetColorTexture(0.08, 0.08, 0.08, 0.8)
                    cell.text:SetText("")
                end
            end
        end
    end

    panel:SetScript("OnShow", function(self)
        if self.refresh then
            self.refresh(self)
        end
    end)

    panel.refresh(panel)
end

ns.UI.CreateOverviewPanel = CreateOverview
