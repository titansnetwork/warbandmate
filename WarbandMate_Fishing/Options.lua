local addonName, ns = ...
local L = ns.L

local Options = {}
ns.Options = Options
ns:RegisterModule("Options", Options)

Options.panel = nil
Options.category = nil
Options.categoryID = nil
Options.checkboxes = {}
Options.sliders = {}
Options.lureEdit = nil

local function CreateCheckbox(parent, label, key, y, x)
    local checkbox = CreateFrame("CheckButton", nil, parent)
    checkbox:SetSize(24, 24)
    checkbox:SetPoint("TOPLEFT", x or 20, y)
    checkbox:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
    checkbox:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
    checkbox:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
    checkbox:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    checkbox:SetDisabledCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check-Disabled")
    checkbox:SetChecked(ns.settings[key] and true or false)

    local text = checkbox:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    text:SetPoint("LEFT", checkbox, "RIGHT", 4, 0)
    text:SetText(label)

    checkbox:SetScript("OnClick", function(self)
        ns.settings[key] = self:GetChecked() and true or false
        Options:OnSettingChanged(key)
    end)

    Options.checkboxes[#Options.checkboxes + 1] = { frame = checkbox, key = key }
    return checkbox
end

local function CreateSlider(parent, label, key, minimum, maximum, step, y, formatter)
    local slider = CreateFrame("Slider", nil, parent, "BackdropTemplate")
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(220, 16)
    slider:SetPoint("TOPLEFT", 20, y)
    slider:SetMinMaxValues(minimum, maximum)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")

    local background = slider:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\Buttons\\UI-SliderBar-Background")
    background:SetAllPoints()

    local labelText = slider:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    labelText:SetPoint("BOTTOMLEFT", slider, "TOPLEFT", 0, 2)
    labelText:SetText(label)

    local valueText = slider:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    valueText:SetPoint("BOTTOMRIGHT", slider, "TOPRIGHT", 0, 2)
    slider.valueText = valueText

    slider:SetScript("OnValueChanged", function(self, value)
        if self.updating then
            return
        end
        local rounded = math.floor(value / step + 0.5) * step
        if rounded < minimum then
            rounded = minimum
        elseif rounded > maximum then
            rounded = maximum
        end
        ns.settings[key] = rounded
        if formatter then
            valueText:SetText(formatter(rounded))
        else
            valueText:SetText(tostring(rounded))
        end
    end)

    slider.updating = true
    slider:SetValue(ns.settings[key] or minimum)
    slider.updating = false
    if formatter then
        valueText:SetText(formatter(ns.settings[key] or minimum))
    else
        valueText:SetText(tostring(ns.settings[key] or minimum))
    end

    Options.sliders[#Options.sliders + 1] = { frame = slider, key = key, formatter = formatter }
    return slider
end

function Options:CreatePanel()
    if self.panel then
        return self.panel
    end

    -- The options page lives inside the Blizzard Settings canvas, which is
    -- shorter than this list. A scroll frame keeps every control reachable
    -- instead of letting the page run past the settings window.
    local root = CreateFrame("Frame")
    root:SetSize(600, 520)

    local scroll = CreateFrame("ScrollFrame", nil, root, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", -28, 0)

    local panel = CreateFrame("Frame", nil, scroll)
    panel:SetSize(560, 650)
    scroll:SetScrollChild(panel)

    self.root = root
    self.scroll = scroll

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(L.WM_FISH_OPTIONS_HEADER)

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    subtitle:SetText(string.format("FishingMate v%s  |  Interface %s", ns.version, tostring(select(4, GetBuildInfo()))))

    CreateCheckbox(panel, L.WM_FISH_OPTIONS_ENABLED, "enabled", -62)
    CreateCheckbox(panel, L.WM_FISH_OPTIONS_DOUBLE, "doubleClick", -88)
    CreateSlider(panel, L.WM_FISH_OPTIONS_DOUBLE_WINDOW, "doubleClickWindow", 0.1, 0.8, 0.05, -122, function(value)
        return string.format("%.2f s", value)
    end)

    CreateCheckbox(panel, L.WM_FISH_OPTIONS_SOUND, "enhancedSound", -164)
    CreateSlider(panel, L.WM_FISH_OPTIONS_SOUND_SCALE, "soundScale", 0.5, 1.0, 0.05, -198, function(value)
        return string.format("%.2f", value)
    end)

    local alertHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    alertHeader:SetPoint("TOPLEFT", 20, -238)
    alertHeader:SetText(L.WM_FISH_OPTIONS_ALERT_HEADER)

    local previewButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    previewButton:SetSize(100, 22)
    previewButton:SetPoint("TOPRIGHT", -20, -232)
    previewButton:SetText(L.WM_FISH_OPTIONS_ALERT_PREVIEW)
    previewButton:SetScript("OnClick", function()
        if ns.Alert then
            ns.Alert:Preview()
        end
    end)

    CreateCheckbox(panel, L.WM_FISH_OPTIONS_ALERT_SOUND, "alertSound", -268, 20)
    CreateCheckbox(panel, L.WM_FISH_OPTIONS_ALERT_FLASH, "alertFlash", -268, 160)
    CreateCheckbox(panel, L.WM_FISH_OPTIONS_ALERT_SHAKE, "alertShake", -268, 300)
    CreateCheckbox(panel, L.WM_FISH_OPTIONS_ALERT_VIBRATE, "alertVibrate", -268, 440)

    local alertHint = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    alertHint:SetPoint("TOPLEFT", 20, -296)
    alertHint:SetWidth(560)
    alertHint:SetJustifyH("LEFT")
    alertHint:SetText(L.WM_FISH_OPTIONS_ALERT_HINT)

    CreateCheckbox(panel, L.WM_FISH_OPTIONS_SOFT, "autoSoftTarget", -326)
    CreateCheckbox(panel, L.WM_FISH_OPTIONS_BLOCK_NPC, "blockNearbyNPCs", -326, 300)
    CreateCheckbox(panel, L.WM_FISH_OPTIONS_TRANSPARENT_HUD, "transparentHud", -352, 300)
    CreateCheckbox(panel, L.WM_FISH_OPTIONS_POLE, "autoEquipPole", -352)
    CreateCheckbox(panel, L.WM_FISH_OPTIONS_LURE, "autoLure", -378)
    CreateCheckbox(panel, L.WM_FISH_OPTIONS_HIDE_NAMEPLATES, "hideNameplates", -378, 300)

    local lureLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    lureLabel:SetPoint("TOPLEFT", 20, -408)
    lureLabel:SetText(L.WM_FISH_OPTIONS_LURE_PRIORITY)

    local lureHint = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    lureHint:SetPoint("TOPLEFT", lureLabel, "BOTTOMLEFT", 0, -4)
    lureHint:SetText(L.WM_FISH_OPTIONS_LURE_HINT)

    local lureEdit = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    lureEdit:SetSize(300, 20)
    lureEdit:SetPoint("TOPLEFT", 20, -450)
    lureEdit:SetAutoFocus(false)
    lureEdit:SetText(table.concat(ns.settings.lurePriority or {}, ", "))
    lureEdit:SetScript("OnEnterPressed", function(self)
        local text = self:GetText()
        local list = {}
        local valid = true

        for token in string.gmatch(text, "[^,]+") do
            token = strtrim(token)
            local itemID = tonumber(token)
            if not itemID then
                valid = false
                break
            end
            list[#list + 1] = itemID
        end

        if not valid then
            ns:Print(L.WM_FISH_OPTIONS_LURE_INVALID)
            self:SetText(table.concat(ns.settings.lurePriority or {}, ", "))
            self:ClearFocus()
            return
        end

        ns.settings.lurePriority = list
        ns:Print(L.WM_FISH_OPTIONS_SAVED)
        self:ClearFocus()
    end)
    self.lureEdit = lureEdit

    CreateCheckbox(panel, L.WM_FISH_OPTIONS_AUTO_LOOT, "autoLoot", -480)
    CreateCheckbox(panel, L.WM_FISH_OPTIONS_RESTORE, "restoreWeapons", -506)
    CreateCheckbox(panel, L.WM_FISH_OPTIONS_SHOW_PANEL, "showPanelOnLogin", -532)
    CreateCheckbox(panel, L.WM_FISH_OPTIONS_DEBUG, "debug", -558)

    local openButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    openButton:SetSize(120, 22)
    openButton:SetPoint("TOPLEFT", 20, -592)
    openButton:SetText(L.WM_FISH_OPTIONS_OPEN_PANEL)
    openButton:SetScript("OnClick", function()
        if ns.UI then
            ns.UI:ShowPanel()
        end
    end)

    local resetButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    resetButton:SetSize(120, 22)
    resetButton:SetPoint("LEFT", openButton, "RIGHT", 12, 0)
    resetButton:SetText(L.WM_FISH_OPTIONS_RESET)
    resetButton:SetScript("OnClick", function()
        ns:ResetSettings()
        Options:RefreshControls()
        Options:OnSettingChanged("autoSoftTarget")
        Options:OnSettingChanged("enhancedSound")
        Options:OnSettingChanged("hideNameplates")
        ns:Print(L.WM_FISH_OPTIONS_RESET_DONE)
    end)

    self.content = panel
    self.panel = root
    return root
end

function Options:RefreshControls()
    for _, entry in ipairs(self.checkboxes) do
        entry.frame:SetChecked(ns.settings[entry.key] and true or false)
    end
    for _, entry in ipairs(self.sliders) do
        entry.frame.updating = true
        entry.frame:SetValue(ns.settings[entry.key] or 0)
        entry.frame.updating = false
        if entry.formatter then
            entry.frame.valueText:SetText(entry.formatter(ns.settings[entry.key] or 0))
        end
    end
    if self.lureEdit then
        self.lureEdit:SetText(table.concat(ns.settings.lurePriority or {}, ", "))
    end
end

function Options:OnSettingChanged(key)
    if key == "transparentHud" then
        if ns.UI and ns.UI.RebuildPanel then
            ns.UI:RebuildPanel()
        end
    elseif key == "autoSoftTarget" or key == "blockNearbyNPCs" then
        ns.Fishing:RestoreSoftTarget()
        if ns.settings.autoSoftTarget then
            ns.Fishing:ApplySoftTarget()
        end
    elseif key == "enhancedSound" then
        if not ns.Fishing:IsFishing() then
            ns.Fishing:RestoreSound()
        end
    elseif key == "hideNameplates" then
        if ns.settings.hideNameplates and ns.Fishing:IsFishing() then
            ns.Fishing:ApplyNameplates()
        else
            ns.Fishing:RestoreNameplates()
        end
    elseif key == "enabled" and not ns.settings.enabled then
        if ns.Fishing:IsFishing() then
            ns.Fishing:Finish("disabled")
        else
            ns.Fishing:ClearBindings()
        end
    end
end

function Options:GetHostDescriptors()
    local settings = ns.settings
    local function toggle(key, name, description)
        return {
            type = "boolean",
            key = key,
            name = name,
            description = description,
            get = function() return settings[key] end,
            set = function(value)
                settings[key] = value
                Options:OnSettingChanged(key)
            end,
        }
    end
    local function slider(key, name, minimum, maximum, step, description)
        return {
            type = "slider",
            key = key,
            name = name,
            description = description,
            min = minimum,
            max = maximum,
            step = step,
            get = function() return settings[key] end,
            set = function(value)
                settings[key] = value
                Options:OnSettingChanged(key)
            end,
        }
    end

    return {
        {
            type = "button",
            name = L.WM_FISH_UI_PANEL,
            label = L.WM_FISH_UI_PANEL,
            description = L.WM_FISH_OPTIONS_OPEN_PANEL,
            onClick = function()
                if ns.UI then
                    ns.UI:TogglePanel()
                end
            end,
        },
        {
            type = "header",
            name = L.WM_FISH_OPTIONS_HEADER,
        },
        toggle("enabled", L.WM_FISH_OPTIONS_ENABLED),
        toggle("doubleClick", L.WM_FISH_OPTIONS_DOUBLE),
        slider("doubleClickWindow", L.WM_FISH_OPTIONS_DOUBLE_WINDOW, 0.1, 0.8, 0.05),
        toggle("enhancedSound", L.WM_FISH_OPTIONS_SOUND),
        slider("soundScale", L.WM_FISH_OPTIONS_SOUND_SCALE, 0.5, 1.0, 0.05),
        {
            type = "header",
            name = L.WM_FISH_OPTIONS_ALERT_HEADER,
        },
        toggle("alertSound", L.WM_FISH_OPTIONS_ALERT_SOUND),
        toggle("alertFlash", L.WM_FISH_OPTIONS_ALERT_FLASH),
        toggle("alertShake", L.WM_FISH_OPTIONS_ALERT_SHAKE),
        toggle("alertVibrate", L.WM_FISH_OPTIONS_ALERT_VIBRATE),
        {
            type = "button",
            name = L.WM_FISH_OPTIONS_ALERT_PREVIEW,
            label = L.WM_FISH_OPTIONS_ALERT_PREVIEW,
            description = L.WM_FISH_OPTIONS_ALERT_HINT,
            onClick = function()
                if ns.Alert then
                    ns.Alert:Preview()
                end
            end,
        },
        toggle("autoSoftTarget", L.WM_FISH_OPTIONS_SOFT),
        toggle("blockNearbyNPCs", L.WM_FISH_OPTIONS_BLOCK_NPC),
        toggle("hideNameplates", L.WM_FISH_OPTIONS_HIDE_NAMEPLATES),
        toggle("autoEquipPole", L.WM_FISH_OPTIONS_POLE),
        toggle("autoLure", L.WM_FISH_OPTIONS_LURE),
        {
            type = "button",
            name = L.WM_FISH_OPTIONS_LURE_PRIORITY,
            label = L.WM_FISH_OPTIONS_LURE_EDIT,
            description = L.WM_FISH_OPTIONS_LURE_HINT,
            onClick = function()
                Options:ShowLureDialog()
            end,
        },
        toggle("transparentHud", L.WM_FISH_OPTIONS_TRANSPARENT_HUD),
        toggle("showPanelOnLogin", L.WM_FISH_OPTIONS_SHOW_PANEL),
        toggle("autoLoot", L.WM_FISH_OPTIONS_AUTO_LOOT),
        toggle("restoreWeapons", L.WM_FISH_OPTIONS_RESTORE),
        toggle("debug", L.WM_FISH_OPTIONS_DEBUG),
    }
end

StaticPopupDialogs["WARBANDMATE_FISHING_LURE"] = {
    text = L.WM_FISH_OPTIONS_LURE_PRIORITY,
    button1 = L.WM_FISH_OPTIONS_LURE_SAVE,
    button2 = L.WM_FISH_OPTIONS_CLOSE,
    hasEditBox = true,
    editBoxWidth = 340,
    OnShow = function(self)
        self.editBox:SetText(table.concat(ns.settings.lurePriority or {}, ", "))
        self.editBox:HighlightText()
    end,
    OnAccept = function(self)
        Options:SaveLureText(self.editBox:GetText())
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

function Options:ShowLureDialog()
    StaticPopup_Show("WARBANDMATE_FISHING_LURE")
end

function Options:SaveLureText(text)
    local list = {}
    local valid = true
    for token in string.gmatch(text or "", "[^,]+") do
        token = strtrim(token)
        local itemID = tonumber(token)
        if not itemID then
            valid = false
            break
        end
        list[#list + 1] = itemID
    end

    if not valid then
        ns:Print(L.WM_FISH_OPTIONS_LURE_INVALID)
        return false
    end

    ns.settings.lurePriority = list
    ns:Print(L.WM_FISH_OPTIONS_SAVED)
    return true
end

function Options:OnEnable()
    if WarbandMateAPI and WarbandMateAPI.RegisterSettingsOptions then
        if WarbandMateAPI:RegisterSettingsOptions(L.WM_FISH_OPTIONS_TITLE, self:GetHostDescriptors(), "fishing") then
            self.usingHostSettings = true
            return
        end
    end

    local panel = self:CreatePanel()

    if WarbandMateAPI and WarbandMateAPI.RegisterSettingsPage then
        WarbandMateAPI:RegisterSettingsPage(L.WM_FISH_OPTIONS_TITLE, panel, "fishing")
        self.usingHostSettings = true
        return
    end

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, L.WM_FISH_OPTIONS_TITLE)
        Settings.RegisterAddOnCategory(category)
        self.category = category
        if category.GetID then
            self.categoryID = category:GetID()
        else
            self.categoryID = category.ID
        end
    elseif InterfaceOptions_AddCategory then
        panel.name = L.WM_FISH_OPTIONS_TITLE
        InterfaceOptions_AddCategory(panel)
    end
end

function Options:Open()
    if not self.panel then
        self:CreatePanel()
    end
    self:RefreshControls()
    if self.usingHostSettings and WarbandMateAPI then
        if WarbandMateAPI.OpenSettingsPage then
            WarbandMateAPI:OpenSettingsPage("fishing")
            return
        elseif WarbandMateAPI.OpenSettings then
            WarbandMateAPI:OpenSettings()
            return
        end
    end
    if Settings and Settings.OpenToCategory and Settings.RegisterAddOnCategory and self.categoryID then
        Settings.OpenToCategory(self.categoryID)
    elseif InterfaceOptionsFrame_OpenToCategory and self.panel then
        InterfaceOptionsFrame_OpenToCategory(self.panel)
        InterfaceOptionsFrame_OpenToCategory(self.panel)
    else
        ns:Print(L.WM_FISH_CORE_MSG_HELP)
    end
end
