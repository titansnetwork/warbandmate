local addonName, ns = ...

-- Localization-free runtime services -----------------------------------------
local Services = {}
ns.Services = Services
Services.registry = {}

function Services:Register(name, version, service)
    if type(name) ~= "string" or name == "" or type(service) ~= "table" then
        return false, "invalid service"
    end
    self.registry[name] = {
        name = name,
        version = tonumber(version) or 1,
        api = service,
    }
    return true
end

function Services:GetEntry(name)
    return self.registry[name]
end

function Services:Get(name)
    local entry = self.registry[name]
    return entry and entry.api or nil
end

function Services:Has(name, minVersion)
    local entry = self.registry[name]
    if not entry then
        return false
    end
    if minVersion and entry.version < minVersion then
        return false
    end
    return true
end

function Services:CheckRequires(module, feature)
    local list = {}
    if module and module.requires then
        for _, req in ipairs(module.requires) do
            list[#list + 1] = req
        end
    end
    if feature and feature.requires then
        for _, req in ipairs(feature.requires) do
            list[#list + 1] = req
        end
    end
    for _, req in ipairs(list) do
        if type(req) == "table" and req.id then
            local ok = self:Has(req.id, req.min)
            if not ok and req.optional == false then
                return false, req.id
            end
        end
    end
    return true
end

-- Event bus -------------------------------------------------------------------
local Runtime = {}
ns.Runtime = Runtime
Runtime.eventHandlers = {}
Runtime.commands = {}
Runtime.commandOrder = {}
Runtime.commandAliases = {}
Runtime.registeredEvents = {}

local function IsValidEvent(event)
    if not event or event == "" then
        return false
    end
    if C_EventUtils and type(C_EventUtils.IsEventValid) == "function" then
        local ok, valid = pcall(C_EventUtils.IsEventValid, event)
        if ok and valid == false then
            return false
        end
    end
    return true
end

function Runtime:RegisterEvent(event, callback, owner)
    if not IsValidEvent(event) then
        return nil
    end
    local frame = ns.frame
    if frame and not self.registeredEvents[event] then
        local ok, err = pcall(frame.RegisterEvent, frame, event)
        if not ok then
            ns:LogError("event:register:" .. tostring(event), tostring(err))
            return nil
        end
        self.registeredEvents[event] = true
    end
    local handlers = self.eventHandlers[event]
    if not handlers then
        handlers = {}
        self.eventHandlers[event] = handlers
    end
    local entry = { event = event, callback = callback, owner = owner }
    handlers[#handlers + 1] = entry
    return entry
end

function Runtime:UnregisterEvent(entry)
    if type(entry) ~= "table" or not entry.event then
        return false
    end
    local handlers = self.eventHandlers[entry.event]
    if not handlers then
        return false
    end
    for index = #handlers, 1, -1 do
        if handlers[index] == entry then
            table.remove(handlers, index)
            break
        end
    end
    return true
end

function Runtime:DispatchEvent(event, ...)
    local handlers = self.eventHandlers[event]
    if not handlers or #handlers == 0 then
        return
    end
    local snapshot = {}
    for index = 1, #handlers do
        snapshot[index] = handlers[index]
    end
    local diagnostics = ns.Diagnostics
    for index = 1, #snapshot do
        local entry = snapshot[index]
        if entry and entry.callback then
            local label = entry.owner and ("event:" .. event .. ":" .. tostring(entry.owner)) or ("event:" .. event)
            local started = diagnostics and diagnostics:Now() or nil
            ns:SafeCall(label, entry.callback, event, ...)
            if diagnostics and started then
                diagnostics:AfterEvent(event, entry.owner, diagnostics:Now() - started)
            end
        end
    end
end

-- Commands --------------------------------------------------------------------
function Runtime:RegisterCommand(name, spec)
    if type(name) ~= "string" or name == "" then
        return false, "invalid command"
    end
    if self.commands[name] then
        return false, "command already registered: " .. name
    end
    spec = spec or {}
    spec.name = name
    spec.usage = spec.usage or ("/wbm " .. name)
    spec.help = spec.help or spec.usage
    self.commands[name] = spec
    self.commandOrder[#self.commandOrder + 1] = name
    for _, alias in ipairs(spec.aliases or {}) do
        self.commandAliases[alias] = name
    end
    return true
end

function Runtime:Trim(text)
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

function Runtime:HandleSlash(message)
    local text = self:Trim(message)
    local command, rest = text:match("^(%S*)%s*(.*)$")
    command = (command or ""):lower()
    if command == "" then
        if ns.UI then
            ns.UI:Toggle()
        end
        return
    end
    local resolved = self.commandAliases[command] or command
    local spec = self.commands[resolved]
    if not spec then
        ns:Print(ns.T("Unknown command: ", "未知命令：") .. command)
        self:PrintHelp()
        return
    end
    if spec.run then
        ns:SafeCall("cmd:" .. resolved, spec.run, rest, spec)
    end
end

function Runtime:PrintHelp()
    local lines = {}
    for _, name in ipairs(self.commandOrder) do
        local spec = self.commands[name]
        if spec and not spec.hidden and not spec.pageOpener then
            lines[#lines + 1] = string.format("%s - %s", spec.usage or ("/wbm " .. name), spec.help or "")
        end
    end
    lines[#lines + 1] = ns.T(
        "Page shortcuts: /wbm <page id> (full list in About > Command Reference, or use /wbm search).",
        "页面快捷命令：/wbm <页面ID>（完整列表见「关于 › 命令速查」，或使用 /wbm search 搜索）。")
    ns:Print(table.concat(lines, "\n"))
end

-- Storage defaults helper used by Registry -----------------------------------
function ns.Storage:InitDefaults(module)
    local settingsTable = self:GetModuleSettings(module)
    settingsTable.enabled = settingsTable.enabled or {}
    settingsTable.options = settingsTable.options or {}
    settingsTable.values = settingsTable.values or {}
    for _, feature in ipairs(module.features or {}) do
        if settingsTable.enabled[feature.id] == nil then
            settingsTable.enabled[feature.id] = feature.default and true or false
        end
        local opts = settingsTable.options[feature.id]
        if type(opts) ~= "table" then
            opts = {}
            settingsTable.options[feature.id] = opts
        end
        for _, option in ipairs(feature.options or {}) do
            if opts[option.key] == nil then
                opts[option.key] = option.default
            end
        end
    end
end

function ns.Storage:ResetModuleSettings(module)
    local settingsTable = self:GetModuleSettings(module)
    settingsTable.enabled = {}
    settingsTable.options = {}
    settingsTable.values = {}
    module.settings = settingsTable
    self:InitDefaults(module)
end

local PERSISTENT_CONTROL_TYPES = {
    boolean = true,
    slider = true,
    select = true,
    input = true,
}

local function SettingValuesEqual(left, right)
    if left == right then
        return true
    end
    local leftType, rightType = type(left), type(right)
    if leftType ~= rightType then
        return false
    end
    if leftType == "number" then
        return math.abs(left - right) <= 1e-6
    end
    if leftType ~= "table" then
        return false
    end
    for key, value in pairs(left) do
        if not SettingValuesEqual(value, right[key]) then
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

function ns.Storage:IsPersistentControl(control)
    if type(control) ~= "table" then
        return false
    end
    local ctype = control.type or "boolean"
    return PERSISTENT_CONTROL_TYPES[ctype] == true
end

function ns.Storage:GetControlCurrentValue(module, control)
    if type(control.get) == "function" then
        local ok, value = pcall(control.get, module)
        if ok then
            return value, true
        end
        return nil, false
    end
    local settings = module and module.settings or {}
    local values = settings.values or {}
    if control.key ~= nil and values[control.key] ~= nil then
        return values[control.key], true
    end
    return control.default, true
end

function ns.Storage:IsControlAtDefault(module, control)
    local current, ok = self:GetControlCurrentValue(module, control)
    if not ok then
        return false
    end
    return SettingValuesEqual(current, control.default)
end

function ns.Storage:IsModuleDefault(module)
    if type(module) ~= "table" then
        return true
    end
    local settings = self:GetModuleSettings(module)
    local enabled = settings.enabled or {}
    local optionsByFeature = settings.options or {}
    for _, feature in ipairs(module.features or {}) do
        local defaultEnabled = feature.default and true or false
        local currentEnabled = enabled[feature.id]
        if currentEnabled == nil then
            currentEnabled = defaultEnabled
        else
            currentEnabled = currentEnabled and true or false
        end
        if currentEnabled ~= defaultEnabled then
            return false
        end
        local options = optionsByFeature[feature.id] or {}
        for _, option in ipairs(feature.options or {}) do
            local current = options[option.key]
            if current == nil then
                current = option.default
            end
            if not SettingValuesEqual(current, option.default) then
                return false
            end
        end
    end
    for _, control in ipairs(module.controls or {}) do
        if control.key and self:IsPersistentControl(control) then
            if not self:IsControlAtDefault(module, control) then
                return false
            end
        end
    end
    return true
end

function ns.Storage:HasNonDefaultModuleSettings(module)
    return not self:IsModuleDefault(module)
end

function ns.Storage:HasAnyNonDefaultSettings()
    if not ns.Registry or type(ns.Registry.GetModules) ~= "function" then
        return false
    end
    for _, module in ipairs(ns.Registry:GetModules()) do
        if not self:IsModuleDefault(module) then
            return true
        end
    end
    return false
end

-- Registry --------------------------------------------------------------------
local CATEGORY_ORDER = {
    "character", "items", "adventure", "collection", "interface", "macros", "profession", "other", "settings",
}
local CATEGORY_LABELS = {
    adventure = { en = "Explore", zh = "探索" },
    character = { en = "Character", zh = "角色" },
    items = { en = "Items", zh = "物品" },
    collection = { en = "Collection", zh = "藏品" },
    profession = { en = "Professions", zh = "专业" },
    interface = { en = "Interface", zh = "界面" },
    macros = { en = "Macros", zh = "宏" },
    other = { en = "Other", zh = "其他" },
    settings = { en = "Settings", zh = "设置" },
}
local CATEGORY_ALIASES = {
    gameplay = "adventure",
    quests = "adventure",
    explore = "adventure",
    social = "interface",
}
local GROUP_ALIASES = {
    navigation = "maps",
}
local CATEGORY_RANK = {}
for index, key in ipairs(CATEGORY_ORDER) do
    CATEGORY_RANK[key] = index
end
ns.CATEGORY_ORDER = CATEGORY_ORDER
ns.CATEGORY_LABELS = CATEGORY_LABELS

-- Official-style page groups for dense categories. Each group is one top tab;
-- grouped settings are merged inside that tab (never page-header sibling tabs).
local CATEGORY_GROUPS = {
    character = {
        { key = "warband", en = "Warband Summary", zh = "战团汇总", order = 20,
          descEn = "Review class/race distributions, character snapshots, mail and auction activity, equipment, currencies, professions, Mythic+, reputation and achievement category grids.",
          descZh = "查看职业与种族分布、角色快照、邮件与拍卖活动，以及装备、货币、专业、史诗钥石、声望与成就分类矩阵。" },
    },
    items = {
        { key = "bags", en = "Bags & Items", zh = "背包与物品", order = 10,
          descEn = "Cross-character item search, currencies, guild banks, shopping list and item level display.",
          descZh = "跨角色物品搜索、货币、公会银行、采购清单与物品等级显示。" },
        { key = "economy", en = "Gold & Ledger", zh = "金币与账本", order = 40,
          descEn = "Warband gold balances, transaction ledger, auction history and merchant records.",
          descZh = "战团金币余额、交易流水、拍卖行与商人往来记录。" },
    },
    adventure = {
        { key = "travel", en = "Maps & Travel", zh = "地图与传送", order = 40,
          descEn = "Teleport destinations, map markers and waypoints for exploration.",
          descZh = "传送目的地、地图标记与路径点，服务探索与刷幻化。" },
    },
    interface = {
        { key = "tooltip", en = "Tooltips", zh = "提示信息", order = 10,
          descEn = "Tooltip content, cursor placement and fade behavior.",
          descZh = "提示信息内容、鼠标位置与淡出行为。" },
        { key = "actionbars", en = "Action Bars", zh = "动作条", order = 20,
          descEn = "Action bar appearance, text, hotkeys and range highlighting.",
          descZh = "动作条外观、文字、快捷键与射程高亮。" },
        { key = "units", en = "Units & Nameplates", zh = "单位与姓名板", order = 30,
          descEn = "Unit frames, resource bars, nameplates and the stats panel.",
          descZh = "单位框架、资源条、姓名板与属性面板。" },
        { key = "maps", en = "Minimap & World Map", zh = "小地图与世界地图", order = 40,
          descEn = "Minimap zoom and chrome, world map coordinates, fade and fog.",
          descZh = "小地图缩放与装饰、世界地图坐标、淡入淡出与去雾。" },
        { key = "chat", en = "Chat", zh = "聊天", order = 50,
          descEn = "Quick channel switching, timestamps, chat copy, input history and message filters.",
          descZh = "快速频道切换、时间戳、聊天记录复制、输入历史与消息过滤。" },
        { key = "visuals", en = "Display & Windows", zh = "画面与窗口", order = 70,
          descEn = "Camera, display effects, interface elements and window movement.",
          descZh = "镜头、画面效果、界面元素与窗口移动。" },
    },
}

local function FindGroupSpec(category, groupKey)
    if type(groupKey) ~= "string" or groupKey == "" then
        return nil
    end
    category = CATEGORY_ALIASES[category] or category
    groupKey = GROUP_ALIASES[groupKey] or groupKey
    local specs = CATEGORY_GROUPS[category]
    if not specs then
        return nil
    end
    for _, spec in ipairs(specs) do
        if spec.key == groupKey then
            return spec
        end
    end
    return nil
end

local function GroupLabel(spec)
    if not spec then
        return nil
    end
    if ns.T then
        return ns.T(spec.en or spec.zh or spec.key, spec.zh or spec.en or spec.key)
    end
    return spec.en or spec.zh or spec.key
end

local function GroupDescription(spec)
    if not spec then
        return ""
    end
    if ns.T then
        return ns.T(spec.descEn or "", spec.descZh or spec.descEn or "")
    end
    return spec.descEn or ""
end

local Registry = {}
ns.Registry = Registry
Registry.modules = {}
Registry.order = {}
Registry.seq = 0
Registry.searchEntries = nil
Registry.controlIndex = {}
Registry.controlOwner = {}
Registry.finalized = false

local function CategoryLabel(key)
    key = CATEGORY_ALIASES[key] or key
    local item = CATEGORY_LABELS[key] or CATEGORY_LABELS.other
    if ns.isZh then
        return item.zh
    end
    return item.en
end
Registry.CategoryLabel = CategoryLabel

local function NormalizeCategory(key)
    if type(key) ~= "string" or key == "" then
        return "other"
    end
    key = CATEGORY_ALIASES[key] or key
    if CATEGORY_RANK[key] then
        return key
    end
    return "other"
end
Registry.NormalizeCategory = function(_, key)
    return NormalizeCategory(key)
end

local function NormalizeSearch(text)
    text = tostring(text or ""):lower()
    text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
    text = text:gsub("|r", "")
    text = text:gsub("[%p%c]+", " ")
    text = text:gsub("%s+", " ")
    return text:match("^%s*(.-)%s*$") or ""
end

function Registry:DefineModule(manifest)
    if type(manifest) ~= "table" then
        return false, "invalid manifest"
    end
    local id = manifest.id
    if type(id) ~= "string" or id == "" then
        return false, "module id required"
    end
    if self.modules[id] then
        ns:LogError("module:" .. id, "duplicate module id")
        return false, "duplicate module id: " .. id
    end
    local category = manifest.category or "other"
    category = CATEGORY_ALIASES[category] or category
    if not CATEGORY_RANK[category] then
        category = "other"
    end
    local module = manifest
    module.id = id
    module.addon = manifest.addon or addonName
    module.category = category
    module.order = tonumber(manifest.order) or 100
    module.group = type(manifest.group) == "string" and manifest.group ~= "" and manifest.group or nil
    module.title = manifest.title or id
    module.description = manifest.description or ""
    module.hidden = manifest.hidden == true
    module.keywords = manifest.keywords or {}
    module.owns = manifest.owns or {}
    module.requires = manifest.requires or {}
    module.features = manifest.features or {}
    module.controls = manifest.controls or {}
    module.views = manifest.views or {}
    module.commands = manifest.commands or {}
    module.featuresByID = {}
    module.status = "registered"

    for _, feature in ipairs(module.features) do
        if type(feature) ~= "table" or type(feature.id) ~= "string" or feature.id == "" then
            ns:LogError("module:" .. id, "feature id required")
            return false, "feature id required"
        end
        if module.featuresByID[feature.id] then
            ns:LogError("module:" .. id, "duplicate feature id: " .. feature.id)
            return false, "duplicate feature id: " .. feature.id
        end
        module.featuresByID[feature.id] = feature
    end

    if #module.views == 0 then
        module.configOnly = true
        module.hasSettings = true
    else
        module.hasSettings = manifest.hasSettings ~= nil and manifest.hasSettings
            or (#module.features > 0 or #module.controls > 0)
        module.configOnly = false
    end
    if module.hasSettings == nil then
        module.hasSettings = true
    end

    self.seq = self.seq + 1
    module.seq = self.seq
    self.modules[id] = module
    self.order[#self.order + 1] = module

    -- commands: auto register /wbm <id> and extra declared commands
    if ns.Runtime and ns.Runtime.RegisterCommand then
        for _, cmd in ipairs(module.commands) do
            local cmdName = cmd.id or module.id
            if cmdName == module.id then
                ns.Runtime:RegisterCommand(module.id, {
                    usage = cmd.usage or ("/wbm " .. module.id),
                    help = cmd.help or (ns.T("Open ", "打开") .. module.title),
                    aliases = cmd.aliases,
                    run = cmd.run or function()
                        if ns.UI then
                            ns.UI:OpenTab(module.id)
                        end
                    end,
                    hidden = cmd.hidden ~= nil and cmd.hidden or module.hidden or nil,
                    pageOpener = (cmd.usage == nil and cmd.help == nil and cmd.run == nil) or nil,
                })
                module._defaultCommandRegistered = true
            else
                ns.Runtime:RegisterCommand(cmdName, cmd)
            end
        end
        if not module._defaultCommandRegistered and not ns.Runtime.commands[module.id] then
            ns.Runtime:RegisterCommand(module.id, {
                usage = "/wbm " .. module.id,
                help = ns.T("Open ", "打开") .. module.title,
                run = function()
                    if ns.UI then
                        ns.UI:OpenTab(module.id)
                    end
                end,
                hidden = module.hidden or nil,
                pageOpener = not module.hidden or nil,
            })
        end
    end

    if self.finalized and ns.db then
        self:Prepare(module)
    end
    return true
end

function Registry:GetModule(id)
    return self.modules[id]
end

function Registry:GetModuleGroup(module)
    if not module then
        return nil
    end
    module.category = NormalizeCategory(module.category)
    local spec = FindGroupSpec(module.category, module.group)
    if spec then
        return {
            key = spec.key,
            label = GroupLabel(spec),
            description = GroupDescription(spec),
            order = tonumber(spec.order) or 100,
            defined = true,
        }
    end
    return {
        key = module.id,
        label = module.title or module.id,
        description = module.description or "",
        order = tonumber(module.order) or 100,
        defined = false,
    }
end

function Registry:GetModules()
    local sorted = {}
    for _, module in ipairs(self.order) do
        if not module.hidden then
            sorted[#sorted + 1] = module
        end
    end
    table.sort(sorted, function(a, b)
        local rankA, rankB = CATEGORY_RANK[a.category] or 99, CATEGORY_RANK[b.category] or 99
        if rankA ~= rankB then
            return rankA < rankB
        end
        local groupA = self:GetModuleGroup(a)
        local groupB = self:GetModuleGroup(b)
        local groupOrderA = groupA and groupA.order or 100
        local groupOrderB = groupB and groupB.order or 100
        if groupOrderA ~= groupOrderB then
            return groupOrderA < groupOrderB
        end
        local orderA = tonumber(a.order) or 100
        local orderB = tonumber(b.order) or 100
        if orderA ~= orderB then
            return orderA < orderB
        end
        return (a.seq or 0) < (b.seq or 0)
    end)
    return sorted
end

function Registry:GetCategoryModules(category)
    category = NormalizeCategory(category)
    local list = {}
    for _, module in ipairs(self:GetModules()) do
        if module.category == category then
            list[#list + 1] = module
        end
    end
    return list
end

function Registry:GetCategoryGroups(category)
    category = NormalizeCategory(category)
    local groups = {}
    local byKey = {}
    for _, module in ipairs(self:GetCategoryModules(category)) do
        local info = self:GetModuleGroup(module)
        local key = info and info.key or module.id
        local group = byKey[key]
        if not group then
            group = {
                key = key,
                label = info and info.label or module.title or module.id,
                description = info and info.description or module.description or "",
                order = info and info.order or 100,
                defined = info and info.defined or false,
                category = category,
                modules = {},
            }
            byKey[key] = group
            groups[#groups + 1] = group
        end
        group.modules[#group.modules + 1] = module
    end
    return groups
end

function Registry:GetCategoryGroup(category, groupKey)
    if type(groupKey) ~= "string" or groupKey == "" then
        return nil
    end
    groupKey = GROUP_ALIASES[groupKey] or groupKey
    for _, group in ipairs(self:GetCategoryGroups(category)) do
        if group.key == groupKey then
            return group
        end
    end
    return nil
end

-- Build a normalized list of setting controls for a module.
function Registry:BuildControls(module)
    local controls = {}
    -- features sorted by order (generated feature/option rows render first)
    local features = {}
    for _, feature in ipairs(module.features or {}) do
        features[#features + 1] = feature
    end
    table.sort(features, function(a, b)
        if (tonumber(a.order) or 100) ~= (tonumber(b.order) or 100) then
            return (tonumber(a.order) or 100) < (tonumber(b.order) or 100)
        end
        return tostring(a.id) < tostring(b.id)
    end)
    -- Keep same-group features contiguous so each classification header is
    -- rendered once, ordered by the first feature of that group.
    local groupedFeatures = {}
    local buckets = {}
    for _, feature in ipairs(features) do
        local bucketKey = feature.group and ("g:" .. tostring(feature.group))
            or ("u:" .. tostring(feature.id))
        local bucket = buckets[bucketKey]
        if not bucket then
            bucket = {}
            buckets[bucketKey] = bucket
            groupedFeatures[#groupedFeatures + 1] = bucket
        end
        bucket[#bucket + 1] = feature
    end
    features = {}
    for _, bucket in ipairs(groupedFeatures) do
        for _, feature in ipairs(bucket) do
            features[#features + 1] = feature
        end
    end
    local lastGroup = nil
    for _, feature in ipairs(features) do
        if feature.group and feature.group ~= lastGroup then
            lastGroup = feature.group
            controls[#controls + 1] = {
                type = "header",
                name = feature.group,
                _moduleId = module.id,
                _generated = true,
            }
        end
        controls[#controls + 1] = {
            type = "feature",
            key = feature.id,
            feature = feature,
            name = feature.name or feature.id,
            description = feature.description or "",
            keywords = feature.keywords or {},
            default = feature.default and true or false,
            order = feature.order,
            panel = feature.panel == true or feature.hasPanel == true or nil,
            reload = feature.reload == true or feature.requiresReload == true or nil,
            _moduleId = module.id,
            _generated = true,
        }
        local options = {}
        for _, option in ipairs(feature.options or {}) do
            options[#options + 1] = option
        end
        local optionKeys = {}
        for _, option in ipairs(options) do
            optionKeys[tostring(option.key)] = true
        end
        for _, option in ipairs(options) do
            -- Settings hierarchy is capped at two levels: classification header
            -- plus feature/option parent-child. A sibling option reference keeps
            -- its logic dependency through dependsOn while the visual parent
            -- stays the owning feature.
            local parentKey = feature.id
            local siblingDependsOn
            if type(option.parent) == "string" and option.parent ~= "" then
                if option.parent:find("%.") then
                    parentKey = option.parent
                elseif optionKeys[option.parent] then
                    siblingDependsOn = tostring(feature.id) .. "." .. option.parent
                else
                    parentKey = tostring(feature.id) .. "." .. option.parent
                end
            end
            local dependsOn = option.dependsOn or siblingDependsOn
            if type(dependsOn) == "string" and dependsOn ~= "" and not dependsOn:find("%.") then
                dependsOn = tostring(feature.id) .. "." .. dependsOn
            end
            controls[#controls + 1] = {
                type = "option",
                key = tostring(feature.id) .. "." .. tostring(option.key),
                feature = feature,
                option = option,
                hidden = option.hidden,
                optionType = option.type or "boolean",
                name = option.name or option.key,
                description = option.description or "",
                keywords = option.keywords or {},
                default = option.default,
                min = option.min,
                max = option.max,
                step = option.step,
                choices = option.choices,
                parent = parentKey,
                dependsOn = dependsOn,
                indent = true,
                panel = option.panel == true or option.hasPanel == true or nil,
                reload = option.reload == true or option.requiresReload == true
                    or feature.reload == true or feature.requiresReload == true or nil,
                _moduleId = module.id,
                _generated = true,
            }
        end
    end
    -- custom controls follow generated feature rows, matching the documented
    -- declarative settings schema order (controls are maintenance/actions).
    for index, control in ipairs(module.controls or {}) do
        local item = {}
        for key, value in pairs(control) do
            item[key] = value
        end
        item._moduleId = module.id
        item._index = #controls + 1
        if not item.key then
            item.key = module.id .. ".control." .. tostring(index)
        end
        item.kind = "custom"
        controls[#controls + 1] = item
    end
    return controls
end

function Registry:Prepare(module)
    if module._prepared then
        return
    end
    if not ns.db then
        return
    end
    module._prepared = true
    ns.Storage:EnsureModuleDB(module)
    ns.Storage:InitDefaults(module)
    module._controls = self:BuildControls(module)
    module.controlByKey = {}
    for _, control in ipairs(module._controls) do
        if control.key then
            module.controlByKey[control.key] = control
            if not self.controlOwner[control.key] then
                self.controlOwner[control.key] = module.id
            end
        end
        if control.type == "feature" then
            module.controlByKey[control.key] = control
        end
    end
    self.searchEntries = nil
end

function Registry:Finalize()
    self.finalized = true
    for _, module in ipairs(self.order) do
        self:Prepare(module)
    end
end

-- WoW loads an addon's SavedVariables after its Lua files have executed and
-- before ADDON_LOADED fires. Companion modules register while their saved
-- variable global is still nil, so Prepare may bind them to a temporary table
-- that the client replaces when the real SavedVariables file is loaded. Once
-- the companion's ADDON_LOADED arrives, rebind module.db and module.settings
-- to the persisted table and seed defaults/migrations on it.
function Registry:OnAddonLoaded(loadedAddon)
    if type(loadedAddon) ~= "string" or loadedAddon == "" then
        return
    end
    for _, module in ipairs(self.order) do
        if module.addon == loadedAddon and module.savedVariable then
            local target = _G[module.savedVariable]
            if type(target) == "table" then
                module.db = target
                if ns.Storage then
                    ns.Storage:EnsureModuleDB(module)
                    ns.Storage:InitDefaults(module)
                end
                if module._viewContext then
                    module._viewContext.db = target
                end
            end
        end
    end
end

function Registry:GetControl(controlId)
    self:RebuildSearchIndex()
    local owner = self.controlOwner[controlId]
    if not owner then
        return nil, nil
    end
    local module = self.modules[owner]
    if not module then
        return nil, nil
    end
    for _, control in ipairs(module._controls or {}) do
        if control.key == controlId then
            return module, control
        end
    end
    return nil, nil
end

function Registry:RebuildSearchIndex()
    if self.searchEntries then
        return
    end
    local entries = {}
    for _, module in ipairs(self:GetModules()) do
        self:Prepare(module)
        local categoryLabel = CategoryLabel(module.category)
        local groupInfo = self:GetModuleGroup(module)
        local groupLabel = groupInfo and groupInfo.label
        local pagePath = categoryLabel
        local basePath = categoryLabel .. " › " .. module.title
        if groupInfo and groupInfo.defined and groupLabel then
            pagePath = categoryLabel .. " › " .. groupLabel
            basePath = categoryLabel .. " › " .. groupLabel .. " › " .. module.title
        end
        local visibleViews = {}
        for _, view in ipairs(module.views or {}) do
            if not view.hidden then
                visibleViews[#visibleViews + 1] = view
            end
        end
        local pageKeywords = {}
        for _, keyword in ipairs(module.keywords or {}) do
            pageKeywords[#pageKeywords + 1] = keyword
        end
        if #visibleViews == 1 then
            local view = visibleViews[1]
            if type(view.title) == "string" and view.title ~= "" then
                pageKeywords[#pageKeywords + 1] = view.title
            end
            for _, keyword in ipairs(view.keywords or {}) do
                pageKeywords[#pageKeywords + 1] = keyword
            end
        end
        entries[#entries + 1] = {
            kind = "page",
            name = module.title,
            description = module.description or "",
            keywords = table.concat(pageKeywords, " "),
            path = pagePath,
            moduleId = module.id,
            tabId = module.id,
            openSettings = module.configOnly,
        }
        if #visibleViews > 1 then
            local viewPath = (groupInfo and groupInfo.defined) and pagePath or basePath
            for _, view in ipairs(visibleViews) do
                entries[#entries + 1] = {
                    kind = "view",
                    name = view.title or module.title,
                    description = "",
                    keywords = table.concat(view.keywords or {}, " "),
                    path = viewPath,
                    moduleId = module.id,
                    tabId = module.id,
                    viewId = view.id,
                    openSettings = false,
                }
            end
        end
        for _, control in ipairs(module._controls or {}) do
            if control.type ~= "header" and control.name and control.hidden ~= true then
                entries[#entries + 1] = {
                    kind = "control",
                    name = control.name,
                    description = control.description or "",
                    keywords = table.concat(control.keywords or {}, " "),
                    path = basePath,
                    moduleId = module.id,
                    controlId = control.key,
                    tabId = module.id,
                    openSettings = true,
                }
            end
        end
    end
    self.searchEntries = entries
end

function Registry:Search(query)
    local normalized = NormalizeSearch(query)
    if normalized == "" then
        return {}
    end
    self:RebuildSearchIndex()
    local terms = {}
    for term in normalized:gmatch("%S+") do
        terms[#terms + 1] = term
    end
    local results = {}
    for _, entry in ipairs(self.searchEntries) do
        local name = NormalizeSearch(entry.name)
        local desc = NormalizeSearch(entry.description)
        local keywords = NormalizeSearch(entry.keywords)
        local path = NormalizeSearch(entry.path)
        local haystack = name .. " " .. desc .. " " .. keywords .. " " .. path
        local matched = true
        for _, term in ipairs(terms) do
            if not haystack:find(term, 1, true) then
                matched = false
                break
            end
        end
        if matched then
            local score = 0
            for _, term in ipairs(terms) do
                if name:find(term, 1, true) then
                    score = score + 10
                elseif keywords:find(term, 1, true) then
                    score = score + 6
                elseif path:find(term, 1, true) then
                    score = score + 3
                elseif desc:find(term, 1, true) then
                    score = score + 1
                end
            end
            if entry.kind == "page" then
                score = score + 2
            elseif entry.kind == "view" then
                score = score + 4
            end
            results[#results + 1] = { entry = entry, score = score }
        end
    end
    table.sort(results, function(a, b)
        if a.score ~= b.score then
            return a.score > b.score
        end
        return tostring(a.entry.name) < tostring(b.entry.name)
    end)
    local out = {}
    for index = 1, math.min(#results, 80) do
        out[index] = results[index].entry
    end
    return out
end

-- Lifecycle -------------------------------------------------------------------
local Lifecycle = {}
ns.Lifecycle = Lifecycle
Lifecycle.featureStates = {}
Lifecycle.active = false

local function FeatureRequires(module, feature)
    local ok, missing = ns.Services:CheckRequires(module, feature)
    return ok, missing
end

function Lifecycle:CreateContext(module, feature)
    local ctx = {
        module = module,
        feature = feature,
        active = true,
        events = {},
        timers = {},
        tickers = {},
        cleanups = {},
        db = module.db,
        settings = module.settings,
    }
    function ctx:IsActive()
        return self.active and true or false
    end

    function ctx:RegisterEvent(event, handler)
        local token = Runtime:RegisterEvent(event, function(evt, ...)
            if not self.active then
                return
            end
            return handler(evt, ...)
        end, module.id .. ":" .. tostring(feature and feature.id or "module"))
        if token then
            self.events[#self.events + 1] = token
        end
        return token
    end

    function ctx:NewTimer(delay, callback)
        if C_Timer and C_Timer.After then
            local featureLabel = tostring(module.id) .. ":" .. tostring(feature and feature.id or "module")
            return C_Timer.After(delay, function()
                if self.active then
                    local diagnostics = ns.Diagnostics
                    local started = diagnostics and diagnostics:Now() or nil
                    ns:SafeCall("timer:" .. module.id, callback)
                    if diagnostics and started then
                        diagnostics:AfterTimer(featureLabel .. ":timer(" .. tostring(delay) .. "s)",
                            diagnostics:Now() - started)
                    end
                end
            end)
        end
        return nil
    end

    function ctx:NewTicker(interval, callback)
        if C_Timer and C_Timer.NewTicker then
            local featureLabel = tostring(module.id) .. ":" .. tostring(feature and feature.id or "module")
            local ticker = C_Timer.NewTicker(interval, function()
                if self.active then
                    local diagnostics = ns.Diagnostics
                    local started = diagnostics and diagnostics:Now() or nil
                    ns:SafeCall("ticker:" .. module.id, callback)
                    if diagnostics and started then
                        diagnostics:AfterTimer(featureLabel .. ":ticker(" .. tostring(interval) .. "s)",
                            diagnostics:Now() - started)
                    end
                end
            end)
            self.tickers[#self.tickers + 1] = ticker
            return ticker
        end
        return nil
    end

    function ctx:HookGlobal(name, callback)
        if hooksecurefunc and type(_G[name]) == "function" then
            hooksecurefunc(name, function(...)
                if self.active then
                    callback(...)
                end
            end)
        end
    end

    function ctx:HookScript(frame, script, callback)
        if frame and frame.HookScript then
            frame:HookScript(script, function(...)
                if self.active then
                    callback(...)
                end
            end)
        end
    end

    function ctx:AddCleanup(func)
        if type(func) == "function" then
            self.cleanups[#self.cleanups + 1] = func
        end
    end

    function ctx:GetOption(key)
        local options = self.settings and self.settings.options or {}
        local values = feature and options[feature.id] or nil
        if values and values[key] ~= nil then
            return values[key]
        end
        if feature then
            for _, option in ipairs(feature.options or {}) do
                if option.key == key then
                    return option.default
                end
            end
        end
        return nil
    end

    function ctx:Print(message)
        ns:Print(message)
    end

    function ctx:LogError(message)
        ns:LogError("feature:" .. tostring(module.id) .. ":" .. tostring(feature and feature.id or "?"), message)
    end

    function ctx:Copy(text)
        return ns.API:CopyText(text)
    end

    function ctx:IsCombat()
        return InCombatLockdown and InCombatLockdown() and true or false
    end

    function ctx:DeferOutOfCombat(callback)
        if not self:IsCombat() then
            callback()
            return
        end
        local token
        token = Runtime:RegisterEvent("PLAYER_REGEN_ENABLED", function()
            Runtime:UnregisterEvent(token)
            if self.active then
                ns:SafeCall("deferred:" .. module.id, callback)
            end
        end, module.id)
        if token then
            self.events[#self.events + 1] = token
        end
    end

    function ctx:Cleanup()
        for index = #self.events, 1, -1 do
            Runtime:UnregisterEvent(self.events[index])
            self.events[index] = nil
        end
        for index = #self.tickers, 1, -1 do
            local ticker = self.tickers[index]
            if ticker and ticker.Cancel then
                ticker:Cancel()
            end
            self.tickers[index] = nil
        end
        for index = #self.cleanups, 1, -1 do
            ns:SafeCall("cleanup:" .. module.id, self.cleanups[index])
            self.cleanups[index] = nil
        end
    end

    return ctx
end

local function FeatureStateKey(module, feature)
    return tostring(module.id) .. ":" .. tostring(feature.id)
end

function Lifecycle:EnableFeature(module, feature)
    if not module or not feature then
        return false
    end
    local key = FeatureStateKey(module, feature)
    local state = self.featureStates[key]
    if state and state.active then
        return true
    end
    local ok, missing = FeatureRequires(module, feature)
    if not ok then
        ns:LogError("feature:" .. key, "missing required service: " .. tostring(missing))
        return false
    end
    local ctx = self:CreateContext(module, feature)
    state = state or {}
    state.ctx = ctx
    state.active = false
    self.featureStates[key] = state
    if feature.activate then
        local okCall, result = ns:SafeCall("feature:" .. key, feature.activate, ctx)
        if not okCall then
            ctx.active = false
            ctx:Cleanup()
            state.ctx = nil
            return false
        end
        if type(result) == "function" then
            ctx:AddCleanup(result)
        end
    end
    state.active = true
    module.status = "enabled"
    return true
end

function Lifecycle:DisableFeature(module, feature)
    local key = FeatureStateKey(module, feature)
    local state = self.featureStates[key]
    if not state then
        return
    end
    local ctx = state.ctx
    state.active = false
    if ctx then
        ctx.active = false
        if feature.deactivate then
            ns:SafeCall("feature:disable:" .. key, feature.deactivate, ctx)
        end
        ctx:Cleanup()
    end
    state.ctx = nil
end

function Lifecycle:SetFeatureEnabled(moduleId, featureId, enabled)
    local module = Registry:GetModule(moduleId)
    if not module then
        return false, "unknown module"
    end
    local feature = module.featuresByID and module.featuresByID[featureId]
    if not feature then
        return false, "unknown feature"
    end
    Registry:Prepare(module)
    module.settings.enabled[featureId] = enabled and true or false
    if module._enabled then
        if enabled then
            self:EnableFeature(module, feature)
        else
            self:DisableFeature(module, feature)
        end
    end
    if ns.UI and type(ns.UI.UpdateModuleHeaderActions) == "function" then
        pcall(ns.UI.UpdateModuleHeaderActions, ns.UI, module)
    end
    if ns.Reload then
        ns.Reload:Evaluate()
    end
    return true
end

function Lifecycle:SetFeatureOption(module, feature, key, value)
    Registry:Prepare(module)
    local options = module.settings.options[feature.id]
    if type(options) ~= "table" then
        options = {}
        module.settings.options[feature.id] = options
    end
    options[key] = value
    local state = self.featureStates[FeatureStateKey(module, feature)]
    if state and state.active and state.ctx then
        if feature.applyOption then
            ns:SafeCall("feature:option:" .. feature.id .. ":" .. tostring(key), feature.applyOption, state.ctx, key, value)
        else
            self:DisableFeature(module, feature)
            self:EnableFeature(module, feature)
        end
    end
    if module.OnSettingsChanged then
        ns:SafeCall("module:settings:" .. module.id, module.OnSettingsChanged, module, feature, key, value)
    end
    if ns.UI and type(ns.UI.UpdateModuleHeaderActions) == "function" then
        pcall(ns.UI.UpdateModuleHeaderActions, ns.UI, module)
    end
    if ns.Reload then
        ns.Reload:Evaluate()
    end
    return true
end

function Lifecycle:EnableModule(module)
    if module._enabled then
        return
    end
    Registry:Prepare(module)
    module._enabled = true
    if module.OnEnable then
        ns:SafeCall("module:enable:" .. module.id, module.OnEnable, module)
    end
    for _, feature in ipairs(module.features or {}) do
        if module.settings and module.settings.enabled and module.settings.enabled[feature.id] then
            self:EnableFeature(module, feature)
        end
    end
end

function Lifecycle:DisableModule(module)
    if not module._enabled then
        return
    end
    for index = #(module.features or {}), 1, -1 do
        local feature = module.features[index]
        self:DisableFeature(module, feature)
    end
    if module.OnDisable then
        ns:SafeCall("module:disable:" .. module.id, module.OnDisable, module)
    end
    module._enabled = false
end

function Lifecycle:EnableAll()
    if self.active then
        return
    end
    self.active = true
    ns.enabled = true
    for _, module in ipairs(Registry.order) do
        self:EnableModule(module)
    end
end

function Lifecycle:DisableAll()
    for index = #Registry.order, 1, -1 do
        local module = Registry.order[index]
        self:DisableModule(module)
    end
    self.active = false
    ns.enabled = false
end

function Lifecycle:IsFeatureActive(moduleId, featureId)
    local state = self.featureStates[tostring(moduleId) .. ":" .. tostring(featureId)]
    return state and state.active and true or false
end

-- Internal host slash commands -------------------------------------------------
Runtime:RegisterCommand("toggle", {
    usage = "/wbm",
    help = ns.T("Toggle the WarbandMate window.", "打开或关闭 WarbandMate 主窗口。"),
    hidden = true,
    run = function()
        if ns.UI then
            ns.UI:Toggle()
        end
    end,
})
Runtime:RegisterCommand("show", {
    usage = "/wbm show",
    help = ns.T("Show the main window.", "显示主窗口。"),
    run = function()
        if ns.UI then
            ns.UI:Show()
        end
    end,
})
Runtime:RegisterCommand("hide", {
    usage = "/wbm hide",
    help = ns.T("Hide the main window.", "隐藏主窗口。"),
    run = function()
        if ns.UI then
            ns.UI:Hide()
        end
    end,
})
Runtime:RegisterCommand("settings", {
    usage = "/wbm settings [module]",
    help = ns.T("Open suite settings or a module's settings.", "打开 WarbandMate 设置或指定模块的设置页。"),
    run = function(rest)
        local target = Runtime:Trim(rest):lower()
        if ns.UI then
            if target ~= "" then
                ns.UI:OpenSettings(target)
            else
                ns.UI:OpenSettings("suitesettings")
            end
        end
    end,
})
local function OpenInventorySearch(query, includeRecipes)
    if not ns.UI or type(ns.UI.OpenTab) ~= "function" then
        return false
    end
    local module = Registry:GetModule("inventory")
    if not module then
        return false
    end
    if ns.UI.searchFrame and type(ns.UI.searchFrame.IsShown) == "function"
        and ns.UI.searchFrame:IsShown()
    then
        pcall(ns.UI.searchFrame.Hide, ns.UI.searchFrame)
    end
    ns.UI:OpenTab("inventory")
    if type(ns.UI.ShowModuleSubtab) == "function" then
        pcall(ns.UI.ShowModuleSubtab, ns.UI, module, "inventory.search")
    end
    local page = module._subtabFrames and module._subtabFrames["inventory.search"] or nil
    if not page then
        return false
    end
    page.searchText = query or ""
    page.includeRecipes = includeRecipes == true
    if page.searchBox and type(page.searchBox.SetText) == "function" then
        pcall(page.searchBox.SetText, page.searchBox, page.searchText)
    end
    if page.includeRecipesCheckbox
        and type(page.includeRecipesCheckbox.SetChecked) == "function"
    then
        pcall(page.includeRecipesCheckbox.SetChecked, page.includeRecipesCheckbox,
            page.includeRecipes)
    end
    for _, view in ipairs(module.views or {}) do
        if view.id == "inventory.search" and type(view.refresh) == "function" then
            pcall(view.refresh, page, module._viewContext)
            break
        end
    end
    return true
end

Runtime:RegisterCommand("search", {
    usage = "/wbm search <text>",
    help = ns.T("Search pages, settings and inventory items.", "搜索页面、设置项与背包物品。"),
    run = function(rest)
        if not ns.UI then
            return
        end
        local query = Runtime:Trim(rest)
        if query == "" then
            ns.UI:OpenSearch(rest)
            return
        end
        local items = Services:Get("items")
        local itemHit = false
        if items then
            if type(items.Query) == "function" then
                local ok, result = pcall(items.Query, items, {
                    search = query, sort = "count", limit = 1,
                })
                if ok and type(result) == "table" and #result > 0 then
                    itemHit = true
                end
            end
            if not itemHit and tonumber(query) and type(items.Find) == "function" then
                local ok, row = pcall(items.Find, items, tonumber(query))
                if ok and type(row) == "table" then
                    itemHit = true
                end
            end
        end
        local recipeHit = false
        if not itemHit then
            local professions = Services:Get("professions")
            if professions and type(professions.SearchRecipes) == "function" then
                local ok, result = pcall(professions.SearchRecipes, professions,
                    query, { limit = 1 })
                if ok and type(result) == "table" and #result > 0 then
                    recipeHit = true
                end
            end
        end
        if (itemHit or recipeHit) and OpenInventorySearch(query, recipeHit) then
            return
        end
        ns.UI:OpenSearch(rest)
    end,
})
Runtime:RegisterCommand("errors", {
    usage = "/wbm errors [show|clear|copy]",
    help = ns.T("Show, clear or copy the log.", "查看、清除或复制日志。"),
    run = function(rest)
        local sub = Runtime:Trim(rest):lower()
        local err = ns.ErrorLog
        if not err then
            return
        end
        if sub == "clear" then
            err:Clear()
            ns:Print(ns.T("Log cleared.", "日志已清除。"))
        elseif sub == "copy" then
            err:Copy()
        elseif sub == "show" or sub == "" then
            err:ShowWindow()
        else
            Runtime:HandleSlash("errors show")
        end
    end,
})
Runtime:RegisterCommand("version", {
    usage = "/wbm version",
    help = ns.T("Show version and diagnostics.", "显示版本与诊断信息。"),
    run = function()
        local constants = ns.GameInfo and ns.GameInfo:GetConstants() or {}
        local summary = ns.GameInfo and ns.GameInfo:GetCharacterSummary() or {}
        local interface = constants.interfaceVersion or select(4, GetBuildInfo()) or 0
        local schema = ns.db and ns.db.schemaVersion or 0
        local count = summary.totalCharacters or 0
        local errors = ns.db and ns.db.errors and #ns.db.errors or 0
        ns:Print(string.format(
            "%s %s | Client %s | Interface %s | Max Level %s | Max Level Characters %s | Schema %s | Characters %d | Logs %d",
            ns.name, ns.version, tostring(constants.clientVersion or "?"), tostring(interface),
            tostring(constants.maxLevel or 0), tostring(summary.maxLevelCount or 0),
            tostring(schema), count, errors))
    end,
})
Runtime:RegisterCommand("help", {
    usage = "/wbm help",
    help = ns.T("Show available commands.", "显示命令帮助。"),
    run = function()
        Runtime:PrintHelp()
    end,
})
Runtime:RegisterCommand("debug", {
    usage = "/wbm debug [on|off]",
    help = ns.T("Toggle debug messages.", "切换调试输出。"),
    run = function(rest)
        local sub = Runtime:Trim(rest):lower()
        local db = ns.db
        if not db then
            return
        end
        db.settings = db.settings or {}
        if sub == "on" then
            db.settings.debug = true
        elseif sub == "off" then
            db.settings.debug = false
        else
            db.settings.debug = not db.settings.debug
        end
        ns:Print(db.settings.debug and ns.T("Debug enabled.", "调试已开启。") or ns.T("Debug disabled.", "调试已关闭。"))
    end,
})
