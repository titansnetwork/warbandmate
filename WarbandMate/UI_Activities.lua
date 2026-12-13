local addonName, ns = ...
local L = ns.L

-- Weekly Activities is a statistics panel, modelled on the warband weekly
-- tables in other addons: every character gets one dense row per category
-- (Delves, World Quests, Dungeons, Raids, Weekly Rewards), shown in a
-- scrolling table — no pagination and no "next up" footer. Manual weekly
-- checkboxes stay editable; vault progress/reward shares come from snapshots.

local ROW_STEP = 20
local MAX_ROWS = 80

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
    return "✗", 1, 0.35, 0.35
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

local function VaultColumn(vaultType, width)
    return {
        header = L.WM_ACT_VAULT_PROGRESS,
        width = width or 130,
        get = function(char)
            return SlotText(VaultEntries(char, vaultType))
        end,
    }
end

local function DelvesVaultColumn(width)
    return {
        header = L.WM_ACT_VAULT_PROGRESS,
        width = width or 150,
        get = function(char)
            return SlotText(DelvesSlot(char))
        end,
    }
end

local function RewardColumn(vaultType, width)
    return {
        header = L.WM_ACT_REWARD_ILVL,
        width = width or 110,
        get = function(char)
            if vaultType == "delves" then
                return RewardText(DelvesSlot(char))
            end
            return RewardText(VaultEntries(char, vaultType))
        end,
    }
end

local function ClaimableColumn(vaultType, width)
    return {
        header = L.WM_ACT_CLAIMABLE,
        width = width or 90,
        get = function(char)
            if vaultType == "delves" then
                return ClaimableText(DelvesSlot(char))
            end
            return ClaimableText(VaultEntries(char, vaultType))
        end,
    }
end

local function TaskColumn(taskKey, width)
    return {
        header = ns.Data:GetTaskName(taskKey),
        width = width or 88,
        task = taskKey,
    }
end

local function LockoutColumn(isRaid, width)
    return {
        header = L.WM_CHARACTERS_LOCKOUTS,
        width = width or 160,
        get = function(char)
            return LockoutText(char, isRaid)
        end,
    }
end

local function LastSeenColumn(width)
    return {
        header = L.WM_SHARED_LAST_SEEN,
        width = width or 90,
        get = function(char)
            return ns:FormatRelativeTime(char.lastSeen), 0.62, 0.62, 0.62
        end,
    }
end

local function CreateActivities(panel)
    ns.UI.Activities = panel

    local title = ns.UI:MakeLabel(panel, "pageTitle", 0, 0)
    title:SetText(L.WM_UI_TAB_ACTIVITIES)

    local categories = {
        { key = "delves", label = L.WM_ACT_SUBTAB_DELVES, columns = {
            TaskColumn("delves"), DelvesVaultColumn(150), RewardColumn("delves", 120), ClaimableColumn("delves", 100), LastSeenColumn(100),
        } },
        { key = "world", label = L.WM_ACT_SUBTAB_WORLD, columns = {
            TaskColumn("world", 80), TaskColumn("timewalking", 80), VaultColumn(6, 110), RewardColumn(6, 110), ClaimableColumn(6, 90), LastSeenColumn(90),
        } },
        { key = "dungeons", label = L.WM_ACT_SUBTAB_DUNGEONS, columns = {
            TaskColumn("mplus"), VaultColumn(1, 130), RewardColumn(1, 100), ClaimableColumn(1, 90), LockoutColumn(false, 160),
        } },
        { key = "raids", label = L.WM_ACT_SUBTAB_RAIDS, columns = {
            TaskColumn("raid"), VaultColumn(3, 130), RewardColumn(3, 100), ClaimableColumn(3, 90), LockoutColumn(true, 160),
        } },
        { key = "weekly", label = L.WM_ACT_SUBTAB_WEEKLY, columns = {
            TaskColumn("weekly"), VaultColumn(1, 92), DelvesVaultColumn(92), VaultColumn(6, 92), VaultColumn(3, 92),
            { header = L.WM_ACT_CLAIMABLE, width = 90, get = function(char)
                local vault = char.snapshot and char.snapshot.vault
                if vault and vault.hasRewards then
                    return "✓", 0.4, 1, 0.6
                end
                return "✗", 1, 0.35, 0.35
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
    local LEVEL_X = 254
    local LEVEL_WIDTH = 44
    local FIRST_COL_X = 306

    local function CreateCategoryRow(category, rowIndex)
        local row = CreateFrame("Frame", nil, category.scrollContent)
        row:SetSize(912, 18)
        row:SetPoint("TOPLEFT", 0, -(rowIndex - 1) * ROW_STEP)

        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(1, 1, 1, rowIndex % 2 == 0 and 0.03 or 0.06)
        row.bg = bg

        local name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        name:SetPoint("TOPLEFT", NAME_X, -3)
        name:SetWidth(NAME_WIDTH)
        name:SetWordWrap(false)
        name:SetJustifyH("LEFT")
        row.name = name

        local ilvl = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        ilvl:SetPoint("TOPLEFT", ILVL_X, -3)
        ilvl:SetWidth(ILVL_WIDTH)
        ilvl:SetJustifyH("RIGHT")
        row.ilvl = ilvl

        local level = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        level:SetPoint("TOPLEFT", LEVEL_X, -3)
        level:SetWidth(LEVEL_WIDTH)
        level:SetJustifyH("RIGHT")
        level:SetTextColor(0.62, 0.62, 0.62)
        row.level = level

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
                checkbox:SetPoint("TOPLEFT", column.x + math.floor((column.width - 22) / 2), -2)
                row.taskBoxes[taskKey] = checkbox
            else
                local cell = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
                cell:SetPoint("TOPLEFT", column.x, -3)
                cell:SetWidth(column.width)
                cell:SetWordWrap(false)
                cell:SetJustifyH("CENTER")
                row.cells[#row.cells + 1] = { column = column, text = cell }
            end
        end

        category.rows[rowIndex] = row
        return row
    end

    for _, category in ipairs(categories) do
        local frame = CreateFrame("Frame", nil, panel)
        frame:SetPoint("TOPLEFT", 0, -82)
        frame:SetSize(940, 424)
        frame:Hide()
        category.frame = frame
        category.rows = {}
        category.scrollPos = 0

        local charHeader = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        charHeader:SetPoint("TOPLEFT", NAME_X, 0)
        charHeader:SetText(L.WM_UI_TAB_CHARACTERS)

        local ilvlHeader = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        ilvlHeader:SetPoint("TOPLEFT", ILVL_X, 0)
        ilvlHeader:SetWidth(ILVL_WIDTH)
        ilvlHeader:SetJustifyH("RIGHT")
        ilvlHeader:SetText(L.WM_SHARED_ITEM_LEVEL)

        local levelHeader = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        levelHeader:SetPoint("TOPLEFT", LEVEL_X, 0)
        levelHeader:SetWidth(LEVEL_WIDTH)
        levelHeader:SetJustifyH("RIGHT")
        levelHeader:SetText(L.WM_SHARED_LEVEL)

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
        divider:SetSize(912, 1)

        local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 0, -20)
        scroll:SetPoint("BOTTOMRIGHT", 0, 0)
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(self, delta)
            local maxScroll = math.max(0, self:GetVerticalScrollRange() or 0)
            local value = (self:GetVerticalScroll() or 0) - delta * ROW_STEP * 3
            self:SetVerticalScroll(math.min(maxScroll, math.max(0, value)))
        end)
        local content = CreateFrame("Frame", nil, scroll)
        content:SetSize(912, 1)
        scroll:SetScrollChild(content)
        category.scroll = scroll
        category.scrollContent = content

        panel.categoryPages[category.key] = category
    end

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
        local rowCount = math.min(#chars, MAX_ROWS)
        while #category.rows < rowCount do
            CreateCategoryRow(category, #category.rows + 1)
        end
        category.scrollContent:SetHeight(math.max(1, rowCount * ROW_STEP))

        for index, row in ipairs(category.rows) do
            local char = chars[index]
            if char then
                row.charKey = char.key
                row.name:SetText(char.name or "?")
                local color = ns.Data:GetClassColor(char.classID, char.classFile)
                row.name:SetTextColor(color[1], color[2], color[3])
                row.ilvl:SetText(string.format("%.0f", char.ilvl or 0))
                row.level:SetText(tostring(char.level or 0))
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
        local previous = self.categoryPages[self.activeCategory]
        if fromUser and previous and previous.scroll then
            previous.scrollPos = previous.scroll:GetVerticalScroll() or 0
        end
        self.activeCategory = key
        for categoryKey, category in pairs(self.categoryPages) do
            category.frame:SetShown(categoryKey == key)
        end
        for buttonKey, button in pairs(self.subButtons) do
            ns.UI:HighlightTabButton(button, buttonKey == key)
        end
        local category = self.categoryPages[key]
        if category then
            self:RefreshCategory(category)
            if category.scroll then
                category.scroll:SetVerticalScroll(category.scrollPos or 0)
            end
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
