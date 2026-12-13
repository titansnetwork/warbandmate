local addonName, ns = ...
local L = ns.L

local ROW_HEIGHT = 26
local MAX_ROWS = 13

local function FormatMoney(copper)
    copper = math.floor(tonumber(copper) or 0)
    if GetMoneyString then
        return GetMoneyString(copper)
    end
    local gold = math.floor(math.abs(copper) / 10000)
    local silver = math.floor((math.abs(copper) % 10000) / 100)
    local rest = math.abs(copper) % 100
    local text = string.format("%d金 %d银 %d铜", gold, silver, rest)
    if copper < 0 then
        return "-" .. text
    end
    return text
end

local function CreateGoldTab(panel)
    local hostUI = WarbandMateAPI:GetUI()
    if not hostUI then
        return
    end

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetText(L.WM_GOLD_TITLE)

    panel.totalLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    panel.totalLabel:SetPoint("TOPLEFT", 0, -36)
    panel.totalLabel:SetText(L.WM_GOLD_TOTAL)

    panel.total = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")
    panel.total:SetPoint("TOPLEFT", 150, -34)
    panel.total:SetText("0")

    panel.currentLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    panel.currentLabel:SetPoint("TOPLEFT", 0, -62)
    panel.currentLabel:SetText(L.WM_GOLD_CURRENT)

    panel.current = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    panel.current:SetPoint("TOPLEFT", 150, -60)
    panel.current:SetText("0")

    panel.summary = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    panel.summary:SetPoint("TOPLEFT", 0, -86)
    panel.summary:SetText("")

    local refreshButton = hostUI:CreateButton(panel, L.WM_GOLD_COMMANDS_REFRESH, 100, 22, function()
        if not hostUI:Throttle("gold:refresh", 0.6) then
            return
        end
        ns.Gold:Record()
        panel:Refresh()
    end)
    refreshButton:SetPoint("TOPRIGHT", 0, -28)
    panel.refreshButton = refreshButton

    local historyTitle = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    historyTitle:SetPoint("TOPLEFT", 0, -120)
    historyTitle:SetText(L.WM_GOLD_HISTORY)

    local headers = {
        { text = L.WM_GOLD_COL_TIME, x = 6, width = 120, justify = "LEFT" },
        { text = L.WM_GOLD_COL_CHARACTER, x = 140, width = 240, justify = "LEFT" },
        { text = L.WM_GOLD_COL_DELTA, x = 400, width = 180, justify = "RIGHT" },
        { text = L.WM_GOLD_COL_TOTAL, x = 600, width = 240, justify = "RIGHT" },
    }
    local headerColor = hostUI.Style and hostUI.Style.colors.header or { 0.75, 0.68, 0.5 }
    for _, header in ipairs(headers) do
        local label = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        label:SetPoint("TOPLEFT", header.x, -140)
        label:SetWidth(header.width)
        label:SetJustifyH(header.justify)
        label:SetText(header.text)
        label:SetTextColor(headerColor[1], headerColor[2], headerColor[3])
    end

    panel.rows = {}

    local listScroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    listScroll:SetPoint("TOPLEFT", 0, -156)
    listScroll:SetPoint("BOTTOMRIGHT", 0, 0)
    listScroll:EnableMouseWheel(true)
    listScroll:SetScript("OnMouseWheel", function(self, delta)
        local maxScroll = math.max(0, self:GetVerticalScrollRange() or 0)
        local value = (self:GetVerticalScroll() or 0) - delta * ROW_HEIGHT * 3
        self:SetVerticalScroll(math.min(maxScroll, math.max(0, value)))
    end)
    local listContent = CreateFrame("Frame", nil, listScroll)
    listContent:SetSize(900, 1)
    listScroll:SetScrollChild(listContent)
    panel.listScroll = listScroll
    panel.listContent = listContent

    local function EnsureRows(count)
        while #panel.rows < count do
            local index = #panel.rows + 1
            local row = CreateFrame("Frame", nil, listContent)
            row:SetSize(900, ROW_HEIGHT)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)

            local bg = row:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.03 or 0.06)

            local timeText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            timeText:SetPoint("LEFT", 6, 0)
            timeText:SetWidth(120)
            timeText:SetJustifyH("LEFT")
            row.time = timeText

            local name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            name:SetPoint("LEFT", 140, 0)
            name:SetWidth(240)
            name:SetJustifyH("LEFT")
            row.name = name

            local delta = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            delta:SetPoint("LEFT", 400, 0)
            delta:SetWidth(180)
            delta:SetJustifyH("RIGHT")
            row.delta = delta

            local total = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            total:SetPoint("LEFT", 600, 0)
            total:SetWidth(240)
            total:SetJustifyH("RIGHT")
            row.total = total

            row:Hide()
            panel.rows[index] = row
        end
    end
    panel.EnsureRows = EnsureRows

    panel.empty = panel:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    panel.empty:SetPoint("TOPLEFT", 0, -146)
    panel.empty:SetText(L.WM_GOLD_EMPTY)

    function panel:Refresh()
        local total, chars = ns.Gold:GetTotal()
        local current = ns.Gold:GetCurrent()
        local entries = ns.Gold:GetEntryCount()
        local history = ns.Gold:GetHistory(100)
        local rowCount = math.min(#history, 100)
        self:EnsureRows(rowCount)
        self.listContent:SetHeight(math.max(1, rowCount * ROW_HEIGHT))
        local maxScroll = math.max(0, self.listScroll:GetVerticalScrollRange() or 0)
        if (self.listScroll:GetVerticalScroll() or 0) > maxScroll then
            self.listScroll:SetVerticalScroll(maxScroll)
        end

        self.total:SetText(FormatMoney(total))
        self.current:SetText(FormatMoney(current))
        self.summary:SetText(string.format(L.WM_GOLD_SUMMARY, chars or 0, entries or 0))
        self.empty:SetShown(#history == 0)

        for index, row in ipairs(self.rows) do
            local entry = history[index]
            if entry then
                row.time:SetText(date("%m-%d %H:%M", entry.at or 0))
                row.name:SetText(entry.name or L.WM_GOLD_UNKNOWN)
                local delta = entry.delta or 0
                row.delta:SetText(FormatMoney(delta))
                if delta < 0 then
                    row.delta:SetTextColor(1, 0.35, 0.35)
                else
                    row.delta:SetTextColor(0.4, 1, 0.6)
                end
                row.total:SetText(FormatMoney(entry.total or 0))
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

local ok = WarbandMateAPI:RegisterPlugin({
    id = "gold",
    pluginApi = 2,
    version = "1.0.0",
    name = L.WM_GOLD_CORE_ADDON_NAME,
    tabs = {
        {
            id = "gold",
            name = L.WM_GOLD_TAB,
            group = "character",
            subOf = "characters",
            create = CreateGoldTab,
        },
    },
})

if ok and WarbandMateAPI.RegisterCommand then
    WarbandMateAPI:RegisterCommand("gold", {
        usage = "/wm gold",
        help = L.WM_GOLD_COMMANDS_OPEN,
        run = function()
            WarbandMateAPI:OpenCharacterTab("gold")
        end,
    })
end
