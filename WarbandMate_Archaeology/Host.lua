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

    local function MakeScrollList(x, width)
        local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", x, -134)
        scroll:SetSize(width, 340)
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(self, delta)
            local maxScroll = math.max(0, self:GetVerticalScrollRange() or 0)
            local value = (self:GetVerticalScroll() or 0) - delta * ROW_HEIGHT * 3
            self:SetVerticalScroll(math.min(maxScroll, math.max(0, value)))
        end)
        local content = CreateFrame("Frame", nil, scroll)
        content:SetSize(width, 1)
        scroll:SetScrollChild(content)
        return scroll, content
    end

    local siteScroll, siteContent = MakeScrollList(0, 440)
    panel.siteScroll = siteScroll
    panel.siteContent = siteContent
    panel.siteRows = {}
    local function EnsureSiteRows(count)
        while #panel.siteRows < count do
            local index = #panel.siteRows + 1
            local row = siteContent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
            row:SetWidth(440)
            row:SetJustifyH("LEFT")
            row:Hide()
            panel.siteRows[index] = row
        end
    end
    panel.EnsureSiteRows = EnsureSiteRows

    local raceTitle = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    raceTitle:SetPoint("TOPLEFT", 480, -110)
    raceTitle:SetText(L.WM_ARCH_RACES)

    local raceScroll, raceContent = MakeScrollList(480, 460)
    panel.raceScroll = raceScroll
    panel.raceContent = raceContent
    panel.raceRows = {}
    local function EnsureRaceRows(count)
        while #panel.raceRows < count do
            local index = #panel.raceRows + 1
            local row = raceContent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
            row:SetWidth(460)
            row:SetJustifyH("LEFT")
            row:Hide()
            panel.raceRows[index] = row
        end
    end
    panel.EnsureRaceRows = EnsureRaceRows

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

        local siteCount = math.min(#sites, 40)
        self:EnsureSiteRows(siteCount)
        self.siteContent:SetHeight(math.max(1, siteCount * ROW_HEIGHT))
        local raceCount = math.min(#races, 40)
        self:EnsureRaceRows(raceCount)
        self.raceContent:SetHeight(math.max(1, raceCount * ROW_HEIGHT))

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
