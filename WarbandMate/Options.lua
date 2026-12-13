local addonName, ns = ...
local L = ns.L

local Options = {}
ns.Options = Options
ns:RegisterModule("Options", Options)

Options.panel = nil
Options.category = nil
Options.categoryID = nil
Options.checkboxes = {}
Options.subcategories = {}
Options.pendingSubcategories = {}
Options.ownerPages = {}
Options.pageHandles = {}
Options.pageIds = {}
Options.pageSeq = 0
Options.deferRegistration = false

-- ESC pages share the main window's group order (Interface, Character,
-- Quests, Professions, Other, Settings). Pages register themselves in addon
-- load order, so registration is deferred and flushed in group order; this
-- map is the single source that decides where each ownerId lands. See
-- AGENTS.md ("Settings and tab organization").
local PAGE_GROUP_RANK = {
    interface = 1,
    control = 2,
    character = 3,
    social = 4,
    quest = 5,
    profession = 6,
    other = 7,
    settings = 8,
}

local PAGE_GROUP_BY_OWNER = {
    loot = "control",
    vendor = "control",
    macros = "interface",
    tooltip = "interface",
    ui = "interface",
    chat = "social",
    gold = "character",
    teleport = "quest",
    quest = "quest",
    archaeology = "profession",
    cooking = "profession",
    fishing = "profession",
    diagnostics = "settings",
}

function Options:GetPageGroupRank(ownerId)
    local base = ownerId and tostring(ownerId):gsub("^module:", "") or nil
    local group = base and PAGE_GROUP_BY_OWNER[base] or nil
    return PAGE_GROUP_RANK[group] or PAGE_GROUP_RANK.other
end

function Options:NextPageSeq()
    self.pageSeq = (self.pageSeq or 0) + 1
    return self.pageSeq
end

local function CreateCheckbox(parent, label, key, y)
    local checkbox = CreateFrame("CheckButton", nil, parent)
    checkbox:SetSize(24, 24)
    checkbox:SetPoint("TOPLEFT", 20, y)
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
        if key == "showStatPanel" and ns.StatPanel then
            ns.StatPanel:SetShown(ns.settings.showStatPanel)
        end
        Options:Refresh()
    end)

    Options.checkboxes[#Options.checkboxes + 1] = { frame = checkbox, key = key }
    return checkbox
end

local function HasPendingOwner(pending, ownerId)
    if not ownerId then
        return false
    end
    for index = 1, #pending do
        if pending[index].ownerId == ownerId then
            return true
        end
    end
    return false
end

function Options:RegisterSubcategory(name, frame, ownerId)
    if type(frame) ~= "table" or type(name) ~= "string" or name == "" then
        return false
    end
    if ownerId and self.ownerPages[ownerId] then
        return false
    end
    if ownerId and HasPendingOwner(self.pendingSubcategories, ownerId) then
        return false
    end

    -- Mark the owner immediately: the generic plugin page must not be added on
    -- top of a page the plugin registered itself, even while queued.
    if ownerId and ns.plugins and ns.plugins[ownerId] then
        ns.plugins[ownerId].settingsPage = true
    end

    if self.deferRegistration or not self.category or not Settings or not Settings.RegisterCanvasLayoutSubcategory then
        self.pendingSubcategories[#self.pendingSubcategories + 1] = {
            name = name,
            frame = frame,
            ownerId = ownerId,
            seq = self:NextPageSeq(),
        }
        -- Deferred pages are accepted and created by the sorted flush.
        return self.deferRegistration and true or false
    end

    local sub = Settings.RegisterCanvasLayoutSubcategory(self.category, frame, name)
    if not sub then
        return false
    end
    if ownerId then
        self.ownerPages[ownerId] = true
        self.pageHandles[ownerId] = sub
        self.pageIds[ownerId] = sub.GetID and sub:GetID() or sub.ID
    end
    self.subcategories[#self.subcategories + 1] = sub
    return true
end

function Options:FlushPendingSubcategories()
    if not self.category then
        return
    end
    -- Detach the queue first: Register* checks the pending list for duplicate
    -- owners, so an entry that is still queued would reject its own page.
    local pending = self.pendingSubcategories
    self.pendingSubcategories = {}
    self.deferRegistration = false
    table.sort(pending, function(a, b)
        local rankA, rankB = self:GetPageGroupRank(a.ownerId), self:GetPageGroupRank(b.ownerId)
        if rankA ~= rankB then
            return rankA < rankB
        end
        return (a.seq or 0) < (b.seq or 0)
    end)
    for index = 1, #pending do
        local entry = pending[index]
        if entry.vertical and entry.build then
            self:RegisterVerticalSubcategory(entry.name, entry.build, entry.ownerId)
        else
            self:RegisterSubcategory(entry.name, entry.frame, entry.ownerId)
        end
    end
end

local function SafeVariable(name)
    return (tostring(name or "setting"):gsub("[^%w]", "_"))
end

function Options:SupportsVerticalLayout()
    return Settings ~= nil
        and Settings.RegisterVerticalLayoutCategory ~= nil
        and Settings.RegisterVerticalLayoutSubcategory ~= nil
        and Settings.RegisterProxySetting ~= nil
        and Settings.CreateCheckbox ~= nil
end

function Options:RegisterVerticalSubcategory(name, build, ownerId)
    if type(name) ~= "string" or name == "" or type(build) ~= "function" then
        return false
    end
    if ownerId and self.ownerPages[ownerId] then
        return false
    end
    if ownerId and HasPendingOwner(self.pendingSubcategories, ownerId) then
        return false
    end
    if ownerId and ns.plugins and ns.plugins[ownerId] then
        ns.plugins[ownerId].settingsPage = true
    end

    if not self:SupportsVerticalLayout() then
        return false
    end

    if not self.category or self.deferRegistration then
        self.pendingSubcategories[#self.pendingSubcategories + 1] = {
            name = name,
            build = build,
            ownerId = ownerId,
            vertical = true,
            seq = self:NextPageSeq(),
        }
        -- Accepted: the page will be created when the root category exists.
        return true
    end

    local okRegister, sub, layout = pcall(Settings.RegisterVerticalLayoutSubcategory, self.category, name)
    if not okRegister or not sub or not layout then
        if not okRegister and ns.ErrorLog then
            ns.ErrorLog:Add("settings:subcategory:" .. tostring(name), tostring(sub))
        end
        return false
    end
    local ok, err = pcall(build, sub, layout)
    if not ok and ns.ErrorLog then
        ns.ErrorLog:Add("settings:vertical:" .. tostring(ownerId or name), tostring(err))
    end
    if ownerId then
        self.ownerPages[ownerId] = true
        self.pageHandles[ownerId] = sub
        self.pageIds[ownerId] = sub.GetID and sub:GetID() or sub.ID
    end
    self.subcategories[#self.subcategories + 1] = sub
    return true
end

-- Open the ESC > AddOns page that belongs to one module. Falls back to the
-- add-on root category so every "settings" button lands somewhere useful.
function Options:OpenPage(ownerId)
    local pageID = ownerId and self.pageIds and self.pageIds[ownerId]
    if pageID and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(pageID)
        return true
    end
    self:OpenSettings()
    return false
end

function Options:RegisterOptionsPage(name, descriptors, ownerId)
    return self:RegisterVerticalSubcategory(name, function(sub, layout)
        for _, descriptor in ipairs(descriptors or {}) do
            local kind = descriptor.type
            if kind == "header" and CreateSettingsListSectionHeaderInitializer then
                layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(descriptor.name or ""))
            elseif kind == "button" and CreateSettingsButtonInitializer then
                layout:AddInitializer(CreateSettingsButtonInitializer(
                    descriptor.name or "",
                    descriptor.label or descriptor.name or "",
                    descriptor.onClick or function() end,
                    descriptor.description,
                    true
                ))
            elseif kind == "boolean" then
                local variable = "WM_" .. SafeVariable(descriptor.variable or descriptor.key or descriptor.name)
                local setting = Settings.RegisterProxySetting(
                    sub,
                    variable,
                    "boolean",
                    descriptor.name or variable,
                    descriptor.default and true or false,
                    descriptor.get or function() return false end,
                    descriptor.set or function() end
                )
                Settings.CreateCheckbox(sub, setting, descriptor.description)
            elseif kind == "slider" then
                local variable = "WM_" .. SafeVariable(descriptor.variable or descriptor.key or descriptor.name)
                local setting = Settings.RegisterProxySetting(
                    sub,
                    variable,
                    "number",
                    descriptor.name or variable,
                    descriptor.default or descriptor.min or 0,
                    descriptor.get or function() return descriptor.default or 0 end,
                    descriptor.set or function() end
                )
                local sliderOptions = Settings.CreateSliderOptions(
                    descriptor.min or 0,
                    descriptor.max or 100,
                    descriptor.step or 1
                )
                if MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
                    sliderOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
                end
                Settings.CreateSlider(sub, setting, sliderOptions, descriptor.description)
            end
        end
    end, ownerId)
end

function Options:GetModuleDescriptors(module, plugin)
    local descriptors = {}
    local tab = plugin and plugin.tabs and plugin.tabs[1]
    if tab then
        descriptors[#descriptors + 1] = {
            type = "button",
            name = (plugin and plugin.name) or (module and module.name) or "?",
            label = string.format(L.WM_OPTIONS_OPEN_TAB, tab.name or tab.id),
            onClick = function()
                if tab.subOf == "professions" and ns.API and ns.API.OpenProfessionTab then
                    ns.API:OpenProfessionTab(tab.id)
                elseif ns.UI then
                    ns.UI:ToggleTab(tab.id)
                end
            end,
            description = L.WM_OPTIONS_PLUGIN_HINT,
        }
    end

    if module then
        for _, feature in ipairs(module.features or {}) do
            local featureID = feature.id
            -- One native section header per feature, like the official
            -- settings pages group related controls under a heading.
            descriptors[#descriptors + 1] = {
                type = "header",
                name = feature.name or featureID,
            }
            descriptors[#descriptors + 1] = {
                type = "boolean",
                variable = tostring(module.id) .. "_" .. tostring(featureID),
                name = L.WM_SHARED_ENABLE or featureID,
                description = feature.description,
                default = feature.default,
                get = function()
                    return ns.FeatureModules:IsFeatureEnabled(module.id, featureID)
                end,
                set = function(value)
                    ns.FeatureModules:SetFeatureEnabled(module.id, featureID, value)
                end,
            }

            for _, option in ipairs(feature.options or {}) do
                if option.type == "boolean" then
                    local optionKey = option.key
                    descriptors[#descriptors + 1] = {
                        type = "boolean",
                        variable = tostring(module.id) .. "_" .. tostring(featureID) .. "_" .. tostring(optionKey),
                        name = option.name or optionKey,
                        description = option.description,
                        default = option.default,
                        get = function()
                            return ns.FeatureModules:GetFeatureOption(module.id, featureID, optionKey)
                        end,
                        set = function(value)
                            ns.FeatureModules:SetFeatureOption(module.id, featureID, optionKey, value)
                        end,
                    }
                end
            end
        end
    end
    return descriptors
end

local function AddPageToggle(page, label, description, y, getValue, setValue)
    local checkbox = ns.UI:CreateCheckbox(page, label, getValue() and true or false, function(_, checked)
        setValue(checked)
    end)
    checkbox:SetPoint("TOPLEFT", 20, y)

    local step = 30
    if description and description ~= "" then
        local note = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        note:SetPoint("TOPLEFT", 46, y - 20)
        note:SetWidth(520)
        note:SetJustifyH("LEFT")
        note:SetText(description)
        step = 48
    end

    page.toggles[#page.toggles + 1] = { frame = checkbox, getValue = getValue }
    return step
end

function Options:RefreshPage(page)
    for _, entry in ipairs(page.toggles or {}) do
        entry.frame:SetChecked(entry.getValue() and true or false)
    end
end

function Options:CreateModulePage(module, plugin)
    local page = CreateFrame("Frame")
    page.toggles = {}
    page.moduleID = module and module.id or nil

    local title = page:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText((plugin and plugin.name) or (module and module.name) or (plugin and plugin.id) or "?")

    local description = page:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    description:SetPoint("TOPLEFT", 16, -44)
    description:SetWidth(560)
    description:SetJustifyH("LEFT")
    description:SetText((module and module.description) or L.WM_OPTIONS_PLUGIN_HINT)

    local y = -80

    local tab = plugin and plugin.tabs and plugin.tabs[1]
    if tab then
        local button = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
        button:SetSize(190, 22)
        button:SetPoint("TOPLEFT", 16, y)
        button:SetText(string.format(L.WM_OPTIONS_OPEN_TAB, tab.name or title:GetText() or plugin.id))
        button:SetScript("OnClick", function()
            if tab.subOf == "professions" and ns.API and ns.API.OpenProfessionTab then
                ns.API:OpenProfessionTab(tab.id)
            elseif ns.UI then
                ns.UI:ToggleTab(tab.id)
            end
        end)
        y = y - 40
    end

    if module then
        for _, feature in ipairs(module.features or {}) do
            local featureID = feature.id
            if #(module.features or {}) > 1 then
                local sectionTitle = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
                sectionTitle:SetPoint("TOPLEFT", 20, y)
                sectionTitle:SetText(feature.name or featureID)
                local sectionColor = ns.UI.Style.colors.section
                sectionTitle:SetTextColor(sectionColor[1], sectionColor[2], sectionColor[3])
                y = y - 18
            end
            y = y - AddPageToggle(page, L.WM_SHARED_ENABLE or feature.name or featureID, feature.description, y,
                function()
                    return ns.FeatureModules:IsFeatureEnabled(module.id, featureID)
                end,
                function(value)
                    ns.FeatureModules:SetFeatureEnabled(module.id, featureID, value)
                    Options:RefreshPage(page)
                end)

            for _, option in ipairs(feature.options or {}) do
                if option.type == "boolean" then
                    local optionKey = option.key
                    y = y - AddPageToggle(page, option.name or optionKey, option.description, y - 6,
                        function()
                            return ns.FeatureModules:GetFeatureOption(module.id, featureID, optionKey)
                        end,
                        function(value)
                            ns.FeatureModules:SetFeatureOption(module.id, featureID, optionKey, value)
                        end)
                end
            end
        end
    end

    page:SetScript("OnShow", function(self)
        Options:RefreshPage(self)
    end)
    return page
end

function Options:CreatePluginPages()
    self.modulePages = self.modulePages or {}
    local seen = self.modulePages

    local function Register(name, module, plugin, ownerId)
        if not name then
            return false
        end

        if self:SupportsVerticalLayout() then
            local descriptors = self:GetModuleDescriptors(module, plugin)
            local okVertical, verticalResult = pcall(self.RegisterOptionsPage, self, name, descriptors, ownerId)
            if okVertical and verticalResult then
                return true
            end
            if not okVertical and ns.ErrorLog then
                ns.ErrorLog:Add("settings:vertical:" .. tostring(ownerId), tostring(verticalResult))
            end
        end

        -- Fallback for clients without the official vertical layout API.
        local ok, page = pcall(self.CreateModulePage, self, module, plugin)
        if not ok then
            if ns.ErrorLog then
                ns.ErrorLog:Add("settings:" .. tostring(ownerId), tostring(page))
            end
            return false
        end
        if not page then
            return false
        end
        local registered, result = pcall(self.RegisterSubcategory, self, name, page, ownerId)
        if not registered or not result then
            if not registered and ns.ErrorLog then
                ns.ErrorLog:Add("settings:register:" .. tostring(ownerId), tostring(result))
            end
            return false
        end
        return true
    end

    for _, plugin in ipairs(ns.pluginOrder or {}) do
        if not plugin.settingsPage and plugin.tabs and #plugin.tabs > 0 and not seen[plugin.id] then
            local module = ns.FeatureModules and ns.FeatureModules:GetModule(plugin.id) or nil
            local tabName = plugin.tabs[1] and plugin.tabs[1].name
            local displayName = plugin.settingsName or tabName or plugin.name or plugin.id
            if Register(displayName, module, plugin, plugin.id) then
                seen[plugin.id] = true
            end
        end
    end

    if ns.FeatureModules then
        for _, module in ipairs(ns.FeatureModules:GetModules()) do
            -- A feature module that also registered as a tab-less plugin
            -- (Tooltip) still needs its page; only tabbed plugins are covered
            -- by the loop above.
            local plugin = ns.plugins and ns.plugins[module.id] or nil
            local coveredByPlugin = plugin and plugin.tabs and #plugin.tabs > 0
            if not seen[module.id] and not coveredByPlugin then
                if Register(module.name or module.id, module, nil, "module:" .. module.id) then
                    seen[module.id] = true
                end
            end
        end
    end
end

function Options:OpenSettings()
    self:Open()
end

function Options:CreatePanel()
    if self.panel then
        return self.panel
    end

    local panel = CreateFrame("Frame")
    panel:SetSize(600, 420)

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(L.WM_OPTIONS_HEADER)

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    subtitle:SetText(string.format("%s %s  |  Interface %s", ns.name, ns.version, tostring(select(4, GetBuildInfo()))))

    CreateCheckbox(panel, L.WM_SHARED_SHOW_ON_LOGIN, "showOnLogin", -60)
    CreateCheckbox(panel, L.WM_OPTIONS_DEBUG, "debug", -88)

    self.dataVersion = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    self.dataVersion:SetPoint("TOPLEFT", 20, -126)
    self.dataVersion:SetText("")

    self.charCount = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    self.charCount:SetPoint("TOPLEFT", 20, -148)
    self.charCount:SetText("")

    self.errorCount = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    self.errorCount:SetPoint("TOPLEFT", 20, -170)
    self.errorCount:SetText("")

    local openButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    openButton:SetSize(140, 22)
    openButton:SetPoint("TOPLEFT", 20, -206)
    openButton:SetText(L.WM_OPTIONS_OPEN)
    openButton:SetScript("OnClick", function()
        if ns.UI then
            ns.UI:Show()
        end
    end)

    local copyButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    copyButton:SetSize(140, 22)
    copyButton:SetPoint("LEFT", openButton, "RIGHT", 12, 0)
    copyButton:SetText(L.WM_OPTIONS_COPY_DIAGNOSTICS)
    copyButton:SetScript("OnClick", function()
        ns.ErrorLog:Copy()
        Options:Refresh()
    end)

    local clearButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    clearButton:SetSize(120, 22)
    clearButton:SetPoint("LEFT", copyButton, "RIGHT", 12, 0)
    clearButton:SetText(L.WM_OPTIONS_CLEAR_ERRORS)
    clearButton:SetScript("OnClick", function()
        ns.ErrorLog:Clear()
        Options:Refresh()
        ns:Print(L.WM_OPTIONS_ERRORS_CLEARED)
    end)

    self.panel = panel
    self:Refresh()
    return panel
end

function Options:Refresh()
    if not self.panel then
        return
    end

    for _, entry in ipairs(self.checkboxes) do
        entry.frame:SetChecked(ns.settings[entry.key] and true or false)
    end

    local errors = ns.ErrorLog:GetStore()
    self.dataVersion:SetText(string.format("%s: %s", L.WM_OPTIONS_DATA_VERSION, ns.Data.version))
    self.charCount:SetText(string.format("%s: %d", L.WM_OPTIONS_CHAR_COUNT, ns.Roster:GetCharacterCount()))
    self.errorCount:SetText(string.format("%s: %d", L.WM_OPTIONS_ERROR_COUNT, #errors))
end

function Options:BuildRootVertical(category, layout)
    local settings = ns.settings

    local function AddToggle(variable, name, getValue, setValue)
        local setting = Settings.RegisterProxySetting(
            category,
            "WM_HOST_" .. variable,
            "boolean",
            name,
            getValue() and true or false,
            getValue,
            setValue
        )
        Settings.CreateCheckbox(category, setting, nil)
    end

    local function AddSection(text)
        if CreateSettingsListSectionHeaderInitializer then
            layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text))
        end
    end

    AddSection(L.WM_GROUP_INTERFACE)

    AddToggle("showStatPanel", L.WM_STAT_PANEL_SHOW,
        function() return settings.showStatPanel end,
        function(value)
            settings.showStatPanel = value
            if ns.StatPanel then
                ns.StatPanel:SetShown(value)
            end
        end)

    AddToggle("showMinimapButton", L.WM_OPTIONS_MINIMAP_BUTTON,
        function() return settings.showMinimapButton ~= false end,
        function(value)
            settings.showMinimapButton = value
            if ns.MinimapButton then
                ns.MinimapButton:RefreshVisibility()
            end
        end)

    local function AddSlider(variable, name, minimum, maximum, step, defaultValue, getValue, setValue, formatter)
        if not Settings.CreateSliderOptions or not Settings.CreateSlider then
            return
        end
        local setting = Settings.RegisterProxySetting(
            category,
            "WM_HOST_" .. variable,
            "number",
            name,
            defaultValue,
            getValue,
            setValue
        )
        local options = Settings.CreateSliderOptions(minimum, maximum, step)
        if MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
            options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, formatter)
        end
        Settings.CreateSlider(category, setting, options, nil)
    end

    AddSlider("windowAlpha", L.WM_OPTIONS_WINDOW_ALPHA, 0.35, 1, 0.05, 0.94,
        function() return settings.windowAlpha or 0.94 end,
        function(value)
            settings.windowAlpha = value
            if ns.UI then
                ns.UI:ApplyWindowStyle()
            end
        end,
        function(value) return string.format("%d%%", math.floor(value * 100 + 0.5)) end)

    AddSlider("windowScale", L.WM_OPTIONS_WINDOW_SCALE, 0.8, 1.3, 0.05, 1,
        function() return settings.windowScale or 1 end,
        function(value)
            settings.windowScale = value
            if ns.UI then
                ns.UI:ApplyWindowStyle()
            end
        end,
        function(value) return string.format("%d%%", math.floor(value * 100 + 0.5)) end)

    AddSection(L.WM_GROUP_GENERAL)

    AddToggle("showOnLogin", L.WM_SHARED_SHOW_ON_LOGIN,
        function() return settings.showOnLogin end,
        function(value) settings.showOnLogin = value end)

    AddToggle("debug", L.WM_OPTIONS_DEBUG,
        function() return settings.debug end,
        function(value) settings.debug = value end)

    if CreateSettingsListSectionHeaderInitializer then
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(
            string.format("%s %s  |  Interface %s", ns.name or "WarbandMate", ns.version, tostring(select(4, GetBuildInfo())))
        ))
    end

    if CreateSettingsButtonInitializer then
        layout:AddInitializer(CreateSettingsButtonInitializer(
            L.WM_OPTIONS_OPEN,
            L.WM_OPTIONS_OPEN,
            function()
                if ns.UI then
                    ns.UI:Show()
                end
            end,
            nil,
            true
        ))
    end
end

-- Layout actions and the error log are diagnostics, not everyday options: keep
-- them on their own page so the general page stays readable.
function Options:RegisterDiagnosticsPage()
    if not CreateSettingsButtonInitializer then
        return false
    end

    local function buttonLayout(layout, name, text, onClick, description)
        layout:AddInitializer(CreateSettingsButtonInitializer(
            name,
            text,
            onClick,
            description,
            true
        ))
    end

    return self:RegisterVerticalSubcategory(L.WM_OPTIONS_DIAGNOSTICS, function(sub, layout)
        if CreateSettingsListSectionHeaderInitializer then
            layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(L.WM_OPTIONS_DIAGNOSTICS_HINT))
        end

        buttonLayout(layout, L.WM_COMMANDS_EDIT, L.WM_COMMANDS_EDIT, function()
            if ns.Panels then
                ns.Panels:ToggleEditMode()
            end
        end, L.WM_PANELS_EDIT_HINT)

        buttonLayout(layout, L.WM_COMMANDS_RESET_LAYOUT, L.WM_COMMANDS_RESET_LAYOUT, function()
            if ns.Panels then
                ns.Panels:ResetLayout()
            end
        end, nil)

        buttonLayout(layout, L.WM_ERRORS_WINDOW_TITLE, L.WM_ERRORS_OPEN, function()
            ns.ErrorLog:ShowWindow()
        end, nil)

        buttonLayout(layout, L.WM_OPTIONS_COPY_DIAGNOSTICS, L.WM_OPTIONS_COPY_DIAGNOSTICS, function()
            ns.ErrorLog:Copy()
        end, nil)

        buttonLayout(layout, L.WM_OPTIONS_CLEAR_ERRORS, L.WM_OPTIONS_CLEAR_ERRORS, function()
            ns.ErrorLog:Clear()
            ns:Print(L.WM_OPTIONS_ERRORS_CLEARED)
        end, nil)
    end, "diagnostics")
end

function Options:OnEnable()
    if Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterProxySetting
        and Settings.RegisterAddOnCategory and CreateSettingsButtonInitializer then
        local category, layout = Settings.RegisterVerticalLayoutCategory(L.WM_OPTIONS_TITLE)
        if category and layout then
            self.category = category
            if category.GetID then
                self.categoryID = category:GetID()
            else
                self.categoryID = category.ID
            end
            -- Register the top-level category first so it always appears, then
            -- build controls and attach subcategories through their parent.
            Settings.RegisterAddOnCategory(category)
            local built, buildError = pcall(self.BuildRootVertical, self, category, layout)
            if not built and ns.ErrorLog then
                ns.ErrorLog:Add("settings:build", tostring(buildError))
            end
            -- Defer every subcategory until all pages are collected, then
            -- flush them in group order (Interface, Character, Quests,
            -- Professions, Other, Settings) instead of addon load order.
            self.deferRegistration = true
            pcall(self.RegisterDiagnosticsPage, self)
            if C_Timer and C_Timer.After then
                C_Timer.After(0.1, function()
                    Options:CreatePluginPages()
                end)
                C_Timer.After(0.75, function()
                    Options:CreatePluginPages()
                    Options:FlushPendingSubcategories()
                end)
            else
                self:CreatePluginPages()
                self:FlushPendingSubcategories()
            end
            return
        end
    end

    local panel = self:CreatePanel()

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, L.WM_OPTIONS_TITLE)
        Settings.RegisterAddOnCategory(category)
        self.category = category
        if category.GetID then
            self.categoryID = category:GetID()
        else
            self.categoryID = category.ID
        end
        self.deferRegistration = true
        pcall(self.RegisterDiagnosticsPage, self)
        -- Plugins enable right after the host modules, so wait one frame before
        -- creating their pages; custom pages registered by plugins win.
        if C_Timer and C_Timer.After then
            C_Timer.After(0.1, function()
                Options:CreatePluginPages()
            end)
            C_Timer.After(0.75, function()
                Options:CreatePluginPages()
                Options:FlushPendingSubcategories()
            end)
        else
            self:CreatePluginPages()
            self:FlushPendingSubcategories()
        end
    elseif InterfaceOptions_AddCategory then
        panel.name = L.WM_OPTIONS_TITLE
        InterfaceOptions_AddCategory(panel)
    end
end

function Options:Open()
    if not self.panel and not self.category then
        self:CreatePanel()
    end
    self:Refresh()
    if Settings and Settings.OpenToCategory and Settings.RegisterAddOnCategory and self.categoryID then
        Settings.OpenToCategory(self.categoryID)
    elseif InterfaceOptionsFrame_OpenToCategory and self.panel then
        InterfaceOptionsFrame_OpenToCategory(self.panel)
        InterfaceOptionsFrame_OpenToCategory(self.panel)
    else
        ns:PrintHelp()
    end
end
