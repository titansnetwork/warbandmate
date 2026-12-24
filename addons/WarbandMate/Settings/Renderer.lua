local addonName, ns = ...

local Renderer = {}
ns.Settings = Renderer

local SETTING_MARKER_SIZE = 14
local SETTING_MARKER_GAP = 4
local SETTING_MARKER_TEXT_GAP = 5

local function RefreshHeaderActions(module)
    if module and ns.UI and type(ns.UI.UpdateModuleHeaderActions) == "function" then
        pcall(ns.UI.UpdateModuleHeaderActions, ns.UI, module)
    end
end

local function GetFeatureSetting(module, feature)
    module.settings.enabled = module.settings.enabled or {}
    return module.settings.enabled[feature.id] and true or false
end

local function SetFeatureSetting(module, feature, value)
    value = value and true or false
    module.settings.enabled[feature.id] = value
    ns.Lifecycle:SetFeatureEnabled(module.id, feature.id, value)
    RefreshHeaderActions(module)
end

local function GetOptionSetting(module, feature, option)
    local options = module.settings.options[feature.id]
    if type(options) ~= "table" then
        options = {}
        module.settings.options[feature.id] = options
    end
    if options[option.key] == nil then
        options[option.key] = option.default
    end
    return options[option.key]
end

local function SetOptionSetting(module, feature, option, value)
    ns.Lifecycle:SetFeatureOption(module, feature, option.key, value)
    RefreshHeaderActions(module)
end

local function GetCustomValue(module, control)
    if control.get then
        return control.get(module)
    end
    module.settings.values = module.settings.values or {}
    if module.settings.values[control.key] == nil then
        module.settings.values[control.key] = control.default
    end
    return module.settings.values[control.key]
end

local function SetCustomValue(module, control, value)
    if control.set then
        control.set(module, value)
    else
        module.settings.values = module.settings.values or {}
        module.settings.values[control.key] = value
    end
    if module.OnSettingsChanged then
        ns:SafeCall("module:settings:" .. module.id, module.OnSettingsChanged, module)
    end
    if ns.Reload then
        ns.Reload:Evaluate()
    end
    if ns.UI and ns.UI.RequestRefresh then
        ns.UI:RequestRefresh()
    end
    RefreshHeaderActions(module)
end

local function IsParentEnabled(controller, entry, checked)
    if not entry then
        return true
    end
    checked = checked or {}
    if checked[entry] then
        return true
    end
    checked[entry] = true
    if type(entry.requiresKeys) == "table" then
        for _, requiredKey in ipairs(entry.requiresKeys) do
            local required = controller.byKey[requiredKey]
            if required then
                if type(required.get) == "function" then
                    local ok, value = pcall(required.get)
                    if ok and value ~= true then
                        return false
                    end
                end
                if type(required.getEnabled) == "function" then
                    local ok, enabled = pcall(required.getEnabled)
                    if ok and enabled == false then
                        return false
                    end
                end
            end
        end
    end
    if not entry.parentKey then
        return true
    end
    local parentEntry = controller.byKey[entry.parentKey]
    if not parentEntry then
        return true
    end
    if not IsParentEnabled(controller, parentEntry, checked) then
        return false
    end
    if type(parentEntry.get) == "function" then
        local ok, value = pcall(parentEntry.get)
        if ok then
            return value and true or false
        end
    end
    return true
end

local function IsControlHidden(module, control)
    if not control or control.hidden == nil then
        return false
    end
    if type(control.hidden) == "function" then
        local ok, value = pcall(control.hidden, module)
        return ok and value and true or false
    end
    return control.hidden and true or false
end

local function IsControlDisabled(module, control)
    if not control or control.disabled == nil then
        return false
    end
    if type(control.disabled) == "function" then
        local ok, value = pcall(control.disabled, module)
        return ok and value and true or false
    end
    return control.disabled and true or false
end

local function ResetModuleToDefaults(module)
    if not module then
        return false
    end
    ns.Storage:ResetModuleSettings(module)
    for _, control in ipairs(module.controls or {}) do
        if control.key and type(control.set) == "function" and control.default ~= nil
            and ns.Storage:IsPersistentControl(control) then
            if not ns.Storage:IsControlAtDefault(module, control) then
                ns:SafeCall("settings:reset-control:" .. module.id .. ":" .. tostring(control.key),
                    control.set, module, control.default)
            end
        end
    end
    if module._enabled and ns.Lifecycle then
        local features = module.features or {}
        for _, feature in ipairs(features) do
            ns.Lifecycle:DisableFeature(module, feature)
        end
        for _, feature in ipairs(features) do
            if module.settings.enabled[feature.id] then
                ns.Lifecycle:EnableFeature(module, feature)
            end
        end
    end
    if module.OnSettingsChanged then
        ns:SafeCall("module:reset:" .. module.id, module.OnSettingsChanged, module)
    end
    if ns.Reload then
        ns.Reload:Evaluate()
    end
    if module._settingsController and module._settingsController.Sync then
        module._settingsController:Sync()
    end
    RefreshHeaderActions(module)
    return true
end

function Renderer:ResetModuleToDefaults(module)
    return ResetModuleToDefaults(module)
end

function Renderer:ResetAllToDefaults()
    local modules = {}
    for _, module in ipairs(ns.Registry and ns.Registry:GetModules() or {}) do
        modules[#modules + 1] = module
    end
    for _, module in ipairs(modules) do
        ResetModuleToDefaults(module)
    end
    if ns.Reload then
        ns.Reload:Evaluate()
    end
    if ns.UI then
        if type(ns.UI.UpdateReloadButton) == "function" then
            pcall(ns.UI.UpdateReloadButton, ns.UI)
        end
        if ns.UI.activeTab and ns.Registry then
            local active = ns.Registry:GetModule(ns.UI.activeTab)
            if active then
                RefreshHeaderActions(active)
            end
        end
        if type(ns.UI.RequestRefresh) == "function" then
            ns.UI:RequestRefresh()
        end
    end
    return true
end

function Renderer:RenderModule(container, module)
    return self:RenderModules(container, { module }, module)
end

function Renderer:RenderModules(container, modules, displayModule)
    local UI = ns.UI
    modules = type(modules) == "table" and modules or {}
    local module = displayModule or modules[1]
    if not module then
        return nil
    end
    local topOffset = container.renderTopOffset or 0
    local viewStateOwner = module
    viewStateOwner.viewState = viewStateOwner.viewState or {}
    local settingsStatus = viewStateOwner.viewState.settings
    if type(settingsStatus) ~= "table" then
        settingsStatus = {}
        viewStateOwner.viewState.settings = settingsStatus
    end
    local scroll, content = UI:CreateScrollFrame(container, {
        width = 900,
        rightInset = 20,
        status = settingsStatus,
    })
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", 0, topOffset)
    scroll:SetPoint("BOTTOMRIGHT", -20, 0)

    local function ControlOwner(control)
        return control and control._ownerModule or module
    end

    local controller = {
        module = module,
        settingsModules = modules,
        entries = {},
        byKey = {},
        container = container,
        content = content,
        scroll = scroll,
        syncing = false,
    }

    local width = 900
    local leftPad = 2
    local rightPad = 12
    local controlColumnWidth = 260
    local rowHeightFeature = UI.Style.sizes.settingRowHeight or 28
    local rowHeightOption = UI.Style.sizes.settingRowCompact or 26
    local rowHeightSlider = UI.Style.sizes.settingRowSlider or 32
    local headerHeight = UI.Style.sizes.settingHeaderHeight or 28
    local labelHeight = 14
    local y = -4

    local function CenterY(rowHeight)
        return -math.floor((rowHeight - labelHeight) / 2)
    end

    local function ToggleSide(control, option, defaultSide)
        local side = (control and control.toggleSide) or (option and option.toggleSide) or defaultSide
        if side == "before" or side == "leading" or side == "left" then
            return "before"
        end
        if side == "after" or side == "trailing" or side == "right" then
            return "after"
        end
        return defaultSide or "before"
    end

    local function SettingTooltip(name, description)
        name = tostring(name or "")
        description = tostring(description or "")
        if name == "" and description == "" then
            return nil
        end
        return {
            title = name,
            description = description ~= "" and description or nil,
            delay = 0,
            maxHeight = 300,
        }
    end

    local function AddSettingTooltip(row, entry, controls)
        if not row or not entry or not entry.tooltip then
            return
        end
        local labelName = entry.labelName or (entry.label and entry.label.GetText and entry.label:GetText()) or ""
        local labelKind = entry.labelKind or "label"
        local measured = UI:MeasureText(labelName, labelKind) + 18
        local areaWidth = math.max(48, math.min(entry.labelWidth or measured, measured))
        entry.hoverArea = row:AddHoverLabel(entry.labelX or leftPad, areaWidth, entry.tooltip)
        for _, control in ipairs(controls or {}) do
            if control then
                row:AddHoverTarget(control, entry.tooltip)
            end
        end
    end

    local function ResolveSettingMarkers(control)
        if type(control) ~= "table" then
            return false, false
        end
        local panel = control.panel == true or control.hasPanel == true
        local reload = control.reload == true or control.requiresReload == true
        return panel, reload
    end

    local function SettingMarkerReserve(control)
        local panel, reload = ResolveSettingMarkers(control)
        local count = (panel and 1 or 0) + (reload and 1 or 0)
        if count <= 0 then
            return 0
        end
        return SETTING_MARKER_TEXT_GAP + count * SETTING_MARKER_SIZE
            + (count - 1) * SETTING_MARKER_GAP + 2
    end

    local function AddSettingMarkers(row, entry, control, opts)
        local panel, reload = ResolveSettingMarkers(control)
        if not panel and not reload then
            return
        end
        opts = opts or {}
        local labelName = opts.labelName or ""
        local fontKey = opts.fontKey or "label"
        local labelX = opts.labelX or leftPad
        local labelWidth = math.max(0, tonumber(opts.labelWidth) or 0)
        local measured = UI:MeasureText(labelName, fontKey)
        local x = labelX + math.min(measured, labelWidth) + SETTING_MARKER_TEXT_GAP
        local y = opts.y or CenterY(opts.rowHeight or rowHeightOption)
        local maxX = opts.maxX or (width - rightPad - 2)
        local count = (panel and 1 or 0) + (reload and 1 or 0)
        local totalWidth = count * SETTING_MARKER_SIZE + (count - 1) * SETTING_MARKER_GAP
        if x + totalWidth > maxX then
            x = math.max(leftPad, maxX - totalWidth)
        end
        local markers = {}
        local function AddMarker(path, colorKey, title, description)
            local marker = UI:CreateIcon(row, {
                size = SETTING_MARKER_SIZE,
                point = "TOPLEFT",
                relativePoint = "TOPLEFT",
                x = x,
                y = y,
                icon = { kind = "texture", path = path },
                crop = false,
            })
            if marker then
                if marker.EnableMouse then
                    pcall(marker.EnableMouse, marker, true)
                end
                if marker.texture then
                    UI:SetTextureColor(marker.texture, colorKey)
                end
                if type(UI.AttachTooltip) == "function" then
                    pcall(UI.AttachTooltip, UI, marker, {
                        title = title,
                        description = description,
                        width = 260,
                        delay = 0,
                    })
                end
                markers[#markers + 1] = marker
            end
            x = x + SETTING_MARKER_SIZE + SETTING_MARKER_GAP
        end
        if panel then
            AddMarker(UI:GetStyleTexture("glyph.markerPanel"), "info",
                ns.T("Independent Panel", "独立面板"),
                ns.T("This setting item has its own independent panel.", "此设置项拥有独立面板。"))
        end
        if reload then
            AddMarker(UI:GetStyleTexture("glyph.markerReload"), "accent",
                ns.T("Requires UI Reload", "需要重载界面"),
                ns.T("Changing this setting item requires a UI reload to take effect.", "更改此设置项后需要重载界面才能生效。"))
        end
        entry.markers = markers
        entry.hasPanelMarker = panel and true or false
        entry.hasReloadMarker = reload and true or false
    end

    local function CreateSettingRow(height)
        return UI:CreateSettingRow(content, {
            width = width,
            height = height,
            x = 0,
            y = y,
        })
    end

    local function RegisterEntry(entry, control)
        entry.control = control
        if control and control.dependsOn ~= nil then
            local dependsOn = control.dependsOn
            if type(dependsOn) == "string" and dependsOn ~= "" then
                entry.requiresKeys = { dependsOn }
            elseif type(dependsOn) == "table" then
                entry.requiresKeys = dependsOn
            end
        end
        if entry.get == nil and control and control.get ~= nil then
            entry.get = control.get
        end
        if entry.set == nil and control and control.set ~= nil then
            entry.set = control.set
        end
        if entry.key then
            controller.byKey[entry.key] = entry
        end
        controller.entries[#controller.entries + 1] = entry
        return entry
    end

    local function AddDescription(parent, entry, titleText, descText, indent, yPos, widthPx)
        local indentPx = indent and UI.Style.spacing.optionIndent or 0
        local descHeight = 0
        if descText and descText ~= "" then
            descHeight = UI:EstimateTextLines(descText, widthPx - indentPx - rightPad) * 14
        end
        entry.indent = indent
        entry.descHeight = descHeight
        return indentPx, descHeight
    end

    local function BuildToggle(control, opts)
        local indent = opts.indent
        local indentPx = indent and UI.Style.spacing.optionIndent or 0
        local nameText = opts.name or ""
        local descText = opts.description or ""
        local side = opts.toggleSide or ToggleSide(control, opts.option, opts.defaultSide)
        local rowHeight = opts.rowHeight or (indent and rowHeightOption or rowHeightFeature)
        local markerReserve = SettingMarkerReserve(control)
        local row = CreateSettingRow(rowHeight)
        local checkboxX
        local labelX
        if side == "before" then
            checkboxX = leftPad + indentPx + 4
            labelX = checkboxX + 20 + 8
        else
            checkboxX = width - rightPad - 20
            labelX = leftPad + 32 + indentPx
        end
        local labelWidth = math.max(80, (side == "before"
            and (width - rightPad - labelX)
            or (checkboxX - 12 - labelX)) - markerReserve)
        local checkbox = UI:CreateCheckbox(row, {
            x = checkboxX,
            y = -math.floor((rowHeight - 20) / 2),
            checked = opts.checked,
            onChange = function(checked)
                if not controller.syncing then
                    opts.onChange(checked)
                    controller:Sync()
                end
            end,
        })
        local label = UI:CreateLabel(row, {
            kind = opts.strong and "bodyStrong" or "label",
            text = nameText,
            x = labelX,
            y = CenterY(rowHeight),
            width = labelWidth,
            align = "left",
            wrap = false,
        })
        local entry = {
            kind = "toggle",
            key = opts.key,
            parentKey = opts.parentKey,
            checkbox = checkbox,
            label = label,
            row = row,
            strong = opts.strong,
            labelName = nameText,
            labelKind = opts.strong and "bodyStrong" or "label",
            labelX = labelX,
            labelWidth = labelWidth,
            descriptionText = descText,
            toggleSide = side,
            getEnabled = nil,
        }
        entry.tooltip = SettingTooltip(nameText, descText)
        entry.get = opts.get
        entry.set = opts.set
        entry.getEnabled = function()
            return IsParentEnabled(controller, entry) and not IsControlDisabled(ControlOwner(entry.control), entry.control)
        end
        RegisterEntry(entry, control)
        AddSettingMarkers(row, entry, control, {
            labelName = nameText,
            labelX = labelX,
            labelWidth = labelWidth,
            rowHeight = rowHeight,
            y = CenterY(rowHeight),
            fontKey = entry.labelKind,
        })
        AddSettingTooltip(row, entry, { checkbox })
        y = y - rowHeight
        return entry
    end

    local function BuildValueControl(control, opts, ctype)
        local indentPx = opts.indent and UI.Style.spacing.optionIndent or 0
        local textX = leftPad + 32 + indentPx
        local descText = opts.description or ""
        local controlX = width - rightPad - controlColumnWidth
        local rowHeight = ctype == "slider" and rowHeightSlider or rowHeightOption
        local markerReserve = SettingMarkerReserve(control)
        local row = CreateSettingRow(rowHeight)
        local baseLabelWidth = math.max(120, controlX - textX - 16)
        local labelWidth = math.max(80, baseLabelWidth - markerReserve)
        local label = UI:CreateLabel(row, {
            kind = "label",
            text = opts.name or "",
            x = textX,
            y = CenterY(rowHeight),
            width = labelWidth,
            align = "left",
            wrap = false,
        })
        local entry = {
            kind = "value",
            key = opts.key,
            parentKey = opts.parentKey,
            label = label,
            row = row,
            labelName = opts.name or "",
            labelKind = "label",
            labelX = textX,
            labelWidth = labelWidth,
            controlType = ctype,
            descriptionText = descText,
            get = opts.get,
            set = opts.set,
        }
        entry.tooltip = SettingTooltip(opts.name, descText)
        local valueWidth = controlColumnWidth
        if ctype == "slider" then
            local sliderHeight = UI.Style.sizes.sliderHeight or 24
            local slider = UI:CreateSlider(row, {
                width = valueWidth,
                height = sliderHeight,
                min = opts.min or 0,
                max = opts.max or 1,
                step = opts.step or 0.05,
                value = opts.value or 0,
                formatter = opts.formatter,
                x = controlX,
                y = -math.floor((rowHeight - sliderHeight) / 2),
                onChange = function(value)
                    if controller.syncing then
                        return
                    end
                    opts.set(value)
                end,
            })
            entry.slider = slider
            entry.formatter = opts.formatter
        elseif ctype == "select" then
            local choices = opts.choices or {}
            local dropdown = UI:CreateDropdown(row, {
                width = valueWidth,
                x = controlX,
                y = -math.floor((rowHeight - 22) / 2),
                maxHeight = 240,
                items = function()
                    local items = {}
                    local current = entry.get and entry.get() or nil
                    for _, choice in ipairs(choices) do
                        items[#items + 1] = {
                            value = choice.value,
                            text = choice.label or tostring(choice.value),
                            selected = choice.value == current,
                            disabled = choice.disabled,
                        }
                    end
                    return items
                end,
                onChange = function(value)
                    if controller.syncing then
                        return
                    end
                    opts.set(value)
                    controller:Sync()
                end,
            })
            entry.dropdown = dropdown
            entry.choices = choices
        elseif ctype == "input" then
            local owner = ControlOwner(control)
            local edit
            edit = UI:CreateInput(row, {
                x = controlX,
                y = -math.floor((rowHeight - 22) / 2),
                width = valueWidth,
                height = 22,
                placeholder = opts.placeholder,
                acceptLinks = opts.acceptLinks == true,
                clearFocusOnEnter = false,
                onEnter = function(text)
                    if controller.syncing then
                        return
                    end
                    if type(opts.validate) == "function" then
                        local ok, valid, message = pcall(opts.validate, owner, text)
                        if not ok or valid == false then
                            local msg = type(message) == "string" and message
                                or (not ok and tostring(valid))
                                or ns.T("Invalid value.", "输入无效。")
                            ns:Print(msg)
                            if edit.SetFocus then edit:SetFocus() end
                            return
                        end
                    end
                    opts.set(text)
                    controller:Sync()
                    if edit.ClearFocus then
                        edit:ClearFocus()
                    end
                end,
            })
            entry.input = edit
        end
        entry.getEnabled = function()
            return IsParentEnabled(controller, entry) and not IsControlDisabled(ControlOwner(entry.control), entry.control)
        end
        RegisterEntry(entry, control)
        AddSettingMarkers(row, entry, control, {
            labelName = opts.name or "",
            labelX = textX,
            labelWidth = labelWidth,
            rowHeight = rowHeight,
            y = CenterY(rowHeight),
            fontKey = "label",
        })
        AddSettingTooltip(row, entry, { entry.slider, entry.dropdown, entry.input })
        y = y - rowHeight
        return entry
    end

    local function RenderControl(control)
        local owner = ControlOwner(control)
        if IsControlHidden(owner, control) then
            return nil
        end
        local ctype = control.type
        if ctype == "feature" then
            local feature = control.feature
            return BuildToggle(control, {
                key = control.key,
                strong = true,
                name = control.name or feature.name,
                description = control.description or feature.description,
                indent = false,
                toggleSide = feature.toggleSide,
                defaultSide = "before",
                get = function()
                    return GetFeatureSetting(owner, feature)
                end,
                set = function(value)
                    SetFeatureSetting(owner, feature, value)
                end,
                onChange = function(value)
                    SetFeatureSetting(owner, feature, value)
                    if owner.OnSettingsChanged then
                        ns:SafeCall("module:settings:" .. owner.id, owner.OnSettingsChanged, owner, feature.id, value)
                    end
                end,
            })
        elseif ctype == "option" then
            local feature = control.feature
            local option = control.option
            local optionType = control.optionType
            local function getter()
                return GetOptionSetting(owner, feature, option)
            end
            local function setter(value)
                SetOptionSetting(owner, feature, option, value)
            end
            if optionType == "boolean" then
                return BuildToggle(control, {
                    key = control.key,
                    parentKey = control.parent,
                    strong = false,
                    name = control.name or option.name,
                    description = control.description or option.description,
                    indent = true,
                    option = option,
                    defaultSide = "after",
                    get = getter,
                    set = setter,
                    onChange = setter,
                })
            end
            return BuildValueControl(control, {
                key = control.key,
                name = control.name or option.name,
                description = control.description or option.description,
                parentKey = control.parent,
                indent = true,
                min = control.min or option.min,
                max = control.max or option.max,
                step = control.step or option.step,
                choices = control.choices or option.choices,
                formatter = option.formatter,
                value = getter() or control.default or option.default,
                get = getter,
                set = setter,
                validate = control.validate or option.validate,
                placeholder = control.placeholder or option.placeholder,
                acceptLinks = control.acceptLinks or option.acceptLinks,
            }, optionType)
        elseif ctype == "boolean" then
            local getter = function()
                return GetCustomValue(owner, control)
            end
            local setter = function(value)
                SetCustomValue(owner, control, value)
            end
            return BuildToggle(control, {
                key = control.key,
                parentKey = control.parent,
                strong = false,
                name = control.name,
                description = control.description,
                indent = control.indent == true or (control.indent == nil and control.parent ~= nil),
                toggleSide = control.toggleSide,
                defaultSide = control.parent and "after" or "before",
                get = getter,
                set = setter,
                onChange = setter,
            })
        elseif ctype == "header" then
            local headerLabel = UI:CreateLabel(content, {
                kind = "sectionTitle",
                text = control.name or "",
                x = leftPad + 4,
                y = y - 9,
                width = width - leftPad - rightPad - 8,
                align = "left",
                wrap = false,
            })
            -- Match setting rows' bottom hairline so the first row below a
            -- group header is bounded by dividers both above and below.
            local headerDivider = UI:CreateSettingDivider(content, {
                width = width,
                x = 0,
                y = y - headerHeight,
            })
            controller.entries[#controller.entries + 1] = {
                kind = "header",
                title = headerLabel,
                divider = headerDivider,
                key = control.key,
                control = control,
            }
            y = y - headerHeight
            return nil
        elseif ctype == "info" then
            local text = control.description or control.name or ""
            local infoWidth = math.max(120, width - leftPad - rightPad - 24)
            local label = UI:CreateLabel(content, {
                kind = "muted",
                text = text,
                x = leftPad + 4,
                y = y - 2,
                width = infoWidth,
                wrap = true,
            })
            UI:StyleText(label, "muted")
            local lines = math.max(1, UI:EstimateTextLines(text, infoWidth))
            controller.entries[#controller.entries + 1] = { kind = "info", title = label, control = control }
            y = y - math.max(16, lines * 14) - 8
            return nil
        elseif ctype == "button" then
            local indentPx = (control.indent == true or (control.indent == nil and control.parent ~= nil))
                and UI.Style.spacing.optionIndent or 0
            local textX = leftPad + 32 + indentPx
            local rowHeight = rowHeightOption
            local markerReserve = SettingMarkerReserve(control)
            local labelWidth = math.max(80, width - textX - rightPad - 120 - 16 - markerReserve)
            local row = CreateSettingRow(rowHeight)
            local label = UI:CreateLabel(row, {
                kind = "label",
                text = control.name or control.key or "",
                x = textX,
                y = CenterY(rowHeight),
                width = labelWidth,
                align = "left",
                wrap = false,
            })
            local function RunButtonAction()
                if control.onClick then
                    ns:SafeCall("settings:button:" .. tostring(control.key), control.onClick, owner)
                    if ns.Reload then
                        ns.Reload:Evaluate()
                    end
                end
            end
            local button = UI:CreateButton(row, {
                text = control.label or control.name or control.key or "",
                width = 120,
                height = 22,
                point = "TOPRIGHT",
                relativePoint = "TOPRIGHT",
                x = -rightPad,
                y = -math.floor((rowHeight - 22) / 2),
                onClick = function()
                    local confirm = control.confirm
                    local confirmSpec
                    if type(confirm) == "function" then
                        local ok, result = pcall(confirm, owner)
                        if ok then
                            confirmSpec = result
                        end
                    elseif type(confirm) == "table" or type(confirm) == "string" then
                        confirmSpec = confirm
                    elseif confirm == true then
                        confirmSpec = true
                    end
                    if confirmSpec and UI.ShowConfirmDialog then
                        local spec = type(confirmSpec) == "table" and confirmSpec or {}
                        local message = type(confirmSpec) == "string" and confirmSpec
                            or spec.message
                            or ns.T("Are you sure you want to continue?", "确定要继续吗？")
                        UI:ShowConfirmDialog({
                            title = spec.title or ns.T("Confirm", "确认"),
                            message = message,
                            confirmText = spec.confirmText or ns.T("Confirm", "确认"),
                            cancelText = spec.cancelText or ns.T("Cancel", "取消"),
                            danger = spec.danger == true,
                            onConfirm = RunButtonAction,
                        })
                    else
                        RunButtonAction()
                    end
                end,
            })
            local entry = {
                kind = "button",
                key = control.key,
                parentKey = control.parent,
                label = label,
                row = row,
                labelName = control.name or control.key or "",
                labelKind = "label",
                labelX = textX,
                labelWidth = labelWidth,
                descriptionText = control.description or "",
                button = button,
            }
            entry.tooltip = SettingTooltip(control.name or control.key, control.description)
            entry.getEnabled = function()
                return IsParentEnabled(controller, entry) and not IsControlDisabled(ControlOwner(entry.control), entry.control)
            end
            RegisterEntry(entry, control)
            AddSettingMarkers(row, entry, control, {
                labelName = control.name or control.key or "",
                labelX = textX,
                labelWidth = labelWidth,
                rowHeight = rowHeight,
                y = CenterY(rowHeight),
                fontKey = "label",
                maxX = width - rightPad - 120 - 6,
            })
            AddSettingTooltip(row, entry, { button })
            y = y - rowHeight
            return entry
        elseif ctype == "slider" or ctype == "select" or ctype == "input" then
            local function getter()
                if control.get then return control.get(owner) end
                return GetCustomValue(owner, control)
            end
            local function setter(value)
                if control.set then
                    control.set(owner, value)
                    if owner.OnSettingsChanged then
                        ns:SafeCall("module:settings:" .. owner.id, owner.OnSettingsChanged, owner)
                    end
                else
                    SetCustomValue(owner, control, value)
                end
                if ns.Reload then
                    ns.Reload:Evaluate()
                end
            end
            return BuildValueControl(control, {
                key = control.key,
                name = control.name,
                description = control.description,
                parentKey = control.parent,
                indent = control.indent == true or (control.indent == nil and control.parent ~= nil),
                min = control.min,
                max = control.max,
                step = control.step,
                choices = control.choices,
                formatter = control.formatter,
                value = getter() or control.default,
                get = getter,
                set = setter,
                validate = control.validate,
                placeholder = control.placeholder,
                acceptLinks = control.acceptLinks,
            }, ctype)
        end
    end

    local composite = #modules > 1
    local lastHeaderName = nil
    local function RenderSectionHeader(name, key)
        name = tostring(name or "")
        if name == "" or name == lastHeaderName then
            return
        end
        lastHeaderName = name
        RenderControl({
            type = "header",
            name = name,
            key = key,
        })
    end
    for _, owner in ipairs(modules) do
        if composite then
            -- Grouped settings pages classify solely by module section header;
            -- feature groups/custom headers do not add a nested header level.
            RenderSectionHeader(owner.title or owner.id, owner.id .. ".__moduleHeader")
        end
        local controls = owner._controls or {}
        for index, raw in ipairs(controls) do
            if raw.type == "header" then
                if not composite then
                    RenderSectionHeader(raw.name, raw.key)
                end
            else
                local control = raw
                if composite or raw._ownerModule ~= nil then
                    control = {}
                    for key, value in pairs(raw) do
                        control[key] = value
                    end
                    control._ownerModule = owner
                end
                RenderControl(control)
            end
        end
    end

    y = y - 14
    content:SetSize(width, math.max(200, -y + 10))
    if scroll.UpdateScrollBar then
        scroll.UpdateScrollBar(true)
    end

    function controller:Sync()
        self.syncing = true
        for _, entry in ipairs(self.entries) do
            local kind = entry.kind
            local enabled = true
            if entry.getEnabled then
                local ok, result = pcall(entry.getEnabled)
                enabled = ok and result and true or false
            end
            local value = nil
            if entry.get then
                local ok, result = pcall(entry.get)
                if ok then
                    value = result
                end
            end
            if entry.checkbox then
                entry.checkbox:SetChecked(value and true or false)
                if entry.checkbox.Enable and entry.checkbox.Disable then
                    if enabled then
                        pcall(entry.checkbox.Enable, entry.checkbox)
                    else
                        pcall(entry.checkbox.Disable, entry.checkbox)
                    end
                end
            end
            if entry.label and entry.label.SetAlpha and kind ~= "header" then
                entry.label:SetAlpha(enabled and 1 or ns.UI.Style.disabledAlpha)
            end
            for _, marker in ipairs(entry.markers or {}) do
                if marker and marker.SetAlpha then
                    marker:SetAlpha(enabled and 1 or ns.UI.Style.disabledAlpha)
                end
            end
            if entry.row and entry.row.SetDimmed then
                entry.row:SetDimmed(not enabled)
            end
            if entry.slider then
                if enabled then
                    if entry.slider.Enable then entry.slider:Enable() end
                else
                    if entry.slider.Disable then entry.slider:Disable() end
                end
                entry.slider._syncing = true
                entry.slider:SetValue(tonumber(value) or 0)
                entry.slider._syncing = false
                if entry.valueText then
                    local formatted = value
                    if entry.formatter then
                        local ok, text = pcall(entry.formatter, value)
                        if ok then formatted = text end
                    end
                    entry.valueText:SetText(tostring(formatted or ""))
                    entry.valueText:SetAlpha(enabled and 1 or ns.UI.Style.disabledAlpha)
                end
            end
            if entry.dropdown then
                entry.dropdown:SetEnabled(enabled)
                local label = tostring(value or "")
                for _, choice in ipairs(entry.choices or {}) do
                    if choice.value == value then
                        label = choice.label or label
                        break
                    end
                end
                entry.dropdown:SetText(label)
            end
            if entry.input then
                entry.input:SetText(tostring(value or ""))
                if entry.input.SetEnabled then
                    entry.input:SetEnabled(enabled)
                end
            end
            if entry.button then
                if entry.button.SetEnabled then
                    entry.button:SetEnabled(enabled)
                elseif enabled then
                    if entry.button.Enable then entry.button:Enable() end
                else
                    if entry.button.Disable then entry.button:Disable() end
                end
                if entry.button.SetAlpha then
                    entry.button:SetAlpha(enabled and 1 or ns.UI.Style.disabledAlpha)
                end
            end
        end
        self.syncing = false
        if self.scroll and self.scroll.UpdateScrollBar then
            if self.scroll.ScheduleScrollBarUpdate then
                self.scroll:ScheduleScrollBarUpdate()
            else
                self.scroll:UpdateScrollBar()
            end
        end
        RefreshHeaderActions(viewStateOwner)
    end

    function controller:Highlight(controlId)
        local entry = self.byKey[controlId]
        if entry and entry.label and entry.label.SetTextColor then
            ns.UI:StyleText(entry.label, "accent")
            if C_Timer and C_Timer.After then
                C_Timer.After(2, function()
                    if entry.label and entry.label.SetTextColor then
                        ns.UI:StyleText(entry.label, entry.kind == "toggle" and entry.strong and "value" or "label")
                    end
                end)
            end
        end
    end

    controller:Sync()
    return controller
end
