local addonName, ns = ...

local T = ns.T

-- Global reload monitor --------------------------------------------------------
-- Settings can opt in to reload tracking with `reload = true` on a feature,
-- option or custom control. The monitor snapshots the loaded values at login and
-- compares the current values whenever settings change. A setting only shows the
-- reload icon while its current value differs from the loaded baseline, so
-- reverting the change clears the warning without a reload. One-shot actions
-- (such as clearing saved window layouts) can add manual pending entries.

local Reload = {}
ns.Reload = Reload

local baseline = {}
local manualPending = {}
local changedKeys = {}
local changedNames = {}
local pending = false
local initialized = false

local function CopyValue(value, seen)
    if type(value) ~= "table" then
        return value
    end
    seen = seen or {}
    if seen[value] then
        return seen[value]
    end
    local out = {}
    seen[value] = out
    for key, item in pairs(value) do
        out[CopyValue(key, seen)] = CopyValue(item, seen)
    end
    return out
end

local function ValuesEqual(left, right)
    if left == right then
        return true
    end
    if type(left) ~= type(right) or type(left) ~= "table" then
        return false
    end
    for key, value in pairs(left) do
        if not ValuesEqual(value, right[key]) then
            return false
        end
    end
    for key in pairs(right) do
        if left[key] == nil then
            return false
        end
    end
    return true
end

local function GetFeatureEnabled(module, feature)
    if type(module.settings) ~= "table" then
        return feature.default and true or false
    end
    module.settings.enabled = module.settings.enabled or {}
    local value = module.settings.enabled[feature.id]
    if value == nil then
        value = feature.default
    end
    return value and true or false
end

local function GetOptionValue(module, feature, option)
    if type(module.settings) ~= "table" then
        return option.default
    end
    module.settings.options = module.settings.options or {}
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

local function GetControlValue(module, control)
    if type(control.get) == "function" then
        local ok, value = pcall(control.get, module)
        if ok then
            return value
        end
        return control.default
    end
    if type(module.settings) ~= "table" then
        return control.default
    end
    module.settings.values = module.settings.values or {}
    if module.settings.values[control.key] == nil then
        module.settings.values[control.key] = control.default
    end
    return module.settings.values[control.key]
end

local PERSISTENT_CONTROL_TYPES = {
    boolean = true,
    slider = true,
    select = true,
    input = true,
}

function Reload:CollectWatched()
    local watched = {}
    local registry = ns.Registry
    if not registry or type(registry.GetModules) ~= "function" then
        return watched
    end
    for _, module in ipairs(registry:GetModules()) do
        if type(module) == "table" and type(module.id) == "string" then
            local moduleId = module.id
            for _, feature in ipairs(module.features or {}) do
                local featureReload = feature.reload == true or feature.requiresReload == true
                if featureReload then
                    local key = "feature:" .. moduleId .. ":" .. feature.id
                    local targetModule, targetFeature = module, feature
                    watched[key] = {
                        key = key,
                        name = feature.name or feature.id,
                        read = function()
                            return GetFeatureEnabled(targetModule, targetFeature)
                        end,
                    }
                end
                for _, option in ipairs(feature.options or {}) do
                    if featureReload or option.reload == true or option.requiresReload == true then
                        local key = "option:" .. moduleId .. ":" .. feature.id .. "." .. option.key
                        local targetModule, targetFeature, targetOption = module, feature, option
                        watched[key] = {
                            key = key,
                            name = option.name or option.key,
                            read = function()
                                return GetOptionValue(targetModule, targetFeature, targetOption)
                            end,
                        }
                    end
                end
            end
            for _, control in ipairs(module.controls or {}) do
                local ctype = control.type or "boolean"
                if control.key and PERSISTENT_CONTROL_TYPES[ctype]
                    and (control.reload == true or control.requiresReload == true)
                then
                    local key = "control:" .. moduleId .. ":" .. control.key
                    local targetModule, targetControl = module, control
                    watched[key] = {
                        key = key,
                        name = control.name or control.key,
                        read = function()
                            return GetControlValue(targetModule, targetControl)
                        end,
                    }
                end
            end
        end
    end
    return watched
end

function Reload:Initialize()
    local watched = self:CollectWatched()
    baseline = {}
    for key, item in pairs(watched) do
        local ok, value = pcall(item.read)
        if not ok then
            value = nil
        end
        baseline[key] = { value = CopyValue(value) }
    end
    initialized = true
    self:Evaluate()
end

function Reload:CaptureBaseline()
    return self:Initialize()
end

function Reload:IsInitialized()
    return initialized
end

function Reload:Evaluate()
    local watched = self:CollectWatched()
    local entries = {}
    local seen = {}
    for key, item in pairs(watched) do
        local ok, current = pcall(item.read)
        if not ok then
            current = nil
        end
        if baseline[key] == nil then
            baseline[key] = { value = CopyValue(current) }
        elseif not ValuesEqual(baseline[key].value, current) then
            entries[#entries + 1] = { key = key, name = item.name or key }
            seen[key] = true
        end
    end
    for key, info in pairs(manualPending) do
        if not seen[key] then
            entries[#entries + 1] = {
                key = key,
                name = type(info) == "table" and info.name or tostring(key),
            }
            seen[key] = true
        end
    end
    table.sort(entries, function(a, b)
        local an = tostring(a.name or a.key):lower()
        local bn = tostring(b.name or b.key):lower()
        if an ~= bn then
            return an < bn
        end
        return tostring(a.key) < tostring(b.key)
    end)
    local newPending = #entries > 0
    local stateChanged = newPending ~= pending or #entries ~= #changedKeys
    local keys = {}
    local names = {}
    for index, entry in ipairs(entries) do
        keys[index] = entry.key
        names[index] = entry.name
        if not stateChanged and (keys[index] ~= changedKeys[index] or names[index] ~= changedNames[index]) then
            stateChanged = true
        end
    end
    pending = newPending
    changedKeys = keys
    changedNames = names
    if stateChanged then
        self:UpdateUI()
    end
    return pending, changedKeys
end

function Reload:MarkPending(key, displayName)
    key = tostring(key or "manual")
    manualPending[key] = { name = displayName or key }
    return self:Evaluate()
end

function Reload:ClearPending(key)
    if key == nil then
        manualPending = {}
    else
        manualPending[tostring(key)] = nil
    end
    return self:Evaluate()
end

function Reload:IsPending()
    return pending and true or false
end

function Reload:GetChangedKeys()
    local out = {}
    for index, key in ipairs(changedKeys) do
        out[index] = key
    end
    return out
end

function Reload:GetChangedNames()
    local out = {}
    for index, name in ipairs(changedNames) do
        out[index] = name
    end
    return out
end

function Reload:GetChangedCount()
    return #changedKeys
end

function Reload:GetConfirmMessage()
    local count = #changedNames
    if count == 0 then
        return T("No interface reload is currently required.", "当前无需重载界面。")
    end
    local lines = {}
    local maxShown = 6
    for index = 1, math.min(count, maxShown) do
        lines[#lines + 1] = "• " .. tostring(changedNames[index])
    end
    if count > maxShown then
        lines[#lines + 1] = string.format(T("• ...and %d more", "• 以及另外 %d 项"), count - maxShown)
    end
    return string.format(
        T("The following settings changed and require a UI reload to take effect:\n%s\n\nReload the interface now?",
            "以下设置已更改，需要重载界面才能生效：\n%s\n\n是否立即重载界面？"),
        table.concat(lines, "\n"))
end

function Reload:ReloadNow()
    local reloaded = false
    if type(C_UI) == "table" and type(C_UI.Reload) == "function" then
        local ok = pcall(C_UI.Reload)
        reloaded = ok and true or false
    end
    if not reloaded and type(ReloadUI) == "function" then
        local ok = pcall(ReloadUI)
        reloaded = ok and true or false
    end
    if not reloaded then
        ns:Print(T("Please type /reload to reload the interface.", "请输入 /reload 重载界面。"))
    end
    return reloaded
end

function Reload:OpenConfirmDialog()
    local isPending = self:Evaluate()
    if not isPending then
        return false
    end
    local UI = ns.UI
    if not UI or type(UI.ShowConfirmDialog) ~= "function" then
        self:ReloadNow()
        return true
    end
    UI:ShowConfirmDialog({
        title = T("Reload Interface", "重载界面"),
        message = self:GetConfirmMessage(),
        confirmText = T("Reload", "重载"),
        cancelText = T("Cancel", "取消"),
        onConfirm = function()
            self:ReloadNow()
        end,
    })
    return true
end

function Reload:UpdateUI()
    if ns.UI and type(ns.UI.UpdateReloadButton) == "function" then
        pcall(ns.UI.UpdateReloadButton, ns.UI)
    end
end
