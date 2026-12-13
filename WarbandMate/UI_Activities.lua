local addonName, ns = ...
local L = ns.L

-- Activities split by the official categories (Delves, World Quests,
-- Dungeons, Raids, Weekly Rewards). Each sub-page lists every character on
-- one row with that category's headline numbers, like the warband tables in
-- other addons: manual weekly checkboxes stay editable, vault progress and
-- reward item levels come from the character snapshot.

local PAGE_SIZE = 14
local ROW_STEP = 26

local function VaultEntries(char, vaultType)
    local vault = char.snapshot and char.snapshot.vault
    if not vault or not vault.activities then
        return nil, false
    end
    local entries = {}
    for _, activity in ipairs(vault.activities) do
        if activity.type == vaultType then
            entries[#entries + 1] = activity
        end
    end
    if #entries == 0 then
        return nil, vault.hasRewards and true or false
    end
    table.sort(entries, function(a, b)
        return (a.index or 0) < (b.index or 0)
    end)
    local ready = false
    local rewardIlvl
    for _, entry in ipairs(entries) do
        if (entry.progress or 0) >= (entry.threshold or 0) and (entry.threshold or 0) > 0 then
            ready = true
        elseif not rewardIlvl and entry.rewardIlvl then
            rewardIlvl = entry.rewardIlvl
        end
    end
    local last = entries[#entries]
    return {
        progress = last.progress or 0,
        threshold = last.threshold or 0,
        ready = ready and vault.hasRewards and true or false,
        rewardIlvl = rewardIlvl or last.rewardIlvl,
    }, vault.hasRewards and true or false
end

local function DelvesSlot(char)
    local slot = VaultEntries(char, 4)
    return slot or VaultEntries(char, 1)
end

local function SlotText(slot)
    if not slot then
        return "—", 0.55, 0.55, 0.55
    end
    if slot.ready then
        return string.format("%d/%d", slot.progress, slot.threshold), 0.4, 1, 0.6
    end
    return string.format("%d/%d", slot.progress, slot.threshold), 1, 1, 1
end

local function RewardText(slot)
    if slot and slot.rewardIlvl then
        return tostring(slot.rewardIlvl), 1, 0.85, 0.4
    end
    return "—", 0.55, 0.55, 0.55
end

local function ClaimableText(slot)
    if slot and slot.ready then
        return "✓", 0.4, 1, 0.6
    end
    return "✗", 1, 0.3, 0.3
end

local function LockoutText(char, isRaid)
    local parts = {}
    for _, lockout in ipairs(char.lockouts or {}) do
        if (lockout.isRaid and true or false) == isRaid then
            parts[#parts + 1] = string.format("%s %d/%d", lockout.name or "?", lockout.progress or 0, lockout.total or 0)
        end
    end
    if #parts == 0 then
        return "—", 0.55, 0.55, 0.55
    end
    return table.concat(parts, " · "), 1, 1, 1
end

local function VaultColumn(vaultType, header)
    return {
        header = header or L.WM_ACT_VAULT_PROGRESS,
        width = 120,
        get = function(char)
            return SlotText(VaultEntries(char, vaultType))
        end,
    }
end

local function DelvesVaultColumn()
    return {
        header = L.WM_ACT_VAULT_PROGRESS,
        width = 120,
        get = function(char)
            return SlotText(DelvesSlot(char))
        end,
    }
end

local function RewardColumn(vaultType)
    return {
        header = L.WM_ACT_REWARD_ILVL,
        width = 100,
        get = function(char)
            if vaultType == "delves" then
                return RewardText(DelvesSlot(char))
            end
            return RewardText(VaultEntries(char, vaultType))
        end,
    }
end

local function ClaimableColumn(vaultType)
    return {
        header = L.WM_ACT_CLAIMABLE,
        width = 90,
        get = function(char)
            if vaultType == "delves" then
                return ClaimableText(DelvesSlot(char))
            end
            return ClaimableText(VaultEntries(char, vaultType))
        end,
    }
end

local function TaskColumn(taskKey)
    return {
        header = ns.Data:GetTaskName(taskKey),
        width = 118,
        task = taskKey,
    }
end

local function LockoutColumn(isRaid)
    return {
        header = L.WM_CHARACTERS_LOCKOUTS,
        width = 210,
        get = function(char)
            return LockoutText(char, isRaid)
        end,
    }
end

local function CreateActivities(panel)
    ns.UI.Activities = panel

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetText(L.WM_UI_TAB_ACTIVITIES)

    local categories = {
        { key = "delves", label = L.WM_ACT_SUBTAB_DELVES, columns = {
            TaskColumn("delves"), DelvesVaultColumn(), RewardColumn("delves"), ClaimableColumn("delves"),
        } },
        { key = "world", label = L.WM_ACT_SUBTAB_WORLD, columns = {
            TaskColumn("world"), TaskColumn("timewalking"), VaultColumn(6), RewardColumn(6), ClaimableColumn(6),
        } },
        { key = "dungeons", label = L.WM_ACT_SUBTAB_DUNGEONS, columns = {
            TaskColumn("mplus"), VaultColumn(1), RewardColumn(1), ClaimableColumn(1), LockoutColumn(false),
        } },
        { key = "raids", label = L.WM_ACT_SUBTAB_RAIDS, columns = {
            TaskColumn("raid"), VaultColumn(3), RewardColumn(3), ClaimableColumn(3), LockoutColumn(true),
        } },
        { key = "weekly", label = L.WM_ACT_SUBTAB_WEEKLY, columns = {
            TaskColumn("weekly"), VaultColumn(1), DelvesVaultColumn(), VaultColumn(6), VaultColumn(3),
            { header = L.WM_ACT_CLAIMABLE, width = 90, get = function(char)
                local vault = char.snapshot and char.snapshot.vault
                if vault and vault.hasRewards then
                    return "✓", 0.4, 1, 0.6
                end
                return "✗", 1, 0.3, 0.3
            end },
        } },
    }

    panel.subButtons = {}
    panel.categoryPages = {}
    panel.activeCategory = "delves"

    local previousButton
    for _, category in ipairs(categories) do
        local button = ns.UI:CreateButton(panel, category.label, 118, 22, function()
            panel:SelectCategory(category.key, true)
        end)
        if previousButton then
            button:SetPoint("LEFT", previousButton, "RIGHT", 8, 0)
        else
            button:SetPoint("TOPLEFT", 0, -28)
        end
        panel.subButtons[category.key] = button
        previousButton = button
    end

    panel.summary = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.summary:SetPoint("TOPLEFT", 0, -58)
    panel.summary:SetWidth(900)
    panel.summary:SetJustifyH("LEFT")

    local NAME_X = 6
    local NAME_WIDTH = 184
    local ILVL_X = 196
    local ILVL_WIDTH = 52
    local FIRST_COL_X = 258

    for _, category in ipairs(categories) do
        local frame = CreateFrame("Frame", nil, panel)
        frame:SetPoint("TOPLEFT", 0, -82)
        frame:SetSize(940, 380)
        frame:Hide()
        category.frame = frame
        category.page = 1
        category.rows = {}

        local charHeader = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        charHeader:SetPoint("TOPLEFT", NAME_X, 0)
        charHeader:SetText(L.WM_UI_TAB_CHARACTERS)

        local ilvlHeader = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        ilvlHeader:SetPoint("TOPLEFT", ILVL_X, 0)
        ilvlHeader:SetWidth(ILVL_WIDTH)
        ilvlHeader:SetJustifyH("RIGHT")
        ilvlHeader:SetText(L.WM_SHARED_ITEM_LEVEL)

        local x = FIRST_COL_X
        for _, column in ipairs(category.columns) do
            column.x = x
            local header = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
            header:SetPoint("TOPLEFT", x, 0)
            header:SetWidth(column.width)
            header:SetJustifyH("CENTER")
            header:SetText(column.header)
            x = x + column.width + 8
        end

        local divider = frame:CreateTexture(nil, "ARTWORK")
        divider:SetColorTexture(1, 1, 1, 0.15)
        divider:SetPoint("TOPLEFT", 0, -16)
        divider:SetSize(900, 1)

        for rowIndex = 1, PAGE_SIZE do
            local row = CreateFrame("Frame", nil, frame)
            row:SetSize(910, 24)
            row:SetPoint("TOPLEFT", 0, -20 - (rowIndex - 1) * ROW_STEP)

            local bg = row:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(1, 1, 1, rowIndex % 2 == 0 and 0.03 or 0.06)
            row.bg = bg

            local name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            name:SetPoint("TOPLEFT", NAME_X, -5)
            name:SetWidth(NAME_WIDTH)
            name:SetWordWrap(false)
            name:SetJustifyH("LEFT")
            row.name = name

            local ilvl = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            ilvl:SetPoint("TOPLEFT", ILVL_X, -5)
            ilvl:SetWidth(ILVL_WIDTH)
            ilvl:SetJustifyH("RIGHT")
            row.ilvl = ilvl

            row.cells = {}
            row.taskBoxes = {}
            for _, column in ipairs(category.columns) do
                if column.task then
                    local taskKey = column.task
                    local checkbox = ns.UI:CreateCheckbox(row, "", false, function(_, checked)
                        if row.charKey then
                            ns.Roster:SetTask(row.charKey, taskKey, checked)
                        end
                    end)
                    checkbox:SetPoint("TOPLEFT", column.x + math.floor((column.width - 22) / 2), -1)
                    row.taskBoxes[taskKey] = checkbox
                else
                    local cell = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
                    cell:SetPoint("TOPLEFT", column.x, -5)
                    cell:SetWidth(column.width)
                    cell:SetWordWrap(false)
                    cell:SetJustifyH("CENTER")
                    row.cells[#row.cells + 1] = { column = column, text = cell }
                end
            end

            category.rows[rowIndex] = row
        end

        panel.categoryPages[category.key] = category
    end

    panel.prev = ns.UI:CreateButton(panel, L.WM_SHARED_PREV, 70, 22, function()
        local category = panel.categoryPages[panel.activeCategory]
        if category and category.page > 1 then
            category.page = category.page - 1
            panel:Refresh()
        end
    end)
    panel.prev:SetPoint("BOTTOMLEFT", 0, 0)

    panel.next = ns.UI:CreateButton(panel, L.WM_SHARED_NEXT, 70, 22, function()
        local category = panel.categoryPages[panel.activeCategory]
        if category then
            category.page = category.page + 1
            panel:Refresh()
        end
    end)
    panel.next:SetPoint("BOTTOMLEFT", 78, 0)

    panel.pageText = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.pageText:SetPoint("BOTTOMLEFT", 160, 6)
    panel.pageText:SetText("")

    panel.totalText = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.totalText:SetPoint("LEFT", panel.pageText, "RIGHT", 12, 0)
    panel.totalText:SetText("")

    panel.nextUp = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.nextUp:SetPoint("BOTTOMLEFT", 0, 34)
    panel.nextUp:SetWidth(900)
    panel.nextUp:SetJustifyH("LEFT")
    panel.nextUp:SetText("")

    local function SortedCharacters()
        local chars = {}
        for _, char in ipairs(ns.Roster:GetAllCharacters()) do
            chars[#chars + 1] = char
        end
        table.sort(chars, function(a, b)
            return (a.name or "") < (b.name or "")
        end)
        return chars
    end

    function panel:RefreshCategory(category)
        local chars = SortedCharacters()
        local pageCount = math.max(1, math.ceil(#chars / PAGE_SIZE))
        if category.page > pageCount then
            category.page = pageCount
        end
        if category.page < 1 then
            category.page = 1
        end

        self.pageText:SetText(string.format(L.WM_SHARED_PAGE_OF, category.page, pageCount))
        self.totalText:SetText(string.format(L.WM_SHARED_TOTAL_OF, #chars, #chars))
        self.prev:SetEnabled(category.page > 1)
        self.next:SetEnabled(category.page < pageCount)

        local startIndex = (category.page - 1) * PAGE_SIZE + 1
        for index, row in ipairs(category.rows) do
            local char = chars[startIndex + index - 1]
            if char then
                row.charKey = char.key
                row.name:SetText(char.name or "?")
                local color = ns.Data:GetClassColor(char.classID, char.classFile)
                row.name:SetTextColor(color[1], color[2], color[3])
                row.ilvl:SetText(string.format("%.0f", char.ilvl or 0))
                for taskKey, checkbox in pairs(row.taskBoxes) do
                    checkbox:SetChecked(ns.Roster:IsTaskDone(char, taskKey))
                end
                for _, entry in ipairs(row.cells) do
                    local text, r, g, b = entry.column.get(char)
                    entry.text:SetText(text or "")
                    entry.text:SetTextColor(r or 1, g or 1, b or 1)
                end
                row:Show()
            else
                row.charKey = nil
                row:Hide()
            end
        end
    end

    function panel:SelectCategory(key, fromUser)
        if fromUser then
            ns.UI:SaveSubTabScroll(self, self.activeCategory)
        end
        self.activeCategory = key
        for categoryKey, category in pairs(self.categoryPages) do
            category.frame:SetShown(categoryKey == key)
        end
        for buttonKey, button in pairs(self.subButtons) do
            button:SetButtonState(buttonKey == key and "PUSHED" or "NORMAL")
        end
        ns.UI:RestoreSubTabScroll(self, key)
        local category = self.categoryPages[key]
        if category then
            self:RefreshCategory(category)
        end
    end

    function panel:Refresh()
        if not self.categoryPages then
            return
        end

        local chars = ns.Roster:GetAllCharacters()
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

        local nextNames = {}
        for _, char in ipairs(chars) do
            local charIncomplete = ns.Roster:GetIncompleteTasks(char)
            if #charIncomplete > 0 and #nextNames < 5 then
                local taskNames = {}
                for _, taskKey in ipairs(charIncomplete) do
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

        local category = self.categoryPages[self.activeCategory or "delves"]
        if category then
            self:RefreshCategory(category)
        end
    end

    panel.refresh = panel.Refresh
    panel:SetScript("OnShow", function(self)
        self:Refresh()
    end)

    panel:SelectCategory("delves")
    panel:Refresh()
end

ns.UI:RegisterTab("activities", L.WM_UI_TAB_ACTIVITIES, CreateActivities)
