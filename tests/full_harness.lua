local function Widget(kind)
    local w = {
        kind = kind or "frame", text = "", scripts = {}, shown = true,
        enabled = true, state = "NORMAL", checked = false, name = "stub",
    }
    function w:SetSize() end
    function w:SetPoint() end
    function w:ClearAllPoints() end
    function w:SetAllPoints() end
    function w:SetWidth() end
    function w:SetHeight() end
    function w:SetJustifyH() end
    function w:SetSpacing() end
    function w:SetText(v) self.text = tostring(v or "") end
    function w:GetText() return self.text end
    function w:SetTextColor() end
    function w:SetColorTexture() end
    function w:SetTexture() end
    function w:SetBackdrop() end
    function w:SetBackdropColor() end
    function w:SetBackdropBorderColor() end
    function w:SetScript(name, fn) self.scripts[name] = fn end
    function w:GetScript(name) return self.scripts[name] end
    function w:Show() self.shown = true end
    function w:Hide() self.shown = false end
    function w:SetShown(v) self.shown = v and true or false end
    function w:IsShown() return self.shown end
    function w:SetEnabled(v) self.enabled = v and true or false end
    function w:SetButtonState(s) self.state = s end
    function w:SetChecked(v) self.checked = v and true or false end
    function w:GetChecked() return self.checked end
    function w:SetCheckedTexture() end
    function w:SetDisabledCheckedTexture() end
    function w:SetNormalTexture() end
    function w:SetPushedTexture() end
    function w:SetHighlightTexture() end
    function w:GetPoint() return "CENTER", nil, nil, 0, 0 end
    function w:StartMoving() end
    function w:StopMovingOrSizing() end
    function w:SetFrameStrata() end
    function w:SetToplevel() end
    function w:Raise() end
    function w:SetClampedToScreen() end
    function w:SetMovable() end
    function w:EnableMouse() end
    function w:RegisterForDrag() end
    function w:RegisterEvent() end
    function w:UnregisterEvent() end
    function w:CreateFontString() return Widget("fontstring") end
    function w:CreateTexture() return Widget("texture") end
    function w:GetName() return self.name end
    function w:GetID() return 1 end
    function w:SetID() end
    function w:GetWidth() return 100 end
    function w:GetHeight() return 20 end
    function w:GetEffectiveScale() return 1 end
    function w:GetFrameLevel() return 1 end
    function w:SetFrameLevel() end
    function w:SetAlpha() end
    function w:SetScale() end
    function w:SetParent() end
    function w:SetMultiLine() end
    function w:SetAutoFocus() end
    function w:SetFontObject() end
    function w:SetTextInsets() end
    function w:ClearFocus() end
    function w:HasFocus() return false end
    function w:SetFocus() end
    function w:SetCursorPosition() end
    function w:SetSelection() end
    function w:SetMaxLetters() end
    function w:SetNumeric() end
    function w:HighlightText() end
    function w:SetScrollChild() end
    function w:GetVerticalScroll() return 0 end
    function w:SetVerticalScroll() end
    function w:GetVerticalScrollRange() return 0 end
    function w:SetHyperlinksEnabled() end
    function w:SetJustifyV() end
    function w:SetWordWrap() end
    function w:SetNonSpaceWrap() end
    function w:SetMaxLines() end
    function w:SetShadowColor() end
    function w:SetShadowOffset() end
    function w:SetTexCoord() end
    function w:SetVertexColor() end
    function w:SetGradient() end
    function w:SetGradientAlpha() end
    function w:SetColorTexture() end
    return w
end

function CreateFrame(kind, name, parent, template) return Widget(kind or "frame") end
UIParent = Widget("frame")
UISpecialFrames = {}
StaticPopupDialogs = {}
YES = "Yes"
NO = "No"
Constants = { MacroConsts = { MAX_ACCOUNT_MACROS = 120, MAX_CHARACTER_MACROS = 18 } }
SlashCmdList = {}
DEFAULT_CHAT_FRAME = nil
C_AddOns = { GetAddOnMetadata = function() return "0.2.0" end }
function GetAddOnMetadata() return "0.2.0" end
function GetLocale() return "zhCN" end
function UnitClass() return "Mage", "MAGE" end
function UnitRace() return "Human", "Human", 1 end
function GetSpecialization() return 1 end
function GetSpecializationInfo() return 63, "Fire" end
function GetMacroIndexByName() return 0 end
function CreateMacro() return 1 end
function EditMacro() return 1 end
function GetBuildInfo() return "12.1.7", "60000", "2026-01-01", 120107 end
function GetMoneyString() return "" end
function UnitStat() return 100, 120 end
function UnitArmor() return 0, 500 end
function GetAverageItemLevel() return 480, 485 end
function GetCritChance() return 12.5 end
function GetHaste() return 8.25 end
function GetMasteryEffect() return 6.5 end
function GetUnitSpeed() return 7 end
function GetVersatilityBonus() return 3.5 end
function time() return 1700000000 end
function date(fmt) return "2026-01-01" end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function CopyToClipboard() end
function GetZoneText() return "Stub" end
function InCombatLockdown() return false end
C_Timer = { After = function() end }
function hooksecurefunc() end
function debugstack() return "stub stack" end
unpack = table.unpack
Settings = nil
InterfaceOptions_AddCategory = nil

ns = {}
function ns:RegisterModule(name, module) self.modules = self.modules or {}; self.modules[name] = module; self.moduleOrder = self.moduleOrder or {}; self.moduleOrder[#self.moduleOrder + 1] = module end
ns.eventHandlers = {}
ns.frame = Widget("frame")
function ns:RegisterEvent(event, cb) self.eventHandlers[event] = self.eventHandlers[event] or {}; self.eventHandlers[event][#self.eventHandlers[event] + 1] = { callback = cb } end
function ns:Debug(msg) print("DEBUG", msg) end
function ns:Print(msg) print("PRINT", msg) end
function ns:CopyText() return true end
function ns:GetDataVersion() return (self.db and self.db.meta and self.db.meta.dataVersion) or "x" end
function ns:SafeCall(label, func, ...)
    if type(func) ~= "function" then return false end
    local args = { ... }
    local argCount = select("#", ...)
    local ok, err = xpcall(function() return func(unpack(args, 1, argCount)) end, function(message) return tostring(message) end)
    if not ok then print("SAFECALL ERROR", label, err); self.ErrorLog:Add(label, err, err) end
    return ok
end
function ns:RegisterCommand() end

local function loadFile(file)
    local chunk = assert(loadfile(file))
    chunk("WarbandMate", ns)
end

local files = {
    "Localization.lua","ErrorLog.lua","Data.lua","Names.lua","Core.lua", "DataHub.lua", "FeatureModules.lua","Roster.lua","Coverage.lua","Sync.lua","Profile.lua","Options.lua","Panels.lua",
    "UI.lua", "CopyDialog.lua", "StatPanel.lua", "Minimap.lua","UI_Overview.lua","UI_Characters.lua","UI_Activities.lua","UI_Names.lua","UI_Profile.lua","UI_Sync.lua",
}
for _, f in ipairs(files) do
    local ok, err = pcall(loadFile, "WarbandMate/" .. f)
    assert(ok, f .. ": " .. tostring(err))
end

ns:InitializeDB()
ns:InitializeModules()

-- Plugin API: registration, tab contribution, lifecycle, duplicate guard.
local pluginEnabled = 0
ns.enabled = true
local okPlugin, pluginErr = WarbandMateAPI:RegisterPlugin({
    id = "test-plugin",
    pluginApi = 1,
    tabs = {
        {
            id = "testtab",
            name = "Test tab",
            create = function(panel)
                panel.refresh = function() end
            end,
        },
    },
    OnEnable = function()
        pluginEnabled = pluginEnabled + 1
    end,
})
assert(okPlugin, tostring(pluginErr))
assert(ns.plugins["test-plugin"], "plugin not stored")
assert(ns.UI.tabs.testtab, "plugin tab not registered")
assert(pluginEnabled == 1, "plugin OnEnable not called")
local duplicateOk = WarbandMateAPI:RegisterPlugin({ id = "test-plugin" })
assert(duplicateOk == false, "duplicate plugin accepted")
local badApiOk = WarbandMateAPI:RegisterPlugin({ id = "bad-api", pluginApi = 999 })
assert(badApiOk == false, "future plugin API accepted")
print("PLUGIN API OK")

-- Feature modules: register, default state, toggle, options, late module.
assert(ns.FeatureModules, "FeatureModules missing")
local moduleEvents = 0
assert(WarbandMateAPI:RegisterFeatureModule({
    id = "test.module",
    name = "Test Module",
    features = {
        {
            id = "test.feature",
            name = "Test Feature",
            default = false,
            options = {
                { key = "flag", type = "boolean", default = true },
            },
        },
    },
    settings = { enabled = {}, options = {} },
    OnFeatureChanged = function(_, featureID, enabled)
        moduleEvents = moduleEvents + 1
    end,
}), "feature module registration failed")
assert(WarbandMateAPI:IsFeatureEnabled("test.module", "test.feature") == false, "module default wrong")
assert(WarbandMateAPI:SetFeatureEnabled("test.module", "test.feature", true), "module feature could not be enabled")
assert(moduleEvents == 1, "module feature callback missing")
assert(WarbandMateAPI:GetFeatureOption("test.module", "test.feature", "flag") == true, "module option default missing")
assert(WarbandMateAPI:SetFeatureOption("test.module", "test.feature", "flag", false), "module option could not be set")
assert(WarbandMateAPI:GetFeatureOption("test.module", "test.feature", "flag") == false, "module option not persisted")
print("FEATURE MODULE OK")
assert(ns.commands.enhance, "enhance command not registered")
assert(ns.commandAliases.modules == "enhance", "modules alias missing")

-- Module sub-addons: Quest, Chat, UI.
local function LoadAddonFiles(name, files)
    local subNs = {}
    for _, file in ipairs(files) do
        local chunk = assert(loadfile(name .. "/" .. file))
        chunk(name, subNs)
    end
    return subNs
end

local function FireAddonLoaded(name)
    local handlers = ns.eventHandlers.ADDON_LOADED
    if not handlers then
        return
    end
    local pending = {}
    for index = 1, #handlers do
        pending[index] = handlers[index]
    end
    for index = 1, #pending do
        ns:SafeCall("event:ADDON_LOADED", pending[index].callback, "ADDON_LOADED", name)
    end
end

for _, addon in ipairs({
    { name = "WarbandMate_UI", files = { "Localization.lua", "Module.lua" } },
    { name = "WarbandMate_Quest", files = { "Localization.lua", "Module.lua" } },
    { name = "WarbandMate_Chat", files = { "Localization.lua", "Module.lua" } },
}) do
    LoadAddonFiles(addon.name, addon.files)
    FireAddonLoaded(addon.name)
end

assert(ns.FeatureModules:GetModule("ui"), "UI module not registered")
assert(ns.FeatureModules:GetModule("quest"), "Quest module not registered")
assert(ns.FeatureModules:GetModule("chat"), "Chat module not registered")
assert(ns.commands.quest, "Quest command not registered")
assert(ns.commands.chat, "Chat command not registered")
assert(ns.commands.ui, "UI command not registered")
assert(WarbandMate_QuestDB and WarbandMate_QuestDB.settings, "Quest DB not initialized")
assert(WarbandMate_ChatDB and WarbandMate_ChatDB.settings, "Chat DB not initialized")
assert(WarbandMate_UIDB and WarbandMate_UIDB.settings, "UI DB not initialized")

-- New QoL feature registration (chat timestamps/whisper, minimap info, quest glow).
assert(WarbandMateAPI:IsFeatureEnabled("chat", "chat.timestamps") == true, "chat timestamps default missing")
assert(WarbandMateAPI:IsFeatureEnabled("chat", "chat.whisper") == true, "whisper alert default missing")
assert(WarbandMateAPI:IsFeatureEnabled("ui", "ui.minimapInfo") == true, "minimap info default missing")
assert(WarbandMateAPI:GetFeatureOption("ui", "ui.minimapInfo", "showCoords") == true, "minimap coords option missing")
assert(WarbandMateAPI:GetFeatureOption("ui", "ui.minimapInfo", "showClock") == true, "minimap clock option missing")
assert(WarbandMateAPI:IsFeatureEnabled("quest", "quest.combatGlow") == true, "quest glow default missing")

assert(WarbandMateAPI:SetFeatureEnabled("quest", "quest.automation", true), "Quest feature not enabled")
assert(ns.eventHandlers.QUEST_DETAIL ~= nil, "Quest events not registered")
assert(WarbandMateAPI:SetFeatureEnabled("quest", "quest.automation", false), "Quest feature not disabled")
assert(ns.eventHandlers.QUEST_DETAIL == nil, "Quest events not unregistered")

assert(WarbandMateAPI:SetFeatureEnabled("quest", "quest.combatGlow", false), "Quest glow not disabled")
assert(WarbandMateAPI:SetFeatureEnabled("ui", "ui.frameMover", true), "Frame mover not enabled")
assert(ns.eventHandlers.PLAYER_ENTERING_WORLD ~= nil, "Frame mover events not registered")
assert(WarbandMateAPI:SetFeatureEnabled("ui", "ui.frameMover", false), "Frame mover not disabled")
assert(ns.eventHandlers.PLAYER_ENTERING_WORLD == nil, "Frame mover events not unregistered")

assert(WarbandMateAPI:SetFeatureEnabled("ui", "ui.skipCinematic", true), "Cinematic feature not enabled")
assert(ns.eventHandlers.CINEMATIC_START ~= nil, "Cinematic events not registered")
assert(WarbandMateAPI:SetFeatureEnabled("ui", "ui.skipCinematic", false), "Cinematic feature not disabled")
assert(ns.eventHandlers.CINEMATIC_START == nil, "Cinematic events not unregistered")

assert(WarbandMateAPI:SetFeatureEnabled("ui", "ui.talkingHead", true), "Talking head feature not enabled")
assert(ns.eventHandlers.TALKINGHEAD_REQUESTED ~= nil, "Talking head events not registered")
assert(WarbandMateAPI:SetFeatureEnabled("ui", "ui.talkingHead", false), "Talking head feature not disabled")
assert(ns.eventHandlers.TALKINGHEAD_REQUESTED == nil, "Talking head events not unregistered")
print("MODULE SUB-ADDONS OK")

-- Macro sub-addon: library tab, command, and editor.
local macrosNs = LoadAddonFiles("WarbandMate_Macros", {
    "Localization.lua", "Core.lua", "Macros.lua", "Editor.lua", "UI.lua", "Host.lua",
})
WarbandMate_MacrosDB = { editor = { point = "CENTER", x = 0, y = 0 } }
macrosNs.db = WarbandMate_MacrosDB
assert(ns.UI.tabs.macros, "macro tab not registered")
assert(ns.commands.macros, "macro command not registered")
assert(macrosNs.MacroEditor, "macro editor missing")
assert(macrosNs.Macros and macrosNs.Macros.entries, "macro library missing")
macrosNs.MacroEditor:Open(macrosNs.Macros.entries[1])
assert(macrosNs.MacroEditor.frame, "macro editor frame missing")
print("MACRO SUB-ADDON OK")

-- DataHub: read-only streams, snapshots, and subscriptions.
assert(ns.DataHub, "DataHub missing")
assert(ns.DataHub:RegisterStream({
    id = "test.stream",
    poll = 0,
    collect = function(ctx)
        ctx:acquireRow({ value = 1 })
    end,
}), "DataHub stream registration failed")
local snapshot = ns.DataHub:GetSnapshot("test.stream", true)
assert(snapshot and snapshot.rows[1] and snapshot.rows[1].value == 1, "DataHub snapshot missing rows")
local published = 0
local token = ns.DataHub:Subscribe("test.stream", function()
    published = published + 1
end)
ns.DataHub:Invalidate("test.stream")
assert(published == 1, "DataHub subscriber was not notified")
assert(ns.DataHub:Unsubscribe(token), "DataHub unsubscribe failed")
assert(WarbandMateAPI:GetDataHub() == ns.DataHub, "DataHub API mismatch")
print("DATAHUB OK")

for i, r in ipairs(ns.ErrorLog:GetStore()) do print("ERR", i, r.label, r.message, r.stack) end
for i = 1, 8 do
    ns.UI:RegisterTab("overflow" .. i, "Tab " .. i, function() end)
end
ns.UI:Show()
assert(ns.UI.tabRows >= 2, "tab bar did not wrap")
ns.UI:ToggleTab("characters")
assert(ns.UI.frame:IsShown(), "toggle tab did not open")
ns.UI:ToggleTab("characters")
assert(not ns.UI.frame:IsShown(), "toggle tab did not close")
ns.UI:Show()
assert(ns.UI.frame, "main frame missing")
print("tabs", table.concat(ns.UI.tabOrder, ","))
for _, id in ipairs(ns.UI.tabOrder) do
    local ok, err = pcall(function() ns.UI:SelectTab(id) end)
    print("tab", id, ok and "OK" or ("FAIL " .. tostring(err)))
end

-- Settings tree: root category plus per-plugin subcategories.
local settingsRoot, settingsSubs, settingsOpened = nil, {}, nil
local settingsAddonCategories = 0
CreateSettingsButtonInitializer = function(name, label, onClick, description)
    return { kind = "button", name = name, label = label, onClick = onClick, description = description }
end
CreateSettingsListSectionHeaderInitializer = function(name)
    return { kind = "header", name = name }
end
MinimalSliderWithSteppersMixin = { Label = { Right = 1 } }
PanelTemplates_TabResize = function() end
PanelTemplates_SelectTab = function() end
PanelTemplates_DeselectTab = function() end
UIDropDownMenu_Initialize = function() end
UIDropDownMenu_AddButton = function() end
UIDropDownMenu_SetWidth = function() end
UIDropDownMenu_SetText = function() end
CloseDropDownMenus = function() end
Settings = {
    RegisterCanvasLayoutCategory = function(frame, name)
        return { ID = 9001, name = name, GetID = function() return 9001 end }
    end,
    RegisterAddOnCategory = function(category)
        settingsAddonCategories = settingsAddonCategories + 1
        if not settingsRoot then
            settingsRoot = category
        end
    end,
    RegisterVerticalLayoutCategory = function(name)
        local category = { ID = 9001, name = name, vertical = true, controls = {} }
        category.GetID = function() return category.ID end
        local layout = {
            AddInitializer = function(_, initializer)
                category.controls[#category.controls + 1] = initializer
            end,
        }
        return category, layout
    end,
    RegisterCanvasLayoutSubcategory = function(parent, frame, name)
        local sub = { ID = 9001 + #settingsSubs + 1, name = name }
        sub.GetID = function() return sub.ID end
        settingsSubs[#settingsSubs + 1] = sub
        return sub
    end,
    RegisterVerticalLayoutSubcategory = function(parent, name)
        local sub = { ID = 9001 + #settingsSubs + 1, name = name, vertical = true, controls = {} }
        sub.GetID = function() return sub.ID end
        local layout = {
            AddInitializer = function(_, initializer)
                sub.controls[#sub.controls + 1] = initializer
            end,
        }
        settingsSubs[#settingsSubs + 1] = sub
        return sub, layout
    end,
    RegisterProxySetting = function(category, variable, varType, name, defaultValue, getValue, setValue)
        return {
            variable = variable,
            varType = varType,
            name = name,
            GetValue = getValue,
            SetValue = setValue,
            GetDefaultValue = function() return defaultValue end,
        }
    end,
    CreateCheckbox = function(category, setting, description)
        category.controls[#category.controls + 1] = { kind = "checkbox", setting = setting, description = description }
        return { AddSearchTags = function() end }
    end,
    CreateSliderOptions = function(minimum, maximum, step)
        return { SetLabelFormatter = function() end }
    end,
    CreateSlider = function(category, setting, options, description)
        category.controls[#category.controls + 1] = { kind = "slider", setting = setting, description = description }
    end,
    OpenToCategory = function(id)
        settingsOpened = id
    end,
}
ns.Options:OnEnable()
ns.Options:CreatePluginPages()
assert(settingsRoot and settingsRoot.name == ns.L.WM_OPTIONS_TITLE, "settings root missing")
assert(settingsAddonCategories == 1, "subcategories must not be registered as addon categories")
assert(#settingsSubs >= 1, "no settings subcategories registered")
local subCount = #settingsSubs
local verticalPages = 0
for _, sub in ipairs(settingsSubs) do
    if sub.vertical then verticalPages = verticalPages + 1 end
end
assert(verticalPages >= 1, "no vertical (official layout) settings pages registered")
for _, sub in ipairs(settingsSubs) do
    if sub.name == "聊天" then
        assert(#sub.controls >= 1, "chat settings page has no official controls")
        assert(sub.controls[1].kind == "checkbox", "chat toggle is not an official checkbox")
    end
end

-- Creating pages twice must not duplicate any subcategory (owner tracking).
ns.Options:CreatePluginPages()
assert(#settingsSubs == subCount, "duplicate settings pages registered")

-- A plugin that registers its own page must not get a generic page on top.
assert(WarbandMateAPI:RegisterPlugin({
    id = "late-plugin",
    pluginApi = 1,
    name = "Late",
    tabs = { { id = "late", name = "Late", create = function() end } },
}), "late plugin registration failed")
assert(WarbandMateAPI:RegisterSettingsOptions("Late", {
    { type = "boolean", variable = "late_test", name = "Late toggle", get = function() return true end, set = function() end },
}, "late-plugin"), "custom page registration failed")
ns.Options:CreatePluginPages()
local latePages = 0
for _, sub in ipairs(settingsSubs) do
    if sub.name == "Late" then latePages = latePages + 1 end
end
assert(latePages == 1, "custom page was duplicated by the generic plugin page")

ns.Options:Open()
assert(settingsOpened == 9001, "settings did not open to root category")
for _, sub in ipairs(settingsSubs) do print("SUBCAT", sub.name) end
print("SETTINGS TREE OK", #settingsSubs)

-- Copy dialog: no protected clipboard call, text lands in a selectable box.
assert(ns:CopyText("copy test") == true, "copy text did not open the dialog")
assert(ns.CopyDialog.frame, "copy dialog frame missing")
assert(ns.CopyDialog.frame.edit.text == "copy test", "copy dialog text mismatch")
-- Character stats panel: toggle, rows and persistence hook.
assert(ns.commands.stats, "stats command missing")
ns.StatPanel:SetShown(true)
assert(ns.StatPanel.panel, "character stats panel not created")
assert(#ns.StatPanel.panel.rows >= 1, "character stats rows missing")
ns.StatPanel:Toggle()
assert(ns.settings.showStatPanel == false, "stats panel did not hide")
ns.StatPanel:Toggle()
assert(ns.settings.showStatPanel == true, "stats panel did not show")
print("STAT PANEL OK")

-- Panel registry: HUD edit mode, window registration and toast stacking.
assert(ns.Panels, "panel registry missing")
assert(ns.Panels.hud.statsPanel, "stats HUD not registered")
assert(ns.commands.edit and ns.commands.panel and ns.commands.resetlayout, "layout commands missing")
ns.Panels:SetEditMode(true)
assert(ns.Panels.editMode == true, "edit mode did not enable")
assert(ns.Panels.banner and ns.Panels.banner:IsShown(), "edit banner not shown")
ns.Panels:SetEditMode(false)
assert(ns.Panels.editMode == false, "edit mode did not disable")
local toastFrame = CreateFrame("Frame")
ns.Panels:ShowToast("testToast", toastFrame, 3)
assert(#ns.Panels.activeToasts == 1, "toast was not stacked")
ns.Panels:HideToast("testToast")
assert(#ns.Panels.activeToasts == 0, "toast was not removed")
print("PANEL REGISTRY OK")

-- /wm errors opens the diagnostics window instead of only printing to chat.
ns:RunCommand("errors")
assert(ns.ErrorLog.window, "error log window not created")
assert(ns.Panels.windows.errorLog, "error log window not registered")
print("ERROR LOG WINDOW OK")

print("COPY DIALOG OK")

print("FULL HARNESS DONE")
