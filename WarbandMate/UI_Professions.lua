local addonName, ns = ...
local L = ns.L

-- Professions hub: the profession companions (Fishing, Cooking,
-- Archaeology) are submodules of one Professions module instead of three
-- top-level tabs. Sub-tabs are ordered fishing, cooking, archaeology first,
-- then any other plugin tab that declares subOf = "professions".
-- The companion addons stay separate addons (own commands/SavedVariables);
-- only their tab pages live here.
local PRIORITY_ORDER = { "fishing", "cooking", "archaeology" }

local function CollectSubTabs()
    local subs = {}
    local seen = {}

    local function Add(plugin)
        local tab = plugin and plugin.tabs and plugin.tabs[1]
        if tab and tab.create and not seen[tab.id] then
            seen[tab.id] = true
            subs[#subs + 1] = { key = tab.id, label = tab.name or tab.id, create = tab.create }
        end
    end

    for _, id in ipairs(PRIORITY_ORDER) do
        Add(ns.plugins and ns.plugins[id])
    end

    for _, plugin in ipairs(ns.pluginOrder or {}) do
        local tab = plugin.tabs and plugin.tabs[1]
        if tab and tab.subOf == "professions" and not seen[tab.id] then
            Add(plugin)
        end
    end

    return subs
end

local function CreateProfessionsHub(panel)
    ns.UI.ProfessionsHub = panel

    panel.subFrames = {}
    panel.subButtons = {}

    local previous
    for _, sub in ipairs(CollectSubTabs()) do
        local button = ns.UI:CreateButton(panel, sub.label, 110, 22, function()
            panel:SelectSubTab(sub.key, true)
        end)
        if previous then
            button:SetPoint("LEFT", previous, "RIGHT", 8, 0)
        else
            button:SetPoint("TOPLEFT", 0, 0)
        end
        panel.subButtons[sub.key] = button
        previous = button

        local frame = CreateFrame("Frame", nil, panel)
        frame:SetPoint("TOPLEFT", 0, -28)
        frame:SetSize(948, 486)
        frame:Hide()
        ns:SafeCall("professions:subtab:" .. sub.key, sub.create, frame)
        panel.subFrames[sub.key] = frame
    end

    function panel:SelectSubTab(key, fromUser)
        if not self.subFrames[key] then
            key = PRIORITY_ORDER[1]
        end
        if fromUser then
            ns.UI:SaveSubTabScroll(self, self.activeSubTab)
        end
        self.activeSubTab = key
        for subKey, frame in pairs(self.subFrames) do
            frame:SetShown(subKey == key)
        end
        for subKey, button in pairs(self.subButtons) do
            button:SetButtonState(subKey == key and "PUSHED" or "NORMAL")
        end
        ns.UI:RestoreSubTabScroll(self, key)
        local frame = self.subFrames[key]
        if frame and frame.refresh then
            ns:SafeCall("professions:refresh:" .. key, frame.refresh, frame)
        end
    end

    panel.refresh = function(self)
        local frame = self.subFrames and self.subFrames[self.activeSubTab or PRIORITY_ORDER[1]]
        if frame and frame.refresh then
            frame.refresh(frame)
        end
    end

    panel:SetScript("OnShow", function(self)
        self:SelectSubTab(self.activeSubTab or PRIORITY_ORDER[1])
    end)

    panel:SelectSubTab(PRIORITY_ORDER[1])
end

function ns.UI:SelectProfessionSubTab(key)
    local hub = ns.UI.ProfessionsHub
    if hub and hub.SelectSubTab then
        hub:SelectSubTab(key)
    end
end

ns.UI:RegisterTab("professions", L.WM_UI_TAB_PROFESSIONS, CreateProfessionsHub)
