local addonName, ns = ...
local L = ns.L

-- Optional host integration. FishingMate still keeps its own window and
-- slash command, but when WarbandMate is installed it also contributes a
-- tab and the /wm fish command.
if not WarbandMateAPI or not WarbandMateAPI.RegisterPlugin then
    return
end

local COLUMN_WIDTH = 430

local function AddStatRow(parent, x, y, label)
    local left = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    left:SetPoint("TOPLEFT", x, y)
    left:SetText(label)

    local right = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    -- Anchor the value to the column's right edge, not to the frame's top-right,
    -- so the second column stays beside its labels instead of drifting off-page.
    right:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + COLUMN_WIDTH, y)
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

    panel.hostCasts = AddStatRow(panel, 0, -60, L.WM_FISH_UI_CASTS)
    panel.hostCatches = AddStatRow(panel, 0, -84, L.WM_FISH_UI_CATCHES)
    panel.hostTime = AddStatRow(panel, 0, -108, L.WM_FISH_UI_TIME)
    panel.hostCatchesPerHour = AddStatRow(panel, 0, -132, L.WM_FISH_UI_CATCHES_HOUR)
    panel.hostValue = AddStatRow(panel, 0, -156, L.WM_FISH_UI_VALUE)

    panel.hostGoldPerHour = AddStatRow(panel, COLUMN_WIDTH + 30, -60, L.WM_FISH_UI_GOLD_HOUR)
    panel.hostSkill = AddStatRow(panel, COLUMN_WIDTH + 30, -84, L.WM_FISH_UI_SKILL)
    panel.hostZone = AddStatRow(panel, COLUMN_WIDTH + 30, -108, L.WM_FISH_UI_ZONE)
    panel.hostBest = AddStatRow(panel, COLUMN_WIDTH + 30, -132, L.WM_FISH_UI_BEST)
    panel.hostLure = AddStatRow(panel, COLUMN_WIDTH + 30, -156, L.WM_FISH_UI_LURE)

    local historyTitle = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    historyTitle:SetPoint("TOPLEFT", 0, -196)
    historyTitle:SetText(L.WM_FISH_UI_HISTORY)

    panel.hostHistory = {}
    for index = 1, 5 do
        local row = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row:SetPoint("TOPLEFT", 0, -218 - (index - 1) * 18)
        row:SetWidth(900)
        row:SetJustifyH("LEFT")
        row:SetText("")
        panel.hostHistory[index] = row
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

    local editButton = hostUI:CreateButton(panel, L.WM_FISH_OPTIONS_EDIT, 110, 22, function()
        if ns.UI then
            ns.UI:ToggleEditMode()
        end
    end)
    editButton:SetPoint("LEFT", panelButton, "RIGHT", 6, 0)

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
        for index = 1, 5 do
            local entry = history[index]
            if entry then
                self.hostHistory[index]:SetText(string.format(
                    "%s | %s | %s | %s",
                    entry.date or "",
                    entry.zone or "",
                    tostring(entry.catches or 0),
                    ns:FormatMoney(entry.value or 0)
                ))
            else
                self.hostHistory[index]:SetText(index == 1 and L.WM_FISH_UI_NO_SESSION or "")
            end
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
            WarbandMateAPI:ToggleTab("fishing")
        end,
    })
end
