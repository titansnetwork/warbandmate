local addonName, ns = ...

-- Shared services are provided by the WarbandMate host.
if WarbandMateAPI and WarbandMateAPI.ErrorLog then
    ns.ErrorLog = WarbandMateAPI.ErrorLog
end

ns.name = addonName
ns.version = "1.2.10"
ns.errorCommand = "/fm errors"
ns.API = { version = 2 }

do
    local getMetadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    if getMetadata then
        ns.version = getMetadata(addonName, "Version") or ns.version
    end
end

ns.modules = {}
ns.moduleOrder = {}
ns.moduleNames = {}
ns.eventHandlers = {}
ns.frame = CreateFrame("Frame")
ns.initialized = false

ns.commands = {}
ns.commandOrder = {}
ns.commandAliases = {}
ns.commandRedirects = {
    ["end"] = { "session", "end" },
    ["reset"] = { "session", "reset" },
}
ns.defaultCommand = "options"

local defaults = {
    schemaVersion = 2,

    settings = {
        enabled = true,
        doubleClick = false,
        doubleClickWindow = 0.2,
        enhancedSound = false,
        soundScale = 1.0,
        alertSound = false,
        alertFlash = false,
        alertShake = false,
        alertVibrate = false,
        autoSoftTarget = true,
        blockNearbyNPCs = true,
        hideNameplates = false,
        interactRange = 12,
        autoEquipPole = true,
        autoLure = false,
        autoLoot = false,
        lurePriority = { 241145, 241147, 241149, 241151, 277821, 281022 },
        restoreWeapons = true,
        showPanelOnLogin = true,
        transparentHud = true,
        debug = false,
    },
    panel = {
        point = "LEFT",
        x = 20,
        y = 0,
        width = 300,
        height = 350,
    },
    soundSnapshot = nil,
    softTargetSnapshot = nil,
    nameplateSnapshot = nil,
    session = nil,
    history = {},
    errors = {},
}

ns.defaults = defaults

local function MergeDefaults(dst, src)
    for key, value in pairs(src) do
        if type(value) == "table" then
            if dst[key] == nil then
                dst[key] = {}
                MergeDefaults(dst[key], value)
            elseif type(dst[key]) == "table" then
                if key ~= "lurePriority" then
                    MergeDefaults(dst[key], value)
                end
            else
                dst[key] = value
            end
        elseif dst[key] == nil then
            dst[key] = value
        end
    end
end

local function ValidateSettings(settings)
    local validLures = type(settings.lurePriority) == "table"
    if validLures then
        for _, itemID in ipairs(settings.lurePriority) do
            if type(itemID) ~= "number" then
                validLures = false
                break
            end
        end
    end
    if not validLures then
        local lures = {}
        for index, value in ipairs(defaults.settings.lurePriority) do
            lures[index] = value
        end
        settings.lurePriority = lures
    end

    settings.doubleClickWindow = math.min(0.8, math.max(0.1, tonumber(settings.doubleClickWindow) or 0.2))
    settings.soundScale = math.min(1.0, math.max(0.5, tonumber(settings.soundScale) or 1.0))
end

function ns:Print(message)
    local prefix = string.format("|cff00ff98%s|r: ", self.L.WM_FISH_CORE_MSG_PREFIX)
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

function ns:CopyText(text)
    if not text or text == "" then
        return false
    end
    if WarbandMateAPI and WarbandMateAPI.CopyText then
        return WarbandMateAPI:CopyText(text)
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
    WarbandMate_FishingDB = WarbandMate_FishingDB or {}
    MergeDefaults(WarbandMate_FishingDB, defaults)
    if type(WarbandMate_FishingDB.errors) ~= "table" then
        WarbandMate_FishingDB.errors = {}
    end
    ValidateSettings(WarbandMate_FishingDB.settings)
    self.db = WarbandMate_FishingDB
    self.settings = WarbandMate_FishingDB.settings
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
            history = CopyTableDeep(db.history or {}),
        }
        db.schemaVersion = 2
    end

    local interface = select(4, GetBuildInfo()) or 0
    db.meta = db.meta or {}
    db.meta.addonVersion = self.version
    db.meta.interface = interface
end

function ns:GetDiagnostics()
    local interface = select(4, GetBuildInfo()) or 0
    local schema = self.db and self.db.schemaVersion or 0
    local errors = self.db and self.db.errors and #self.db.errors or 0
    local history = self.db and self.db.history and #self.db.history or 0
    local state = self.Fishing and self.Fishing.state or "idle"
    return string.format(
        "%s %s | Interface %s | Schema %s | History %d | Errors %d | State %s",
        self.name,
        self.version,
        tostring(interface),
        tostring(schema),
        history,
        errors,
        tostring(state)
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
    for index, module in ipairs(self.moduleOrder) do
        if module.OnEnable then
            self:SafeCall("enable:" .. tostring(self.moduleNames[index]), module.OnEnable, module)
        end
    end
end

function ns:DisableModules()
    for index, module in ipairs(self.moduleOrder) do
        if module.OnDisable then
            self:SafeCall("disable:" .. tostring(self.moduleNames[index]), module.OnDisable, module)
        end
    end
end

function ns:ResetSettings()
    local fresh = CopyTableDeep(defaults.settings)
    local keys = {}
    for key in pairs(self.settings) do
        keys[#keys + 1] = key
    end
    for _, key in ipairs(keys) do
        self.settings[key] = nil
    end
    for key, value in pairs(fresh) do
        self.settings[key] = value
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

function ns:FormatDuration(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    local secs = seconds % 60
    if hours > 0 then
        return string.format("%d:%02d:%02d", hours, minutes, secs)
    end
    return string.format("%d:%02d", minutes, secs)
end

function ns:RegisterCommand(name, spec)
    spec = spec or {}
    spec.name = name
    spec.usage = spec.usage or name
    spec.help = spec.help or name
    self.commands[name] = spec
    self.commandOrder[#self.commandOrder + 1] = name
    for _, alias in ipairs(spec.aliases or {}) do
        self.commandAliases[alias] = name
    end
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

    local redirect = self.commandRedirects[command]
    if redirect then
        command = redirect[1]
        rest = redirect[2] .. (rest ~= "" and (" " .. rest) or "")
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

ns:RegisterCommand("options", {
    usage = "/fm options",
    help = ns.L.WM_FISH_COMMANDS_OPTIONS,
    run = function()
        if ns.Options then
            ns.Options:Open()
        end
    end,
})

ns:RegisterCommand("panel", {
    usage = "/fm panel",
    help = ns.L.WM_FISH_COMMANDS_PANEL,
    run = function()
        if ns.UI then
            ns.UI:TogglePanel()
        end
    end,
})

ns:RegisterCommand("session", {
    usage = "/fm session <end|reset|status>",
    help = ns.L.WM_FISH_COMMANDS_SESSION,
    sub = {
        ["end"] = {
            help = ns.L.WM_FISH_COMMANDS_SESSION_END,
            run = function()
                if ns.Tracking then
                    ns.Tracking:EndSession()
                end
                ns:Print(ns.L.WM_FISH_TRACKING_SESSION_END)
            end,
        },
        reset = {
            help = ns.L.WM_FISH_COMMANDS_SESSION_RESET,
            run = function()
                if ns.Tracking then
                    ns.Tracking:DiscardSession()
                end
                ns:Print(ns.L.WM_FISH_TRACKING_RESET)
            end,
        },
        status = {
            help = ns.L.WM_FISH_COMMANDS_SESSION_STATUS,
            run = function()
                local state = ns.Fishing and ns.Fishing.state or "idle"
                ns:Print(string.format("state=%s | %s", tostring(state), ns:GetDiagnostics()))
            end,
        },
    },
    run = function()
        ns:PrintHelp()
    end,
})

ns:RegisterCommand("history", {
    usage = "/fm history",
    help = ns.L.WM_FISH_COMMANDS_HISTORY,
    run = function()
        local history = ns.db.history or {}
        if #history == 0 then
            ns:Print(ns.L.WM_FISH_CORE_MSG_NONE)
            return
        end
        for index = 1, math.min(5, #history) do
            local entry = history[index]
            ns:Print(string.format(
                "%s | %s | %s | %s",
                entry.date or "",
                entry.zone or "",
                tostring(entry.catches or 0),
                ns:FormatMoney(entry.value or 0)
            ))
        end
    end,
})

ns:RegisterCommand("debug", {
    usage = "/fm debug <on|off|toggle>",
    help = ns.L.WM_FISH_COMMANDS_DEBUG,
    sub = {
        on = {
            help = ns.L.WM_FISH_COMMANDS_DEBUG_ON,
            run = function()
                ns.settings.debug = true
                ns:Print(ns.L.WM_FISH_CORE_MSG_DEBUG_ON)
            end,
        },
        off = {
            help = ns.L.WM_FISH_COMMANDS_DEBUG_OFF,
            run = function()
                ns.settings.debug = false
                ns:Print(ns.L.WM_FISH_CORE_MSG_DEBUG_OFF)
            end,
        },
        toggle = {
            help = ns.L.WM_FISH_COMMANDS_DEBUG_TOGGLE,
            run = function()
                ns.settings.debug = not ns.settings.debug
                ns:Print(ns.settings.debug and ns.L.WM_FISH_CORE_MSG_DEBUG_ON or ns.L.WM_FISH_CORE_MSG_DEBUG_OFF)
            end,
        },
    },
    run = function()
        ns.settings.debug = not ns.settings.debug
        ns:Print(ns.settings.debug and ns.L.WM_FISH_CORE_MSG_DEBUG_ON or ns.L.WM_FISH_CORE_MSG_DEBUG_OFF)
    end,
})

ns:RegisterCommand("errors", {
    usage = "/fm errors <show|clear|copy>",
    help = ns.L.WM_FISH_COMMANDS_ERRORS,
    sub = {
        show = {
            help = ns.L.WM_FISH_COMMANDS_ERRORS_SHOW,
            run = function()
                ns:Print(ns.ErrorLog:Format())
            end,
        },
        clear = {
            help = ns.L.WM_FISH_COMMANDS_ERRORS_CLEAR,
            run = function()
                ns.ErrorLog:Clear()
                ns:Print(ns.L.WM_FISH_ERRORS_CLEARED)
            end,
        },
        copy = {
            help = ns.L.WM_FISH_COMMANDS_ERRORS_COPY,
            run = function()
                ns.ErrorLog:Copy()
            end,
        },
    },
    run = function()
        ns:Print(ns.ErrorLog:Format())
    end,
})

ns:RegisterCommand("version", {
    usage = "/fm version",
    help = ns.L.WM_FISH_COMMANDS_VERSION,
    run = function()
        ns:Print(ns:GetDiagnostics())
    end,
})

ns:RegisterCommand("help", {
    usage = "/fm help",
    help = ns.L.WM_FISH_COMMANDS_HELP,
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
    else
        local handlers = ns.eventHandlers[event]
        if handlers then
            for index = 1, #handlers do
                local entry = handlers[index]
                ns:SafeCall("event:" .. event .. "[" .. index .. "]", entry.callback, event, ...)
            end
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

function ns.API:GetStats()
    return ns.Tracking and ns.Tracking:GetStats()
end

function ns.API:OpenPanel()
    if ns.UI then
        ns.UI:ShowPanel()
    end
end

function ns.API:OpenOptions()
    if ns.Options then
        ns.Options:Open()
    end
end

function WarbandMate_Fishing_OnKey()
    if ns.Fishing then
        ns.Fishing:OnKeyPress()
    end
end

function WarbandMate_Fishing_OnInteractKey()
    if ns.Fishing then
        ns.Fishing:OnInteractKey()
    end
end

function WarbandMate_Fishing_OnAddonCompartmentClick()
    if ns.UI then
        ns.UI:TogglePanel()
    end
end

SLASH_WARBANDMATE_FISHING1 = "/fishingmate"
SLASH_WARBANDMATE_FISHING2 = "/fm"
SlashCmdList.WARBANDMATE_FISHING = function(message)
    ns:HandleSlash(message)
end
