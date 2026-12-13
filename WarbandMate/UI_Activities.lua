local addonName, ns = ...
local L = ns.L

local function CreateActivities(panel)
    ns.UI.Activities = panel

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetText(L.WM_UI_TAB_ACTIVITIES)

    panel.summary = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.summary:SetPoint("TOPLEFT", 0, -26)
    panel.summary:SetWidth(900)
    panel.summary:SetJustifyH("LEFT")

    local headerY = -52
    local nameWidth = 250
    local taskWidth = 96

    local charHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    charHeader:SetPoint("TOPLEFT", 6, headerY)
    charHeader:SetText(L.WM_UI_TAB_CHARACTERS)

    for index, task in ipairs(ns.Data.tasks) do
        local header = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        header:SetPoint("TOPLEFT", nameWidth + (index - 1) * taskWidth + 8, headerY)
        header:SetWidth(taskWidth)
        header:SetJustifyH("CENTER")
        header:SetText(ns.Data:GetTaskName(task.key))
    end

    local divider = panel:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(1, 1, 1, 0.15)
    divider:SetPoint("TOPLEFT", 0, headerY - 18)
    divider:SetSize(900, 1)

    panel.rows = {}
    for rowIndex = 1, 12 do
        local row = CreateFrame("Frame", nil, panel)
        row:SetSize(900, 28)
        row:SetPoint("TOPLEFT", 0, headerY - 22 - (rowIndex - 1) * 29)

        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(1, 1, 1, rowIndex % 2 == 0 and 0.03 or 0.06)
        row.bg = bg

        local name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        name:SetPoint("TOPLEFT", 6, -4)
        name:SetWidth(180)
        name:SetJustifyH("LEFT")
        row.name = name

        local info = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        info:SetPoint("TOPLEFT", 6, -16)
        info:SetWidth(238)
        info:SetJustifyH("LEFT")
        row.info = info

        row.taskBoxes = {}
        for taskIndex, task in ipairs(ns.Data.tasks) do
            local checkbox = ns.UI:CreateCheckbox(row, "", false, function(_, checked)
                local charKey = row.charKey
                if charKey then
                    ns.Roster:SetTask(charKey, task.key, checked)
                end
            end)
            checkbox:SetPoint("TOPLEFT", nameWidth + (taskIndex - 1) * taskWidth + 40, -3)
            row.taskBoxes[task.key] = checkbox
        end

        panel.rows[rowIndex] = row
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

    panel.nextUp = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    -- Anchor to the bottom so it can never overlap the last character row.
    panel.nextUp:SetPoint("BOTTOMLEFT", 0, 34)
    panel.nextUp:SetWidth(900)
    panel.nextUp:SetJustifyH("LEFT")
    panel.nextUp:SetText("")

    panel.page = 1
    panel.pageSize = 12

    function panel:Refresh()
        if not self.rows then
            return
        end

        local chars = ns.Roster:GetAllCharacters()
        local pageCount = math.max(1, math.ceil(#chars / self.pageSize))
        if self.page > pageCount then
            self.page = pageCount
        end
        if self.page < 1 then
            self.page = 1
        end

        local incomplete = 0
        for _, char in ipairs(chars) do
            if #ns.Roster:GetIncompleteTasks(char) > 0 then
                incomplete = incomplete + 1
            end
        end

        self.summary:SetText(string.format(
            "%s: %s  |  %s: %d  |  %s: %d / %d",
            L.WM_ACTIVITIES_WEEK, ns.Roster:GetWeeklyKey(),
            L.WM_OVERVIEW_TOTAL_CHARS, #chars,
            L.WM_ACTIVITIES_INCOMPLETE_TASKS, incomplete, #chars
        ))

        self.pageText:SetText(string.format(L.WM_SHARED_PAGE_OF, self.page, pageCount))
        self.prev:SetEnabled(self.page > 1)
        self.next:SetEnabled(self.page < pageCount)

        local nextNames = {}
        for _, char in ipairs(chars) do
            local incomplete = ns.Roster:GetIncompleteTasks(char)
            if #incomplete > 0 and #nextNames < 5 then
                local taskNames = {}
                for _, taskKey in ipairs(incomplete) do
                    taskNames[#taskNames + 1] = ns.Data:GetTaskName(taskKey)
                end
                nextNames[#nextNames + 1] = string.format("%s (%s)", char.name or "?", table.concat(taskNames, "/"))
            end
        end
        if #nextNames == 0 then
            self.nextUp:SetText(L.WM_ACTIVITIES_NO_INCOMPLETE)
        else
            self.nextUp:SetText(L.WM_ACTIVITIES_NEXT_UP .. ": " .. table.concat(nextNames, ", "))
        end

        local startIndex = (self.page - 1) * self.pageSize + 1
        for index, row in ipairs(self.rows) do
            local char = chars[startIndex + index - 1]
            if char then
                row.charKey = char.key
                row.name:SetText(string.format("%s - %s", char.name or "?", char.realm or ""))
                local color = ns.Data:GetClassColor(char.classID, char.classFile)
                row.name:SetTextColor(color[1], color[2], color[3])
                row.info:SetText(string.format(
                    "%s | %s | %s | %d  %.1f",
                    ns.Data:GetFactionName(char.faction),
                    ns.Data:GetClassName(char.classID, char.classFile),
                    char.specName or L.WM_SHARED_NONE,
                    char.level or 0,
                    char.ilvl or 0
                ))

                for taskKey, checkbox in pairs(row.taskBoxes) do
                    checkbox:SetChecked(ns.Roster:IsTaskDone(char, taskKey))
                end

                row:Show()
            else
                row.charKey = nil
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

ns.UI:RegisterTab("activities", L.WM_UI_TAB_ACTIVITIES, CreateActivities)
