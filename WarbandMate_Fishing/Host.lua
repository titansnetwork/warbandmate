local addonName, ns = ...
local L = ns.L

-- Optional host integration. FishingMate still keeps its own window and
-- slash command, but when WarbandMate is installed it also contributes a
-- tab and the /wm fish command.
if not WarbandMateAPI or not WarbandMateAPI.RegisterPlugin then
    return
end

local HISTORY_BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local HISTORY_ROW_HEIGHT = 36
local HISTORY_MAX_ROWS = 20

local function AddStatRow(parent, x, y, label, columnWidth)
    local left = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    left:SetPoint("TOPLEFT", x, y)
    left:SetText(label)

    local right = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    -- Anchor the value to the column's right edge, not to the frame's top-right.
    right:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + (columnWidth or 456), y)
    right:SetWidth(150)
    right:SetJustifyH("RIGHT")
    right:SetText("--")
    return right
end

local function CreateFishingTab(panel)
    local hostUI = WarbandMateAPI:GetUI()
    if not hostUI then
        return
    end

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetText(L.WM_FISH_CORE_ADDON_TITLE)

    local statusLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    statusLabel:SetPoint("TOPLEFT", 0, -30)
    statusLabel:SetText(L.WM_FISH_UI_STATUS)

    local status = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    status:SetPoint("LEFT", statusLabel, "RIGHT", 8, 0)
    status:SetText(L.WM_FISH_UI_IDLE)
    panel.hostStatus = status

    -- Left column: current session stats. Right column: saved history in its
    -- own scroll area, so more than a handful of sessions stay reachable.
    local statsTitle = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    statsTitle:SetPoint("TOPLEFT", 0, -52)
    statsTitle:SetText(L.WM_FISH_UI_STATS)
    statsTitle:SetTextColor(0.85, 0.7, 0.35)

    local divider = panel:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(1, 1, 1, 0.14)
    divider:SetSize(1, 404)
    divider:SetPoint("TOPLEFT", 474, -52)

    panel.hostCasts = AddStatRow(panel, 0, -76, L.WM_FISH_UI_CASTS)
    panel.hostCatches = AddStatRow(panel, 0, -100, L.WM_FISH_UI_CATCHES)
    panel.hostTime = AddStatRow(panel, 0, -124, L.WM_FISH_UI_TIME)
    panel.hostCatchesPerHour = AddStatRow(panel, 0, -148, L.WM_FISH_UI_CATCHES_HOUR)
    panel.hostValue = AddStatRow(panel, 0, -172, L.WM_FISH_UI_VALUE)
    panel.hostGoldPerHour = AddStatRow(panel, 0, -196, L.WM_FISH_UI_GOLD_HOUR)
    panel.hostSkill = AddStatRow(panel, 0, -220, L.WM_FISH_UI_SKILL)
    panel.hostZone = AddStatRow(panel, 0, -244, L.WM_FISH_UI_ZONE)
    panel.hostBest = AddStatRow(panel, 0, -268, L.WM_FISH_UI_BEST)
    panel.hostLure = AddStatRow(panel, 0, -292, L.WM_FISH_UI_LURE)

    local historyTitle = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    historyTitle:SetPoint("TOPLEFT", 492, -52)
    historyTitle:SetText(L.WM_FISH_UI_HISTORY)
    historyTitle:SetTextColor(0.85, 0.7, 0.35)

    local historyHolder = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    historyHolder:SetPoint("TOPLEFT", 492, -76)
    historyHolder:SetSize(456, 400)
    historyHolder:SetBackdrop(HISTORY_BACKDROP)

    local historyScroll = CreateFrame("ScrollFrame", nil, historyHolder, "UIPanelScrollFrameTemplate")
    historyScroll:SetPoint("TOPLEFT", 6, -6)
    historyScroll:SetPoint("BOTTOMRIGHT", -6, 6)
    historyScroll:EnableMouseWheel(true)
    historyScroll:SetScript("OnMouseWheel", function(self, delta)
        local maxScroll = math.max(0, self:GetVerticalScrollRange() or 0)
        local value = (self:GetVerticalScroll() or 0) - delta * HISTORY_ROW_HEIGHT * 2
        self:SetVerticalScroll(math.min(maxScroll, math.max(0, value)))
    end)

    local historyContent = CreateFrame("Frame", nil, historyScroll)
    historyContent:SetSize(428, 400)
    historyScroll:SetScrollChild(historyContent)
    panel.hostHistoryContent = historyContent

    panel.hostHistory = {}
    for index = 1, HISTORY_MAX_ROWS do
        local y = -((index - 1) * HISTORY_ROW_HEIGHT)
        local line1 = historyContent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        line1:SetPoint("TOPLEFT", 0, y)
        line1:SetWidth(428)
        line1:SetWordWrap(false)
        line1:SetJustifyH("LEFT")
        local line2 = historyContent:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        line2:SetPoint("TOPLEFT", 0, y - 16)
        line2:SetWidth(428)
        line2:SetWordWrap(false)
        line2:SetJustifyH("LEFT")
        panel.hostHistory[index] = { line1 = line1, line2 = line2 }
    end

    local endButton = hostUI:CreateButton(panel, L.WM_FISH_UI_END, 100, 22, function()
        if not hostUI:Throttle("fishing:end", 0.6) then
            return
        end
        if ns.Tracking then
            ns.Tracking:EndSession("manual")
            ns:Print(L.WM_FISH_TRACKING_SESSION_END)
        end
    end)
    endButton:SetPoint("BOTTOMLEFT", 0, 0)

    local resetButton = hostUI:CreateButton(panel, L.WM_FISH_UI_RESET, 100, 22, function()
        if not hostUI:Throttle("fishing:reset", 0.6) then
            return
        end
        if ns.Tracking then
            ns.Tracking:DiscardSession()
            ns:Print(L.WM_FISH_TRACKING_RESET)
        end
    end)
    resetButton:SetPoint("LEFT", endButton, "RIGHT", 6, 0)

    local settingsButton = hostUI:CreateButton(panel, L.WM_FISH_UI_SETTINGS, 100, 22, function()
        if WarbandMateAPI.OpenSettingsPage then
            WarbandMateAPI:OpenSettingsPage("fishing")
        elseif ns.Options then
            ns.Options:Open()
        end
    end)
    settingsButton:SetPoint("LEFT", resetButton, "RIGHT", 6, 0)

    local panelButton = hostUI:CreateButton(panel, L.WM_FISH_UI_PANEL, 110, 22, function()
        if ns.UI then
            ns.UI:TogglePanel()
        end
    end)
    panelButton:SetPoint("LEFT", settingsButton, "RIGHT", 6, 0)

    function panel:Refresh()
        if not self.hostStatus then
            return
        end

        if ns.UI and ns.UI.GetStatusText then
            self.hostStatus:SetText(ns.UI:GetStatusText())
        end

        local stats = ns.Tracking and ns.Tracking:GetStats()
        if stats then
            self.hostCasts:SetText(tostring(stats.casts or 0))
            self.hostCatches:SetText(tostring(stats.catches or 0))
            self.hostTime:SetText(ns:FormatDuration(stats.duration or 0))
            self.hostCatchesPerHour:SetText(string.format("%.1f", stats.catchesPerHour or 0))
            self.hostValue:SetText(ns:FormatMoney(stats.value or 0))
            self.hostGoldPerHour:SetText(ns:FormatMoney(math.floor(stats.goldPerHour or 0)))
            self.hostZone:SetText(stats.zone or L.WM_FISH_CORE_MSG_UNKNOWN)
            if stats.best then
                self.hostBest:SetText(string.format("%s x%d", stats.best.name or L.WM_FISH_CORE_MSG_UNKNOWN, stats.best.quantity or 1))
            else
                self.hostBest:SetText(L.WM_FISH_CORE_MSG_NONE)
            end
        else
            self.hostCasts:SetText("0")
            self.hostCatches:SetText("0")
            self.hostTime:SetText("0:00")
            self.hostCatchesPerHour:SetText("0.0")
            self.hostValue:SetText("0")
            self.hostGoldPerHour:SetText("0")
            self.hostZone:SetText(ns.Tracking and ns.Tracking:GetZoneName() or L.WM_FISH_CORE_MSG_UNKNOWN)
            self.hostBest:SetText(L.WM_FISH_CORE_MSG_NONE)
        end

        local rank, _, modifier = 0, 0, 0
        if ns.Tracking then
            rank, _, modifier = ns.Tracking:GetFishingSkill()
        end
        local rankText = tostring(rank or 0)
        if modifier and modifier > 0 then
            rankText = string.format("%s (+%d)", rankText, modifier)
        end
        self.hostSkill:SetText(rankText)

        local lureName
        if ns.Gear then
            local _, name = ns.Gear:GetActiveLure()
            lureName = name
        end
        self.hostLure:SetText(lureName or L.WM_FISH_CORE_MSG_NONE)

        local history = ns.db and ns.db.history or {}
        for index, row in ipairs(self.hostHistory) do
            local entry = history[index]
            if entry then
                row.line1:SetText(string.format("%s | %s", entry.date or "", entry.zone or ""))
                row.line2:SetText(string.format(
                    "%s %d | %s | %s",
                    L.WM_FISH_UI_CATCHES,
                    entry.catches or 0,
                    ns:FormatMoney(entry.value or 0),
                    ns:FormatDuration(entry.duration or 0)
                ))
                row.line1:Show()
                row.line2:Show()
            elseif index == 1 and #history == 0 then
                row.line1:SetText(L.WM_FISH_UI_NO_SESSION)
                row.line1:Show()
                row.line2:Hide()
            else
                row.line1:Hide()
                row.line2:Hide()
            end
        end
        if self.hostHistoryContent then
            self.hostHistoryContent:SetSize(428, math.max(400, #history * HISTORY_ROW_HEIGHT))
        end
    end

    panel.refresh = panel.Refresh
    panel:Refresh()
end

local ok = WarbandMateAPI:RegisterPlugin({
    id = "fishing",
    pluginApi = 1,
    version = ns.version,
    name = L.WM_FISH_CORE_ADDON_TITLE,
    tabs = {
        {
            id = "fishing",
            name = L.WM_FISH_UI_TAB,
            group = "profession",
            subOf = "professions",
            create = CreateFishingTab,
        },
    },
})

if ok and WarbandMateAPI.RegisterCommand then
    WarbandMateAPI:RegisterCommand("fish", {
        usage = "/wm fish [edit|panel]",
        help = L.WM_FISH_COMMANDS_OPEN_TAB,
        run = function(rest)
            local argument = strtrim(rest or ""):lower()
            if argument == "edit" and ns.UI and ns.UI.ToggleEditMode then
                ns.UI:ToggleEditMode()
                return
            end
            if argument == "panel" and ns.UI and ns.UI.TogglePanel then
                ns.UI:TogglePanel()
                return
            end
            if WarbandMateAPI.OpenProfessionTab then
                WarbandMateAPI:OpenProfessionTab("fishing")
            else
                WarbandMateAPI:ToggleTab("fishing")
            end
        end,
    })
end
