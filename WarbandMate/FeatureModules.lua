local addonName, ns = ...
local L = ns.L

-- Feature modules are optional sub-add-ons (WarbandMate_Quest, etc.) that
-- contribute a group of switches to the host "Experience Enhancements" page. Each module owns
-- its own SavedVariables and lifecycle; the host only stores the descriptor,
-- renders the UI, and forwards setting changes.
local FeatureModules = {}
ns.FeatureModules = FeatureModules

FeatureModules.modules = {}
FeatureModules.moduleOrder = {}

local function MergeDefaults(dst, src)
    for key, value in pairs(src) do
        if type(value) == "table" then
            if type(dst[key]) ~= "table" then
                dst[key] = {}
            end
            MergeDefaults(dst[key], value)
        elseif dst[key] == nil then
            dst[key] = value
        end
    end
end

local function InitSettings(module)
    local settings = module.settings
    if type(settings) ~= "table" then
        settings = {}
        module.settings = settings
    end
    settings.enabled = settings.enabled or {}
    settings.options = settings.options or {}

    for _, feature in ipairs(module.features or {}) do
        if settings.enabled[feature.id] == nil then
            settings.enabled[feature.id] = feature.default and true or false
        end

        local options = settings.options[feature.id]
        if type(options) ~= "table" then
            options = {}
            settings.options[feature.id] = options
        end
        for _, option in ipairs(feature.options or {}) do
            if options[option.key] == nil then
                options[option.key] = option.default
            end
        end
    end
end

local function FindFeature(module, featureID)
    for _, feature in ipairs(module.features or {}) do
        if feature.id == featureID then
            return feature
        end
    end
    return nil
end

function FeatureModules:RegisterModule(module)
    if type(module) ~= "table" then
        return false, "invalid module"
    end

    local id = module.id
    if type(id) ~= "string" or id == "" then
        return false, "module id required"
    end
    if self.modules[id] then
        return false, "module already registered: " .. id
    end

    module.features = module.features or {}
    module.order = tonumber(module.order) or 100
    for _, feature in ipairs(module.features) do
        if type(feature.id) ~= "string" or feature.id == "" then
            return false, "feature id required in module " .. id
        end
    end

    InitSettings(module)
    self.modules[id] = module
    self.moduleOrder[#self.moduleOrder + 1] = module

    if ns.UI and ns.UI.RequestRefresh then
        ns.UI:RequestRefresh()
    end
    return true
end

function FeatureModules:GetModules()
    table.sort(self.moduleOrder, function(a, b)
        local ao = tonumber(a.order) or 100
        local bo = tonumber(b.order) or 100
        if ao == bo then
            return tostring(a.id) < tostring(b.id)
        end
        return ao < bo
    end)
    return self.moduleOrder
end

function FeatureModules:GetModule(id)
    return self.modules[id]
end

function FeatureModules:IsFeatureEnabled(moduleID, featureID)
    local module = self.modules[moduleID]
    if not module then
        return false
    end
    local settings = module.settings
    return settings and settings.enabled and settings.enabled[featureID] and true or false
end

function FeatureModules:SetFeatureEnabled(moduleID, featureID, enabled)
    local module = self.modules[moduleID]
    if not module then
        return false, "unknown module: " .. tostring(moduleID)
    end
    if not FindFeature(module, featureID) then
        return false, "unknown feature: " .. tostring(featureID)
    end

    enabled = enabled and true or false
    module.settings.enabled[featureID] = enabled

    if module.OnFeatureChanged then
        ns:SafeCall(
            "module:feature:" .. moduleID .. ":" .. featureID,
            module.OnFeatureChanged,
            module,
            featureID,
            enabled
        )
    end

    if ns.UI and ns.UI.RequestRefresh then
        ns.UI:RequestRefresh()
    end
    return true
end

function FeatureModules:GetFeatureOption(moduleID, featureID, key)
    local module = self.modules[moduleID]
    if not module then
        return nil
    end

    local values = module.settings and module.settings.options and module.settings.options[featureID]
    if values and values[key] ~= nil then
        return values[key]
    end

    local feature = FindFeature(module, featureID)
    for _, option in ipairs(feature and feature.options or {}) do
        if option.key == key then
            return option.default
        end
    end
    return nil
end

function FeatureModules:SetFeatureOption(moduleID, featureID, key, value)
    local module = self.modules[moduleID]
    if not module then
        return false, "unknown module: " .. tostring(moduleID)
    end
    if not FindFeature(module, featureID) then
        return false, "unknown feature: " .. tostring(featureID)
    end

    module.settings.options = module.settings.options or {}
    local values = module.settings.options[featureID]
    if type(values) ~= "table" then
        values = {}
        module.settings.options[featureID] = values
    end
    values[key] = value

    if module.OnOptionChanged then
        ns:SafeCall(
            "module:option:" .. moduleID .. ":" .. featureID .. ":" .. tostring(key),
            module.OnOptionChanged,
            module,
            featureID,
            key,
            value
        )
    end

    if ns.UI and ns.UI.RequestRefresh then
        ns.UI:RequestRefresh()
    end
    return true
end

function FeatureModules:CreateModule(spec)
    if type(spec) ~= "table" then
        return nil
    end

    local module = {
        id = spec.id,
        name = spec.name,
        description = spec.description,
        order = spec.order,
        features = spec.features or {},
        addonName = spec.addonName,
        savedVariable = spec.savedVariable,
        defaults = spec.defaults,
        settings = { enabled = {}, options = {} },
        OnFeatureChanged = spec.OnFeatureChanged,
        OnOptionChanged = spec.OnOptionChanged,
        OnInitialize = spec.OnInitialize,
        OnShutdown = spec.OnShutdown,
    }

    local function ApplyEnabledFeatures()
        if not ns.enabled then
            return
        end
        for _, feature in ipairs(module.features) do
            if self:IsFeatureEnabled(module.id, feature.id) and module.OnFeatureChanged then
                ns:SafeCall(
                    "module:apply:" .. module.id .. ":" .. feature.id,
                    module.OnFeatureChanged,
                    module,
                    feature.id,
                    true
                )
            end
        end
    end

    local function Ready()
        if module.savedVariable then
            local db = _G[module.savedVariable]
            if type(db) ~= "table" then
                db = {}
                _G[module.savedVariable] = db
            end
            MergeDefaults(db, module.defaults or {})
            module.db = db
            module.settings = db.settings or { enabled = {}, options = {} }
            db.settings = module.settings
        end

        self:RegisterModule(module)

        if module.OnInitialize then
            ns:SafeCall("module:init:" .. module.id, module.OnInitialize, module)
        end

        if ns.enabled then
            ApplyEnabledFeatures()
        else
            local entry
            entry = ns:RegisterEvent("PLAYER_LOGIN", function()
                ns:UnregisterEvent(entry)
                ApplyEnabledFeatures()
            end)
        end
    end

    if module.addonName and module.savedVariable then
        local entry
        entry = ns:RegisterEvent("ADDON_LOADED", function(_, loadedName)
            if loadedName == module.addonName then
                ns:UnregisterEvent(entry)
                Ready()
            end
        end)
    else
        Ready()
    end

    return module
end

function FeatureModules:GetStatusText()
    local featureCount = 0
    for _, module in ipairs(self.moduleOrder) do
        featureCount = featureCount + #(module.features or {})
    end
    return string.format(L.WM_ENHANCE_STATUS, #self.moduleOrder, featureCount)
end

ns:RegisterCommand("enhance", {
    usage = "/wm enhance [list]",
    help = L.WM_COMMANDS_ENHANCE,
    aliases = { "modules" },
    sub = {
        list = {
            help = L.WM_COMMANDS_ENHANCE_LIST,
            run = function()
                local lines = {}
                for _, module in ipairs(ns.FeatureModules:GetModules()) do
                    lines[#lines + 1] = string.format("%s [%s]", module.name or module.id, module.id)
                    for _, feature in ipairs(module.features or {}) do
                        local state = ns.FeatureModules:IsFeatureEnabled(module.id, feature.id)
                            and L.WM_ENHANCE_ON
                            or L.WM_ENHANCE_OFF
                        lines[#lines + 1] = string.format("  %s - %s", feature.name or feature.id, state)
                    end
                end
                if #lines == 0 then
                    lines[1] = L.WM_ENHANCE_EMPTY
                end
                ns:Print(table.concat(lines, "\n"))
            end,
        },
    },
    run = function()
        -- Feature switches live on each module's own ESC settings page now;
        -- the command opens the settings root that lists them in group order.
        if ns.Options then
            ns.Options:OpenSettings()
        end
    end,
})
