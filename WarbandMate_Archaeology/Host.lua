local addonName, ns = ...
local L = ns.L

local SITE_ROWS = 10
local RACE_ROWS = 12
local ROW_HEIGHT = 26

local function CreateArchaeologyTab(panel)
    local hostUI = WarbandMateAPI:GetUI()
    if not hostUI then
        return
    end

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetText(L.WM_ARCH_TITLE)

    panel.summary = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.summary:SetPoint("TOPLEFT", 0, -28)
    panel.summary:SetText("")

    local scanButton = hostUI:CreateButton(panel, L.WM_ARCH_SCAN, 100, 22, function()
        local ok, count = ns.Archaeology:Scan()
        if ok then
            WarbandMateAPI:Print(string.format(L.WM_ARCH_SCANNED, count or 0))
        else
            WarbandMateAPI:Print(tostring(count))
        end
        panel:Refresh()
    end)
    scanButton:SetPoint("TOPRIGHT", 0, -26)
    panel.scanButton = scanButton

    panel.lastScan = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    panel.lastScan:SetPoint("TOPLEFT", 0, -52)
    panel.lastScan:SetText("")

    panel.legacy = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    panel.legacy:SetPoint("TOPLEFT", 0, -70)
    panel.legacy:SetWidth(900)
    panel.legacy:SetJustifyH("LEFT")
    panel.legacy:SetText(L.WM_ARCH_LEGACY)

    panel.empty = panel:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    panel.empty:SetPoint("TOPLEFT", 0, -100)
    panel.empty:SetText(L.WM_ARCH_NO_DATA)

    local siteTitle = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    siteTitle:SetPoint("TOPLEFT", 0, -110)
    siteTitle:SetText(L.WM_ARCH_SITES)

    panel.siteRows = {}
    for index = 1, SITE_ROWS do
        local row = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row:SetPoint("TOPLEFT", 0, -134 - (index - 1) * ROW_HEIGHT)
        row:SetWidth(440)
        row:SetJustifyH("LEFT")
        row:Hide()
        panel.siteRows[index] = row
    end

    local raceTitle = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    raceTitle:SetPoint("TOPLEFT", 480, -110)
    raceTitle:SetText(L.WM_ARCH_RACES)

    panel.raceRows = {}
    for index = 1, RACE_ROWS do
        local row = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row:SetPoint("TOPLEFT", 480, -134 - (index - 1) * ROW_HEIGHT)
        row:SetWidth(460)
        row:SetJustifyH("LEFT")
        row:Hide()
        panel.raceRows[index] = row
    end

    function panel:Refresh()
        local snapshot = ns.Archaeology:GetSnapshot()
        local sites = snapshot.sites or {}
        local races = snapshot.races or {}
        local mapName = snapshot.mapName or L.WM_ARCH_UNAVAILABLE

        self.summary:SetText(string.format(L.WM_ARCH_SUMMARY, mapName, #sites, #races))
        self.empty:SetShown(#sites == 0 and #races == 0)
        if #sites == 0 and #races == 0 then
            self.empty:SetText(ns.Archaeology:IsAvailable() and L.WM_ARCH_NO_DATA or L.WM_ARCH_UNAVAILABLE)
        end

        local lastScan = ns.Archaeology:GetLastScan()
        if lastScan and lastScan > 0 then
            self.lastScan:SetText(string.format(L.WM_ARCH_LAST_SCAN, date("%Y-%m-%d %H:%M", lastScan)))
        else
            self.lastScan:SetText("")
        end

        for index, row in ipairs(self.siteRows) do
            local site = sites[index]
            if site then
                row:SetText(site.name or tostring(site.researchSiteID or "?"))
                row:Show()
            else
                row:Hide()
            end
        end

        for index, row in ipairs(self.raceRows) do
            local race = races[index]
            if race then
                row:SetText(string.format("%s  %s", race.name or "?", string.format(L.WM_ARCH_FRAGMENTS, race.collected or 0, race.required or 0)))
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
    id = "archaeology",
    pluginApi = 2,
    version = "1.0.0",
    name = L.WM_ARCH_CORE_ADDON_NAME,
    tabs = {
        {
            id = "archaeology",
            name = L.WM_ARCH_TAB,
            group = "profession",
            subOf = "professions",
            create = CreateArchaeologyTab,
        },
    },
})

if ok and WarbandMateAPI.RegisterCommand then
    WarbandMateAPI:RegisterCommand("arch", {
        usage = "/wm arch",
        help = L.WM_ARCH_COMMANDS_OPEN,
        run = function()
            if WarbandMateAPI.OpenProfessionTab then
                WarbandMateAPI:OpenProfessionTab("archaeology")
            else
                WarbandMateAPI:ToggleTab("archaeology")
            end
        end,
    })
end
