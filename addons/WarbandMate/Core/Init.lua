local addonName, ns = ...

ns.name = addonName
ns.version = "2.1.0"
if C_AddOns and C_AddOns.GetAddOnMetadata then
    ns.version = C_AddOns.GetAddOnMetadata(addonName, "Version") or ns.version
elseif GetAddOnMetadata then
    ns.version = GetAddOnMetadata(addonName, "Version") or ns.version
end

local function GetLanguage()
    if GetLocale then
        local locale = GetLocale()
        if locale == "zhCN" or locale == "zhTW" then
            return "zhCN"
        end
    end
    return "enUS"
end

ns.Lang = GetLanguage()
ns.isZh = ns.Lang == "zhCN"

-- Localization helper used by built-in modules: ns.T("English", "中文").
function ns.T(en, zh)
    if ns.isZh then
        return zh
    end
    return en
end

-- Lua 5.1/5.4 compatibility helpers -----------------------------------------
local unpack = table.unpack or unpack
ns.unpack = unpack

local function CaptureStack()
    if debugstack then
        local ok, value = pcall(debugstack, 3, 12)
        if ok and type(value) == "string" then
            return value
        end
    end
    if debug and debug.traceback then
        return debug.traceback("", 3)
    end
    return ""
end
ns.CaptureStack = CaptureStack

local function DeepCopy(value, seen)
    if type(value) ~= "table" then
        return value
    end
    seen = seen or {}
    if seen[value] then
        return seen[value]
    end
    local copy = {}
    seen[value] = copy
    for key, item in pairs(value) do
        copy[DeepCopy(key, seen)] = DeepCopy(item, seen)
    end
    return copy
end
ns.CopyTable = DeepCopy

function ns:GetSettings()
    local db = self.db
    if db and db.settings then
        return db.settings
    end
    return {}
end

function ns:Print(message)
    local lines = tostring(message or ""):gmatch("[^\r\n]+")
    for line in lines do
        local text = "|cff00ff98WarbandMate|r: " .. line
        if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
            DEFAULT_CHAT_FRAME:AddMessage(text)
        elseif print then
            print(text)
        end
    end
end

function ns:Debug(message)
    local db = self.db
    if db and db.settings and db.settings.debug then
        self:Print("|cff888888" .. tostring(message) .. "|r")
    end
end

function ns:LogError(label, message, stack)
    if self.ErrorLog and self.ErrorLog.Add then
        self.ErrorLog:Add(tostring(label or "core"), tostring(message or ""), stack or "")
    end
end

function ns:SafeCall(label, func, ...)
    if type(func) ~= "function" then
        return false, "not a function"
    end
    local args = { ... }
    local count = select("#", ...)
    local ok, err = xpcall(function()
        return func(unpack(args, 1, count))
    end, function(message)
        return tostring(message) .. "\n" .. CaptureStack()
    end)
    if not ok then
        local first = tostring(err):match("^([^\n]*)") or tostring(err)
        self:LogError(label, first, err)
        return false, err
    end
    return true, err
end

-- Character key helpers ------------------------------------------------------
local function CurrentRealm()
    if GetNormalizedRealmName then
        local normalized = GetNormalizedRealmName()
        if type(normalized) == "string" and normalized ~= "" then
            return normalized
        end
    end
    return (GetRealmName and GetRealmName()) or ""
end

function ns:RealmNormalized(realm)
    if type(realm) ~= "string" then
        return CurrentRealm()
    end
    realm = realm:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", "")
    if realm == "" then
        return CurrentRealm()
    end
    return realm
end

function ns:CharacterKey(name, realm)
    return tostring(name or "") .. "-" .. self:RealmNormalized(realm)
end

function ns:CurrentCharacterKey()
    if not UnitFullName then
        return nil
    end
    local name, realm = UnitFullName("player")
    if not name then
        return nil
    end
    return self:CharacterKey(name, realm)
end

-- Global plugin API (v1) -----------------------------------------------------
local API = {}
ns.API = API
_G.WarbandMateAPI = API
API.apiVersion = 1

function API:DefineModule(manifest)
    return ns.Registry and ns.Registry:DefineModule(manifest)
end

function API:GetModule(id)
    return ns.Registry and ns.Registry:GetModule(id)
end

function API:GetModules()
    return ns.Registry and ns.Registry:GetModules() or {}
end

function API:RegisterService(name, version, service)
    return ns.Services and ns.Services:Register(name, version, service)
end

function API:GetService(name)
    return ns.Services and ns.Services:Get(name)
end

function API:RegisterCommand(name, spec)
    return ns.Runtime and ns.Runtime:RegisterCommand(name, spec)
end

function API:RegisterEvent(event, callback)
    return ns.Runtime and ns.Runtime:RegisterEvent(event, callback)
end

function API:UnregisterEvent(token)
    return ns.Runtime and ns.Runtime:UnregisterEvent(token)
end

function API:SafeCall(label, func, ...)
    return ns:SafeCall(label, func, ...)
end

function API:Print(message)
    ns:Print(message)
end

function API:Debug(message)
    ns:Debug(message)
end

function API:LogError(pluginID, message)
    ns:LogError("plugin:" .. tostring(pluginID or "?"), message)
end

function API:CopyText(text)
    if ns.UI and ns.UI.ShowCopyDialog then
        return ns.UI:ShowCopyDialog(text)
    end
    return false
end

function API:GetUI()
    return ns.UI
end

function API:OpenTab(id)
    if ns.UI then
        ns.UI:OpenTab(id)
    end
end

function API:OpenSettings(moduleId)
    if ns.UI then
        return ns.UI:OpenSettings(moduleId)
    end
    return false
end

function API:OpenSetting(controlId)
    if ns.UI then
        return ns.UI:OpenSetting(controlId)
    end
    return false
end

function API:SetFeatureEnabled(moduleId, featureId, enabled)
    if ns.Lifecycle and type(ns.Lifecycle.SetFeatureEnabled) == "function" then
        return ns.Lifecycle:SetFeatureEnabled(moduleId, featureId, enabled and true or false)
    end
    return false
end

function API:RequestRefresh()
    if ns.UI then
        ns.UI:RequestRefresh()
    end
end

function API:GetCurrentCharacterKey()
    return ns:CurrentCharacterKey()
end

function API:GetCharacterKey(name, realm)
    return ns:CharacterKey(name, realm)
end

function API:GetCharacters()
    if ns.Roster and ns.Roster.GetAllCharacters then
        return ns.Roster:GetAllCharacters()
    end
    return ns.db and ns.db.characters or {}
end

function API:GetCurrentCharacter()
    local key = ns:CurrentCharacterKey()
    if not key then
        return nil
    end
    return ns.db and ns.db.characters and ns.db.characters[key] or nil
end

-- Single host event frame -----------------------------------------------------
local pendingLoginShow = false

local function ShowPendingLoginWindow()
    if not pendingLoginShow then
        return
    end
    pendingLoginShow = false
    if ns.db and ns.db.settings and ns.db.settings.showOnLogin and ns.UI
        and not (ns.UI.frame and ns.UI.frame:IsShown()) then
        ns.UI:Show()
    end
end

local function SchedulePendingLoginWindow(delay)
    if not pendingLoginShow then
        return
    end
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(tonumber(delay) or 1.0, ShowPendingLoginWindow)
    else
        ShowPendingLoginWindow()
    end
end

ns.frame = CreateFrame("Frame", "WarbandMateEventFrame")
ns.frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        local offending = ...
        if offending == addonName or (type(offending) == "string" and offending:find("WarbandMate", 1, true)) then
            local func = select(2, ...)
            ns:LogError("blocked", tostring(func or event) .. " blocked", CaptureStack())
        end
        return
    end

    if event == "ADDON_LOADED" then
        local loaded = ...
        if loaded == addonName then
            if ns.Storage then
                ns.Storage:Init()
            end
            if ns.Registry and ns.Registry.Finalize then
                ns.Registry:Finalize()
            end
            if ns.GameInfo then
                ns.GameInfo:Refresh("ADDON_LOADED")
            end
        elseif ns.Registry and ns.Registry.OnAddonLoaded then
            ns.Registry:OnAddonLoaded(loaded)
        end
    elseif event == "PLAYER_LOGIN" then
        if ns.GameInfo then
            ns.GameInfo:RefreshConstants("PLAYER_LOGIN")
        end
        if ns.Lifecycle then
            ns.Lifecycle:EnableAll()
        end
        if ns.GameInfo then
            ns.GameInfo:RefreshCharacterSummary("PLAYER_LOGIN")
        end
        if ns.SuiteSetup then
            ns.SuiteSetup:ApplyWindowStyle()
            ns.SuiteSetup:RefreshVisibility()
        end
        if ns.Reload then
            ns.Reload:CaptureBaseline()
        end
        pendingLoginShow = ns.db and ns.db.settings
            and ns.db.settings.showOnLogin == true and ns.UI ~= nil
        -- Never build/show the main window inside the PLAYER_LOGIN event itself;
        -- wait for PLAYER_ENTERING_WORLD and defer so the loading screen and the
        -- initial world frame stay responsive. The fallback covers clients or
        -- reload orders where PLAYER_ENTERING_WORLD does not arrive after login.
        if pendingLoginShow and type(C_Timer) == "table"
            and type(C_Timer.After) == "function" then
            C_Timer.After(4.0, function()
                if pendingLoginShow then
                    SchedulePendingLoginWindow(1.0)
                end
            end)
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        SchedulePendingLoginWindow(1.0)
    elseif event == "PLAYER_LOGOUT" then
        if ns.Lifecycle then
            ns.Lifecycle:DisableAll()
        end
    end

    if ns.Runtime and ns.Runtime.DispatchEvent then
        ns.Runtime:DispatchEvent(event, ...)
    end
end)
ns.frame:RegisterEvent("ADDON_LOADED")
ns.frame:RegisterEvent("PLAYER_LOGIN")
ns.frame:RegisterEvent("PLAYER_ENTERING_WORLD")
ns.frame:RegisterEvent("PLAYER_LOGOUT")

-- Slash command entry ---------------------------------------------------------
SLASH_WARBANDMATE1 = "/warbandmate"
SLASH_WARBANDMATE2 = "/wbm"
SlashCmdList.WARBANDMATE = function(message)
    if ns.Runtime and ns.Runtime.HandleSlash then
        ns.Runtime:HandleSlash(message)
    end
end

ns.frame:RegisterEvent("ADDON_ACTION_BLOCKED")
ns.frame:RegisterEvent("ADDON_ACTION_FORBIDDEN")
