local addonName, ns = ...
local L = ns.L

local ROW_HEIGHT = 26
local MAX_ROWS = 10


local function FormatMoney(copper)
    copper = math.floor(tonumber(copper) or 0)
    if GetMoneyString then
        return GetMoneyString(copper)
    end
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local rest = copper % 100
    return string.format("%d金 %d银 %d铜", gold, silver, rest)
end

local function CreateVendorTab(panel)
    local hostUI = WarbandMateAPI:GetUI()
    if not hostUI then
        return
    end

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetText(L.WM_VENDOR_TITLE)

    panel.summary = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.summary:SetPoint("TOPLEFT", 0, -28)
    panel.summary:SetText("")

    panel.autoStatus = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.autoStatus:SetPoint("TOPLEFT", 0, -52)
    panel.autoStatus:SetText("")

    panel.autoHint = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    panel.autoHint:SetPoint("TOPLEFT", 0, -74)
    panel.autoHint:SetWidth(620)
    panel.autoHint:SetJustifyH("LEFT")
    panel.autoHint:SetText(L.WM_VENDOR_AUTO_HINT)

    panel.lastService = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.lastService:SetPoint("TOPLEFT", 0, -96)
    panel.lastService:SetText("")

    panel.repairCost = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.repairCost:SetPoint("TOPLEFT", 0, -118)
    panel.repairCost:SetText("")

    local settingsButton = hostUI:CreateButton(panel, L.WM_VENDOR_OPEN_SETTINGS, 150, 22, function()
        if WarbandMateAPI.OpenSettingsPage then
            WarbandMateAPI:OpenSettingsPage("vendor")
        elseif WarbandMateAPI.OpenSettings then
            WarbandMateAPI:OpenSettings()
        end
    end)
    settingsButton:SetPoint("TOPLEFT", 0, -144)
    panel.settingsButton = settingsButton

    panel.junkTitle = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    panel.junkTitle:SetPoint("TOPLEFT", 0, -182)
    panel.junkTitle:SetText(L.WM_VENDOR_JUNK_TITLE)

    local headers = {
        { text = L.WM_VENDOR_COL_ITEM, x = 30, width = 500, justify = "LEFT" },
        { text = L.WM_VENDOR_COL_COUNT, x = 560, width = 100, justify = "RIGHT" },
    }
    local headerColor = hostUI.Style and hostUI.Style.colors.header or { 0.75, 0.68, 0.5 }
    for _, header in ipairs(headers) do
        local label = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        label:SetPoint("TOPLEFT", header.x, -198)
        label:SetWidth(header.width)
        label:SetJustifyH(header.justify)
        label:SetText(header.text)
        label:SetTextColor(headerColor[1], headerColor[2], headerColor[3])
    end

    panel.empty = panel:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    panel.empty:SetPoint("TOPLEFT", 0, -216)
    panel.empty:SetText(L.WM_VENDOR_JUNK_EMPTY)

    panel.rows = {}

    local listScroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    listScroll:SetPoint("TOPLEFT", 0, -214)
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

            local icon = row:CreateTexture(nil, "ARTWORK")
            icon:SetSize(20, 20)
            icon:SetPoint("LEFT", 4, 0)
            row.icon = icon

            local name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            name:SetPoint("LEFT", 30, 0)
            name:SetWidth(500)
            name:SetJustifyH("LEFT")
            row.name = name

            local quantity = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            quantity:SetPoint("LEFT", 560, 0)
            quantity:SetWidth(100)
            quantity:SetJustifyH("RIGHT")
            row.quantity = quantity

            row:Hide()
            panel.rows[index] = row
        end
    end
    panel.EnsureRows = EnsureRows

    function panel:Refresh()
        local settings = ns.Vendor:EnsureDB()
        local open = ns.Vendor:IsMerchantOpen()
        local cost, canRepair = ns.Vendor:GetRepairCost()
        local junk = ns.Vendor:GetJunkItems()
        local junkCount = ns.Vendor:GetJunkCount()

        self.summary:SetText(string.format(
            L.WM_VENDOR_SUMMARY,
            open and L.WM_VENDOR_MERCHANT or L.WM_VENDOR_NO_MERCHANT,
            FormatMoney(cost or 0),
            junkCount or 0
        ))

        local function onOff(value)
            return value and L.WM_VENDOR_ON or L.WM_VENDOR_OFF
        end
        self.autoStatus:SetText(string.format(
            L.WM_VENDOR_AUTO_STATUS,
            onOff(settings.autoRepair),
            onOff(settings.autoSellJunk)
        ))
        if settings.autoRepair or settings.autoSellJunk then
            local good = hostUI.Style.colors.good
            self.autoStatus:SetTextColor(good[1], good[2], good[3])
        else
            local bad = hostUI.Style.colors.bad
            self.autoStatus:SetTextColor(bad[1], bad[2], bad[3])
        end

        local last = ns.Vendor.lastService
        if last and last.idle then
            self.lastService:SetText(L.WM_VENDOR_LAST_IDLE)
        elseif last then
            self.lastService:SetText(string.format(
                L.WM_VENDOR_LAST_SERVICE,
                FormatMoney(last.repaired or 0),
                last.sold or 0
            ))
        else
            self.lastService:SetText(L.WM_VENDOR_LAST_NONE)
        end

        if open and canRepair then
            self.repairCost:SetText(string.format(L.WM_VENDOR_REPAIR_COST, FormatMoney(cost or 0)))
        elseif open then
            self.repairCost:SetText(L.WM_VENDOR_CANNOT_REPAIR)
        else
            self.repairCost:SetText("")
        end

        self.empty:SetShown(#junk == 0)
        self.empty:SetText(open and L.WM_VENDOR_JUNK_EMPTY or L.WM_VENDOR_NO_MERCHANT)

        local rowCount = math.min(#junk, 80)
        self:EnsureRows(rowCount)
        self.listContent:SetHeight(math.max(1, rowCount * ROW_HEIGHT))
        local maxScroll = math.max(0, self.listScroll:GetVerticalScrollRange() or 0)
        if (self.listScroll:GetVerticalScroll() or 0) > maxScroll then
            self.listScroll:SetVerticalScroll(maxScroll)
        end

        for index, row in ipairs(self.rows) do
            local item = junk[index]
            if item then
                row.icon:SetTexture(item.icon or 134400)
                row.name:SetText(item.name or L.WM_VENDOR_UNKNOWN)
                row.quantity:SetText(tostring(item.quantity or 1))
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
    id = "vendor",
    pluginApi = 2,
    version = "1.0.0",
    name = L.WM_VENDOR_CORE_ADDON_NAME,
    tabs = {
        {
            id = "vendor",
            name = L.WM_VENDOR_TAB,
            group = "control",
            create = CreateVendorTab,
        },
    },
})

if ok and WarbandMateAPI.RegisterCommand then
    WarbandMateAPI:RegisterCommand("vendor", {
        usage = "/wm vendor",
        help = L.WM_VENDOR_COMMANDS_OPEN,
        run = function()
            WarbandMateAPI:ToggleTab("vendor")
        end,
    })
end

local function CreateSettingsPage()
    local settings = ns.Vendor:EnsureDB()
    if not (WarbandMateAPI and WarbandMateAPI.RegisterSettingsOptions) then
        return
    end

    WarbandMateAPI:RegisterSettingsOptions(L.WM_VENDOR_TITLE, {
        {
            type = "boolean",
            key = "autoRepair",
            name = L.WM_VENDOR_AUTO_REPAIR,
            description = L.WM_VENDOR_AUTO_REPAIR_DESC,
            get = function() return settings.autoRepair end,
            set = function(value) settings.autoRepair = value end,
        },
        {
            type = "boolean",
            key = "useGuildFunds",
            name = L.WM_VENDOR_USE_GUILD,
            description = L.WM_VENDOR_USE_GUILD_DESC,
            get = function() return settings.useGuildFunds end,
            set = function(value) settings.useGuildFunds = value end,
        },
        {
            type = "boolean",
            key = "autoSellJunk",
            name = L.WM_VENDOR_AUTO_SELL,
            description = L.WM_VENDOR_AUTO_SELL_DESC,
            get = function() return settings.autoSellJunk end,
            set = function(value) settings.autoSellJunk = value end,
        },
        {
            type = "boolean",
            key = "verbose",
            name = L.WM_VENDOR_VERBOSE,
            description = L.WM_VENDOR_VERBOSE_DESC,
            get = function() return settings.verbose end,
            set = function(value) settings.verbose = value end,
        },
    }, "vendor")
end

CreateSettingsPage()
