-- tests/v2/run.lua
-- Headless test runner for the WarbandMate v2 rewrite.
-- Usage (from repository root): lua tests/v2/run.lua

local function Trim(text)
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local source = debug.getinfo(1, "S").source
if source:sub(1, 1) == "@" then
    source = source:sub(2)
end
source = source:gsub("\\", "/")
local ROOT = source:match("^(.-)tests/v2/run%.lua$") or ""
if ROOT == "" and not source:find("tests/v2/run.lua", 1, true) then
    ROOT = "./"
end
if ROOT ~= "" and ROOT:sub(-1) ~= "/" then
    ROOT = ROOT .. "/"
end

local function RepoPath(relative)
    return ROOT .. relative
end

local function FileExists(path)
    local handle = io.open(path, "r")
    if handle then
        handle:close()
        return true
    end
    return false
end

local stub = dofile(RepoPath("tests/v2/stub.lua"))

local HOST_TOC = RepoPath("addons/WarbandMate/WarbandMate.toc")
local COMPANIONS = {
    { dir = "WarbandMate_Inventory", id = "inventory" },
    { dir = "WarbandMate_Fishing", id = "fishing" },
    { dir = "WarbandMate_Cooking", id = "cooking" },
    { dir = "WarbandMate_Archaeology", id = "archaeology" },
    { dir = "WarbandMate_Leveling", id = "leveling" },
    { dir = "WarbandMate_Macros", id = "macros" },
    { dir = "WarbandMate_Teleport", id = "teleport" },
    { dir = "WarbandMate_Waypoint", id = "waypoint" },
}

local loadedCompanions = {}
local hostNS = nil

local function LoadEverything()
    _G.__TEST_LOCALE = "zhCN"
    assert(FileExists(HOST_TOC), "missing host TOC: " .. HOST_TOC)
    hostNS = stub.LoadTOC(HOST_TOC)
    assert(type(hostNS) == "table", "host LoadTOC returned no namespace")

    for _, entry in ipairs(COMPANIONS) do
        local toc = RepoPath("addons/" .. entry.dir .. "/" .. entry.dir .. ".toc")
        if FileExists(toc) then
            stub.LoadTOC(toc)
            loadedCompanions[#loadedCompanions + 1] = entry
        end
    end

    stub.FireEvent("PLAYER_LOGIN")
    stub.FlushTimers()
    return hostNS
end

local loadOk, loadErr = xpcall(LoadEverything, debug.traceback)
if not loadOk then
    print("FAIL load addons")
    print(loadErr)
    io.stdout:flush()
    os.exit(1)
end

local passed = 0
local failures = {}

local function check(condition, message)
    if not condition then
        error(message or "assertion failed", 2)
    end
end

local function checkEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s (expected %s, got %s)", message or "values differ",
            tostring(expected), tostring(actual)), 2)
    end
end

local function test(name, fn)
    local ok, err = xpcall(fn, debug.traceback)
    if ok then
        passed = passed + 1
        print("PASS " .. name)
    else
        failures[#failures + 1] = { name = name, err = err }
        print("FAIL " .. name)
        print("     " .. tostring(err):gsub("\n", "\n     "))
    end
end

local function hostFileExists(relative)
    return FileExists(RepoPath("addons/WarbandMate/" .. relative))
end

local function hostFileBytes(relative)
    local handle = io.open(RepoPath("addons/WarbandMate/" .. relative), "rb")
    if not handle then
        return nil
    end
    local data = handle:read("*a")
    handle:close()
    return data
end

-- Tests -----------------------------------------------------------------------

test("host core initialized and registry finalized", function()
    local ns = hostNS
    checkEqual(ns.name, "WarbandMate", "host addon name")
    checkEqual(ns.version, "2.0.0", "host version")
    check(type(_G.WarbandMateAPI) == "table", "WarbandMateAPI global missing")
    check(ns.API == _G.WarbandMateAPI, "ns.API should equal WarbandMateAPI")
    check(ns.Registry and ns.Registry.finalized == true, "registry was not finalized on ADDON_LOADED")
    check(ns.Lifecycle and ns.Lifecycle.active == true, "lifecycle did not enable on PLAYER_LOGIN")
    check(type(ns.db) == "table", "ns.db missing after storage init")
    checkEqual(tonumber(ns.db.schemaVersion), 1, "db schemaVersion")
    check(type(ns.db.settings) == "table", "db.settings missing")
    check(type(ns.db.errors) == "table", "db.errors missing")
    check(type(ns.db.modules) == "table", "db.modules missing")
    check(type(ns.Storage) == "table", "ns.Storage missing")
    check(type(ns.ErrorLog) == "table", "ns.ErrorLog missing")

    local key = ns:CharacterKey("Foo", " Test Realm ")
    checkEqual(key, "Foo-TestRealm", "character key normalization")
    checkEqual(ns:CurrentCharacterKey(), "Testchar-TestRealm", "current character key")
    checkEqual(_G.WarbandMateAPI:GetCharacterKey("Bar", "TestRealm"), "Bar-TestRealm", "API character key")
    checkEqual(ns.T("Hello", "你好"), ns.isZh and "你好" or "Hello", "locale helper")
    check(type(ns:GetSettings()) == "table", "GetSettings should return table")
end)

test("global game constants and character summary", function()
    local ns = hostNS
    local info = ns.GameInfo
    check(type(info) == "table", "GameInfo service missing")
    local constants = info:GetConstants()
    checkEqual(constants.addonVersion, "2.0.0", "persisted addon version")
    checkEqual(constants.clientVersion, "12.1.7", "persisted client patch version")
    checkEqual(constants.interfaceVersion, 120107, "persisted interface version")
    checkEqual(constants.projectID, 1, "persisted project id")
    checkEqual(constants.project, "mainline", "persisted project name")
    checkEqual(constants.expansionLevel, 11, "persisted expansion level")
    checkEqual(constants.maxLevel, 90, "persisted max level")
    check(type(ns.db.global) == "table" and type(ns.db.global.game) == "table",
        "global game constants not stored in saved variables")
    checkEqual(ns.db.global.game.maxLevel, 90, "db.global.game max level")
    checkEqual(_G.WarbandMateAPI:GetMaxPlayerLevel(), 90, "API max level")
    checkEqual(_G.WarbandMateAPI:GetGameInfo().interfaceVersion, 120107, "API game info")
    checkEqual(_G.WarbandMateAPI:IsMaxLevel(90), true, "max level predicate true")
    checkEqual(_G.WarbandMateAPI:IsMaxLevel(89), false, "max level predicate false")
    local gameService = ns.Services:Get("game")
    check(type(gameService) == "table" and gameService.GetMaxLevel() == 90,
        "versioned game service missing")

    local oldCharacters = ns.db.characters
    ns.db.characters = {
        A = { level = 90 },
        B = { level = 75 },
        C = { level = 90 },
        ignored = "not-a-character",
    }
    info:RefreshCharacterSummary("test")
    local summary = ns.db.global.characterSummary
    checkEqual(summary.totalCharacters, 3, "summary total characters")
    checkEqual(summary.maxLevelCount, 2, "summary max-level character count")
    checkEqual(summary.maxLevel, 90, "summary max level")
    checkEqual(summary.currentLevel, 80, "summary current level")
    checkEqual(summary.currentAtMaxLevel, false, "summary current max flag")
    checkEqual(_G.WarbandMateAPI:GetCharacterSummary().maxLevelCount, 2, "API character summary")

    local oldPlayerCap = _G.GetMaxPlayerLevel
    local oldExpansionCap = _G.GetMaxLevelForPlayerExpansion
    _G.GetMaxPlayerLevel = function() return 100 end
    _G.GetMaxLevelForPlayerExpansion = function() return 100 end
    info:RefreshConstants("test_cap")
    checkEqual(ns.db.global.game.maxLevel, 100, "max level should refresh dynamically")
    checkEqual(_G.WarbandMateAPI:IsMaxLevel(90), false, "old cap below new max")
    _G.GetMaxPlayerLevel = oldPlayerCap
    _G.GetMaxLevelForPlayerExpansion = oldExpansionCap
    ns.db.characters = oldCharacters
    info:Refresh("test_restore")
end)

test("expected host and companion modules are registered", function()
    local registry = hostNS.Registry
    check(#registry:GetModules() > 0, "no modules registered")

    local expectedByFile = {
        ["Modules/About.lua"] = { "about" },
        ["Modules/SuiteSettings.lua"] = { "suitesettings" },
        ["Modules/Tooltip.lua"] = { "tooltip" },
        ["Modules/CharacterData.lua"] = { "overview", "matrix", "characters", "names", "weekly", "gold" },
        ["Modules/Profiles.lua"] = { "profiles" },
        ["Modules/Loot.lua"] = { "loot" },
        ["Modules/Vendor.lua"] = { "vendor" },
        ["Modules/Ledger.lua"] = { "ledger" },
        ["Modules/Chat.lua"] = { "chat" },
        ["Modules/Quest.lua"] = { "quest" },
        ["Modules/AutoInteraction.lua"] = { "autointeraction" },
        ["Modules/StatsPanel.lua"] = { "statspanel" },
        ["Modules/InterfaceConfig.lua"] = {
            "actionbars", "unitframes", "resourcebars", "nameplates",
            "gearlv", "cameradisplay", "uielements",
        },
        ["Modules/Professions.lua"] = {
            "blacksmithing", "engineering", "alchemy", "enchanting", "herbalism",
            "mining", "leatherworking", "tailoring", "jewelcrafting", "inscription", "skinning",
        },
    }
    for file, ids in pairs(expectedByFile) do
        if hostFileExists(file) then
            for _, id in ipairs(ids) do
                check(registry:GetModule(id) ~= nil, string.format("%s exists but module '%s' is not registered", file, id))
            end
        end
    end

    for _, entry in ipairs(loadedCompanions) do
        check(registry:GetModule(entry.id) ~= nil,
            string.format("companion %s loaded but module '%s' is not registered", entry.dir, entry.id))
    end

    -- Registered commands: host commands plus one command per module id.
    local runtime = hostNS.Runtime
    for _, name in ipairs({ "toggle", "show", "hide", "settings", "search", "errors", "version", "help", "debug" }) do
        check(runtime.commands[name] ~= nil, "missing host command: " .. name)
    end
    for _, module in ipairs(registry:GetModules()) do
        check(runtime.commands[module.id] ~= nil, "missing module command: " .. module.id)
    end
end)

test("module manifests have valid shape", function()
    local allowedCategories = {}
    for _, category in ipairs(hostNS.CATEGORY_ORDER) do
        allowedCategories[category] = true
    end
    local allowedControlTypes = {
        header = true, info = true, feature = true, option = true,
        boolean = true, slider = true, select = true, input = true, button = true,
    }

    local registry = hostNS.Registry
    local seenModuleIDs = {}
    for _, module in ipairs(registry:GetModules()) do
        local label = "module " .. tostring(module.id)
        check(type(module.id) == "string" and module.id ~= "", "module id missing")
        check(not seenModuleIDs[module.id], "duplicate module id: " .. module.id)
        seenModuleIDs[module.id] = true
        checkEqual(registry:GetModule(module.id), module, label .. " lookup mismatch")
        check(allowedCategories[module.category], label .. " has invalid category: " .. tostring(module.category))
        check(type(module.title) == "string" and Trim(module.title) ~= "", label .. " missing title")
        check(type(module.description) == "string" and Trim(module.description) ~= "", label .. " missing description")

        if module.configOnly then
            check(#(module.views or {}) == 0, label .. " configOnly module must not define views")
            check(module.hasSettings == true, label .. " configOnly module must have settings")
        else
            check(#(module.views or {}) > 0, label .. " must have views or be configOnly")
        end

        local viewIDs = {}
        for index, view in ipairs(module.views or {}) do
            local vlabel = string.format("%s view #%d", label, index)
            check(type(view) == "table", vlabel .. " is not a table")
            check(type(view.id) == "string" and view.id ~= "", vlabel .. " missing id")
            check(not viewIDs[view.id], vlabel .. " duplicate view id " .. view.id)
            viewIDs[view.id] = true
            check(type(view.title) == "string" and Trim(view.title) ~= "", vlabel .. " missing title")
            check(type(view.create) == "function", vlabel .. " missing create function")
            check(view.refresh == nil or type(view.refresh) == "function", vlabel .. " refresh must be a function")
        end

        local featureIDs = {}
        for _, feature in ipairs(module.features or {}) do
            local flabel = label .. " feature " .. tostring(feature.id)
            check(type(feature.id) == "string" and feature.id ~= "", label .. " feature missing id")
            check(not featureIDs[feature.id], label .. " duplicate feature id " .. feature.id)
            featureIDs[feature.id] = true
            check(type(feature.name) == "string" and Trim(feature.name) ~= "", flabel .. " missing name")
            check(type(feature.description) == "string" and Trim(feature.description) ~= "", flabel .. " missing description")
            check(feature.activate == nil or type(feature.activate) == "function", flabel .. " activate must be a function")
            check(feature.deactivate == nil or type(feature.deactivate) == "function", flabel .. " deactivate must be a function")
            local optionKeys = {}
            for _, option in ipairs(feature.options or {}) do
                local olabel = flabel .. " option " .. tostring(option.key)
                check(type(option.key) == "string" and option.key ~= "", flabel .. " option missing key")
                check(not optionKeys[option.key], flabel .. " duplicate option key " .. option.key)
                optionKeys[option.key] = true
                check(type(option.name) == "string" and Trim(option.name) ~= "", olabel .. " missing name")
                check(type(option.description) == "string" and Trim(option.description) ~= "", olabel .. " missing description")
            end
        end

        local controls = module._controls or registry:BuildControls(module)
        check(type(controls) == "table", label .. " controls not built")
        local controlKeys = {}
        for index, control in ipairs(controls) do
            local clabel = string.format("%s control #%d (%s)", label, index, tostring(control.type))
            check(allowedControlTypes[control.type], clabel .. " invalid type")
            if control.type == "header" then
                check(type(control.name) == "string" and Trim(control.name) ~= "", clabel .. " missing name")
            elseif control.type == "info" then
                local text = control.description or control.name or ""
                check(type(text) == "string" and Trim(text) ~= "", clabel .. " missing info text")
            else
                check(type(control.name) == "string" and Trim(control.name) ~= "", clabel .. " missing name")
                check(type(control.description) == "string" and Trim(control.description) ~= "",
                    clabel .. " missing description")
                if control.key then
                    check(not controlKeys[control.key], clabel .. " duplicate control key " .. tostring(control.key))
                    controlKeys[control.key] = true
                end
            end
        end
    end
end)

test("settings navigation groups similar modules by official categories", function()
    local registry = hostNS.Registry
    local interfaceGroups = registry:GetCategoryGroups("interface")
    checkEqual(#interfaceGroups, 6, "interface should use six simplified category groups")
    local expectedInterface = {
        { key = "tooltip", label = "提示信息", modules = { "tooltip" } },
        { key = "actionbars", label = "动作条", modules = { "actionbars" } },
        { key = "units", label = "单位与姓名板", modules = { "unitframes", "resourcebars", "nameplates", "statspanel" } },
        { key = "gear", label = "背包与物品", modules = { "inventory", "gearlv" } },
        { key = "maps", label = "地图", modules = { "minimap", "worldmap" } },
        { key = "visuals", label = "画面与界面", modules = { "cameradisplay", "uielements", "windowmove" } },
    }
    for index, expected in ipairs(expectedInterface) do
        local group = interfaceGroups[index]
        check(group ~= nil, "missing interface group #" .. index)
        checkEqual(group.key, expected.key, "interface group key #" .. index)
        checkEqual(group.label, expected.label, "interface group label #" .. index)
        checkEqual(group.defined, true, "interface group should be defined: " .. expected.key)
        checkEqual(#group.modules, #expected.modules, "interface group module count: " .. expected.key)
        for moduleIndex, moduleId in ipairs(expected.modules) do
            checkEqual(group.modules[moduleIndex].id, moduleId,
                "interface group module order: " .. expected.key .. " #" .. moduleIndex)
        end
    end

    local gameplayGroups = registry:GetCategoryGroups("gameplay")
    checkEqual(#gameplayGroups, 3, "gameplay should use three simplified category groups")
    local expectedGameplay = {
        { key = "lootvendor", label = "拾取与商人", modules = { "loot", "vendor" } },
        { key = "autointeraction", label = "自动交互", modules = { "autointeraction" } },
        { key = "navigation", label = "导航", modules = { "teleport", "waypoint" } },
    }
    for index, expected in ipairs(expectedGameplay) do
        local group = gameplayGroups[index]
        check(group ~= nil, "missing gameplay group #" .. index)
        checkEqual(group.key, expected.key, "gameplay group key #" .. index)
        checkEqual(group.label, expected.label, "gameplay group label #" .. index)
        checkEqual(group.defined, true, "gameplay group should be defined: " .. expected.key)
        checkEqual(#group.modules, #expected.modules, "gameplay group module count: " .. expected.key)
        for moduleIndex, moduleId in ipairs(expected.modules) do
            checkEqual(group.modules[moduleIndex].id, moduleId,
                "gameplay group module order: " .. expected.key .. " #" .. moduleIndex)
        end
    end
    local minimapGroup = registry:GetModuleGroup(registry:GetModule("minimap"))
    check(minimapGroup ~= nil and minimapGroup.key == "maps" and minimapGroup.defined == true,
        "minimap should resolve to the maps group")
    checkEqual(registry:GetModuleGroup(registry:GetModule("waypoint")).key, "navigation",
        "waypoint should resolve to the navigation group")
end)

test("registry search returns page entries for Chinese and English queries", function()
    local registry = hostNS.Registry
    local zhResults = registry:Search("提示")
    check(#zhResults > 0, "search '提示' returned no results")
    local zhPage = false
    for _, entry in ipairs(zhResults) do
        if entry.kind == "page" then
            zhPage = true
            break
        end
    end
    check(zhPage, "search '提示' returned no page entries")

    local enResults = registry:Search("tooltip")
    check(#enResults > 0, "search 'tooltip' returned no results")
    local enTooltipPage = false
    for _, entry in ipairs(enResults) do
        if entry.kind == "page" and entry.moduleId == "tooltip" then
            enTooltipPage = true
            break
        end
    end
    check(enTooltipPage, "search 'tooltip' did not return the tooltip page")
end)

test("settings renderer builds a config module without error", function()
    local registry = hostNS.Registry
    local target = nil
    local preferred = registry:GetModule("suitesettings")
    if preferred and preferred.configOnly and #(preferred._controls or {}) > 0 then
        target = preferred
    end
    if not target then
        for _, module in ipairs(registry:GetModules()) do
            if module.configOnly and #(module._controls or {}) > 0 then
                target = module
                break
            end
        end
    end
    if not target then
        for _, module in ipairs(registry:GetModules()) do
            if module.configOnly then
                target = module
                break
            end
        end
    end
    check(target ~= nil, "no config module available to render")

    local container = CreateFrame("Frame", nil, _G.UIParent)
    container:SetSize(948, 500)
    local ok, controller = pcall(function()
        return hostNS.Settings:RenderModule(container, target)
    end)
    check(ok, "settings renderer failed for " .. target.id .. ": " .. tostring(controller))
    check(type(controller) == "table", "renderer returned no controller")
    check(type(controller.Sync) == "function", "renderer controller missing Sync")
    check(#(controller.entries or {}) > 0, "renderer built no entries for " .. target.id)
    local syncOk, syncErr = pcall(controller.Sync, controller)
    check(syncOk, "renderer Sync failed: " .. tostring(syncErr))
end)

test("settings option sync, control polish and window content bounds", function()
    local UI = hostNS.UI
    local chat = hostNS.Registry:GetModule("chat")
    check(chat ~= nil, "chat module missing")
    local container = CreateFrame("Frame", nil, _G.UIParent)
    container:SetSize(948, 500)
    local ctrl = hostNS.Settings:RenderModule(container, chat)

    local mode = ctrl.byKey["chat.timestamps.mode"]
    check(mode ~= nil and mode.dropdown ~= nil, "select option entry missing")
    checkEqual(mode.dropdown:GetText(), "全部聊天窗口", "dropdown syncs stored option text")
    checkEqual(mode.dropdown.label:GetText(), "全部聊天窗口", "dropdown visible label syncs")
    check(type(mode.dropdown.arrow.texture) == "string"
        and mode.dropdown.arrow.texture:find("ui_dropdown_arrow.tga", 1, true) ~= nil,
        "dropdown arrow texture present")
    check(mode.dropdown.arrow:GetWidth() == (UI.Style.sizes.dropdownArrowWidth or 10)
        and mode.dropdown.arrow:GetHeight() == (UI.Style.sizes.dropdownArrowHeight or 7)
        and (UI.Style.sizes.dropdownArrowWidth or 0) >= 9
        and (UI.Style.sizes.dropdownArrowHeight or 0) >= 6,
        "dropdown arrow should be a legible enlarged triangle texture, not a tiny glyph")

    local count = ctrl.byKey["chat.copy.count"]
    check(count ~= nil and count.slider ~= nil, "slider option entry missing")
    checkEqual(count.slider:GetValue(), 50, "slider syncs stored option value")
    checkEqual(count.slider.valueText:GetText(), "50", "slider displays value without units")
    check(count.slider.fill ~= nil and count.slider.fill:IsShown(), "slider fill shown for positive value")
    check(count.slider.fill:GetWidth() > 0, "slider fill width positive")

    local suite = hostNS.Registry:GetModule("suitesettings")
    check(suite ~= nil, "suitesettings module missing")
    local suiteContainer = CreateFrame("Frame", nil, _G.UIParent)
    suiteContainer:SetSize(948, 500)
    local suiteCtrl = hostNS.Settings:RenderModule(suiteContainer, suite)
    local headerEntry, sampleRowEntry
    for _, entry in ipairs(suiteCtrl.entries) do
        if entry.kind == "header" and not headerEntry then
            headerEntry = entry
        elseif entry.row and entry.row.divider and not sampleRowEntry then
            sampleRowEntry = entry
        end
    end
    check(headerEntry ~= nil and headerEntry.divider ~= nil,
        "settings group header should render a bottom divider")
    checkEqual(headerEntry.divider:GetHeight(), 1, "group header divider height")
    check(headerEntry.divider.color ~= nil and sampleRowEntry ~= nil
        and sampleRowEntry.row.divider.color ~= nil, "divider color tables missing")
    if headerEntry.divider.color and sampleRowEntry and sampleRowEntry.row.divider.color then
        for channel = 1, 4 do
            check(math.abs(headerEntry.divider.color[channel] - sampleRowEntry.row.divider.color[channel]) < 0.0001,
                "group header divider should match setting row divider style")
        end
    end
    local headerTitleY = select(5, headerEntry.title:GetPoint(1))
    local headerLineY = select(5, headerEntry.divider:GetPoint(1))
    check(type(headerTitleY) == "number" and type(headerLineY) == "number"
        and headerTitleY - headerLineY == 21,
        "group header should balance text inside its divider block")
    check((UI.Style.sizes.settingHeaderHeight or 0) >= 28,
        "group header height should include divider breathing room")

    local function labelX(region)
        local pt = { region:GetPoint(1) }
        if #pt >= 5 then
            return tonumber(pt[4]) or 0
        end
        return tonumber(pt[2]) or 0
    end
    local parent = ctrl.byKey["chat.timestamps"]
    check(labelX(mode.label) >= labelX(parent.label) + 20,
        "option label should indent under feature label")

    local feature = ctrl.byKey["chat.timestamps"]
    check(feature ~= nil and feature.row ~= nil, "feature row missing")
    check(feature.description == nil and feature.descriptionText ~= "",
        "feature description should be hover-only")
    check(feature.toggleSide == "before", "feature toggle should precede the title")
    check(labelX(feature.checkbox) < labelX(feature.label), "feature checkbox before label")
    check(feature.row:GetHeight() <= 30, "feature row should be compact")

    local option = ctrl.byKey["chat.copy.timestamps"]
    check(option ~= nil and option.row ~= nil, "boolean option row missing")
    check(option.description == nil, "option description should not render inline")
    check(option.toggleSide == "after", "option toggle should trail the title")
    check(labelX(option.checkbox) > labelX(option.label), "option checkbox after label")
    check(option.row:GetHeight() <= 28, "option row should be compact")

    local modeEntry = ctrl.byKey["chat.timestamps.mode"]
    check(modeEntry ~= nil and modeEntry.row ~= nil, "value option row missing")
    check(modeEntry.description == nil, "value option description should not render inline")
    check(modeEntry.row:GetHeight() <= 30, "value option row should be compact")
    check(modeEntry.hoverArea ~= nil, "setting label hover area missing")
    stub.FireScript(modeEntry.hoverArea, "OnEnter")
    local tooltipPanel = UI.tooltipPanel
    check(tooltipPanel ~= nil and tooltipPanel:IsShown(), "hover tooltip should show")
    checkEqual(tooltipPanel.content.title:GetText(), "显示范围", "hover tooltip title")
    check(tooltipPanel.content.description ~= nil and tooltipPanel.content.description:IsShown(),
        "hover tooltip description should show")
    check(tooltipPanel.content.description:GetText():find("选择", 1, true) ~= nil,
        "hover tooltip description text")
    stub.FireScript(modeEntry.hoverArea, "OnLeave")
    check(not tooltipPanel:IsShown(), "hover tooltip hides on leave")

    UI:OpenTab("chat")
    local frame = UI.frame
    check(frame ~= nil, "window frame missing")
    local cp, cx, cy = frame.content:GetPoint(2)
    checkEqual(cp, "BOTTOMRIGHT", "content anchor point")
    local spacing = UI.Style.spacing
    check(cx == -(spacing.windowContentRight or 50) and cy > 0,
        "content viewport must stay inside frame above bottom tabs")
    local bp, bx, by = UI.contentBackdrop:GetPoint(2)
    checkEqual(bp, "BOTTOMRIGHT", "content backdrop anchor point")
    check(bx == -(spacing.windowPanelRight or 30) and by > 0,
        "content backdrop must stay inside frame")
    local contentSurface = UI.contentBackdrop._wmSurface
    check(contentSurface ~= nil and contentSurface.fill.gradient == nil
        and contentSurface.fill.vertexColor ~= nil,
        "large page panel must use a flat fill, not a gradient")
    check((spacing.windowContentPaddingX or 0) >= 16, "page panel horizontal padding")
    check((spacing.windowContentPaddingX or 0) == (spacing.windowContentPaddingTop or 0)
        and (spacing.windowContentPaddingX or 0) == (spacing.windowContentPaddingBottom or 0),
        "page panel padding must be uniform on all sides")
    check((spacing.windowContentLeft or 0) == (spacing.windowPanelLeft or 0) + (spacing.windowContentPaddingX or 0),
        "content left aligns inside panel padding")
    check((spacing.windowContentRight or 0) == (spacing.windowPanelRight or 0) + (spacing.windowContentPaddingX or 0),
        "content right aligns inside panel padding")
    local np, nx, ny = frame.navHolder:GetPoint(1)
    checkEqual(np, "TOPLEFT", "nav holder anchor point")
    check(nx == (spacing.windowContentLeft or 0), "top tabs align with content column")
    check(-(ny or 0) == (spacing.windowTabTop or 0), "top tab row offset token")
    check((spacing.windowTabTop or 0) + (UI.Style.sizes.tabHeight or 32)
        == (spacing.windowPanelTop or 0), "top tabs sit on panel top edge")
    check((spacing.windowPanelLeft or 0) == (spacing.windowPanelRight or 0)
        and (spacing.windowPanelLeft or 0) == (spacing.windowPanelBottom or 0),
        "page panel margins must be symmetric left/right/bottom")
    checkEqual(frame:GetWidth(),
        (spacing.contentWidth or 948) + (spacing.windowContentLeft or 0) + (spacing.windowContentRight or 0),
        "window width must center the 948 px content column")
    local tabButton = UI.moduleButtons["chat"]
    check(tabButton ~= nil and tabButton.bg ~= nil, "active module tab missing")
    local bgp, bgx, bgy = tabButton.bg:GetPoint(2)
    checkEqual(bgp, "BOTTOMRIGHT", "tab surface anchor point")
    check(bgx == 0 and bgy == -(spacing.windowTabOverlap or 1),
        "active tab surface must overlap the panel top edge by the overlap token")
    check(tabButton.border ~= nil and tabButton.border:IsShown()
        and type(tabButton.border.texture) == "string"
        and tabButton.border.texture:find("ui_round_top_3_border.tga", 1, true) ~= nil,
        "module tab border must match content frame top/left/right edge")
    check(tabButton.indicator == nil, "top tabs must not draw a bottom divider line")
    local surfaceTop = UI.Style.colors.windowSurfaceTop
    local tabBottom = UI.Style.colors.tabActiveBottom
    for channel = 1, 3 do
        check(tabBottom[channel] == surfaceTop[channel],
            "active tab bottom must match the page panel top color")
    end
    check(tabBottom[4] == 1, "active tab seam must be opaque to hide the panel border")

    local row = UI:CreateCharacterRow(container, { width = 436, showLevel = true })
    row:SetCharacter({ name = "Moonluna", classFile = "DRUID", level = 90, zone = "Silvermoon" })
    row.metaLabel:SetText("德鲁伊 · 等级 90")
    check(row.metaLabel:GetWidth() > 100, "character row meta label should have room")
    check(row.metaLabel:GetWidth() <= 160, "character row meta label should not collide with right label")
end)

test("window opens first module and switches to settings", function()
    local registry = hostNS.Registry
    local UI = hostNS.UI
    local modules = registry:GetModules()
    check(#modules > 0, "no modules to open")
    local first = modules[1]

    local opened = UI:OpenTab(first.id)
    check(opened == true, "UI:OpenTab(" .. first.id .. ") returned false")
    check(UI.frame ~= nil and UI.frame:IsShown(), "main window is not shown after OpenTab")
    checkEqual(UI.activeTab, first.id, "active tab after OpenTab")
    check(UI.tabPanels[first.id] ~= nil, "module panel was not built")
    check(UI.frame.Portrait ~= nil, "window portrait texture missing")
    check(hostFileExists("media/icon_portrait.tga"), "dedicated portrait icon asset missing")
    checkEqual(UI.frame.Portrait.texture, "Interface\\AddOns\\WarbandMate\\media\\icon_portrait.tga",
        "window portrait should use the complete-emblem portrait texture")
    local pLeft, pRight, pTop, pBottom = UI.frame.Portrait:GetTexCoord()
    check(math.abs(pLeft) < 0.0001 and math.abs(pRight - 1) < 0.0001
        and math.abs(pTop) < 0.0001 and math.abs(pBottom - 1) < 0.0001,
        "window portrait should sample the full pre-centered portrait texture")

    local target = registry:GetModule("suitesettings")
    if not target or not target.hasSettings then
        target = nil
        for _, module in ipairs(modules) do
            if module.hasSettings then
                target = module
                break
            end
        end
    end
    check(target ~= nil, "no module with settings available")

    local settingsOpened = UI:OpenSettings(target.id)
    check(settingsOpened == true, "UI:OpenSettings(" .. target.id .. ") returned false")
    check(UI.frame:IsShown(), "window hidden after OpenSettings")
    checkEqual(UI.activeTab, target.id, "active tab after OpenSettings")
    if target.hasSettings then
        local key = target.id .. ".settings"
        checkEqual(target.activeSubtab, key, "active subtab should be settings")
        check(target._subtabFrames and target._subtabFrames[key] and target._subtabFrames[key]:IsShown(),
            "settings subtab frame not shown")
        check(target._settingsController ~= nil, "settings controller not created for " .. target.id)
    end

    -- Switch back to a view subtab on a module that has views + settings.
    local viewModule = nil
    for _, module in ipairs(modules) do
        if module.hasSettings and #(module.views or {}) > 0 then
            viewModule = module
            break
        end
    end
    if viewModule then
        check(UI:OpenSettings(viewModule.id) == true, "OpenSettings failed for " .. viewModule.id)
        local viewKey = viewModule.views[1].id
        UI:ShowModuleSubtab(viewModule, viewKey)
        checkEqual(viewModule.activeSubtab, viewKey, "should switch to first view subtab")
        check(viewModule._subtabFrames[viewKey] and viewModule._subtabFrames[viewKey]:IsShown(),
            "view subtab frame not shown after switch")
    end
    stub.FlushTimers()
end)

test("window and scroll mutations defer during combat", function()
    local UI = hostNS.UI
    local frame = UI:EnsureFrame()
    local wasShown = frame:IsShown()
    local oldTab = UI.activeTab
    if not frame:IsShown() then
        UI:Show()
    end
    check(frame:IsShown(), "window shown for combat test")
    local otherId = oldTab == "chat" and "loot" or "chat"
    local oldCombat = _G.InCombatLockdown
    _G.InCombatLockdown = function() return true end
    local ok, err = xpcall(function()
        local close = frame.CloseButton or _G.WarbandMateFrameCloseButton
        check(close ~= nil, "window close button missing")
        stub.FireScript(close, "OnClick")
        check(frame:IsShown(), "window hide should wait out combat")
        check(UI:SelectTab(otherId) == true, "deferred SelectTab should succeed")
        checkEqual(UI.activeTab, oldTab, "tab should not change in combat")
        local parent = CreateFrame("Frame", nil, _G.UIParent)
        local list = UI:CreateList(parent, { rowHeight = 24, rowWidth = 200, rightInset = 8 })
        local entries = {}
        for index = 1, 20 do
            entries[index] = { name = "Row" .. index }
        end
        list:SetData(entries)
        local scroll = list.scroll
        local wheel = scroll:GetScript("OnMouseWheel")
        check(type(wheel) == "function", "list wheel handler missing")
        local before = scroll:GetVerticalScroll()
        wheel(scroll, -12)
        checkEqual(scroll:GetVerticalScroll(), before, "combat wheel should not mutate scroll")
    end, debug.traceback)
    _G.InCombatLockdown = oldCombat
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    check(not frame:IsShown(), "deferred hide should apply after combat")
    checkEqual(UI.activeTab, otherId, "deferred tab should apply after combat")
    if oldTab then
        UI:SelectTab(oldTab)
    end
    if wasShown then
        UI:Show()
    else
        UI:Hide()
    end
    if not ok then
        error(err, 0)
    end
end)

test("all module views and settings pages build and refresh", function()
    local registry = hostNS.Registry
    local UI = hostNS.UI
    local modules = registry:GetModules()
    check(#modules >= 40, "expected the full v2 module catalog, got " .. #modules)

    for _, module in ipairs(modules) do
        local label = "module " .. module.id
        local groupInfo = registry:GetModuleGroup(module)
        local panelKey = groupInfo and groupInfo.key or module.id
        check(UI:OpenTab(module.id) == true, label .. ": OpenTab failed")
        check(UI.tabPanels[panelKey] ~= nil, label .. ": panel not built")
        for _, key in ipairs(module._subtabKeys or {}) do
            UI:ShowModuleSubtab(module, key)
            local page = module._subtabFrames[key]
            check(page ~= nil, label .. ": subtab page missing: " .. tostring(key))
            if module.views then
                for _, view in ipairs(module.views) do
                    if view.id == key then
                        local frame = CreateFrame("Frame", nil, _G.UIParent)
                        local ctx = module._viewContext
                        check(ctx ~= nil, label .. ": view context missing")
                        local okCreate, errCreate = pcall(view.create, frame, ctx)
                        check(okCreate, string.format("%s view %s create failed: %s", label, view.id, tostring(errCreate)))
                        if view.refresh then
                            local okRefresh, errRefresh = pcall(view.refresh, frame, ctx)
                            check(okRefresh, string.format("%s view %s refresh failed: %s", label, view.id, tostring(errRefresh)))
                        elseif frame.refresh then
                            local okRefresh, errRefresh = pcall(frame.refresh, frame)
                            check(okRefresh, string.format("%s view %s panel refresh failed: %s", label, view.id, tostring(errRefresh)))
                        end
                    end
                end
            end
        end
        if module.hasSettings and module._settingsController then
            local okSync, errSync = pcall(module._settingsController.Sync, module._settingsController)
            check(okSync, label .. ": settings controller Sync failed: " .. tostring(errSync))
        end
    end
    stub.FlushTimers()
end)

test("companion addons own separate SavedVariables", function()
    local inventory = hostNS.Registry:GetModule("inventory")
    check(inventory ~= nil, "inventory module missing")
    check(type(_G.WarbandMate_InventoryDB) == "table", "WarbandMate_InventoryDB missing")
    if inventory.savedVariable then
        check(inventory.db == _G.WarbandMate_InventoryDB, "inventory module.db should point at its SavedVariables")
        check(inventory.settings == inventory.db.settings, "inventory settings should live in its own DB")
    end
    local tooltip = hostNS.Registry:GetModule("tooltip")
    check(tooltip ~= nil, "tooltip module missing")
    check(tooltip.db == hostNS.db, "built-in tooltip module should share the host DB")
end)

test("waypoint companion rebinds SavedVariables and migrates legacy pins", function()
    local ns = hostNS
    local mod = ns.Registry:GetModule("waypoint")
    check(mod ~= nil, "waypoint module missing")
    local toc = assert(io.open(RepoPath("addons/WarbandMate_Waypoint/WarbandMate_Waypoint.toc"), "r"))
    local raw = toc:read("*a")
    toc:close()
    check(raw:find("LoadSavedVariablesFirst:%s*1") ~= nil,
        "waypoint TOC should load SavedVariables before Lua files")
    for _, dir in ipairs({ "WarbandMate_Inventory", "WarbandMate_Fishing", "WarbandMate_Cooking",
        "WarbandMate_Archaeology", "WarbandMate_Leveling", "WarbandMate_Macros",
        "WarbandMate_Teleport", "WarbandMate_Waypoint" }) do
        local file = assert(io.open(RepoPath("addons/" .. dir .. "/" .. dir .. ".toc"), "r"))
        local body = file:read("*a")
        file:close()
        check(body:find("LoadSavedVariablesFirst:%s*1") ~= nil, dir .. " TOC missing LoadSavedVariablesFirst")
    end

    -- Simulate the real client: companion Lua ran while its SavedVariables were
    -- still nil (so Prepare bound a temporary table), then WoW loaded the saved
    -- table and fired the companion's ADDON_LOADED.
    local originalDB = _G.WarbandMate_WaypointDB
    local originalModuleDB = mod.db
    local orphan = { data = {}, settings = {} }
    mod.db = orphan
    mod.settings = orphan.settings
    _G.WarbandMate_WaypointDB = {
        schemaVersion = 4,
        pins = {
            { id = "1700000000:1234", name = "Legacy Spot", mapID = 1519, x = 0.25, y = 0.75, createdAt = 1700000000 },
        },
        activePinID = "1700000000:1234",
        settings = { hideDistance = 57 },
    }
    ns.Registry:OnAddonLoaded("WarbandMate_Waypoint")
    local db = _G.WarbandMate_WaypointDB
    check(mod.db == db, "module.db should rebind to the loaded SavedVariables table")
    check(type(db.data) == "table", "data should be seeded after rebind")
    check(type(db.settings.enabled) == "table", "settings.enabled should be seeded after rebind")

    local wpns = _G.__addonNS["WarbandMate_Waypoint"]
    check(type(wpns) == "table" and type(wpns.Waypoint) == "table", "waypoint helper API missing")
    local data = wpns.Waypoint.EnsureData(mod)
    checkEqual(#data.waypoints, 1, "legacy pin should migrate into v2 waypoints")
    checkEqual(data.waypoints[1].title, "Legacy Spot", "migrated waypoint title")
    checkEqual(data.waypoints[1].mapID, 1519, "migrated waypoint map")
    checkEqual(data.waypoints[1].x, 0.25, "migrated waypoint x")
    checkEqual(data.waypoints[1].y, 0.75, "migrated waypoint y")
    checkEqual(data.trackedId, data.waypoints[1].id, "legacy active pin should map to trackedId")
    checkEqual(db.pins, nil, "legacy pins cleared after migration")

    local okPin = wpns.Waypoint.SetNativePin(data.waypoints[1])
    check(okPin == true, "SetNativePin should succeed")
    local current = _G.C_Map.GetUserWaypoint()
    check(type(current) == "table" and current.uiMapID == 1519, "native waypoint map should be set")
    checkEqual(current.position.x, 0.25, "native waypoint x")
    checkEqual(current.position.y, 0.75, "native waypoint y")
    check(_G.C_SuperTrack.IsSuperTrackingUserWaypoint() == true, "native waypoint should be super tracked")
    check(wpns.Waypoint.IsNativePinShown(data.waypoints[1]) == true, "native pin status should match")
    check(_G.__navStateAlphas[_G.Enum.NavigationState.Invalid] == 1
        and _G.__navStateAlphas[_G.Enum.NavigationState.Disabled] == 1,
        "tracked native waypoint should lift invisible navigation target states")

    local oldCVar = _G.__cvars.showInGameNavigation
    local oldCSetCVar = _G.C_CVar.SetCVar
    local wasPinEnabled = mod.settings.enabled["waypoint.nativePin"]
    ns.Lifecycle:SetFeatureEnabled("waypoint", "waypoint.nativePin", false)
    _G.__cvars.showInGameNavigation = "0"
    _G.C_CVar.SetCVar = function() return false end
    check(ns.Lifecycle:SetFeatureEnabled("waypoint", "waypoint.nativePin", true) == true,
        "enable native navigation pin feature failed")
    checkEqual(_G.__cvars.showInGameNavigation, "1",
        "native waypoint feature should enable showInGameNavigation CVar via fallback when C_CVar fails")
    check(ns.Lifecycle:SetFeatureEnabled("waypoint", "waypoint.nativePin", false) == true,
        "disable native navigation pin feature failed")
    checkEqual(_G.__cvars.showInGameNavigation, "0",
        "disabling native waypoint feature should restore showInGameNavigation CVar")
    check(_G.__navStateAlphas[_G.Enum.NavigationState.Invalid] == 0
        and _G.__navStateAlphas[_G.Enum.NavigationState.Disabled] == 0,
        "disabling native waypoint feature should restore navigation marker alpha")
    _G.C_CVar.SetCVar = oldCSetCVar
    ns.Lifecycle:SetFeatureEnabled("waypoint", "waypoint.nativePin", true)
    wpns.Waypoint.ClearNativePin()
    _G.__superTrackedSystem = true
    stub.FireEvent("SUPER_TRACKING_CHANGED")
    check(_G.__navStateAlphas[_G.Enum.NavigationState.Invalid] == 1
        and _G.__navStateAlphas[_G.Enum.NavigationState.Disabled] == 1,
        "system tracked world quest/event should also show the native navigation marker")
    _G.__superTrackedSystem = false
    stub.FireEvent("SUPER_TRACKING_CHANGED")
    check(_G.__navStateAlphas[_G.Enum.NavigationState.Invalid] == 0
        and _G.__navStateAlphas[_G.Enum.NavigationState.Disabled] == 0,
        "stopping system tracking should restore navigation marker alpha")
    ns.Lifecycle:SetFeatureEnabled("waypoint", "waypoint.nativePin", wasPinEnabled == true)
    if oldCVar ~= nil then
        _G.__cvars.showInGameNavigation = oldCVar
    end

    wpns.Waypoint.ClearNativePin()
    _G.C_Map.ClearUserWaypoint()
    _G.C_SuperTrack.SetSuperTrackedUserWaypoint(false)
    _G.WarbandMate_WaypointDB = originalDB
    mod.db = originalModuleDB
    mod.settings = originalModuleDB and originalModuleDB.settings
    if mod._viewContext then
        mod._viewContext.db = originalModuleDB
    end
end)

test("waypoint world marker follows navigation frame and settings", function()
    local ns = hostNS
    local lifecycle = ns.Lifecycle
    local mod = ns.Registry:GetModule("waypoint")
    check(mod ~= nil, "waypoint module missing")
    local wpns = _G.__addonNS["WarbandMate_Waypoint"]
    check(type(wpns) == "table" and type(wpns.Waypoint) == "table", "waypoint helper API missing")

    local feature
    for _, item in ipairs(mod.features or {}) do
        if item.id == "waypoint.nativePin" then
            feature = item
            break
        end
    end
    check(feature ~= nil, "waypoint.nativePin feature missing")
    local expectedOptions = {
        showBeam = true,
        showInfo = true,
        showPinpoint = true,
        pinpointDistance = 325,
        hideDistance = 25,
        beamColor = "#FFF1B4",
        hideNativeArrow = true,
        markerScale = 1.0,
        markerAlpha = 1.0,
    }
    for key, expected in pairs(expectedOptions) do
        local found
        for _, option in ipairs(feature.options or {}) do
            if option.key == key then
                found = option
                break
            end
        end
        check(found ~= nil, "waypoint option missing: " .. key)
        checkEqual(found.default, expected, "waypoint option default: " .. key)
    end

    local originalDB = _G.WarbandMate_WaypointDB
    local originalModuleDB = mod.db
    local originalNavFrame = rawget(_G, "__navFrame")
    local oldSuperTracked = _G.SuperTrackedFrame
    local oldCheck = oldSuperTracked.CheckInitializeNavigationFrame
    local oldShow = oldSuperTracked.Show
    local oldSetShown = oldSuperTracked.SetShown
    local oldHide = oldSuperTracked.Hide
    local oldShown = oldSuperTracked.shown
    local oldAlpha = oldSuperTracked.alpha
    local oldNav = oldSuperTracked.navFrame
    local oldSuperTrackedSystem = rawget(_G, "__superTrackedSystem")
    local oldWasClampedToScreen = _G.C_Navigation.WasClampedToScreen
    local oldHasValidScreenPosition = _G.C_Navigation.HasValidScreenPosition
    local oldGetDistance = _G.C_Navigation.GetDistance
    local oldIsControlKeyDown = _G.IsControlKeyDown
    local oldGetCursorPosition = _G.GetCursorPosition
    local oldGetSuperTrackedQuestID = rawget(_G.C_SuperTrack, "GetSuperTrackedQuestID")
    local oldGetHighestPrioritySuperTrackingType = rawget(_G.C_SuperTrack, "GetHighestPrioritySuperTrackingType")
    local oldGetSuperTrackedItemName = rawget(_G.C_SuperTrack, "GetSuperTrackedItemName")
    local oldGetQuestClassification = rawget(_G.C_QuestInfoSystem, "GetQuestClassification")
    local oldIsOnQuest = rawget(_G.C_QuestLog, "IsOnQuest")
    local oldReadyForTurnIn = rawget(_G.C_QuestLog, "ReadyForTurnIn")
    local oldIsRepeatableQuest = rawget(_G.C_QuestLog, "IsRepeatableQuest")
    local oldGetQuestType = rawget(_G.C_QuestLog, "GetQuestType")
    local oldIsWorldQuest = rawget(_G.C_QuestLog, "IsWorldQuest")
    local wasEnabled = mod.settings and mod.settings.enabled and mod.settings.enabled["waypoint.nativePin"]

    lifecycle:SetFeatureEnabled("waypoint", "waypoint.nativePin", false)
    local testDB = {
        schemaVersion = 4,
        data = {
            legacyMigrated = true,
            nextId = 1,
            trackedId = 1,
            waypoints = {
                { id = 1, title = "Marker Target", mapID = 1519, x = 0.25, y = 0.75, createdAt = 1, note = "Cache spot" },
            },
        },
        settings = { enabled = {}, options = {}, values = {} },
    }
    _G.WarbandMate_WaypointDB = testDB
    ns.Registry:OnAddonLoaded("WarbandMate_Waypoint")
    mod = ns.Registry:GetModule("waypoint")

    local navFrame = CreateFrame("Frame", "StubNavigationFrame", _G.UIParent)
    rawset(_G, "__navFrame", navFrame)
    oldSuperTracked.navFrame = navFrame
    oldSuperTracked.shown = true
    _G.C_Map.ClearUserWaypoint()
    _G.C_SuperTrack.SetSuperTrackedUserWaypoint(false)
    _G.C_Navigation.GetDistance = function() return 500 end
    local markerBefore = rawget(_G, "WarbandMateWaypointMarker")

    local ok, err = xpcall(function()
        check(lifecycle:SetFeatureEnabled("waypoint", "waypoint.nativePin", true) == true,
            "enable waypoint feature failed")
        local marker = rawget(_G, "WarbandMateWaypointMarker")
        check(marker ~= nil and marker ~= markerBefore, "world marker frame should be created")
        check(marker:IsShown() == true, "world marker should show when C_Navigation frame exists")
        checkEqual(marker.title:GetText(), "Marker Target", "marker title should match waypoint")
        check(marker.distance:GetText():find("500", 1, true) ~= nil,
            "marker distance should use C_Navigation.GetDistance")
        check(marker.beam:IsShown() == true, "beam should be shown by default")
        check(marker.info:IsShown() == true, "info panel should be shown by default")
        local _, titleFontSize = marker.title:GetFont()
        checkEqual(titleFontSize, 10, "marker title font size")
        local _, distanceFontSize = marker.distance:GetFont()
        checkEqual(distanceFontSize, 10, "marker distance font size")
        local _, detailFontSize = marker.detail:GetFont()
        checkEqual(detailFontSize, 9, "marker detail font size")
        check(marker.info.ignoreParentScale == true,
            "marker footer should ignore parent scale so markerScale cannot shrink text")
        check(marker.title.ignoreParentScale == true and marker.distance.ignoreParentScale == true,
            "marker text labels should ignore parent scale")
        marker:SetTitle("Waypoint With A Long Target Name 1234567890")
        check(marker.title:GetWidth() > 100, "long marker title should expand footer width")
        checkEqual(marker.info:GetWidth(), marker.title:GetWidth(), "footer width should match expanded label")
        marker:SetTitle("Marker Target")
        checkEqual(marker.title:GetWidth(), 100, "short marker title should keep minimum footer width")
        checkEqual(marker.iconImage.texture,
            "Interface\\AddOns\\WarbandMate\\media\\waypoint_marker.tga",
            "default custom marker icon should use the shipped waypoint marker texture")
        check(hostFileExists("media/waypoint_marker.tga"), "shipped waypoint marker icon missing")
        check(marker.iconImage.atlas == nil, "default marker icon should not rely on an atlas")
        check(marker.iconImage.desaturated == false,
            "built-in context icon should keep its native colors")
        local beamTexture = "Interface\\AddOns\\WarbandMate\\media\\waypoint_beam.tga"
        local coreTexture = "Interface\\AddOns\\WarbandMate\\media\\waypoint_core.tga"
        local flareTexture = "Interface\\AddOns\\WarbandMate\\media\\waypoint_flare.tga"
        local plateTexture = "Interface\\AddOns\\WarbandMate\\media\\waypoint_plate.tga"
        check(hostFileExists("media/waypoint_beam.tga"), "generated beam texture missing")
        check(hostFileExists("media/waypoint_core.tga"), "generated beam core texture missing")
        local beamBytes = hostFileBytes("media/waypoint_beam.tga")
        check(type(beamBytes) == "string" and #beamBytes == 18 + 128 * 512 * 4,
            "beam texture should be a 128x512 uncompressed 32-bit TGA")
        local function beamPixelAlpha(x, y)
            return string.byte(beamBytes, 18 + (y * 128 + x) * 4 + 4)
        end
        -- TGA is stored bottom-up: raw row 0 is the bottom row, row 511 is top.
        checkEqual(beamPixelAlpha(64, 511), 0, "beam top row must be fully transparent")
        checkEqual(beamPixelAlpha(0, 0), 0, "beam bottom-left edge must be transparent")
        check(beamPixelAlpha(64, 0) > 180 and beamPixelAlpha(64, 255) > 20
            and beamPixelAlpha(64, 0) > beamPixelAlpha(64, 255),
            "beam should be brightest at the bottom and fade smoothly upward")
        check(hostFileExists("media/waypoint_flare.tga"), "generated flare texture missing")
        check(hostFileExists("media/waypoint_plate.tga"), "generated diamond plate texture missing")
        check(hostFileExists("media/waypoint_glow.tga"), "generated radial glow texture missing")
        local flareBytes = hostFileBytes("media/waypoint_flare.tga")
        check(type(flareBytes) == "string" and #flareBytes == 18 + 128 * 128 * 4,
            "flare texture should be a 128x128 uncompressed 32-bit TGA")
        local function flareAlpha(x, y)
            return string.byte(flareBytes, 18 + (y * 128 + x) * 4 + 4)
        end
        local maxEdgeAlpha = 0
        for index = 0, 127 do
            local edge = math.max(
                flareAlpha(index, 0), flareAlpha(index, 127),
                flareAlpha(0, index), flareAlpha(127, index))
            if edge > maxEdgeAlpha then
                maxEdgeAlpha = edge
            end
        end
        checkEqual(maxEdgeAlpha, 0, "flare texture edges must fade to zero alpha")
        check(flareAlpha(63, 63) > 150 and flareAlpha(63, 63) > flareAlpha(31, 63) * 1.5,
            "flare texture should have a smooth bright center falloff")
        local plateBytes = hostFileBytes("media/waypoint_plate.tga")
        check(type(plateBytes) == "string" and #plateBytes == 18 + 128 * 128 * 4,
            "plate texture should be a 128x128 uncompressed 32-bit TGA")
        local function plateAlpha(x, y)
            return string.byte(plateBytes, 18 + (y * 128 + x) * 4 + 4)
        end
        local plateEdgeAlpha = 0
        for index = 0, 127 do
            plateEdgeAlpha = math.max(plateEdgeAlpha,
                plateAlpha(index, 0), plateAlpha(index, 127),
                plateAlpha(0, index), plateAlpha(127, index))
        end
        checkEqual(plateEdgeAlpha, 0, "plate texture edges must be fully transparent")
        checkEqual(plateAlpha(63, 63), 0, "plate center must stay transparent so the diamond fill stays visible")
        check(plateAlpha(63, 10) > 150, "plate texture should keep a bright beveled diamond rim")
        local markerBytes = hostFileBytes("media/waypoint_marker.tga")
        check(type(markerBytes) == "string" and #markerBytes == 18 + 64 * 64 * 4,
            "waypoint marker icon should be a 64x64 uncompressed 32-bit TGA")
        checkEqual(marker.beamGlow.texture, beamTexture,
            "beam glow layer should use the generated feathered pillar texture")
        checkEqual(marker.beamOuter.texture, beamTexture,
            "beam outer layer should use the generated feathered pillar texture")
        checkEqual(marker.beamCore.texture, coreTexture,
            "beam core layer should use the generated narrow core texture")
        check(marker.beamOuter.texCoord == nil,
            "beam pillar should sample the full texture rather than a half crop")
        check(marker.beamCore:GetWidth() < marker.beamOuter:GetWidth()
            and marker.beamOuter:GetWidth() < marker.beamGlow:GetWidth(),
            "beam layers should stay nested glow/outer/core widths")
        checkEqual(marker.beamGlow:GetWidth(), 128, "beam outer glow width")
        checkEqual(marker.beamOuter:GetWidth(), 80, "beam outer layer width")
        checkEqual(marker.beamCore:GetWidth(), 30, "beam bright core width")
        check(math.abs(marker.beamGlow.vertexColor[4] - 0.36) < 0.001,
            "beam outer glow alpha should stay bright enough")
        check(math.abs(marker.beamOuter.vertexColor[4] - 0.30) < 0.001,
            "beam outer layer alpha should stay bright enough")
        check(math.abs(marker.beamCore.vertexColor[4] - 0.18) < 0.001,
            "beam core alpha should stay translucent")
        check(marker.beamWave == nil, "marker should not create a full-height non-fading wave layer")
        checkEqual(marker.beamFlare.texture, flareTexture, "beam base bloom should use generated flare texture")
        checkEqual(marker.beamFlare:GetWidth(), 78, "beam flare width")
        checkEqual(marker.beamFlare:GetHeight(), 36, "beam flare height")
        check(math.abs(marker.beamFlare.vertexColor[4] - 0.07) < 0.001, "beam flare alpha")
        local _, flareRelative, flareRelativePoint, flareX, flareY = marker.beamFlare:GetPoint(1)
        checkEqual(flareRelative, marker.beamBackground, "beam flare should anchor to the beam base")
        checkEqual(flareRelativePoint, "BOTTOM", "beam flare vertical reference")
        checkEqual(flareX, 0, "beam flare should stay horizontally centered")
        checkEqual(flareY, 21, "beam flare should center just below the diamond, not below its footer")
        checkEqual(marker.beamPulse:GetWidth(), 32, "beam pulse glow size")
        checkEqual(marker.beamSpark:GetWidth(), 18, "beam spark glow size")
        checkEqual(marker.beamPulse.texture, flareTexture,
            "moving light wisp should use the wide soft flare texture")
        checkEqual(marker.beamSpark.texture, flareTexture,
            "moving trail wisp should use the wide soft flare texture")
        check(math.abs(marker.beamPulse.vertexColor[4] - 0.14) < 0.001
            and math.abs(marker.beamSpark.vertexColor[4] - 0.09) < 0.001,
            "moving wisps should stay faint enough to blend into the beam")
        local onUpdate = marker:GetScript("OnUpdate")
        check(type(onUpdate) == "function", "marker OnUpdate should animate moving light wisps")
        local _, _, _, _, pulseYBefore = marker.beamPulse:GetPoint(1)
        onUpdate(marker, 0.5)
        local _, _, _, _, pulseYAfter = marker.beamPulse:GetPoint(1)
        check(pulseYAfter ~= pulseYBefore, "moving light wisp should travel upward over time")
        check(marker.beamPulse.alpha == 1 and marker.beamSpark.alpha == 1
            and marker.beamFlare.alpha == 1 and marker.iconGlowLayers[1].alpha == 1,
            "pulsing layers must modulate vertex alpha instead of overriding tint alpha")
        check(marker.beamFlare.vertexColor[4] <= 0.0701
            and marker.iconGlowLayers[1].vertexColor[4] <= 0.0301,
            "flare and halo pulse must stay within their configured alpha budgets")
        checkEqual(marker.iconImage.layer, "OVERLAY",
            "context icon must render on the normal OVERLAY layer above the diamond")
        checkEqual(marker.iconImage:GetWidth(), 20,
            "default target icon should keep compact 20px size")
        check(marker.iconBackground.rotation ~= nil, "diamond fill should be a rotated self-drawn square")
        check(marker.iconBorder.rotation ~= nil, "diamond border should be a rotated 1px self-drawn square")
        checkEqual(marker.iconBorder:GetWidth(), 26, "diamond border compact width")
        checkEqual(marker.iconBackground:GetWidth(), 24, "diamond fill compact width")
        check(type(marker.iconGlowLayers) == "table" and #marker.iconGlowLayers >= 2
            and marker.iconGlowLayers[1].texture == flareTexture,
            "diamond should have soft flare-glow layers blending with the beam")
        checkEqual(marker.iconGlowLayers[1]:GetWidth(), 52, "icon halo outer glow size")
        checkEqual(marker.iconGlowLayers[2]:GetWidth(), 34, "icon halo inner glow size")
        check(marker.iconGlowLayers[1].vertexColor[4] > 0
            and marker.iconGlowLayers[1].vertexColor[4] <= 0.0301
            and marker.iconGlowLayers[2].vertexColor[4] > 0
            and marker.iconGlowLayers[2].vertexColor[4] <= 0.0401,
            "icon halo alphas stay soft")
        checkEqual(marker.iconGlowLayers[1].layer, "BACKGROUND",
            "icon halo layers must stay behind the opaque diamond fill")
        checkEqual(marker.iconPlate.texture, plateTexture, "diamond bevel rim should use generated plate texture")
        checkEqual(marker.iconPlate:GetWidth(), 40, "diamond plate glow size")
        check(math.abs(marker.iconPlate.vertexColor[4] - 0.32) < 0.001,
            "diamond rim plate alpha should stay restrained")
        local borderColor = marker.iconBorder.vertexColor
        local fillColor = marker.iconBackground.vertexColor
        check(borderColor and fillColor
            and (borderColor[1] + borderColor[2] + borderColor[3]) < (fillColor[1] + fillColor[2] + fillColor[3]),
            "diamond border should be slightly darker than the fill/background")
        check(marker.pinpoint == nil,
            "marker should not create an extra square close-range frame")
        check(marker.detail ~= nil and marker.detail:IsShown() == false,
            "close-range detail line should hide at long range")
        checkEqual(marker.info:GetHeight(), 32, "two-line footer compact height")
        local beamColorOption
        for _, option in ipairs(feature.options or {}) do
            if option.key == "beamColor" then
                beamColorOption = option
                break
            end
        end
        check(beamColorOption ~= nil and type(beamColorOption.validate) == "function",
            "beamColor option should provide hex validation")
        local validBad = beamColorOption.validate(mod, "not-a-color")
        check(validBad == false, "invalid glow color should be rejected")
        local validGood = beamColorOption.validate(mod, "#3366CC")
        check(validGood == true, "hex glow color should be accepted")
        local defaultBeamColor = marker.beamGlow.vertexColor
        check(defaultBeamColor ~= nil
            and math.abs(defaultBeamColor[1] - 1) < 0.001
            and math.abs(defaultBeamColor[2] - 241 / 255) < 0.001
            and math.abs(defaultBeamColor[3] - 180 / 255) < 0.001,
            "default beam glow color should match the warm waypoint token")
        check(lifecycle:SetFeatureOption(mod, feature, "beamColor", "#3366CC") == true,
            "beamColor option update failed")
        local customBeamColor = marker.beamGlow.vertexColor
        check(math.abs(customBeamColor[1] - 0x33 / 255) < 0.001
            and math.abs(customBeamColor[2] - 0x66 / 255) < 0.001
            and math.abs(customBeamColor[3] - 0xCC / 255) < 0.001,
            "custom beam color should apply to the beam glow")
        check(math.abs(marker.beamOuter.vertexColor[1] - 0x33 / 255) < 0.001
            and math.abs(marker.beamFlare.vertexColor[1] - 0x33 / 255) < 0.001
            and math.abs(marker.beamPulse.vertexColor[1] - 0x33 / 255) < 0.001
            and math.abs(marker.iconGlowLayers[1].vertexColor[1] - (0x33 / 255 + 0.14)) < 0.002
            and math.abs(marker.iconPlate.vertexColor[1] - (0x33 / 255 + 0.14)) < 0.002,
            "custom glow color should apply to flare, wisps, plate and halo layers")
        check(lifecycle:SetFeatureOption(mod, feature, "beamColor", "invalid") == true,
            "invalid beam color option should not error")
        check(math.abs(marker.beamGlow.vertexColor[1] - 0x33 / 255) < 0.001,
            "invalid glow color should keep the last valid color")
        lifecycle:SetFeatureOption(mod, feature, "beamColor", "#FFF1B4")
        check(_G.SuperTrackedFrame.shown == false, "native navigation arrow should be hidden by default")
        local current = _G.C_Map.GetUserWaypoint()
        check(type(current) == "table" and current.uiMapID == 1519,
            "native waypoint should be set through UiMapPoint")
        check(_G.C_SuperTrack.IsSuperTrackingUserWaypoint() == true,
            "native waypoint should be super tracked")

        lifecycle:SetFeatureOption(mod, feature, "showBeam", false)
        lifecycle:SetFeatureOption(mod, feature, "showInfo", false)
        lifecycle:SetFeatureOption(mod, feature, "markerScale", 1.5)
        lifecycle:SetFeatureOption(mod, feature, "markerAlpha", 0.5)
        lifecycle:SetFeatureOption(mod, feature, "hideNativeArrow", false)
        check(_G.SuperTrackedFrame.shown == true, "native navigation arrow should restore when option is off")
        check(marker:IsShown() == true,
            "marker frame should stay available for the beam beside the native arrow")
        check(marker.icon:IsShown() == false and marker.glow:IsShown() == false,
            "custom icon/glow should hide while a visible native arrow is used")
        check(marker.beam:IsShown() == false and marker.pulse:IsShown() == false,
            "beam layers should obey showBeam option")
        check(marker.info:IsShown() == false, "info option should hide name/distance panel")
        check(marker:GetFrameLevel() < _G.SuperTrackedFrame:GetFrameLevel(),
            "custom marker layers should render behind the native arrow")
        check(marker.beam:GetFrameLevel() < _G.SuperTrackedFrame:GetFrameLevel(),
            "custom beam should render behind the native path-type icon")
        local nativeBeamPoint, _, _, _, nativeBeamY = marker.beam:GetPoint(1)
        checkEqual(nativeBeamPoint, "BOTTOM", "native-visible beam anchor point")
        checkEqual(nativeBeamY, -25, "native-visible beam uses the same -25 offset")
        check(math.abs(marker.beam:GetHeight() - 500) < 0.001,
            "native-visible beam keeps the same height")
        check(math.abs(marker:GetScale() - 1.5) < 0.001, "marker scale option should apply live")
        check(math.abs(marker:GetAlpha() - 0.5) < 0.001, "marker alpha option should apply live")

        _G.SuperTrackedFrame.alpha = 0
        stub.FireEvent("SUPER_TRACKING_CHANGED")
        check(marker:IsShown() == true,
            "custom marker should fall back when native arrow is visually invisible")
        check(marker.icon:IsShown() == true,
            "custom icon should appear when native arrow is visually invisible")
        check(marker.beam:IsShown() == false, "beam option should hide the beam")
        check(marker:GetFrameLevel() == 1,
            "custom marker should restore its normal frame level when native arrow is hidden")
        local customBeamPoint, _, _, _, customBeamY = marker.beam:GetPoint(1)
        checkEqual(customBeamPoint, "BOTTOM", "custom marker beam anchor point")
        checkEqual(customBeamY, -25, "custom marker beam should use WaypointUI offset")
        _G.SuperTrackedFrame.alpha = 1
        stub.FireEvent("SUPER_TRACKING_CHANGED")
        check(marker.icon:IsShown() == false,
            "custom icon should hide again when native arrow becomes visible")
        check(marker:GetFrameLevel() < _G.SuperTrackedFrame:GetFrameLevel(),
            "custom marker should drop behind native arrow again")

        lifecycle:SetFeatureOption(mod, feature, "showBeam", true)
        check(marker.beam:IsShown() == true, "beam should reappear behind the native arrow")
        check(marker.beam:GetFrameLevel() < _G.SuperTrackedFrame:GetFrameLevel(),
            "native-visible beam should render behind the native path-type icon")
        local sharedBeamPoint, _, _, _, sharedBeamY = marker.beam:GetPoint(1)
        checkEqual(sharedBeamPoint, "BOTTOM", "shared beam anchor point")
        checkEqual(sharedBeamY, -25, "shared beam keeps the same height in both modes")
        check(marker.icon:IsShown() == false,
            "custom icon should stay hidden while native arrow is visible")

        lifecycle:SetFeatureOption(mod, feature, "hideNativeArrow", true)
        check(_G.SuperTrackedFrame.shown == false, "native navigation arrow should hide when option is on")
        check(marker:IsShown() == true, "custom marker should return when native arrow is hidden")
        check(marker.beam:IsShown() == true, "beam should stay shown when native arrow is hidden")
        check(marker.icon:IsShown() == true, "custom icon should reappear when native arrow is hidden")
        check(marker:GetFrameLevel() == 1, "custom marker should restore its normal frame level")
        check(marker.icon:GetFrameLevel() > marker.beam:GetFrameLevel(),
            "custom icon should render above the beam")

        local savedTrackedId = testDB.data.trackedId
        testDB.data.trackedId = nil
        _G.__superTrackedSystem = true
        _G.C_SuperTrack.GetSuperTrackedQuestID = function() return 4242 end
        _G.C_SuperTrack.GetSuperTrackedItemName = function() return "World Quest Target", nil end
        _G.C_QuestInfoSystem.GetQuestClassification = function()
            return _G.Enum.QuestClassification.Important
        end
        _G.C_QuestLog.IsOnQuest = function() return true end
        _G.C_QuestLog.ReadyForTurnIn = function() return false end
        _G.C_QuestLog.IsRepeatableQuest = function() return false end
        _G.C_QuestLog.GetQuestType = function() return 0 end
        _G.C_QuestLog.IsWorldQuest = function() return false end
        stub.FireEvent("SUPER_TRACKING_CHANGED")
        check(marker:IsShown() == true,
            "supertracked world quest should show the custom marker without a saved waypoint")
        checkEqual(marker.title:GetText(), "World Quest Target",
            "supertracked quest should use the native tracked target name")
        checkEqual(marker.iconImage.atlas, "Quest-In-Progress-Icon-yellow",
            "active quest should use the built-in quest-in-progress atlas")
        check(marker.iconImage.desaturated == false,
            "built-in quest path icon should keep its native colors")
        _G.C_QuestLog.ReadyForTurnIn = function() return true end
        stub.FireEvent("SUPER_TRACKING_CHANGED")
        checkEqual(marker.iconImage.atlas, "UI-QuestPoi-QuestBangTurnIn",
            "completed quest should keep the question-mark turn-in atlas icon")
        _G.C_QuestLog.ReadyForTurnIn = function() return false end
        _G.C_SuperTrack.GetSuperTrackedQuestID = oldGetSuperTrackedQuestID
        _G.C_SuperTrack.GetSuperTrackedItemName = oldGetSuperTrackedItemName
        _G.C_SuperTrack.GetHighestPrioritySuperTrackingType = function()
            return _G.Enum.SuperTrackingType.Corpse
        end
        stub.FireEvent("SUPER_TRACKING_CHANGED")
        checkEqual(marker.iconImage.atlas, "Navigation-Tombstone-Icon",
            "corpse tracking should use the built-in path-type atlas")
        check(marker.iconImage.desaturated == false,
            "built-in path-type atlas should keep its native colors")
        _G.__superTrackedSystem = oldSuperTrackedSystem
        _G.C_SuperTrack.GetHighestPrioritySuperTrackingType = oldGetHighestPrioritySuperTrackingType
        _G.C_QuestInfoSystem.GetQuestClassification = oldGetQuestClassification
        _G.C_QuestLog.IsOnQuest = oldIsOnQuest
        _G.C_QuestLog.ReadyForTurnIn = oldReadyForTurnIn
        _G.C_QuestLog.IsRepeatableQuest = oldIsRepeatableQuest
        _G.C_QuestLog.GetQuestType = oldGetQuestType
        _G.C_QuestLog.IsWorldQuest = oldIsWorldQuest
        testDB.data.trackedId = savedTrackedId
        stub.FireEvent("SUPER_TRACKING_CHANGED")
        checkEqual(marker.iconImage.texture,
            "Interface\\AddOns\\WarbandMate\\media\\waypoint_marker.tga",
            "context icon should return to the shipped marker texture for a user waypoint")
        local waypointBeforeWorldEnter = _G.C_Map.GetUserWaypoint()
        _G.C_SuperTrack.GetHighestPrioritySuperTrackingType = function()
            return _G.Enum.SuperTrackingType.Quest
        end
        local applied, applyReason = wpns.Waypoint.ApplyTrackedPin({
            module = mod,
            IsActive = function() return true end,
        })
        check(applied == false and applyReason == "supertracked",
            "login apply should skip saved waypoint while a scenario/world quest is supertracked")
        check(_G.C_Map.GetUserWaypoint() == waypointBeforeWorldEnter,
            "entering world should not overwrite active scenario/world quest supertracking")
        _G.C_SuperTrack.GetHighestPrioritySuperTrackingType = oldGetHighestPrioritySuperTrackingType

        _G.C_Navigation.WasClampedToScreen = function() return true end
        lifecycle:SetFeatureOption(mod, feature, "showBeam", true)
        check(marker:IsShown() == false, "clamped off-screen target should hide the custom marker")
        check(_G.SuperTrackedFrame.shown == true,
            "clamped off-screen target should fall back to the native edge arrow")
        _G.C_Navigation.WasClampedToScreen = oldWasClampedToScreen
        stub.FireEvent("SUPER_TRACKING_CHANGED")
        check(marker:IsShown() == true, "on-screen target should restore the custom marker")
        check(_G.SuperTrackedFrame.shown == false,
            "on-screen target should hide the native arrow again when option is on")

        _G.C_Navigation.HasValidScreenPosition = function() return false end
        stub.FireEvent("SUPER_TRACKING_CHANGED")
        check(marker:IsShown() == false, "invalid screen position should hide the custom marker")
        _G.C_Navigation.HasValidScreenPosition = oldHasValidScreenPosition
        stub.FireEvent("SUPER_TRACKING_CHANGED")
        check(marker:IsShown() == true, "valid screen position should restore the custom marker")

        lifecycle:SetFeatureOption(mod, feature, "showInfo", true)
        lifecycle:SetFeatureOption(mod, feature, "showBeam", true)
        _G.C_Navigation.GetDistance = function() return 500 end
        stub.FireEvent("SUPER_TRACKING_CHANGED")
        check(marker.beam:IsShown() == true, "far target should show the beam in waypoint mode")
        check(marker.icon:IsShown() == true and marker.info:IsShown() == true,
            "far target should show the custom icon and footer")
        check(marker.pinpoint == nil, "far target should not have a square frame")
        check(marker.detail:IsShown() == false,
            "far target should hide the extra detail line")
        _G.C_Navigation.GetDistance = function() return 100 end
        stub.FireEvent("SUPER_TRACKING_CHANGED")
        check(marker.beam:IsShown() == false,
            "mid-range pinpoint mode should replace the beam")
        check(marker.icon:IsShown() == true and marker.info:IsShown() == true,
            "mid-range pinpoint mode should keep the context icon and footer")
        check(marker.pinpoint == nil and marker.beam:IsShown() == false,
            "mid-range pinpoint mode should show no beam or extra square frame")
        check(marker.detail:IsShown() == true
            and marker.detail:GetText():find("Cache spot", 1, true) ~= nil
            and marker.detail:GetText():find("0.25", 1, true) ~= nil,
            "pinpoint detail should show map, coordinates and note")
        checkEqual(marker.info:GetHeight(), 44, "three-line footer expanded height")
        local _, pinpointDetailFont = marker.detail:GetFont()
        checkEqual(pinpointDetailFont, 9, "pinpoint detail font size")
        check(lifecycle:SetFeatureOption(mod, feature, "pinpointDistance", 50) == true,
            "pinpoint distance option update failed")
        check(marker.beam:IsShown() == true and marker.detail:IsShown() == false,
            "distance below configured pinpoint threshold should restore waypoint beam mode")
        lifecycle:SetFeatureOption(mod, feature, "pinpointDistance", 325)
        check(marker.beam:IsShown() == false and marker.detail:IsShown() == true,
            "raising pinpoint threshold should restore pinpoint mode live")
        lifecycle:SetFeatureOption(mod, feature, "showPinpoint", false)
        check(marker.beam:IsShown() == true and marker.detail:IsShown() == false,
            "turning off pinpoint mode should keep the beam at mid range")
        lifecycle:SetFeatureOption(mod, feature, "showPinpoint", true)
        check(marker.beam:IsShown() == false and marker.detail:IsShown() == true,
            "turning pinpoint mode back on should restore it at mid range")
        _G.C_Navigation.GetDistance = function() return 20 end
        stub.FireEvent("SUPER_TRACKING_CHANGED")
        check(marker:IsShown() == false,
            "near target within hide distance should hide the custom marker")
        check(_G.SuperTrackedFrame.shown == true,
            "hidden custom marker should restore the native navigation arrow")
        check(lifecycle:SetFeatureOption(mod, feature, "hideDistance", 10) == true,
            "hide distance option update failed")
        stub.FireEvent("SUPER_TRACKING_CHANGED")
        check(marker:IsShown() == true and marker.beam:IsShown() == false
            and marker.detail:IsShown() == true,
            "target above lowered hide distance should return pinpoint mode")
        check(_G.SuperTrackedFrame.shown == false,
            "custom pinpoint marker should hide the native arrow again")
        _G.C_Navigation.GetDistance = function() return 10 end
        stub.FireEvent("SUPER_TRACKING_CHANGED")
        check(marker:IsShown() == false and _G.SuperTrackedFrame.shown == true,
            "target at lowered hide distance should hide the marker and restore the native arrow")
        lifecycle:SetFeatureOption(mod, feature, "hideDistance", 25)
        _G.C_Navigation.GetDistance = function() return 100 end
        stub.FireEvent("SUPER_TRACKING_CHANGED")
        check(marker:IsShown() == true and marker.beam:IsShown() == false
            and marker.detail:IsShown() == true,
            "mid-range target should return the pinpoint marker after threshold changes")
        testDB.markerModesVersion = nil
        mod.settings.options["waypoint.nativePin"].pinpointDistance = 30
        stub.FireEvent("SUPER_TRACKING_CHANGED")
        checkEqual(mod.settings.options["waypoint.nativePin"].pinpointDistance, 325,
            "legacy stored 30 yd default should migrate to the 325 yd pinpoint threshold")
        checkEqual(testDB.markerModesVersion, 1, "marker mode migration version should persist")
        _G.C_Navigation.GetDistance = oldGetDistance
    _G.IsControlKeyDown = oldIsControlKeyDown
    _G.GetCursorPosition = oldGetCursorPosition
        stub.FireEvent("SUPER_TRACKING_CHANGED")

        local wayCommand = _G.SlashCmdList["WARBANDMATEWAY"]
        check(type(wayCommand) == "function", "/way slash command should be registered")
        local beforeCommand = #testDB.data.waypoints
        wayCommand("25 75 Command Spot")
        check(#testDB.data.waypoints == beforeCommand + 1, "/way x y name should add a waypoint")
        local commandWaypoint = testDB.data.waypoints[#testDB.data.waypoints]
        checkEqual(commandWaypoint.title, "Command Spot", "/way title")
        checkEqual(commandWaypoint.mapID, 1519, "/way current map")
        check(math.abs(commandWaypoint.x - 0.25) < 0.001 and math.abs(commandWaypoint.y - 0.75) < 0.001,
            "/way coordinates should normalize percentages")
        checkEqual(testDB.data.trackedId, commandWaypoint.id, "/way waypoint should be tracked")
        wayCommand("map:1519 10% 20% Percent Spot")
        local percentWaypoint = testDB.data.waypoints[#testDB.data.waypoints]
        checkEqual(percentWaypoint.title, "Percent Spot", "/way percent title")
        check(math.abs(percentWaypoint.x - 0.10) < 0.001 and math.abs(percentWaypoint.y - 0.20) < 0.001,
            "/way percent coordinates should normalize")

        local exported = wpns.Waypoint.ExportWaypoints(testDB.data)
        check(exported:find("WMWP1|1519|", 1, true) ~= nil
            and exported:find("Command Spot", 1, true) ~= nil
            and exported:find("Cache spot", 1, true) ~= nil,
            "waypoint export should include map, coordinates, title and note")
        local savedCount = #testDB.data.waypoints
        testDB.data.waypoints = {}
        wayCommand("import " .. exported)
        check(#testDB.data.waypoints == savedCount, "waypoint import should restore exported waypoints")
        local importedNote
        for _, wp in ipairs(testDB.data.waypoints) do
            if wp.title == "Marker Target" then
                importedNote = wp.note
            end
        end
        checkEqual(importedNote, "Cache spot", "waypoint import should preserve notes")

        _G.IsControlKeyDown = function() return true end
        _G.WorldMapFrame.mapID = 1519
        _G.WorldMapFrame.cursorX, _G.WorldMapFrame.cursorY = 0.6, 0.4
        local mapHandler = _G.WorldMapFrame.canvasClickHandlers[#_G.WorldMapFrame.canvasClickHandlers]
        check(type(mapHandler) == "function", "world map click handler should be installed")
        local beforeMapClick = #testDB.data.waypoints
        check(mapHandler(_G.WorldMapFrame, "LeftButton", 0, 0) == true,
            "Ctrl+click world map should place a waypoint")
        local mapWaypoint = testDB.data.waypoints[#testDB.data.waypoints]
        check(#testDB.data.waypoints == beforeMapClick + 1
            and math.abs(mapWaypoint.x - 0.6) < 0.001 and math.abs(mapWaypoint.y - 0.4) < 0.001,
            "world map click waypoint should use cursor coordinates")
        _G.GetCursorPosition = function() return 70, 70 end
        local minimapMouseUp = _G.Minimap:GetScript("OnMouseUp")
        check(type(minimapMouseUp) == "function", "minimap mouse handler should be installed")
        local beforeMinimapClick = #testDB.data.waypoints
        minimapMouseUp(_G.Minimap, "LeftButton")
        local minimapWaypoint = testDB.data.waypoints[#testDB.data.waypoints]
        check(#testDB.data.waypoints == beforeMinimapClick + 1
            and math.abs(minimapWaypoint.x - 0.5) < 0.001 and math.abs(minimapWaypoint.y - 0.5) < 0.001,
            "Ctrl+click minimap should place a waypoint at cursor map position")
        wayCommand("clear")
        check(testDB.data.trackedId == nil, "/way clear should clear tracking")

        wpns.Waypoint.ClearNativePin()
        check(marker:IsShown() == false, "clearing the native pin should hide the custom marker")
    end, debug.traceback)

    pcall(lifecycle.SetFeatureEnabled, lifecycle, "waypoint", "waypoint.nativePin", false)
    _G.C_Map.ClearUserWaypoint()
    _G.C_SuperTrack.SetSuperTrackedUserWaypoint(false)
    rawset(_G, "__navFrame", originalNavFrame)
    oldSuperTracked.CheckInitializeNavigationFrame = oldCheck
    oldSuperTracked.Show = oldShow
    oldSuperTracked.SetShown = oldSetShown
    oldSuperTracked.Hide = oldHide
    oldSuperTracked.shown = oldShown
    oldSuperTracked.alpha = oldAlpha
    oldSuperTracked.navFrame = oldNav
    _G.SuperTrackedFrame = oldSuperTracked
    rawset(_G, "__superTrackedSystem", oldSuperTrackedSystem)
    _G.C_Navigation.WasClampedToScreen = oldWasClampedToScreen
    _G.C_Navigation.HasValidScreenPosition = oldHasValidScreenPosition
    _G.C_Navigation.GetDistance = oldGetDistance
    rawset(_G.C_SuperTrack, "GetSuperTrackedQuestID", oldGetSuperTrackedQuestID)
    rawset(_G.C_SuperTrack, "GetHighestPrioritySuperTrackingType", oldGetHighestPrioritySuperTrackingType)
    rawset(_G.C_SuperTrack, "GetSuperTrackedItemName", oldGetSuperTrackedItemName)
    rawset(_G.C_QuestInfoSystem, "GetQuestClassification", oldGetQuestClassification)
    rawset(_G.C_QuestLog, "IsOnQuest", oldIsOnQuest)
    rawset(_G.C_QuestLog, "ReadyForTurnIn", oldReadyForTurnIn)
    rawset(_G.C_QuestLog, "IsRepeatableQuest", oldIsRepeatableQuest)
    rawset(_G.C_QuestLog, "GetQuestType", oldGetQuestType)
    rawset(_G.C_QuestLog, "IsWorldQuest", oldIsWorldQuest)
    if markerBefore == nil then
        rawset(_G, "WarbandMateWaypointMarker", nil)
    end
    _G.WarbandMate_WaypointDB = originalDB
    mod.db = originalModuleDB
    mod.settings = originalModuleDB and originalModuleDB.settings
    if mod._viewContext then
        mod._viewContext.db = originalModuleDB
    end
    if wasEnabled ~= nil then
        pcall(lifecycle.SetFeatureEnabled, lifecycle, "waypoint", "waypoint.nativePin", wasEnabled == true)
    end
    if not ok then
        error(err, 0)
    end
end)

test("quest automation pauses while Shift is held and resumes when released", function()
    local ns = hostNS
    local lifecycle = ns.Lifecycle
    local mod = ns.Registry:GetModule("quest")
    check(mod ~= nil, "quest module missing")
    local acceptFeature, turnInFeature
    for _, feature in ipairs(mod.features or {}) do
        if feature.id == "quest.autoAccept" then
            acceptFeature = feature
        elseif feature.id == "quest.autoTurnIn" then
            turnInFeature = feature
        end
    end
    check(acceptFeature ~= nil and turnInFeature ~= nil, "quest automation features missing")
    for _, feature in ipairs({ acceptFeature, turnInFeature }) do
        local found
        for _, option in ipairs(feature.options or {}) do
            if option.key == "pauseWithShift" then
                found = option
                break
            end
            check(option.key ~= "requireShift", "old requireShift option should be removed")
        end
        check(found ~= nil and found.default == true, "pauseWithShift option missing for " .. feature.id)
    end

    local oldShift = _G.IsShiftKeyDown
    local oldAccept = rawget(_G, "AcceptQuest")
    local oldConfirm = rawget(_G, "ConfirmAcceptQuest")
    local oldAutoAccept = rawget(_G, "QuestGetAutoAccept")
    local oldAutoAck = rawget(_G, "AcknowledgeAutoAcceptQuest")
    local oldClose = rawget(_G, "CloseQuest")
    local oldQuestID = rawget(_G, "GetQuestID")
    local oldFlagsPVP = rawget(_G, "QuestFlagsPVP")
    local oldQuestFrame = rawget(_G, "QuestFrame")
    local oldQuestInfo = rawget(_G, "QuestInfoFrame")
    local oldChoices = rawget(_G, "GetNumQuestChoices")
    local oldMoney = rawget(_G, "GetQuestMoneyToGet")
    local oldReward = rawget(_G, "GetQuestReward")
    local oldAvailableNum = rawget(_G, "GetNumAvailableQuests")
    local oldAvailableInfo = rawget(_G, "GetAvailableQuestInfo")
    local oldSelectAvailable = rawget(_G, "SelectAvailableQuest")
    local oldActiveNum = rawget(_G, "GetNumActiveQuests")
    local oldActiveTitle = rawget(_G, "GetActiveTitle")
    local oldSelectActive = rawget(_G, "SelectActiveQuest")
    local oldCompletable = rawget(_G, "IsQuestCompletable")
    local oldComplete = rawget(_G, "CompleteQuest")
    local oldQuestLog = _G.C_QuestLog
    local oldRepeatable = oldQuestLog and rawget(oldQuestLog, "IsRepeatableQuest")
    local oldTrivial = oldQuestLog and rawget(oldQuestLog, "IsQuestTrivial")
    local oldAccount = oldQuestLog and rawget(oldQuestLog, "IsQuestFlaggedCompletedOnAccount")

    local shiftDown = false
    local accepted, rewarded, availableSelected, completed = 0, 0, 0, 0
    _G.IsShiftKeyDown = function() return shiftDown end
    _G.AcceptQuest = function() accepted = accepted + 1 end
    _G.ConfirmAcceptQuest = function() accepted = accepted + 1 end
    _G.QuestGetAutoAccept = function() return false end
    _G.AcknowledgeAutoAcceptQuest = function() end
    _G.CloseQuest = function() end
    _G.GetQuestID = function() return 4242 end
    _G.QuestFlagsPVP = function() return false end
    _G.QuestFrame = { autoQuest = false }
    _G.QuestInfoFrame = {}
    _G.GetNumQuestChoices = function() return 1 end
    _G.GetQuestMoneyToGet = function() return 0 end
    _G.GetQuestReward = function() rewarded = rewarded + 1 end
    _G.GetNumAvailableQuests = function() return 1 end
    _G.GetAvailableQuestInfo = function() return false, 0, false, nil, 4242 end
    _G.SelectAvailableQuest = function() availableSelected = availableSelected + 1 end
    _G.GetNumActiveQuests = function() return 0 end
    _G.GetActiveTitle = function() return nil, false end
    _G.SelectActiveQuest = function() end
    _G.IsQuestCompletable = function() return false end
    _G.CompleteQuest = function() completed = completed + 1 end
    _G.C_QuestLog.IsRepeatableQuest = function() return false end
    _G.C_QuestLog.IsQuestTrivial = function() return false end
    _G.C_QuestLog.IsQuestFlaggedCompletedOnAccount = function() return false end

    local ok, err = xpcall(function()
        lifecycle:SetFeatureEnabled("quest", "quest.autoAccept", false)
        lifecycle:SetFeatureEnabled("quest", "quest.autoTurnIn", false)
        _G.__cvars.autoQuestProgress = "0"
        check(lifecycle:SetFeatureEnabled("quest", "quest.autoAccept", true) == true,
            "enable auto accept failed")
        check(lifecycle:SetFeatureEnabled("quest", "quest.autoTurnIn", true) == true,
            "enable auto turn in failed")

        stub.FireEvent("QUEST_DETAIL", 4242)
        stub.FireEvent("QUEST_GREETING")
        stub.FireEvent("QUEST_COMPLETE")
        stub.FlushTimers()
        checkEqual(accepted, 1, "auto accept should run without Shift")
        checkEqual(availableSelected, 1, "gossip quest selection should run without Shift")
        checkEqual(rewarded, 1, "auto turn in should run without Shift")

        accepted, rewarded, availableSelected = 0, 0, 0
        shiftDown = true
        stub.FireEvent("QUEST_DETAIL", 4242)
        stub.FireEvent("QUEST_GREETING")
        stub.FireEvent("QUEST_COMPLETE")
        stub.FlushTimers()
        checkEqual(accepted, 0, "Shift should pause auto accept")
        checkEqual(availableSelected, 0, "Shift should pause gossip quest selection")
        checkEqual(rewarded, 0, "Shift should pause auto turn in")

        lifecycle:SetFeatureOption(mod, acceptFeature, "pauseWithShift", false)
        lifecycle:SetFeatureOption(mod, turnInFeature, "pauseWithShift", false)
        stub.FireEvent("QUEST_DETAIL", 4242)
        stub.FireEvent("QUEST_COMPLETE")
        stub.FlushTimers()
        checkEqual(accepted, 1, "disabling pauseWithShift should allow Shift automation")
        checkEqual(rewarded, 1, "disabling pauseWithShift should allow Shift turn in")

        shiftDown = false
        accepted, rewarded = 0, 0
        stub.FireEvent("QUEST_DETAIL", 4242)
        stub.FireEvent("QUEST_COMPLETE")
        stub.FlushTimers()
        checkEqual(accepted, 1, "auto accept should still run with Shift up")
        checkEqual(rewarded, 1, "auto turn in should still run with Shift up")
    end, debug.traceback)

    pcall(lifecycle.SetFeatureEnabled, lifecycle, "quest", "quest.autoAccept", false)
    pcall(lifecycle.SetFeatureEnabled, lifecycle, "quest", "quest.autoTurnIn", false)
    _G.IsShiftKeyDown = oldShift
    rawset(_G, "AcceptQuest", oldAccept)
    rawset(_G, "ConfirmAcceptQuest", oldConfirm)
    rawset(_G, "QuestGetAutoAccept", oldAutoAccept)
    rawset(_G, "AcknowledgeAutoAcceptQuest", oldAutoAck)
    rawset(_G, "CloseQuest", oldClose)
    rawset(_G, "GetQuestID", oldQuestID)
    rawset(_G, "QuestFlagsPVP", oldFlagsPVP)
    rawset(_G, "QuestFrame", oldQuestFrame)
    rawset(_G, "QuestInfoFrame", oldQuestInfo)
    rawset(_G, "GetNumQuestChoices", oldChoices)
    rawset(_G, "GetQuestMoneyToGet", oldMoney)
    rawset(_G, "GetQuestReward", oldReward)
    rawset(_G, "GetNumAvailableQuests", oldAvailableNum)
    rawset(_G, "GetAvailableQuestInfo", oldAvailableInfo)
    rawset(_G, "SelectAvailableQuest", oldSelectAvailable)
    rawset(_G, "GetNumActiveQuests", oldActiveNum)
    rawset(_G, "GetActiveTitle", oldActiveTitle)
    rawset(_G, "SelectActiveQuest", oldSelectActive)
    rawset(_G, "IsQuestCompletable", oldCompletable)
    rawset(_G, "CompleteQuest", oldComplete)
    if oldQuestLog then
        rawset(oldQuestLog, "IsRepeatableQuest", oldRepeatable)
        rawset(oldQuestLog, "IsQuestTrivial", oldTrivial)
        rawset(oldQuestLog, "IsQuestFlaggedCompletedOnAccount", oldAccount)
    end
    ns.Storage:ResetModuleSettings(mod)
    if not ok then
        error(err, 0)
    end
end)

test("slash commands: /wm help, /wm version, /wm search work", function()
    local slash = _G.SlashCmdList and _G.SlashCmdList.WARBANDMATE
    check(type(slash) == "function", "SlashCmdList.WARBANDMATE is not registered")

    local chat = _G.__chatMessages
    local before = #chat
    slash("help")
    check(#chat > before, "/wm help produced no chat output")
    local helpText = table.concat(chat, "\n", before + 1, #chat)
    check(helpText:find("/wm help", 1, true) ~= nil, "help output missing /wm help")
    check(helpText:find("/wm version", 1, true) ~= nil, "help output missing /wm version")
    check(helpText:find("/wm search", 1, true) ~= nil, "help output missing /wm search")

    before = #chat
    slash("version")
    check(#chat > before, "/wm version produced no chat output")
    local versionText = table.concat(chat, "\n", before + 1, #chat)
    check(versionText:find("WarbandMate", 1, true) ~= nil, "version output missing addon name")
    check(versionText:find("2.0.0", 1, true) ~= nil, "version output missing version 2.0.0")

    before = #chat
    slash("unknown-command")
    check(#chat > before, "unknown command produced no feedback")

    slash("search 提示")
    local frame = hostNS.UI.searchFrame
    check(frame ~= nil, "search frame was not created")
    check(frame:IsShown(), "search frame is not shown")
    checkEqual(frame.input:GetText(), "提示", "search input text")
    check(frame.listView and frame.listView:GetEntryCount() > 0, "search list has no results")
end)

test("feature lifecycle: activate, event cleanup, deactivate", function()
    local activateCalls, deactivateCalls, cleanupCalls, eventCalls = 0, 0, 0, 0
    local ok, err = _G.WarbandMateAPI:DefineModule({
        id = "test_lifecycle",
        api = 1,
        title = "Test Lifecycle",
        description = "Synthetic test module for lifecycle checks.",
        category = "settings",
        order = 999,
        features = {
            {
                id = "test.lifecycle.flag",
                name = "Lifecycle Flag",
                description = "Synthetic feature used to verify enable and disable cleanup.",
                default = false,
                activate = function(ctx)
                    activateCalls = activateCalls + 1
                    ctx:RegisterEvent("PLAYER_REGEN_ENABLED", function()
                        eventCalls = eventCalls + 1
                    end)
                    ctx:AddCleanup(function()
                        cleanupCalls = cleanupCalls + 1
                    end)
                end,
                deactivate = function(ctx)
                    deactivateCalls = deactivateCalls + 1
                end,
            },
        },
    })
    check(ok == true, "DefineModule(test_lifecycle) failed: " .. tostring(err))

    local module = hostNS.Registry:GetModule("test_lifecycle")
    check(module ~= nil, "test_lifecycle module not registered")
    hostNS.Lifecycle:EnableModule(module)

    local setOk, setErr = hostNS.Lifecycle:SetFeatureEnabled(module.id, "test.lifecycle.flag", true)
    check(setOk == true, "SetFeatureEnabled(true) failed: " .. tostring(setErr))
    checkEqual(activateCalls, 1, "activate count after enable")
    check(hostNS.Lifecycle:IsFeatureActive(module.id, "test.lifecycle.flag") == true, "feature should be active")
    check(module.settings.enabled["test.lifecycle.flag"] == true, "enabled setting should be true")

    stub.FireEvent("PLAYER_REGEN_ENABLED")
    checkEqual(eventCalls, 1, "registered event should fire while active")

    local offOk, offErr = hostNS.Lifecycle:SetFeatureEnabled(module.id, "test.lifecycle.flag", false)
    check(offOk == true, "SetFeatureEnabled(false) failed: " .. tostring(offErr))
    checkEqual(deactivateCalls, 1, "deactivate count after disable")
    checkEqual(cleanupCalls, 1, "cleanup count after disable")
    check(hostNS.Lifecycle:IsFeatureActive(module.id, "test.lifecycle.flag") == false, "feature should be inactive")

    stub.FireEvent("PLAYER_REGEN_ENABLED")
    checkEqual(eventCalls, 1, "event handler should not run after disable")

    hostNS.Lifecycle:DisableModule(module)
end)

test("storage reset preserves defaults and export/import round-trips", function()
    local ok, err = _G.WarbandMateAPI:DefineModule({
        id = "test_storage",
        api = 1,
        title = "Test Storage",
        description = "Synthetic test module for storage checks.",
        category = "settings",
        order = 1000,
        features = {
            {
                id = "test.storage.flag",
                name = "Storage Flag",
                description = "Synthetic feature with defaults for storage checks.",
                default = true,
                options = {
                    {
                        key = "level",
                        type = "slider",
                        name = "Level",
                        description = "Synthetic numeric option.",
                        default = 5,
                        min = 1,
                        max = 10,
                        step = 1,
                    },
                },
            },
        },
    })
    check(ok == true, "DefineModule(test_storage) failed: " .. tostring(err))

    local module = hostNS.Registry:GetModule("test_storage")
    check(module ~= nil, "test_storage module not registered")
    local settings = module.settings
    check(settings ~= nil, "module.settings missing")
    check(settings.enabled["test.storage.flag"] == true, "default enabled should be true")
    checkEqual(settings.options["test.storage.flag"].level, 5, "default option value")

    settings.enabled["test.storage.flag"] = false
    settings.options["test.storage.flag"].level = 9
    settings.values["test.custom.value"] = 42

    hostNS.Storage:ResetModuleSettings(module)
    checkEqual(module.settings.enabled["test.storage.flag"], true, "reset should restore feature default")
    checkEqual(module.settings.options["test.storage.flag"].level, 5, "reset should restore option default")
    checkEqual(module.settings.values["test.custom.value"], nil, "reset should clear custom values")

    local exported = hostNS.Storage:ExportModuleSettings(module)
    exported.enabled["test.storage.flag"] = false
    exported.options["test.storage.flag"].level = 8
    exported.values["custom.value"] = 7
    check(hostNS.Storage:ImportModuleSettings(module, exported) == true, "ImportModuleSettings failed")
    checkEqual(module.settings.enabled["test.storage.flag"], false, "import enabled value")
    checkEqual(module.settings.options["test.storage.flag"].level, 8, "import option value")
    checkEqual(module.settings.values["custom.value"], 7, "import custom value")
end)

test("error log records entries and formats text", function()
    local db = hostNS.db
    local saved = db.errors
    db.errors = {}
    local ok, err = pcall(function()
        hostNS:LogError("test:errorlog", "synthetic failure", "stack-line")
        checkEqual(#db.errors, 1, "error count after LogError")
        local entry = db.errors[1]
        checkEqual(entry.label, "test:errorlog", "error label")
        checkEqual(entry.message, "synthetic failure", "error message")
        checkEqual(entry.version, "2.0.0", "error version")
        local text = hostNS.ErrorLog:GetText()
        check(text:find("test:errorlog", 1, true) ~= nil, "formatted log missing label")
        check(text:find("synthetic failure", 1, true) ~= nil, "formatted log missing message")
        db.errors = {
            { label = "perf:memory", message = "legacy perf entry", time = 1 },
            { label = "test:keep", message = "real error", time = 2 },
        }
        db.perfLog = {
            { label = "perf:memory", message = "old noisy perf entry", time = 3 },
        }
        db.diagnosticsLogVersion = nil
        hostNS.Storage:Init()
        checkEqual(#db.errors, 1, "legacy perf entries should be pruned from errors")
        checkEqual(db.errors[1].label, "test:keep", "prune should keep real errors")
        checkEqual(#db.perfLog, 0, "old diagnostics perfLog should migrate cleanly")
        checkEqual(db.diagnosticsLogVersion, 2, "diagnostics log version should be bumped")
    end)
    db.errors = saved
    if not ok then
        error(err, 0)
    end
end)

test("standard GUI components and business components work", function()
    local UI = hostNS.UI
    local parent = CreateFrame("Frame", nil, _G.UIParent)
    parent:SetSize(948, 520)

    check((UI.Style.radii.panel or 99) <= 3 and (UI.Style.radii.control or 99) <= 2
        and (UI.Style.radii.card or 0) == 4,
        "restrained radii: panels <=3 px, bordered cards/rows 4 px and controls <=2 px")
    local panel = UI:CreatePanel(parent, { width = 400, height = 200, variant = "inset" })
    check(panel ~= nil, "CreatePanel failed")
    local panelSurface = panel._wmSurface
    check(panelSurface ~= nil and panelSurface.fill ~= nil and panelSurface.border ~= nil,
        "panel missing unified rounded surface layers")
    check(type(panelSurface.fill.texture) == "string"
        and panelSurface.fill.texture:find("ui_round_2.tga", 1, true) ~= nil,
        "inset panel should use restrained 2 px rounded mask")
    check(panelSurface.fill.sliceMargins ~= nil and panelSurface.fill.sliceMargins[1] == 2,
        "rounded mask should configure 9-slice margins")
    check(panelSurface.fill.gradient == nil and panelSurface.fill.vertexColor ~= nil,
        "large panel surfaces must be flat fills with no gradient")
    check(panelSurface.border.gradient == nil and panelSurface.border.vertexColor ~= nil,
        "surface border should be flat 1 px color, not a gradient")
    check(panelSurface.sheen:IsShown() and panelSurface.sheen.gradient == nil
        and panelSurface.sheen.color ~= nil and panelSurface.sheen:GetHeight() == 1,
        "inset surface should render a crisp 1 px top inner shadow line")
    check(panelSurface.shadow == nil and panelSurface.glow == nil,
        "restrained style must not create outer shadow/glow layers")
    local settingRow = UI:CreateSettingRow(parent, { width = 300, height = 28 })
    check(settingRow.background ~= nil and settingRow.background.texture == nil,
        "setting rows should use flat color textures, not rounded masks")
    check(not settingRow.background:IsShown(),
        "setting rows must be transparent by default like native WoW settings")
    stub.FireScript(settingRow, "OnEnter")
    check(settingRow.background:IsShown(), "setting row hover should show subtle highlight")
    local hoverAlpha = settingRow.background.color and settingRow.background.color[4] or 0
    check(hoverAlpha > 0, "setting row hover highlight should have visible alpha")
    settingRow:SetDimmed(true)
    check(settingRow:IsDimmed() == true, "setting row dimmed state should be exposed by component")
    check(settingRow.background.color[4] < hoverAlpha, "dimmed row should reduce hover highlight alpha")
    stub.FireScript(settingRow, "OnLeave")
    check(not settingRow.background:IsShown(), "setting row highlight should hide on leave")
    settingRow:SetDimmed(false)
    check(settingRow:IsDimmed() == false, "setting row dimmed state should clear")
    local label = UI:CreateLabel(parent, { kind = "body", text = "Hello", x = 0, y = 0 })
    check(label:GetText() == "Hello", "CreateLabel text mismatch")
    local heading = UI:CreateHeading(parent, { title = "Section", description = "Description", width = 300 })
    check(heading.title:GetText() == "Section", "CreateHeading title mismatch")
    check(heading.description:GetText() == "Description", "CreateHeading description mismatch")
    local headerParent = CreateFrame("Frame", nil, _G.UIParent)
    UI:AddPageHeader(headerParent, { title = "Page", description = "Page description" })
    local _, _, _, _, descY = headerParent.descriptionText:GetPoint(1)
    checkEqual(descY, -26, "page header description spacing from title")
    check((UI.Style.spacing.pageHeaderHeight or 0) >= 50,
        "page header reserves enough height for the larger title/description gap")

    local clicks = 0
    local button = UI:CreateButton(parent, {
        text = "Run", variant = "primary", width = 100,
        onClick = function() clicks = clicks + 1 end,
    })
    check(button ~= nil, "CreateButton failed")
    local buttonSurface = button._wmSurface
    check(buttonSurface ~= nil and buttonSurface.glow == nil and buttonSurface.shadow == nil,
        "button should not allocate glow/shadow layers")
    check(type(buttonSurface.fill.texture) == "string"
        and buttonSurface.fill.texture:find("ui_round_2.tga", 1, true) ~= nil,
        "buttons should use restrained 2 px rounded mask")
    check(buttonSurface.fill.gradient ~= nil,
        "buttons should use a restrained official-style bevel gradient")
    check(buttonSurface.fill.gradient.max[1] > buttonSurface.fill.gradient.min[1],
        "button face should be lighter at the top for subtle 3D")
    check(buttonSurface.border.gradient == nil and buttonSurface.border.vertexColor ~= nil,
        "button border should be a flat 1 px edge")
    local colors = UI.Style.colors
    local restTop = buttonSurface.fill.gradient.max[1]
    local restBottom = buttonSurface.fill.gradient.min[1]
    local restBorder = buttonSurface.border.vertexColor[1]
    stub.FireScript(button, "OnEnter")
    check(buttonSurface.fill.gradient.max[1] > restTop
        and buttonSurface.fill.gradient.min[1] > restBottom,
        "hover should lighten the same button face in place")
    check(buttonSurface.border.vertexColor[1] > restBorder, "hover should brighten the same 1 px edge")
    stub.FireScript(button, "OnLeave")
    check(buttonSurface.fill.gradient.max[1] == restTop
        and buttonSurface.fill.gradient.min[1] == restBottom,
        "button hover state resets on leave")
    stub.FireScript(button, "OnMouseDown")
    check(buttonSurface.fill.gradient.max[1] == colors.buttonPressedTop[1]
        and buttonSurface.fill.gradient.min[1] == colors.buttonPressedBottom[1],
        "pressed button should recess the same face")
    local _, _, _, _, pressY = button.label:GetPoint(1)
    checkEqual(pressY, -1, "pressed button content should travel down 1 px")
    stub.FireScript(button, "OnMouseUp")
    local _, _, _, _, restY = button.label:GetPoint(1)
    checkEqual(restY, 0, "button content should return after mouse up")
    button:SetSelected(true)
    check(buttonSurface.fill.gradient.min[1] == colors.buttonSelectedBottom[1],
        "selected state should tint the same button face")
    button:SetSelected(false)
    check(buttonSurface.fill.gradient.max[1] == restTop, "deselect restores main button face")
    button:SetEnabled(false)
    check(buttonSurface.fill.gradient.max[1] == colors.buttonDisabledTop[1],
        "disabled button should use the disabled variant of the same face")
    checkEqual(button:GetAlpha(), UI.Style.disabledAlpha, "disabled button should dim")
    button:SetEnabled(true)
    check(buttonSurface.fill.gradient.max[1] == restTop, "re-enabled button restores main face")

    local defaultButton = UI:CreateButton(parent, { text = "Default", width = 100 })
    local ghostButton = UI:CreateButton(parent, { text = "Ghost", variant = "ghost", width = 100 })
    local destructiveButton = UI:CreateButton(parent, { text = "Delete", variant = "destructive", width = 100 })
    for _, other in ipairs({ defaultButton, ghostButton, destructiveButton }) do
        local g = other._wmSurface.fill.gradient
        check(g ~= nil and g.max[1] == restTop and g.min[1] == restBottom,
            "all button variants should share the single main face; only text semantics vary")
    end

    local tab = UI:CreateTabButton(parent, { label = "Tab", attached = true, height = 32 })
    check(tab ~= nil and tab.border ~= nil and tab.border:IsShown(),
        "top tab should have a persistent edge layer")
    check(type(tab.border.texture) == "string"
        and tab.border.texture:find("ui_round_top_3_border.tga", 1, true) ~= nil,
        "attached top tab should use top/left/right border mask")
    check(tab.border.vertexColor ~= nil, "tab border should tint with the panel windowEdge color")
    local colors = UI.Style.colors
    local ws = colors.windowSurface
    for _, key in ipairs({ "tabIdleBottom", "tabHoverBottom", "tabActiveBottom" }) do
        local bottom = colors[key]
        check(bottom[1] == ws[1] and bottom[2] == ws[2] and bottom[3] == ws[3] and bottom[4] >= 1,
            "every tab state bottom must match the opaque content panel fill: " .. key)
    end
    check(tab.bg:IsShown() and tab.bg.gradient ~= nil, "idle top tab must not be transparent")
    local idleTop = tab.bg.gradient.max[1]
    stub.FireScript(tab, "OnEnter")
    check(tab.bg:IsShown() and tab.bg.gradient.max[1] > idleTop,
        "hover tab should stay visible and brighten its gradient")
    local hoverTop = tab.bg.gradient.max[1]
    stub.FireScript(tab, "OnLeave")
    tab:SetActive(true)
    check(tab.bg:IsShown() and tab.bg.gradient.max[1] > hoverTop,
        "active tab should be visibly stronger than hover")
    check(tab.sheen:IsShown() and tab.sheen.color ~= nil, "active tab should show a 1 px top highlight")
    tab:SetActive(false)
    check(tab.bg:IsShown() and tab.bg.gradient.max[1] == idleTop,
        "tab should return to its visible idle state when deselected")
    button:SetEnabled(false)
    button:SetEnabled(true)
    check(type(button.SetLabel) == "function", "button SetLabel missing")

    local changed
    local checkbox = UI:CreateCheckbox(parent, {
        text = "Option", checked = true,
        onChange = function(v) changed = v end,
    })
    check(checkbox:GetChecked() == true, "checkbox initial state")
    check(checkbox.fill.texture ~= nil and checkbox.fill.texture:find("ui_round_2.tga", 1, true) ~= nil,
        "checkbox fill should use rounded mask")
    check(checkbox.fill.gradient ~= nil, "checkbox fill should use accent gradient")
    checkbox:SetChecked(false)
    checkbox:GetScript("OnClick")(checkbox)
    check(changed == false, "checkbox onChange not fired")

    local typed
    local input = UI:CreateInput(parent, { width = 240, value = "abc", onChange = function(t) typed = t end })
    check(input:GetText() == "abc", "CreateInput initial value")
    local inputSurface = input._wmSurface
    check(inputSurface ~= nil and inputSurface.sheen:IsShown()
        and inputSurface.sheen.gradient == nil and inputSurface.sheen.color ~= nil,
        "input should render a 1 px top inset shadow line")
    check(inputSurface.fill.gradient == nil and inputSurface.fill.vertexColor ~= nil,
        "input inset surface should be a flat fill")
    check(inputSurface.glow == nil and inputSurface.border.gradient == nil,
        "input should not use glow or gradient border")
    local restBorder = inputSurface.border.vertexColor
    stub.FireScript(input, "OnEditFocusGained")
    local focusBorder = inputSurface.border.vertexColor
    check(focusBorder ~= nil and (focusBorder[1] ~= restBorder[1] or focusBorder[4] ~= restBorder[4]),
        "input focus should switch to flat focus border")
    stub.FireScript(input, "OnEditFocusLost")
    local lostBorder = inputSurface.border.vertexColor
    check(lostBorder[1] == restBorder[1] and lostBorder[4] == restBorder[4],
        "input blur should restore normal border")
    local search = UI:CreateSearchBox(parent, { width = 220, placeholder = "Search", onChange = function(t) typed = t end })
    search:SetText("ore")
    check(search:GetText() == "ore", "CreateSearchBox SetText failed")
    search:Clear()
    check(search:GetText() == "", "CreateSearchBox Clear failed")
    local area = UI:CreateTextArea(parent, { width = 300, height = 120, value = "line1" })
    area:SetText("line2")
    check(area:GetText() == "line2", "CreateTextArea SetText failed")

    local sliderValue
    local slider = UI:CreateSlider(parent, { min = 0, max = 10, step = 1, value = 4, onChange = function(v) sliderValue = v end })
    check(type(slider.SetEnabled) == "function", "slider SetEnabled missing")
    check(slider.track.texture ~= nil and slider.track.texture:find("ui_round_2.tga", 1, true) ~= nil,
        "slider track should use rounded mask")
    check(slider.track.gradient ~= nil and slider.fill.gradient ~= nil,
        "slider track and fill should use vertical gradients")
    local dropdown = UI:CreateDropdown(parent, {
        width = 160,
        items = function() return { { value = "a", text = "A" }, { value = "b", text = "B" } } end,
        onChange = function(v) sliderValue = v end,
    })
    dropdown:SetText("A")
    check(dropdown:GetValue() == nil, "dropdown initial value should be nil")

    local selected
    local list = UI:CreateList(parent, {
        rowHeight = 26, rowWidth = 500, emptyText = "Nothing",
        onSelect = function(entry, index) selected = entry.name .. index end,
        onBind = function(row, entry)
            if not row.label then
                row.label = UI:CreateLabel(row, { x = 6, y = -4, width = 400 })
            end
            row.label:SetText(entry.name)
        end,
    })
    list:SetData({ { name = "One" }, { name = "Two" } })
    check(list:GetEntryCount() == 2, "list count")
    check(list.empty:IsShown() == false, "list empty state should hide with data")
    local barPoint, _, _, barX = list.scroll.customBar:GetPoint(1)
    checkEqual(barPoint, "TOPRIGHT", "scrollbar anchor point")
    checkEqual(barX, 20, "list scrollbar should sit in the right gutter, not over rows")
    list.rows[1]:GetScript("OnClick")(list.rows[1])
    check(selected == "One1", "list onSelect failed: " .. tostring(selected))
    list:SetData({})
    check(list.empty:IsShown() == true, "list empty state should show when empty")

    local sorted
    local table = UI:CreateTable(parent, {
        columns = {
            { key = "name", title = "Name", width = 200, sortable = true },
            { key = "value", title = "Value", width = 100, align = "right", sortable = true },
        },
        sortKey = "value", sortAsc = true,
        onSelect = function(row) sorted = row end,
    })
    table:SetRows({ { name = "B", value = 2 }, { name = "A", value = 1 } })
    check(table.list:GetEntryCount() == 2, "table row count")
    check(table.rows[1].name == "A", "table default sort failed")
    table.list.rows[1]:GetScript("OnClick")(table.list.rows[1])
    check(sorted ~= nil and sorted.name == "A", "table row select failed")

    local card = UI:CreateCard(parent, { width = 200, height = 48, selected = true })
    card:SetSelected(false)
    check(card._state == "normal", "card state reset failed")
    check(type(card._wmSurface.fill.texture) == "string"
        and card._wmSurface.fill.texture:find("ui_round_4.tga", 1, true) ~= nil,
        "bordered cards should use the 4 px rounded mask")
    local charHeightRow = UI:CreateCharacterRow(parent, { width = 440 })
    checkEqual(charHeightRow:GetHeight(), UI.Style.sizes.rowHeightSingle or 32,
        "bordered character rows should use the roomier single-line height")
    check(type(charHeightRow._wmSurface.fill.texture) == "string"
        and charHeightRow._wmSurface.fill.texture:find("ui_round_4.tga", 1, true) ~= nil,
        "bordered business rows should use the 4 px rounded mask")
    local twoLineHeightRow = UI:CreateCharacterRow(parent, { width = 440, twoLine = true })
    checkEqual(twoLineHeightRow:GetHeight(), UI.Style.sizes.rowHeightDouble or 42,
        "two-line bordered rows should use the taller double-line height")
    local progress = UI:CreateProgressBar(parent, { width = 200, height = 14 })
    progress:SetValue(0.5, "50%")
    check(progress.label:GetText() == "50%", "progress text failed")
    local badge = UI:CreateBadge(parent, { text = "OK", color = "good" })
    badge:SetText("New", "warn")
    check(badge.label:GetText() == "New", "badge SetText failed")
    local empty = UI:CreateEmptyState(parent, { text = "Empty", x = 0, y = -10, width = 300 })
    check(empty:GetText() == "Empty", "empty state text failed")

    local confirmAccepted = false
    local dialog = UI:ShowConfirmDialog({
        title = "Delete", message = "Sure?", confirmText = "Delete", danger = true,
        onConfirm = function() confirmAccepted = true end,
    })
    check(dialog ~= nil and dialog:IsShown(), "confirm dialog not shown")
    checkEqual(dialog:GetFrameStrata(), "FULLSCREEN_DIALOG",
        "confirm dialog should sit above the main window strata")
    check(dialog:GetFrameLevel() >= 100, "confirm dialog should use a high frame level")
    checkEqual(dialog.toplevel, true, "confirm dialog should be top-level")
    dialog.confirm:GetScript("OnClick")(dialog.confirm)
    check(confirmAccepted == true, "confirm dialog callback failed")

    -- Data & formatting
    check(UI:FormatNumber(15000) == "15.0K", "FormatNumber failed")
    check(UI:FormatDuration(125) ~= "", "FormatDuration failed")
    check(UI:FormatPercent(0.5) == "50%", "FormatPercent failed")
    local item = UI.Data.Item(12345)
    check(type(item) == "table" and item.id == 12345 and type(item.name) == "string" and type(item.icon) == "string",
        "UI.Data.Item fallback failed")
    local spell = UI.Data.Spell(133)
    check(type(spell) == "table" and spell.id == 133 and type(spell.name) == "string", "UI.Data.Spell failed")
    local toy = UI.Data.Toy(12345)
    check(type(toy) == "table" and toy.id == 12345 and type(toy.name) == "string", "UI.Data.Toy failed")
    local classInfo = UI.Data.ClassInfo("MAGE", 8)
    check(classInfo.token == "MAGE" and type(classInfo.color) == "table" and type(classInfo.icon) == "string",
        "UI.Data.ClassInfo failed")
    check(type(UI.Data.QualityColor(4)) == "table", "UI.Data.QualityColor failed")
    check(type(UI.Data.Recipe(1)) == "table", "UI.Data.Recipe failed")

    -- Business components
    local charRow = UI:CreateCharacterRow(parent, { width = 440, showLevel = true, showItemLevel = true })
    charRow:SetCharacter({ name = "Tester", classFile = "MAGE", classID = 8, level = 80, ilvl = 620 })
    check(charRow.nameLabel:GetText() == "Tester", "CharacterRow name failed")
    check(charRow.classIcon ~= nil, "CharacterRow class icon missing")

    local itemButton = UI:CreateItemButton(parent, { itemID = 12345, count = 5 })
    check(itemButton:GetItem() ~= nil and itemButton:GetItem().id == 12345, "ItemButton SetItem failed")
    itemButton:SetCount(3)
    check(itemButton.count:GetText() == "3", "ItemButton count failed")

    local spellButton = UI:CreateSpellButton(parent, { spellID = 133 })
    check(spellButton:GetSpell() ~= nil and spellButton:GetSpell().id == 133, "SpellButton failed")
    local toyButton = UI:CreateToyButton(parent, { itemID = 12345 })
    check(toyButton:GetToy() ~= nil and toyButton:GetToy().id == 12345, "ToyButton failed")

    local money = UI:CreateMoneyFrame(parent, { width = 150 })
    money:SetCopper(123456)
    check(money:GetCopper() == 123456, "MoneyFrame failed")
    check(type(money.label:GetText()) == "string" and money.label:GetText() ~= "", "MoneyFrame text empty")

    local profRow = UI:CreateProfessionRow(parent, { width = 300 })
    profRow:SetProfession({ professionId = "mining", skill = 75, maxSkill = 100 })
    check(profRow.valueLabel:GetText() == "75/100", "ProfessionRow value failed")
    local recipeRow = UI:CreateRecipeRow(parent, { width = 456 })
    recipeRow:SetRecipe({ name = "Test Recipe", learned = true, skillUp = 2 })
    check(recipeRow.nameLabel:GetText() == "Test Recipe", "RecipeRow name failed")
end)

test("leveling bar business component matches reference layout", function()
    local UI = hostNS.UI
    local parent = CreateFrame("Frame", nil, _G.UIParent)
    parent:SetSize(948, 400)
    local bar = UI:CreateLevelingBar(parent, { x = 20, y = -30 })
    check(bar ~= nil, "CreateLevelingBar failed")
    checkEqual(bar:GetWidth(), 450, "default leveling bar width")
    checkEqual(bar:GetHeight(), 64, "default leveling bar height")
    checkEqual(bar.track:GetHeight(), 12, "progress bar height")
    local topPoint, _, _, _, topY = bar.levelText:GetPoint(1)
    checkEqual(topPoint, "BOTTOMLEFT", "level text anchor point")
    checkEqual(topY, -27, "bar text should overlap only the top 3 px of the bar")
    checkEqual(bar.levelText:GetFontObject(), "GameFontNormalHuge", "level font")
    check(bar.levelText.fontFlags == "THICKOUTLINE", "level outline")
    checkEqual(bar.xpText:GetFontObject(), "GameFontNormal", "hud text font")
    check(bar.xpText.fontFlags == "OUTLINE", "hud text outline")
    check(bar.currentFill.gradient ~= nil and bar.currentFill.gradient.orientation == "HORIZONTAL",
        "progress fill should use a horizontal micro-gradient")
    check(bar.currentFill:GetHeight() == 12, "progress fill height follows the taller bar")
    check(bar.currentSheen ~= nil and bar.currentSheen:GetHeight() == 1,
        "progress bar should have a 1 px top highlight sheen")

    bar:SetData({
        levelText = "等级 70",
        xpText = "3.3万 / 5.9万 (剩余 2.5万)",
        percentText = "56.7% (77%)",
        etaText = "预计-- (0经验/时)",
        completedLabel = "已完成",
        completedText = "20.2%",
        restedLabel = "双倍",
        restedText = "105.2%",
        progress = 0.567,
        completed = 0.202,
        pending = 0,
        rested = 1.052,
    })
    checkEqual(bar.levelText:GetText(), "等级 70", "level text")
    checkEqual(bar.xpText:GetText(), "3.3万 / 5.9万 (剩余 2.5万)", "xp text")
    checkEqual(bar.percentText:GetText(), "56.7% (77%)", "percent text")
    checkEqual(bar.etaText:GetText(), "预计-- (0经验/时)", "eta text")
    local bottomLabels = {
        bar.etaText, bar.completedLabel, bar.completedValue, bar.restedLabel, bar.restedValue,
    }
    for _, label in ipairs(bottomLabels) do
        checkEqual(label:GetFontObject(), "GameFontNormal", "bottom HUD font object should match")
        checkEqual(label.fontSize, bar.xpText.fontSize, "bottom HUD font size should match")
        checkEqual(label.fontFlags, "OUTLINE", "bottom HUD outline should match")
    end
    checkEqual(bar.completedValue:GetText(), "20.2%", "completed value")
    checkEqual(bar.restedValue:GetText(), "105.2%", "rested value")
    checkEqual(bar.currentFill:GetWidth(), 255, "current XP fill width")
    checkEqual(bar.currentSheen:GetWidth(), 255, "current fill sheen width")
    checkEqual(bar.currentSheen:GetHeight(), 1, "current fill sheen height")
    check(bar.currentSheen:IsShown(), "current fill sheen shown")
    checkEqual(bar.completedFill:GetWidth(), 91, "completed quest overlay width")
    checkEqual(bar.restedFill:GetWidth(), 195, "rested overlay width")
    check(bar.restedFill.gradient ~= nil and bar.restedFill.gradient.orientation == "HORIZONTAL",
        "rested overlay should use a horizontal micro-gradient")
    check(bar.completedFill.gradient ~= nil and bar.completedFill.gradient.orientation == "HORIZONTAL",
        "completed overlay should use a horizontal micro-gradient")
    check(bar.currentFill:IsShown() and bar.completedFill:IsShown() and bar.restedFill:IsShown(),
        "bar segments shown")
    check(not bar.pendingFill:IsShown(), "pending overlay hidden when empty")
    local _, _, _, px, py = bar.currentFill:GetPoint(1)
    checkEqual(px, 0, "current fill starts at bar left")
    checkEqual(py, -24, "bar top offset")
    local _, _, _, cx = bar.completedFill:GetPoint(1)
    checkEqual(cx, 255, "completed overlay starts at current XP edge")
    local _, _, _, rx = bar.restedFill:GetPoint(1)
    checkEqual(rx, 255, "rested overlay starts at current XP edge")
    local cpoint, crel, crelPoint, crx, cry = bar.restedValue:GetPoint(1)
    checkEqual(cpoint, "TOPRIGHT", "rested value anchor")
    checkEqual(crel, bar, "rested value relative frame")
    checkEqual(crelPoint, "TOPRIGHT", "rested value relative point")
    checkEqual(crx, -4, "rested value right inset")
    checkEqual(cry, -44, "bottom row offset")
    local rpoint, rrel, rrelPoint, rlx = bar.restedLabel:GetPoint(1)
    checkEqual(rpoint, "TOPRIGHT", "rested label anchor")
    checkEqual(rrel, bar.restedValue, "rested label chains to value")
    checkEqual(rrelPoint, "TOPLEFT", "rested label attaches to value left edge")
    checkEqual(rlx, 0, "rested label should have no gap after value")
    local _, _, _, clx = bar.completedLabel:GetPoint(1)
    checkEqual(clx, 0, "completed label should have no gap after value")

    bar:SetOptions({ showCompleted = false, showRested = false, showRate = false, showXp = false })
    check(not bar.completedLabel:IsShown() and not bar.completedValue:IsShown(),
        "completed stat hidden by option")
    check(not bar.completedFill:IsShown(), "completed overlay hidden by option")
    check(not bar.restedFill:IsShown(), "rested overlay hidden by option")
    check(not bar.etaText:IsShown(), "eta hidden by option")
    check(not bar.xpText:IsShown() and not bar.percentText:IsShown(), "xp text hidden by option")
    check(bar.levelText:IsShown(), "level unaffected by xp option")

    bar:SetOptions({ showCompleted = true, showRested = false })
    check(bar.completedValue:IsShown(), "completed stat restored")
    local _, _, _, ncx = bar.completedValue:GetPoint(1)
    checkEqual(ncx, -4, "completed value anchors to right edge when rested hidden")
    bar:SetData({ progress = 0.5, completed = 0.2, pending = 0.1, rested = 1.0 })
    checkEqual(bar.pendingFill:GetWidth(), 45, "pending overlay width")
    local _, _, _, ppx = bar.pendingFill:GetPoint(1)
    checkEqual(ppx, 315, "pending overlay starts after completed quest XP")

    local overflowBar = UI:CreateLevelingBar(parent, { x = 20, y = -160 })
    overflowBar:SetData({
        levelText = "等级 70",
        etaText = "预计12小时46分 (13,944经验/时)",
        etaShortText = "预计12小时46分",
        completedLabel = "已完成",
        completedText = "6.6%",
        restedLabel = "双倍",
        restedText = "149.7%",
        progress = 0.5,
        completed = 0.2,
        pending = 0,
        rested = 0.2,
    })
    checkEqual(overflowBar.etaText:GetText(), "预计12小时46分 (13,944经验/时)",
        "short ETA text should fit without fallback")
    check(overflowBar.etaText:GetWidth() < 450, "ETA width should be clamped to available space")
    overflowBar:SetData({
        levelText = "等级 70",
        etaText = string.rep("长", 80),
        etaShortText = "预计12小时46分",
        completedLabel = "已完成",
        completedText = "6.6%",
        restedLabel = "双倍",
        restedText = "149.7%",
        progress = 0.5,
        completed = 0.2,
        pending = 0,
        rested = 0.2,
    })
    checkEqual(overflowBar.etaText:GetText(), "预计12小时46分", "long ETA should fall back to short text")
end)

test("leveling HUD scans quest XP and fills panel payload", function()
    local lifecycle = hostNS.Lifecycle
    checkEqual(lifecycle:IsFeatureActive("leveling", "leveling.hud"), true,
        "HUD feature should auto-enable by default below max level")
    local oldReward = _G.GetQuestLogRewardXP
    local oldUnitXP = _G.UnitXP
    local oldUnitXPMax = _G.UnitXPMax
    local oldRested = _G.GetXPExhaustion
    local oldQuestLog = _G.C_QuestLog
    local oldUnitLevel = _G.UnitLevel
    _G.GetQuestLogRewardXP = function(questID)
        if questID == 9001 then return 20000 end
        if questID == 9002 then return 5000 end
        return 0
    end
    _G.UnitXP = function() return 30000 end
    _G.UnitXPMax = function() return 50000 end
    _G.GetXPExhaustion = function() return 40000 end
    _G.C_QuestLog = {
        GetNumQuestLogEntries = function() return 2, 2 end,
        GetInfo = function(index)
            return { questID = index == 1 and 9001 or 9002, isHeader = false }
        end,
        IsComplete = function(questID) return questID == 9001 end,
        ReadyForTurnIn = function(questID) return questID == 9001 end,
        IsFailed = function() return false end,
    }
    lifecycle:SetFeatureEnabled("leveling", "leveling.hud", false)
    local ok, err = lifecycle:SetFeatureEnabled("leveling", "leveling.hud", true)
    check(ok == true, "enabling leveling HUD failed: " .. tostring(err))
    stub.FireEvent("QUEST_LOG_UPDATE")
    stub.FireEvent("PLAYER_XP_UPDATE")
    stub.FlushTimers()
    local module = hostNS.Registry:GetModule("leveling")
    check(module ~= nil, "leveling module missing")
    local levelingNS = _G.__addonNS["WarbandMate_Leveling"]
    local levelingL = levelingNS and levelingNS.L or {}
    checkEqual(levelingL.WM_LVL_HUD_ETA_FMT, "预计%s (%s经验/时)", "leveling HUD ETA format")
    checkEqual(levelingL.WM_LVL_HUD_ETA_NONE_FMT, "预计-- (%s经验/时)", "leveling HUD zero-rate format")
    checkEqual(levelingL.WM_LVL_HUD_ETA_SHORT_FMT, "预计%s", "leveling HUD short ETA format")
    checkEqual(levelingL.WM_LVL_HUD_ETA_NONE_SHORT_FMT, "预计--", "leveling HUD short zero ETA format")
    local progress = module.db.data.progress
    checkEqual(progress.questCompletedXP, 20000, "completed quest XP scan")
    checkEqual(progress.questPendingXP, 5000, "pending quest XP scan")
    local frame = _G.WarbandMateLevelingHUDFrame
    check(frame ~= nil, "leveling HUD frame missing")
    local centerX = math.floor((_G.UIParent:GetWidth() - frame:GetWidth()) / 2 + 0.5)
    local hp, _, hpRelPoint, hx, hy = frame:GetPoint(1)
    checkEqual(hp, "TOPLEFT", "HUD default left anchor")
    checkEqual(hpRelPoint, "TOPLEFT", "HUD default relative point")
    checkEqual(hx, centerX, "HUD default centered x")
    checkEqual(hy, -24, "HUD default top inset")
    checkEqual(frame.levelText:GetText(), "等级 80", "HUD level text")
    checkEqual(frame.xpText:GetText(), "3万 / 5万 (剩余 2万)", "HUD compact XP text")
    checkEqual(frame.percentText:GetText(), "60.0% (100%)", "HUD percent with completed quest projection")
    checkEqual(frame.completedLabel:GetText(), "已完成", "HUD completed label")
    checkEqual(frame.completedValue:GetText(), "40%", "HUD completed percentage")
    checkEqual(frame.restedLabel:GetText(), "双倍", "HUD rested label")
    checkEqual(frame.restedValue:GetText(), "80%", "HUD rested percentage")
    checkEqual(frame.etaText:GetText(), "预计-- (0经验/时)", "HUD zero rate text")
    checkEqual(frame.currentFill:GetWidth(), 270, "HUD current fill width")
    checkEqual(frame.completedFill:GetWidth(), 180, "HUD completed overlay width")

    -- Dragging from a TOP/TOP anchor must still save normal top-left offsets.
    local oldHud = module.db.data.hud
    module.db.data.hud = nil
    frame:ClearAllPoints()
    frame:SetPoint("TOP", _G.UIParent, "TOP", 0, -24)
    local onDragStop = frame:GetScript("OnDragStop")
    check(type(onDragStop) == "function", "HUD drag stop handler missing")
    onDragStop(frame)
    local savedHud = module.db.data.hud
    check(savedHud ~= nil and savedHud.x == centerX and savedHud.y == -24,
        "HUD drag should save normalized top-center coordinates")
    local sp, _, _, sx, sy = frame:GetPoint(1)
    checkEqual(sp, "TOPLEFT", "HUD normalized anchor after drag")
    checkEqual(sx, centerX, "HUD normalized x after drag")
    checkEqual(sy, -24, "HUD normalized y after drag")
    module.db.data.hud = oldHud

    -- Auto-load gate: hidden at max level, shown again when below the cap.
    _G.UnitLevel = function() return 90 end
    stub.FireEvent("PLAYER_LEVEL_UP", 90)
    check(not frame:IsShown(), "HUD should auto-hide at max level")
    _G.UnitLevel = oldUnitLevel
    stub.FireEvent("PLAYER_ENTERING_WORLD")
    check(frame:IsShown(), "HUD should auto-show below max level")

    lifecycle:SetFeatureEnabled("leveling", "leveling.hud", false)
    _G.GetQuestLogRewardXP = oldReward
    _G.UnitXP = oldUnitXP
    _G.UnitXPMax = oldUnitXPMax
    _G.GetXPExhaustion = oldRested
    _G.C_QuestLog = oldQuestLog
    _G.UnitLevel = oldUnitLevel
end)

test("floating stats and fishing panels: compact layout and movement controls", function()
    local UI = hostNS.UI
    local lifecycle = hostNS.Lifecycle
    local oldShift, oldCtrl, oldAlt = _G.IsShiftKeyDown, _G.IsControlKeyDown, _G.IsAltKeyDown
    local shiftDown, ctrlDown, altDown = false, false, false
    _G.IsShiftKeyDown = function() return shiftDown end
    _G.IsControlKeyDown = function() return ctrlDown end
    _G.IsAltKeyDown = function() return altDown end

    -- Stats panel: no title, focused two-character rows, aligned columns.
    local statsModule = hostNS.Registry:GetModule("statspanel")
    check(statsModule ~= nil, "statspanel module missing")
    local statsFeature = statsModule.featuresByID["statspanel.show"]
    check(statsFeature ~= nil, "statspanel feature missing")
    local okStats, errStats = lifecycle:SetFeatureEnabled("statspanel", "statspanel.show", true)
    check(okStats == true, "statspanel enable failed: " .. tostring(errStats))
    local statsFrame = _G.WarbandMateStatsPanel
    check(statsFrame ~= nil and statsFrame.rows ~= nil, "stats panel frame/rows missing")
    check(statsFrame.title == nil, "stats panel should not render a title")
    checkEqual(statsFrame.rows.itemLevel.label:GetText(), "装等", "item level label")
    checkEqual(statsFrame.rows.itemLevel.value:GetText(), "625.0", "item level value")
    checkEqual(statsFrame.rows.intellect.label:GetText(), "智力", "intellect label")
    check(statsFrame.rows.intellect.label:IsShown(), "primary intellect row shown")
    check(not statsFrame.rows.strength.label:IsShown() and not statsFrame.rows.agility.label:IsShown(),
        "inactive primary attributes hidden")
    check(statsFrame.rows.stamina.label:GetText() == "耐力" and statsFrame.rows.armor.label:GetText() == "护甲",
        "stamina and armor labels")
    check(statsFrame.rows.crit.label:GetText() == "爆击" and statsFrame.rows.speed.label:GetText() == "移速",
        "secondary attribute labels")
    check(statsFrame.rows.crit.label:IsShown(), "secondary crit row shown")
    check(not statsFrame.rows.health and not statsFrame.rows.power and not statsFrame.rows.gold,
        "obsolete health/power/gold rows removed")
    local lp, lx = statsFrame.rows.intellect.label:GetPoint(1)
    local vp, vx = statsFrame.rows.intellect.value:GetPoint(1)
    check(lp == "TOPLEFT" and lx == 10, "stat labels left aligned")
    check(vp == "TOPRIGHT" and vx == -10, "stat values right aligned")

    local statsMoves = 0
    local oldStatsStart = statsFrame.StartMoving
    statsFrame.StartMoving = function() statsMoves = statsMoves + 1 end
    local statsDrag = statsFrame:GetScript("OnDragStart")
    check(type(statsDrag) == "function", "stats panel drag handler missing")
    statsDrag(statsFrame)
    checkEqual(statsMoves, 0, "stats drag requires shift by default")
    shiftDown = true
    statsDrag(statsFrame)
    checkEqual(statsMoves, 1, "stats drag works with shift held")
    lifecycle:SetFeatureOption(statsModule, statsFeature, "allowMove", false)
    statsDrag(statsFrame)
    checkEqual(statsMoves, 1, "move switch off blocks stats dragging")
    lifecycle:SetFeatureOption(statsModule, statsFeature, "allowMove", true)
    lifecycle:SetFeatureOption(statsModule, statsFeature, "moveModifier", "ctrl")
    statsDrag(statsFrame)
    checkEqual(statsMoves, 1, "stats drag ignores old shift modifier after switch")
    ctrlDown = true
    statsDrag(statsFrame)
    checkEqual(statsMoves, 2, "stats drag works with configured ctrl modifier")
    ctrlDown = false
    shiftDown = false
    statsFrame.StartMoving = oldStatsStart
    lifecycle:SetFeatureOption(statsModule, statsFeature, "moveModifier", "shift")
    lifecycle:SetFeatureEnabled("statspanel", "statspanel.show", false)

    -- Fishing HUD: no title, concise labels, invalid rows hidden, movement config.
    local fishModule = hostNS.Registry:GetModule("fishing")
    check(fishModule ~= nil, "fishing module missing")
    local fishFeature = fishModule.featuresByID["fishing.hud"]
    check(fishFeature ~= nil, "fishing hud feature missing")
    local function FishOptionDef(key)
        for _, option in ipairs(fishFeature.options or {}) do
            if option.key == key then
                return option
            end
        end
        return nil
    end
    for key, default in pairs({
        panelWidth = 180,
        opacity = 1,
        backgroundOpacity = 0,
        rowSpacing = 16,
        horizontalPadding = 10,
        verticalPadding = 8,
    }) do
        local option = FishOptionDef(key)
        check(option ~= nil, "fishing HUD option missing: " .. key)
        checkEqual(option.type, "slider", "fishing HUD option type: " .. key)
        checkEqual(option.default, default, "fishing HUD option default: " .. key)
    end
    local fishWidthOption = FishOptionDef("panelWidth")
    check(fishWidthOption ~= nil and fishWidthOption.min == 120 and fishWidthOption.max == 280,
        "fishing HUD width slider should allow 120-280 px")
    local fishKeys = { "panelWidth", "opacity", "backgroundOpacity", "rowSpacing", "horizontalPadding", "verticalPadding" }
    local fishOldValues = {}
    for _, key in ipairs(fishKeys) do
        local values = fishModule.settings.options["fishing.hud"]
        fishOldValues[key] = values and values[key]
    end
    local okFish, errFish = lifecycle:SetFeatureEnabled("fishing", "fishing.hud", true)
    check(okFish == true, "fishing hud enable failed: " .. tostring(errFish))
    local fishFrame = _G.WarbandMateFishingHUDFrame
    check(fishFrame ~= nil and fishFrame.rows ~= nil, "fishing HUD frame/rows missing")
    check(fishFrame.title == nil, "fishing HUD should not render a title")
    checkEqual(fishFrame.rows.casts.label:GetText(), "抛竿", "fishing casts label")
    checkEqual(fishFrame.rows.rate.label:GetText(), "上钩", "fishing rate label")
    checkEqual(fishFrame.rows.time.label:GetText(), "用时", "fishing time label")
    checkEqual(fishFrame.rows.best.label:GetText(), "最佳", "fishing best label")
    checkEqual(fishFrame.rows.casts.value:GetText(), "0", "fishing zero casts shown")
    check(not fishFrame.rows.rate.label:IsShown(), "invalid catch rate hidden")
    check(not fishFrame.rows.time.label:IsShown(), "invalid elapsed time hidden")
    check(not fishFrame.rows.best.label:IsShown(), "invalid best catch hidden")
    local flp, flx = fishFrame.rows.casts.label:GetPoint(1)
    local fvp, fvx = fishFrame.rows.casts.value:GetPoint(1)
    check(flp == "TOPLEFT" and flx == 10, "fishing labels left aligned")
    check(fvp == "TOPRIGHT" and fvx == -10, "fishing values right aligned")

    local fishMoves = 0
    local oldFishStart = fishFrame.StartMoving
    fishFrame.StartMoving = function() fishMoves = fishMoves + 1 end
    local fishDrag = fishFrame:GetScript("OnDragStart")
    check(type(fishDrag) == "function", "fishing HUD drag handler missing")
    fishDrag(fishFrame)
    checkEqual(fishMoves, 0, "fishing drag requires shift by default")
    shiftDown = true
    fishDrag(fishFrame)
    checkEqual(fishMoves, 1, "fishing drag works with shift held")
    shiftDown = false
    lifecycle:SetFeatureOption(fishModule, fishFeature, "moveModifier", "alt")
    fishDrag(fishFrame)
    checkEqual(fishMoves, 1, "fishing drag ignores old shift modifier")
    altDown = true
    fishDrag(fishFrame)
    checkEqual(fishMoves, 2, "fishing drag works with configured alt modifier")
    altDown = false
    lifecycle:SetFeatureOption(fishModule, fishFeature, "allowMove", false)
    shiftDown = true
    fishDrag(fishFrame)
    checkEqual(fishMoves, 2, "move switch off blocks fishing dragging")
    shiftDown = false
    lifecycle:SetFeatureOption(fishModule, fishFeature, "allowMove", true)
    lifecycle:SetFeatureOption(fishModule, fishFeature, "moveModifier", "shift")
    fishFrame.StartMoving = oldFishStart

    -- Fishing panel appearance settings: transparent default, opacity, width and spacing.
    local fishSurface = fishFrame._wmSurface
    check(fishSurface ~= nil and fishSurface.fill ~= nil and fishSurface.border ~= nil,
        "fishing HUD surface missing")
    local fishBaseFill = UI:GetColor("surfacePanel")
    local function FishFillColor()
        return fishSurface.fill.vertexColor or fishSurface.fill.color
    end
    local function FishClose(actual, expected)
        return type(actual) == "number" and math.abs(actual - expected) < 0.001
    end
    local fishDefaultHeight = fishFrame:GetHeight()
    checkEqual(fishFrame:GetWidth(), 180, "fishing HUD default width")
    check( FishClose(FishFillColor()[4], 0), "fishing HUD default background should be transparent")
    check(fishSurface.border:IsShown() == false, "fishing HUD default border should be hidden")
    lifecycle:SetFeatureOption(fishModule, fishFeature, "backgroundOpacity", 0.5)
    check(FishClose(FishFillColor()[4], fishBaseFill[4] * 0.5),
        "fishing HUD background opacity should scale fill alpha")
    check(fishSurface.border:IsShown() == true, "fishing HUD border should return above zero opacity")
    lifecycle:SetFeatureOption(fishModule, fishFeature, "opacity", 0.6)
    check(FishClose(fishFrame:GetAlpha(), 0.6), "fishing HUD overall opacity should apply")
    lifecycle:SetFeatureOption(fishModule, fishFeature, "backgroundOpacity", 1)
    check(FishClose(FishFillColor()[4], fishBaseFill[4]),
        "fishing HUD background opacity 100% should restore panel fill alpha")
    lifecycle:SetFeatureOption(fishModule, fishFeature, "opacity", 1)
    lifecycle:SetFeatureOption(fishModule, fishFeature, "panelWidth", 120)
    checkEqual(fishFrame:GetWidth(), 120, "fishing HUD width setting should apply 120 px minimum")
    check(fishFrame.rows.casts.label:GetWidth() + fishFrame.rows.casts.value:GetWidth() <= 120 - 20,
        "minimum-width fishing panel columns should not overlap")
    lifecycle:SetFeatureOption(fishModule, fishFeature, "rowSpacing", 24)
    lifecycle:SetFeatureOption(fishModule, fishFeature, "horizontalPadding", 16)
    lifecycle:SetFeatureOption(fishModule, fishFeature, "verticalPadding", 12)
    check(fishFrame:GetHeight() > fishDefaultHeight, "fishing HUD spacing and padding should grow height")
    local fishLabelPoint, fishLabelX, fishLabelY = fishFrame.rows.casts.label:GetPoint(1)
    local fishValuePoint, fishValueX, fishValueY = fishFrame.rows.casts.value:GetPoint(1)
    check(fishLabelPoint == "TOPLEFT" and fishLabelX == 16 and fishLabelY == -12,
        "fishing HUD settings should position labels")
    check(fishValuePoint == "TOPRIGHT" and fishValueX == -16 and fishValueY == -12,
        "fishing HUD settings should align values")
    for _, key in ipairs(fishKeys) do
        local option = FishOptionDef(key)
        lifecycle:SetFeatureOption(fishModule, fishFeature, key,
            fishOldValues[key] ~= nil and fishOldValues[key] or (option and option.default))
    end
    lifecycle:SetFeatureEnabled("fishing", "fishing.hud", false)

    _G.IsShiftKeyDown = oldShift
    _G.IsControlKeyDown = oldCtrl
    _G.IsAltKeyDown = oldAlt
    check(type(UI.EnablePanelDrag) == "function" and type(UI.IsMoveModifierDown) == "function",
        "shared panel drag helpers missing")
end)

test("teleport compendium groups grid rows and casts securely", function()
    local UI = hostNS.UI
    local parent = CreateFrame("Frame", nil, _G.UIParent)
    parent:SetSize(948, 520)
    local rightClicks = {}
    local grid = UI:CreateGroupedActionGrid(parent, {
        width = 900,
        columns = 2,
        rowHeight = 28,
        gapX = 8,
        gapY = 4,
        headerHeight = 22,
        sectionGap = 10,
        leftPadding = 0,
        rightPadding = 4,
        emptyText = "Nothing here",
        onRightClick = function(button, entry)
            rightClicks[#rightClicks + 1] = entry and entry.id or 0
        end,
    })
    check(type(grid.SetSections) == "function", "grouped action grid SetSections missing")
    local sections = {
        { key = "home", title = "Home", items = {
            { key = "item:6948", kind = "item", id = 6948, name = "Hearthstone", icon = "Interface\\Icons\\INV_Misc_Rune_01" },
            { key = "spell:3561", kind = "spell", id = 3561, name = "Teleport: Stormwind", icon = "Interface\\Icons\\Spell_Arcane_TeleportStormwind" },
            { key = "toy:54452", kind = "toy", id = 54452, name = "Ethereal Portal", icon = "Interface\\Icons\\Ability_Mage_NetherwindPresence" },
        } },
        { key = "classic", title = "Classic", items = {
            { key = "item:28585", kind = "item", id = 28585, name = "Ruby Slippers", icon = "Interface\\Icons\\INV_Boots_Cloth_09" },
        } },
    }
    grid:SetSections(sections)
    checkEqual(grid:GetEntryCount(), 4, "grouped grid entry count")
    checkEqual(grid.headers[1]:GetText(), "Home", "grouped grid first header")
    checkEqual(grid.headers[2]:GetText(), "Classic", "grouped grid second header")
    check(grid.headers[1]:IsShown() and grid.headers[2]:IsShown(), "grouped grid section headers shown")
    check(#grid.buttons >= 4, "grouped grid buttons missing")
    local itemButton, spellButton, toyButton = grid.buttons[1], grid.buttons[2], grid.buttons[3]
    checkEqual(itemButton:GetAttribute("type1"), "macro", "item grid button uses secure macro")
    checkEqual(itemButton:GetAttribute("macrotext1"), "/use item:6948", "item grid button macro text")
    checkEqual(spellButton:GetAttribute("type1"), "spell", "spell grid button uses secure spell")
    checkEqual(spellButton:GetAttribute("spell1"), 3561, "spell grid button spell id")
    checkEqual(toyButton:GetAttribute("type1"), "macro", "toy grid button uses secure macro")
    checkEqual(toyButton:GetAttribute("macrotext1"), "/use item:54452", "toy grid button macro text")
    check(itemButton:GetAttribute("type2") == nil and itemButton:GetAttribute("macrotext2") == nil,
        "right click must not inherit a protected action")
    checkEqual(toyButton.label:GetText(), "Ethereal Portal", "grid button label text")
    local clicks = itemButton:GetRegisteredClicks()
    check(clicks ~= nil and clicks[1] == "AnyUp" and clicks[2] == "AnyDown",
        "secure action buttons register both press and release clicks")
    local _, _, _, x1, y1 = itemButton:GetPoint(1)
    local _, _, _, x2, y2 = spellButton:GetPoint(1)
    local _, _, _, x3, y3 = toyButton:GetPoint(1)
    check(x2 > x1 and y2 == y1, "grouped grid lays out two columns on the same row")
    check(x3 == x1 and y3 < y1, "grouped grid wraps to the next row")
    stub.FireScript(itemButton, "PostClick", "RightButton", true)
    checkEqual(#rightClicks, 0, "right mouse down does not trigger row callback")
    stub.FireScript(itemButton, "PostClick", "RightButton", false)
    checkEqual(#rightClicks, 1, "right mouse up triggers row callback")
    checkEqual(rightClicks[1], 6948, "row callback receives bound entry")
    grid:SetSections({})
    checkEqual(grid:GetEntryCount(), 0, "empty grouped grid entry count")
    check(grid.empty ~= nil and grid.empty:IsShown(), "grouped grid shows empty state")
    check(not grid.buttons[1]:IsShown(), "unused grouped grid buttons hidden")

    -- Teleport view: 3-column icon cards, availability states and rich interactions.
    local tpNS = _G.__addonNS["WarbandMate_Teleport"]
    local L = tpNS and tpNS.L or {}
    local oldGetItemCount = _G.C_Item.GetItemCount
    local oldGetIconByID = _G.C_Item.GetItemIconByID
    local oldGetSpellTexture = _G.C_Spell.GetSpellTexture
    local oldPlayerHasToy = rawget(_G, "PlayerHasToy")
    local oldIsPlayerSpell = rawget(_G, "IsPlayerSpell")
    local teleportDB = _G.WarbandMate_TeleportDB
    local hadFavorites = type(teleportDB.teleportFavorites) == "table"
    local oldFavorite = hadFavorites and teleportDB.teleportFavorites["item:6948"] or nil
    if not hadFavorites then
        teleportDB.teleportFavorites = {}
    end
    _G.C_Item.GetItemCount = function(itemID)
        return itemID == 6948 and 1 or 0
    end
    _G.C_Item.GetItemIconByID = function(itemID)
        return 100000 + (tonumber(itemID) or 0)
    end
    _G.C_Spell.GetSpellTexture = function(spellID)
        return 200000 + (tonumber(spellID) or 0)
    end
    rawset(_G, "PlayerHasToy", function(itemID)
        return itemID == 54452
    end)
    rawset(_G, "IsPlayerSpell", function(spellID)
        return spellID == 3561
    end)

    local function RestoreTeleportFixtures()
        _G.C_Item.GetItemCount = oldGetItemCount
        _G.C_Item.GetItemIconByID = oldGetIconByID
        _G.C_Spell.GetSpellTexture = oldGetSpellTexture
        rawset(_G, "PlayerHasToy", oldPlayerHasToy)
        rawset(_G, "IsPlayerSpell", oldIsPlayerSpell)
        if teleportDB.teleportFavorites then
            teleportDB.teleportFavorites["item:6948"] = oldFavorite
        end
    end

    local viewOk, viewErr = xpcall(function()
        local module = hostNS.Registry:GetModule("teleport")
        check(module ~= nil, "teleport module missing")
        local view = module.views and module.views[1]
        check(view ~= nil and view.id == "teleport.list", "teleport list view missing")
        local frame = CreateFrame("Frame", nil, _G.UIParent)
        local ctx = module._viewContext
        check(ctx ~= nil, "teleport view context missing")
        view.create(frame, ctx)
        local panel = frame.teleportPanel
        local tgrid = frame.teleportGrid
        check(panel ~= nil and tgrid ~= nil, "teleport view did not create grouped grid")
        checkEqual(tgrid.variant, "card", "teleport grid should use card variant")
        check(#panel.allEntries >= 85, "teleport catalog size")
        local ids = {}
        for _, entry in ipairs(panel.allEntries) do
            ids[entry.id] = true
        end
        check(ids[30544] and ids[18984] and ids[18986], "engineering teleport item ids corrected")
        check(not ids[23486] and not ids[23489] and not ids[36954] and not ids[36955], "invalid catalog ids removed")
        local total = #panel.allEntries

        -- Available-only filter is selected by default; availability uses color styling.
        checkEqual(panel.availableOnly, true, "teleport available-only filter should default on")
        checkEqual(panel.availableCheckbox:GetChecked(), true, "available-only checkbox default checked")
        checkEqual(tgrid:GetEntryCount(), 3, "default available-only cards count")
        local defaultSections = {}
        for _, section in ipairs(tgrid.sections) do
            defaultSections[#defaultSections + 1] = section.key
        end
        checkEqual(#defaultSections, 2, "default available-only should only show sections with available entries")
        checkEqual(defaultSections[1], "home", "default available-only home section")
        checkEqual(defaultSections[2], "classic", "default available-only classic section")
        for _, button in ipairs(tgrid.buttons) do
            if button:IsShown() then
                local entry = button._entry
                check(entry ~= nil and entry.available == true, "default cards should all be available")
                checkEqual(entry.subtitle, entry.kindLabel, "card subtitle should show kind only")
                checkEqual(button.subtitle:GetText(), entry.kindLabel, "card subtitle text should show kind only")
                check(entry.subtitle:find("?", 1, true) == nil and entry.subtitle:find("？", 1, true) == nil,
                    "card subtitle should not use status separator")
            end
        end
        panel:SetAvailableOnly(false)
        checkEqual(panel.availableOnly, false, "available-only filter disabled")
        checkEqual(panel.availableCheckbox:GetChecked(), false, "available-only checkbox unchecked")
        checkEqual(tgrid:GetEntryCount(), total, "turning off available-only restores all cards")

        local sectionKeys = {}
        for _, section in ipairs(tgrid.sections) do
            sectionKeys[#sectionKeys + 1] = section.key
        end
        checkEqual(sectionKeys[1], "home", "teleport first section is home")
        checkEqual(sectionKeys[2], "midnight", "teleport expansion sections newest first")
        checkEqual(sectionKeys[#sectionKeys], "classic", "teleport classic section last")
        check(tgrid.headers[1]:GetText() == L.WM_TP_SECTION_HOME
            and tgrid.headers[2]:GetText() == L.WM_TP_SECTION_MIDNIGHT,
            "teleport localized section headers")

        -- Full-width 3-column icon card layout.
        local firstButton, secondButton, thirdButton
        for _, button in ipairs(tgrid.buttons) do
            if button:IsShown() then
                firstButton = firstButton or button
                secondButton = secondButton or (firstButton and button ~= firstButton and button or nil)
                thirdButton = thirdButton or (secondButton and button ~= firstButton and button ~= secondButton and button or nil)
            end
        end
        check(firstButton and secondButton and thirdButton, "teleport cards missing")
        checkEqual(firstButton:GetWidth(), 300, "teleport card width should fill one third")
        checkEqual(firstButton:GetHeight(), 58, "teleport card height")
        local _, _, _, bx1, by1 = firstButton:GetPoint(1)
        local _, _, _, bx2, by2 = secondButton:GetPoint(1)
        local _, _, _, bx3, by3 = thirdButton:GetPoint(1)
        check(bx2 > bx1 and by2 == by1, "teleport cards should flow horizontally")
        check(bx3 > bx2 and by3 == by1, "teleport cards should use three columns")
        checkEqual(bx3 + thirdButton:GetWidth(), 924, "teleport grid should fill the content width")
        check(firstButton.icon ~= nil and firstButton.iconFrame ~= nil, "teleport card icon missing")
        check(firstButton.label ~= nil and firstButton.subtitle ~= nil, "teleport card text missing")
        check(firstButton.favorite ~= nil, "teleport favorite star missing")

        local availableCount = 0
        local goodColor = UI:GetColor("good")
        local mutedColor = UI:GetColor("muted")
        local seenAvailableSpell, seenUnavailableSpell = false, false
        local seenAvailableItem, seenUnavailableItem = false, false
        local seenAvailableToy, seenUnavailableToy = false, false
        for index, button in ipairs(tgrid.buttons) do
            if button:IsShown() then
                local entry = button._entry
                check(entry ~= nil, "teleport button missing entry " .. index)
                check(type(entry.available) == "boolean", "teleport entry availability missing")
                check(type(entry.subtitle) == "string" and entry.subtitle ~= "",
                    "teleport entry subtitle missing")
                checkEqual(entry.subtitle, entry.kindLabel, "teleport entry subtitle should be kind label only")
                checkEqual(button.subtitle:GetText(), entry.kindLabel, "teleport card subtitle should be kind label only")
                check(entry.subtitle:find("?", 1, true) == nil and entry.subtitle:find("？", 1, true) == nil,
                    "teleport subtitle should not contain status separator")
                check(button.label:GetText() == entry.name, "teleport card name mismatch")
                if entry.kind == "spell" then
                    check(button.icon.texture == 200000 + entry.id, "teleport spell icon wrong")
                elseif entry.kind == "item" or entry.kind == "toy" then
                    check(button.icon.texture == 100000 + entry.id, "teleport item/toy icon wrong")
                end
                if entry.available then
                    availableCount = availableCount + 1
                    if entry.kind == "spell" then
                        seenAvailableSpell = true
                        checkEqual(button:GetAttribute("type1"), "spell", "teleport spell uses secure cast")
                        checkEqual(button:GetAttribute("spell1"), entry.id, "teleport spell attribute id")
                    else
                        if entry.kind == "item" then seenAvailableItem = true else seenAvailableToy = true end
                        checkEqual(button:GetAttribute("type1"), "macro", "teleport item/toy uses secure macro")
                        checkEqual(button:GetAttribute("macrotext1"), "/use item:" .. tostring(entry.id), "teleport item macro id")
                    end
                    check(button._iconDesaturated == false, "available card icon should be full color")
                    checkEqual(button.icon:GetAlpha(), 1, "available icon alpha")
                    local subtitleColor = button.subtitle.textColor
                    check(subtitleColor ~= nil and math.abs(subtitleColor[1] - goodColor[1]) < 0.001,
                        "available card subtitle should use good color style")
                else
                    if entry.kind == "spell" then
                        seenUnavailableSpell = true
                    elseif entry.kind == "item" then
                        seenUnavailableItem = true
                    else
                        seenUnavailableToy = true
                    end
                    check(button:GetAttribute("type1") == nil and button:GetAttribute("macrotext1") == nil,
                        "unavailable card must not carry a protected action")
                    check(button._iconDesaturated == true, "unavailable card icon should be desaturated")
                    check(button.icon:GetAlpha() ~= 1, "unavailable card icon should be dimmed")
                    local subtitleColor = button.subtitle.textColor
                    check(subtitleColor ~= nil and math.abs(subtitleColor[1] - mutedColor[1]) < 0.001,
                        "unavailable card subtitle should use muted color style")
                end
                check(button:GetAttribute("type2") == nil, "teleport right click reserved")
            end
        end
        checkEqual(availableCount, 3, "teleport available fixture count")
        check(seenAvailableSpell and seenUnavailableSpell, "teleport should show available and unavailable spells")
        check(seenAvailableItem and seenUnavailableItem, "teleport should show available and unavailable items")
        check(seenAvailableToy and seenUnavailableToy, "teleport should show collected and uncollected toys")
        checkEqual(panel.availableFilteredCount, 3, "available filter count")
        checkEqual(panel.countLabel:GetText(), string.format(L.WM_TP_COUNT_AVAILABLE, total, 3),
            "teleport count label should include available count")

        -- Native GameTooltip previews for cards, matching hovering bag/spellbook entries.
        local tooltip = _G.GameTooltip
        local function CheckNativePreview(button, expectedMethod, expectedArg, label)
            tooltip:ClearLines()
            stub.FireScript(button, "OnEnter")
            checkEqual(tooltip._lastNativeMethod, expectedMethod, label .. " native method")
            check(tooltip._lastNativeArgs ~= nil and tooltip._lastNativeArgs[1] == expectedArg,
                label .. " native argument")
            check(tooltip:IsOwned(button) and tooltip:IsShown(), label .. " should own GameTooltip")
            stub.FireScript(button, "OnLeave")
            check(not tooltip:IsShown(), label .. " should hide GameTooltip on leave")
        end
        local hearthButton
        for _, button in ipairs(tgrid.buttons) do
            if button:IsShown() and button._entry and button._entry.kind == "item" and button._entry.id == 6948 then
                hearthButton = button
                break
            end
        end
        check(hearthButton ~= nil, "hearthstone card not found")
        local tip = hearthButton:GetTooltip()
        check(type(tip) == "table" and tip.kind == "item" and tip.id == 6948,
            "teleport tooltip should describe native item preview")
        check(tip.preview == nil and tip.status == nil and tip.footer == nil,
            "teleport tooltip should not use the custom structured panel")
        CheckNativePreview(hearthButton, "SetItemByID", 6948, "hearthstone card")
        local toyCard, spellCard
        for _, button in ipairs(tgrid.buttons) do
            if button:IsShown() and button._entry and button._entry.available then
                if button._entry.kind == "toy" and not toyCard then
                    toyCard = button
                elseif button._entry.kind == "spell" and not spellCard then
                    spellCard = button
                end
            end
        end
        check(toyCard ~= nil, "available toy teleport card not found")
        CheckNativePreview(toyCard, "SetToyByItemID", toyCard._entry.id, "toy teleport card")
        check(spellCard ~= nil, "available spell teleport card not found")
        CheckNativePreview(spellCard, "SetSpellByID", spellCard._entry.id, "spell teleport card")
        local unavailableButton
        for _, button in ipairs(tgrid.buttons) do
            if button:IsShown() and button._entry and not button._entry.available then
                unavailableButton = button
                break
            end
        end
        check(unavailableButton ~= nil, "unavailable teleport card missing")
        local unavailableEntry = unavailableButton._entry
        local unavailableMethod = unavailableEntry.kind == "spell" and "SetSpellByID"
            or (unavailableEntry.kind == "toy" and "SetToyByItemID" or "SetItemByID")
        local unavailableTip = unavailableButton:GetTooltip()
        check(type(unavailableTip) == "table" and unavailableTip.kind == unavailableEntry.kind
            and unavailableTip.id == unavailableEntry.id,
            "unavailable teleport card should still expose native preview")
        CheckNativePreview(unavailableButton, unavailableMethod, unavailableEntry.id,
            "unavailable teleport card")
        local chat = _G.__chatMessages
        local chatBefore = #chat
        stub.FireScript(unavailableButton, "OnClick", "LeftButton", false)
        check(#chat > chatBefore, "clicking unavailable card should explain why")

        -- Search, kind filter and available-only filter.
        panel.search:SetText("Test Spell")
        stub.FireScript(panel.search.edit, "OnTextChanged")
        local spellCount = 0
        for _, entry in ipairs(panel.allEntries) do
            if entry.kind == "spell" then
                spellCount = spellCount + 1
            end
        end
        checkEqual(tgrid:GetEntryCount(), spellCount, "teleport search filters to matching spells")
        panel.search:SetText("")
        stub.FireScript(panel.search.edit, "OnTextChanged")
        checkEqual(tgrid:GetEntryCount(), total, "teleport search reset restores all entries")

        local toyCount = 0
        for _, entry in ipairs(panel.allEntries) do
            if entry.kind == "toy" then
                toyCount = toyCount + 1
            end
        end
        panel:SetKindFilter("toy")
        checkEqual(tgrid:GetEntryCount(), toyCount, "teleport kind filter should show only toys")
        panel:SetKindFilter("all")
        checkEqual(tgrid:GetEntryCount(), total, "teleport kind filter reset restores all entries")
        panel:SetAvailableOnly(true)
        checkEqual(tgrid:GetEntryCount(), 3, "teleport available-only filter count")
        for _, button in ipairs(tgrid.buttons) do
            if button:IsShown() then
                check(button._entry and button._entry.available == true,
                    "available-only filter should hide unavailable cards")
            end
        end
        panel:SetAvailableOnly(false)
        checkEqual(tgrid:GetEntryCount(), total, "available-only filter reset restores all entries")

        -- Right-click favorite toggling, section move, star and tooltip update.
        stub.FireScript(hearthButton, "PostClick", "RightButton", false)
        check(_G.WarbandMate_TeleportDB.teleportFavorites["item:6948"] == true, "right click stores favorite")
        checkEqual(tgrid.sections[1].key, "favorites", "favorites section added first")
        checkEqual(tgrid.sections[1].items[1].id, 6948, "favorited entry moved into favorites")
        local homeSection
        for _, section in ipairs(tgrid.sections) do
            if section.key == "home" then
                homeSection = section
            end
        end
        local stillHome = false
        for _, entry in ipairs(homeSection and homeSection.items or {}) do
            if entry.id == 6948 then
                stillHome = true
            end
        end
        check(not stillHome, "favorited entry removed from home section")
        checkEqual(tgrid:GetEntryCount(), total, "favorites keep total entry count")
        local favAfter
        for _, button in ipairs(tgrid.buttons) do
            if button:IsShown() and button._entry and button._entry.id == 6948 then
                favAfter = button
                break
            end
        end
        check(favAfter ~= nil and favAfter.favorite:IsShown(), "favorite star shown on card")
        local favTip = favAfter and favAfter:GetTooltip() or nil
        check(favTip and favTip.kind == "item" and favTip.id == 6948,
            "favorite card should keep native item preview")
        if favAfter then
            CheckNativePreview(favAfter, "SetItemByID", 6948, "favorite hearthstone card")
            stub.FireScript(favAfter, "PostClick", "RightButton", false)
        end
        check(_G.WarbandMate_TeleportDB.teleportFavorites["item:6948"] == nil, "right click clears favorite")
        checkEqual(tgrid.sections[1].key, "home", "favorites section removed when empty")
    end, debug.traceback)
    RestoreTeleportFixtures()
    if not viewOk then
        error(viewErr, 0)
    end
end)

test("action bar declutter settings default on and apply live", function()
    local lifecycle = hostNS.Lifecycle
    local module = hostNS.Registry:GetModule("actionbars")
    check(module ~= nil, "actionbars module missing")
    local featureIds = {
        "actionbars.hideArt", "actionbars.hideBorders", "actionbars.cropIcons",
        "actionbars.hideAssistedRotation", "actionbars.hideText", "actionbars.shortHotkeys",
        "actionbars.textStyle", "actionbars.redRange",
    }
    local expectedDefaults = {
        ["actionbars.hideArt"] = true,
        ["actionbars.hideBorders"] = true,
        ["actionbars.cropIcons"] = true,
        ["actionbars.hideAssistedRotation"] = true,
        ["actionbars.hideText"] = true,
        ["actionbars.shortHotkeys"] = true,
        ["actionbars.textStyle"] = true,
        ["actionbars.redRange"] = true,
    }
    for _, id in ipairs(featureIds) do
        local feature = module.featuresByID[id]
        check(feature ~= nil, "actionbars feature missing: " .. id)
        checkEqual(feature.default, expectedDefaults[id], id .. " default should be on")
    end
    local function OptionDefault(featureId, key, expected)
        local feature = module.featuresByID[featureId]
        local option
        for _, candidate in ipairs(feature.options or {}) do
            if candidate.key == key then
                option = candidate
                break
            end
        end
        check(option ~= nil, "actionbars option missing: " .. featureId .. "." .. key)
        checkEqual(option.default, expected, featureId .. "." .. key .. " default")
    end
    OptionDefault("actionbars.hideArt", "hideBackground", true)
    OptionDefault("actionbars.hideArt", "hideEndCaps", true)
    OptionDefault("actionbars.hideArt", "hidePageNumber", true)
    OptionDefault("actionbars.cropIcons", "cropInset", 0.10)
    OptionDefault("actionbars.hideText", "hideKeybinds", true)
    OptionDefault("actionbars.hideText", "hideMacroNames", true)
    OptionDefault("actionbars.textStyle", "keybindSize", 12)
    OptionDefault("actionbars.textStyle", "macroSize", 10)
    OptionDefault("actionbars.textStyle", "outline", "OUTLINE")
    local controlKeys = {}
    for _, control in ipairs(module._controls or {}) do
        if control.key then
            controlKeys[control.key] = true
        end
    end
    for _, key in ipairs({
        "actionbars.hideArt", "actionbars.hideArt.hideBackground", "actionbars.hideArt.hidePageNumber",
        "actionbars.hideBorders", "actionbars.cropIcons", "actionbars.cropIcons.cropInset",
        "actionbars.hideAssistedRotation", "actionbars.hideText", "actionbars.hideText.hideKeybinds",
        "actionbars.hideText.hideMacroNames", "actionbars.shortHotkeys", "actionbars.textStyle",
        "actionbars.textStyle.keybindSize", "actionbars.textStyle.macroSize", "actionbars.textStyle.outline",
        "actionbars.redRange",
    }) do
        check(controlKeys[key], "settings control not generated: " .. key)
    end

    -- Reset to a clean inactive baseline before exercising each feature.
    for _, id in ipairs(featureIds) do
        lifecycle:SetFeatureEnabled("actionbars", id, false)
    end
    local button1 = _G.ActionButton1
    local multiButton = _G.MultiBarBottomLeftButton1
    local multi5Button = _G.MultiBar5Button12
    local petButton = _G.PetActionButton1
    check(button1 ~= nil and multiButton ~= nil and multi5Button ~= nil and petButton ~= nil,
        "action bar fixtures missing")
    button1.HotKey:SetText("Shift-Mouse Button 3")
    button1.HotKey:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    button1.Name:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    multiButton.HotKey:SetText("Shift-Mouse Button 3")
    multiButton.icon:SetTexCoord(0, 1, 0, 1)
    button1.icon:SetTexCoord(0, 1, 0, 1)
    multi5Button.NormalTexture:SetAlpha(1)
    multi5Button.NormalTexture:Show()
    local artRegions = {
        _G.MainMenuBarArtFrameBackground, _G.MainMenuBarPageNumber,
        _G.MainMenuBarLeftEndCap, _G.MainMenuBarArtFrame.Background,
        _G.MainMenuBarArtFrame.PageNumber, _G.ActionBarUpButton, _G.ActionBarDownButton,
    }
    for _, region in ipairs(artRegions) do
        region:Show()
    end

    -- Stub action bar mixins so update hooks are installed during this test.
    local oldActionBarMixin = _G.ActionBarActionButtonMixin
    local oldBaseMixin = _G.BaseActionButtonMixin
    local oldEventRegistry = _G.EventRegistry
    local eventCallbacks = {}
    _G.ActionBarActionButtonMixin = {
        UpdateHotkeys = function(self) end,
        UpdateUsable = function(self) end,
    }
    _G.BaseActionButtonMixin = {
        UpdateButtonArt = function(self) end,
    }
    _G.EventRegistry = {
        RegisterCallback = function(self, event, callback, owner)
            eventCallbacks[event] = { callback = callback, owner = owner }
        end,
        UnregisterCallback = function(self, event, owner)
            if eventCallbacks[event] and eventCallbacks[event].owner == owner then
                eventCallbacks[event] = nil
            end
        end,
    }

    local function Enable(id)
        local ok, err = lifecycle:SetFeatureEnabled("actionbars", id, true)
        check(ok == true, id .. " enable failed: " .. tostring(err))
    end
    local function Disable(id)
        local ok, err = lifecycle:SetFeatureEnabled("actionbars", id, false)
        check(ok == true, id .. " disable failed: " .. tostring(err))
    end
    local function SetOption(featureId, key, value)
        local feature = module.featuresByID[featureId]
        check(feature ~= nil, "feature missing for option: " .. featureId)
        lifecycle:SetFeatureOption(module, feature, key, value)
    end

    -- Hide art (including child fields) and re-hide after Blizzard shows it again.
    Enable("actionbars.hideArt")
    for _, region in ipairs(artRegions) do
        check(not region:IsShown(), "hideArt should hide art region")
    end
    _G.MainMenuBarArtFrameBackground:Show()
    stub.FireScript(_G.MainMenuBarArtFrameBackground, "OnShow")
    check(not _G.MainMenuBarArtFrameBackground:IsShown(), "hideArt should re-hide after Blizzard re-shows art")
    SetOption("actionbars.hideArt", "hidePageNumber", false)
    check(_G.MainMenuBarPageNumber:IsShown(), "hidePageNumber off restores page number")
    check(not _G.MainMenuBarArtFrameBackground:IsShown(), "background stays hidden when page option off")
    SetOption("actionbars.hideArt", "hidePageNumber", true)
    check(not _G.MainMenuBarPageNumber:IsShown(), "hidePageNumber on hides page number again")
    Disable("actionbars.hideArt")
    for _, region in ipairs(artRegions) do
        check(region:IsShown(), "hideArt disable restores art regions")
    end
    SetOption("actionbars.hideArt", "hidePageNumber", true)

    -- Hide borders across all bar types (including extra bars previously missed).
    checkEqual(button1.NormalTexture:GetAlpha(), 1, "border starts visible")
    Enable("actionbars.hideBorders")
    checkEqual(button1.NormalTexture:GetAlpha(), 0, "hideBorders alpha on main button")
    checkEqual(multi5Button.NormalTexture:GetAlpha(), 0, "hideBorders alpha on MultiBar5 button")
    checkEqual(petButton.NormalTexture:GetAlpha(), 0, "hideBorders alpha on pet button")
    check(not multi5Button.NormalTexture:IsShown(), "hideBorders hides texture")
    multi5Button.NormalTexture:Show()
    stub.FireScript(multi5Button.NormalTexture, "OnShow")
    check(not multi5Button.NormalTexture:IsShown(), "hideBorders re-hides after Blizzard show")
    Disable("actionbars.hideBorders")
    checkEqual(button1.NormalTexture:GetAlpha(), 1, "hideBorders restores alpha")
    checkEqual(multi5Button.NormalTexture:GetAlpha(), 1, "hideBorders restores extra bar alpha")
    check(multi5Button.NormalTexture:IsShown(), "hideBorders restores visibility")

    -- Crop icons (real icon textures, not borders) with live slider updates.
    Enable("actionbars.cropIcons")
    local left, right, top, bottom = button1.icon:GetTexCoord()
    checkEqual(left, 0.10, "crop main icon left")
    checkEqual(right, 0.90, "crop main icon right")
    checkEqual(top, 0.10, "crop main icon top")
    checkEqual(bottom, 0.90, "crop main icon bottom")
    left, right = multiButton.icon:GetTexCoord()
    checkEqual(left, 0.10, "crop extra bar icon left")
    checkEqual(right, 0.90, "crop extra bar icon right")
    SetOption("actionbars.cropIcons", "cropInset", 0.15)
    left, right = button1.icon:GetTexCoord()
    checkEqual(left, 0.15, "crop live option left")
    checkEqual(right, 0.85, "crop live option right")
    SetOption("actionbars.cropIcons", "cropInset", 0.5)
    left, right = button1.icon:GetTexCoord()
    checkEqual(left, 0.20, "crop clamps high value")
    checkEqual(right, 0.80, "crop clamps high value right")
    Disable("actionbars.cropIcons")
    left, right = button1.icon:GetTexCoord()
    checkEqual(left, 0, "crop cleanup restores left")
    checkEqual(right, 1, "crop cleanup restores right")
    SetOption("actionbars.cropIcons", "cropInset", 0.10)

    -- Hide assisted combat rotation overlay and follow Blizzard frame changes.
    local assisted = CreateFrame("Frame", nil, button1)
    assisted:SetAlpha(1)
    button1.AssistedCombatRotationFrame = assisted
    local assisted2 = CreateFrame("Frame", nil, _G.ActionButton2)
    assisted2:SetAlpha(1)
    _G.ActionButton2.AssistedCombatRotationFrame = assisted2
    Enable("actionbars.hideAssistedRotation")
    checkEqual(assisted:GetAlpha(), 0, "assisted rotation frame hidden")
    assisted:SetAlpha(1)
    stub.FireScript(assisted, "OnShow")
    checkEqual(assisted:GetAlpha(), 0, "assisted rotation frame re-hidden on show")
    local callbackEntry = eventCallbacks["ActionButton.OnAssistedCombatRotationFrameChanged"]
    check(callbackEntry ~= nil and type(callbackEntry.callback) == "function",
        "assisted rotation change callback registered")
    callbackEntry.callback(nil, _G.ActionButton2)
    checkEqual(assisted2:GetAlpha(), 0, "assisted rotation callback hides new frame")
    Disable("actionbars.hideAssistedRotation")
    checkEqual(assisted:GetAlpha(), 1, "assisted rotation cleanup restores alpha")
    checkEqual(assisted2:GetAlpha(), 1, "assisted rotation cleanup restores second frame")
    check(eventCallbacks["ActionButton.OnAssistedCombatRotationFrameChanged"] == nil,
        "assisted rotation callback unregistered")
    button1.AssistedCombatRotationFrame = nil
    _G.ActionButton2.AssistedCombatRotationFrame = nil

    -- Hide keybind and macro text with separate live options, across all bars.
    check(button1.HotKey:IsShown() and button1.Name:IsShown(), "text starts shown")
    Enable("actionbars.hideText")
    check(not button1.HotKey:IsShown(), "hideText hides keybind")
    check(not button1.Name:IsShown(), "hideText hides macro name")
    check(not multiButton.HotKey:IsShown(), "hideText hides extra bar keybind")
    check(not _G.ExtraActionButton1.HotKey:IsShown(), "hideText hides extra action keybind")
    button1.HotKey:Show()
    stub.FireScript(button1.HotKey, "OnShow")
    check(not button1.HotKey:IsShown(), "hideText re-hides keybind after show")
    SetOption("actionbars.hideText", "hideKeybinds", false)
    check(button1.HotKey:IsShown(), "hideKeybinds off restores keybinds")
    check(not button1.Name:IsShown(), "macro names stay hidden")
    SetOption("actionbars.hideText", "hideMacroNames", false)
    check(button1.Name:IsShown(), "hideMacroNames off restores macro names")
    SetOption("actionbars.hideText", "hideKeybinds", true)
    check(not button1.HotKey:IsShown(), "hideKeybinds on hides again")
    Disable("actionbars.hideText")
    check(button1.HotKey:IsShown() and button1.Name:IsShown(), "hideText cleanup restores text")
    SetOption("actionbars.hideText", "hideKeybinds", true)
    SetOption("actionbars.hideText", "hideMacroNames", true)

    -- Shorten keybinds and react to Blizzard hotkey updates through the mixin hook.
    button1.HotKey:SetText("Shift-Mouse Button 3")
    multiButton.HotKey:SetText("Shift-Mouse Button 3")
    Enable("actionbars.shortHotkeys")
    checkEqual(button1.HotKey:GetText(), "SM3", "shortHotkeys main binding abbreviation")
    checkEqual(multiButton.HotKey:GetText(), "SM3", "shortHotkeys extra bar abbreviation")
    button1.HotKey:SetText("Ctrl-2")
    _G.ActionBarActionButtonMixin.UpdateHotkeys(button1)
    checkEqual(button1.HotKey:GetText(), "C2", "shortHotkeys updates through UpdateHotkeys hook")
    button1.HotKey:SetText("Alt-1")
    stub.FireEvent("UPDATE_BINDINGS")
    checkEqual(button1.HotKey:GetText(), "A1", "shortHotkeys updates on UPDATE_BINDINGS")
    button1.HotKey:SetText("Alt-1")
    stub.FireEvent("ACTIONBAR_SLOT_CHANGED", 1)
    stub.FlushTimers()
    checkEqual(button1.HotKey:GetText(), "A1", "shortHotkeys updates on debounced slot change")
    Disable("actionbars.shortHotkeys")
    checkEqual(button1.HotKey:GetText(), "Alt-1", "shortHotkeys cleanup restores original text")
    checkEqual(multiButton.HotKey:GetText(), "Shift-Mouse Button 3", "shortHotkeys cleanup restores extra bar")

    -- Custom text styling with live size/outline options and restored fonts.
    local hotkeyFace, hotkeySize, hotkeyFlags = button1.HotKey:GetFont()
    checkEqual(hotkeyFace, "Fonts\\FRIZQT__.TTF", "fixture font face")
    checkEqual(hotkeySize, 10, "fixture font size")
    checkEqual(hotkeyFlags, "OUTLINE", "fixture font outline")
    Enable("actionbars.textStyle")
    local _, keySize, keyFlags = button1.HotKey:GetFont()
    checkEqual(keySize, 12, "textStyle keybind size")
    checkEqual(keyFlags, "OUTLINE", "textStyle keybind outline")
    local _, macroSize = button1.Name:GetFont()
    checkEqual(macroSize, 10, "textStyle macro size")
    local _, multiSize = multiButton.HotKey:GetFont()
    checkEqual(multiSize, 12, "textStyle extra bar keybind size")
    SetOption("actionbars.textStyle", "keybindSize", 16)
    SetOption("actionbars.textStyle", "macroSize", 14)
    SetOption("actionbars.textStyle", "outline", "NONE")
    local _, newKeySize, newKeyFlags = button1.HotKey:GetFont()
    checkEqual(newKeySize, 16, "textStyle live keybind size")
    checkEqual(newKeyFlags, nil, "textStyle live outline none")
    local _, newMacroSize = button1.Name:GetFont()
    checkEqual(newMacroSize, 14, "textStyle live macro size")
    SetOption("actionbars.textStyle", "outline", "THICKOUTLINE")
    local _, _, thickFlags = button1.HotKey:GetFont()
    checkEqual(thickFlags, "THICKOUTLINE", "textStyle live outline thick")
    Disable("actionbars.textStyle")
    local _, restoredSize, restoredFlags = button1.HotKey:GetFont()
    checkEqual(restoredSize, 10, "textStyle cleanup restores keybind size")
    checkEqual(restoredFlags, "OUTLINE", "textStyle cleanup restores keybind outline")
    local _, restoredMacroSize = button1.Name:GetFont()
    checkEqual(restoredMacroSize, 10, "textStyle cleanup restores macro size")
    SetOption("actionbars.textStyle", "keybindSize", 12)
    SetOption("actionbars.textStyle", "macroSize", 10)
    SetOption("actionbars.textStyle", "outline", "OUTLINE")

    -- Red range indicator, UpdateUsable hook and secret value safety.
    button1.icon:SetVertexColor(1, 1, 1, 1)
    multiButton.icon:SetVertexColor(1, 1, 1, 1)
    Enable("actionbars.redRange")
    stub.FireEvent("ACTION_RANGE_CHECK_UPDATE", 1, false, true)
    local mainColor = button1.icon.vertexColor
    check(mainColor ~= nil and mainColor[1] == 1 and math.abs(mainColor[2] - 0.15) < 0.001
        and math.abs(mainColor[3] - 0.15) < 0.001, "redRange tints out-of-range button")
    stub.FireEvent("ACTION_RANGE_CHECK_UPDATE", 13, false, true)
    local multiColor = multiButton.icon.vertexColor
    check(multiColor ~= nil and math.abs(multiColor[2] - 0.15) < 0.001,
        "redRange maps extra bar action slot")
    button1.icon:SetVertexColor(1, 1, 1, 1)
    _G.ActionBarActionButtonMixin.UpdateUsable(button1)
    mainColor = button1.icon.vertexColor
    check(math.abs(mainColor[2] - 0.15) < 0.001, "redRange re-tints after UpdateUsable")
    stub.FireEvent("ACTION_RANGE_CHECK_UPDATE", 1, true, true)
    mainColor = button1.icon.vertexColor
    check(mainColor[1] == 1 and mainColor[2] == 1 and mainColor[3] == 1,
        "redRange clears tint when target is in range")
    stub.FireEvent("ACTION_RANGE_CHECK_UPDATE", 13, false, true)
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    multiColor = multiButton.icon.vertexColor
    check(multiColor[1] == 1 and multiColor[2] == 1 and multiColor[3] == 1,
        "redRange clears all tints on target change")
    local oldSecret = _G.issecretvalue
    _G.issecretvalue = function(value)
        return value == "secret"
    end
    stub.FireEvent("ACTION_RANGE_CHECK_UPDATE", "secret", false, true)
    stub.FireEvent("ACTION_RANGE_CHECK_UPDATE", 1, "secret", true)
    mainColor = button1.icon.vertexColor
    check(not (mainColor and math.abs(mainColor[2] - 0.15) < 0.001),
        "redRange ignores secret range values")
    _G.issecretvalue = oldSecret
    Disable("actionbars.redRange")
    mainColor = button1.icon.vertexColor
    check(mainColor[1] == 1 and mainColor[2] == 1 and mainColor[3] == 1,
        "redRange cleanup clears tint")

    _G.ActionBarActionButtonMixin = oldActionBarMixin
    _G.BaseActionBarMixin = oldBaseMixin
    _G.EventRegistry = oldEventRegistry
end)

test("recent loot fills width and formats money cleanly", function()
    local ns = hostNS
    local UI = ns.UI
    local module = ns.Registry:GetModule("loot")
    check(module ~= nil, "loot module missing")
    local view
    for _, candidate in ipairs(module.views or {}) do
        if candidate.id == "loot.recent" then
            view = candidate
            break
        end
    end
    check(view ~= nil, "recent loot view missing")
    local frame = CreateFrame("Frame", nil, _G.UIParent)
    local ctx = module._viewContext
    check(ctx ~= nil, "loot view context missing")
    view.create(frame, ctx)
    local list = frame.recentList
    local summary = frame.recentSummary
    check(list ~= nil and summary ~= nil, "recent loot view missing list or summary")
    local expectedWidth = (UI.Style.spacing.contentWidth or 948) - 24
    checkEqual(list.rowWidth, expectedWidth, "recent loot list should fill content width minus gutter")
    check(list.rowWidth > 900, "recent loot list row width should be wider than 900")

    ns.db.data = ns.db.data or {}
    local oldLoot = ns.db.data.loot
    local now = 1700000000
    ns.db.data.loot = {
        recent = {
            {
                name = "Test Loot Item",
                count = 2,
                quality = 3,
                at = now + 1,
                itemID = 54321,
                icon = "Interface\\Icons\\INV_Misc_QuestionMark",
            },
            {
                name = "30 金币\n40 银币\n78 铜币",
                count = 0,
                quality = 1,
                at = now + 2,
                icon = "Interface\\Icons\\INV_Misc_Coin_06",
            },
            {
                kind = "currency",
                currencyID = 1166,
                name = "时空扭曲徽章",
                count = 20,
                quality = 2,
                at = now + 3,
                icon = "Interface\\Icons\\INV_Misc_Coin_02",
            },
            {
                name = "5 银币\n2 铜币",
                count = 0,
                quality = 1,
                at = now + 4,
                icon = "Interface\\Icons\\INV_Misc_Coin_06",
            },
        },
    }
    frame.refresh()
    local recent = ns.db.data.loot.recent
    checkEqual(recent[2].kind, "money", "legacy money row detected")
    checkEqual(recent[2].money, 304078, "legacy money parsed to copper")
    checkEqual(recent[4].money, 502, "legacy silver and copper parsed")
    local summaryText = summary:GetText()
    check(summaryText:find("4", 1, true) ~= nil and summaryText:find("22", 1, true) ~= nil,
        "summary should count 4 entries and 22 non-money items")
    checkEqual(list:GetEntryCount(), 4, "recent loot entry count")
    local row1, row2, row3, row4 = list.rows[1], list.rows[2], list.rows[3], list.rows[4]
    check(row1 ~= nil and row2 ~= nil and row3 ~= nil and row4 ~= nil, "recent loot rows missing")
    checkEqual(row1:GetWidth(), expectedWidth, "recent loot row fills width")
    checkEqual(row1.name:GetText(), UI:FormatMoney(502), "legacy silver/copper row shows single-line money")
    check(row1.name:GetText():find("\n", 1, true) == nil, "money text should contain no newline")
    checkEqual(row1.count:GetText(), "", "money row hides x0 count")
    checkEqual(row1.quality:GetText(), "", "money row hides quality")
    checkEqual(row1._entry.kind, "money", "money row entry kind")
    checkEqual(row1._entry.money, 502, "money row copper value")
    checkEqual(row2.name:GetText(), "时空扭曲徽章", "currency row name")
    checkEqual(row2.count:GetText(), "x20", "currency row count")
    checkEqual(row2._entry.kind, "currency", "currency entry kind preserved")
    checkEqual(row3.name:GetText(), UI:FormatMoney(304078), "legacy 30g row shows single-line money")
    checkEqual(row3.count:GetText(), "", "30g money row hides x0")
    checkEqual(row4.name:GetText(), "Test Loot Item", "item row name")
    checkEqual(row4.count:GetText(), "x2", "item row count")
    checkEqual(row4.quality:GetText(), _G.ITEM_QUALITY3_DESC or (ns.isZh and "精良" or "Rare"),
        "item row quality")
    local namePoint, _, _, nameX = row1.name:GetPoint(1)
    checkEqual(namePoint, "LEFT", "loot name anchored left")
    checkEqual(nameX, 36, "loot name label x")
    local timePoint, _, timeRelativePoint, timeX = row1.time:GetPoint(1)
    checkEqual(timePoint, "RIGHT", "loot time anchored right")
    checkEqual(timeRelativePoint, "RIGHT", "loot time relative right")
    checkEqual(timeX, -8, "loot time right padding")
    check(row1.name.width <= expectedWidth - 300, "loot name column leaves room for right columns")

    -- New loot scan records money, currency and items with the full retail API tuple.
    local oldNum, oldInfo, oldLink = _G.GetNumLootItems, _G.GetLootSlotInfo, _G.GetLootSlotLink
    _G.GetNumLootItems = function()
        return 3
    end
    _G.GetLootSlotInfo = function(slot)
        if slot == 1 then
            return "Interface\\Icons\\INV_Misc_Coin_06", "12 金币\n34 银币\n56 铜币", 0, nil, 0,
                false, false, nil, false, true
        elseif slot == 2 then
            return "Interface\\Icons\\INV_Misc_Coin_02", "时空扭曲徽章", 20, 1166, 2,
                false, false, nil, false, false
        end
        return "Interface\\Icons\\INV_Misc_QuestionMark", "New Loot", 2, nil, 3,
            false, false, nil, false, false
    end
    _G.GetLootSlotLink = function(slot)
        if slot == 3 then
            return "|cff0070dd|Hitem:77777::::::::80:::::::|h[New Loot]|h|r"
        end
        return nil
    end
    ns.db.data.loot.recent = {}
    stub.FireEvent("LOOT_OPENED")
    _G.GetNumLootItems, _G.GetLootSlotInfo, _G.GetLootSlotLink = oldNum, oldInfo, oldLink
    local scanned = ns.db.data.loot.recent
    checkEqual(#scanned, 3, "loot scan records item, currency and money")
    checkEqual(scanned[1].kind, "money", "coin slot recorded as money")
    checkEqual(scanned[1].money, 123456, "coin slot parsed copper")
    check(scanned[1].name:find("\n", 1, true) == nil, "recorded money name has no newline")
    checkEqual(scanned[1].count, 0, "coin slot count zero")
    checkEqual(scanned[2].kind, "currency", "currency slot kind")
    checkEqual(scanned[2].currencyID, 1166, "currency slot id")
    checkEqual(scanned[2].count, 20, "currency slot count")
    checkEqual(scanned[3].kind, "item", "item slot kind")
    checkEqual(scanned[3].itemID, 77777, "item slot item id")
    checkEqual(scanned[3].count, 2, "item slot count")
    frame.refresh()
    checkEqual(list:GetEntryCount(), 3, "refreshed list after scan")
    checkEqual(list.rows[1].name:GetText(), "New Loot", "scanned item row")
    checkEqual(list.rows[2].count:GetText(), "x20", "scanned currency count")
    checkEqual(list.rows[3].name:GetText(), UI:FormatMoney(123456), "scanned money row")
    checkEqual(list.rows[3].count:GetText(), "", "scanned money hides count")
    ns.db.data.loot = oldLoot
end)

test("window move settings and live movement work", function()
    local ns = hostNS
    local lifecycle = ns.Lifecycle
    local module = ns.Registry:GetModule("windowmove")
    check(module ~= nil, "windowmove module missing")
    checkEqual(module.category, "interface", "windowmove category")
    check(module.configOnly == true, "windowmove should be config-only")
    local feature = module.featuresByID["windowmove.drag"]
    check(feature ~= nil, "windowmove.drag feature missing")
    checkEqual(feature.default, false, "windowmove.drag should default off")
    local optionDefaults = {
        requireShift = false, savePosStrategy = "session", allowScale = true,
        saveScaleStrategy = "session", scaleStep = 0.10, rightClickReset = true,
        movePanels = true, moveDialogs = true, moveBags = true,
    }
    for key, expected in pairs(optionDefaults) do
        local found
        for _, option in ipairs(feature.options or {}) do
            if option.key == key then found = option break end
        end
        check(found ~= nil, "windowmove option missing: " .. key)
        checkEqual(found.default, expected, "windowmove option default: " .. key)
    end
    local resetPositions, resetScales
    local featureIndex, controlsIndex
    for index, control in ipairs(module._controls or {}) do
        if control.key == "windowmove.drag" then featureIndex = index end
        if control.key == "windowmove.resetPositions" then
            resetPositions = control
            controlsIndex = controlsIndex or index
        elseif control.key == "windowmove.resetScales" then
            resetScales = control
        end
    end
    check(featureIndex ~= nil and controlsIndex ~= nil and featureIndex < controlsIndex,
        "feature rows should render before custom maintenance controls")
    check(resetPositions ~= nil and resetScales ~= nil, "reset buttons missing")

    local fixtureNames = { "CharacterFrame", "MerchantFrame", "ContainerFrame1" }
    local oldGlobals = {}
    for _, name in ipairs(fixtureNames) do
        oldGlobals[name] = _G[name]
        _G[name] = CreateFrame("Frame", name, _G.UIParent)
    end
    local charFrame = _G.CharacterFrame
    local merchant = _G.MerchantFrame
    charFrame:ClearAllPoints()
    charFrame:SetPoint("CENTER", _G.UIParent, "CENTER", 10, 20)
    charFrame:SetMovable(false)
    charFrame:SetClampedToScreen(false)
    merchant:SetMovable(false)
    merchant:SetClampedToScreen(false)

    local oldShift, oldCtrl = _G.IsShiftKeyDown, _G.IsControlKeyDown
    local shiftDown, ctrlDown = false, false
    _G.IsShiftKeyDown = function() return shiftDown end
    _G.IsControlKeyDown = function() return ctrlDown end
    local function FindOverlayHandle(frame)
        for _, child in ipairs({ frame:GetChildren() }) do
            if child.scripts and type(child.scripts.OnMouseDown) == "function" then
                return child
            end
        end
        return nil
    end
    local function HasDirectDrag(frame)
        local hooks = frame.hooks and frame.hooks.OnMouseDown
        return type(hooks) == "table" and #hooks > 0
    end

    local ok, err = pcall(function()
        check(lifecycle:SetFeatureEnabled("windowmove", "windowmove.drag", true) == true,
            "enable windowmove failed")
        check(charFrame:IsMovable() == true, "character frame should become movable")
        check(charFrame:IsClampedToScreen() == true, "character frame should be clamped")
        check(charFrame:IsMouseEnabled() == true, "direct drag should enable frame mouse")
        check(HasDirectDrag(charFrame) == true, "direct drag hook missing for CharacterFrame")
        check(FindOverlayHandle(charFrame) == nil, "unprotected frame must not get an overlay handle")
        check(merchant:IsMovable() == true and HasDirectDrag(merchant) == true
            and FindOverlayHandle(merchant) == nil, "merchant frame should attach with direct hooks")
        check(_G.ContainerFrame1:IsMovable() == true and HasDirectDrag(_G.ContainerFrame1) == true
            and FindOverlayHandle(_G.ContainerFrame1) == nil, "bag frame should attach with direct hooks")
        check(_G.ContainerFrame1:IsMouseEnabled() == true, "bag frame mouse should be enabled for direct drag")

        stub.FireScript(charFrame, "OnMouseDown", "LeftButton")
        check(charFrame.moving == true, "mouse down should start moving")
        charFrame:ClearAllPoints()
        charFrame:SetPoint("CENTER", _G.UIParent, "CENTER", 80, 60)
        stub.FireScript(charFrame, "OnMouseUp", "LeftButton")
        check(charFrame.moving ~= true, "mouse up should stop moving")

        -- Saved session position reapplies when Blizzard shows the frame again.
        charFrame:ClearAllPoints()
        charFrame:SetPoint("CENTER", _G.UIParent, "CENTER", 0, 0)
        stub.FireScript(charFrame, "OnShow")
        stub.FlushTimers()
        local _, _, _, sx, sy = charFrame:GetPoint(1)
        checkEqual(sx, 80, "OnShow restores saved x")
        checkEqual(sy, 60, "OnShow restores saved y")

        lifecycle:SetFeatureOption(module, feature, "requireShift", true)
        local beforeMoves = charFrame.moveCount or 0
        stub.FireScript(charFrame, "OnMouseDown", "LeftButton")
        checkEqual(charFrame.moveCount or 0, beforeMoves, "Shift requirement blocks unmodified drag")
        shiftDown = true
        stub.FireScript(charFrame, "OnMouseDown", "LeftButton")
        checkEqual(charFrame.moveCount or 0, beforeMoves + 1, "Shift allows drag")
        stub.FireScript(charFrame, "OnMouseUp", "LeftButton")
        shiftDown = false
        lifecycle:SetFeatureOption(module, feature, "requireShift", false)

        lifecycle:SetFeatureOption(module, feature, "savePosStrategy", "permanent")
        charFrame:ClearAllPoints()
        charFrame:SetPoint("CENTER", _G.UIParent, "CENTER", 45, 55)
        stub.FireScript(charFrame, "OnMouseDown", "LeftButton")
        stub.FireScript(charFrame, "OnMouseUp", "LeftButton")
        local store = ns.WindowMove.EnsureStore(module)
        check(store.positions.CharacterFrame ~= nil, "permanent position should be saved")

        ctrlDown = true
        charFrame:SetScale(1)
        stub.FireScript(charFrame, "OnMouseWheel", 1)
        check(math.abs(charFrame:GetScale() - 1.1) < 0.001, "Ctrl+wheel scales window up")
        lifecycle:SetFeatureOption(module, feature, "saveScaleStrategy", "permanent")
        stub.FireScript(charFrame, "OnMouseWheel", -1)
        check(math.abs(charFrame:GetScale() - 1.0) < 0.001, "Ctrl+wheel scales window down")
        stub.FireScript(charFrame, "OnMouseWheel", 1)
        check(store.scales.CharacterFrame ~= nil, "permanent scale should be saved")
        ctrlDown = false

        lifecycle:SetFeatureOption(module, feature, "moveDialogs", false)
        check(ns.WindowMove.GetActiveState(merchant) == nil, "dialog scope detaches merchant")
        check(merchant:IsMovable() == false, "detached merchant restores movable state")
        check(merchant:IsMouseEnabled() == false, "detached merchant restores mouse state")
        check(ns.WindowMove.GetActiveState(charFrame) ~= nil, "panel frame remains attached")
        check(ns.WindowMove.GetActiveState(_G.ContainerFrame1) ~= nil, "bag frame remains attached")

        resetPositions.onClick(module)
        check(next(store.positions) == nil, "reset positions clears permanent storage")
        local _, _, _, rx, ry = charFrame:GetPoint(1)
        checkEqual(rx, 10, "reset positions restores original x")
        checkEqual(ry, 20, "reset positions restores original y")
        resetScales.onClick(module)
        check(next(store.scales) == nil, "reset scales clears permanent storage")
        check(math.abs(charFrame:GetScale() - 1) < 0.001, "reset scales restores original scale")

        check(lifecycle:SetFeatureEnabled("windowmove", "windowmove.drag", false) == true,
            "disable windowmove failed")
        check(charFrame:IsMovable() == false, "disable restores movable state")
        check(charFrame:IsClampedToScreen() == false, "disable restores clamped state")
        check(charFrame:IsMouseEnabled() == false, "disable restores mouse state")
        check(charFrame:IsMouseWheelEnabled() == false, "disable restores wheel state")
        check(ns.WindowMove.GetActiveState(charFrame) == nil, "disable clears active state")
        check(FindOverlayHandle(charFrame) == nil, "disable leaves no move overlay handles")
    end)
    pcall(lifecycle.SetFeatureEnabled, lifecycle, "windowmove", "windowmove.drag", false)
    _G.IsShiftKeyDown, _G.IsControlKeyDown = oldShift, oldCtrl
    for _, name in ipairs(fixtureNames) do
        _G[name] = oldGlobals[name]
    end
    ns.Storage:ResetModuleSettings(module)
    module.db.windowMove = nil
    if ns.Reload then
        ns.Reload:ClearPending("windowmove.resetPositions")
        ns.Reload:ClearPending("windowmove.resetScales")
    end
    if not ok then
        error(err, 0)
    end
end)

test("window move creation defers while in combat", function()
    local ns = hostNS
    local lifecycle = ns.Lifecycle
    local module = ns.Registry:GetModule("windowmove")
    check(module ~= nil, "windowmove module missing")
    local UI = ns.UI
    local oldGlobal = rawget(_G, "SpellBookFrame")
    local oldCombat = rawget(_G, "InCombatLockdown")
    local frame = CreateFrame("Frame", "SpellBookFrame", _G.UIParent)
    frame.IsProtected = function() return false end
    rawset(_G, "SpellBookFrame", frame)
    local function HasDirectDrag()
        local hooks = frame.hooks and frame.hooks.OnMouseDown
        return type(hooks) == "table" and #hooks > 0
    end
    local function FindOverlayHandle()
        for _, child in ipairs({ frame:GetChildren() }) do
            if child.scripts and type(child.scripts.OnMouseDown) == "function" then
                return child
            end
        end
        return nil
    end
    local ok, err = xpcall(function()
        lifecycle:SetFeatureEnabled("windowmove", "windowmove.drag", false)
        rawset(_G, "InCombatLockdown", function() return true end)
        check(UI:CreateMoveHandle(frame, {}) == nil, "move handle creation must be skipped in combat")
        check(lifecycle:SetFeatureEnabled("windowmove", "windowmove.drag", true) == true,
            "enable windowmove in combat failed")
        check(FindOverlayHandle() == nil, "move overlay must not be created during combat")
        check(HasDirectDrag() == false, "direct drag hooks must not be installed during combat")
        check(not frame:IsMovable(), "frame must not become movable during combat")
        check(ns.WindowMove.GetActiveState(frame) == nil, "frame must not attach during combat")
        rawset(_G, "InCombatLockdown", oldCombat)
        stub.FireEvent("PLAYER_REGEN_ENABLED")
        check(HasDirectDrag() == true, "direct drag hooks should be installed after combat")
        check(FindOverlayHandle() == nil, "unprotected frame should stay free of overlay handles")
        check(frame:IsMovable() == true, "frame should become movable after combat")
        check(lifecycle:SetFeatureEnabled("windowmove", "windowmove.drag", false) == true,
            "disable windowmove after combat failed")
    end, debug.traceback)
    rawset(_G, "InCombatLockdown", oldCombat)
    rawset(_G, "SpellBookFrame", oldGlobal)
    pcall(lifecycle.SetFeatureEnabled, lifecycle, "windowmove", "windowmove.drag", false)
    ns.Storage:ResetModuleSettings(module)
    module.db.windowMove = nil
    stub.FlushTimers()
    if not ok then
        error(err, 0)
    end
end)

test("window move preserves Adventure Guide suggested content wheel", function()
    local ns = hostNS
    local lifecycle = ns.Lifecycle
    local module = ns.Registry:GetModule("windowmove")
    check(module ~= nil, "windowmove module missing")
    local oldGlobal = rawget(_G, "EncounterJournal")
    local oldShift, oldCtrl = _G.IsShiftKeyDown, _G.IsControlKeyDown
    local ctrlDown = false
    _G.IsShiftKeyDown = function() return false end
    _G.IsControlKeyDown = function() return ctrlDown end

    local root = CreateFrame("Frame", "EncounterJournal", _G.UIParent)
    root:EnableMouse(true)
    root:SetAllPoints(_G.UIParent)
    local suggest = CreateFrame("Frame", nil, root)
    suggest:EnableMouse(true)
    local forwardCalls, backwardCalls = 0, 0
    local wheelScript = function(_, delta)
        if delta > 0 then
            forwardCalls = forwardCalls + 1
        else
            backwardCalls = backwardCalls + 1
        end
    end
    suggest:SetScript("OnMouseWheel", wheelScript)
    local baseChildren = #(root.children or {})
    local function FindOverlayHandle()
        for _, child in ipairs({ root:GetChildren() }) do
            if child ~= suggest and child.scripts and type(child.scripts.OnMouseDown) == "function" then
                return child
            end
        end
        return nil
    end

    local ok, err = xpcall(function()
        lifecycle:SetFeatureEnabled("windowmove", "windowmove.drag", false)
        check(lifecycle:SetFeatureEnabled("windowmove", "windowmove.drag", true) == true,
            "enable windowmove failed")
        local state = ns.WindowMove.GetActiveState(root)
        check(state ~= nil, "EncounterJournal should be attached")
        check(state.directDrag == true and state.handle == nil,
            "unprotected EncounterJournal should use direct hooks without overlay handle")
        check(FindOverlayHandle() == nil, "EncounterJournal must not get a full-window overlay handle")
        check(#(root.children or {}) == baseChildren,
            "EncounterJournal should not gain extra child frames")
        check(suggest:IsMouseEnabled() == true, "suggested frame mouse input stays enabled")
        check(suggest:GetScript("OnMouseWheel") == wheelScript, "suggested frame wheel script stays intact")
        stub.FireScript(suggest, "OnMouseWheel", 1)
        stub.FireScript(suggest, "OnMouseWheel", -1)
        checkEqual(forwardCalls, 1, "suggested content wheel forward still switches")
        checkEqual(backwardCalls, 1, "suggested content wheel backward still switches")

        stub.FireScript(root, "OnMouseDown", "LeftButton")
        check(root.moving == true, "direct drag starts moving the window")
        root:ClearAllPoints()
        root:SetPoint("CENTER", _G.UIParent, "CENTER", 20, 30)
        stub.FireScript(root, "OnMouseUp", "LeftButton")
        check(root.moving ~= true, "direct drag stops moving the window")

        ctrlDown = true
        root:SetScale(1)
        stub.FireScript(root, "OnMouseWheel", 1)
        check(math.abs(root:GetScale() - 1.1) < 0.001, "Ctrl+wheel still scales the window")
        ctrlDown = false
    end, debug.traceback)

    pcall(lifecycle.SetFeatureEnabled, lifecycle, "windowmove", "windowmove.drag", false)
    _G.IsShiftKeyDown, _G.IsControlKeyDown = oldShift, oldCtrl
    rawset(_G, "EncounterJournal", oldGlobal)
    ns.Storage:ResetModuleSettings(module)
    module.db.windowMove = nil
    if ns.Reload then
        ns.Reload:ClearPending("windowmove.resetPositions")
        ns.Reload:ClearPending("windowmove.resetScales")
    end
    stub.FlushTimers()
    if not ok then
        error(err, 0)
    end
end)

test("window move keeps isolated overlay for protected frames", function()
    local ns = hostNS
    local lifecycle = ns.Lifecycle
    local module = ns.Registry:GetModule("windowmove")
    check(module ~= nil, "windowmove module missing")
    local oldGlobal = rawget(_G, "SplashFrame")
    local frame = CreateFrame("Frame", "SplashFrame", _G.UIParent)
    frame.protected = true
    rawset(_G, "SplashFrame", frame)
    local function FindOverlayHandle()
        for _, child in ipairs({ frame:GetChildren() }) do
            if child.scripts and type(child.scripts.OnMouseDown) == "function" then
                return child
            end
        end
        return nil
    end
    local ok, err = xpcall(function()
        lifecycle:SetFeatureEnabled("windowmove", "windowmove.drag", false)
        check(lifecycle:SetFeatureEnabled("windowmove", "windowmove.drag", true) == true,
            "enable windowmove failed")
        local handle = FindOverlayHandle()
        check(handle ~= nil, "protected frame should receive an overlay handle")
        local state = ns.WindowMove.GetActiveState(frame)
        check(state ~= nil and state.handle == handle and state.directDrag == false,
            "protected frame should keep the overlay handle path")
        stub.FireScript(handle, "OnMouseDown", "LeftButton")
        check(frame.moving == true, "overlay handle starts moving protected frame")
        stub.FireScript(handle, "OnMouseUp", "LeftButton")
        check(frame.moving ~= true, "overlay handle stops moving protected frame")
    end, debug.traceback)

    pcall(lifecycle.SetFeatureEnabled, lifecycle, "windowmove", "windowmove.drag", false)
    rawset(_G, "SplashFrame", oldGlobal)
    ns.Storage:ResetModuleSettings(module)
    module.db.windowMove = nil
    if ns.Reload then
        ns.Reload:ClearPending("windowmove.resetPositions")
        ns.Reload:ClearPending("windowmove.resetScales")
    end
    stub.FlushTimers()
    if not ok then
        error(err, 0)
    end
end)

test("global reload monitor drives top-right reload icon", function()
    local ns = hostNS
    local UI = ns.UI
    local lifecycle = ns.Lifecycle
    local reload = ns.Reload
    check(reload ~= nil, "reload monitor missing")
    local frame = UI:EnsureFrame()
    local button = UI.reloadButton
    check(button ~= nil, "reload button missing from main frame")
    check(frame.reloadButton == button, "reload button should be stored on the frame")
    check(reload:IsInitialized() == true, "reload baseline should be initialized at login")
    check(reload:IsPending() == false, "baseline should start without pending reload")
    check(button._disabled == true, "reload button should be disabled when no reload is needed")
    local watched = reload:CollectWatched()
    check(watched["feature:uielements:uielements.zoneText"] ~= nil, "zone text feature should be reload watched")
    check(watched["feature:uielements:uielements.talkingHead"] ~= nil, "talking head feature should be reload watched")
    check(watched["feature:uielements:uielements.bossBanner"] ~= nil, "boss banner feature should be reload watched")

    check(lifecycle:SetFeatureEnabled("uielements", "uielements.zoneText", true) == true,
        "enable reload-marked feature failed")
    check(reload:IsPending() == true, "changing a reload setting should mark reload pending")
    local changed = reload:GetChangedKeys()
    check(#changed == 1 and changed[1] == "feature:uielements:uielements.zoneText",
        "changed key should identify reload-marked feature")
    check(button._disabled == false, "reload button should enable when reload pending")

    check(lifecycle:SetFeatureEnabled("uielements", "uielements.zoneText", false) == true,
        "revert reload-marked feature failed")
    check(reload:IsPending() == false, "reverting the setting should clear pending reload")
    check(button._disabled == true, "reload button should disable again after revert")

    local oldReloadUI, oldCUI = _G.ReloadUI, _G.C_UI
    local reloaded = false
    _G.C_UI = {
        Reload = function()
            reloaded = true
        end,
    }
    _G.ReloadUI = nil
    local ok, err = pcall(function()
        check(lifecycle:SetFeatureEnabled("uielements", "uielements.talkingHead", true) == true,
            "enable talking head failed")
        check(reload:IsPending() == true, "talking head change should be pending")

        stub.FireScript(button, "OnClick", "LeftButton")
        check(UI.confirmDialog ~= nil and UI.confirmDialog:IsShown(),
            "clicking reload should open confirmation dialog")
        local message = UI.confirmDialog.message:GetText()
        check(message:find("隐藏对话头像", 1, true) ~= nil, "confirmation should list changed setting")
        check(message:find("重载", 1, true) ~= nil, "confirmation should ask to reload")

        stub.FireScript(UI.confirmDialog.cancel, "OnClick", "LeftButton")
        check(not UI.confirmDialog:IsShown(), "cancel should close confirmation")
        check(reloaded == false, "cancel must not reload")
        check(reload:IsPending() == true, "cancel should keep pending reload")

        stub.FireScript(button, "OnClick", "LeftButton")
        check(UI.confirmDialog:IsShown(), "reload confirmation should reopen")
        stub.FireScript(UI.confirmDialog.confirm, "OnClick", "LeftButton")
        check(reloaded == true, "confirm should invoke ReloadUI")
        check(not UI.confirmDialog:IsShown(), "confirm should close confirmation")

        ns.Reload:MarkPending("test.action", "测试操作")
        check(reload:IsPending() == true, "manual pending action should mark reload")
        check(UI.reloadButton._disabled == false, "manual pending should enable reload icon")
        ns.Reload:ClearPending("test.action")

        check(lifecycle:SetFeatureEnabled("uielements", "uielements.talkingHead", false) == true,
            "disable talking head failed")
        check(reload:IsPending() == false, "reverting talking head clears pending")
    end)
    pcall(lifecycle.SetFeatureEnabled, lifecycle, "uielements", "uielements.talkingHead", false)
    ns.Reload:ClearPending("test.action")
    _G.ReloadUI, _G.C_UI = oldReloadUI, oldCUI
    if not ok then
        error(err, 0)
    end
end)

test("scroll status tables restore list/grid selection and scroll", function()
    local UI = hostNS.UI
    local parent = CreateFrame("Frame", nil, _G.UIParent)
    parent:SetSize(900, 400)

    local status = { selectedKey = "B", scroll = 0.5 }
    local list = UI:CreateList(parent, {
        rowWidth = 500,
        rowHeight = 26,
        status = status,
        onBind = function(row, entry)
            if not row.label then
                row.label = UI:CreateLabel(row, { x = 4, y = -4, width = 400 })
            end
            row.label:SetText(entry.name)
        end,
    })
    list:SetData({
        { key = "A", name = "A" },
        { key = "B", name = "B" },
        { key = "C", name = "C" },
    })
    checkEqual(list:GetSelectedIndex(), 2, "list should restore selected key")
    checkEqual(status.selectedKey, "B", "list status selected key")
    check(list.scroll:GetVerticalScroll() > 0, "list should restore scroll ratio")
    local beforeScroll = list.scroll:GetVerticalScroll()
    list:SetData({
        { key = "A", name = "A" },
        { key = "B", name = "B" },
    })
    checkEqual(list:GetSelectedIndex(), 2, "list selection should persist across data updates")
    check(list.scroll:GetVerticalScroll() > 0, "list should preserve scroll across data updates")
    local _ = beforeScroll
    list:Select(1)
    checkEqual(status.selectedKey, "A", "list Select should update status key")
    list:SetData({ { key = "A", name = "A" } })
    checkEqual(list.rows[2]:IsShown(), false, "list stale row should hide")
    list:SetData({})
    checkEqual(list.scroll:GetVerticalScroll(), 0, "empty list should reset scroll")
    check(list.empty == nil or true, "list empty label optional")

    local gridStatus = { selectedKey = "T2", scroll = 0.25 }
    local grid = UI:CreateIconGrid(parent, {
        width = 500,
        itemSize = 40,
        gapX = 25,
        gapY = 20,
        status = gridStatus,
        emptyText = "empty",
        onBind = function(tile, entry)
            tile:SetIcon("Interface\\Icons\\INV_Misc_QuestionMark")
            tile:SetTooltip({ title = entry.name })
        end,
    })
    grid:SetData({
        { key = "T1", name = "One" },
        { key = "T2", name = "Two" },
        { key = "T3", name = "Three" },
    })
    checkEqual(grid:GetSelectedIndex(), 2, "grid should restore selected key")
    checkEqual(gridStatus.selectedKey, "T2", "grid status selected key")
    check(grid.scroll:GetVerticalScroll() > 0, "grid should restore scroll ratio")
    checkEqual(grid:GetColumns(), math.floor((500 + 25) / (40 + 25)), "grid column count")
    checkEqual(grid.tiles[1]:GetTooltip().title, "One", "grid tile tooltip should bind")
    grid:Select(3)
    checkEqual(gridStatus.selectedKey, "T3", "grid Select should update status key")
    grid:SetData({ { key = "T1", name = "One" } })
    checkEqual(grid:GetSelectedIndex(), nil, "grid missing selected key should clear selection")
    checkEqual(grid.tiles[2]:IsShown(), false, "grid stale tile should hide")
    checkEqual(grid.tiles[2]:GetEntry(), nil, "grid stale tile should clear entry")
    checkEqual(grid.tiles[2]:GetTooltip(), nil, "grid stale tile should clear tooltip")
    grid:ResetScroll()
    checkEqual(grid.scroll:GetVerticalScroll(), 0, "grid ResetScroll should reset")
    stub.FlushTimers()
end)

test("input, search, text area guards, disabled state and cursor links", function()
    local UI = hostNS.UI
    local parent = CreateFrame("Frame", nil, _G.UIParent)

    local changes, enters = 0, 0
    local edit = UI:CreateInput(parent, {
        width = 200,
        value = "a",
        acceptLinks = true,
        onChange = function()
            changes = changes + 1
        end,
        onEnter = function()
            enters = enters + 1
        end,
    })
    edit:SetText("b")
    stub.FireScript(edit, "OnTextChanged")
    checkEqual(changes, 0, "programmatic SetText must not fire onChange")
    edit.text = "c"
    stub.FireScript(edit, "OnTextChanged")
    checkEqual(changes, 1, "user text change should fire once")
    stub.FireScript(edit, "OnTextChanged")
    checkEqual(changes, 1, "unchanged text should not fire again")

    edit:SetEnabled(false)
    stub.FireScript(edit, "OnEnterPressed")
    checkEqual(enters, 0, "disabled input should ignore Enter")
    edit:SetEnabled(true)
    stub.FireScript(edit, "OnEnterPressed")
    checkEqual(enters, 1, "enabled input should accept Enter")

    local oldCursorInfo, oldClearCursor = rawget(_G, "GetCursorInfo"), rawget(_G, "ClearCursor")
    local cleared = false
    _G.GetCursorInfo = function()
        return "item", 123, "Item Link"
    end
    _G.ClearCursor = function()
        cleared = true
    end
    edit:SetText(">")
    stub.FireScript(edit, "OnReceiveDrag")
    checkEqual(edit:GetText(), ">Item Link", "drag link should insert into input")
    check(cleared, "cursor should clear after link insert")
    rawset(_G, "GetCursorInfo", oldCursorInfo)
    rawset(_G, "ClearCursor", oldClearCursor)

    local searchChanges = 0
    local search = UI:CreateSearchBox(parent, {
        width = 220,
        value = "",
        placeholder = "Search",
        onChange = function()
            searchChanges = searchChanges + 1
        end,
    })
    search:SetText("ore")
    checkEqual(search:GetText(), "ore", "search SetText")
    local afterSet = searchChanges
    stub.FireScript(search.edit, "OnTextChanged")
    checkEqual(searchChanges, afterSet, "search programmatic text should not double fire")
    search:SetEnabled(false)
    checkEqual(search:GetText(), "ore", "disabled search keeps text")

    local areaChanges = 0
    local area = UI:CreateTextArea(parent, {
        width = 300,
        height = 100,
        value = "one",
        acceptLinks = true,
        onChange = function()
            areaChanges = areaChanges + 1
        end,
    })
    area:SetText("two")
    stub.FireScript(area.edit, "OnTextChanged")
    checkEqual(areaChanges, 0, "text area programmatic SetText must not fire onChange")
    area.edit.text = "three"
    stub.FireScript(area.edit, "OnTextChanged")
    checkEqual(areaChanges, 1, "text area user change should fire once")
    area:SetEnabled(false)
    checkEqual(area.edit._disabled, true, "text area disable should mark edit disabled")
end)

test("dropdown supports scrolling, disabled items, popup focus and row cleanup", function()
    local UI = hostNS.UI
    local parent = CreateFrame("Frame", nil, _G.UIParent)
    local changes = {}
    local opened, closed = 0, 0
    local items = {
        { value = "a", text = "Alpha" },
        { value = "b", text = "Beta", disabled = true },
        { value = "c", text = "Gamma" },
    }
    local dropdown = UI:CreateDropdown(parent, {
        width = 180,
        maxHeight = 48,
        items = function()
            return items
        end,
        onChange = function(value)
            changes[#changes + 1] = value
        end,
        onOpen = function() opened = opened + 1 end,
        onClose = function() closed = closed + 1 end,
    })
    check(dropdown.arrow.texCoord ~= nil and dropdown.arrow.texCoord[3] == 0
        and dropdown.arrow.texCoord[4] == 1, "closed dropdown arrow points down")
    dropdown:GetScript("OnClick")(dropdown)
    checkEqual(dropdown._open, true, "dropdown should open")
    check(dropdown.arrow.texCoord ~= nil and dropdown.arrow.texCoord[3] == 1
        and dropdown.arrow.texCoord[4] == 0, "open dropdown arrow flips up")
    check(UI.activePopup == dropdown, "dropdown should register as active popup")
    checkEqual(opened, 1, "onOpen callback")
    local menu = dropdown._menu
    check(menu ~= nil and menu.rows[1]:IsShown(), "dropdown menu rows shown")
    checkEqual(menu:GetFrameStrata(), "FULLSCREEN_DIALOG", "dropdown menu above the main window strata")
    check(dropdown._blocker ~= nil and dropdown._blocker:GetFrameStrata() == "FULLSCREEN",
        "dropdown blocker above the main window strata")
    checkEqual(menu.rows[2]._disabled, true, "disabled item flag")
    check(menu:GetHeight() <= 56, "dropdown max height respected with 4 px menu padding")
    checkEqual(menu.rows[1]:GetHeight(), UI.Style.sizes.dropdownRowHeight or 28,
        "dropdown menu rows use the roomier menu row height")
    check(menu.scroll ~= nil and menu.content:GetHeight() > menu:GetHeight(), "dropdown content scrollable")
    menu.rows[2]:GetScript("OnClick")(menu.rows[2])
    checkEqual(#changes, 0, "disabled dropdown item must not select")
    checkEqual(dropdown:GetValue(), nil, "disabled item leaves value nil")
    menu.rows[1]:GetScript("OnClick")(menu.rows[1])
    checkEqual(dropdown:GetValue(), "a", "dropdown item selection")
    checkEqual(dropdown:GetText(), "Alpha", "dropdown text updated")
    checkEqual(#changes, 1, "dropdown onChange fired")
    checkEqual(dropdown._open, false, "dropdown closes after selection")
    check(UI.activePopup == nil, "active popup cleared after selection")
    checkEqual(closed, 1, "onClose callback")

    dropdown:GetScript("OnClick")(dropdown)
    check(dropdown._open, "dropdown reopens")
    UI:CloseActivePopup()
    checkEqual(dropdown._open, false, "CloseActivePopup closes dropdown")
    checkEqual(closed, 2, "onClose fired for active popup close")

    items = { { value = "c", text = "Gamma" } }
    dropdown:GetScript("OnClick")(dropdown)
    checkEqual(menu.rows[2]:IsShown(), false, "stale dropdown row hidden")
    checkEqual(menu.rows[2]._onSelect, nil, "stale dropdown row callback cleared")
    dropdown:SetEnabled(false)
    checkEqual(dropdown._disabled, true, "dropdown disabled")
    dropdown:GetScript("OnClick")(dropdown)
    checkEqual(dropdown._open, false, "disabled dropdown cannot open")
    dropdown:SetEnabled(true)
    stub.FlushTimers()
end)

test("slider step buttons, value readout, wheel, commit and programmatic guards", function()
    local UI = hostNS.UI
    local parent = CreateFrame("Frame", nil, _G.UIParent)
    local changes, commits = {}, {}
    local slider = UI:CreateSlider(parent, {
        width = 220,
        min = 0,
        max = 1,
        step = 0.25,
        value = 0.5,
        formatter = function(value)
            return string.format("%.0f%%", (tonumber(value) or 0) * 100)
        end,
        onChange = function(value)
            changes[#changes + 1] = value
        end,
        onCommit = function(value)
            commits[#commits + 1] = value
        end,
    })
    checkEqual(slider:GetValue(), 0.5, "slider initial value")
    checkEqual(slider.valueText:GetText(), "50", "slider readout displays number without unit")
    check(slider.edit == nil, "slider must not create a manual input box")
    check(slider.lowText == nil and slider.highText == nil, "slider must not render min/max labels")
    check(slider.decrementButton ~= nil and slider.incrementButton ~= nil,
        "slider must expose left/right step buttons")
    checkEqual(slider.decrementButton:GetLabel(), "", "left step button should use an arrow icon")
    checkEqual(slider.incrementButton:GetLabel(), "", "right step button should use an arrow icon")
    check(slider.decrementArrow ~= nil and slider.incrementArrow ~= nil,
        "slider step arrow textures missing")
    check(type(slider.decrementArrow.texture) == "string"
        and slider.decrementArrow.texture:find("ui_arrow_left.tga", 1, true) ~= nil,
        "left step button arrow texture")
    check(type(slider.incrementArrow.texture) == "string"
        and slider.incrementArrow.texture:find("ui_arrow_right.tga", 1, true) ~= nil,
        "right step button arrow texture")
    check(slider.decrementArrow:GetWidth() == (UI.Style.sizes.sliderArrowWidth or 5)
        and slider.decrementArrow:GetHeight() == (UI.Style.sizes.sliderArrowHeight or 8),
        "slider arrows should use compact 5x8 textures")
    check((UI.Style.sizes.sliderValueWidth or 44) <= 30
        and (UI.Style.sizes.sliderGap or 6) <= 4,
        "slider readout column and internal gaps should be tightened")
    checkEqual(slider.valueText:GetWidth(), UI.Style.sizes.sliderValueWidth or 30,
        "slider value column width follows tightened token")
    slider:SetValue(0.3)
    checkEqual(slider:GetValue(), 0.25, "slider SetValue snaps to step")
    checkEqual(slider.valueText:GetText(), "25", "slider readout syncs without unit")
    checkEqual(#changes, 0, "programmatic SetValue must not fire onChange")
    slider.incrementButton:GetScript("OnClick")(slider.incrementButton)
    checkEqual(slider:GetValue(), 0.5, "increment button advances one step")
    checkEqual(slider.valueText:GetText(), "50", "increment readout updates")
    checkEqual(#changes, 1, "increment button fires onChange")
    checkEqual(#commits, 1, "increment button fires onCommit")
    slider.decrementButton:GetScript("OnClick")(slider.decrementButton)
    checkEqual(slider:GetValue(), 0.25, "decrement button lowers one step")
    checkEqual(#changes, 2, "decrement button fires onChange")
    checkEqual(#commits, 2, "decrement button fires onCommit")
    local inner = slider:GetSlider()
    inner:GetScript("OnMouseWheel")(inner, 1)
    checkEqual(slider:GetValue(), 0.5, "slider wheel steps up")
    checkEqual(#changes, 3, "slider wheel fires onChange")
    inner:GetScript("OnMouseUp")(inner)
    checkEqual(#commits, 3, "slider mouse up fires onCommit")
    slider:SetEnabled(false)
    inner:GetScript("OnMouseWheel")(inner, -1)
    checkEqual(slider:GetValue(), 0.5, "disabled slider ignores wheel")
    slider.incrementButton:GetScript("OnClick")(slider.incrementButton)
    checkEqual(slider:GetValue(), 0.5, "disabled slider ignores step buttons")
    slider:SetEnabled(true)
    slider:Disable()
    checkEqual(slider._disabled, true, "slider Disable alias")
    slider:Enable()
    checkEqual(slider._disabled, false, "slider Enable alias")
end)

test("structured tooltip scrolls, reuses field pool and hides with owner", function()
    local UI = hostNS.UI
    local owner = CreateFrame("Button", nil, _G.UIParent)
    owner:SetSize(40, 40)
    local fields = {}
    for index = 1, 24 do
        fields[index] = { "Field" .. index, "Value " .. index }
    end
    local currentSpec = {
        title = "Test Mount",
        description = "Hover description body.",
        status = { text = "Unavailable", kind = "bad" },
        fields = fields,
        cost = { text = "15", icon = "Interface\\Icons\\INV_Misc_QuestionMark" },
        badges = { "Horde" },
        preview = { icon = "Interface\\Icons\\INV_Misc_QuestionMark", size = 40 },
        footer = "Click for details",
        maxHeight = 100,
        delay = 0,
    }
    UI:AttachTooltip(owner, function()
        return currentSpec
    end)
    stub.FireScript(owner, "OnEnter")
    local panel = UI.tooltipPanel
    check(panel ~= nil and panel:IsShown(), "tooltip panel shown")
    checkEqual(panel:GetHeight(), 100, "tooltip max height respected")
    check(panel.content:GetHeight() > 100, "tooltip content taller than viewport")
    check(panel.scroll:GetVerticalScrollRange() > 0, "tooltip scroll range available")
    check(panel.scroll.scrollBar ~= nil and panel.scroll.scrollBar:IsShown(),
        "tooltip scrollbar shown when content overflows")
    check(panel.content.preview:IsShown(), "tooltip preview shown")
    check(panel.content.description:IsShown(), "tooltip description shown")
    checkEqual(panel.content.description:GetText(), "Hover description body.", "tooltip description text")
    local pooled = #panel.content.fieldPool
    check(pooled >= 2, "tooltip field pool populated")
    checkEqual(panel.content.fieldPool[1][2]:GetText(), "Value 1", "tooltip field text")
    panel.scroll:SetVerticalScroll(40)
    check(panel.scroll:GetVerticalScroll() >= 40, "tooltip scrolls")

    currentSpec = { title = "Simple", fields = { { "Source", "Vendor" } }, delay = 0 }
    stub.FireScript(owner, "OnEnter")
    checkEqual(#currentSpec.fields, 1, "sanity")
    check(panel:IsShown(), "tooltip re-shown")
    checkEqual(panel.content.title:GetText(), "Simple", "tooltip title updated")
    checkEqual(panel.scroll:GetVerticalScroll(), 0, "tooltip scroll resets on reopen")
    checkEqual(panel.content.fieldPool[2][1]:IsShown(), false, "stale tooltip field hidden")
    checkEqual(panel.content.preview:IsShown(), false, "stale tooltip preview hidden")
    checkEqual(panel.content.costText:IsShown(), false, "stale tooltip cost hidden")
    checkEqual(panel.content.description:IsShown(), false, "stale tooltip description hidden")

    currentSpec = {
        title = "Compact",
        description = "Show casts for this session.",
        delay = 0,
    }
    stub.FireScript(owner, "OnEnter")
    check(panel:GetWidth() < 320 and panel:GetWidth() >= 160,
        "compact settings tooltip should auto-size its width")
    check(panel.scroll.scrollBar == nil or not panel.scroll.scrollBar:IsShown(),
        "tooltip scrollbar hidden when content fits")
    panel.scroll._hideScrollBar = nil
    panel.scroll:SetHeight(panel:GetHeight())
    panel.content:SetHeight(panel:GetHeight() + 0.5)
    panel.scroll:UpdateScrollBar(true)
    check(not panel.scroll.scrollBar:IsShown(),
        "fractional 1 px scroll range must not reveal the tooltip scrollbar")
    checkEqual(panel.content.fieldPool[1][1]:IsShown(), false,
        "pooled fields should hide when the new tooltip has none")

    currentSpec = { title = "Skip Empty", fields = { { "Empty", "" }, { "Source", "Vendor" } }, delay = 0 }
    stub.FireScript(owner, "OnEnter")
    checkEqual(panel.content.fieldPool[1][1]:IsShown(), false,
        "empty field value must not leave a stale recycled row")
    checkEqual(panel.content.fieldPool[2][1]:IsShown(), true,
        "non-empty field after an empty one should render")
    checkEqual(panel.content.fieldPool[2][1]:GetText(), "Source", "shifted field label text")

    stub.FireScript(owner, "OnLeave")
    checkEqual(panel:IsShown(), false, "tooltip hides on leave")
    stub.FireScript(owner, "OnEnter")
    check(panel:IsShown(), "tooltip shown again")
    stub.FireScript(owner, "OnHide")
    checkEqual(panel:IsShown(), false, "tooltip hides on owner hide")
end)

test("section headers, progress stats, version backgrounds", function()
    local UI = hostNS.UI
    local parent = CreateFrame("Frame", nil, _G.UIParent)
    parent:SetSize(948, 400)
    checkEqual(UI:RegisterVersionBackground("testbg", { texture = "" }), false, "invalid background rejected")
    checkEqual(UI:RegisterVersionBackground("testbg", {
        texture = "Interface\\Icons\\INV_Misc_QuestionMark",
        alpha = 0.5,
        tint = { 0.8, 0.8, 0.8 },
    }), true, "valid background registered")
    local header = UI:CreateSectionHeader(parent, {
        title = "Expansion",
        width = 900,
        total = 10,
        value = 4,
        background = "testbg",
    })
    checkEqual(header.title:GetText(), "Expansion", "section header title")
    check(header.progressStat ~= nil, "section header progress stat")
    checkEqual(header.progressStat.label:GetText(), "4/10", "progress stat label")
    check(header._versionBackground ~= nil, "version background created")
    header:SetProgress(9, 10)
    checkEqual(header.progressStat.label:GetText(), "9/10", "progress stat updates")
    local fallback = UI:ApplyVersionBackground(CreateFrame("Frame", nil, parent), "missing")
    checkEqual(fallback, nil, "missing background falls back to nil")
    local sub = UI:CreateSubHeader(parent, { title = "Sub" })
    checkEqual(sub:GetText(), "Sub", "subheader text")
    local stat = UI:CreateProgressStat(parent, { width = 180, total = 5, value = 2 })
    checkEqual(stat.label:GetText(), "2/5", "progress stat standalone")
    stat:SetValue(0.5)
    checkEqual(stat.label:GetText(), "0.5", "progress stat SetValue text")
end)

test("settings renderer hidden, disabled, confirm and validate", function()
    local UI = hostNS.UI
    local actionCalls = 0
    local ok, err = _G.WarbandMateAPI:DefineModule({
        id = "test_settings_ui",
        api = 1,
        title = "Test Settings UI",
        description = "Synthetic module for settings renderer predicate checks.",
        category = "settings",
        order = 1002,
        controls = {
            { type = "boolean", key = "test.settingsui.hidden", name = "Hidden", description = "Hidden control.", default = false, hidden = true },
            { type = "button", key = "test.settingsui.disabledbtn", name = "Disabled Button", description = "Disabled action.", label = "Run", disabled = true, onClick = function() actionCalls = actionCalls + 1 end },
            { type = "button", key = "test.settingsui.confirmbtn", name = "Confirm Button", description = "Confirm action.", label = "Act", confirm = true, onClick = function() actionCalls = actionCalls + 1 end },
            {
                type = "input",
                key = "test.settingsui.input",
                name = "Input",
                description = "Validated input.",
                validate = function(_, text)
                    if text == "bad" then
                        return false, "bad value"
                    end
                    return true
                end,
            },
        },
    })
    check(ok == true, "DefineModule(test_settings_ui) failed: " .. tostring(err))
    local module = hostNS.Registry:GetModule("test_settings_ui")
    check(module ~= nil, "test_settings_ui module missing")
    module.settings = module.settings or { enabled = {}, options = {}, values = {} }
    module.settings.values = module.settings.values or {}
    local container = CreateFrame("Frame", nil, _G.UIParent)
    container:SetSize(948, 500)
    local controller = hostNS.Settings:RenderModule(container, module)
    check(controller.byKey["test.settingsui.hidden"] == nil, "hidden control should not render")
    local disabledEntry = controller.byKey["test.settingsui.disabledbtn"]
    check(disabledEntry ~= nil, "disabled button entry exists")
    checkEqual(disabledEntry.getEnabled(), false, "disabled predicate disables control")
    controller:Sync()
    check(disabledEntry.row:IsDimmed() == true, "settings renderer should dim rows through component API")
    local enabledEntry = controller.byKey["test.settingsui.input"]
    check(enabledEntry ~= nil and enabledEntry.row:IsDimmed() == false,
        "enabled settings rows should not be dimmed")
    disabledEntry.button:GetScript("OnClick")(disabledEntry.button)
    checkEqual(actionCalls, 0, "disabled button action blocked")

    local confirmEntry = controller.byKey["test.settingsui.confirmbtn"]
    check(confirmEntry ~= nil, "confirm button entry exists")
    confirmEntry.button:GetScript("OnClick")(confirmEntry.button)
    checkEqual(actionCalls, 0, "confirm button waits for confirmation")
    local dialog = UI.confirmDialog
    check(dialog ~= nil and dialog:IsShown(), "confirm dialog shown")
    dialog.confirm:GetScript("OnClick")(dialog.confirm)
    checkEqual(actionCalls, 1, "confirm dialog runs action")

    local inputEntry = controller.byKey["test.settingsui.input"]
    check(inputEntry ~= nil and inputEntry.input ~= nil, "input entry exists")
    inputEntry.input:SetText("bad")
    stub.FireScript(inputEntry.input, "OnEnterPressed")
    checkEqual(module.settings.values["test.settingsui.input"], nil, "invalid input rejected")
    inputEntry.input:SetText("good")
    stub.FireScript(inputEntry.input, "OnEnterPressed")
    checkEqual(module.settings.values["test.settingsui.input"], "good", "valid input saved")
    stub.FlushTimers()
end)

test("minimap settings omit redundant coordinates and clock features", function()
    local minimapModule = hostNS.Registry:GetModule("minimap")
    check(minimapModule ~= nil, "minimap module missing")
    local features = {}
    for _, feature in ipairs(minimapModule.features or {}) do
        features[feature.id] = feature
    end
    check(features["minimap.coords"] == nil, "minimap.coords should be removed")
    check(features["minimap.clock"] == nil, "minimap.clock should be removed")
    check(features["minimap.zoom"] ~= nil, "minimap.zoom should remain")
    check(features["minimap.hideChrome"] ~= nil, "minimap.hideChrome should remain")
    for _, control in ipairs(minimapModule._controls or {}) do
        local name = tostring(control.name or "")
        check(name ~= "显示坐标" and name ~= "显示时钟", "redundant minimap control still rendered: " .. name)
    end
end)

test("minimap button is round, movable and persists angle", function()
    local setup = hostNS.SuiteSetup
    check(type(setup) == "table", "SuiteSetup missing")
    local button = setup:EnsureMinimapButton()
    check(button ~= nil, "minimap button was not created")
    checkEqual(button.bg:GetWidth(), 24, "minimap button circular background size")
    checkEqual(button.icon:GetWidth(), 22, "minimap button circular icon size")
    checkEqual(button.border:GetWidth(), 50, "minimap button tracking border size")
    check(hostFileExists("media/icon_minimap.tga"), "dedicated 64px minimap icon asset missing")
    checkEqual(button.icon.texture, "Interface\\AddOns\\WarbandMate\\media\\icon_minimap.tga",
        "minimap button should use the dedicated 64px icon")
    local iLeft, iRight, iTop, iBottom = button.icon:GetTexCoord()
    checkEqual(iLeft, 0, "minimap icon full-width crop left")
    checkEqual(iRight, 1, "minimap icon full-width crop right")
    checkEqual(iTop, 0, "minimap icon full-height crop top")
    checkEqual(iBottom, 1, "minimap icon full-height crop bottom")
    check(type(button:GetScript("OnDragStart")) == "function", "minimap drag start script missing")
    check(type(button:GetScript("OnDragStop")) == "function", "minimap drag stop script missing")
    check(type(button:GetScript("OnUpdate")) == "function", "minimap drag update script missing")

    local point, _, relPoint, x, y = button:GetPoint(1)
    checkEqual(point, "CENTER", "minimap button anchor point")
    checkEqual(relPoint, "CENTER", "minimap button relative point")
    check(x > 0 and y > 0, "default minimap angle should place the button upper-right")

    local oldAngle = hostNS.db.settings.minimapAngle
    local rimRadius = _G.Minimap:GetWidth() / 2
    local distance = math.sqrt(x * x + y * y)
    local buttonRadius = 16
    local overlap = buttonRadius - (distance - rimRadius)
    check(math.abs(distance - rimRadius) < 0.01,
        "minimap button center should sit exactly on the minimap rim line")
    check(distance < rimRadius + 10,
        "minimap button should sit closer to the rim than the old outer offset")
    check(overlap >= 10,
        "minimap button should overlap the minimap border substantially: " .. tostring(overlap))
    setup:SetMinimapAngle(180)
    checkEqual(tonumber(hostNS.db.settings.minimapAngle), 180, "minimap angle persists")
    local _, _, _, x2, y2 = button:GetPoint(1)
    check(x2 < 0 and math.abs(y2) < 0.001, "angle 180 places the button on the left rim")

    setup:ResetMinimapButtonPosition()
    checkEqual(tonumber(hostNS.db.settings.minimapAngle), 45, "reset minimap position uses default")
    hostNS.db.settings.minimapAngle = oldAngle
    setup:UpdateMinimapButtonPosition()
end)

test("window position persistence and measured tab layout", function()
    local UI = hostNS.UI
    local parent = CreateFrame("Frame", nil, _G.UIParent)
    UI:OpenTab("overview")
    check(UI.frame ~= nil, "window frame missing")
    local oldPosition = hostNS.db.settings.windowPosition
    hostNS.db.settings.windowPosition = { x = 120, y = 80 }
    UI:ApplyWindowPosition(UI.frame)
    local point, _, relPoint, x, y = UI.frame:GetPoint(1)
    checkEqual(point, "TOPLEFT", "window restored anchor point")
    checkEqual(relPoint, "BOTTOMLEFT", "window restored relative point")
    checkEqual(x, 120, "window restored x")
    local frameHeight = tonumber(UI.frame:GetHeight()) or 0
    check(y == 80 + frameHeight, "window restored y offset: " .. tostring(y))
    UI.frame:SetPoint("TOPLEFT", _G.UIParent, "BOTTOMLEFT", 10, 20)
    UI:SaveWindowPosition(UI.frame)
    local saved = hostNS.db.settings.windowPosition
    check(saved ~= nil and type(saved.x) == "number" and type(saved.y) == "number", "window position saved")
    check(saved.custom == true, "dragged window position should be marked custom")

    -- A legacy bare {0, 0} position (saved while anchored CENTER) must not pin
    -- the window to the bottom-left; no saved position also opens centered.
    hostNS.db.settings.windowPosition = { x = 0, y = 0 }
    UI:ApplyWindowPosition(UI.frame)
    local defaultPoint, _, defaultRelPoint, defaultX, defaultY = UI.frame:GetPoint(1)
    checkEqual(defaultPoint, "CENTER", "legacy zero position should recenter the window")
    checkEqual(defaultRelPoint, "CENTER", "centered window relative point")
    checkEqual(defaultX, 0, "centered window x offset")
    checkEqual(defaultY, 0, "centered window y offset")
    check(hostNS.db.settings.windowPosition == nil, "legacy zero position should be cleared")
    hostNS.db.settings.windowPosition = nil
    UI:ApplyWindowPosition(UI.frame)
    local freshPoint = UI.frame:GetPoint(1)
    checkEqual(freshPoint, "CENTER", "missing saved position should default centered")

    -- Saving while the frame is anchored CENTER must record real offsets.
    UI.frame:ClearAllPoints()
    UI.frame:SetPoint("CENTER", _G.UIParent, "CENTER", 0, 0)
    UI:SaveWindowPosition(UI.frame)
    local centered = hostNS.db.settings.windowPosition
    local uiWidth = _G.UIParent:GetWidth()
    local uiHeight = _G.UIParent:GetHeight()
    local expectedX = (uiWidth - UI.frame:GetWidth()) / 2
    local expectedY = (uiHeight - UI.frame:GetHeight()) / 2
    check(centered ~= nil and math.abs(centered.x - expectedX) < 0.001 and math.abs(centered.y - expectedY) < 0.001,
        "centered anchor should save centered offsets, not 0,0")
    check(centered.custom == true, "centered saved position should be marked custom")
    hostNS.db.settings.windowPosition = oldPosition

    check(UI:MeasureText("测试", "tab") < UI:MeasureText("Blacksmithing", "tab"), "text measurement distinguishes CJK and Latin")
    UI:SelectCategory("profession")
    local seen = 0
    for id, button in pairs(UI.moduleButtons or {}) do
        if button:IsShown() then
            local _, bx, by = button:GetPoint(1)
            checkEqual(by, 0, "module tab stays on single row: " .. tostring(id))
            check(button:GetWidth() > 0, "tab width positive")
            check(button:GetWidth() == math.floor(button:GetWidth()),
                "tab width should snap to whole pixels: " .. tostring(id))
            check(bx == math.floor(bx), "tab x position should snap to whole pixels: " .. tostring(id))
            seen = seen + 1
        end
    end
    check(seen >= 11, "expected profession tabs to be laid out")
    checkEqual(UI.categoryHolder:GetHeight(), UI.Style.sizes.tabHeight or 32,
        "category holder matches selected tab height")
    for id, button in pairs(UI.categoryButtons or {}) do
        if button:IsShown() then
            local point = button:GetPoint(1)
            checkEqual(point, "TOPLEFT", "bottom category tab anchored to shared top edge: " .. tostring(id))
        end
    end
end)

test("settings navigation merges grouped tabs without page-title tabs", function()
    local UI = hostNS.UI
    local registry = hostNS.Registry
    check(UI:OpenTab("minimap") == true, "OpenTab(minimap) failed")
    checkEqual(UI.activeTab, "minimap", "minimap page active")
    checkEqual(UI.activeCategory, "interface", "interface category active")

    local interfaceGroups = registry:GetCategoryGroups("interface")
    local interfaceVisible = {}
    local interfaceCount = 0
    for id, button in pairs(UI.moduleButtons or {}) do
        if button:IsShown() then
            interfaceCount = interfaceCount + 1
            interfaceVisible[id] = true
            local label = button.Text and button.Text:GetText() or ""
            check(label ~= "", "top group tab missing label: " .. tostring(id))
            check(button:GetWidth() >= UI:MeasureText(label, "tab") + 8,
                "top group tab should fit its label: " .. tostring(id))
            checkEqual(button.groupKey, id, "top tab should expose its group key")
        end
    end
    checkEqual(interfaceCount, #interfaceGroups, "interface strip should show merged group tabs only")
    for _, group in ipairs(interfaceGroups) do
        check(interfaceVisible[group.key], "missing interface group tab: " .. group.key)
    end
    check(UI.moduleButtons["maps"]._active == true, "active interface group tab should be highlighted")

    local minimap = registry:GetModule("minimap")
    local worldmap = registry:GetModule("worldmap")
    check(minimap._groupSwitchButtons == nil,
        "page header must not add sibling tabs after the title")
    check(minimap._panel and minimap._panel.toolbar
        and minimap._panel.toolbar:GetWidth() == UI.Style.spacing.contentWidth
        and minimap._panel.toolbar:GetHeight() == 22,
        "page header toolbar needs a non-zero header-sized rect for anchored actions")
    check(minimap._panel == worldmap._panel,
        "grouped modules should share one merged page panel")
    checkEqual(minimap._settingsController, worldmap._settingsController,
        "grouped modules should share one merged settings controller")
    check(minimap._settingsController.byKey["minimap.zoom"] ~= nil
        and minimap._settingsController.byKey["worldmap.coords"] ~= nil,
        "map group settings should combine minimap and worldmap sections")
    checkEqual(#minimap._subtabEntries, 1, "config-only group should not add page-title sub-tabs")

    check(UI:OpenTab("worldmap") == true, "OpenTab(worldmap) failed")
    checkEqual(UI.activeTab, "worldmap", "worldmap module active")
    check(UI.moduleButtons["maps"]._active == true, "map group tab remains highlighted")

    check(UI:OpenTab("gearlv") == true, "OpenTab(gearlv) failed")
    checkEqual(UI.activeTab, "gearlv", "gearlv active")
    check(UI.moduleButtons["gear"]._active == true, "gear group active")
    local inventory = registry:GetModule("inventory")
    check(inventory._panel == registry:GetModule("gearlv")._panel,
        "inventory and gearlv should share the gear group panel")
    check(inventory._settingsController ~= nil
        and inventory._settingsController.byKey["inventory.autoScan"] ~= nil
        and inventory._settingsController.byKey["gearlv.panel"] ~= nil,
        "gear group settings should combine inventory and gearlv sections")
    check(inventory._viewContext ~= nil and registry:GetModule("gearlv")._viewContext ~= nil,
        "all grouped modules should keep their view contexts")
    local gearSubEntries = inventory._subtabEntries or {}
    check(#gearSubEntries >= 5, "gear group should expose views plus one settings subtab")
    checkEqual(gearSubEntries[#gearSubEntries].key, "gear.settings",
        "gear settings subtab key")
    local gearSubButtons = inventory._subtabButtons or {}
    local searchTabButton = gearSubButtons[inventory.views[1].id]
    check(searchTabButton ~= nil and type(searchTabButton:GetScript("OnClick")) == "function",
        "gear view sub-tab button should have a click handler")
    searchTabButton:GetScript("OnClick")(searchTabButton)
    checkEqual(UI.activeTab, "inventory", "clicking a grouped view sub-tab should select its module")
    checkEqual(inventory._panel._activeSubtabKey, inventory.views[1].id,
        "clicking a grouped view sub-tab should show that view")
    local gearSettingsTab = gearSubButtons[inventory._groupSettingsKey]
    check(gearSettingsTab ~= nil, "gear settings subtab button missing")
    gearSettingsTab:GetScript("OnClick")(gearSettingsTab)
    checkEqual(inventory._panel._activeSubtabKey, "gear.settings",
        "clicking the merged settings sub-tab should show merged settings")

    UI.groupLastTab = {}
    UI:SelectCategory("gameplay")
    local gameplayGroups = registry:GetCategoryGroups("gameplay")
    local gameplayVisible = {}
    local gameplayCount = 0
    for id, button in pairs(UI.moduleButtons or {}) do
        if button:IsShown() then
            gameplayCount = gameplayCount + 1
            gameplayVisible[id] = true
            local label = button.Text and button.Text:GetText() or ""
            check(button:GetWidth() >= UI:MeasureText(label, "tab") + 8,
                "gameplay group tab should fit its label: " .. tostring(id))
        end
    end
    checkEqual(gameplayCount, #gameplayGroups, "gameplay strip should show merged group tabs only")
    for _, group in ipairs(gameplayGroups) do
        check(gameplayVisible[group.key], "missing gameplay group tab: " .. group.key)
    end
    checkEqual(UI.activeTab, "loot", "gameplay category should open its first module")
    check(UI:OpenTab("waypoint") == true, "OpenTab(waypoint) failed")
    checkEqual(UI.activeCategory, "gameplay", "waypoint category active")
    check(UI.moduleButtons["navigation"]._active == true, "navigation group tab active")
    local waypoint = registry:GetModule("waypoint")
    local teleport = registry:GetModule("teleport")
    check(waypoint._panel == teleport._panel, "teleport and waypoint should share navigation panel")
    check(waypoint._groupSwitchButtons == nil,
        "waypoint page header must not create sibling tabs")
    check(waypoint._viewContext ~= nil and teleport._viewContext ~= nil,
        "navigation modules should keep their view contexts")
    local navButtons = waypoint._subtabButtons or {}
    local teleportTab = navButtons["teleport.list"]
    check(teleportTab ~= nil and type(teleportTab:GetScript("OnClick")) == "function",
        "navigation teleport sub-tab button should be clickable")
    teleportTab:GetScript("OnClick")(teleportTab)
    checkEqual(UI.activeTab, "teleport", "clicking teleport sub-tab should activate teleport module")
    checkEqual(waypoint._panel._activeSubtabKey, "teleport.list",
        "teleport view subtab should be shown after click")
    local navSettingsTab = navButtons[waypoint._groupSettingsKey]
    check(navSettingsTab ~= nil, "navigation settings subtab button missing")
    navSettingsTab:GetScript("OnClick")(navSettingsTab)
    checkEqual(waypoint._panel._activeSubtabKey, "navigation.settings",
        "navigation merged settings subtab should open on click")

    UI:OpenTab("loot")
    local lootButtons = registry:GetModule("loot")._subtabButtons or {}
    local restockTab = lootButtons["vendor.restock"]
    check(restockTab ~= nil and type(restockTab:GetScript("OnClick")) == "function",
        "loot/vendor restock sub-tab button should be clickable")
    restockTab:GetScript("OnClick")(restockTab)
    checkEqual(UI.activeTab, "vendor", "clicking restock sub-tab should activate vendor module")
    checkEqual(registry:GetModule("loot")._panel._activeSubtabKey, "vendor.restock",
        "restock view should be shown after click")
    local lootSettingsTab = lootButtons["lootvendor.settings"]
    check(lootSettingsTab ~= nil, "loot/vendor merged settings subtab button missing")
    lootSettingsTab:GetScript("OnClick")(lootSettingsTab)
    checkEqual(registry:GetModule("loot")._panel._activeSubtabKey, "lootvendor.settings",
        "loot/vendor merged settings subtab should open on click")

    local foundMapPage = false
    for _, entry in ipairs(registry:Search("小地图")) do
        if entry.kind == "page" and entry.moduleId == "minimap" then
            checkEqual(entry.path, "界面 › 地图", "grouped search page path should include group name")
            foundMapPage = true
            break
        end
    end
    check(foundMapPage, "search did not return minimap page")
    UI:OpenTab("overview")
end)

test("profile hooks, copy, export format and import callbacks", function()
    local ns = hostNS
    local ops = ns.ProfileOps
    check(type(ops) == "table", "ProfileOps table missing")
    local fired = {}
    local function hook(event)
        fired[#fired + 1] = event
    end
    local events = { "saved", "copied", "applied", "backupCreated", "imported", "reset" }
    for _, event in ipairs(events) do
        ns.ProfileHooks:Register(event, hook)
    end
    local profiles = ns.db.profiles
    profiles.saved = profiles.saved or {}
    profiles.backups = profiles.backups or {}
    profiles.settings = profiles.settings or {}
    local oldAuto = profiles.settings.autoBackup
    local oldAutoLogin = profiles.settings.autoBackupOnLogin
    profiles.settings.autoBackup = false
    local nameA, nameB = "__wm_test_profile_a", "__wm_test_profile_b"

    ops.Save(nameA)
    local backup = ops.CreateBackup("__wm_test_backup")
    local okCopy, copiedName = ops.Copy(nameA, nameB)
    checkEqual(okCopy, true, "profile copy should succeed")
    checkEqual(copiedName, nameB, "profile copy target")
    ops.Delete(nameB)
    local okApply = ops.Apply(nameA)
    checkEqual(okApply, true, "profile apply should succeed")

    local text = ops.Export()
    check(text:find("WARBANDMATE_PROFILES_V2", 1, true) == 1, "export uses V2 header")
    check(text:find("checksum=", 1, true) ~= nil, "export contains checksum")
    local tampered = text:gsub("checksum=(%x+)", "checksum=00000000")
    local okBad = ops.Import(tampered)
    checkEqual(okBad, false, "tampered export should fail checksum")
    local okImport, message = ops.Import(text)
    checkEqual(okImport, true, "valid export should import: " .. tostring(message))
    ops.ResetSettings()

    local counts = {}
    for _, event in ipairs(fired) do
        counts[event] = (counts[event] or 0) + 1
    end
    for _, event in ipairs(events) do
        check((counts[event] or 0) > 0, "expected profile hook: " .. event)
    end
    for _, event in ipairs(events) do
        ns.ProfileHooks:Unregister(event, hook)
    end
    profiles.saved[nameA] = nil
    profiles.saved[nameB] = nil
    ops.DeleteBackup(backup)
    profiles.settings.autoBackup = oldAuto
    profiles.settings.autoBackupOnLogin = oldAutoLogin
    stub.FlushTimers()
end)


test("ledger records entries, summaries, limits and market stats", function()
    local ns = hostNS
    local ledger = ns.Registry:GetModule("ledger")
    check(ledger ~= nil, "ledger module missing")
    local service = _G.WarbandMateAPI:GetService("ledger")
    check(service ~= nil, "ledger service missing")
    check(type(ns.Ledger) == "table", "ns.Ledger helper missing")
    ns.Ledger.ClearData()
    ns.db.characters = ns.db.characters or {}
    ns.db.characters["Testchar-TestRealm"] = { name = "Testchar", realm = "TestRealm" }
    local now = os.time()
    local charKey = ns:CurrentCharacterKey()
    ns.Ledger.AppendEntry({ kind = "ah_sale", amount = 1000, unitPrice = 100, count = 10, itemID = 12345, itemName = "Test Item", t = now, char = charKey })
    ns.Ledger.AppendEntry({ kind = "ah_buy", amount = -500, unitPrice = 50, count = 10, itemID = 12345, itemLink = "|cffffffff|Hitem:12345::::::::80:::::::|h[Test Item]|h|r", t = now, char = charKey })
    ns.Ledger.AppendEntry({ kind = "ah_fail", amount = 0, count = 2, itemLink = "|cffffffff|Hitem:12345::::::::80:::::::|h[Test Item]|h|r", t = now, char = charKey })
    ns.Ledger.AppendEntry({ kind = "vendor_sell", amount = 250, itemName = "Vendor loot", t = now, char = charKey })
    ns.Ledger.AppendEntry({ kind = "mail_sent", amount = -1000, other = "Testchar-TestRealm", itemName = "Transfer", t = now, char = charKey })
    local data = ns.Ledger.GetData()
    checkEqual(#data.entries, 5, "ledger entry count")
    local summary = ns.Ledger.GetSummary({})
    checkEqual(summary.count, 4, "transfer should be ignored by default")
    checkEqual(summary.totalIncome, 1250, "ledger income")
    checkEqual(summary.totalOutgoing, 500, "ledger outgoing")
    checkEqual(summary.net, 750, "ledger net")
    local stats = service:GetItemStats(12345)
    check(stats ~= nil, "market stats missing")
    checkEqual(stats.successes, 10, "market successes")
    checkEqual(stats.failures, 2, "market failures")
    check(stats.lastSold and stats.lastSold.value == 100, "last sold price")
    check(stats.lastBought and stats.lastBought.value == 50, "last bought price")
    check(stats.sold and stats.sold.min == 100 and stats.sold.max == 100, "sold stats")
    checkEqual(stats.sold.sum / stats.sold.count, 100, "sold mean")

    ledger.settings.values["ledger.ignoreTransfers"] = false
    local allSummary = ns.Ledger.GetSummary({})
    checkEqual(allSummary.count, 5, "transfers included when option disabled")
    checkEqual(allSummary.totalOutgoing, 1500, "transfer outgoing counted")
    ledger.settings.values["ledger.ignoreTransfers"] = true

    ledger.settings.values["ledger.maxEntries"] = 500
    for index = 1, 520 do
        ns.Ledger.AppendEntry({ kind = "loot", amount = 0, itemName = "Item " .. index, t = now, char = charKey })
    end
    local capped = ns.Ledger.GetData()
    checkEqual(#capped.entries, 500, "ledger max entries cap")
    check(capped.entries[1].itemName ~= "Item 1", "oldest entries should be removed first")
    ns.Ledger.ClearData()
    ledger.settings.values["ledger.maxEntries"] = nil

    check(ns.Lifecycle:SetFeatureEnabled("ledger", "ledger.monitor.quest", true) == true, "enable quest monitor")
    check(ns.Lifecycle:IsFeatureActive("ledger", "ledger.monitor.quest"), "quest monitor active")
    stub.FireEvent("QUEST_TURNED_IN", 1, 100, 5000)
    local afterQuest = ns.Ledger.GetEntries({})
    checkEqual(#afterQuest, 1, "quest entry recorded")
    checkEqual(afterQuest[1].kind, "quest", "quest kind")
    checkEqual(afterQuest[1].amount, 5000, "quest money")
    checkEqual(afterQuest[1].itemName, "Test Quest", "quest title")
    ns.Lifecycle:SetFeatureEnabled("ledger", "ledger.monitor.quest", false)
    stub.FireEvent("QUEST_TURNED_IN", 2, 100, 7000)
    checkEqual(#ns.Ledger.GetEntries({}), 1, "disabled monitor should not record")

    local oldNum, oldInfo, oldLink = _G.GetNumLootItems, _G.GetLootSlotInfo, _G.GetLootSlotLink
    _G.GetNumLootItems = function() return 1 end
    _G.GetLootSlotInfo = function() return 134400, "Loot Item", 2, nil, 3 end
    _G.GetLootSlotLink = function() return "|cffffffff|Hitem:54321::::::::80:::::::|h[Loot Item]|h|r" end
    ns.Lifecycle:SetFeatureEnabled("ledger", "ledger.monitor.loot", true)
    stub.FireEvent("LOOT_OPENED")
    ns.Lifecycle:SetFeatureEnabled("ledger", "ledger.monitor.loot", false)
    _G.GetNumLootItems, _G.GetLootSlotInfo, _G.GetLootSlotLink = oldNum, oldInfo, oldLink
    local entries = ns.Ledger.GetEntries({})
    checkEqual(#entries, 2, "loot entry recorded")
    checkEqual(entries[1].kind, "loot", "loot kind")
    checkEqual(entries[1].count, 2, "loot count")
    ns.Ledger.ClearData()
    stub.FlushTimers()
end)

test("chat timestamps, copy, history, command history and filters", function()
    local ns = hostNS
    local module = ns.Registry:GetModule("chat")
    check(module ~= nil, "chat module missing")
    local timestamps = module.featuresByID["chat.timestamps"]
    _G.__cvars.showTimestamps = "none"
    check(ns.Lifecycle:SetFeatureEnabled("chat", "chat.timestamps", true) == true, "enable timestamps")
    checkEqual(_G.GetCVar("showTimestamps"), "all", "timestamps default CVar")
    ns.Lifecycle:SetFeatureOption(module, timestamps, "format", "%H:%M")
    checkEqual(_G.GetCVar("showTimestamps"), "%H:%M", "timestamps custom format")
    ns.Lifecycle:SetFeatureOption(module, timestamps, "mode", "current")
    ns.Lifecycle:SetFeatureOption(module, timestamps, "format", "default")
    checkEqual(_G.GetCVar("showTimestamps"), "current", "timestamps current scope")
    ns.Lifecycle:SetFeatureEnabled("chat", "chat.timestamps", false)
    checkEqual(_G.GetCVar("showTimestamps"), "none", "timestamps restored")

    ns.db.data = ns.db.data or {}
    ns.db.data.chat = nil
    local copyFeature = module.featuresByID["chat.copy"]
    ns.Lifecycle:SetFeatureEnabled("chat", "chat.copy", true)
    ns.Lifecycle:SetFeatureOption(module, copyFeature, "count", 2)
    stub.FireEvent("CHAT_MSG_SAY", "one", "Alice", "", "")
    stub.FireEvent("CHAT_MSG_SAY", "two", "Bob", "", "")
    stub.FireEvent("CHAT_MSG_SAY", "three", "Cara", "", "")
    local slash = _G.SlashCmdList.WARBANDMATE
    slash("chatcopy")
    local viewerText = ns.UI.viewer and ns.UI.viewer.edit and ns.UI.viewer.edit:GetText() or ""
    check(viewerText:find("two", 1, true) ~= nil, "copy chat missing second message")
    check(viewerText:find("three", 1, true) ~= nil, "copy chat missing third message")
    check(viewerText:find("one", 1, true) == nil, "copy chat should respect count limit")
    ns.Lifecycle:SetFeatureEnabled("chat", "chat.copy", false)

    ns.Lifecycle:SetFeatureEnabled("chat", "chat.restore", true)
    stub.FireEvent("CHAT_MSG_GUILD", "guild hello", "Guildie", "", "")
    slash("chathistory")
    viewerText = ns.UI.viewer and ns.UI.viewer.edit and ns.UI.viewer.edit:GetText() or ""
    check(viewerText:find("guild hello", 1, true) ~= nil, "saved chat history missing message")
    ns.Lifecycle:SetFeatureEnabled("chat", "chat.restore", false)

    ns.db.data.chat.commandHistory = nil
    local editBox = _G.ChatFrame1EditBox
    check(editBox ~= nil, "ChatFrame1EditBox stub missing")
    editBox:SetText("")
    editBox:SetAttribute("chatType", nil)
    ns.Lifecycle:SetFeatureEnabled("chat", "chat.commandHistory", true)
    stub.FireScript(editBox, "AddHistoryLine", "hello world")
    editBox:SetText("draft")
    stub.FireScript(editBox, "OnKeyDown", "UP")
    checkEqual(editBox:GetText(), "hello world", "command history up")
    stub.FireScript(editBox, "OnKeyDown", "DOWN")
    check(tostring(editBox:GetText()):find("draft", 1, true) ~= nil, "command history down restores draft")
    ns.Lifecycle:SetFeatureEnabled("chat", "chat.commandHistory", false)
    stub.FireScript(editBox, "AddHistoryLine", "ignored after disable")
    ns.Lifecycle:SetFeatureEnabled("chat", "chat.commandHistory", true)
    local storedHistory = ns.db.data.chat.commandHistory and ns.db.data.chat.commandHistory[ns:CurrentCharacterKey()]
    check(type(storedHistory) == "table" and #storedHistory == 1, "disabled command history should not record")
    ns.Lifecycle:SetFeatureEnabled("chat", "chat.commandHistory", false)

    _G.LOOT_ITEM_SELF = "You receive loot: %s."
    ns.Lifecycle:SetFeatureEnabled("chat", "chat.compactText", true)
    local newText, sender = _G.__RunChatFilter("CHAT_MSG_LOOT", _G.ChatFrame1, "You receive loot: Test Item.", "Sender")
    checkEqual(newText, "拾取：Test Item", "compact loot text")
    checkEqual(sender, "Sender", "filter should preserve extra args")
    ns.Lifecycle:SetFeatureEnabled("chat", "chat.compactText", false)
    local originalText = _G.__RunChatFilter("CHAT_MSG_LOOT", _G.ChatFrame1, "You receive loot: Test Item.", "Sender")
    checkEqual(originalText, "You receive loot: Test Item.", "filter should be removed on disable")

    ns.Lifecycle:SetFeatureEnabled("chat", "chat.shortChannels", true)
    local shortText = _G.__RunChatFilter("CHAT_MSG_GUILD", _G.ChatFrame1, "|Hchannel:GUILD|h[Guild]|h |Hplayer:Testchar|h[Testchar]|h: hi")
    check(shortText:find("[会]", 1, true) ~= nil, "short channel tag missing")
    ns.Lifecycle:SetFeatureEnabled("chat", "chat.shortChannels", false)

    ns.Lifecycle:SetFeatureEnabled("chat", "chat.itemIcons", true)
    local iconText = _G.__RunChatFilter("CHAT_MSG_SAY", _G.ChatFrame1, "|cffffffff|Hitem:12345:0:0:0:0:0:0:0:80:::::::|h[Test Item]|h|r")
    check(iconText:find("|T134400:", 1, true) ~= nil, "item icon markup missing")
    ns.Lifecycle:SetFeatureEnabled("chat", "chat.itemIcons", false)

    ns.Lifecycle:SetFeatureEnabled("chat", "chat.linkUrls", true)
    local urlText = _G.__RunChatFilter("CHAT_MSG_SAY", _G.ChatFrame1, "see https://example.com now")
    check(urlText:find("Haddon:warbandmateurl:https://example.com", 1, true) ~= nil, "url link markup missing")
    _G.SetItemRef("addon:warbandmateurl:https://example.com")
    local urlViewerText = ns.UI.viewer and ns.UI.viewer.edit and ns.UI.viewer.edit:GetText() or ""
    check(urlViewerText:find("https://example.com", 1, true) ~= nil, "url click should open copy dialog")
    ns.Lifecycle:SetFeatureEnabled("chat", "chat.linkUrls", false)

    ns.Lifecycle:SetFeatureEnabled("chat", "chat.classColors", true)
    local classText = _G.__RunChatFilter("CHAT_MSG_SAY", _G.ChatFrame1, "|Hplayer:Testchar|h[Testchar]|h: hi")
    check(classText:find("|cff3fc7eb", 1, true) ~= nil, "class color markup missing")
    ns.Lifecycle:SetFeatureEnabled("chat", "chat.classColors", false)

    ns.Lifecycle:SetFeatureEnabled("chat", "chat.keepEditBox", true)
    editBox:Hide()
    _G.ChatEdit_DeactivateChat(editBox)
    check(editBox:IsShown(), "keep edit box should show the chat edit box")
    ns.Lifecycle:SetFeatureEnabled("chat", "chat.keepEditBox", false)
    local _ = module
    stub.FlushTimers()
end)

test("tooltip details, unit info, cursor options and market lines", function()
    local ns = hostNS
    local module = ns.Registry:GetModule("tooltip")
    check(module ~= nil, "tooltip module missing")
    local itemFeature = module.featuresByID["tooltip.itemid"]
    local itemLink = "|cffffffff|Hitem:12345:7:123:456:0:0:0:0:0:0:0:0:0:2:111:222|h[Test Item]|h|r"
    ns.Lifecycle:SetFeatureEnabled("tooltip", "tooltip.itemid", true)
    ns.Lifecycle:SetFeatureOption(module, itemFeature, "iconID", true)
    ns.Lifecycle:SetFeatureOption(module, itemFeature, "gemID", true)
    ns.Lifecycle:SetFeatureOption(module, itemFeature, "bonusID", true)
    ns.Lifecycle:SetFeatureOption(module, itemFeature, "enhancementID", true)
    _G.GameTooltip:ClearLines()
    _G.GameTooltip:SetItem("Test Item", itemLink)
    stub.FireScript(_G.GameTooltip, "OnTooltipSetItem")
    local joined = table.concat(_G.GameTooltip.lines or {}, "\n")
    check(joined:find("物品 ID：12345", 1, true) ~= nil, "item ID line missing")
    check(joined:find("图标 ID：134400", 1, true) ~= nil, "icon ID line missing")
    check(joined:find("宝石 ID：123, 456", 1, true) ~= nil, "gem ID line missing")
    check(joined:find("加成 ID：111, 222", 1, true) ~= nil, "bonus ID line missing")
    check(joined:find("强化 ID：7", 1, true) ~= nil, "enhancement ID line missing")
    ns.Lifecycle:SetFeatureEnabled("tooltip", "tooltip.itemid", false)
    _G.GameTooltip:ClearLines()
    _G.GameTooltip:SetItem("Test Item", itemLink)
    stub.FireScript(_G.GameTooltip, "OnTooltipSetItem")
    checkEqual(_G.GameTooltip:NumLines(), 0, "disabled item tooltip feature should not append lines")

    local oldExists, oldIsUnit, oldName = _G.UnitExists, _G.UnitIsUnit, _G.UnitName
    local oldGroup, oldRaid, oldPlayer = _G.GetNumGroupMembers, _G.IsInRaid, _G.UnitIsPlayer
    _G.UnitExists = function(unit)
        return unit == "mouseover" or unit == "mouseovertarget" or unit == "party1" or unit == "party1target"
    end
    _G.UnitIsUnit = function(a, b)
        if a == "party1target" and b == "mouseover" then
            return true
        end
        return a == b
    end
    _G.UnitName = function(unit)
        if unit == "mouseover" then return "Boss" end
        if unit == "mouseovertarget" then return "Tank" end
        if unit == "party1" then return "Ally" end
        return nil
    end
    _G.GetNumGroupMembers = function() return 1 end
    _G.IsInRaid = function() return false end
    _G.UnitIsPlayer = function() return false end
    ns.Lifecycle:SetFeatureEnabled("tooltip", "tooltip.unitInfo", true)
    _G.GameTooltip:ClearLines()
    _G.GameTooltip:SetUnit("Boss", "mouseover")
    stub.FireScript(_G.GameTooltip, "OnTooltipSetUnit")
    local unitLines = table.concat(_G.GameTooltip.lines or {}, "\n")
    check(unitLines:find("目标：", 1, true) ~= nil and unitLines:find("Tank", 1, true) ~= nil, "unit target line missing")
    check(unitLines:find("被选中：1 人", 1, true) ~= nil, "targeted-by line missing")
    ns.Lifecycle:SetFeatureEnabled("tooltip", "tooltip.unitInfo", false)
    _G.UnitExists, _G.UnitIsUnit, _G.UnitName = oldExists, oldIsUnit, oldName
    _G.GetNumGroupMembers, _G.IsInRaid, _G.UnitIsPlayer = oldGroup, oldRaid, oldPlayer
    _G.GameTooltip:ClearLines()

    local cursorFeature = module.featuresByID["tooltip.cursor"]
    _G.__cvars.showTimestamps = _G.__cvars.showTimestamps
    ns.Lifecycle:SetFeatureEnabled("tooltip", "tooltip.cursor", true)
    ns.Lifecycle:SetFeatureOption(module, cursorFeature, "anchor", "cursorRight")
    local oldCursorX, oldCursorY = _G.GetCursorPosition
    _G.GetCursorPosition = function() return 100, 100 end
    _G.GameTooltip:ClearAllPoints()
    _G.GameTooltip_SetDefaultAnchor(_G.GameTooltip, _G.UIParent)
    local point, _, _, px, py = _G.GameTooltip:GetPoint(1)
    checkEqual(point, "BOTTOMLEFT", "cursorRight anchor point")
    checkEqual(px, 118, "cursorRight x offset")
    checkEqual(py, 88, "cursorRight y offset")

    ns.Lifecycle:SetFeatureOption(module, cursorFeature, "returnOnUnitFrame", true)
    _G.GameTooltip:ClearAllPoints()
    _G.GameTooltip_SetDefaultAnchor(_G.GameTooltip, { unit = "party1" })
    checkEqual(_G.GameTooltip:GetNumPoints(), 0, "unit frame should keep default anchor")

    ns.Lifecycle:SetFeatureOption(module, cursorFeature, "hideInCombat", true)
    local oldCombat = _G.InCombatLockdown
    _G.InCombatLockdown = function() return true end
    _G.GameTooltip:Show()
    _G.GameTooltip:ClearAllPoints()
    _G.GameTooltip_SetDefaultAnchor(_G.GameTooltip, _G.UIParent)
    checkEqual(_G.GameTooltip:IsShown(), false, "tooltip should hide in combat when configured")
    _G.InCombatLockdown = oldCombat
    _G.GetCursorPosition = oldCursorX
    ns.Lifecycle:SetFeatureEnabled("tooltip", "tooltip.cursor", false)

    ns.Ledger.ClearData()
    ns.Ledger.AppendEntry({ kind = "ah_sale", amount = 10000, unitPrice = 10000, count = 1, itemID = 12345, itemName = "Test Item", t = os.time() })
    ns.Lifecycle:SetFeatureEnabled("tooltip", "tooltip.ledger", true)
    _G.GameTooltip:ClearLines()
    _G.GameTooltip:SetItem("Test Item", itemLink)
    stub.FireScript(_G.GameTooltip, "OnTooltipSetItem")
    local marketLines = table.concat(_G.GameTooltip.lines or {}, "\n")
    check(marketLines:find("最近成交", 1, true) ~= nil, "market last sold line missing")
    ns.Lifecycle:SetFeatureEnabled("tooltip", "tooltip.ledger", false)
    _G.GameTooltip:ClearLines()
    ns.Ledger.ClearData()
    local _ = oldCursorY
    stub.FlushTimers()
end)

    test("feature activate signatures receive ctx and clean up", function()
    local lifecycle = hostNS.Lifecycle
    local modules = { "nameplates", "minimap", "worldmap", "resourcebars", "actionbars", "unitframes", "cameradisplay", "uielements" }
    for _, moduleId in ipairs(modules) do
        local module = hostNS.Registry:GetModule(moduleId)
        if module and module.features then
            for _, feature in ipairs(module.features) do
                local ok = lifecycle:SetFeatureEnabled(moduleId, feature.id, true)
                check(ok == true, "enable feature failed: " .. tostring(feature.id))
                lifecycle:SetFeatureEnabled(moduleId, feature.id, false)
            end
        end
    end
    stub.FlushTimers()
end)

test("character views bind unified rows with stored records", function()
    local db = hostNS.db
    local saved = {
        characters = db.characters,
        weekly = db.weekly,
        goldLedger = db.goldLedger,
    }
    db.characters = {
        ["Moon-TestRealm"] = {
            name = "Moon",
            realm = "TestRealm",
            classFile = "DRUID",
            classToken = "DRUID",
            level = 90,
            ilvl = 610,
            gold = 123456,
            zone = "Silvermoon",
            faction = "Alliance",
            lastSeen = 1000,
            favorite = true,
        },
    }
    db.weekly = {
        ["Moon-TestRealm"] = {
            name = "Moon",
            class = "Druid",
            level = 90,
            ilvl = 610,
            gold = 123456,
            zone = "Silvermoon",
            updated = 1000,
            lastSeen = 1000,
        },
    }
    db.goldLedger = {
        entries = {
            { key = "Moon-TestRealm", name = "Moon", gold = 123456, time = 1000, source = "login" },
        },
    }
    local registry = hostNS.Registry
    for _, id in ipairs({ "overview", "matrix", "characters", "weekly", "gold" }) do
        local module = registry:GetModule(id)
        check(module and module.views and module.views[1], "module missing: " .. id)
        local view = module.views[1]
        local frame = CreateFrame("Frame", nil, _G.UIParent)
        local ctx = module._viewContext or { module = module, db = db }
        local ok, err = pcall(view.create, frame, ctx)
        check(ok, id .. " create failed: " .. tostring(err))
        if view.refresh then
            local okRefresh, errRefresh = pcall(view.refresh, frame, ctx)
            check(okRefresh, id .. " refresh failed: " .. tostring(errRefresh))
        end
    end
    db.characters = saved.characters
    db.weekly = saved.weekly
    db.goldLedger = saved.goldLedger
    stub.FlushTimers()
end)

test("class matrix page uses colored cells and overview quick actions toggle panels", function()
    local db = hostNS.db
    local saved = {
        characters = db.characters,
        weekly = db.weekly,
        goldLedger = db.goldLedger,
    }
    db.characters = {
        ["Moon-TestRealm"] = {
            name = "Moon",
            realm = "TestRealm",
            classFile = "DRUID",
            classToken = "DRUID",
            raceFile = "NightElf",
            raceName = "Night Elf",
            faction = "Alliance",
            level = 90,
            ilvl = 610,
            gold = 123456,
            zone = "Silvermoon",
            lastSeen = 1000,
        },
        ["Sun-TestRealm"] = {
            name = "Sun",
            realm = "TestRealm",
            classFile = "DRUID",
            classToken = "DRUID",
            raceFile = "NightElf",
            raceName = "Night Elf",
            faction = "Alliance",
            level = 80,
            ilvl = 500,
            gold = 1000,
            zone = "Dornogal",
            lastSeen = 900,
        },
        ["Human-TestRealm"] = {
            name = "Human",
            realm = "TestRealm",
            classFile = "MAGE",
            classToken = "MAGE",
            raceFile = "Human",
            raceName = "Human",
            faction = "Alliance",
            level = 90,
            ilvl = 620,
            gold = 500,
            zone = "Stormwind",
            lastSeen = 800,
        },
    }
    db.weekly = {}
    db.goldLedger = { entries = {} }

    local registry = hostNS.Registry
    local matrixModule = registry:GetModule("matrix")
    check(matrixModule ~= nil, "matrix module missing")
    checkEqual(matrixModule.category, "character", "matrix category")
    check(matrixModule.views and #matrixModule.views == 1, "matrix should have one view")
    local view = matrixModule.views[1]
    local frame = CreateFrame("Frame", nil, _G.UIParent)
    local ctx = matrixModule._viewContext or { module = matrixModule, db = db }
    local ok, err = pcall(view.create, frame, ctx)
    check(ok, "matrix create failed: " .. tostring(err))
    local state = view._state
    check(state ~= nil and type(state.cells) == "table", "matrix state missing")

    local nightElfDruid = state.cells.NightElf and state.cells.NightElf.DRUID
    check(nightElfDruid ~= nil, "NightElf DRUID cell missing")
    checkEqual(nightElfDruid.label:GetText(), "2", "matrix count label")
    local cellColor = nightElfDruid.background.color
    check(type(cellColor) == "table" and cellColor[4] ~= nil and cellColor[4] > 0.4,
        "occupied cell should have a strong class-color fill")
    check(cellColor[1] > 0.5 and cellColor[3] < 0.5, "occupied cell should use the class color")

    local humanMage = state.cells.Human and state.cells.Human.MAGE
    check(humanMage ~= nil, "Human MAGE cell missing")
    checkEqual(humanMage.label:GetText(), "1", "valid occupied cell count")
    local humanPaladin = state.cells.Human and state.cells.Human.PALADIN
    check(humanPaladin ~= nil, "Human PALADIN cell missing")
    checkEqual(humanPaladin.label:GetText(), "·", "valid empty cell marker")
    local emptyColor = humanPaladin.background.color
    check(type(emptyColor) == "table" and emptyColor[4] ~= nil and emptyColor[4] < 0.25,
        "valid empty cell should use a subtle class-color tint")
    local humanDruid = state.cells.Human and state.cells.Human.DRUID
    check(humanDruid ~= nil, "Human DRUID cell missing")
    checkEqual(humanDruid.label:GetText(), "", "invalid race-class combination should be blank")

    local _, _, _, x1, y1 = state.cells.Human.WARRIOR:GetPoint(1)
    local _, _, _, x2, y2 = state.cells.Dwarf.WARRIOR:GetPoint(1)
    checkEqual(x2, x1, "matrix columns should stay aligned")
    checkEqual(math.abs(y2 - y1), 24, "matrix row pitch should be expanded to 24 px")
    check(state.summary:GetText():find("3", 1, true) ~= nil, "matrix summary should include character count")

    local overview = registry:GetModule("overview")
    local overviewView = overview.views[1]
    local overviewFrame = CreateFrame("Frame", nil, _G.UIParent)
    local octx = overview._viewContext or { module = overview, db = db }
    local okOverview, errOverview = pcall(overviewView.create, overviewFrame, octx)
    check(okOverview, "overview create failed: " .. tostring(errOverview))
    local overviewState = overviewView._state
    check(overviewState ~= nil and overviewState.quickPanel ~= nil, "overview quick actions panel missing")
    check(overviewState.matrix == nil, "overview should no longer embed the class matrix")
    checkEqual(#(overviewState.quickRows or {}), 7, "overview should expose seven panel/component quick toggles")

    local function FindQuick(moduleId, featureId)
        for _, row in ipairs(overviewState.quickRows or {}) do
            if row.moduleId == moduleId and row.featureId == featureId then
                return row
            end
        end
        return nil
    end

    local statRow = FindQuick("statspanel", "statspanel.show")
    check(statRow ~= nil and statRow.checkbox ~= nil, "stats panel quick toggle missing")
    local statModule = registry:GetModule("statspanel")
    local oldStatEnabled = statModule.settings.enabled["statspanel.show"] == true
    statRow.checkbox:SetChecked(not oldStatEnabled)
    stub.FireScript(statRow.checkbox, "OnClick", "LeftButton")
    checkEqual(statModule.settings.enabled["statspanel.show"], not oldStatEnabled,
        "quick toggle should update stats panel feature")
    checkEqual(hostNS.Lifecycle:IsFeatureActive("statspanel", "statspanel.show"), not oldStatEnabled,
        "quick toggle should activate or deactivate the stats panel")
    hostNS.Lifecycle:SetFeatureEnabled("statspanel", "statspanel.show", oldStatEnabled)
    overviewView.refresh(overviewFrame, octx)
    checkEqual(statRow.checkbox:GetChecked() and true or false, oldStatEnabled,
        "overview refresh should sync quick toggle state")

    local levelRow = FindQuick("leveling", "leveling.hud")
    check(levelRow ~= nil and levelRow.checkbox ~= nil, "leveling HUD quick toggle missing")
    local levelModule = registry:GetModule("leveling")
    local oldLevelEnabled = levelModule.settings.enabled["leveling.hud"] == true
    levelRow.checkbox:SetChecked(not oldLevelEnabled)
    stub.FireScript(levelRow.checkbox, "OnClick", "LeftButton")
    checkEqual(levelModule.settings.enabled["leveling.hud"], not oldLevelEnabled,
        "quick toggle should update companion leveling HUD feature")
    hostNS.Lifecycle:SetFeatureEnabled("leveling", "leveling.hud", oldLevelEnabled)
    overviewView.refresh(overviewFrame, octx)
    checkEqual(levelRow.checkbox:GetChecked() and true or false, oldLevelEnabled,
        "quick toggle should sync companion feature state")

    db.characters = saved.characters
    db.weekly = saved.weekly
    db.goldLedger = saved.goldLedger
    stub.FlushTimers()
end)

test("business components unify character and collection rows", function()
    local UI = hostNS.UI
    local Data = UI.Data
    check(Data.ClassInfo("Warrior").token == "WARRIOR", "class name lookup should resolve WARRIOR")
    check(Data.ClassInfo("Mage").token == "MAGE", "class name lookup should resolve MAGE")

    local container = CreateFrame("Frame", nil, _G.UIParent)
    local charRow = UI:CreateCharacterRow(container, {
        width = 436,
        showLevel = false,
        showGold = false,
    })
    checkEqual(charRow:GetHeight(), UI.Style.sizes.rowHeightSingle or 32,
        "character row default height uses token")
    local collectionDefault = UI:CreateCollectionRow(container, { kind = "item", width = 400 })
    checkEqual(collectionDefault:GetHeight(), UI.Style.sizes.rowHeightSingle or 32,
        "collection row default height uses token")
    local recipeDefault = UI:CreateRecipeRow(container, { width = 456 })
    checkEqual(recipeDefault:GetHeight(), UI.Style.sizes.rowHeightSingle or 32,
        "recipe row default height uses token")
    charRow:SetCharacter({
        name = "Tester",
        class = "Warrior",
        meta = "custom meta",
        rightText = "custom right",
    })
    checkEqual(charRow.nameLabel:GetText(), "Tester", "character row name")
    checkEqual(charRow.metaLabel:GetText(), "custom meta", "character row custom meta")
    checkEqual(charRow.rightLabel:GetText(), "custom right", "character row custom right")
    check(charRow:GetCharacter().name == "Tester", "character row GetCharacter")

    local cases = {
        { kind = "item", entry = { id = 6948, name = "Hearthstone", quality = 1, count = 5 } },
        { kind = "spell", entry = { id = 133, name = "Fireball" } },
        { kind = "toy", entry = { id = 54452, name = "Toy" } },
        { kind = "mount", entry = { id = 1, name = "Mount" } },
        { kind = "pet", entry = { id = 1, name = "Pet" } },
        { kind = "transmog", entry = { id = 6948, name = "Transmog" } },
    }
    for _, case in ipairs(cases) do
        local row = UI:CreateCollectionRow(container, {
            kind = case.kind,
            width = 400,
            height = 26,
        })
        row:SetEntry(case.entry)
        checkEqual(row.nameLabel:GetText(), case.entry.name, case.kind .. " row name")
        check(type(row.iconButton) == "table", case.kind .. " row icon button missing")
    end

    local secure = UI:CreateSecureActionRow(container, { width = 200, height = 24 })
    secure:SetSpell(3561, "Teleport: Stormwind")
    checkEqual(secure:GetAttribute("type"), "spell", "secure row spell type attribute")
    checkEqual(secure:GetAttribute("spell"), "Teleport: Stormwind", "secure row spell attribute")
    local secureClicks = secure:GetRegisteredClicks()
    check(secureClicks ~= nil and secureClicks[1] == "AnyUp" and secureClicks[2] == "AnyDown",
        "secure action row registers both press and release clicks")
    secure:SetItem(6948)
    checkEqual(secure:GetAttribute("type"), "macro", "secure row item type attribute")
    checkEqual(secure:GetAttribute("macrotext"), "/use item:6948", "secure row item macro attribute")
    secure:SetToy(54452)
    checkEqual(secure:GetAttribute("macrotext"), "/use item:54452", "secure row toy macro attribute")
    secure:ClearSpell()
    checkEqual(secure:GetAttribute("type"), nil, "secure row spell cleared")
    checkEqual(secure:GetAttribute("macrotext"), nil, "secure row macro cleared")

    local mount = Data.Mount(1)
    check(type(mount) == "table" and type(mount.name) == "string" and type(mount.icon) == "string",
        "mount fallback data")
    local pet = Data.Pet(1)
    check(type(pet) == "table" and type(pet.name) == "string" and type(pet.icon) == "string",
        "pet fallback data")
    local transmog = Data.Transmog(6948)
    check(type(transmog) == "table" and type(transmog.name) == "string" and type(transmog.icon) == "string",
        "transmog fallback data")
end)

test("native GameTooltip previews for item toy mount pet spell transmog and recipe buttons", function()
    local UI = hostNS.UI
    local tooltip = _G.GameTooltip
    local container = CreateFrame("Frame", nil, _G.UIParent)

    local oldMountInfo = _G.C_MountJournal.GetMountInfoByID
    local oldPetNum = _G.C_PetJournal.GetNumPets
    local oldPetIndex = _G.C_PetJournal.GetPetInfoByIndex
    local oldPetSpecies = _G.C_PetJournal.GetPetInfoBySpeciesID
    local oldNumCollected = _G.C_PetJournal.GetNumCollectedInfo
    _G.C_MountJournal.GetMountInfoByID = function(mountID)
        if tonumber(mountID) == 424242 then
            return { name = "Test Mount", spellID = 98765, icon = 134400, isCollected = true, mountID = mountID }
        end
        return nil
    end
    _G.C_PetJournal.GetNumPets = function() return 2, 1 end
    _G.C_PetJournal.GetPetInfoByIndex = function(index)
        if index == 1 then return "BattlePet-0-TEST", 777777 end
        return "BattlePet-0-OTHER", 888888
    end
    _G.C_PetJournal.GetPetInfoBySpeciesID = function(speciesID)
        if tonumber(speciesID) == 777777 then
            return "Test Pet", 134400, 1, 12345, "Test source", "Test description", false, true, true, false, true
        end
        return "Other Pet", 134400, 1, 0, "", "", false, true, true, false, true
    end
    _G.C_PetJournal.GetNumCollectedInfo = function() return 1, 3 end

    local ok, err = xpcall(function()
        local function Hover(button, expectedMethod, expectedArg, label)
            tooltip:ClearLines()
            stub.FireScript(button, "OnEnter")
            checkEqual(tooltip._lastNativeMethod, expectedMethod, label .. " native method")
            check(tooltip._lastNativeArgs ~= nil and tooltip._lastNativeArgs[1] == expectedArg,
                label .. " native argument")
            check(tooltip:IsOwned(button), label .. " should own GameTooltip")
            check(tooltip:IsShown(), label .. " should show GameTooltip")
            check(tooltip.lines ~= nil and #tooltip.lines > 0, label .. " native lines missing")
            stub.FireScript(button, "OnLeave")
            check(not tooltip:IsShown(), label .. " should hide GameTooltip on leave")
        end

        local itemButton = UI:CreateItemButton(container, { itemID = 12345 })
        local spellButton = UI:CreateSpellButton(container, { spellID = 133 })
        local toyButton = UI:CreateToyButton(container, { itemID = 54452 })
        local mountButton = UI:CreateMountButton(container, { mountID = 424242 })
        local petButton = UI:CreatePetButton(container, { speciesID = 777777 })
        local transmogButton = UI:CreateTransmogButton(container, { itemID = 54321 })
        local recipeRow = UI:CreateRecipeRow(container, { recipeID = 45678, name = "Test Recipe" })

        Hover(itemButton, "SetItemByID", 12345, "item button")
        Hover(spellButton, "SetSpellByID", 133, "spell button")
        Hover(toyButton, "SetToyByItemID", 54452, "toy button")
        Hover(mountButton, "SetMountBySpellID", 98765, "mount button")
        Hover(petButton, "SetCompanionPet", "BattlePet-0-TEST", "pet button")
        Hover(transmogButton, "SetItemByID", 54321, "transmog button")
        Hover(recipeRow, "SetRecipeResultItem", 45678, "recipe row")

        local rows = {
            { kind = "item", entry = { id = 12345, name = "Item" }, method = "SetItemByID", arg = 12345 },
            { kind = "spell", entry = { id = 133, name = "Spell" }, method = "SetSpellByID", arg = 133 },
            { kind = "toy", entry = { id = 54452, name = "Toy" }, method = "SetToyByItemID", arg = 54452 },
            { kind = "mount", entry = { id = 424242, name = "Mount" }, method = "SetMountBySpellID", arg = 98765 },
            { kind = "pet", entry = { id = 777777, name = "Pet" }, method = "SetCompanionPet", arg = "BattlePet-0-TEST" },
            { kind = "transmog", entry = { id = 54321, name = "Transmog" }, method = "SetItemByID", arg = 54321 },
        }
        for _, case in ipairs(rows) do
            local row = UI:CreateCollectionRow(container, { kind = case.kind, width = 400, height = 26 })
            row:SetEntry(case.entry)
            Hover(row.iconButton, case.method, case.arg, case.kind .. " collection row")
        end

        local reused = UI:CreateCollectionRow(container, { kind = "item", width = 400, height = 26 })
        reused:SetEntry({ id = 12345, name = "First" })
        check(reused.iconButton._nativeTooltip ~= nil, "row initial native preview missing")
        reused:SetEntry({ name = "No ID" })
        check(reused.iconButton._nativeTooltip == nil, "row stale native preview not cleared")
        tooltip:ClearLines()
        stub.FireScript(reused.iconButton, "OnEnter")
        checkEqual(tooltip._lastNativeMethod, nil, "stale row native preview must not dispatch")
        stub.FireScript(reused.iconButton, "OnLeave")

        local oldSetToy = tooltip.SetToyByItemID
        local oldSetItem = tooltip.SetItemByID
        local oldSetHyperlink = tooltip.SetHyperlink
        tooltip.SetToyByItemID = false
        local fallbackToy = UI:CreateToyButton(container, { itemID = 54452 })
        tooltip:ClearLines()
        stub.FireScript(fallbackToy, "OnEnter")
        checkEqual(tooltip._lastNativeMethod, "SetItemByID", "toy fallback should use native item tooltip")
        check(tooltip._lastNativeArgs ~= nil and tooltip._lastNativeArgs[1] == 54452, "toy fallback item id")
        stub.FireScript(fallbackToy, "OnLeave")
        tooltip.SetToyByItemID = oldSetToy

        tooltip:ClearLines()
        stub.FireScript(itemButton, "OnEnter")
        stub.FireScript(spellButton, "OnEnter")
        check(tooltip:IsOwned(spellButton), "newer button should own GameTooltip")
        stub.FireScript(itemButton, "OnLeave")
        check(tooltip:IsShown() and tooltip:IsOwned(spellButton),
            "stale leave must not hide another owner's tooltip")
        stub.FireScript(spellButton, "OnLeave")
        check(not tooltip:IsShown(), "latest owner leave should hide tooltip")

        local customButton = UI:CreateItemButton(container, {
            itemID = 12345,
            tooltip = "Custom override",
        })
        tooltip:ClearLines()
        stub.FireScript(customButton, "OnEnter")
        stub.FlushTimers()
        checkEqual(tooltip._lastNativeMethod, nil, "custom tooltip override should not use native dispatch")
        local panel = UI.tooltipPanel
        check(panel ~= nil and panel:IsShown() and panel.content.title:GetText() == "Custom override",
            "custom tooltip override should show structured tooltip")
        stub.FireScript(customButton, "OnLeave")
        check(not panel:IsShown(), "custom tooltip should hide on leave")

        tooltip.SetItemByID = false
        tooltip.SetHyperlink = false
        local fallbackButton = UI:CreateItemButton(container, { itemID = 12345 })
        tooltip:ClearLines()
        stub.FireScript(fallbackButton, "OnEnter")
        checkEqual(tooltip._lastNativeMethod, "SetText", "item text fallback should use native GameTooltip")
        check(tooltip.text ~= nil and tooltip.text ~= "", "item text fallback title missing")
        stub.FireScript(fallbackButton, "OnLeave")
        tooltip.SetItemByID = oldSetItem
        tooltip.SetHyperlink = oldSetHyperlink
    end, debug.traceback)

    _G.C_MountJournal.GetMountInfoByID = oldMountInfo
    _G.C_PetJournal.GetNumPets = oldPetNum
    _G.C_PetJournal.GetPetInfoByIndex = oldPetIndex
    _G.C_PetJournal.GetPetInfoBySpeciesID = oldPetSpecies
    _G.C_PetJournal.GetNumCollectedInfo = oldNumCollected
    if not ok then
        error(err, 0)
    end
end)

test("character preview panel follows character frame with gear enchant and socket details", function()
    local ns = hostNS
    local lifecycle = ns.Lifecycle
    local registry = ns.Registry
    local UI = ns.UI
    local module = registry:GetModule("gearlv")
    check(module ~= nil, "gearlv module missing")
    local feature = module.featuresByID["gearlv.panel"]
    check(feature ~= nil, "gearlv.panel feature missing")
    checkEqual(feature.name, "角色预览面板", "gear preview feature name")
    local optionDefaults = { showItemLevel = true, showStatusIcons = true, showOwnComparison = false }
    for key, expected in pairs(optionDefaults) do
        local found
        for _, option in ipairs(feature.options or {}) do
            if option.key == key then found = option break end
        end
        check(found ~= nil, "gear preview option missing: " .. key)
        checkEqual(found.default, expected, "gear preview option default: " .. key)
    end

    local oldGlobals = {}
    local frameNames = { "CharacterFrame", "PaperDollFrame", "InspectFrame", "InspectPaperDollFrame" }
    for _, name in ipairs(frameNames) do
        oldGlobals[name] = _G[name]
        _G[name] = CreateFrame("Frame", name, _G.UIParent)
    end
    local characterFrame = _G.CharacterFrame
    local paperDoll = _G.PaperDollFrame
    paperDoll:SetParent(characterFrame)
    characterFrame:SetSize(360, 440)
    paperDoll:SetSize(340, 420)
    characterFrame:Show()
    paperDoll:Show()
    _G.InspectFrame:Hide()
    _G.InspectPaperDollFrame:Hide()

    local oldGetInventoryItemLink = _G.GetInventoryItemLink
    local oldGetItemInfo = _G.C_Item.GetItemInfo
    local oldGetNumSockets = _G.C_Item.GetItemNumSockets
    local oldGetGemID = _G.C_Item.GetItemGemID
    local oldGetDetailed = _G.C_Item.GetDetailedItemLevelInfo
    local oldGetQualityColor = _G.C_Item.GetItemQualityColor
    local oldUnitName, oldUnitClass, oldUnitLevel, oldUnitExists = _G.UnitName, _G.UnitClass, _G.UnitLevel, _G.UnitExists
    local headLink = "|cffa335ee|Hitem:1001:2679:::::::80:::::::|h[Test Helm]|h|r"
    local chestLink = "|cffa335ee|Hitem:1002::::::::80:::::::|h[Test Chest]|h|r"
    local links = { [1] = headLink, [5] = chestLink }
    local itemData = {
        ["1001"] = { name = "Test Helm", link = headLink, quality = 4, level = 610 },
        ["1002"] = { name = "Test Chest", link = chestLink, quality = 3, level = 580 },
    }
    _G.GetInventoryItemLink = function(unit, slot)
        if unit == "player" or unit == "target" then
            return links[slot]
        end
        return nil
    end
    _G.C_Item.GetItemInfo = function(item)
        local id = type(item) == "string" and item:match("item:(%d+)") or tostring(item)
        local data = itemData[id]
        if data then
            return data.name, data.link, data.quality, data.level
        end
        return "Test Item", item, 1, 500
    end
    _G.C_Item.GetItemNumSockets = function(itemInfo)
        if type(itemInfo) == "string" and itemInfo:find("1001", 1, true) then
            return 2
        end
        if type(itemInfo) == "string" and itemInfo:find("1002", 1, true) then
            return 1
        end
        return 0
    end
    _G.C_Item.GetItemGemID = function(itemInfo, index)
        if type(itemInfo) == "string" and itemInfo:find("1001", 1, true) and index == 1 then
            return 12345
        end
        return 0
    end
    _G.C_Item.GetDetailedItemLevelInfo = function(link)
        local id = type(link) == "string" and link:match("item:(%d+)") or nil
        return itemData[id] and itemData[id].level or nil
    end
    _G.C_Item.GetItemQualityColor = function(quality)
        if quality == 4 then return 0.72, 0.38, 0.95, 1 end
        if quality == 3 then return 0.25, 0.55, 0.95, 1 end
        return 1, 1, 1, 1
    end
    _G.UnitName = function(unit)
        if unit == "target" then return "Ally" end
        return oldUnitName(unit)
    end
    _G.UnitClass = function(unit)
        if unit == "target" then return "战士", "WARRIOR", 1 end
        return oldUnitClass(unit)
    end
    _G.UnitLevel = function(unit)
        if unit == "target" then return 80 end
        return oldUnitLevel(unit)
    end
    _G.UnitExists = function(unit)
        if unit == "target" then return true end
        return oldUnitExists(unit)
    end

    local wasEnabled = module.settings.enabled["gearlv.panel"] == true
    lifecycle:SetFeatureEnabled("gearlv", "gearlv.panel", false)
    local ok, err = lifecycle:SetFeatureEnabled("gearlv", "gearlv.panel", true)
    check(ok == true, "enable gear preview panel failed: " .. tostring(err))
    local panel = _G.WarbandMateGearPreviewPanel
    check(panel ~= nil and panel:IsShown(), "gear preview panel should be shown beside character frame")
    local point, relativeTo, relativePoint, offsetX, offsetY = panel:GetPoint(1)
    checkEqual(point, "TOPLEFT", "gear preview panel point")
    check(relativeTo == paperDoll, "gear preview panel should anchor to PaperDollFrame")
    checkEqual(relativePoint, "TOPRIGHT", "gear preview panel relative point")
    checkEqual(offsetX, 0, "gear preview panel x offset")
    checkEqual(offsetY, 0, "gear preview panel y offset")
    checkEqual(panel:GetHeight(), 420, "gear preview panel should match paper doll height")
    check(panel:GetWidth() >= 200 and panel:GetWidth() <= 520, "gear preview panel width bounded")
    checkEqual(panel.titleText:GetText(), "Testchar", "gear preview header name")
    local previewSubtitle = panel.subtitleText:GetText()
    check(previewSubtitle ~= "" and previewSubtitle:find("80", 1, true) == nil,
        "gear preview subtitle should omit the duplicated level")
    check(previewSubtitle:find("·", 1, true) == nil, "gear preview subtitle should not use level dot")
    checkEqual(panel.levelText:GetText(), "80", "gear preview avatar level number")
    check(panel.levelBadge ~= nil and panel.levelBadge:IsShown(), "gear preview avatar level badge missing")
    check(panel.levelText:GetParent() == panel.levelBadge, "level number should display directly on avatar badge")
    check(panel.itemLevelText ~= nil and panel.itemLevelText:IsShown(), "gear preview header item level missing")
    checkEqual(panel.itemLevelText:GetText(), "625.0", "gear preview header item level should show the number only")
    local itemLevelPoint, _, itemLevelRelativePoint = panel.itemLevelText:GetPoint(1)
    checkEqual(itemLevelPoint, "TOPRIGHT", "header item level anchor point")
    checkEqual(itemLevelRelativePoint, "TOPRIGHT", "header item level relative point")
    check(panel.portrait ~= nil and panel.portrait.texture ~= nil
        and panel.portrait.ring ~= nil and panel.portrait.bg ~= nil, "circular portrait parts missing")
    check(panel.portrait.circular == true, "gear preview portrait should use circular mask")
    check(panel.portrait.texture.maskTextures ~= nil and #panel.portrait.texture.maskTextures > 0,
        "portrait texture circular mask missing")
    check(panel.portrait.ring.maskTextures ~= nil and #panel.portrait.ring.maskTextures > 0,
        "portrait ring circular mask missing")
    checkEqual(#panel.rows, 16, "gear preview should pool sixteen slot rows")

    local expectedSlotLabels = {
        "头部", "颈部", "肩部", "背部", "胸部", "腰部", "腿部", "脚部",
        "腕部", "手部", "手指", "手指", "饰品", "饰品", "主手", "副手",
    }
    for index, expectedLabel in ipairs(expectedSlotLabels) do
        local label = panel.rows[index].slotText
        checkEqual(label:GetText(), expectedLabel, "gear preview slot label " .. index)
        checkEqual(label:GetJustifyH(), "CENTER", "gear preview slot label centered " .. index)
        checkEqual(label:GetWidth(), panel.rows[index].labelBg:GetWidth(),
            "gear preview slot label fills badge " .. index)
    end

    local headRow = panel.rows[1]
    checkEqual(headRow.slotText:GetText(), "头部", "head slot label")
    checkEqual(headRow.itemText:GetText(), "Test Helm", "head item name")
    checkEqual(headRow.levelText:GetText(), "610", "head rounded item level")
    local headLevelR, headLevelG, headLevelB = headRow.levelText:GetTextColor()
    check(math.abs(headLevelR - 0.72) < 0.001 and math.abs(headLevelG - 0.38) < 0.001
        and math.abs(headLevelB - 0.95) < 0.001,
        "gear preview row item level should use item quality color")
    local levelPoint, _, _, levelX = headRow.levelText:GetPoint(1)
    local itemPoint, _, _, itemX = headRow.itemText:GetPoint(1)
    checkEqual(levelPoint, "LEFT", "head item level anchor point")
    checkEqual(itemPoint, "LEFT", "head item name anchor point")
    checkEqual(itemX - levelX - 30, 8, "gear item name spacing after item level")
    local headR, headG, headB = headRow.itemText:GetTextColor()
    check(math.abs(headR - 0.72) < 0.001 and math.abs(headG - 0.38) < 0.001 and math.abs(headB - 0.95) < 0.001,
        "head item name should use quality color")
    local headStatuses = {}
    for _, button in ipairs(headRow.statusButtons or {}) do
        if button:IsShown() then
            headStatuses[#headStatuses + 1] = button
        end
    end
    checkEqual(#headStatuses, 3, "head should show enchant plus two gem sockets")
    checkEqual(headStatuses[1].statusKind, "enchant", "head enchant status kind")
    checkEqual(headStatuses[1].active, true, "head enchant active")
    checkEqual(headStatuses[1]._status.tooltip, "已附魔", "head enchant tooltip")
    checkEqual(headStatuses[2].statusKind, "gem", "head first gem kind")
    checkEqual(headStatuses[2].active, true, "head first gem socketed")
    checkEqual(headStatuses[3].statusKind, "gem", "head second gem kind")
    checkEqual(headStatuses[3].active, false, "head second gem empty")
    checkEqual(headStatuses[3]._status.tooltip, "空插槽", "empty socket tooltip")

    local chestRow = panel.rows[5]
    checkEqual(chestRow.slotText:GetText(), "胸部", "chest slot label")
    checkEqual(chestRow.itemText:GetText(), "Test Chest", "chest item name")
    checkEqual(chestRow.levelText:GetText(), "580", "chest rounded item level")
    local chestR, chestG, chestB = chestRow.itemText:GetTextColor()
    check(math.abs(chestR - 0.25) < 0.001 and math.abs(chestG - 0.55) < 0.001 and math.abs(chestB - 0.95) < 0.001,
        "chest item name should use rare quality color")
    local chestStatuses = {}
    for _, button in ipairs(chestRow.statusButtons or {}) do
        if button:IsShown() then
            chestStatuses[#chestStatuses + 1] = button
        end
    end
    checkEqual(#chestStatuses, 2, "chest should show enchant plus one socket")
    checkEqual(chestStatuses[1].active, false, "chest enchant missing")
    checkEqual(chestStatuses[1]._status.tooltip, "未附魔", "missing enchant tooltip")
    checkEqual(chestStatuses[2].active, false, "chest socket empty")

    local neckRow = panel.rows[2]
    checkEqual(neckRow.slotText:GetText(), "颈部", "empty slot label still visible")
    checkEqual(neckRow.itemText:GetText(), "", "empty slot item name blank")
    check(neckRow:GetAlpha() < 1, "empty slot row should be dimmed")
    checkEqual(headRow.itemLink, headLink, "row should retain item link")

    local tooltip = _G.GameTooltip
    local oldSetOwner, oldSetInventoryItem = tooltip.SetOwner, tooltip.SetInventoryItem
    local oldIsOwned, oldHide = tooltip.IsOwned, tooltip.Hide
    local tooltipOwner, tooltipUnit, tooltipSlot, tooltipHidden = nil, nil, nil, false
    tooltip.SetOwner = function(self, owner)
        tooltipOwner = owner
        return self
    end
    tooltip.SetInventoryItem = function(self, unit, slotID)
        tooltipUnit, tooltipSlot = unit, slotID
        return true
    end
    tooltip.IsOwned = function(self, owner)
        return owner == tooltipOwner
    end
    tooltip.Hide = function(self)
        tooltipHidden = true
    end
    stub.FireScript(headRow, "OnEnter")
    check(tooltipOwner == headRow, "hovering equipped row should own GameTooltip")
    checkEqual(tooltipUnit, "player", "hover tooltip unit")
    checkEqual(tooltipSlot, 1, "hover tooltip slot")
    stub.FireScript(headRow, "OnLeave")
    checkEqual(tooltipHidden, true, "leaving row should hide owned tooltip")
    tooltip.SetOwner, tooltip.SetInventoryItem = oldSetOwner, oldSetInventoryItem
    tooltip.IsOwned, tooltip.Hide = oldIsOwned, oldHide

    lifecycle:SetFeatureOption(module, feature, "showStatusIcons", false)
    local hiddenStatuses = 0
    for _, button in ipairs(headRow.statusButtons or {}) do
        if button:IsShown() then hiddenStatuses = hiddenStatuses + 1 end
    end
    checkEqual(hiddenStatuses, 0, "status option off should hide enchant and socket icons")
    lifecycle:SetFeatureOption(module, feature, "showStatusIcons", true)
    lifecycle:SetFeatureOption(module, feature, "showItemLevel", false)
    checkEqual(headRow.levelText:GetText(), "", "item level option off should hide row item level")
    checkEqual(panel.itemLevelText:GetText(), "", "item level option off should hide header average")
    check(not panel.itemLevelText:IsShown(), "item level option off should hide header item level")
    checkEqual(panel.levelText:GetText(), "80", "item level option off should keep avatar level")
    check(panel.levelBadge:IsShown(), "item level option off should keep avatar level badge")
    lifecycle:SetFeatureOption(module, feature, "showItemLevel", true)
    checkEqual(headRow.levelText:GetText(), "610", "item level option restores row item level")
    check(panel.itemLevelText:IsShown(), "item level option restores header item level")
    checkEqual(panel.itemLevelText:GetText(), "625.0",
        "item level option restores numeric header average")

    _G.InspectFrame.unit = "target"
    _G.InspectFrame:Show()
    _G.InspectPaperDollFrame:Show()
    stub.FireScript(_G.InspectPaperDollFrame, "OnShow")
    local inspectPoint, inspectRelative = panel:GetPoint(1)
    checkEqual(inspectPoint, "TOPLEFT", "inspect anchor point")
    check(inspectRelative == _G.InspectPaperDollFrame, "panel should follow InspectPaperDollFrame when inspecting")
    checkEqual(panel.titleText:GetText(), "Ally", "inspect header name")
    lifecycle:SetFeatureOption(module, feature, "showOwnComparison", true)
    check(headRow.compareText:IsShown(), "inspect compare should show own item level")
    check(headRow.compareText:GetText():find("610", 1, true) ~= nil, "inspect compare text includes own item level")
    lifecycle:SetFeatureOption(module, feature, "showOwnComparison", false)

    _G.InspectPaperDollFrame:Hide()
    _G.InspectFrame:Hide()
    stub.FireScript(_G.InspectFrame, "OnHide")
    local backPoint, backRelative = panel:GetPoint(1)
    checkEqual(backPoint, "TOPLEFT", "returned player anchor point")
    check(backRelative == paperDoll, "panel should return to PaperDollFrame after inspect closes")
    checkEqual(panel.titleText:GetText(), "Testchar", "returned player header name")

    paperDoll:Hide()
    characterFrame:Hide()
    stub.FireScript(characterFrame, "OnHide")
    check(panel:IsShown() == false, "panel should hide when character frame closes")
    characterFrame:Show()
    paperDoll:Show()
    stub.FireScript(paperDoll, "OnShow")
    check(panel:IsShown() == true, "panel should reappear when character frame opens")

    lifecycle:SetFeatureEnabled("gearlv", "gearlv.panel", wasEnabled)
    for _, name in ipairs(frameNames) do
        _G[name] = oldGlobals[name]
    end
    _G.GetInventoryItemLink = oldGetInventoryItemLink
    _G.C_Item.GetItemInfo = oldGetItemInfo
    _G.C_Item.GetItemNumSockets = oldGetNumSockets
    _G.C_Item.GetItemGemID = oldGetGemID
    _G.C_Item.GetDetailedItemLevelInfo = oldGetDetailed
    _G.C_Item.GetItemQualityColor = oldGetQualityColor
    _G.UnitName, _G.UnitClass, _G.UnitLevel, _G.UnitExists = oldUnitName, oldUnitClass, oldUnitLevel, oldUnitExists
    stub.FlushTimers()
end)

test("item level badges cover character slots, native item buttons and host item buttons", function()
    local ns = hostNS
    local UI = ns.UI
    local ItemLevel = UI.ItemLevel
    check(ItemLevel ~= nil, "UI.ItemLevel helper missing")
    local module = ns.Registry:GetModule("gearlv")
    local itemFeature = module and module.featuresByID["gearlv.itemOverlay"]
    local slotFeature = module and module.featuresByID["gearlv.slotOverlay"]
    check(itemFeature ~= nil, "gearlv.itemOverlay feature missing")
    check(slotFeature ~= nil, "gearlv.slotOverlay feature missing")
    local function FindOption(feature, key)
        for _, option in ipairs(feature.options or {}) do
            if option.key == key then
                return option
            end
        end
        return nil
    end
    local itemPosition = FindOption(itemFeature, "position")
    check(itemPosition ~= nil and itemPosition.type == "select", "item overlay position select missing")
    checkEqual(itemPosition.default, "topCenter", "item overlay default position")
    local positionChoices = {}
    for _, choice in ipairs(itemPosition.choices or {}) do
        positionChoices[choice.value] = choice.label
    end
    check(positionChoices.topLeft ~= nil and positionChoices.topCenter ~= nil
        and positionChoices.topRight ~= nil, "item overlay top position choices missing")
    checkEqual(#(itemPosition.choices or {}), 3, "output item overlay should offer only three top positions")
    local slotPosition = FindOption(slotFeature, "position")
    check(slotPosition ~= nil and slotPosition.type == "select", "slot overlay position select missing")
    checkEqual(slotPosition.default, "topCenter", "slot overlay default position")
    for _, feature in ipairs({ itemFeature, slotFeature }) do
        local fontSizeOption = FindOption(feature, "fontSize")
        check(fontSizeOption ~= nil and fontSizeOption.type == "slider",
            "item level badge fontSize slider missing: " .. feature.id)
        checkEqual(fontSizeOption.default, 13, "badge fontSize default: " .. feature.id)
        checkEqual(fontSizeOption.min, 8, "badge fontSize min: " .. feature.id)
        checkEqual(fontSizeOption.max, 20, "badge fontSize max: " .. feature.id)
        checkEqual(fontSizeOption.step, 1, "badge fontSize step: " .. feature.id)
    end
    for _, key in ipairs({ "showBags", "showBank", "showMerchant", "showAuction", "showOther", "showFlyout" }) do
        local option = FindOption(itemFeature, key)
        check(option ~= nil and option.default == true, "item overlay category option missing: " .. key)
    end

    local savedGlobals = {}
    local function SaveGlobal(key)
        savedGlobals[key] = rawget(_G, key)
    end
    for _, key in ipairs({
        "C_Item", "ContainerFrame1", "ContainerFrame1Item1", "ContainerFrame1Item2",
        "CharacterHeadSlot", "SetItemButtonQuality", "GetInventoryItemLink", "ItemLocation",
    }) do
        SaveGlobal(key)
    end
    local savedFields = {}
    local function SaveField(tbl, key)
        savedFields[tbl] = savedFields[tbl] or {}
        savedFields[tbl][key] = rawget(tbl, key)
    end
    for _, key in ipairs({
        "GetItemInfo", "GetItemInfoInstant", "GetDetailedItemLevelInfo", "IsEquippableItem",
        "IsCosmeticItem", "IsDecorItem", "GetItemUpgradeInfo", "GetItemLink",
        "GetItemQualityColor", "GetItemQuality",
    }) do
        SaveField(_G.C_Item, key)
    end

    local wasItemEnabled = module.settings.enabled["gearlv.itemOverlay"] == true
    local wasSlotEnabled = module.settings.enabled["gearlv.slotOverlay"] == true
    local oldItemOptions = {}
    for _, key in ipairs({ "position", "showBags", "fontSize" }) do
        oldItemOptions[key] = module.settings.options["gearlv.itemOverlay"]
            and module.settings.options["gearlv.itemOverlay"][key]
    end
    local oldSlotPosition = module.settings.options["gearlv.slotOverlay"]
        and module.settings.options["gearlv.slotOverlay"].position
    local oldSlotFontSize = module.settings.options["gearlv.slotOverlay"]
        and module.settings.options["gearlv.slotOverlay"].fontSize
    local lifecycle = ns.Lifecycle

    local links = {
        ["1001"] = "|cffa335ee|Hitem:1001::::::::80:::::::|h[Test Helm]|h|r",
        ["2002"] = "|cffffffff|Hitem:2002::::::::80:::::::|h[Cloth Scrap]|h|r",
    }
    local function ItemID(value)
        if type(value) == "number" then
            return value
        end
        if type(value) == "string" then
            return tonumber(value:match("item:(%d+)")) or tonumber(value)
        end
        return nil
    end

    local ok, err = xpcall(function()
        _G.C_Item.GetItemInfo = function(item)
            local id = ItemID(item)
            if id == 1001 then
                return "Test Helm", links["1001"], 4, 610, 80, "Armor", "Cloth", 1,
                    "INVTYPE_CHEST", 134400, 0, 4, 0
            elseif id == 2002 then
                return "Cloth Scrap", links["2002"], 1, 1, 1, "Misc", "Misc", 20,
                    "", 134400, 1, 15, 0
            end
            return nil
        end
        _G.C_Item.GetItemInfoInstant = function(item)
            local id = ItemID(item)
            if id == 1001 then
                return 1001, "Armor", "Cloth", "INVTYPE_CHEST", 134400, 4, 0
            elseif id == 2002 then
                return 2002, "Misc", "Misc", "", 134400, 15, 0
            end
            return nil
        end
        _G.C_Item.IsEquippableItem = function(item)
            return ItemID(item) == 1001
        end
        _G.C_Item.IsCosmeticItem = function() return false end
        _G.C_Item.IsDecorItem = function() return false end
        _G.C_Item.GetDetailedItemLevelInfo = function(item)
            return ItemID(item) == 1001 and 610.4 or nil
        end
        _G.C_Item.GetItemUpgradeInfo = function(item)
            if ItemID(item) == 1001 then
                return { upgradeTrackName = "Myth" }
            end
            return nil
        end
        _G.C_Item.GetItemLink = function(location)
            if type(location) == "table" and location.bagID == 0 and location.slot == 1 then
                return links["1001"]
            end
            return nil
        end
        _G.C_Item.GetItemQualityColor = function(quality)
            if quality == 3 then return 0.25, 0.55, 0.95, 1 end
            if quality == 4 then return 0.72, 0.38, 0.95, 1 end
            return 1, 1, 1, 1
        end
        _G.C_Item.GetItemQuality = function(item)
            return ItemID(item) == 1001 and 4 or 1
        end
        _G.SetItemButtonQuality = function() end

        local container = CreateFrame("Frame", "ContainerFrame1", _G.UIParent)
        container.bagID = 0
        container:Show()
        local function MakeNativeButton(name, itemID)
            local button = CreateFrame("Button", name, container)
            button:SetSize(36, 36)
            button.GetObjectType = function() return "ItemButton" end
            button.GetItemID = function() return itemID end
            button:Show()
            return button
        end
        local nativeButton = MakeNativeButton("ContainerFrame1Item1", 1001)
        local nonEquipButton = MakeNativeButton("ContainerFrame1Item2", 2002)
        container.itemButtons = { nativeButton, nonEquipButton }
        _G.ContainerFrame1 = container

        local slotButton = CreateFrame("Button", "CharacterHeadSlot", _G.UIParent)
        slotButton:SetSize(36, 36)
        slotButton.GetObjectType = function() return "Button" end
        slotButton.GetID = function() return 1 end
        _G.CharacterHeadSlot = slotButton
        _G.GetInventoryItemLink = function(unit, slot)
            if slot == 1 then
                return links["1001"]
            end
            return nil
        end

        local customButton = UI:CreateItemButton(container, { size = 20, itemID = 1001 })
        local customNonEquip = UI:CreateItemButton(container, { size = 20, itemID = 2002 })

        check(lifecycle:SetFeatureEnabled("gearlv", "gearlv.itemOverlay", true) == true,
            "enable item level overlay failed")
        _G.SetItemButtonQuality(nativeButton, 4, 1001)
        stub.FlushTimers()
        stub.FireEvent("ITEM_DATA_LOAD_RESULT", 1001, true)
        stub.FlushTimers()
        stub.FireEvent("BAG_UPDATE_DELAYED")
        stub.FlushTimers()
        local label = ItemLevel.GetNativeLabel(nativeButton)
        check(label ~= nil, "native item badge missing")
        check(label:IsShown(), "native item badge should be visible")
        checkEqual(label:GetText(), "610", "native item badge text")
        local point, _, _, x, y = label:GetPoint(1)
        checkEqual(point, "TOP", "native item badge default point")
        checkEqual(x, 0, "native item badge default x")
        checkEqual(y, -3, "native item badge default top inset")
        local _, fontSize, flags = label:GetFont()
        checkEqual(fontSize, 13, "native item badge default font size")
        checkEqual(flags, "OUTLINE", "native item badge outline")
        local r, g, b = label:GetTextColor()
        check(math.abs(r - 0.72) < 0.001 and math.abs(g - 0.38) < 0.001
            and math.abs(b - 0.95) < 0.001, "native item badge should use item quality color")
        check(ItemLevel.GetNativeLabel(nonEquipButton) == nil, "non-equippable item must not show item level")

        local customLabel = ItemLevel.GetCustomLabel(customButton)
        check(customLabel ~= nil and customLabel:IsShown(), "host item button badge missing")
        checkEqual(customLabel:GetText(), "610", "host item button badge text")
        local _, compactSize = customLabel:GetFont()
        checkEqual(compactSize, 11, "compact host item badge default font size")
        check(ItemLevel.GetCustomLabel(customNonEquip) == nil,
            "non-equippable host item must not show item level")

        check(lifecycle:SetFeatureOption(module, itemFeature, "fontSize", 16) == true,
            "item badge font size update failed")
        label = ItemLevel.GetNativeLabel(nativeButton)
        local _, resizedNativeSize = label:GetFont()
        checkEqual(resizedNativeSize, 16, "native item badge font size follows option")
        customLabel = ItemLevel.GetCustomLabel(customButton)
        local _, resizedCompactSize = customLabel:GetFont()
        checkEqual(resizedCompactSize, 14, "compact host badge font size scales with option")
        check(lifecycle:SetFeatureOption(module, itemFeature, "fontSize", 13) == true,
            "item badge font size restore failed")
        check(lifecycle:SetFeatureOption(module, itemFeature, "fontSize", 8) == true,
            "item badge low font size update failed")
        customLabel = ItemLevel.GetCustomLabel(customButton)
        local _, lowCompactSize = customLabel:GetFont()
        checkEqual(lowCompactSize, 6,
            "compact host badge should still scale below the base option at low font sizes")
        check(lifecycle:SetFeatureOption(module, itemFeature, "fontSize", 13) == true,
            "item badge low font size restore failed")
        customButton:SetSize(16, 16)
        ItemLevel.RefreshCustomButtons()
        customLabel = ItemLevel.GetCustomLabel(customButton)
        local _, tinyRecalculated = customLabel:GetFont()
        checkEqual(tinyRecalculated, 10,
            "compact/tiny badge tier should recalculate when host button width changes")
        customButton:SetSize(20, 20)
        ItemLevel.RefreshCustomButtons()
        customLabel = ItemLevel.GetCustomLabel(customButton)
        local _, compactRestored = customLabel:GetFont()
        checkEqual(compactRestored, 11,
            "compact host badge should restore when button width returns")

        check(lifecycle:SetFeatureOption(module, itemFeature, "position", "topRight") == true,
            "item overlay position update failed")
        label = ItemLevel.GetNativeLabel(nativeButton)
        local rightPoint, _, _, rightX, rightY = label:GetPoint(1)
        checkEqual(rightPoint, "TOPRIGHT", "native item badge top-right point")
        checkEqual(rightX, -3, "native item badge top-right x")
        checkEqual(rightY, -3, "native item badge top-right y")
        customLabel = ItemLevel.GetCustomLabel(customButton)
        local customRightPoint, _, _, customRightX, customRightY = customLabel:GetPoint(1)
        checkEqual(customRightPoint, "TOPRIGHT", "host item badge top-right point")
        checkEqual(customRightX, -1, "compact host badge top-right x")
        checkEqual(customRightY, -2, "compact host badge top-right y")

        check(lifecycle:SetFeatureOption(module, itemFeature, "position", "topLeft") == true,
            "item overlay top-left update failed")
        label = ItemLevel.GetNativeLabel(nativeButton)
        local leftPoint, _, _, leftX, leftY = label:GetPoint(1)
        checkEqual(leftPoint, "TOPLEFT", "native item badge top-left point")
        checkEqual(leftX, 3, "native item badge top-left x")
        checkEqual(leftY, -3, "native item badge top-left y")

        check(lifecycle:SetFeatureOption(module, itemFeature, "showBags", false) == true,
            "item overlay category toggle failed")
        label = ItemLevel.GetNativeLabel(nativeButton)
        check(not label:IsShown(), "bag item badge should hide when bags are disabled")
        check(lifecycle:SetFeatureOption(module, itemFeature, "showBags", true) == true,
            "item overlay category restore failed")
        label = ItemLevel.GetNativeLabel(nativeButton)
        check(label:IsShown(), "bag item badge should return when bags are enabled")

        _G.C_Item.GetItemUpgradeInfo = function() return nil end
        local qr, qg, qb = ItemLevel.GetColor(links["1001"], 200, 4)
        check(math.abs(qr - 0.72) < 0.001 and math.abs(qg - 0.38) < 0.001
            and math.abs(qb - 0.95) < 0.001, "item level color should use quality color")
        local staleR, staleG, staleB = ItemLevel.GetColor(links["1001"], 200, 2)
        check(math.abs(staleR - 0.72) < 0.001 and math.abs(staleG - 0.38) < 0.001
            and math.abs(staleB - 0.95) < 0.001,
            "item link quality should override stale fallback quality")
        _G.C_Item.GetItemUpgradeInfo = function(item)
            if ItemID(item) == 1001 then
                return { upgradeTrackName = "Myth" }
            elseif ItemID(item) == 3003 then
                return { upgradeTrackName = "Adventurer" }
            end
            return nil
        end
        local blueR, blueG, blueB = ItemLevel.GetColor("item:3003", 330, 3)
        check(math.abs(blueR - 0.25) < 0.001 and math.abs(blueG - 0.55) < 0.001
            and math.abs(blueB - 0.95) < 0.001,
            "blue rare item with green Adventurer track must keep blue badge color")

        check(lifecycle:SetFeatureEnabled("gearlv", "gearlv.slotOverlay", true) == true,
            "enable slot overlay failed")
        local function FindSlotLabel()
            for _, region in ipairs(slotButton.regions or {}) do
                if region._type == "FontString" and region:GetText() == "610" then
                    return region
                end
            end
            return nil
        end
        local slotLabel = FindSlotLabel()
        check(slotLabel ~= nil and slotLabel:IsShown(), "character slot item level badge missing")
        local _, slotFontSize, slotFlags = slotLabel:GetFont()
        checkEqual(slotFontSize, 13, "character slot badge default font size")
        checkEqual(slotFlags, "OUTLINE", "character slot badge outline")
        local slotPoint, _, _, slotX, slotY = slotLabel:GetPoint(1)
        checkEqual(slotPoint, "TOP", "character slot badge default point")
        checkEqual(slotX, 0, "character slot badge default x")
        checkEqual(slotY, -3, "character slot badge top inset")
        local slotR, slotG, slotB = slotLabel:GetTextColor()
        check(math.abs(slotR - 0.72) < 0.001 and math.abs(slotG - 0.38) < 0.001
            and math.abs(slotB - 0.95) < 0.001, "character slot badge should use item quality color")
        check(lifecycle:SetFeatureOption(module, slotFeature, "fontSize", 18) == true,
            "slot overlay font size update failed")
        slotLabel = FindSlotLabel()
        local _, slotResizedSize = slotLabel:GetFont()
        checkEqual(slotResizedSize, 18, "character slot badge font size follows option")
        check(lifecycle:SetFeatureOption(module, slotFeature, "fontSize", 13) == true,
            "slot overlay font size restore failed")
        slotLabel = FindSlotLabel()
        check(lifecycle:SetFeatureOption(module, slotFeature, "position", "topLeft") == true,
            "slot overlay position update failed")
        slotLabel = FindSlotLabel()
        local slotLeftPoint, _, _, slotLeftX, slotLeftY = slotLabel:GetPoint(1)
        checkEqual(slotLeftPoint, "TOPLEFT", "character slot badge top-left point")
        checkEqual(slotLeftX, 3, "character slot badge top-left x")
        checkEqual(slotLeftY, -3, "character slot badge top-left y")
        check(lifecycle:SetFeatureEnabled("gearlv", "gearlv.slotOverlay", false) == true,
            "disable slot overlay failed")
        check(not slotLabel:IsShown(), "character slot badge should hide when disabled")

        check(lifecycle:SetFeatureEnabled("gearlv", "gearlv.itemOverlay", false) == true,
            "disable item level overlay failed")
        label = ItemLevel.GetNativeLabel(nativeButton)
        check(not label:IsShown(), "native item badge should hide when feature is disabled")
        customLabel = ItemLevel.GetCustomLabel(customButton)
        check(not customLabel:IsShown(), "host item badge should hide when feature is disabled")
    end, debug.traceback)

    if not ok then
        pcall(lifecycle.SetFeatureEnabled, lifecycle, "gearlv", "gearlv.itemOverlay", false)
        pcall(lifecycle.SetFeatureEnabled, lifecycle, "gearlv", "gearlv.slotOverlay", false)
    end
    for _, key in ipairs({ "ContainerFrame1Item1", "ContainerFrame1Item2" }) do
        rawset(_G, key, savedGlobals[key])
    end
    for key, value in pairs(savedGlobals) do
        if key ~= "ContainerFrame1Item1" and key ~= "ContainerFrame1Item2" then
            rawset(_G, key, value)
        end
    end
    for tbl, fields in pairs(savedFields) do
        for key, value in pairs(fields) do
            rawset(tbl, key, value)
        end
    end
    if itemFeature then
        lifecycle:SetFeatureEnabled("gearlv", "gearlv.itemOverlay", wasItemEnabled)
        if oldItemOptions.position ~= nil then
            lifecycle:SetFeatureOption(module, itemFeature, "position", oldItemOptions.position)
        else
            lifecycle:SetFeatureOption(module, itemFeature, "position", "topCenter")
        end
        if oldItemOptions.showBags ~= nil then
            lifecycle:SetFeatureOption(module, itemFeature, "showBags", oldItemOptions.showBags)
        else
            lifecycle:SetFeatureOption(module, itemFeature, "showBags", true)
        end
        lifecycle:SetFeatureOption(module, itemFeature, "fontSize",
            oldItemOptions.fontSize ~= nil and oldItemOptions.fontSize or 13)
    end
    if slotFeature then
        lifecycle:SetFeatureEnabled("gearlv", "gearlv.slotOverlay", wasSlotEnabled)
        if oldSlotPosition ~= nil then
            lifecycle:SetFeatureOption(module, slotFeature, "position", oldSlotPosition)
        else
            lifecycle:SetFeatureOption(module, slotFeature, "position", "topCenter")
        end
        lifecycle:SetFeatureOption(module, slotFeature, "fontSize",
            oldSlotFontSize ~= nil and oldSlotFontSize or 13)
    end
    stub.FlushTimers()
    if not ok then
        error(err, 0)
    end
end)

test("all module features enable and disable cleanly", function()
    local lifecycle = hostNS.Lifecycle
    local registry = hostNS.Registry
    local commonEvents = {
        "PLAYER_ENTERING_WORLD",
        "PLAYER_XP_UPDATE",
        "ZONE_CHANGED_NEW_AREA",
    }
    for _, module in ipairs(registry:GetModules()) do
        if module.features then
            for _, feature in ipairs(module.features) do
                local label = "feature " .. tostring(feature.id)
                local wasActive = lifecycle:IsFeatureActive(module.id, feature.id) == true
                local ok, err = lifecycle:SetFeatureEnabled(module.id, feature.id, true)
                check(ok == true, label .. ": enable failed: " .. tostring(err))
                for _, event in ipairs(commonEvents) do
                    stub.FireEvent(event)
                end
                stub.FlushTimers()
                local offOk, offErr = lifecycle:SetFeatureEnabled(module.id, feature.id, false)
                check(offOk == true, label .. ": disable failed: " .. tostring(offErr))
                if wasActive then
                    local restoreOk = lifecycle:SetFeatureEnabled(module.id, feature.id, true)
                    check(restoreOk == true, label .. ": restore failed")
                end
            end
        end
    end
    stub.FlushTimers()
end)

test("stats panel ignores secret numbers safely", function()
    local lifecycle = hostNS.Lifecycle
    local module = hostNS.Registry:GetModule("statspanel")
    check(module ~= nil, "statspanel module missing")
    check(lifecycle:SetFeatureEnabled("statspanel", "statspanel.show", true) == true,
        "statspanel feature enable failed")
    local frame = _G.WarbandMateStatsPanel
    check(frame ~= nil and frame.rows ~= nil, "stats panel frame/rows missing")
    local expected = {}
    for _, key in ipairs({ "itemLevel", "intellect", "stamina", "armor", "crit", "haste", "mastery", "versatility", "speed" }) do
        local row = frame.rows[key]
        check(row ~= nil and row.value ~= nil, "stats row missing: " .. key)
        check(row.label:IsShown() and row.value:IsShown(), "stats row should be visible out of combat: " .. key)
        expected[key] = row.value:GetText()
        check(type(expected[key]) == "string" and expected[key] ~= "", "stats value missing: " .. key)
    end
    check(type(module.slice) == "table" and type(module.slice.lastStats) == "table",
        "last known stats should be persisted to host SavedVariables")
    checkEqual(module.slice.lastStats.intellect, 1400, "persisted intellect cache")

    -- Combat secret values: all stat APIs return unreadable secret markers.
    local secretMarker = {}
    local oldIsSecret = _G.issecretvalue
    local oldUnitStat, oldUnitArmor = _G.UnitStat, _G.UnitArmor
    local oldCrit, oldSpellCrit = _G.GetCritChance, _G.GetSpellCritChance
    local oldHaste, oldMastery = _G.GetHaste, _G.GetMasteryEffect
    local oldVers, oldRating = _G.GetVersatilityBonus, _G.GetCombatRatingBonus
    local oldSpeed = _G.GetUnitSpeed
    local before = #(hostNS.db.errors or {})
    _G.issecretvalue = function(value) return value == secretMarker end
    _G.UnitStat = function() return secretMarker end
    _G.UnitArmor = function() return secretMarker end
    _G.GetCritChance = function() return secretMarker end
    _G.GetSpellCritChance = function() return secretMarker end
    _G.GetHaste = function() return secretMarker end
    _G.GetMasteryEffect = function() return secretMarker end
    _G.GetVersatilityBonus = function() return secretMarker end
    _G.GetCombatRatingBonus = function() return secretMarker end
    _G.GetUnitSpeed = function() return secretMarker end
    stub.FireEvent("UNIT_HEALTH", "player")
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    stub.FlushTimers()
    checkEqual(#(hostNS.db.errors or {}), before, "secret stat numbers must not record comparison errors")
    for key, value in pairs(expected) do
        local row = frame.rows[key]
        check(row.label:IsShown() and row.value:IsShown(),
            "stats row should stay visible in combat: " .. key)
        checkEqual(row.value:GetText(), value, "stats value should use cached combat value: " .. key)
    end

    lifecycle:SetFeatureEnabled("statspanel", "statspanel.show", false)
    _G.UnitStat = oldUnitStat
    _G.UnitArmor = oldUnitArmor
    _G.GetCritChance = oldCrit
    _G.GetSpellCritChance = oldSpellCrit
    _G.GetHaste = oldHaste
    _G.GetMasteryEffect = oldMastery
    _G.GetVersatilityBonus = oldVers
    _G.GetCombatRatingBonus = oldRating
    _G.GetUnitSpeed = oldSpeed
    _G.issecretvalue = oldIsSecret
end)


test("stats panel appearance settings control background opacity and spacing", function()
    local UI = hostNS.UI
    local lifecycle = hostNS.Lifecycle
    local module = hostNS.Registry:GetModule("statspanel")
    check(module ~= nil, "statspanel module missing")
    local feature = module.featuresByID["statspanel.show"]
    check(feature ~= nil, "statspanel feature missing")
    local function OptionDef(key)
        for _, option in ipairs(feature.options or {}) do
            if option.key == key then
                return option
            end
        end
        return nil
    end
    for key, default in pairs({
        backgroundOpacity = 0,
        rowSpacing = 16,
        groupSpacing = 2,
        horizontalPadding = 10,
        verticalPadding = 8,
        panelWidth = 180,
    }) do
        local option = OptionDef(key)
        check(option ~= nil, "stats panel option missing: " .. key)
        checkEqual(option.type, "slider", "stats panel option type: " .. key)
        checkEqual(option.default, default, "stats panel option default: " .. key)
    end
    local widthOption = OptionDef("panelWidth")
    check(widthOption ~= nil and widthOption.min == 120 and widthOption.max == 280,
        "stats panel width slider should allow 120-280 px")
    local opacityOption = OptionDef("opacity")
    check(opacityOption ~= nil and opacityOption.default == 1 and opacityOption.min == 0.3,
        "stats panel overall opacity slider default/min")
    local keys = { "backgroundOpacity", "rowSpacing", "groupSpacing", "horizontalPadding", "verticalPadding", "opacity", "panelWidth" }
    local oldValues = {}
    for _, key in ipairs(keys) do
        local values = module.settings.options["statspanel.show"]
        oldValues[key] = values and values[key]
    end

    local ok, err = xpcall(function()
        check(lifecycle:SetFeatureEnabled("statspanel", "statspanel.show", true) == true,
            "statspanel enable failed")
        local frame = _G.WarbandMateStatsPanel
        check(frame ~= nil and frame.rows ~= nil, "stats panel frame missing")
        local surface = frame._wmSurface
        check(surface ~= nil and surface.fill ~= nil and surface.border ~= nil,
            "stats panel surface missing")
        local baseFill = UI:GetColor("surfacePanel")
        local baseBorder = UI:GetColor("border")
        local function Close(actual, expected)
            return type(actual) == "number" and math.abs(actual - expected) < 0.001
        end
        local function FillColor()
            return surface.fill.vertexColor or surface.fill.color
        end
        local function BorderColor()
            return surface.border.vertexColor or surface.border.color
        end
        local defaultHeight = frame:GetHeight()
        local defaultWidth = frame:GetWidth()
        local labelColorBefore = frame.rows.itemLevel.label.textColor
        local labelColor = labelColorBefore and {
            labelColorBefore[1], labelColorBefore[2], labelColorBefore[3],
        } or nil

        -- Default look is transparent background with solid text.
        check(Close(FillColor()[4], 0), "default background opacity should be transparent")
        check(surface.border:IsShown() == false, "default border should be hidden at zero background opacity")

        -- Background opacity affects only background/border/highlight, not text or wheel alpha.
        lifecycle:SetFeatureOption(module, feature, "backgroundOpacity", 0.5)
        check(Close(FillColor()[4], baseFill[4] * 0.5), "background opacity should scale fill alpha")
        check(Close(BorderColor()[4], baseBorder[4] * 0.5), "background opacity should scale border alpha")
        checkEqual(frame:GetAlpha(), 1, "background opacity must not fade the whole frame")
        local labelColorAfter = frame.rows.itemLevel.label.textColor
        check(labelColor == nil or (Close(labelColorAfter[1], labelColor[1])
            and Close(labelColorAfter[2], labelColor[2]) and Close(labelColorAfter[3], labelColor[3])),
            "background opacity must not change label text color")

        lifecycle:SetFeatureOption(module, feature, "opacity", 0.7)
        check(Close(frame:GetAlpha(), 0.7), "overall opacity should still fade the frame")
        check(Close(FillColor()[4], baseFill[4] * 0.5), "overall opacity should not rewrite background alpha")

        lifecycle:SetFeatureOption(module, feature, "backgroundOpacity", 0)
        check(Close(FillColor()[4], 0), "background opacity 0 should make fill transparent")
        check(surface.border:IsShown() == false, "background opacity 0 should hide border")
        lifecycle:SetFeatureOption(module, feature, "backgroundOpacity", 1)
        check(Close(FillColor()[4], baseFill[4]), "background opacity 100% should restore fill alpha")
        check(surface.border:IsShown() == true, "background opacity above 0 should restore border")
        lifecycle:SetFeatureOption(module, feature, "opacity", 1)

        lifecycle:SetFeatureOption(module, feature, "panelWidth", 120)
        checkEqual(frame:GetWidth(), 120, "panel width setting should apply the 120 px minimum")
        local minInnerWidth = 120 - 10 * 2
        check(frame.rows.itemLevel.label:GetWidth() + frame.rows.itemLevel.value:GetWidth() <= minInnerWidth,
            "minimum-width stats panel columns should not overlap")
        lifecycle:SetFeatureOption(module, feature, "panelWidth", 180)
        checkEqual(frame:GetWidth(), 180, "panel width should restore to default")

        lifecycle:SetFeatureOption(module, feature, "rowSpacing", 24)
        lifecycle:SetFeatureOption(module, feature, "groupSpacing", 8)
        lifecycle:SetFeatureOption(module, feature, "horizontalPadding", 16)
        lifecycle:SetFeatureOption(module, feature, "verticalPadding", 12)
        check(frame:GetHeight() > defaultHeight, "spacing and padding should grow panel height")
        checkEqual(frame:GetWidth(), defaultWidth, "spacing should not change panel width")
        local point, x, y = frame.rows.itemLevel.label:GetPoint(1)
        checkEqual(point, "TOPLEFT", "item level label anchor")
        checkEqual(x, 16, "horizontal padding should position label")
        checkEqual(y, -12, "vertical padding should position first row")
        local _, valueX, valueY = frame.rows.itemLevel.value:GetPoint(1)
        checkEqual(valueX, -16, "horizontal padding should position value")
        checkEqual(valueY, -12, "value should align with its label row")
        local _, _, intY = frame.rows.intellect.label:GetPoint(1)
        checkEqual(intY, -44, "row + group spacing should position next group")
        local _, _, staminaY = frame.rows.stamina.label:GetPoint(1)
        checkEqual(staminaY, -68, "row spacing should advance rows")
        local _, _, armorY = frame.rows.armor.label:GetPoint(1)
        checkEqual(armorY, -92, "row spacing should advance subsequent rows")
        local _, _, critY = frame.rows.crit.label:GetPoint(1)
        checkEqual(critY, -124, "row + group spacing should position secondary group")

        -- Restoring defaults restores original geometry and alpha.
        for _, key in ipairs(keys) do
            local option = OptionDef(key)
            lifecycle:SetFeatureOption(module, feature, key, option and option.default or oldValues[key])
        end
        local pointRestored, xRestored, yRestored = frame.rows.itemLevel.label:GetPoint(1)
        checkEqual(pointRestored, "TOPLEFT", "restored label anchor")
        checkEqual(xRestored, 10, "restored horizontal padding")
        checkEqual(yRestored, -8, "restored vertical padding")
        local _, _, intYRestored = frame.rows.intellect.label:GetPoint(1)
        checkEqual(intYRestored, -26, "restored row and group spacing")
        check(Close(FillColor()[4], 0), "restored default background alpha should be transparent")
        check(surface.border:IsShown() == false, "restored default border should be hidden")
        checkEqual(frame:GetWidth(), 180, "restored default panel width")
    end, debug.traceback)

    for _, key in ipairs(keys) do
        local values = module.settings.options["statspanel.show"]
        if values then
            values[key] = oldValues[key]
        end
    end
    lifecycle:SetFeatureEnabled("statspanel", "statspanel.show", false)
    if not ok then
        error(err, 0)
    end
end)

test("inventory restores containers, offline scans, currency, guild and shopping views", function()
    local invNS = _G.__addonNS["WarbandMate_Inventory"]
    check(type(invNS) == "table", "inventory namespace missing")
    local inv = invNS.Inventory
    check(type(inv) == "table", "inventory service missing")
    local module = hostNS.Registry:GetModule("inventory")
    check(module ~= nil, "inventory module missing")
    local db = inv:EnsureDB()

    local savedGlobals = {}
    local function SaveGlobal(key)
        savedGlobals[key] = rawget(_G, key)
    end
    local function RestoreGlobals()
        for key, value in pairs(savedGlobals) do
            rawset(_G, key, value)
        end
    end
    local function SaveField(tbl, key)
        savedGlobals[tbl] = savedGlobals[tbl] or {}
        savedGlobals[tbl][key] = tbl[key]
    end
    local function RestoreFields()
        for tbl, fields in pairs(savedGlobals) do
            if type(tbl) == "table" then
                for key, value in pairs(fields) do
                    tbl[key] = value
                end
            end
        end
    end

    local savedState = {
        chars = db.chars,
        guilds = db.guilds,
        shopping = db.shopping,
        lastScan = db.lastScan,
        lastChar = db.lastChar,
    }
    db.chars = {}
    db.guilds = {}
    db.shopping = {}
    inv.aggregate = nil
    inv.currencyMap = nil
    inv.currencyList = nil
    inv.currencyAggregate = nil
    inv.settings = nil

    for _, key in ipairs({
        "C_Item", "C_Container", "C_Bank", "C_AuctionHouse", "C_CurrencyInfo",
        "C_Timer", "GetInventoryItemID", "GetInventoryItemLink",
        "GetInboxNumItems", "GetInboxItem", "ATTACHMENTS_MAX",
        "GetGuildInfo", "GetGuildBankMoney", "GetNumGuildBankTabs",
        "GetGuildBankTabInfo", "GetGuildBankItemLink", "GetGuildBankItemInfo",
        "CanUseVoidStorage", "GetVoidItemInfo", "GetVoidItemHyperlinkString",
        "GetCursorInfo", "Auctionator",
    }) do
        SaveGlobal(key)
    end
    for _, key in ipairs({
        "GetItemInfo", "GetItemInfoInstant", "GetItemNameByID", "GetItemIconByID",
    }) do
        SaveField(_G.C_Item, key)
    end
    for _, key in ipairs({
        "GetContainerNumSlots", "GetContainerItemInfo", "PickupContainerItem",
        "UseContainerItem", "SortBags", "SortBank",
    }) do
        SaveField(_G.C_Container, key)
    end
    for _, key in ipairs({ "FetchPurchasedBankTabIDs", "IsItemAllowedInBankType" }) do
        SaveField(_G.C_Bank, key)
    end
    for _, key in ipairs({ "GetCurrencyListSize", "GetCurrencyListInfo" }) do
        SaveField(_G.C_CurrencyInfo, key)
    end

    local oldPrices = hostNS.Services:Get("prices")
    local oldPricesDB = oldPrices and oldPrices.db
    local fixtureOk, fixtureErr = xpcall(function()
        local itemData = {
            [100] = { name = "Item100", quality = 2, classID = 2, subclassID = 0, equipLoc = "MAINHAND",
                itemType = "Weapon", itemSubType = "Sword", icon = 111, ilvl = 10, sell = 1200 },
            [200] = { name = "Item200", quality = 1, classID = 7, subclassID = 0, equipLoc = "",
                itemType = "Trade Goods", itemSubType = "Cloth", icon = 222, ilvl = 1, sell = 5 },
            [300] = { name = "Item300", quality = 4, classID = 4, subclassID = 0, equipLoc = "HEAD",
                itemType = "Armor", itemSubType = "Cloth", icon = 333, ilvl = 30, sell = 4000 },
            [500] = { name = "MailItem", quality = 2, classID = 7, subclassID = 0, equipLoc = "",
                itemType = "Trade Goods", itemSubType = "Cloth", icon = 500, ilvl = 1, sell = 10 },
            [501] = { name = "AuctionItem", quality = 2, classID = 7, subclassID = 0, equipLoc = "",
                itemType = "Trade Goods", itemSubType = "Cloth", icon = 501, ilvl = 1, sell = 10 },
            [502] = { name = "Guild Ore", quality = 2, classID = 7, subclassID = 0, equipLoc = "",
                itemType = "Trade Goods", itemSubType = "Metal", icon = 502, ilvl = 1, sell = 10 },
            [503] = { name = "Void Item", quality = 2, classID = 4, subclassID = 0, equipLoc = "",
                itemType = "Armor", itemSubType = "Cloth", icon = 503, ilvl = 1, sell = 10 },
            [504] = { name = "Guild Cloth", quality = 2, classID = 7, subclassID = 0, equipLoc = "",
                itemType = "Trade Goods", itemSubType = "Cloth", icon = 504, ilvl = 1, sell = 10 },
        }
        local function ParseItemID(value)
            if type(value) == "string" then
                return tonumber(value:match("item:(%d+)")) or tonumber(value)
            end
            return tonumber(value)
        end
        local function Meta(itemID)
            itemID = ParseItemID(itemID)
            return itemData[itemID] or {
                name = "Item" .. tostring(itemID or 0), quality = 1, classID = 7, subclassID = 0,
                equipLoc = "", itemType = "Misc", itemSubType = "Misc", icon = 134400, ilvl = 1, sell = 1,
            }
        end
        local function ItemInfo(itemID)
            local meta = Meta(itemID)
            local id = ParseItemID(itemID) or 0
            return meta.name, "|Hitem:" .. tostring(id) .. "|h[" .. meta.name .. "]|h", meta.quality,
                meta.ilvl, 1, meta.itemType, meta.itemSubType, 20, meta.equipLoc, meta.icon,
                meta.sell, meta.classID, meta.subclassID
        end
        local function ItemInstant(itemID)
            local meta = Meta(itemID)
            return ParseItemID(itemID) or 0, meta.itemType, meta.itemSubType, meta.equipLoc,
                meta.icon, meta.classID, meta.subclassID
        end
        _G.C_Item.GetItemInfo = ItemInfo
        _G.C_Item.GetItemInfoInstant = ItemInstant
        _G.GetItemInfo = ItemInfo
        _G.GetItemInfoInstant = ItemInstant

        _G.C_Container.GetContainerNumSlots = function(bagID)
            if bagID == 0 or bagID == 1 or bagID == 5 or bagID == 10 or bagID == 20 then
                return 1
            end
            return 0
        end
        _G.C_Container.GetContainerItemInfo = function(bagID, slot)
            if slot ~= 1 then
                return nil
            end
            if bagID == 0 then return { itemID = 100, stackCount = 10, quality = 2, iconFileID = 111 } end
            if bagID == 1 then return { itemID = 100, stackCount = 5, quality = 2, iconFileID = 111 } end
            if bagID == 5 then return { itemID = 200, stackCount = 3, quality = 1, iconFileID = 222 } end
            if bagID == 10 then return { itemID = 100, stackCount = 20, quality = 2, iconFileID = 111 } end
            if bagID == 20 then return { itemID = 100, stackCount = 7, quality = 2, iconFileID = 111 } end
            return nil
        end
        _G.C_Bank.FetchPurchasedBankTabIDs = function(bankType)
            if bankType == _G.Enum.BankType.Character then return { 10 } end
            if bankType == _G.Enum.BankType.Account then return { 20 } end
            return {}
        end
        _G.C_Bank.IsItemAllowedInBankType = function() return true end

        _G.GetInventoryItemID = function(unit, slot)
            if unit == "player" and slot == 16 then return 300 end
            return nil
        end
        _G.GetInventoryItemLink = function(unit, slot)
            if unit == "player" and slot == 16 then return "|Hitem:300|h" end
            return nil
        end

        local okScan, count = inv:Scan()
        check(okScan == true, "inventory scan failed: " .. tostring(count))
        checkEqual(count, 3, "inventory item types")
        checkEqual(inv:GetTotal(100), 42, "item100 account total")
        checkEqual(inv:GetTotalAt(100, "bags"), 15, "item100 bags")
        checkEqual(inv:GetTotalAt(100, "bank"), 20, "item100 bank")
        checkEqual(inv:GetTotalAt(100, "warband"), 7, "item100 warband")
        checkEqual(inv:GetTotal(200), 3, "item200 reagent total")
        checkEqual(inv:GetTotal(300), 1, "item300 equipped total")
        local row100 = inv:Find(100)
        local row200 = inv:Find(200)
        local row300 = inv:Find(300)
        check(row100 and row100.category == "equipment" and row100.name == "Item100", "item100 metadata/category")
        check(row200 and row200.category == "reagent", "item200 category")
        check(row300 and row300.equipped == 1 and row300.equipLoc == "HEAD", "equipped row wrong")
        check(row100.bags == 15 and row100.bank == 20 and row100.warband == 7, "item100 container breakdown")
        checkEqual(#inv:Query({ category = "equipment", sort = "name" }), 2, "equipment category query")
        checkEqual(#inv:Query({ search = "id:200" }), 1, "id search filter")
        checkEqual(#inv:Query({ search = "where:equipped" }), 1, "where equipped filter")
        checkEqual(#inv:Query({ search = "!where:equipped" }), 2, "negated where filter")
        checkEqual(#inv:Query({ search = "count:>=42" }), 1, "count comparison filter")
        checkEqual(#inv:Query({ search = "Item100", sort = "quality" }), 1, "name search")

        local altKey = "Alt-TestRealm"
        db.chars[altKey] = {
            key = altKey, name = "Alt", realm = "TestRealm", classID = 1, classFile = "WARRIOR",
            updatedAt = time(), itemCount = 1, items = {
                [100] = {
                    itemID = 100, name = "Item100", icon = 111, quality = 2, classID = 2, subclassID = 0,
                    equipLoc = "MAINHAND", itemLevel = 10, sellPrice = 1200, itemType = "Weapon",
                    itemSubType = "Sword", total = 4, bags = 4, bank = 0, warband = 0, reagent = 0,
                    equipped = 0, mail = 0, auctions = 0, guild = 0, ["void"] = 0,
                },
            },
        }
        inv.aggregate = nil
        row100 = inv:Find(100)
        checkEqual(row100.total, 46, "multi-character aggregated total")
        checkEqual(#row100.chars, 2, "multi-character distribution")
        checkEqual(#inv:GetLocations(100), 2, "multi-character locations")

        -- Offline external containers preserve their counts across bag rescans.
        _G.ATTACHMENTS_MAX = 2
        _G.GetInboxNumItems = function() return 1 end
        _G.GetInboxItem = function(mailIndex, attachmentIndex)
            if mailIndex == 1 and attachmentIndex == 1 then
                return "Mail item", 500, 777, 4, 2, false
            end
            return nil
        end
        check(inv:ScanExternal("mail") == true, "mail scan failed")
        checkEqual(inv:GetTotalAt(500, "mail"), 4, "mail count")
        check(inv:Scan() == true, "rescan after mail failed")
        checkEqual(inv:Find(500).mail, 4, "mail count should survive bag scan")

        _G.C_AuctionHouse = {
            GetNumOwnedAuctions = function() return 1 end,
            GetOwnedAuctionInfo = function(index)
                if index == 1 then
                    return { itemKey = { itemID = 501 }, quantity = 7, status = _G.Enum.AuctionStatus.Active }
                end
                return nil
            end,
        }
        check(inv:ScanExternal("auctions") == true, "auction scan failed")
        checkEqual(inv:Find(501).auctions, 7, "owned auction count")

        local currentGuildName = "GuildA"
        local guildBankLink = "|Hitem:502|h[Guild Ore]|h"
        local guildBankCount = 3
        _G.GetGuildInfo = function() return currentGuildName, "Rank", 0, "TestRealm" end
        _G.GetGuildBankMoney = function() return 12345 end
        _G.GetNumGuildBankTabs = function() return 1 end
        _G.GetGuildBankTabInfo = function() return "Tab", "icon", true end
        _G.GetGuildBankItemLink = function(tab, slot)
            if tab == 1 and slot == 1 then return guildBankLink end
            return nil
        end
        _G.GetGuildBankItemInfo = function(tab, slot)
            if tab == 1 and slot == 1 then return "icon", guildBankCount, false, false, 2 end
            return nil
        end
        check(inv:ScanExternal("guild") == true, "guild bank scan failed")
        local guilds = inv:GetGuilds()
        checkEqual(#guilds, 1, "single guild summary count")
        checkEqual(guilds[1].name, "GuildA", "guild name")
        checkEqual(guilds[1].money, 12345, "guild money")
        checkEqual(inv:GetGuildSummary(502).total, 3, "guild item summary")

        currentGuildName = "GuildB"
        guildBankLink = "|Hitem:504|h[Guild Cloth]|h"
        guildBankCount = 2
        check(inv:ScanExternal("guild") == true, "second guild bank scan failed")
        guilds = inv:GetGuilds()
        checkEqual(#guilds, 2, "multi-guild summary count")
        checkEqual(inv:Find(502).guild, 3, "first guild item total")
        checkEqual(inv:Find(504).guild, 2, "second guild item total")
        local summary504 = inv:GetGuildSummary(504)
        checkEqual(summary504.total, 2, "guild item summary total")
        checkEqual(summary504.guilds[1].name, "GuildB", "guild item summary guild name")
        checkEqual(#inv:GetGuildItems(guilds[2].key), 1, "guild item list")
        checkEqual(#inv:Query({ search = "where:guild" }), 2, "where guild filter")

        _G.CanUseVoidStorage = function() return true end
        _G.GetVoidItemInfo = function(page, slot)
            if page == 1 and slot == 1 then return 503, "void icon", nil, nil, nil, 2 end
            return nil
        end
        _G.GetVoidItemHyperlinkString = function(index)
            if index == 1 then return "|Hitem:503|h[Void Item]|h" end
            return nil
        end
        check(inv:ScanExternal("void") == true, "void storage scan failed")
        checkEqual(inv:Find(503)["void"], 1, "void storage count")
        checkEqual(#inv:Query({ search = "where:mail" }), 1, "where mail filter")
        checkEqual(#inv:Query({ search = "where:void" }), 1, "where void filter")

        -- Currencies aggregate per-character sums and use max for account-wide.
        _G.C_CurrencyInfo = {
            GetCurrencyListSize = function() return 3 end,
            GetCurrencyListInfo = function(index)
                if index == 1 then return { isHeader = true, name = "Header" } end
                if index == 2 then
                    return { currencyID = 3003, name = "Badge", iconFileID = 111, quantity = 25 }
                end
                if index == 3 then
                    return { currencyID = 3004, name = "Tender", iconFileID = 222,
                        quantity = 10, isAccountWide = true }
                end
                return nil
            end,
        }
        inv.currencyMap = nil
        inv.currencyList = nil
        inv.currencyAggregate = nil
        check(inv:ScanCurrencies() == true, "currency scan failed")
        checkEqual(inv:GetCurrencyTotal(3003), 25, "currency scan total")
        checkEqual(inv:GetCurrencySummary(3003).name, "Badge", "currency name")
        db.chars[altKey].currencies = {
            [3003] = { currencyID = 3003, name = "Badge", quantity = 15 },
            [3004] = { currencyID = 3004, name = "Tender", quantity = 8, isAccountWide = true },
        }
        inv.currencyMap = nil
        inv.currencyList = nil
        inv.currencyAggregate = nil
        checkEqual(inv:GetCurrencyTotal(3003), 40, "multi-character currency sum")
        checkEqual(inv:GetCurrencyTotal(3004), 10, "account-wide currency should use max")
        checkEqual(#inv:GetCurrencySummary(3003).chars, 2, "currency character distribution")
        local itemsService = _G.WarbandMateAPI:GetService("items")
        check(itemsService == inv, "items service should expose inventory")
        checkEqual(itemsService:Count(100), 46, "items service Count")

        -- Views consume the restored data and expose master/detail state.
        local UI = hostNS.UI
        local viewCtx = module._viewContext or {}
        local searchFrame = CreateFrame("Frame", nil, _G.UIParent)
        invNS.Views.Search(searchFrame, viewCtx)
        check(type(searchFrame.searchResults) == "table" and #searchFrame.searchResults >= 4,
            "search view has no results")
        check(searchFrame.searchList and searchFrame.searchList.virtual == true,
            "inventory search list should use virtualized rows")
        check(searchFrame.searchDetail and #searchFrame.searchDetail.lines > 2,
            "search detail lines missing")
        local detailText = {}
        for _, line in ipairs(searchFrame.searchDetail.lines) do
            detailText[#detailText + 1] = tostring(line.text or "")
        end
        local joined = table.concat(detailText, "\n")
        check(joined:find("Alt", 1, true) ~= nil, "search detail missing character distribution")
        searchFrame.searchText = "id:200"
        invNS.Views.RefreshSearch(searchFrame)
        checkEqual(#searchFrame.searchResults, 1, "search view filter count")
        searchFrame.searchText = ""
        searchFrame.category = "equipment"
        invNS.Views.RefreshSearch(searchFrame)
        checkEqual(#searchFrame.searchResults, 3, "search view category filter")

        local currencyFrame = CreateFrame("Frame", nil, _G.UIParent)
        invNS.Views.Currency(currencyFrame, viewCtx)
        check(type(currencyFrame.currencyResults) == "table" and #currencyFrame.currencyResults >= 2,
            "currency view results missing")
        check(currencyFrame.currencyDetail and #currencyFrame.currencyDetail.lines > 2,
            "currency detail lines missing")

        local guildFrame = CreateFrame("Frame", nil, _G.UIParent)
        invNS.Views.Guild(guildFrame, viewCtx)
        checkEqual(#guildFrame.guildResults, 2, "guild view results")
        check(guildFrame.guildItems and #guildFrame.guildItems >= 1, "guild view items missing")
        check(guildFrame.guildItemList and guildFrame.guildItemList:GetEntryCount() >= 1,
            "guild item list not populated")

        -- Shopping list, market estimate and Auctionator export.
        local prices = hostNS.Services:Get("prices")
        check(prices ~= nil, "prices service missing")
        prices:Clear()
        prices:SetManual(999, 500)
        inv:ClearShoppingList()
        local okShop, targetA = inv:AddShoppingItem(999, 2)
        check(okShop and targetA == 2, "add first shopping item")
        check(inv:AddShoppingItem(100, 5), "add second shopping item")
        local shopping = inv:GetShoppingList()
        checkEqual(#shopping, 2, "shopping list count")
        local shop999, shop100
        for _, entry in ipairs(shopping) do
            if entry.itemID == 999 then shop999 = entry elseif entry.itemID == 100 then shop100 = entry end
        end
        check(shop999 and shop999.need == 2 and shop999.price == 500 and shop999.cost == 1000,
            "shopping price estimate wrong")
        check(shop100 and shop100.have == 46 and shop100.need == 0, "shopping have/need wrong")

        local captured
        _G.Auctionator = {
            API = { v1 = {
                ConvertToSearchString = function(caller, term)
                    checkEqual(caller, "WarbandMate", "Auctionator caller id")
                    return '"' .. tostring(term.searchString) .. '";;;' .. tostring(term.quantity or "")
                end,
                CreateShoppingList = function(caller, name, terms)
                    captured = { caller = caller, name = name, terms = terms }
                end,
            } },
        }
        local okExport, exportCount = inv:ExportShoppingList("Restock Test", {
            { itemID = 100, quantity = 5 }, 200,
        })
        check(okExport and exportCount == 2 and captured and captured.name == "Restock Test"
            and #captured.terms == 2, "Auctionator shopping list export failed")
        _G.Auctionator = nil
        local okNoAh, noAhReason = inv:ExportShoppingList("Restock Test", { 100 })
        check(not okNoAh and noAhReason == "auctionator", "missing Auctionator should degrade")

        local shopFrame = CreateFrame("Frame", nil, _G.UIParent)
        invNS.Views.Shop(shopFrame, viewCtx)
        check(type(shopFrame.shopResults) == "table" and #shopFrame.shopResults == 2,
            "shop view results missing")
        check(shopFrame.shopList and shopFrame.shopList:GetEntryCount() == 2,
            "shop list not populated")
        check(shopFrame.shopAddButton and shopFrame.shopClearButton and shopFrame.shopExportButton,
            "shop action buttons missing")

        -- Tooltip inventory feature shows warband totals plus optional character/guild lines.
        local tooltipModule = hostNS.Registry:GetModule("tooltip")
        check(tooltipModule ~= nil, "tooltip module missing")
        local invFeature = tooltipModule.featuresByID["tooltip.inventory"]
        check(invFeature ~= nil, "tooltip inventory feature missing")
        hostNS.Lifecycle:SetFeatureEnabled("tooltip", "tooltip.inventory", true)
        hostNS.Lifecycle:SetFeatureOption(tooltipModule, invFeature, "showChars", true)
        hostNS.Lifecycle:SetFeatureOption(tooltipModule, invFeature, "showGuilds", true)
        _G.GameTooltip:ClearLines()
        _G.GameTooltip:SetItem("Item100", "|cffffffff|Hitem:100|h[Item100]|h|r")
        stub.FireScript(_G.GameTooltip, "OnTooltipSetItem")
        local invTip = table.concat(_G.GameTooltip.lines or {}, "\n")
        local invPrefix = hostNS.isZh and "背包数量" or "Inventory:"
        check(invTip:find(invPrefix, 1, true) ~= nil, "tooltip inventory total line missing")
        check(invTip:find("Alt", 1, true) ~= nil, "tooltip per-character inventory line missing")
        _G.GameTooltip:ClearLines()
        _G.GameTooltip:SetItem("Guild Cloth", "|cffffffff|Hitem:504|h[Guild Cloth]|h|r")
        stub.FireScript(_G.GameTooltip, "OnTooltipSetItem")
        local guildTip = table.concat(_G.GameTooltip.lines or {}, "\n")
        check(guildTip:find("GuildB", 1, true) ~= nil, "tooltip guild bank line missing")
        hostNS.Lifecycle:SetFeatureOption(tooltipModule, invFeature, "showChars", false)
        hostNS.Lifecycle:SetFeatureOption(tooltipModule, invFeature, "showGuilds", false)
        hostNS.Lifecycle:SetFeatureEnabled("tooltip", "tooltip.inventory", false)
        _G.GameTooltip:ClearLines()

        -- Slash command subcommands.
        local slash = _G.SlashCmdList.WARBANDMATE
        local chat = _G.__chatMessages
        local before = #chat
        _G.GetCursorInfo = function() return "item", 600 end
        slash("inv shop add 3")
        local has600 = false
        for _, row in ipairs(inv:GetShoppingList()) do
            if row.itemID == 600 and row.target == 3 then has600 = true end
        end
        check(has600, "inv shop add command failed")
        slash("inv shop remove 600")
        check(inv:RemoveShoppingItem(999), "remove shopping item failed")
        slash("inv find Item100")
        slash("inv cur 3003")
        slash("inv guilds 504")
        slash("inv")
        check(#chat > before, "inventory commands produced no chat output")
        checkEqual(hostNS.UI.activeTab, "inventory", "inv command should open inventory page")
        check(module.controlByKey["inventory.action.transferToBank"] ~= nil,
            "transfer action control missing")
        check(module.controlByKey["inventory.action.sortWarband"] ~= nil,
            "sort action control missing")
        check(module.controlByKey["inventory.autoScan.includeBank"] ~= nil,
            "includeBank feature option missing")
        check(module.controlByKey["inventory.bagSkin.skinBackgroundTone"] ~= nil,
            "bag skin option missing")
    end, debug.traceback)

    RestoreFields()
    RestoreGlobals()
    db.chars = savedState.chars
    db.guilds = savedState.guilds
    db.shopping = savedState.shopping
    db.lastScan = savedState.lastScan
    db.lastChar = savedState.lastChar
    inv.aggregate = nil
    inv.currencyMap = nil
    inv.currencyList = nil
    inv.currencyAggregate = nil
    if oldPrices then
        oldPrices:Clear()
        oldPrices:EnsureDB()
        if oldPricesDB then oldPrices.db = oldPricesDB end
    end
    stub.FlushTimers()
    if not fixtureOk then
        error(fixtureErr, 0)
    end
end)


test("inventory native transfers, sorting and bag skin lifecycle work", function()
    local invNS = _G.__addonNS["WarbandMate_Inventory"]
    local inv = invNS.Inventory
    local module = hostNS.Registry:GetModule("inventory")
    local lifecycle = hostNS.Lifecycle
    local featureSkin = module.featuresByID["inventory.bagSkin"]
    check(featureSkin ~= nil, "bag skin feature missing")

    local saved = {}
    local function SaveGlobal(key) saved[key] = rawget(_G, key) end
    local function RestoreGlobals()
        for key, value in pairs(saved) do rawset(_G, key, value) end
    end
    local function SaveField(tbl, key)
        saved[tbl] = saved[tbl] or {}
        saved[tbl][key] = tbl[key]
    end
    local function RestoreFields()
        for tbl, fields in pairs(saved) do
            if type(tbl) == "table" then
                for key, value in pairs(fields) do tbl[key] = value end
            end
        end
    end

    for _, key in ipairs({
        "C_Item", "C_Container", "C_Bank", "ItemLocation",
        "CursorHasItem", "ClearCursor", "GetCursorInfo", "InCombatLockdown",
        "GetCurrentGuildBankTab", "PickupGuildBankItem",
        "GetGuildBankItemLink", "GetGuildBankItemInfo",
        "ContainerFrameCombinedBags",
    }) do SaveGlobal(key) end
    for _, key in ipairs({
        "GetItemInfo", "GetItemInfoInstant", "GetItemMaxStackSizeByID",
        "GetItemNameByID", "GetItemIconByID",
    }) do SaveField(_G.C_Item, key) end
    for _, key in ipairs({
        "GetContainerNumSlots", "GetContainerItemInfo", "PickupContainerItem",
        "SortBags", "SortBank",
    }) do SaveField(_G.C_Container, key) end
    for _, key in ipairs({ "FetchPurchasedBankTabIDs", "IsItemAllowedInBankType" }) do
        SaveField(_G.C_Bank, key)
    end

    local oldBankOpen = inv.bankOpen
    local oldGuildOpen = inv.guildBankOpen
    local oldBagSkinEnabled = module.settings.enabled["inventory.bagSkin"]
    local ok, err = xpcall(function()
        _G.C_Item.GetItemInfo = function(itemID)
            itemID = tonumber(itemID) or 0
            return "Item" .. tostring(itemID), "|Hitem:" .. tostring(itemID) .. "|h", 2,
                1, 1, "Misc", "Misc", 20, "", 111, 10, 7, 0
        end
        _G.C_Item.GetItemInfoInstant = function(itemID)
            itemID = tonumber(itemID) or 0
            return itemID, "Misc", "Misc", "", 111, 7, 0
        end
        _G.C_Item.GetItemMaxStackSizeByID = function() return 20 end

        local transferSlots = {
            [0] = { [1] = { itemID = 100, stackCount = 10, quality = 2 } },
            [1] = {}, [2] = {}, [3] = {}, [4] = {}, [5] = {},
            [10] = { [1] = nil, [2] = nil },
            [20] = { [1] = nil, [2] = nil },
        }
        local cursor = nil
        _G.C_Container.GetContainerNumSlots = function(bagID)
            if bagID >= 0 and bagID <= 5 then return 1 end
            if bagID == 10 or bagID == 20 then return 2 end
            return 0
        end
        _G.C_Container.GetContainerItemInfo = function(bagID, slot)
            local bag = transferSlots[bagID]
            return bag and bag[slot] or nil
        end
        _G.C_Container.PickupContainerItem = function(bagID, slot)
            if not cursor then
                local bag = transferSlots[bagID]
                local item = bag and bag[slot]
                if item then
                    bag[slot] = nil
                    cursor = item
                end
            else
                local bag = transferSlots[bagID]
                if bag then
                    local existing = bag[slot]
                    if existing and existing.itemID == cursor.itemID then
                        existing.stackCount = existing.stackCount + cursor.stackCount
                    else
                        bag[slot] = cursor
                    end
                    cursor = nil
                end
            end
        end
        _G.CursorHasItem = function() return cursor ~= nil end
        _G.ClearCursor = function() cursor = nil end
        _G.GetCursorInfo = function()
            if cursor then return "item", cursor.itemID end
            return nil
        end
        _G.C_Bank.FetchPurchasedBankTabIDs = function(bankType)
            if bankType == _G.Enum.BankType.Character then return { 10 } end
            if bankType == _G.Enum.BankType.Account then return { 20 } end
            return {}
        end
        _G.C_Bank.IsItemAllowedInBankType = function() return true end
        _G.ItemLocation = {
            CreateFromBagAndSlot = function(bagID, slot)
                return { bagID = bagID, slot = slot }
            end,
        }

        local result
        local function OnDone(okDone, reason, moved, skipped)
            result = { ok = okDone, reason = reason, moved = moved, skipped = skipped }
        end
        inv.bankOpen = true
        check(invNS.Transfer:Transfer("tobank", OnDone) == true, "to bank did not start")
        stub.FlushTimers()
        check(result and result.ok and result.reason == "done" and result.moved == 1,
            "to bank transfer result wrong: " .. tostring(result and result.reason))
        check(transferSlots[0][1] == nil and transferSlots[10][1]
            and transferSlots[10][1].itemID == 100, "to bank did not move item")

        result = nil
        check(invNS.Transfer:Transfer("frombank", OnDone) == true, "from bank did not start")
        stub.FlushTimers()
        check(result and result.ok and result.reason == "done" and result.moved == 1,
            "from bank transfer result wrong")
        check(transferSlots[10][1] == nil and transferSlots[0][1]
            and transferSlots[0][1].itemID == 100, "from bank did not move item")

        inv.bankOpen = false
        local okClosed, closedReason = invNS.Transfer:Transfer("tobank")
        check(not okClosed and closedReason == "bank_closed", "closed bank should reject transfer")
        inv.bankOpen = true
        local oldCombat = _G.InCombatLockdown
        _G.InCombatLockdown = function() return true end
        local okCombat, combatReason = invNS.Transfer:Transfer("tobank")
        _G.InCombatLockdown = oldCombat
        check(not okCombat and combatReason == "combat", "combat should reject transfer")

        _G.C_Bank.IsItemAllowedInBankType = function() return false end
        result = nil
        check(invNS.Transfer:Transfer("towarband", OnDone) == true, "warband transfer did not plan")
        stub.FlushTimers()
        check(result and result.ok and result.reason == "empty" and result.skipped == 1,
            "warband restriction handling wrong")
        _G.C_Bank.IsItemAllowedInBankType = function() return true end

        local guildSlots = {}
        local function GuildPickup(tab, slot)
            if not cursor then
                local item = guildSlots[slot]
                if item then
                    guildSlots[slot] = nil
                    cursor = item
                end
            else
                guildSlots[slot] = cursor
                cursor = nil
            end
        end
        _G.GetCurrentGuildBankTab = function() return 1 end
        _G.GetGuildBankItemLink = function(tab, slot)
            local item = guildSlots[slot]
            if item then return "|Hitem:" .. tostring(item.itemID) .. "|h" end
            return nil
        end
        _G.GetGuildBankItemInfo = function(tab, slot)
            local item = guildSlots[slot]
            if item then return 134400, item.stackCount or 1, false, false, 2 end
            return nil
        end
        _G.PickupGuildBankItem = GuildPickup
        inv.guildBankOpen = true
        result = nil
        check(invNS.Transfer:Transfer("toguild", OnDone) == true, "to guild transfer did not start")
        stub.FlushTimers()
        check(result and result.ok and result.moved == 1 and guildSlots[1]
            and guildSlots[1].itemID == 100, "to guild transfer failed")
        result = nil
        check(invNS.Transfer:Transfer("fromguild", OnDone) == true, "from guild transfer did not start")
        stub.FlushTimers()
        check(result and result.ok and result.moved == 1 and transferSlots[0][1]
            and transferSlots[0][1].itemID == 100, "from guild transfer failed")
        inv.guildBankOpen = false
        local okGuildClosed, guildClosedReason = invNS.Transfer:Transfer("toguild")
        check(not okGuildClosed and guildClosedReason == "guild_bank_closed",
            "closed guild bank should reject transfer")
        inv.guildBankOpen = true

        local sorted
        _G.C_Container.SortBags = function() sorted = "bags" end
        _G.C_Container.SortBank = function(bankType)
            sorted = bankType == _G.Enum.BankType.Account and "warband" or "bank"
        end
        check(invNS.Transfer:SortContainers("bags") == true and sorted == "bags", "sort bags failed")
        check(invNS.Transfer:SortContainers("bank") == true and sorted == "bank", "sort bank failed")
        check(invNS.Transfer:SortContainers("warband") == true and sorted == "warband",
            "sort warband failed")

        -- Bag skin follows the feature toggle and applies to native bag frames.
        local skinFrame = CreateFrame("Frame", nil, _G.UIParent)
        skinFrame.name = "ContainerFrameCombinedBags"
        local skinButton = CreateFrame("Button", nil, skinFrame)
        skinButton.name = "ContainerFrame1Item1"
        skinButton.GetObjectType = function() return "Button" end
        skinButton.Count = CreateFrame("FontString", nil, skinFrame)
        skinFrame.GetChildren = function() return { skinButton } end
        _G.ContainerFrameCombinedBags = skinFrame

        check(lifecycle:SetFeatureEnabled("inventory", "inventory.bagSkin", true) == true,
            "enable bag skin failed")
        local status = invNS.BagSkin:GetStatus()
        check(status.enabled and status.frames >= 1 and status.buttons >= 1,
            "bag skin not applied to native frame")
        local okOption = lifecycle:SetFeatureOption(module, featureSkin, "skinBackgroundTone", 48)
        check(okOption == true, "bag skin option update failed")
        status = invNS.BagSkin:GetStatus()
        check(status.enabled, "bag skin should stay enabled after option change")
        check(lifecycle:SetFeatureEnabled("inventory", "inventory.bagSkin", false) == true,
            "disable bag skin failed")
        status = invNS.BagSkin:GetStatus()
        check(not status.enabled, "bag skin should be disabled after toggle")
    end, debug.traceback)

    RestoreFields()
    RestoreGlobals()
    inv.bankOpen = oldBankOpen
    inv.guildBankOpen = oldGuildOpen
    module.settings.enabled["inventory.bagSkin"] = oldBagSkinEnabled and true or false
    pcall(invNS.BagSkin.Apply, invNS.BagSkin)
    stub.FlushTimers()
    if not ok then
        error(err, 0)
    end
end)


test("vendor keeps restock, alerts, commands and Auctionator export without merchant/junk actions", function()
    local vendorModule = hostNS.Registry:GetModule("vendor")
    check(vendorModule ~= nil, "vendor module missing")
    local vendorService = hostNS.Services:Get("vendor")
    check(type(vendorService) == "table", "vendor service missing")
    local lifecycle = hostNS.Lifecycle
    local db = hostNS.db
    db.data = db.data or {}
    local oldVendor = db.data.vendor
    db.data.vendor = { restock = {} }

    local saved = {}
    local function SaveGlobal(key) saved[key] = rawget(_G, key) end
    local function RestoreGlobals()
        for key, value in pairs(saved) do rawset(_G, key, value) end
    end
    local function SaveField(tbl, key)
        saved[tbl] = saved[tbl] or {}
        saved[tbl][key] = tbl[key]
    end
    local function RestoreFields()
        for tbl, fields in pairs(saved) do
            if type(tbl) == "table" then
                for key, value in pairs(fields) do tbl[key] = value end
            end
        end
    end

    for _, key in ipairs({
        "MerchantFrame", "GetCursorInfo", "GetInventoryItemDurability",
        "GetMerchantNumItems", "GetMerchantItemLink", "GetMerchantItemInfo",
        "BuyMerchantItem", "GetMoneyString", "AUCTIONATOR_TEST",
    }) do SaveGlobal(key) end
    for _, key in ipairs({
        "GetContainerNumSlots", "GetContainerItemInfo", "UseContainerItem",
        "GetContainerNumFreeSlots",
    }) do SaveField(_G.C_Container, key) end
    for _, key in ipairs({
        "GetItemInfo", "GetItemInfoInstant", "GetItemCount", "GetItemNameByID",
    }) do SaveField(_G.C_Item, key) end

    local oldFeatures = {}
    for _, id in ipairs({ "vendor.autoRestock", "vendor.alerts" }) do
        oldFeatures[id] = vendorModule.settings.enabled[id] == true
    end
    local savedShop = nil
    local invNS = _G.__addonNS["WarbandMate_Inventory"]
    local inv = invNS and invNS.Inventory

    local ok, err = xpcall(function()
        local merchantOpen = true
        _G.MerchantFrame = {
            IsShown = function() return merchantOpen end,
            TitleText = { GetText = function() return "Test Merchant" end },
        }
        _G.C_Container.GetContainerNumFreeSlots = function()
            return 10, 0
        end

        local itemCounts = { [900] = 3, [901] = 5, [700] = 2 }
        local meta = {
            [900] = { name = "Poor Thing", quality = 0, icon = 999, sell = 25, maxStack = 20 },
            [901] = { name = "Common Thing", quality = 1, icon = 998, sell = 5, maxStack = 20 },
            [700] = { name = "Restock Item", quality = 2, icon = 997, sell = 100, maxStack = 20 },
        }
        local function ItemInfo(itemID)
            local data = meta[tonumber(itemID)] or { name = "Item" .. tostring(itemID), quality = 1,
                icon = 134400, sell = 1, maxStack = 20 }
            return data.name, "|Hitem:" .. tostring(itemID) .. "|h", data.quality, 1, 1, "Misc", "Misc",
                data.maxStack, "", data.icon, data.sell, 7, 0
        end
        _G.C_Item.GetItemInfo = ItemInfo
        _G.GetItemInfo = ItemInfo
        _G.C_Item.GetItemInfoInstant = function(itemID)
            local info = meta[tonumber(itemID)] or { quality = 1, icon = 134400 }
            return tonumber(itemID) or 0, "Misc", "Misc", "", info.icon, 7, 0
        end
        _G.GetItemInfoInstant = _G.C_Item.GetItemInfoInstant
        _G.C_Item.GetItemNameByID = function(itemID)
            local info = meta[tonumber(itemID)]
            return info and info.name or nil
        end
        _G.C_Item.GetItemCount = function(itemID)
            return itemCounts[tonumber(itemID)] or 0
        end
        _G.C_Item.GetItemMaxStackSizeByID = function() return 20 end

        _G.GetCursorInfo = function() return "item", 700 end
        _G.GetInventoryItemDurability = function(slot)
            if slot == 1 then return 100, 100 end
            return nil
        end

        local buyCalls = {}
        _G.GetMerchantNumItems = function() return 1 end
        _G.GetMerchantItemLink = function(index)
            return index == 1 and "|Hitem:700|h[Restock Item]|h" or nil
        end
        _G.GetMerchantItemInfo = function(index)
            if index == 1 then return "Restock Item", "icon", 100, 20, 5 end
            return nil
        end
        _G.BuyMerchantItem = function(index, quantity)
            buyCalls[#buyCalls + 1] = { index = index, quantity = quantity }
            itemCounts[700] = (itemCounts[700] or 0) + quantity * 20
            return true
        end

        -- Merchant/junk manual views and features were removed; restock stays.
        check(hostNS.UI:OpenTab("vendor") == true, "open vendor tab failed")
        check(vendorModule.featuresByID["vendor.repair"] == nil,
            "vendor repair feature should be removed")
        check(vendorModule.featuresByID["vendor.sellPoor"] == nil,
            "auto sell poor items feature should be removed")
        check(vendorModule.featuresByID["vendor.autoRestock"] ~= nil,
            "auto restock feature should remain")
        check(vendorModule.featuresByID["vendor.alerts"] ~= nil,
            "vendor alerts feature should remain")
        checkEqual(#(vendorModule.views or {}), 1, "vendor should only keep the restock view")
        checkEqual(vendorModule.views[1].id, "vendor.restock", "vendor remaining view should be restock")
        check(vendorModule._subtabFrames["vendor.merchant"] == nil,
            "merchant view should be removed")
        check(vendorModule._subtabFrames["vendor.junk"] == nil,
            "junk view should be removed")
        check(vendorModule._subtabFrames["lootvendor.settings"] ~= nil,
            "vendor settings subtab should remain in the loot/vendor group page")

        -- Restock list storage, view and export.
        check(vendorService.AddRestockItem(700) == true, "add restock item failed")
        check(vendorService.GetRestockList()[700] == 20, "default restock target should be max stack")
        check(vendorService.AddRestockItem(700) == true and vendorService.GetRestockList()[700] == 21,
            "second add should increment target")
        check(vendorService.RemoveRestockItem(700) == true, "remove restock item failed")
        check(vendorService.AddRestockItem(700, 5) == true, "explicit restock target failed")
        local entries = vendorService.GetRestockList()
        check(entries[700] == 5, "restock target wrong")
        hostNS.UI:ShowModuleSubtab(vendorModule, "vendor.restock")
        local restockPage = vendorModule._subtabFrames["vendor.restock"]
        check(restockPage and restockPage.restockList, "restock view missing")
        check(restockPage.restockSummary:GetText():find("1", 1, true) ~= nil, "restock summary missing")
        check(restockPage.restockList:GetEntryCount() == 1, "restock row missing")
        check(restockPage.restockBuyButton and restockPage.restockExportButton, "restock buttons missing")

        local captured
        _G.Auctionator = {
            API = { v1 = {
                ConvertToSearchString = function(caller, term)
                    return '"' .. tostring(term.searchString) .. '";;;' .. tostring(term.quantity or "")
                end,
                CreateShoppingList = function(caller, name, terms)
                    captured = { caller = caller, name = name, terms = terms }
                end,
            } },
        }
        check(vendorService.ExportRestockToAuctionator() == true, "restock export failed")
        check(captured and #captured.terms == 1, "restock export payload wrong")
        _G.Auctionator = nil

        -- Removed merchant actions must not be exposed by the service or commands.
        check(vendorService.RepairAll == nil and vendorService.SellJunk == nil
            and vendorService.GetJunkItems == nil,
            "vendor service should not expose repair/junk methods")
        local chat = _G.__chatMessages
        local before = #chat
        _G.SlashCmdList.WARBANDMATE("vendor")
        check(hostNS.UI.activeTab == "vendor" and vendorModule._lastSubtab == "vendor.restock",
            "bare vendor command should open the restock list")

        -- Auto restock feature buys only when enabled and merchant open.
        lifecycle:SetFeatureEnabled("vendor", "vendor.autoRestock", false)
        local beforeBuys = #buyCalls
        stub.FireEvent("MERCHANT_SHOW")
        stub.FlushTimers()
        check(#buyCalls == beforeBuys, "auto restock should be off by default")

        lifecycle:SetFeatureEnabled("vendor", "vendor.autoRestock", true)
        itemCounts[700] = 2
        stub.FireEvent("MERCHANT_SHOW")
        stub.FlushTimers()
        check(#buyCalls == beforeBuys + 1 and buyCalls[#buyCalls].index == 1
            and buyCalls[#buyCalls].quantity == 1, "auto restock did not buy missing stack")
        lifecycle:SetFeatureEnabled("vendor", "vendor.autoRestock", false)

        -- Alerts prime silently and warn once per threshold crossing.
        lifecycle:SetFeatureEnabled("vendor", "vendor.alerts", true)
        local durability = 100
        local freeSlots = 10
        _G.GetInventoryItemDurability = function(slot)
            if slot == 1 then return durability, 100 end
            return nil
        end
        _G.C_Container.GetContainerNumFreeSlots = function(bag)
            if bag == 0 then
                return freeSlots, 0
            end
            return 0, 0
        end
        local function CountChat(substr)
            local count = 0
            for _, line in ipairs(_G.__chatMessages) do
                if tostring(line):find(substr, 1, true) then
                    count = count + 1
                end
            end
            return count
        end
        local durWarnBefore = CountChat("耐久偏低")
        local bagWarnBefore = CountChat("背包快满了")
        durability = 15
        stub.FireEvent("UPDATE_INVENTORY_DURABILITY")
        checkEqual(CountChat("耐久偏低"), durWarnBefore + 1, "durability warning should print once")
        stub.FireEvent("UPDATE_INVENTORY_DURABILITY")
        checkEqual(CountChat("耐久偏低"), durWarnBefore + 1, "durability warning should not repeat")
        durability = 100
        stub.FireEvent("UPDATE_INVENTORY_DURABILITY")
        durability = 10
        stub.FireEvent("UPDATE_INVENTORY_DURABILITY")
        checkEqual(CountChat("耐久偏低"), durWarnBefore + 2, "durability warning should re-arm")

        check(hostNS.Lifecycle:IsFeatureActive("vendor", "vendor.alerts") == true,
            "alerts feature inactive before bag warning")
        freeSlots = 2
        stub.FireEvent("BAG_UPDATE_DELAYED")
        checkEqual(CountChat("背包快满了"), bagWarnBefore + 1, "bag warning should print once")
        stub.FireEvent("BAG_UPDATE_DELAYED")
        checkEqual(CountChat("背包快满了"), bagWarnBefore + 1, "bag warning should not repeat")
        freeSlots = 10
        stub.FireEvent("BAG_UPDATE_DELAYED")
        freeSlots = 1
        stub.FireEvent("BAG_UPDATE_DELAYED")
        checkEqual(CountChat("背包快满了"), bagWarnBefore + 2, "bag warning should re-arm")

        -- Manual buy button through service.
        itemCounts[700] = 2
        local bought = vendorService.RestockAtMerchant(true)
        check(bought == 3, "manual restock should buy deficit: " .. tostring(bought))
    end, debug.traceback)

    RestoreFields()
    RestoreGlobals()
    db.data.vendor = oldVendor
    if inv and inv.ClearShoppingList then
        pcall(inv.ClearShoppingList, inv)
    end
    for _, id in ipairs({ "vendor.autoRestock", "vendor.alerts" }) do
        pcall(lifecycle.SetFeatureEnabled, lifecycle, "vendor", id, oldFeatures[id])
    end
    pcall(stub.FlushTimers)
    if not ok then
        error(err, 0)
    end
end)

test("prices service caches providers, scans auction houses and feeds tooltip market lines", function()
    local ns = hostNS
    local prices = ns.Services:Get("prices")
    check(type(prices) == "table", "prices service missing")
    check(type(ns.db.prices) == "table", "prices persisted slice missing")
    local oldAuctionator = _G.Auctionator
    local oldAHFrame = _G.AuctionHouseFrame
    local oldAH = _G.C_AuctionHouse
    prices:Clear()

    local calls = 0
    _G.Auctionator = {
        API = { v1 = {
            GetAuctionPriceByItemID = function(caller, itemID)
                checkEqual(caller, "WarbandMate", "Auctionator caller id")
                calls = calls + 1
                if itemID == 100 then
                    return calls == 1 and 50000 or 60000
                end
                return nil
            end,
            GetAuctionAgeByItemID = function() return 2 end,
            IsAuctionDataExactByItemID = function() return true end,
        } },
    }
    local entry = prices:Get(100, "|Hitem:100|h")
    check(entry and entry.price == 50000 and entry.unit == 50000 and entry.source == "auctionator"
        and entry.ageDays == 2 and entry.exact == true, "Auctionator provider result wrong")
    checkEqual(calls, 1, "provider call count")
    local cached = prices:Get(100, "|Hitem:100|h")
    check(cached and cached.price == 50000 and calls == 1, "price cache not reused")
    local refreshed = prices:Refresh(100, "|Hitem:100|h")
    check(refreshed and refreshed.price == 60000, "refreshed price wrong")
    checkEqual(prices:GetPrice(100), 60000, "GetPrice wrong")
    check(prices:SetManual(100, 12345) == true, "manual price store failed")
    check(prices:Get(100).price == 12345 and prices:Get(100).source == "manual",
        "manual price should override providers")
    check(prices:SetManual(100, nil) == true, "manual price clear failed")
    check(prices:Get(100).price == 60000, "provider price should return after manual removal")
    local diagnostics = prices:GetDiagnostics()
    check(diagnostics.entries == 1 and diagnostics.providerCount >= 1, "price diagnostics wrong")

    local slash = _G.SlashCmdList.WARBANDMATE
    local chat = _G.__chatMessages
    local before = #chat
    slash("price 100")
    local priceText = table.concat(chat, "\n", before + 1, #chat)
    check(priceText:find("100", 1, true) ~= nil and priceText:find("auctionator", 1, true) ~= nil,
        "price command output missing")
    before = #chat
    slash("price status")
    check(#chat > before, "price status command produced no output")
    slash("price clear")
    check(prices:Get(100, "|Hitem:100|h", { noProviders = true }) == nil, "price cache not cleared")
    _G.Auctionator = nil

    prices:Clear()
    local sentKey
    _G.AuctionHouseFrame = { IsShown = function() return true end }
    _G.C_AuctionHouse = {
        MakeItemKey = function(itemID) return { itemID = itemID } end,
        SendSearchQuery = function(itemKey) sentKey = itemKey end,
        GetNumCommoditySearchResults = function(itemID) return 1 end,
        GetCommoditySearchResultInfo = function(itemID, index)
            if itemID == 700 and index == 1 then return { unitPrice = 7777, quantity = 5 } end
            return nil
        end,
        GetNumItemSearchResults = function(itemKey) return 1 end,
        GetItemSearchResultInfo = function(itemKey, index)
            if index == 1 then return { buyoutAmount = 8888, quantity = 1 } end
            return nil
        end,
    }
    check(prices:ScanItem(700) == true, "commodity scan not queued")
    check(sentKey and sentKey.itemID == 700, "commodity search key wrong")
    stub.FireEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 700)
    local ownCommodity = prices:Get(700, nil, { noProviders = true })
    check(ownCommodity and ownCommodity.price == 7777 and ownCommodity.source == "warbandmate"
        and ownCommodity.quantity == 5, "own commodity scan not cached")
    check(prices:ScanItem(701) == true, "item scan not queued")
    stub.FireEvent("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 701 })
    local ownItem = prices:Get(701, nil, { noProviders = true })
    check(ownItem and ownItem.price == 8888 and ownItem.source == "warbandmate",
        "own item scan not cached")

    -- Tooltip market reference lines consume the shared prices service.
    prices:Clear()
    prices:StoreEntry(12345, {
        itemID = 12345,
        price = 50000,
        unit = 50000,
        source = "test",
        scannedAt = 1700000000,
        ageDays = 2,
        exact = true,
    })
    local tooltipModule = ns.Registry:GetModule("tooltip")
    check(tooltipModule ~= nil, "tooltip module missing")
    ns.Lifecycle:SetFeatureEnabled("tooltip", "tooltip.market", true)
    local link = "|cffffffff|Hitem:12345|h[Test Item]|h|r"
    _G.GameTooltip:ClearLines()
    _G.GameTooltip:SetItem("Test Item", link)
    stub.FireScript(_G.GameTooltip, "OnTooltipSetItem")
    local joined = table.concat(_G.GameTooltip.lines or {}, "\n")
    local priceLabel = ns.isZh and "拍卖行参考价" or "Auction reference price"
    local ageLabel = ns.isZh and "数据时效" or "Data age"
    check(joined:find(priceLabel, 1, true) ~= nil, "tooltip auction price line missing")
    check(joined:find("test", 1, true) ~= nil, "tooltip auction price source missing")
    check(joined:find(ageLabel, 1, true) ~= nil, "tooltip auction price age line missing")
    ns.Lifecycle:SetFeatureEnabled("tooltip", "tooltip.market", false)
    _G.GameTooltip:ClearLines()
    _G.GameTooltip:SetItem("Test Item", link)
    stub.FireScript(_G.GameTooltip, "OnTooltipSetItem")
    local afterLines = table.concat(_G.GameTooltip.lines or {}, "\n")
    check(afterLines:find(priceLabel, 1, true) == nil, "disabled tooltip market feature appended lines")

    prices:Clear()
    _G.Auctionator = oldAuctionator
    _G.AuctionHouseFrame = oldAHFrame
    _G.C_AuctionHouse = oldAH
    _G.GameTooltip:ClearLines()
    stub.FlushTimers()
end)

test("settings page header actions conditionally reload or reset defaults", function()
    local ns = hostNS
    local UI = ns.UI
    local registry = ns.Registry
    local lifecycle = ns.Lifecycle
    local storage = ns.Storage
    local uie = registry:GetModule("uielements")
    check(uie ~= nil, "uielements module missing")
    check(type(ns.Settings.ResetModuleToDefaults) == "function", "ResetModuleToDefaults missing")
    check(type(ns.Settings.ResetAllToDefaults) == "function", "ResetAllToDefaults missing")

    ns.Settings:ResetModuleToDefaults(uie)
    stub.FlushTimers()
    check(UI:OpenTab("uielements") == true, "open uielements page failed")
    check(uie._headerResetButton ~= nil, "settings header reset button missing")
    check(uie._headerReloadButton ~= nil, "settings header reload button missing")
    check(not uie._headerResetButton:IsShown(), "reset button should hide when page settings are default")
    check(not uie._headerReloadButton:IsShown(), "reload button should hide when reload is not pending")
    local defaultDescWidth = uie._header.descriptionText:GetWidth()
    check(storage:IsModuleDefault(uie) == true, "uielements should report default settings")

    check(lifecycle:SetFeatureEnabled("uielements", "uielements.zoneText", true) == true,
        "enable zoneText failed")
    check(uie._headerResetButton:IsShown(), "reset button should appear when settings are non-default")
    check(not uie._headerResetButton._disabled, "reset button should be enabled when non-default")
    check(uie._headerReloadButton:IsShown(), "reload button should appear when reload is pending")
    check(not uie._headerReloadButton._disabled, "reload button should be enabled when pending")
    check(uie._header.descriptionText:GetWidth() < defaultDescWidth,
        "header description width should reserve the visible action buttons")
    checkEqual(uie._headerResetButton:GetLabel(), "恢复默认", "module reset button label")
    checkEqual(uie._headerReloadButton:GetLabel(), "重载界面", "reload button label")

    local resetButton = uie._headerResetButton
    resetButton:GetScript("OnClick")(resetButton)
    local dialog = UI.confirmDialog
    check(dialog ~= nil and dialog:IsShown(), "module reset should open confirmation")
    checkEqual(dialog:GetFrameStrata(), "FULLSCREEN_DIALOG", "confirm dialog stratum above main window")
    check(dialog:GetFrameLevel() > UI.frame:GetFrameLevel(), "confirm dialog should be above main window")
    check(dialog.message:GetText():find("此页面", 1, true) ~= nil, "module reset confirmation message")
    dialog.cancel:GetScript("OnClick")(dialog.cancel)
    check(not dialog:IsShown(), "module reset cancel should close dialog")
    check(uie.settings.enabled["uielements.zoneText"] == true, "cancel must keep changed setting")

    uie._headerReloadButton:GetScript("OnClick")(uie._headerReloadButton)
    check(UI.confirmDialog:IsShown(), "header reload button should open reload confirmation")
    check(UI.confirmDialog.message:GetText():find("隐藏区域文字", 1, true) ~= nil,
        "reload confirmation should list the changed setting")
    stub.FireScript(UI.confirmDialog.cancel, "OnClick", "LeftButton")
    check(not UI.confirmDialog:IsShown(), "reload cancel should close dialog")

    resetButton:GetScript("OnClick")(resetButton)
    check(UI.confirmDialog:IsShown(), "reset confirmation should reopen")
    UI.confirmDialog.confirm:GetScript("OnClick")(UI.confirmDialog.confirm)
    checkEqual(uie.settings.enabled["uielements.zoneText"], false, "module reset should restore feature default")
    check(not uie._headerResetButton:IsShown(), "reset button should hide after reset")
    check(not uie._headerReloadButton:IsShown(), "reload button should hide after reset clears pending reload")
    check(uie._header.descriptionText:GetWidth() >= defaultDescWidth,
        "header description should regain width after actions hide")
    check(storage:IsModuleDefault(uie) == true, "uielements should return to default state")

    -- Views + settings pages only show reset/reload on their Settings subtab.
    local vendor = registry:GetModule("vendor")
    check(vendor ~= nil, "vendor module missing")
    ns.Settings:ResetModuleToDefaults(vendor)
    UI:OpenTab("vendor")
    local vendorViewKey = vendor.views and vendor.views[1] and vendor.views[1].id
    check(vendorViewKey ~= nil, "vendor view missing")
    UI:ShowModuleSubtab(vendor, vendorViewKey)
    check(not vendor._headerResetButton:IsShown() and not vendor._headerReloadButton:IsShown(),
        "settings actions should hide on non-settings view subtabs")
    UI:ShowModuleSubtab(vendor, vendor.id .. ".settings")
    check(not vendor._headerResetButton:IsShown(), "default vendor settings hide reset")
    lifecycle:SetFeatureEnabled("vendor", "vendor.autoRestock", true)
    check(vendor._headerResetButton:IsShown(), "changing vendor setting should show reset on settings subtab")
    UI:ShowModuleSubtab(vendor, vendorViewKey)
    check(not vendor._headerResetButton:IsShown(), "leaving settings subtab should hide reset action")
    ns.Settings:ResetModuleToDefaults(vendor)

    -- Main suite settings page resets every module/settings item to defaults.
    ns.Settings:ResetAllToDefaults()
    stub.FlushTimers()
    UI:OpenTab("suitesettings")
    local suite = registry:GetModule("suitesettings")
    local profiles = registry:GetModule("profiles")
    check(suite ~= nil and profiles ~= nil, "suite or profiles module missing")
    check(not suite._headerResetButton:IsShown(), "global reset hides when all settings default")
    checkEqual(suite._headerResetButton:GetLabel(), "恢复全部默认", "suite reset label")
    check(not storage:HasAnyNonDefaultSettings(), "fresh reset should leave all settings default")

    local defaults = {
        windowAlpha = tonumber(ns.db.settings.windowAlpha),
        minimapAngle = tonumber(ns.db.settings.minimapAngle),
        autoBackup = ns.db.profiles.settings.autoBackup,
        maxBackups = tonumber(ns.db.profiles.settings.maxBackups),
    }
    check(defaults.autoBackup ~= nil and defaults.maxBackups ~= nil, "profiles settings defaults missing")
    check(math.abs(defaults.windowAlpha - 0.94) < 0.001, "suite windowAlpha default")
    checkEqual(defaults.maxBackups, 20, "profiles maxBackups default")

    ns.db.settings.windowAlpha = 0.5
    ns.db.settings.minimapAngle = 180
    ns.db.profiles.settings.autoBackup = not defaults.autoBackup
    ns.db.profiles.settings.maxBackups = defaults.maxBackups + 10
    check(lifecycle:SetFeatureEnabled("uielements", "uielements.zoneText", true) == true,
        "modify uielements before global reset")
    suite._settingsController:Sync()
    check(suite._headerResetButton:IsShown(), "global reset should show when any page differs from defaults")
    check(storage:HasAnyNonDefaultSettings() == true, "modified settings should be detected")

    suite._headerResetButton:GetScript("OnClick")(suite._headerResetButton)
    dialog = UI.confirmDialog
    check(dialog ~= nil and dialog:IsShown(), "global reset should open confirmation")
    check(dialog.message:GetText():find("所有页面", 1, true) ~= nil,
        "global reset confirmation should mention all pages")
    dialog.confirm:GetScript("OnClick")(dialog.confirm)
    stub.FlushTimers()

    check(math.abs(tonumber(ns.db.settings.windowAlpha) - defaults.windowAlpha) < 0.001,
        "global reset should restore suite windowAlpha")
    checkEqual(tonumber(ns.db.settings.minimapAngle), defaults.minimapAngle,
        "global reset should restore suite minimapAngle")
    checkEqual(ns.db.profiles.settings.autoBackup, defaults.autoBackup,
        "global reset should restore custom profile control")
    checkEqual(tonumber(ns.db.profiles.settings.maxBackups), defaults.maxBackups,
        "global reset should restore profiles backup limit")
    checkEqual(uie.settings.enabled["uielements.zoneText"], false,
        "global reset should restore module feature defaults")
    check(not storage:HasAnyNonDefaultSettings(), "global reset should clear all non-default settings")
    check(not suite._headerResetButton:IsShown(), "global reset button should hide after reset")
    UI:OpenTab("overview")
end)

local function FinishCollectionBuild(ns, Collection)
    for _ = 1, 40 do
        if Collection:IsReady() then
            return true
        end
        stub.FlushTimers()
    end
    return Collection:IsReady()
end

local function InstallCollectionFixtures()
    local ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
    _G.__collectionFixtures.mounts = {
        [11] = {
            name = "Test Mount A",
            collected = true,
            sourceType = _G.Enum.MountSourceType.Raid,
            source = "Drops from Test Boss",
            spellID = 1011,
            icon = ICON,
        },
        [12] = {
            name = "Test Mount B",
            collected = false,
            sourceType = _G.Enum.MountSourceType.Vendor,
            source = "Sold by Test Vendor",
            spellID = 1012,
            icon = ICON,
        },
    }
    _G.__collectionFixtures.pets = {
        [3] = {
            name = "Test Pet A",
            collected = false,
            sourceText = "Quest: Test Quest",
            description = "A test pet",
            icon = ICON,
        },
        [4] = {
            name = "Test Pet B",
            collected = true,
            sourceText = "Vendor: Test",
            icon = ICON,
        },
    }
    _G.__collectionFixtures.toys = {
        [501] = {
            name = "Test Toy A",
            collected = true,
            quality = 3,
            icon = ICON,
        },
        [502] = {
            name = "Test Toy B",
            collected = false,
            quality = 2,
            icon = ICON,
        },
    }
    _G.__collectionFixtures.transmog = {
        categories = {
            [1] = {
                -- Retail-shaped category result: info objects with visualID/isCollected.
                { visualID = 71, isCollected = true },
                { visualID = 72, isCollected = false },
            },
        },
        appearances = {
            [71] = {
                -- No direct source tables; fall back to itemModifiedAppearanceIDs.
                modIDs = { 7101, 7102 },
            },
            [72] = {
                sources = {
                    {
                        -- Retail-like minimal source: metadata must be hydrated
                        -- through GetAppearanceSourceInfo(sourceID).
                        sourceID = 7102,
                        sourceType = _G.Enum.TransmogCollectionSource.Vendor,
                        isCollected = false,
                        isValidSourceForPlayer = true,
                        playerCanCollect = true,
                        meetsTransmogPlayerCondition = true,
                    },
                },
            },
        },
        sourceInfos = {
            [7101] = {
                icon = 134400,
                itemLink = "|cffa335ee|Hitem:601::::::::80:::::::|h[Test Source A]|h|r",
                sourceType = _G.Enum.TransmogCollectionSource.Raid,
                isCollected = true,
                category = 1,
            },
            [7102] = {
                icon = 134400,
                itemLink = "|cffa335ee|Hitem:602::::::::80:::::::|h[Test Source A Alt]|h|r",
                sourceType = _G.Enum.TransmogCollectionSource.Vendor,
                isCollected = false,
                category = 1,
            },
        },
    }
end

local function ClearCollectionFixtures()
    _G.__collectionFixtures.mounts = {}
    _G.__collectionFixtures.pets = {}
    _G.__collectionFixtures.toys = {}
    _G.__collectionFixtures.transmog = { categories = {}, appearances = {}, sourceInfos = {} }
end

test("collection catalog builds from client APIs and filters", function()
    local ns = hostNS
    local Collection = ns.Collection
    check(type(Collection) == "table", "collection service missing")
    local service = ns.Services:Get("collection")
    check(type(service) == "table" and type(service.Query) == "function", "collection service not registered")
    check(ns.Registry:GetModule("collection") ~= nil, "collection module missing")

    InstallCollectionFixtures()
    local oldItemInfo = C_Item.GetItemInfo
    C_Item.GetItemInfo = function(item)
        local id = type(item) == "number" and item or tonumber(tostring(item):match("item:(%d+)")) or tonumber(item) or 1
        local expansionID = id >= 600 and 9 or 10
        return "Test Item " .. tostring(id),
            string.format("|cff0070dd|Hitem:%d::::::::80:::::::|h[Test Item]|h|r", id),
            3, 10, 1, "Armor", "Cloth", 1, "", 134400, 0, 4, 0, 1, expansionID, 0, false
    end
    local ok, err = xpcall(function()
        ns.db.data.collection = nil
        Collection:ResetForTest()
        Collection:Configure({ history = true, includeTransmog = true, notify = false })
        Collection:Rebuild()
        check(FinishCollectionBuild(ns, Collection), "collection build should finish")

        local summary = Collection:GetSummary()
        checkEqual(summary.total, 8, "collection total count")
        checkEqual(summary.collected, 4, "collection collected count")
        checkEqual(summary.uncollected, 4, "collection uncollected count")
        check(math.abs(summary.percent - 0.5) < 0.001, "collection overall percent")
        checkEqual(summary.byKind.mount.total, 2, "mount total")
        checkEqual(summary.byKind.pet.total, 2, "pet total")
        checkEqual(summary.byKind.toy.total, 2, "toy total")
        checkEqual(summary.byKind.transmog.total, 2, "transmog total")
        checkEqual(summary.newTotal, 0, "first baseline should not mark patch additions")
        checkEqual(#Collection:GetRecent(), 0, "first baseline should not fill recent history")

        local store = ns.db.data.collection
        check(type(store) == "table" and type(store.snapshot) == "table", "collection snapshot missing")
        check(store.snapshot.initialized == true, "snapshot should be initialized")
        check(type(store.snapshot.known.mount) == "string" and store.snapshot.known.mount ~= "",
            "snapshot known mount IDs should be encoded")
        local decoded = Collection._DecodeIDs(Collection._EncodeIDs({ 12, 3, 3, 7 }))
        check(decoded[3] and decoded[7] and decoded[12] and not decoded[1],
            "snapshot ID encoding should round-trip")
        local legacyDecoded = Collection._DecodeIDs("12,3,4")
        check(legacyDecoded[12] and legacyDecoded[15] and legacyDecoded[19],
            "legacy delta snapshot strings should still decode")
        check(Collection:GetEntry("mount:11").searchBlob == nil,
            "collection entries should not retain per-entry search blobs")
        local raidSearch = Collection:Query({ text = string.lower(Collection:GetSourceLabel("raid")) })
        check(#raidSearch >= 1, "text search should match derived source labels")
        check(Collection:GetEntry("mount:11").sourceKey == "raid", "mount source type should normalize to raid")
        check(Collection:GetEntry("mount:12").sourceKey == "vendor", "mount source type should normalize to vendor")
        local transmog71 = Collection:GetEntry("transmog:71")
        check(transmog71 ~= nil and transmog71.collected == true,
            "transmog appearance collection should aggregate sources")
        checkEqual(transmog71.sourceCount, 2, "transmog source count")
        check(transmog71.sourceKey == "raid", "transmog primary source should prefer raid")
        checkEqual(transmog71.expansionKey, "9", "transmog expansion should come from source item")
        checkEqual(transmog71.name, "Test Source A", "transmog entry name should come from source item link")
        checkEqual(transmog71.itemID, 601, "transmog entry itemID should come from source item link")
        checkEqual(transmog71.icon, 134400, "transmog entry icon should come from appearance source info")
        local transmog72 = Collection:GetEntry("transmog:72")
        check(transmog72 ~= nil, "second transmog entry missing")
        checkEqual(transmog72.name, "Test Source A Alt",
            "transmog metadata should hydrate from GetAppearanceSourceInfo")
        checkEqual(transmog72.itemID, 602, "hydrated transmog itemID")
        checkEqual(transmog72.icon, 134400, "hydrated transmog icon")

        checkEqual(#Collection:Query({}), 8, "query all entries")
        checkEqual(#Collection:Query({ kind = "mount" }), 2, "query mount kind")
        local search = Collection:Query({ text = "Mount A" })
        checkEqual(#search, 1, "query text search")
        checkEqual(search[1].key, "mount:11", "query text result")
        local missing = Collection:Query({ status = "uncollected" })
        checkEqual(#missing, 4, "query uncollected status")
        local raid = Collection:Query({ source = "raid" })
        checkEqual(#raid, 2, "query source filter")
        local expansion = Collection:Query({ expansion = "9" })
        checkEqual(#expansion, 2, "query expansion filter")
        local random = Collection:RandomUncollected()
        check(random ~= nil and random.collected == false, "random uncollected should return a missing entry")

        -- Data resolver regressions for retail API signatures.
        local UI = ns.UI
        local numericIconItem = UI.Data.Item(777777)
        checkEqual(numericIconItem.icon, 134400,
            "Data.Item should keep numeric itemTexture fileIDs")
        local fallbackTransmog = UI.Data.Transmog(0, {
            name = "Test Appearance Name",
            icon = 134400,
            quality = 4,
        })
        checkEqual(fallbackTransmog.name, "Test Appearance Name",
            "zero-ID transmog fallback should keep provided name")
        checkEqual(fallbackTransmog.icon, 134400,
            "zero-ID transmog fallback should keep provided icon")
        local toyOwned = UI.Data.Toy(501)
        check(toyOwned.collected == true and toyOwned.quality == 3, "Data.Toy should use IsToyOwned and itemQuality")
        local toyMissing = UI.Data.Toy(502)
        check(toyMissing.collected == false, "Data.Toy unowned toy must not be marked collected")
        local mountOwned = UI.Data.Mount(11)
        check(mountOwned.collected == true and mountOwned.spellID == 1011, "Data.Mount collected signature")
        local mountMissing = UI.Data.Mount(12)
        check(mountMissing.collected == false, "Data.Mount uncollected signature")

        -- Targets.
        check(Collection:SetTarget("mount:12", true) == true, "set target")
        check(Collection:IsTarget("mount:12") == true, "target lookup")
        local targetResults = Collection:Query({ status = "targets" })
        checkEqual(#targetResults, 1, "query targets")
        checkEqual(targetResults[1].key, "mount:12", "query target key")
        checkEqual(#Collection:GetTargets(), 1, "get targets")

        -- Newly collected detection via snapshot diff.
        local notified
        Collection:SetNewCollectedHandler(function(entries)
            notified = entries
        end)
        _G.__collectionFixtures.mounts[12].collected = true
        Collection:Rebuild("mount")
        check(Collection:IsReady(), "single kind rebuild should finish")
        local recent = Collection:GetRecent()
        checkEqual(#recent, 1, "newly collected entry should be added to recent")
        checkEqual(recent[1].key, "mount:12", "recent entry key")
        check(notified ~= nil and #notified == 1 and notified[1].key == "mount:12",
            "new collected handler should receive entry")
        checkEqual(Collection:GetSummary().collected, 5, "collected count after new entry")

        -- Patch additions via snapshot interface diff.
        store.snapshot.interface = 120106
        store.snapshot.build = "12.1.6:70000"
        _G.__collectionFixtures.toys[503] = {
            name = "Test Toy C",
            collected = false,
            quality = 3,
            icon = 134400,
        }
        Collection:Rebuild("toy")
        check(Collection:IsReady(), "toy refresh should finish")
        checkEqual(Collection:GetEntry("toy:503").isNew, true, "added toy should be flagged as new")
        checkEqual(Collection:GetEntry("toy:501").isNew, false, "existing toy should not be flagged as new")
        checkEqual(Collection:GetSummary().newTotal, 1, "new total after patch addition")
        local newResults = Collection:Query({ status = "new" })
        checkEqual(#newResults, 1, "query new status")
        checkEqual(newResults[1].key, "toy:503", "query new result")
        check(type(store.snapshot.newIDs.toy) == "string" and store.snapshot.newIDs.toy ~= "",
            "patch new IDs should be persisted")

        -- Clear recent history keeps targets and snapshots.
        local removed = Collection:ClearRecent()
        check(removed >= 1, "clear recent should report removed count")
        checkEqual(#Collection:GetRecent(), 0, "recent cleared")
        check(Collection:IsTarget("mount:12"), "clear recent keeps targets")
        check(Collection:GetEntry("toy:503") ~= nil, "clear recent keeps catalog")

        -- Toggle transmog inclusion.
        Collection:Configure({ includeTransmog = false })
        Collection:Rebuild()
        check(FinishCollectionBuild(ns, Collection), "build without transmog should finish")
        checkEqual(Collection:GetSummary().byKind.transmog.built, false, "transmog disabled in summary")
        checkEqual(Collection:GetSummary().total, 7, "total without transmog")
        checkEqual(#Collection:Query({ kind = "transmog" }), 0, "no transmog entries when disabled")
        Collection:Configure({ includeTransmog = true })
        Collection:Rebuild()
        check(FinishCollectionBuild(ns, Collection), "build with transmog should finish")
        checkEqual(Collection:GetSummary().total, 9, "total with transmog restored")
        checkEqual(#Collection:Query({ kind = "transmog" }), 2, "transmog entries restored")
    end, debug.traceback)
    C_Item.GetItemInfo = oldItemInfo
    if not ok then
        ClearCollectionFixtures()
        error(err, 0)
    end
end)

test("virtual list only creates visible rows and rebinds on scroll", function()
    local UI = hostNS.UI
    local parent = CreateFrame("Frame", nil, _G.UIParent)
    local list = UI:CreateList(parent, {
        virtual = true,
        overscan = 1,
        rowHeight = 30,
        rowWidth = 300,
        rightInset = 10,
        onBind = function(row, entry)
            row.boundName = entry and entry.name or ""
        end,
    })
    local entries = {}
    for index = 1, 5000 do
        entries[index] = { key = index, name = "Entry " .. tostring(index) }
    end
    list:SetData(entries)
    check(list.virtual == true, "virtual list flag missing")
    check(#list.rows <= 16, "virtual list should pool only visible rows, got " .. tostring(#list.rows))
    checkEqual(list:GetEntryCount(), 5000, "virtual list entry count")
    checkEqual(list.rows[1]._entry.key, 1, "virtual list first row")
    checkEqual(list.rows[1].boundName, "Entry 1", "virtual list first bind")
    list.scroll:SetVerticalScroll(30 * 100)
    stub.FireScript(list.scroll, "OnVerticalScroll")
    checkEqual(list.rows[1]._entry.key, 101, "virtual list should rebind rows on scroll")
    checkEqual(list.rows[1].boundName, "Entry 101", "virtual list scrolled bind")
    check(#list.rows <= 16, "virtual list should not grow rows after scroll")
    list:SetData({ { key = 1, name = "Only" } })
    checkEqual(list:GetEntryCount(), 1, "virtual list filtered count")
    checkEqual(list.rows[1]._entry.key, 1, "virtual list filtered first row")
    check(list.rows[2]:IsShown() == false, "virtual list stale pool rows should hide")
    list:ResetScroll()
    checkEqual(list.scroll:GetVerticalScroll(), 0, "virtual list reset scroll")
end)

test("collection overview and catalog views render and interact", function()
    local ns = hostNS
    local UI = ns.UI
    local Collection = ns.Collection
    local module = ns.Registry:GetModule("collection")
    check(module ~= nil, "collection module missing")
    local lifecycle = ns.Lifecycle
    local ok, err = xpcall(function()
        InstallCollectionFixtures()
        ns.db.data.collection = nil
        Collection:ResetForTest()
        Collection:Configure({ history = true, includeTransmog = true, notify = false })
        lifecycle:SetFeatureEnabled("collection", "collection.history", true)
        Collection:Rebuild()
        check(FinishCollectionBuild(ns, Collection), "collection build for views should finish")

        local overviewView = module.views[1]
        local catalogView = module.views[2]
        check(overviewView ~= nil and catalogView ~= nil, "collection views missing")
        local ctx = module._viewContext
        check(ctx ~= nil, "collection view context missing")

        local overview = CreateFrame("Frame", nil, _G.UIParent)
        overviewView.create(overview, ctx)
        overviewView.refresh(overview, ctx)
        check(overview.percentText ~= nil and overview.progressBar ~= nil, "overview summary controls missing")
        check(overview.percentText:GetText() ~= "—", "overview should show completion percent")
        check(overview.countsText:GetText():find("/", 1, true) ~= nil, "overview counts text")
        check(overview.recentList ~= nil and overview.targetList ~= nil, "overview lists missing")
        check(overview.categoryRows.mount.countLabel:GetText():find("/", 1, true) ~= nil,
            "overview mount category counts")
        check(overview.categoryRows.transmog.countLabel:GetText() ~= "—",
            "overview transmog category counts")
        overview.randomButton:GetScript("OnClick")(overview.randomButton)
        check(overview.randomLabel:GetText() ~= "" and overview.randomTargetButton:IsShown(),
            "random missing should display a suggestion")
        check(overview.recentList:GetEntryCount() == #Collection:GetRecent(), "overview recent list count")
        check(overview.targetList:GetEntryCount() == #Collection:GetTargets(), "overview target list count")
        check(overview.recentList.virtual == true, "overview recent list should use virtualized rows")
        check(overview.targetList.virtual == true, "overview target list should use virtualized rows")
        local _, _, _, targetCountX = overview.targetCount:GetPoint(1)
        checkEqual(targetCountX, -128, "overview target count should clear the random button")
        checkEqual(overview.randomButton:GetWidth(), 100, "overview random button width")
        check(type(overview.recentList.scroll:GetScript("OnVerticalScroll")) == "function",
            "virtual recent list should bind OnVerticalScroll")
        check(overview.recentList.scroll:GetScript("OnScroll") == nil,
            "virtual list must not use nonexistent OnScroll handler")

        local catalog = CreateFrame("Frame", nil, _G.UIParent)
        catalogView.create(catalog, ctx)
        catalogView.refresh(catalog, ctx)
        check(catalog.search ~= nil and catalog.list ~= nil, "catalog controls missing")
        check(catalog.list.virtual == true, "catalog list should use virtualized rows")
        check(type(catalog.list.scroll:GetScript("OnVerticalScroll")) == "function",
            "virtual catalog list should bind OnVerticalScroll")
        check(catalog.list.scroll:GetScript("OnScroll") == nil,
            "catalog list must not use nonexistent OnScroll handler")
        checkEqual(catalog.clearButton:GetWidth(), 30,
            "catalog clear button should fit its × label")
        local hasDataInfo=false
        for _, control in ipairs(module.controls or {}) do
            if control.type == "info" and tostring(control.name or control.description or ""):find("Collection data", 1, true) then
                hasDataInfo=true
            end
        end
        check(hasDataInfo == false, "collection settings should not show the data hint block")
        check(catalog.list:GetEntryCount() == 8, "catalog should list all entries")
        check(catalog.summaryLabel:GetText():find("8", 1, true) ~= nil, "catalog summary shows count")
        local rowWidth = UI.Style.spacing.contentWidth or 948
        checkEqual(catalog.list.rowWidth, rowWidth - 24, "catalog list should fill content width minus gutter")

        catalog.search:SetText("Mount A")
        stub.FlushTimers()
        checkEqual(catalog.list:GetEntryCount(), 1, "catalog search should filter rows")
        checkEqual(catalog.list.rows[1]._entry.key, "mount:11", "catalog search result row")
        catalog.search:SetText("")
        stub.FlushTimers()
        checkEqual(catalog.list:GetEntryCount(), 8, "catalog search clear should restore rows")

        local state = catalog._collectionState
        state.status = "uncollected"
        catalog._applyFilter()
        checkEqual(catalog.list:GetEntryCount(), Collection:GetSummary().uncollected,
            "catalog uncollected filter")
        local row = catalog.list.rows[1]
        local entry = row._entry
        check(entry ~= nil, "catalog row entry missing")
        local wasTarget = Collection:IsTarget(entry.key)
        row.targetButton:GetScript("OnClick")(row.targetButton)
        check(Collection:IsTarget(entry.key) ~= wasTarget, "catalog target toggle should update service")
        row = catalog.list.rows[1]
        if row and row._entry and row._entry.key == entry.key then
            row.targetButton:GetScript("OnClick")(row.targetButton)
            check(Collection:IsTarget(entry.key) == wasTarget, "catalog target toggle should toggle back")
        end

        catalog.clearButton:GetScript("OnClick")(catalog.clearButton)
        checkEqual(catalog._collectionState.status, "all", "clear filters resets status")
        checkEqual(catalog._collectionState.text, "", "clear filters resets search")
        checkEqual(catalog.list:GetEntryCount(), 8, "clear filters restores rows")

        -- Verify row binding populates badges and metadata.
        local boundRow = catalog.list.rows[1]
        check(boundRow.nameLabel ~= nil and boundRow.nameLabel:GetText() ~= "", "catalog row name")
        check(boundRow.statusBadge ~= nil and boundRow.statusBadge.label:GetText() ~= "", "catalog row badge")
        check(boundRow.metaLabel:GetText():find("·", 1, true) ~= nil, "catalog row meta")
        check(boundRow.iconButtons ~= nil and next(boundRow.iconButtons) ~= nil, "catalog row icon button")

        -- Feature options apply live.
        local feature = module.featuresByID["collection.history"]
        lifecycle:SetFeatureOption(module, feature, "includeTransmog", false)
        check(FinishCollectionBuild(ns, Collection), "build after disabling transmog should finish")
        check(Collection:GetOptions().includeTransmog == false, "includeTransmog option applied")
        check(Collection:GetSummary().byKind.transmog.built == false, "transmog option updates catalog")
        lifecycle:SetFeatureOption(module, feature, "includeTransmog", true)
        check(FinishCollectionBuild(ns, Collection), "build after enabling transmog should finish")
        check(Collection:GetSummary().byKind.transmog.built == true, "transmog option restores catalog")
        lifecycle:SetFeatureOption(module, feature, "notify", true)
        check(Collection:GetOptions().notify == true, "notify option applied")
        lifecycle:SetFeatureOption(module, feature, "notify", false)

        check(lifecycle:SetFeatureEnabled("collection", "collection.history", false) == true,
            "disable collection history feature")
        check(Collection:GetOptions().history == false, "history option off after disable")
        check(lifecycle:SetFeatureEnabled("collection", "collection.history", true) == true,
            "enable collection history feature")
        check(Collection:GetOptions().history == true, "history option on after enable")
        check(FinishCollectionBuild(ns, Collection), "collection build after feature re-enable")
    end, debug.traceback)
    ClearCollectionFixtures()
    lifecycle:SetFeatureEnabled("collection", "collection.history", true)
    Collection:ResetForTest()
    ns.db.data.collection = nil
    if not ok then
        error(err, 0)
    end
end)

test("diagnostics logs threshold breaches with cooldown and reset", function()
    local ns = hostNS
    local D = ns.Diagnostics
    check(type(D) == "table", "diagnostics module missing")
    local service = ns.Services:Get("diagnostics")
    check(type(service) == "table" and type(service.GetStatus) == "function",
        "diagnostics service not registered")
    local savedErrors = ns.db.perfLog
    ns.db.perfLog = {}
    local oldFrame = D.thresholds.frameMs
    local oldFrameSevere = D.thresholds.frameSevereMs
    local oldEvent = D.thresholds.eventMs
    local oldCooldown = D.thresholds.cooldownSec
    local oldMax = D.thresholds.maxLogsPerSession
    local oldMemory = D.thresholds.memoryLuaKB
    local oldGrowth = D.thresholds.memoryGrowthKB
    D:Reset()
    local ok, err = xpcall(function()
        D:AfterEvent("UNIT_AURA", "test", 25)
        checkEqual(#ns.db.perfLog, 1, "event threshold should log")
        local entry = ns.db.perfLog[1]
        checkEqual(entry.label, "perf:event", "event log label")
        check(entry.message:find("UNIT_AURA", 1, true) ~= nil, "event log message includes event")
        check(entry.message:find("handlerMs=25", 1, true) ~= nil, "event log message includes duration")
        check(type(entry.time) == "number" and entry.time > 0, "error log should record timestamp")
        checkEqual(entry.interface, 120107, "error log should record interface")
        checkEqual(entry.inCombat, false, "error log should record combat state")
        D:AfterEvent("UNIT_AURA", "test", 30)
        checkEqual(#ns.db.perfLog, 1, "cooldown should suppress duplicate threshold log")
        D:AfterEvent("PLAYER_LOGIN", "owner", 25)
        checkEqual(#ns.db.perfLog, 2, "different event key should log")

        D:AfterTimer("mod:feature:ticker(1s)", 30)
        checkEqual(ns.db.perfLog[1].label, "perf:timer", "timer log label")
        D:AfterListSetData("large", 1000, false, 5, 1000)
        checkEqual(ns.db.perfLog[1].label, "perf:list", "list log label")
        check(ns.db.perfLog[1].message:find("virtual=false", 1, true) ~= nil,
            "non-virtual large list message")
        D:AfterListSetData("slow", 10, true, 30, 12)
        check(ns.db.perfLog[1].message:find("list=slow", 1, true) ~= nil, "slow list message")
        D:AfterCollectionSlice("transmog", 30, 500)
        checkEqual(ns.db.perfLog[1].label, "perf:collection.slice", "collection slice label")
        D:AfterCollectionQuery(40, 5000, 100, "expansion")
        checkEqual(ns.db.perfLog[1].label, "perf:collection.query", "collection query label")
        D:AfterSnapshot(60, { "transmog" })
        checkEqual(ns.db.perfLog[1].label, "perf:snapshot", "snapshot label")
        D:AfterCollectionBuild({
            totalMs = 16000,
            frames = 100,
            maxSliceMs = 30,
            snapshotMs = 60,
            entries = { mount = 1, pet = 1, toy = 1, transmog = 5000 },
        })
        checkEqual(ns.db.perfLog[1].label, "perf:collection.build", "collection build label")
        check(ns.db.perfLog[1].message:find("transmog:5000", 1, true) ~= nil,
            "collection build message includes entry counts")

        D:Reset()
        D.thresholds.frameMs = 50
        D.thresholds.frameSevereMs = 1000
        local frameLogsBefore = #ns.db.perfLog
        D:OnUpdate(0.12)
        checkEqual(#ns.db.perfLog, frameLogsBefore,
            "unattributed 120ms client hitch should not log a frame spike")
        D.thresholds.eventMs = 999
        D:AfterEvent("HITCH_TEST", "diag", 20)
        D:OnUpdate(0.12)
        checkEqual(ns.db.perfLog[1].label, "perf:frame", "attributed frame spike label")
        check(ns.db.perfLog[1].message:find("frameMs=120", 1, true) ~= nil,
            "frame spike message duration")
        D.thresholds.cooldownSec = 0
        D:OnUpdate(1.2)
        checkEqual(ns.db.perfLog[1].label, "perf:frame", "severe frame spike label")
        check(ns.db.perfLog[1].message:find("frameMs=1200", 1, true) ~= nil,
            "severe frame spike message duration")

        D:Reset()
        ns.db.perfLog = {}
        D.thresholds.eventMs = 12
        D.thresholds.memoryLuaKB = 300000
        D.thresholds.memoryGrowthKB = 1000
        D:CheckMemory(5000, 0)
        checkEqual(#ns.db.perfLog, 0, "initial memory baseline should not log")
        D:CheckMemory(7000, 0)
        checkEqual(ns.db.perfLog[1].label, "perf:memory", "memory growth threshold label")
        check(ns.db.perfLog[1].message:find("deltaKB=2000", 1, true) ~= nil,
            "memory growth message delta")
        local memoryLogs = #ns.db.perfLog
        D:CheckMemory(7100, 0)
        checkEqual(#ns.db.perfLog, memoryLogs,
            "memory growth baseline should rebase after logging")
        D:CheckMemory(4000, 0)
        D:CheckMemory(1200, 0)
        checkEqual(#ns.db.perfLog, memoryLogs,
            "GC dips below a rebased high-water baseline should not log")
        D:CheckMemory(8200, 0)
        checkEqual(#ns.db.perfLog, memoryLogs + 1,
            "new growth above the high-water baseline should log once")
        local memoryLogs2 = #ns.db.perfLog
        D:CheckMemory(8300, 0)
        D:CheckMemory(4000, 0)
        D:CheckMemory(5000, 0)
        checkEqual(#ns.db.perfLog, memoryLogs2,
            "rebased growth and GC sawtooth should not spam next samples")

        local logged = D:GetStatus().logged
        D.thresholds.maxLogsPerSession = logged
        local before = #ns.db.perfLog
        D:AfterTimer("mod:feature:other", 99)
        checkEqual(#ns.db.perfLog, before, "max logs per session should cap output")
        D:Reset()
        checkEqual(D:GetStatus().logged, 0, "reset clears logged count")
        D.thresholds.cooldownSec = 0
        D.thresholds.maxLogsPerSession = oldMax
        D:AfterTimer("mod:feature:other", 99)
        checkEqual(#ns.db.perfLog, before + 1, "logging resumes after reset")
        check(type(D:GetStatus().maxFrameMs) == "number" and type(D:GetStatus().luaKB) == "number",
            "status fields missing")
    end, debug.traceback)
    D.thresholds.frameMs = oldFrame
    D.thresholds.frameSevereMs = oldFrameSevere
    D.thresholds.eventMs = oldEvent
    D.thresholds.cooldownSec = oldCooldown
    D.thresholds.maxLogsPerSession = oldMax
    D.thresholds.memoryLuaKB = oldMemory
    D.thresholds.memoryGrowthKB = oldGrowth
    D:Reset()
    ns.db.perfLog = savedErrors
    if not ok then
        error(err, 0)
    end
end)

test("macro catalog and macro list lay out two-line rows and multiline details", function()
    local UI = hostNS.UI
    local macNS = _G.__addonNS["WarbandMate_Macros"]
    check(macNS and macNS.CatalogView and macNS.Views, "macro companion views missing")
    local L = macNS.L
    local module = hostNS.Registry:GetModule("macros")
    check(module and module._viewContext, "macro module context missing")

    local function collectDescendants(root, predicate, out)
        out = out or {}
        for _, region in ipairs(root.regions or {}) do
            if predicate(region) then
                out[#out + 1] = region
            end
        end
        for _, child in ipairs(root.children or {}) do
            if predicate(child) then
                out[#out + 1] = child
            end
            collectDescendants(child, predicate, out)
        end
        return out
    end

    local function findLabel(root, needle, exact)
        local matches = collectDescendants(root, function(widget)
            if widget._type ~= "FontString" then
                return false
            end
            local text = tostring(widget:GetText() or "")
            if exact then
                return text == needle
            end
            return text:find(needle, 1, true) ~= nil
        end)
        return matches[1]
    end

    local function findRow(root, text)
        local label = findLabel(root, text, true)
        check(label ~= nil, "macro row label missing: " .. text)
        local row = label:GetParent()
        check(row ~= nil and row.scripts and row.scripts.OnClick, "macro row button missing: " .. text)
        return row, label
    end

    local function topY(widget)
        local _, _, _, _, y = widget:GetPoint(1)
        return tonumber(y) or 0
    end

    local page = CreateFrame("Frame", nil, _G.UIParent)
    macNS.CatalogView.Create(page, module._viewContext)

    local expectedRowHeight = UI.Style.sizes.rowPitchDouble or 46
    local dkRow, dkName = findRow(page, "死骑一键爆发")
    checkEqual(dkRow:GetHeight(), expectedRowHeight, "macro catalog uses two-line row pitch")
    checkEqual(topY(dkName), -7, "macro catalog row name offset")
    local dkDesc
    for _, region in ipairs(dkRow.regions or {}) do
        if region._type == "FontString" and region ~= dkName then
            dkDesc = region
        end
    end
    check(dkDesc ~= nil, "macro catalog row description label missing")
    checkEqual(topY(dkDesc), -25, "macro catalog row description offset")
    check(topY(dkDesc) <= topY(dkName) - 15, "macro catalog two-line row text should not overlap")
    check(dkDesc:GetText():find("爆发 · 饰品 + 当前专精主要爆发技能", 1, true) ~= nil,
        "macro catalog row should summarize description instead of raw command text")
    check(dkDesc:GetText():find("#showtooltip", 1, true) == nil,
        "macro catalog list should not render raw macro commands")

    stub.FireScript(dkRow, "OnClick")

    local scrollFrames = collectDescendants(page, function(widget)
        return widget._type == "ScrollFrame" and widget.name == "WarbandMateMacroCatalogDetailScroll"
    end)
    local detailScroll = scrollFrames[1]
    check(detailScroll ~= nil, "macro catalog detail scroll frame missing")
    local detailContent = detailScroll:GetScrollChild()
    check(detailContent ~= nil, "macro catalog detail content missing")

    local detailTitle = findLabel(detailContent, "死骑一键爆发", true)
    local bodyLabel = findLabel(detailContent, "#showtooltip")
    local bodyBox = bodyLabel and bodyLabel:GetParent()
    local descLabel = findLabel(detailContent, "饰品 + 当前专精主要爆发技能")
    local bodyHeading = findLabel(detailContent, L.WM_MAC_CAT_BODY, true)
    local tagsHeading = findLabel(detailContent, L.WM_MAC_CAT_TAGS, true)
    local tagsValue = findLabel(detailContent, "职业：死亡骑士")
    local notesHeading = findLabel(detailContent, L.WM_MAC_CAT_NOTES, true)
    local notesValue = findLabel(detailContent, "冰霜/邪恶/鲜血按已学会技能触发。", true)
    local nameHeading = findLabel(detailContent, "宏名称", true)
    local nameValue = findLabel(detailContent, "WM 死骑爆发", true)
    check(detailTitle and bodyLabel and bodyBox and descLabel and bodyHeading
        and tagsHeading and tagsValue and notesHeading and notesValue and nameHeading and nameValue,
        "macro catalog detail labels missing")

    local bodyBoxY = topY(bodyBox)
    local bodyBoxHeight = bodyBox:GetHeight()
    checkEqual(topY(detailTitle), -12, "macro catalog detail title offset")
    check(topY(descLabel) < topY(detailTitle), "detail description should follow title")
    check(topY(bodyHeading) < topY(descLabel), "detail body heading should follow description")
    check(bodyBoxY < topY(bodyHeading), "detail body box should follow body heading")
    check(bodyBoxHeight >= 6 * 16 + 16, "macro body box should reserve height for all command lines")
    check(topY(tagsHeading) <= bodyBoxY - bodyBoxHeight,
        "usable-by heading should sit below the macro body box")
    check(topY(tagsValue) < topY(tagsHeading), "usable-by value should follow its heading")
    check(topY(notesHeading) < topY(tagsValue), "notes heading should follow usable-by value")
    check(topY(notesValue) < topY(notesHeading), "notes value should follow notes heading")
    check(topY(nameHeading) < topY(notesValue), "macro name heading should follow notes")
    check(topY(nameValue) < topY(nameHeading), "macro name value should follow its heading")
    check(detailContent:GetHeight() > -topY(nameValue),
        "detail content height should include the whole stacked layout")

    local longRow = findRow(page, "一键排时光本")
    stub.FireScript(longRow, "OnClick")
    check(bodyLabel:GetText():find("/run C_AddOns.LoadAddOn", 1, true) ~= nil,
        "long macro command should render in detail body")
    local wrappedBoxHeight = bodyBox:GetHeight()
    check(wrappedBoxHeight > 2 * 16 + 16,
        "long macro command line should wrap onto multiple lines")
    check(topY(tagsHeading) <= topY(bodyBox) - wrappedBoxHeight,
        "usable-by heading should follow wrapped macro body height")

    local listPage = CreateFrame("Frame", nil, _G.UIParent)
    macNS.Views.CreateMacroList(listPage, {
        module = {
            db = {
                data = {
                    library = {
                        { name = "Library Macro", body = "#showtooltip\n/cast Test Spell" },
                    },
                },
            },
        },
        Print = function() end,
        Copy = function() end,
    })
    local libRow, libName = findRow(listPage, "Library Macro")
    checkEqual(libRow:GetHeight(), expectedRowHeight, "macro list uses two-line row pitch")
    checkEqual(topY(libName), -7, "macro list row name offset")
    local libBody
    for _, region in ipairs(libRow.regions or {}) do
        if region._type == "FontString" and region ~= libName
            and region:GetText():find("#showtooltip", 1, true) then
            libBody = region
            break
        end
    end
    check(libBody ~= nil, "macro list row body preview missing")
    checkEqual(topY(libBody), -25, "macro list row body offset")
    check(topY(libBody) <= topY(libName) - 15, "macro list two-line row text should not overlap")
end)

test("no runtime errors recorded during load, login or UI actions", function()
    local errors = hostNS.db.errors or {}
    if #errors > 0 then
        local lines = {}
        for index, entry in ipairs(errors) do
            lines[#lines + 1] = string.format("#%d [%s] %s", index,
                tostring(entry.label or "?"), tostring(entry.message or ""))
        end
        error("runtime errors recorded:\n" .. table.concat(lines, "\n"), 0)
    end
    check(hostNS.ErrorLog.pending == nil or #hostNS.ErrorLog.pending == 0, "unflushed error log entries remain")
end)

-- Summary ---------------------------------------------------------------------

print("")
print(string.format("%d passed, %d failed", passed, #failures))
if #failures > 0 then
    for _, failure in ipairs(failures) do
        print("  FAILED: " .. failure.name)
    end
    io.stdout:flush()
    os.exit(1)
end
print("All v2 tests passed")
io.stdout:flush()
os.exit(0)
