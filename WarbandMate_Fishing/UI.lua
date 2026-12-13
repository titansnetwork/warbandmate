local addonName, ns = ...
local L = ns.L

local UI = {}
ns.UI = UI
ns:RegisterModule("UI", UI)

UI.panel = nil
UI.toast = nil
UI.toastSerial = 0

local function HostPanels()
    local api = WarbandMateAPI
    if api and api.GetPanels then
        return api:GetPanels()
    end
    return nil
end

-- Host UI standard colors (docs/UI_STANDARD.md), with local fallbacks so the
-- standalone panel keeps working without the host addon.
local function StyleColor(key, fallback)
    local hostUI = WarbandMateAPI and WarbandMateAPI.GetUI and WarbandMateAPI:GetUI()
    local color = hostUI and hostUI.Style and hostUI.Style.colors and hostUI.Style.colors[key]
    return color or fallback
end

local BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local function AddTextShadow(fontString)
    if not fontString.SetShadowColor then
        return
    end
    fontString:SetShadowColor(0, 0, 0, 1)
    fontString:SetShadowOffset(1, -1)
end

local function CreateStatRow(parent, label, y)
    local left = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    left:SetPoint("TOPLEFT", 12, y)
    left:SetText(label)
    local labelColor = StyleColor("label", { 0.82, 0.82, 0.82 })
    left:SetTextColor(labelColor[1], labelColor[2], labelColor[3])
    AddTextShadow(left)

    local right = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    right:SetPoint("TOPRIGHT", -12, y)
    right:SetWidth(150)
    right:SetJustifyH("RIGHT")
    right:SetWordWrap(false)
    local valueColor = StyleColor("value", { 1, 0.94, 0.78 })
    right:SetTextColor(valueColor[1], valueColor[2], valueColor[3])
    right:SetText("--")
    AddTextShadow(right)
    return right
end

function UI:GetStatusText()
    local state = ns.Fishing and ns.Fishing.state or "idle"
    if state == "waiting" then
        return L.WM_FISH_UI_WAITING
    elseif state == "lootwait" or state == "looting" then
        return L.WM_FISH_UI_LOOTING
    end
    return L.WM_FISH_UI_IDLE
end

function UI:CreatePanel()
    if self.panel then
        return self.panel
    end

    local transparent = ns.settings.transparentHud and true or false

    local panel = CreateFrame("Frame", "WarbandMateFishingPanel", UIParent, "BackdropTemplate")
    panel.transparent = transparent
    panel:SetSize(300, 350)
    panel:SetFrameStrata("MEDIUM")
    panel:SetClampedToScreen(true)
    if panel.SetMinResize then
        panel:SetMinResize(220, 180)
    end
    if panel.SetMaxResize then
        panel:SetMaxResize(520, 700)
    end
    if not transparent then
        panel:SetBackdrop(BACKDROP)
    end

    local icon = panel:CreateTexture(nil, "ARTWORK")
    icon:SetSize(28, 28)
    icon:SetPoint("TOPLEFT", 14, -11)
    icon:SetTexture("Interface\\AddOns\\WarbandMate_Fishing\\media\\icon.tga")
    panel.icon = icon

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("LEFT", icon, "RIGHT", 7, 0)
    title:SetText(L.WM_FISH_CORE_ADDON_TITLE)
    panel.title = title

    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function()
        local Panels = HostPanels()
        if Panels and Panels.editMode then
            Panels:SetEditMode(false)
        else
            panel:Hide()
        end
    end)

    local statusY = transparent and -8 or -44
    local rowY = statusY - 22

    local statusLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    statusLabel:SetPoint("TOPLEFT", 12, statusY)
    statusLabel:SetText(L.WM_FISH_UI_STATUS)
    local statusLabelColor = StyleColor("label", { 0.82, 0.82, 0.82 })
    statusLabel:SetTextColor(statusLabelColor[1], statusLabelColor[2], statusLabelColor[3])
    AddTextShadow(statusLabel)

    local statusValue = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    statusValue:SetPoint("TOPRIGHT", -12, statusY)
    statusValue:SetText(L.WM_FISH_UI_IDLE)
    local statusValueColor = StyleColor("value", { 1, 0.94, 0.78 })
    statusValue:SetTextColor(statusValueColor[1], statusValueColor[2], statusValueColor[3])
    AddTextShadow(statusValue)
    panel.statusValue = statusValue

    panel.casts = CreateStatRow(panel, L.WM_FISH_UI_CASTS, rowY)
    panel.catches = CreateStatRow(panel, L.WM_FISH_UI_CATCHES, rowY - 16)
    panel.time = CreateStatRow(panel, L.WM_FISH_UI_TIME, rowY - 32)
    panel.catchesPerHour = CreateStatRow(panel, L.WM_FISH_UI_CATCHES_HOUR, rowY - 48)
    panel.value = CreateStatRow(panel, L.WM_FISH_UI_VALUE, rowY - 64)
    panel.goldPerHour = CreateStatRow(panel, L.WM_FISH_UI_GOLD_HOUR, rowY - 80)
    panel.skill = CreateStatRow(panel, L.WM_FISH_UI_SKILL, rowY - 96)
    panel.zone = CreateStatRow(panel, L.WM_FISH_UI_ZONE, rowY - 112)
    panel.best = CreateStatRow(panel, L.WM_FISH_UI_BEST, rowY - 128)
    panel.lure = CreateStatRow(panel, L.WM_FISH_UI_LURE, rowY - 144)

    local endButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    endButton:SetSize(100, 22)
    endButton:SetPoint("BOTTOMLEFT", 16, 16)
    endButton:SetText(L.WM_FISH_UI_END)
    endButton:SetScript("OnClick", function()
        ns.Tracking:EndSession("manual")
        ns:Print(L.WM_FISH_TRACKING_SESSION_END)
    end)

    local settingsButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    settingsButton:SetSize(100, 22)
    settingsButton:SetPoint("BOTTOMRIGHT", -16, 16)
    settingsButton:SetText(L.WM_FISH_UI_SETTINGS)
    settingsButton:SetScript("OnClick", function()
        if ns.Options then
            ns.Options:Open()
        end
    end)

    if transparent then
        close:Hide()
        icon:Hide()
        title:Hide()
        endButton:Hide()
        settingsButton:Hide()
    end

    if not HostPanels() then
        panel:SetPoint("LEFT", UIParent, "LEFT", 20, 0)
        panel:EnableMouse(not transparent)
    end

    panel:SetScript("OnShow", function()
        UI:Refresh()
    end)

    local Panels = HostPanels()
    if Panels then
        Panels:RegisterHUD("fishingStats", panel, {
            title = L.WM_FISH_CORE_ADDON_TITLE,
            minWidth = 220,
            maxWidth = 520,
            minHeight = 180,
            maxHeight = 700,
            legacy = ns.db.panel,
            getClickThrough = function()
                return ns.settings.transparentHud and true or false
            end,
            defaults = function()
                return {
                    point = "LEFT",
                    x = 20,
                    y = 0,
                    width = 300,
                    height = 350,
                    clickThrough = ns.settings.transparentHud and true or false,
                }
            end,
        })
    end

    self.panel = panel
    return panel
end

function UI:CreateToast()
    if self.toast then
        return self.toast
    end

    local toast = CreateFrame("Frame", "WarbandMateFishingToast", UIParent, "BackdropTemplate")
    toast:SetSize(300, 64)
    toast:SetPoint("TOP", UIParent, "TOP", 0, -170)
    toast:SetFrameStrata("DIALOG")
    toast:SetBackdrop(BACKDROP)
    toast:SetAlpha(1)
    toast:Hide()

    local icon = toast:CreateTexture(nil, "ARTWORK")
    icon:SetSize(40, 40)
    icon:SetPoint("LEFT", 12, 0)
    icon:SetTexture(134400)
    toast.icon = icon

    local title = toast:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 8, -2)
    title:SetWidth(230)
    title:SetJustifyH("LEFT")
    toast.title = title

    local sub = toast:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
    sub:SetWidth(230)
    sub:SetJustifyH("LEFT")
    toast.sub = sub

    local value = toast:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    value:SetPoint("BOTTOMRIGHT", -12, 8)
    value:SetJustifyH("RIGHT")
    toast.value = value

    self.toast = toast
    return toast
end

function UI:ShowCatch(itemID, name, link, quantity, value, quality)
    local toast = self:CreateToast()

    local icon = C_Item.GetItemIconByID(itemID) or 134400
    toast.icon:SetTexture(icon)
    toast.title:SetText(string.format("%s %s", L.WM_FISH_UI_TOAST_CATCH, name or L.WM_FISH_CORE_MSG_UNKNOWN))
    toast.sub:SetText(string.format("%s x%d", link or name or "", quantity or 1))
    toast.value:SetText(ns:FormatMoney(value or 0))

    local qualityColor = (C_Item and C_Item.GetItemQualityColor) or GetItemQualityColor
    local r, g, b = 1, 1, 1
    if qualityColor then
        r, g, b = qualityColor(quality or 1)
    end
    toast.title:SetTextColor(r or 1, g or 1, b or 1)
    toast.sub:SetTextColor(1, 1, 1)

    local Panels = HostPanels()
    if Panels then
        Panels:ShowToast("fishing", toast, 3)
    else
        toast:Show()
        toast:SetAlpha(1)
        UIFrameFadeOut(toast, 3, 1, 0)
    end
end

function UI:Refresh()
    if not self.panel or not self.panel:IsShown() then
        return
    end

    self.panel.statusValue:SetText(self:GetStatusText())

    local stats = ns.Tracking and ns.Tracking:GetStats()
    if not stats then
        self.panel.casts:SetText("0")
        self.panel.catches:SetText("0")
        self.panel.time:SetText("0:00")
        self.panel.catchesPerHour:SetText("0.0")
        self.panel.value:SetText("0")
        self.panel.goldPerHour:SetText("0")
        self.panel.zone:SetText(ns.Tracking and ns.Tracking:GetZoneName() or L.WM_FISH_CORE_MSG_UNKNOWN)
        self.panel.best:SetText(L.WM_FISH_CORE_MSG_NONE)
        self.panel.lure:SetText(L.WM_FISH_CORE_MSG_NONE)
    else
        self.panel.casts:SetText(tostring(stats.casts))
        self.panel.catches:SetText(tostring(stats.catches))
        self.panel.time:SetText(ns:FormatDuration(stats.duration))
        self.panel.catchesPerHour:SetText(string.format("%.1f", stats.catchesPerHour))
        self.panel.value:SetText(ns:FormatMoney(stats.value))
        self.panel.goldPerHour:SetText(ns:FormatMoney(math.floor(stats.goldPerHour)))
        self.panel.zone:SetText(stats.zone or L.WM_FISH_CORE_MSG_UNKNOWN)
        if stats.best then
            self.panel.best:SetText(string.format("%s x%d", stats.best.name or L.WM_FISH_CORE_MSG_UNKNOWN, stats.best.quantity or 1))
        else
            self.panel.best:SetText(L.WM_FISH_CORE_MSG_NONE)
        end
        self.panel.lure:SetText(L.WM_FISH_CORE_MSG_NONE)
    end

    local _, rank, modifier = 0, 0, 0
    if ns.Tracking then
        rank, _, modifier = ns.Tracking:GetFishingSkill()
    end
    local rankText = tostring(rank or 0)
    if modifier and modifier > 0 then
        rankText = string.format("%s (+%d)", rankText, modifier)
    end
    self.panel.skill:SetText(rankText)

    if ns.Gear then
        local _, lureName = ns.Gear:GetActiveLure()
        if lureName then
            self.panel.lure:SetText(lureName)
        end
    end
end

function UI:SavePanelGeometry()
    local Panels = HostPanels()
    if Panels and self.panel then
        Panels:SaveFrame("hud", "fishingStats", self.panel)
    end
end

function UI:IsEditMode()
    local Panels = HostPanels()
    return Panels and Panels.editMode or false
end

function UI:SetEditMode(enabled)
    if enabled and not self.panel then
        self:ShowPanel()
    end
    local Panels = HostPanels()
    if Panels then
        Panels:SetEditMode(enabled)
    end
end

function UI:ToggleEditMode()
    local Panels = HostPanels()
    if Panels then
        Panels:ToggleEditMode()
    end
end

function UI:RebuildPanel()
    local wasShown = self.panel and self.panel:IsShown()
    local Panels = HostPanels()
    if self.panel then
        if Panels then
            Panels:UnregisterHUD("fishingStats")
        end
        self.panel:Hide()
        self.panel = nil
    end
    if (Panels and Panels.editMode) or wasShown or ns.settings.showPanelOnLogin then
        self:ShowPanel()
    end
end

function UI:ShowPanel()
    local panel = self:CreatePanel()
    panel:Show()
    self:Refresh()
end

function UI:HidePanel()
    if self.panel then
        self.panel:Hide()
    end
end

function UI:TogglePanel()
    local panel = self:CreatePanel()
    if panel:IsShown() then
        panel:Hide()
        ns:Print(L.WM_FISH_UI_MSG_PANEL_HIDDEN)
    else
        panel:Show()
        ns:Print(L.WM_FISH_UI_MSG_PANEL_SHOWN)
    end
end

function UI:OnEnable()
    -- Always create (but not necessarily show) the panel so layout edit mode
    -- can position it even when the login panel is disabled.
    local panel = self:CreatePanel()
    if ns.settings.showPanelOnLogin then
        panel:Show()
    else
        panel:Hide()
    end
end

function UI:OnDisable()
    if self.panel then
        self.panel:Hide()
    end
    if self.toast then
        self.toast:Hide()
    end
end
