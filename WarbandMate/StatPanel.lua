local addonName, ns = ...
local L = ns.L

local StatPanel = {}
ns.StatPanel = StatPanel
ns:RegisterModule("StatPanel", StatPanel)

local WIDTH = 170
local ROW_HEIGHT = 16
local TOP_PADDING = 4
local ROWS = {
    { key = "ilvl", label = "WM_STAT_ILVL" },
    { key = "strength", label = "WM_STAT_STRENGTH" },
    { key = "agility", label = "WM_STAT_AGILITY" },
    { key = "intellect", label = "WM_STAT_INTELLECT" },
    { key = "armor", label = "WM_STAT_ARMOR" },
    { key = "crit", label = "WM_STAT_CRIT" },
    { key = "haste", label = "WM_STAT_HASTE" },
    { key = "mastery", label = "WM_STAT_MASTERY" },
    { key = "versatility", label = "WM_STAT_VERSATILITY" },
    { key = "speed", label = "WM_STAT_SPEED" },
}

StatPanel.panel = nil
StatPanel.rows = {}
StatPanel.cache = {}

local function GetSettings()
    return ns.settings
end

local function ReadableNumber(value)
    if type(value) ~= "number" then
        return nil
    end
    if issecretvalue and issecretvalue(value) then
        return nil
    end
    if canaccessvalue and not canaccessvalue(value) then
        return nil
    end
    return value
end

local function SafeNumber(func, ...)
    if type(func) ~= "function" then
        return nil
    end
    local ok, value = pcall(func, ...)
    if not ok then
        return nil
    end
    return ReadableNumber(value)
end

local function FormatNumber(value)
    if not value then
        return "--"
    end
    if math.abs(value) >= 10000 then
        return string.format("%.0f", value)
    end
    if math.abs(value) >= 100 then
        return string.format("%.0f", value)
    end
    return string.format("%.1f", value)
end

local function FormatPercent(value)
    if not value then
        return "--"
    end
    return string.format("%.1f%%", value)
end

local function AddShadow(fontString)
    if fontString.SetShadowColor then
        fontString:SetShadowColor(0, 0, 0, 1)
        fontString:SetShadowOffset(1, -1)
    end
end

local function CollectStats()
    local stats = {}

    local equipped, overall = nil, nil
    if GetAverageItemLevel then
        local ok, value1, value2 = pcall(GetAverageItemLevel)
        if ok then
            equipped, overall = value1, value2
        end
    end
    stats.ilvl = ReadableNumber(overall) or ReadableNumber(equipped)

    local function unitStat(index)
        local ok, _, effective = pcall(UnitStat, "player", index)
        if not ok then
            return nil
        end
        return ReadableNumber(effective)
    end
    stats.strength = unitStat(1)
    stats.agility = unitStat(2)
    stats.intellect = unitStat(4)

    local okArmor, _, armor = pcall(UnitArmor, "player")
    if okArmor then
        stats.armor = ReadableNumber(armor)
    end

    stats.crit = SafeNumber(GetCritChance) or SafeNumber(GetSpellCritChance, 1)
    stats.haste = SafeNumber(GetHaste)
    stats.mastery = SafeNumber(GetMasteryEffect)
    local versatilityRating = rawget(_G, "CR_VERSATILITY_DAMAGE_DONE")
    if versatilityRating then
        stats.versatility = SafeNumber(GetVersatilityBonus, versatilityRating)
            or SafeNumber(GetCombatRatingBonus, versatilityRating)
    end

    local speed = SafeNumber(GetUnitSpeed, "player")
    if speed then
        stats.speed = speed / 7 * 100
    end

    return stats
end

function StatPanel:Create()
    if self.panel then
        return self.panel
    end

    local settings = GetSettings()
    local height = TOP_PADDING * 2 + #ROWS * ROW_HEIGHT

    -- One-time migrations: v2 moved the panel from the player frame to the
    -- left of the main action bar; v3 aligns its top with the action bar top
    -- and widens the gap on its right side instead of hugging the bar.
    settings.ui = settings.ui or {}
    if (settings.ui.panelVersion or 0) < 3 then
        settings.ui.hud = settings.ui.hud or {}
        settings.ui.hud.statsPanel = nil
        settings.ui.panelVersion = 3
    end

    local hudState = settings.ui.hud and settings.ui.hud.statsPanel
    if hudState and (hudState.width or 0) < 160 then
        hudState.width = WIDTH
    end

    local panel = CreateFrame("Frame", "WarbandMateStatPanel", UIParent)
    panel:SetSize(WIDTH, height)
    panel:SetFrameStrata("MEDIUM")
    panel:SetClampedToScreen(true)

    panel.rows = {}
    local styleColors = ns.UI and ns.UI.Style and ns.UI.Style.colors or {}
    local labelColor = styleColors.label or { 0.82, 0.82, 0.82 }
    local valueColor = styleColors.value or { 1, 0.94, 0.78 }
    local y = -TOP_PADDING
    for index, row in ipairs(ROWS) do
        local label = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        label:SetPoint("TOPLEFT", 4, y)
        label:SetWidth(82)
        label:SetWordWrap(false)
        label:SetText(L[row.label] or row.key)
        label:SetTextColor(labelColor[1], labelColor[2], labelColor[3])
        AddShadow(label)

        local value = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        value:SetPoint("TOPRIGHT", -4, y)
        value:SetWidth(70)
        value:SetJustifyH("RIGHT")
        value:SetTextColor(valueColor[1], valueColor[2], valueColor[3])
        value:SetText("--")
        AddShadow(value)

        panel.rows[index] = { label = label, value = value, key = row.key }
        y = y - ROW_HEIGHT
    end

    panel.elapsed = 0
    panel:SetScript("OnUpdate", function(self, delta)
        self.elapsed = (self.elapsed or 0) + delta
        if self.elapsed >= 0.5 then
            self.elapsed = 0
            StatPanel:Refresh()
        end
    end)

    panel:SetScript("OnShow", function()
        StatPanel:Refresh()
    end)

    if ns.Panels then
        ns.Panels:RegisterHUD("statsPanel", panel, {
            title = L.WM_STAT_PANEL_TITLE,
            minWidth = 120,
            maxWidth = 240,
            minHeight = 120,
            maxHeight = 420,
            getClickThrough = function()
                return true
            end,
            defaults = function()
                local x, y, point = 20, 180, "BOTTOMLEFT"
                local bar = _G.MainMenuBar or _G.MainActionBar
                if bar and bar.GetLeft and bar:IsShown() then
                    local left, bottom, top = bar:GetLeft(), bar:GetBottom(), bar:GetTop()
                    local scale = bar:GetEffectiveScale() / UIParent:GetEffectiveScale()
                    if left and bottom and scale then
                        -- 36px of breathing room on the right instead of
                        -- hugging the action bar.
                        x = left * scale - WIDTH - 36
                        local screenHeight = UIParent:GetHeight()
                        if top and screenHeight and top * scale >= height + 8 then
                            -- Top edge level with the action bar top.
                            point = "TOPLEFT"
                            y = top * scale - screenHeight
                        else
                            y = bottom * scale
                        end
                    end
                end
                return {
                    point = point,
                    x = x,
                    y = y,
                    width = WIDTH,
                    height = height,
                    clickThrough = true,
                }
            end,
        })
    end

    self.panel = panel
    self:Refresh()
    return panel
end

function StatPanel:Refresh()
    if not self.panel or not self.panel:IsShown() then
        return
    end

    local stats = CollectStats()
    for key, value in pairs(stats) do
        if value ~= nil then
            self.cache[key] = value
        end
    end
    for _, row in ipairs(self.panel.rows) do
        local value = stats[row.key]
        if value == nil then
            value = self.cache[row.key]
        end
        local text
        if row.key == "ilvl" then
            text = value and string.format("%.0f", value) or "--"
        elseif row.key == "armor" or row.key == "strength" or row.key == "agility"
            or row.key == "intellect" then
            text = FormatNumber(value)
        else
            text = FormatPercent(value)
        end
        row.value:SetText(text)
    end
end

function StatPanel:SetShown(show)
    local settings = GetSettings()
    settings.showStatPanel = show and true or false
    if settings.showStatPanel then
        local panel = self:Create()
        panel:Show()
        self:Refresh()
    elseif self.panel then
        self.panel:Hide()
    end
end

function StatPanel:Toggle()
    self:SetShown(not GetSettings().showStatPanel)
    if ns.Options then
        ns.Options:Refresh()
    end
end

function StatPanel:OnEnable()
    local settings = GetSettings()
    local panel = self:Create()
    if settings.showStatPanel then
        panel:Show()
    else
        panel:Hide()
    end
end

function StatPanel:OnDisable()
    if self.panel then
        self.panel:Hide()
    end
end

ns:RegisterCommand("stats", {
    usage = "/wm stats",
    help = L.WM_STAT_COMMAND,
    run = function()
        StatPanel:Toggle()
    end,
})
