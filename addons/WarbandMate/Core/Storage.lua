local addonName, ns = ...

local Storage = {}
ns.Storage = Storage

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

local DEFAULTS = {
    schemaVersion = 1,
    settings = {
        debug = false,
        showOnLogin = false,
        windowAlpha = 0.94,
        windowScale = 1,
        showMinimapButton = true,
        minimapAngle = 45,
    },
    modules = {},
    -- Persisted global parameters (client version, expansion/max level, roster summary).
    global = {
        game = {},
        characterSummary = {},
    },
    characters = {},
    weekly = {},
    professions = {},
    profiles = {
        backups = {},
        saved = {},
    },
    errors = {},
    perfLog = {},
    diagnosticsLogVersion = 2,
    prices = {
        schemaVersion = 1,
        items = {},
        updatedAt = 0,
    },
}

function Storage:Init()
    WarbandMateDB = WarbandMateDB or {}
    if type(WarbandMateDB) ~= "table" then
        WarbandMateDB = {}
    end
    local diagnosticsVersion = tonumber(WarbandMateDB.diagnosticsLogVersion) or 0
    MergeDefaults(WarbandMateDB, DEFAULTS)
    if ns.Migrations then
        -- Older saves may still carry showOnLogin = true. Opening the full
        -- window automatically during /reload or login causes a startup
        -- stutter; keep the option available but reset legacy saves once.
        ns.Migrations:Run(WarbandMateDB, "settings.disableLoginWindow", function(db)
            if type(db.settings) == "table" then
                db.settings.showOnLogin = false
            end
        end, { token = 3 })
    end
    if diagnosticsVersion < 2 and ns.Migrations then
        ns.Migrations:Run(WarbandMateDB, "diagnostics.log.v2", function(db)
            -- One-time cleanup of noisy diagnostics entries persisted by older builds.
            db.perfLog = {}
            db.diagnosticsLogVersion = 2
        end, { token = 2, force = true })
    end
    if type(WarbandMateDB.errors) == "table" then
        local kept = {}
        for index = 1, #WarbandMateDB.errors do
            local entry = WarbandMateDB.errors[index]
            local label = type(entry) == "table" and tostring(entry.label or "") or ""
            if label:sub(1, 5) ~= "perf:" then
                kept[#kept + 1] = entry
            end
        end
        WarbandMateDB.errors = kept
    end
    WarbandMateDB.schemaVersion = 1
    ns.db = WarbandMateDB
    ns:GetSettings()
    if ns.ErrorLog and ns.ErrorLog.FlushPending then
        ns.ErrorLog:FlushPending()
    end
end

function Storage:EnsureModuleDB(module)
    local db = ns.db
    if module.addon and module.addon ~= addonName and module.savedVariable then
        local target = _G[module.savedVariable]
        if type(target) ~= "table" then
            target = {}
            _G[module.savedVariable] = target
        end
        target.schemaVersion = target.schemaVersion or 1
        target.settings = target.settings or {}
        target.data = target.data or {}
        module.db = target
    else
        if not db then
            return nil
        end
        if type(db.modules) ~= "table" then
            db.modules = {}
        end
        local slice = db.modules[module.id]
        if type(slice) ~= "table" then
            slice = {}
            db.modules[module.id] = slice
        end
        module.db = db
        module.slice = slice
    end
    return module.db
end

function Storage:GetModuleSettings(module)
    if module.savedVariable and module.addon and module.addon ~= addonName then
        local db = module.db or Storage:EnsureModuleDB(module)
        db.settings = db.settings or {}
        module.settings = db.settings
        return db.settings
    end
    if not module.slice then
        Storage:EnsureModuleDB(module)
    end
    local slice = module.slice or {}
    slice.settings = slice.settings or {}
    module.settings = slice.settings
    return module.settings
end

function Storage:ResetModuleSettings(module)
    local settings = Storage:GetModuleSettings(module)
    settings.enabled = {}
    settings.options = {}
    settings.values = {}
    for _, control in ipairs(module._controls or {}) do
        if control.type ~= "button" and control.type ~= "header" and control.type ~= "info" and control.key then
            settings.values[control.key] = nil
        end
    end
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
            options[option.key] = option.default
        end
    end
    if ns.Reload then
        ns.Reload:Evaluate()
    end
end

function Storage:ExportModuleSettings(module)
    local settings = Storage:GetModuleSettings(module)
    local out = { enabled = {}, options = {}, values = {} }
    for featureID, value in pairs(settings.enabled or {}) do
        out.enabled[featureID] = value and true or false
    end
    for featureID, options in pairs(settings.options or {}) do
        out.options[featureID] = {}
        for key, value in pairs(options) do
            out.options[featureID][key] = value
        end
    end
    for key, value in pairs(settings.values or {}) do
        out.values[key] = value
    end
    return out
end

function Storage:ImportModuleSettings(module, incoming)
    if type(incoming) ~= "table" then
        return false
    end
    local settings = Storage:GetModuleSettings(module)
    settings.enabled = {}
    settings.options = {}
    settings.values = {}
    Storage:ResetModuleSettings(module)
    for featureID, value in pairs(incoming.enabled or {}) do
        if settings.enabled[featureID] ~= nil then
            settings.enabled[featureID] = value and true or false
        end
    end
    for featureID, options in pairs(incoming.options or {}) do
        if type(settings.options[featureID]) == "table" then
            for key, value in pairs(options) do
                if settings.options[featureID][key] ~= nil then
                    settings.options[featureID][key] = value
                end
            end
        end
    end
    for key, value in pairs(incoming.values or {}) do
        settings.values[key] = value
    end
    if ns.Reload then
        ns.Reload:Evaluate()
    end
    return true
end
