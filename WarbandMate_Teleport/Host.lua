local addonName, ns = ...
local L = ns.L

local ROW_HEIGHT = 28
local MAX_ROWS = 14

local function CreateTeleportTab(panel)
    local hostUI = WarbandMateAPI:GetUI()
    if not hostUI then
        return
    end

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetText(L.WM_TP_TITLE)

    panel.summary = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.summary:SetPoint("TOPLEFT", 0, -28)
    panel.summary:SetText("")

    local search = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    search:SetSize(240, 20)
    search:SetPoint("TOPLEFT", 0, -52)
    search:SetAutoFocus(false)
    search:SetScript("OnTextChanged", function(self)
        panel.filter = string.lower(self:GetText() or "")
        panel:Refresh()
    end)
    search:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    panel.search = search

    local scanButton = hostUI:CreateButton(panel, L.WM_TP_SCAN, 100, 22, function()
        ns.Teleport:Scan()
        panel:Refresh()
    end)
    scanButton:SetPoint("TOPRIGHT", 0, -50)
    panel.scanButton = scanButton

    panel.empty = panel:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    panel.empty:SetPoint("TOPLEFT", 0, -88)
    panel.empty:SetText(L.WM_TP_EMPTY)

    panel.rows = {}

    local listScroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    listScroll:SetPoint("TOPLEFT", 0, -80)
    listScroll:SetPoint("BOTTOMRIGHT", 0, 0)
    listScroll:EnableMouseWheel(true)
    listScroll:SetScript("OnMouseWheel", function(self, delta)
        local maxScroll = math.max(0, self:GetVerticalScrollRange() or 0)
        local value = (self:GetVerticalScroll() or 0) - delta * (ROW_HEIGHT + 2) * 3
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
            local row = CreateFrame("Button", nil, listContent)
            row:SetSize(900, ROW_HEIGHT)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * (ROW_HEIGHT + 2))

            local bg = row:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.03 or 0.06)
            row.bg = bg

            local icon = row:CreateTexture(nil, "ARTWORK")
            icon:SetSize(20, 20)
            icon:SetPoint("LEFT", 4, 0)
            row.icon = icon

            local name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            name:SetPoint("LEFT", 30, 0)
            name:SetWidth(600)
            name:SetJustifyH("LEFT")
            row.name = name

            local kind = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
            kind:SetPoint("LEFT", 650, 0)
            kind:SetWidth(100)
            kind:SetJustifyH("LEFT")
            row.kind = kind

            local hint = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
            hint:SetPoint("RIGHT", -6, 0)
            hint:SetText(L.WM_TP_CLICK)
            row.hint = hint

            row:SetScript("OnClick", function(self)
                if not self.entry then
                    return
                end
                local ok, err = ns.Teleport:Use(self.entry)
                if not ok then
                    WarbandMateAPI:Print(tostring(err))
                end
            end)
            row:SetScript("OnMouseWheel", function(self, delta)
                local maxScroll = math.max(0, listScroll:GetVerticalScrollRange() or 0)
                local value = (listScroll:GetVerticalScroll() or 0) - delta * (ROW_HEIGHT + 2) * 3
                listScroll:SetVerticalScroll(math.min(maxScroll, math.max(0, value)))
            end)

            row:Hide()
            panel.rows[index] = row
        end
    end
    panel.EnsureRows = EnsureRows

    function panel:Refresh()
        local entries = ns.Teleport:GetEntries()
        local filter = self.filter or ""
        local filtered = {}
        for _, entry in ipairs(entries) do
            if filter == "" or string.find(string.lower(entry.name or ""), filter, 1, true) then
                filtered[#filtered + 1] = entry
            end
        end

        self.summary:SetText(string.format(L.WM_TP_SUMMARY, #filtered))
        self.empty:SetShown(#filtered == 0)

        local rowCount = math.min(#filtered, 80)
        self:EnsureRows(rowCount)
        self.listContent:SetHeight(math.max(1, rowCount * (ROW_HEIGHT + 2)))
        local maxScroll = math.max(0, self.listScroll:GetVerticalScrollRange() or 0)
        if (self.listScroll:GetVerticalScroll() or 0) > maxScroll then
            self.listScroll:SetVerticalScroll(maxScroll)
        end

        for index, row in ipairs(self.rows) do
            local entry = filtered[index]
            if entry then
                row.entry = entry
                row.icon:SetTexture(entry.icon or 134400)
                row.name:SetText(entry.name or "?")
                if entry.kind == "spell" then
                    row.kind:SetText(L.WM_TP_SPELL)
                elseif entry.kind == "toy" then
                    row.kind:SetText(L.WM_TP_TOY)
                else
                    row.kind:SetText(L.WM_TP_ITEM)
                end
                row:Show()
            else
                row.entry = nil
                row:Hide()
            end
        end
    end

    panel.filter = ""
    panel.refresh = panel.Refresh
    panel:SetScript("OnShow", function(self)
        self:Refresh()
    end)
    panel:Refresh()
end

local ok = WarbandMateAPI:RegisterPlugin({
    id = "teleport",
    pluginApi = 2,
    version = "1.0.0",
    name = L.WM_TP_CORE_ADDON_NAME,
    tabs = {
        {
            id = "teleport",
            name = L.WM_TP_TAB,
            group = "quest",
            create = CreateTeleportTab,
        },
    },
})

if ok and WarbandMateAPI.RegisterCommand then
    WarbandMateAPI:RegisterCommand("tp", {
        usage = "/wm tp",
        help = L.WM_TP_COMMANDS_OPEN,
        run = function()
            WarbandMateAPI:ToggleTab("teleport")
        end,
    })
end
