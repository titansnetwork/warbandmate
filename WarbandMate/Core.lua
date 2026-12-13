local addonName, ns = ...

ns.name = addonName
ns.version = "1.5.29"
ns.errorCommand = "/wm errors"
ns.API = { version = 2, pluginVersion = 3 }
ns.API.ErrorLog = ns.ErrorLog
ns.API.L = ns.L
ns.API.Data = ns.Data
WarbandMateAPI = ns.API

do
    local getMetadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    if getMetadata then
        ns.version = getMetadata(addonName, "Version") or ns.version
    end
end

ns.modules = {}
ns.moduleOrder = {}
ns.moduleNames = {}
ns.plugins = {}
ns.pluginOrder = {}
ns.Services = {}
ns.pendingPluginTabs = {}
ns.eventHandlers = {}
ns.frame = CreateFrame("Frame")
ns.initialized = false
ns.enabled = false

ns.commands = {}
ns.commandOrder = {}
ns.commandAliases = {}
ns.defaultCommand = "toggle"

local defaults = {
    schemaVersion = 5,
    meta = {
        dataVersion = ns.Data.version,
        exportVersion = ns.Data.exportVersion,
    },
    settings = {
        debug = false,
        showOnLogin = false,
        showStatPanel = true,
        showMinimapButton = true,
        windowAlpha = 0.94,
        windowScale = 1,
        ui = {
            hud = {},
            windows = {},
            toasts = { y = -170, spacing = 6, duration = 3 },
        },
        statPanel = {
            anchor = "PlayerFrame",
            point = "BOTTOMLEFT",
            x = 20,
            y = 220,
        },
        window = {
            point = "CENTER",
            x = 0,
            y = 0,
        },
        minimapAngle = 45,
        characterView = {
            sort = "default",
            faction = "All",
            classID = 0,
            role = "All",
            onlyFavorites = false,
            onlyMax = false,
        },
    },
    chars = {},
    errors = {},
    profiles = {
        backups = {},
        saved = {},
        settings = {
            autoBackup = true,
            autoBackupOnLogin = false,
            maxBackups = 20,
        },
    },
}

ns.defaults = defaults

local function MergeDefaults(dst, src)
    for key, value in pairs(src) do
        if type(value) == "table" then
            if dst[key] == nil then
                dst[key] = {}
                MergeDefaults(dst[key], value)
            elseif type(dst[key]) == "table" then
                MergeDefaults(dst[key], value)
            else
                dst[key] = value
            end
        elseif dst[key] == nil then
            dst[key] = value
        end
    end
end

function ns:Print(message)
    local prefix = string.format("|cff00ff98%s|r: ", self.L.WM_CORE_ADDON_NAME)
    for line in tostring(message or ""):gmatch("[^\n]+") do
        local text = prefix .. line
        if DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage(text)
        else
            print(text)
        end
    end
end

function ns:Debug(message)
    if self.settings and self.settings.debug then
        self:Print("|cff888888" .. tostring(message) .. "|r")
    end
end

function ns:SafeCall(label, func, ...)
    if type(func) ~= "function" then
        return false
    end

    local args = { ... }
    local argCount = select("#", ...)
    local ok, err = xpcall(function()
        return func(unpack(args, 1, argCount))
    end, function(message)
        return tostring(message) .. "\n" .. debugstack(2)
    end)

    if not ok then
        local firstLine = tostring(err):match("^([^\n]*)") or tostring(err)
        self.ErrorLog:Add(label, firstLine, err)
    end
    return ok
end

function ns:RegisterModule(name, module)
    self.modules[name] = module
    self.moduleOrder[#self.moduleOrder + 1] = module
    self.moduleNames[#self.moduleNames + 1] = name
end

function ns:GetModule(name)
    return self.modules[name]
end

-- Registers an optional feature addon (for example WarbandMate_Fishing).
-- See docs/PLUGIN_API.md for the descriptor contract.
function ns:RegisterPlugin(plugin)
    if type(plugin) ~= "table" then
        return false, "invalid plugin"
    end
    local id = plugin.id
    if type(id) ~= "string" or id == "" then
        return false, "plugin id required"
    end
    if self.plugins[id] then
        return false, "plugin already registered: " .. id
    end

    local requiredApi = tonumber(plugin.pluginApi) or 0
    if requiredApi > (self.API.pluginVersion or 0) then
        return false, string.format("plugin %s requires API %d", id, requiredApi)
    end

    local tabs = plugin.tabs or {}
    for _, tab in ipairs(tabs) do
        if type(tab) ~= "table" or type(tab.id) ~= "string" or type(tab.create) ~= "function" then
            return false, "invalid tab in plugin: " .. id
        end
    end

    self.plugins[id] = plugin
    self.pluginOrder[#self.pluginOrder + 1] = plugin

    for _, tab in ipairs(tabs) do
        if tab.subOf then
            -- Hosted as a sub-tab by the parent hub tab; not a top-level tab.
        elseif self.UI then
            self.UI:RegisterTab(tab.id, tab.name or tab.id, tab.create, tab.group)
        else
            self.pendingPluginTabs[#self.pendingPluginTabs + 1] = tab
        end
    end

    if plugin.OnRegister then
        self:SafeCall("plugin:register:" .. id, plugin.OnRegister, plugin)
    end
    if self.enabled and plugin.OnEnable then
        self:SafeCall("plugin:enable:" .. id, plugin.OnEnable, plugin)
    end
    return true
end

function ns:GetPlugin(id)
    return self.plugins[id]
end

function ns:GetPlugins()
    return self.pluginOrder
end

function ns:RegisterEvent(event, callback)
    local handlers = self.eventHandlers[event]
    if not handlers then
        handlers = {}
        self.eventHandlers[event] = handlers
        self.frame:RegisterEvent(event)
    end

    local entry = { event = event, callback = callback }
    handlers[#handlers + 1] = entry
    return entry
end

function ns:UnregisterEvent(entry)
    if not entry then
        return
    end
    local handlers = self.eventHandlers[entry.event]
    if not handlers then
        return
    end
    for index = #handlers, 1, -1 do
        if handlers[index] == entry then
            table.remove(handlers, index)
            break
        end
    end
    if #handlers == 0 then
        self.eventHandlers[entry.event] = nil
        self.frame:UnregisterEvent(entry.event)
    end
end

-- CopyToClipboard is protected (#protected) in current retail: calling it from
-- an addon raises ADDON_ACTION_FORBIDDEN. Instead we show the text in a
-- selectable window so the player can press Ctrl+C themselves.
function ns:CopyText(text)
    if not text or text == "" then
        return false
    end
    if ns.CopyDialog then
        return ns.CopyDialog:Show(text)
    end
    return false
end

local function CopyTableDeep(value)
    if type(value) ~= "table" then
        return value
    end
    local result = {}
    for key, item in pairs(value) do
        result[key] = CopyTableDeep(item)
    end
    return result
end

function ns:InitializeDB()
    WarbandMateDB = WarbandMateDB or {}
    MergeDefaults(WarbandMateDB, defaults)
    if type(WarbandMateDB.chars) ~= "table" then
        WarbandMateDB.chars = {}
    end
    if type(WarbandMateDB.errors) ~= "table" then
        WarbandMateDB.errors = {}
    end
    self.db = WarbandMateDB
    self.settings = WarbandMateDB.settings
    self.chars = WarbandMateDB.chars
    self:MigrateDB()
    self.ErrorLog:FlushPending()
end

function ns:MigrateDB()
    local db = self.db
    local oldVersion = tonumber(db.schemaVersion) or 1

    if oldVersion < 2 then
        db.backup_v1 = {
            at = time(),
            schemaVersion = oldVersion,
            settings = CopyTableDeep(db.settings or {}),
            chars = CopyTableDeep(db.chars or {}),
        }
        db.schemaVersion = 2
    end

    if oldVersion < 3 then
        if type(db.profiles) ~= "table" then
            db.profiles = {}
        end
        if type(db.profiles.backups) ~= "table" then
            db.profiles.backups = {}
        end
        if type(db.profiles.saved) ~= "table" then
            db.profiles.saved = {}
        end
        if type(db.profiles.settings) ~= "table" then
            db.profiles.settings = {}
        end
        if db.profiles.settings.autoBackup == nil then
            db.profiles.settings.autoBackup = true
        end
        if db.profiles.settings.autoBackupOnLogin == nil then
            db.profiles.settings.autoBackupOnLogin = false
        end
        if tonumber(db.profiles.settings.maxBackups) == nil then
            db.profiles.settings.maxBackups = 20
        end
        db.schemaVersion = 3
    end

    if oldVersion < 4 then
        for _, char in pairs(db.chars or {}) do
            if type(char) == "table" and char.favorite == nil then
                char.favorite = false
            end
        end
        db.schemaVersion = 4
    end

    if oldVersion < 5 then
        db.settings = db.settings or {}
        db.schemaVersion = 5
    end

    if type(db.profiles) ~= "table" then
        db.profiles = { backups = {}, saved = {}, settings = {} }
    end
    if type(db.profiles.backups) ~= "table" then
        db.profiles.backups = {}
    end
    if type(db.profiles.saved) ~= "table" then
        db.profiles.saved = {}
    end
    if type(db.profiles.settings) ~= "table" then
        db.profiles.settings = {}
    end

    db.settings = db.settings or {}

    db.meta.addonVersion = self.version
    db.meta.interface = select(4, GetBuildInfo()) or 0
    db.meta.dataVersion = self.Data.version
end

function ns:GetDiagnostics()
    local interface = select(4, GetBuildInfo()) or 0
    local schema = self.db and self.db.schemaVersion or 0
    local characters = self.Roster and self.Roster:GetCharacterCount() or 0
    local errors = self.db and self.db.errors and #self.db.errors or 0
    return string.format(
        "%s %s | Interface %s | Schema %s | Characters %d | Errors %d",
        self.name,
        self.version,
        tostring(interface),
        tostring(schema),
        characters,
        errors
    )
end

function ns:InitializeModules()
    if self.initialized then
        return
    end
    self.initialized = true

    for index, module in ipairs(self.moduleOrder) do
        if module.OnInitialize then
            self:SafeCall("init:" .. tostring(self.moduleNames[index]), module.OnInitialize, module)
        end
    end
end

function ns:EnableModules()
    self.enabled = true

    for index, module in ipairs(self.moduleOrder) do
        if module.OnEnable then
            self:SafeCall("enable:" .. tostring(self.moduleNames[index]), module.OnEnable, module)
        end
    end

    for _, plugin in ipairs(self.pluginOrder) do
        if plugin.OnEnable then
            self:SafeCall("plugin:enable:" .. tostring(plugin.id), plugin.OnEnable, plugin)
        end
    end
end

function ns:DisableModules()
    for _, plugin in ipairs(self.pluginOrder) do
        if plugin.OnDisable then
            self:SafeCall("plugin:disable:" .. tostring(plugin.id), plugin.OnDisable, plugin)
        end
    end

    self.enabled = false

    for index, module in ipairs(self.moduleOrder) do
        if module.OnDisable then
            self:SafeCall("disable:" .. tostring(self.moduleNames[index]), module.OnDisable, module)
        end
    end
end

function ns:FormatMoney(copper)
    copper = math.floor(tonumber(copper) or 0)
    if copper <= 0 then
        return "0"
    end
    if GetMoneyString then
        return GetMoneyString(copper)
    end
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local rest = copper % 100
    return string.format("%d金 %d银 %d铜", gold, silver, rest)
end

function ns:FormatRelativeTime(timestamp)
    if not timestamp or timestamp <= 0 then
        return self.L.WM_SHARED_UNKNOWN
    end
    local diff = math.max(0, time() - timestamp)
    if diff < 60 then
        return self.L.WM_SHARED_JUST_NOW
    elseif diff < 3600 then
        return string.format(self.L.WM_SHARED_MINUTES_AGO, math.floor(diff / 60))
    elseif diff < 86400 then
        return string.format(self.L.WM_SHARED_HOURS_AGO, math.floor(diff / 3600))
    end
    return string.format(self.L.WM_SHARED_DAYS_AGO, math.floor(diff / 86400))
end

function ns:FormatReset(seconds)
    seconds = tonumber(seconds) or 0
    if seconds <= 0 then
        return self.L.WM_SHARED_NONE
    end
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    if days > 0 then
        return string.format("%dd %dh", days, hours)
    elseif hours > 0 then
        return string.format("%dh %dm", hours, minutes)
    end
    return string.format("%dm", minutes)
end

function ns:GetDataVersion()
    return self.db and self.db.meta and self.db.meta.dataVersion or self.Data.version
end

function ns:RegisterCommand(name, spec)
    if self.commands[name] then
        return false, "command already registered: " .. tostring(name)
    end
    spec = spec or {}
    spec.name = name
    spec.usage = spec.usage or name
    spec.help = spec.help or name
    self.commands[name] = spec
    self.commandOrder[#self.commandOrder + 1] = name
    for _, alias in ipairs(spec.aliases or {}) do
        self.commandAliases[alias] = name
    end
    return true
end

function ns:PrintHelp()
    local lines = {}
    for _, name in ipairs(self.commandOrder) do
        local spec = self.commands[name]
        if spec and not spec.hidden then
            lines[#lines + 1] = string.format("%s - %s", spec.usage, spec.help)
        end
    end
    self:Print(table.concat(lines, "\n"))
end

function ns:RunCommand(input)
    local text = strtrim(input or "")
    local command, rest = text:match("^(%S*)%s*(.*)$")
    command = (command or ""):lower()

    if command == "" then
        command = self.defaultCommand
    end

    local resolved = self.commandAliases[command] or command
    local spec = self.commands[resolved]
    if not spec then
        self:PrintHelp()
        return
    end

    if spec.sub then
        local subcommand, subrest = rest:match("^(%S*)%s*(.*)$")
        subcommand = (subcommand or ""):lower()
        local subSpec = spec.sub[subcommand]
        if subSpec then
            if subSpec.run then
                self:SafeCall("cmd:" .. resolved .. ":" .. subcommand, subSpec.run, subrest)
            end
            return
        end
        if subcommand ~= "" and spec.run then
            self:SafeCall("cmd:" .. resolved, spec.run, rest)
            return
        end
        if spec.run and subcommand == "" then
            self:SafeCall("cmd:" .. resolved, spec.run, rest)
            return
        end
        self:PrintHelp()
        return
    end

    if spec.run then
        self:SafeCall("cmd:" .. resolved, spec.run, rest)
    end
end

function ns:HandleSlash(message)
    self:RunCommand(message)
end

ns:RegisterCommand("toggle", {
    usage = "/wm",
    help = ns.L.WM_COMMANDS_TOGGLE,
    run = function()
        if ns.UI then
            ns.UI:Toggle()
        end
    end,
})

ns:RegisterCommand("show", {
    usage = "/wm show",
    help = ns.L.WM_COMMANDS_SHOW,
    run = function()
        if ns.UI then
            ns.UI:Show()
        end
    end,
})

ns:RegisterCommand("hide", {
    usage = "/wm hide",
    help = ns.L.WM_COMMANDS_HIDE,
    run = function()
        if ns.UI then
            ns.UI:Hide()
        end
    end,
})

ns:RegisterCommand("options", {
    usage = "/wm options",
    help = ns.L.WM_COMMANDS_OPTIONS,
    run = function()
        if ns.Options then
            ns.Options:Open()
        end
    end,
})

ns:RegisterCommand("tab", {
    usage = "/wm tab <characters|activities|macros|profile|sync|overview|list|names>",
    help = ns.L.WM_COMMANDS_TAB,
    run = function(rest)
        local id = strtrim(rest or ""):lower()
        if ns.UI and (id == "overview" or id == "list" or id == "names") then
            -- Overview/Names are sub-tabs of the Characters hub now.
            ns.UI:ShowTab("characters")
            if ns.UI.SelectCharactersSubTab then
                ns.UI:SelectCharactersSubTab(id == "list" and "characters" or id)
            end
        elseif ns.UI and (id == "fishing" or id == "cooking" or id == "archaeology") then
            -- Profession companions are sub-tabs of the Professions hub now.
            ns.UI:ShowTab("professions")
            if ns.UI.SelectProfessionSubTab then
                ns.UI:SelectProfessionSubTab(id)
            end
        elseif ns.UI and (id == "profile" or id == "sync" or id == "gold") then
            -- Profiles/Sync/Gold are sub-tabs of the Characters hub now.
            ns.UI:ShowTab("characters")
            if ns.UI.SelectCharactersSubTab then
                ns.UI:SelectCharactersSubTab(id)
            end
        elseif ns.UI and id ~= "" and ns.UI.tabs[id] then
            ns.UI:ShowTab(id)
        else
            ns:PrintHelp()
        end
    end,
})

ns:RegisterCommand("profile", {
    usage = "/wm profile",
    help = ns.L.WM_COMMANDS_PROFILE,
    run = function()
        if ns.API then
            ns.API:OpenCharacterTab("profile")
        end
    end,
})

ns:RegisterCommand("backup", {
    usage = "/wm backup",
    help = ns.L.WM_COMMANDS_BACKUP,
    run = function()
        if not ns.Profile then
            return
        end
        local record, err = ns.Profile:CreateBackup(ns.L.WM_PROFILE_REASON_MANUAL)
        if record then
            ns:Print(ns.L.WM_PROFILE_BACKUP_CREATED)
        else
            ns:Print(tostring(err or ns.L.WM_PROFILE_COMBAT))
        end
    end,
})

ns:RegisterCommand("scan", {
    usage = "/wm scan",
    help = ns.L.WM_COMMANDS_SCAN,
    run = function()
        if ns.Roster then
            ns.Roster:RecordCurrentCharacter("manual")
            ns.Roster:RequestLockoutScan()
        end
        ns:Print(ns.L.WM_ROSTER_MSG_SCAN)
    end,
})

ns:RegisterCommand("export", {
    usage = "/wm export",
    help = ns.L.WM_COMMANDS_EXPORT,
    run = function()
        if ns.API then
            ns.API:OpenCharacterTab("sync")
            if ns.UI.Sync then
                ns.UI.Sync:Generate()
            end
        end
    end,
})

ns:RegisterCommand("import", {
    usage = "/wm import",
    help = ns.L.WM_COMMANDS_IMPORT,
    run = function()
        if ns.API then
            ns.API:OpenCharacterTab("sync")
            if ns.UI.Sync then
                ns.UI.Sync:FocusImport()
            end
        end
    end,
})

ns:RegisterCommand("errors", {
    usage = "/wm errors [show|clear|copy]",
    help = ns.L.WM_COMMANDS_ERRORS,
    aliases = { "diag" },
    sub = {
        show = {
            help = ns.L.WM_COMMANDS_ERRORS_SHOW,
            run = function()
                ns.ErrorLog:ShowWindow()
            end,
        },
        clear = {
            help = ns.L.WM_COMMANDS_ERRORS_CLEAR,
            run = function()
                ns.ErrorLog:Clear()
                ns:Print(ns.L.WM_ERRORS_CLEARED)
            end,
        },
        copy = {
            help = ns.L.WM_COMMANDS_ERRORS_COPY,
            run = function()
                ns.ErrorLog:Copy()
            end,
        },
    },
    run = function()
        ns.ErrorLog:ShowWindow()
    end,
})

ns:RegisterCommand("debug", {
    usage = "/wm debug <on|off|toggle>",
    help = ns.L.WM_COMMANDS_DEBUG,
    sub = {
        on = {
            help = ns.L.WM_COMMANDS_DEBUG_ON,
            run = function()
                ns.settings.debug = true
                ns:Print(ns.L.WM_CORE_MSG_DEBUG_ON)
            end,
        },
        off = {
            help = ns.L.WM_COMMANDS_DEBUG_OFF,
            run = function()
                ns.settings.debug = false
                ns:Print(ns.L.WM_CORE_MSG_DEBUG_OFF)
            end,
        },
        toggle = {
            help = ns.L.WM_COMMANDS_DEBUG_TOGGLE,
            run = function()
                ns.settings.debug = not ns.settings.debug
                ns:Print(ns.settings.debug and ns.L.WM_CORE_MSG_DEBUG_ON or ns.L.WM_CORE_MSG_DEBUG_OFF)
            end,
        },
    },
    run = function()
        ns.settings.debug = not ns.settings.debug
        ns:Print(ns.settings.debug and ns.L.WM_CORE_MSG_DEBUG_ON or ns.L.WM_CORE_MSG_DEBUG_OFF)
    end,
})

ns:RegisterCommand("version", {
    usage = "/wm version",
    help = ns.L.WM_COMMANDS_VERSION,
    run = function()
        ns:Print(ns:GetDiagnostics())
    end,
})

ns:RegisterCommand("help", {
    usage = "/wm help",
    help = ns.L.WM_COMMANDS_HELP,
    run = function()
        ns:PrintHelp()
    end,
})

ns.frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        local loadedName = ...
        if loadedName == addonName then
            ns:InitializeDB()
            ns:InitializeModules()
        end
    elseif event == "PLAYER_LOGIN" then
        ns:EnableModules()
    elseif event == "PLAYER_LOGOUT" then
        ns:DisableModules()
    end

    local handlers = ns.eventHandlers[event]
    if handlers and #handlers > 0 then
        -- Snapshot the list because callbacks may unregister themselves.
        local pending = {}
        for index = 1, #handlers do
            pending[index] = handlers[index]
        end
        for index = 1, #pending do
            local entry = pending[index]
            ns:SafeCall("event:" .. event .. "[" .. index .. "]", entry.callback, event, ...)
        end
    end
end)

ns.frame:RegisterEvent("ADDON_LOADED")
ns.frame:RegisterEvent("PLAYER_LOGIN")
ns.frame:RegisterEvent("PLAYER_LOGOUT")

local function OnBlocked(_, addon, func)
    if addon == addonName then
        ns.ErrorLog:Add("blocked", tostring(func or "?") .. " blocked")
    end
end

ns:RegisterEvent("ADDON_ACTION_BLOCKED", OnBlocked)
ns:RegisterEvent("ADDON_ACTION_FORBIDDEN", OnBlocked)

function ns.API:GetCharacters()
    return ns.Roster and ns.Roster:GetAllCharacters() or {}
end

function ns.API:GetCharacter(key)
    return ns.Roster and ns.Roster:GetCharacter(key) or nil
end

function ns.API:GetCoverage()
    return ns.Coverage and ns.Coverage:Get() or nil
end

function ns.API:Open()
    if ns.UI then
        ns.UI:Show()
    end
end

function ns.API:RegisterTab(id, name, createFn, group)
    if ns.UI then
        ns.UI:RegisterTab(id, name, createFn, group)
    end
end

function ns.API:RegisterCommand(name, spec)
    return ns:RegisterCommand(name, spec)
end

function ns.API:GetUI()
    return ns.UI
end

function ns.API:GetDataHub()
    return ns.DataHub
end

function ns.API:RegisterFeatureModule(module)
    return ns.FeatureModules:RegisterModule(module)
end

function ns.API:CreateFeatureModule(spec)
    return ns.FeatureModules:CreateModule(spec)
end

function ns.API:GetFeatureModules()
    return ns.FeatureModules:GetModules()
end

function ns.API:GetFeatureModule(id)
    return ns.FeatureModules:GetModule(id)
end

function ns.API:IsFeatureEnabled(moduleID, featureID)
    return ns.FeatureModules:IsFeatureEnabled(moduleID, featureID)
end

function ns.API:SetFeatureEnabled(moduleID, featureID, enabled)
    return ns.FeatureModules:SetFeatureEnabled(moduleID, featureID, enabled)
end

function ns.API:GetFeatureOption(moduleID, featureID, key)
    return ns.FeatureModules:GetFeatureOption(moduleID, featureID, key)
end

function ns.API:SetFeatureOption(moduleID, featureID, key, value)
    return ns.FeatureModules:SetFeatureOption(moduleID, featureID, key, value)
end

function ns.API:GetPanels()
    return ns.Panels
end

function ns.API:RegisterSettingsOptions(name, descriptors, ownerId)
    if ns.Options then
        return ns.Options:RegisterOptionsPage(name, descriptors, ownerId)
    end
    return false
end

function ns.API:OpenSettings()
    if ns.Options then
        ns.Options:OpenSettings()
    end
end

-- Open the settings page of one module (the page registered with ownerId).
-- Use this from a module's own "settings" button instead of the root page.
function ns.API:OpenSettingsPage(ownerId)
    if ns.Options then
        return ns.Options:OpenPage(ownerId)
    end
    return false
end

-- The in-window Enhance tab was removed: feature-module switches now live
-- on each module's own ESC settings page. Kept for compatibility; opens the
-- settings root where those pages are listed in group order.
function ns.API:OpenEnhancements()
    if ns.Options then
        ns.Options:OpenSettings()
    end
end

-- Backwards-compatible alias for sub-add-ons written before the rename.
function ns.API:OpenModules()
    return ns.API:OpenEnhancements()
end

function ns.API:CopyText(text)
    return ns:CopyText(text)
end

function ns.API:RegisterService(name, service)
    if type(name) ~= "string" or name == "" or type(service) ~= "table" then
        return false, "invalid service"
    end
    ns.Services[name] = service
    return true
end

function ns.API:GetService(name)
    return ns.Services[name]
end

function ns.API:RegisterEvent(event, callback)
    return ns:RegisterEvent(event, callback)
end

function ns.API:UnregisterEvent(entry)
    return ns:UnregisterEvent(entry)
end

function ns.API:SafeCall(label, func, ...)
    return ns:SafeCall(label, func, ...)
end

function ns.API:GetCurrentCharacter()
    if not ns.Roster then
        return nil
    end
    local key = ns.Roster:GetCurrentKey()
    return key and ns.Roster:GetCharacter(key) or nil
end

function ns.API:RegisterPlugin(plugin)
    return ns:RegisterPlugin(plugin)
end

function ns.API:GetPlugin(id)
    return ns:GetPlugin(id)
end

function ns.API:GetPlugins()
    return ns:GetPlugins()
end

function ns.API:OpenTab(id)
    if ns.UI then
        ns.UI:ShowTab(id)
    end
end

function ns.API:ToggleTab(id)
    if ns.UI then
        return ns.UI:ToggleTab(id)
    end
    return false
end

-- Open the Professions hub on one profession sub-tab (fishing/cooking/...).
function ns.API:OpenProfessionTab(key)
    if ns.UI then
        ns.UI:ShowTab("professions")
        if ns.UI.SelectProfessionSubTab then
            ns.UI:SelectProfessionSubTab(key)
        end
    end
end

-- Open the Characters hub on one sub-tab (overview/characters/names/
-- profile/sync/gold).
function ns.API:OpenCharacterTab(key)
    if ns.UI then
        ns.UI:ShowTab("characters")
        if ns.UI.SelectCharactersSubTab then
            ns.UI:SelectCharactersSubTab(key)
        end
    end
end

function ns.API:ToggleEnhancements()
    ns.API:OpenEnhancements()
    return true
end

function ns.API:RequestRefresh()
    if ns.UI then
        ns.UI:RequestRefresh()
    end
end

function ns.API:Print(message)
    ns:Print(message)
end

function ns.API:Debug(message)
    ns:Debug(message)
end

function ns.API:LogError(pluginID, message)
    if ns.ErrorLog then
        ns.ErrorLog:Add("plugin:" .. tostring(pluginID or "?"), tostring(message or ""), "")
    end
end

function WarbandMate_Toggle()
    if ns.UI then
        ns.UI:Toggle()
    end
end

function WarbandMate_OnAddonCompartmentClick()
    WarbandMate_Toggle()
end

SLASH_WARBANDMATE1 = "/warbandmate"
SLASH_WARBANDMATE2 = "/wm"
SlashCmdList.WARBANDMATE = function(message)
    ns:HandleSlash(message)
end
