local addonName, ns = ...
local L = ns.L

local ROW_HEIGHT = 26
local MAX_ROWS = 13

local function CreateLootTab(panel)
    local hostUI = WarbandMateAPI:GetUI()
    if not hostUI then
        return
    end

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetText(L.WM_LOOT_TITLE)

    panel.summary = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.summary:SetPoint("TOPLEFT", 0, -28)
    panel.summary:SetText("")

    local quick = hostUI:CreateCheckbox(panel, L.WM_LOOT_QUICK, ns.Loot:EnsureDB().settings.quickLoot, function(_, checked)
        ns.Loot:EnsureDB().settings.quickLoot = checked
        panel:Refresh()
    end)
    quick:SetPoint("TOPLEFT", 0, -54)
    panel.quickCheck = quick

    local toast = hostUI:CreateCheckbox(panel, L.WM_LOOT_TOAST, ns.Loot:EnsureDB().settings.toast, function(_, checked)
        ns.Loot:EnsureDB().settings.toast = checked
    end)
    toast:SetPoint("TOPLEFT", 280, -54)
    panel.toastCheck = toast

    local mounts = hostUI:CreateCheckbox(panel, L.WM_LOOT_MOUNTS, ns.Loot:EnsureDB().settings.includeMounts, function(_, checked)
        ns.Loot:EnsureDB().settings.includeMounts = checked
    end)
    mounts:SetPoint("TOPLEFT", 0, -80)
    panel.mountCheck = mounts

    local pets = hostUI:CreateCheckbox(panel, L.WM_LOOT_PETS, ns.Loot:EnsureDB().settings.includePets, function(_, checked)
        ns.Loot:EnsureDB().settings.includePets = checked
    end)
    pets:SetPoint("TOPLEFT", 280, -80)
    panel.petCheck = pets

    local qualityButton = hostUI:CreateButton(panel, "", 180, 22, function()
        local settings = ns.Loot:EnsureDB().settings
        settings.minQuality = ((settings.minQuality or 0) + 1) % 6
        panel:Refresh()
    end)
    qualityButton:SetPoint("TOPLEFT", 0, -104)
    panel.qualityButton = qualityButton

    local clearButton = hostUI:CreateButton(panel, L.WM_LOOT_CLEAR, 100, 22, function()
        ns.Loot:Clear()
        panel:Refresh()
    end)
    clearButton:SetPoint("LEFT", qualityButton, "RIGHT", 8, 0)
    panel.clearButton = clearButton

    local recentTitle = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    recentTitle:SetPoint("TOPLEFT", 0, -142)
    recentTitle:SetText(L.WM_LOOT_RECENT)

    panel.empty = panel:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    panel.empty:SetPoint("TOPLEFT", 0, -166)
    panel.empty:SetText(L.WM_LOOT_EMPTY)

    panel.rows = {}

    local listScroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    listScroll:SetPoint("TOPLEFT", 0, -164)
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
            quantity:SetPoint("LEFT", 540, 0)
            quantity:SetWidth(80)
            quantity:SetJustifyH("RIGHT")
            row.quantity = quantity

            local quality = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
            quality:SetPoint("LEFT", 640, 0)
            quality:SetWidth(200)
            quality:SetJustifyH("LEFT")
            row.quality = quality

            row:Hide()
            panel.rows[index] = row
        end
    end
    panel.EnsureRows = EnsureRows

    function panel:Refresh()
        local recent = ns.Loot:GetRecent(60)
        local rowCount = math.min(#recent, 60)
        self:EnsureRows(rowCount)
        self.listContent:SetHeight(math.max(1, rowCount * ROW_HEIGHT))
        local maxScroll = math.max(0, self.listScroll:GetVerticalScrollRange() or 0)
        if (self.listScroll:GetVerticalScroll() or 0) > maxScroll then
            self.listScroll:SetVerticalScroll(maxScroll)
        end
        local settings = ns.Loot:EnsureDB().settings
        self.summary:SetText(string.format(L.WM_LOOT_SUMMARY, #recent))
        self.qualityButton:SetText(string.format(L.WM_LOOT_MIN_QUALITY, ns.Loot:GetQualityLabel(settings.minQuality or 0)))
        self.empty:SetShown(#recent == 0)

        for index, row in ipairs(self.rows) do
            local entry = recent[index]
            if entry then
                row.icon:SetTexture(entry.icon or 134400)
                row.name:SetText(entry.name or L.WM_LOOT_UNKNOWN)
                row.quantity:SetText(tostring(entry.quantity or 1))
                row.quality:SetText(ns.Loot:GetQualityLabel(entry.quality or 0))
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
    id = "loot",
    pluginApi = 2,
    version = "1.0.0",
    name = L.WM_LOOT_CORE_ADDON_NAME,
    tabs = {
        {
            id = "loot",
            name = L.WM_LOOT_TAB,
            group = "control",
            create = CreateLootTab,
        },
    },
})

if ok and WarbandMateAPI.RegisterCommand then
    WarbandMateAPI:RegisterCommand("loot", {
        usage = "/wm loot",
        help = L.WM_LOOT_COMMANDS_OPEN,
        run = function()
            WarbandMateAPI:ToggleTab("loot")
        end,
    })
end

local function CreateSettingsPage()
    local settings = ns.Loot:EnsureDB().settings

    WarbandMateAPI:RegisterSettingsOptions(L.WM_LOOT_TITLE, {
            {
                type = "button",
                name = L.WM_LOOT_TITLE,
                label = L.WM_LOOT_TAB,
                description = L.WM_LOOT_COMMANDS_OPEN,
                onClick = function()
                    WarbandMateAPI:ToggleTab("loot")
                end,
            },
            {
                type = "boolean",
                key = "quickLoot",
                name = L.WM_LOOT_QUICK,
                get = function() return settings.quickLoot end,
                set = function(value) settings.quickLoot = value end,
            },
            {
                type = "boolean",
                key = "toast",
                name = L.WM_LOOT_TOAST,
                get = function() return settings.toast end,
                set = function(value) settings.toast = value end,
            },
            {
                type = "boolean",
                key = "includeMounts",
                name = L.WM_LOOT_MOUNTS,
                get = function() return settings.includeMounts end,
                set = function(value) settings.includeMounts = value end,
            },
            {
                type = "boolean",
                key = "includePets",
                name = L.WM_LOOT_PETS,
                get = function() return settings.includePets end,
                set = function(value) settings.includePets = value end,
            },
        }, "loot")
end

CreateSettingsPage()
