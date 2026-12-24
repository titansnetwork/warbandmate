local addonName, ns = ...

local FORMAT_HEADER = "WARBANDMATE_PROFILES_V1"
local FORMAT_HEADER_V2 = "WARBANDMATE_PROFILES_V2"
local ROW_HEIGHT = 34
local DEFAULT_SETTINGS = {
    autoBackup = false,
    autoBackupOnLogin = false,
    maxBackups = 20,
}

-- Utility helpers --------------------------------------------------------------

local function TrimText(text)
    local value = tostring(text or ""):gsub("^\239\187\191", "")
    return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function Now()
    if type(time) == "function" then
        local ok, value = pcall(time)
        if ok and type(value) == "number" then
            return value
        end
    end
    return 0
end

local function FormatTimestamp(timestamp)
    local ts = tonumber(timestamp) or 0
    if ts <= 0 then
        return "—"
    end
    if type(date) == "function" then
        local ok, text = pcall(date, "%Y-%m-%d %H:%M", ts)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    return tostring(math.floor(ts))
end

local function RequestUIRefresh()
    if ns.UI and type(ns.UI.RequestRefresh) == "function" then
        ns.UI:RequestRefresh()
    end
end

-- Observable profile callbacks (AceDB-style lifecycle notifications) -----------
local profileHooks = {}
local ProfileHooks = ns.ProfileHooks or {}
ns.ProfileHooks = ProfileHooks

function ProfileHooks:Register(event, callback)
    if type(event) ~= "string" or type(callback) ~= "function" then
        return false
    end
    profileHooks[event] = profileHooks[event] or {}
    profileHooks[event][#profileHooks[event] + 1] = callback
    return true
end

function ProfileHooks:On(event, callback)
    return self:Register(event, callback)
end

function ProfileHooks:Unregister(event, callback)
    local list = profileHooks[event]
    if type(list) ~= "table" then
        return false
    end
    for index = #list, 1, -1 do
        if list[index] == callback then
            table.remove(list, index)
            return true
        end
    end
    return false
end

local function FireProfileEvent(event, payload)
    local list = profileHooks[event]
    if type(list) ~= "table" then
        return
    end
    for _, callback in ipairs(list) do
        local ok, err = pcall(callback, event, payload)
        if not ok then
            ns:LogError("profiles:hook:" .. tostring(event), tostring(err))
        end
    end
end
ProfileHooks.Fire = FireProfileEvent

local function DeepCopy(value, seen, depth)
    if type(value) ~= "table" then
        return value
    end
    depth = depth or 0
    if depth > 60 then
        return {}
    end
    seen = seen or {}
    if seen[value] then
        return seen[value]
    end
    local copy = {}
    seen[value] = copy
    for key, item in pairs(value) do
        copy[DeepCopy(key, seen, depth + 1)] = DeepCopy(item, seen, depth + 1)
    end
    return copy
end

-- Profile database -------------------------------------------------------------

local function EnsureDefaults()
    local db = ns.db
    if type(db) ~= "table" then
        return {
            saved = {},
            backups = {},
            settings = {
                autoBackup = DEFAULT_SETTINGS.autoBackup,
                autoBackupOnLogin = DEFAULT_SETTINGS.autoBackupOnLogin,
                maxBackups = DEFAULT_SETTINGS.maxBackups,
            },
        }
    end
    if type(db.profiles) ~= "table" then
        db.profiles = {}
    end
    local profiles = db.profiles
    if type(profiles.saved) ~= "table" then
        profiles.saved = {}
    end
    if type(profiles.backups) ~= "table" then
        profiles.backups = {}
    end
    if type(profiles.settings) ~= "table" then
        profiles.settings = {}
    end
    local settings = profiles.settings
    if type(settings.autoBackup) ~= "boolean" then
        settings.autoBackup = DEFAULT_SETTINGS.autoBackup
    end
    if type(settings.autoBackupOnLogin) ~= "boolean" then
        settings.autoBackupOnLogin = DEFAULT_SETTINGS.autoBackupOnLogin
    end
    local maxBackups = tonumber(settings.maxBackups)
    if not maxBackups or maxBackups ~= maxBackups then
        maxBackups = DEFAULT_SETTINGS.maxBackups
    end
    maxBackups = math.floor(maxBackups)
    if maxBackups < 5 then
        maxBackups = 5
    elseif maxBackups > 50 then
        maxBackups = 50
    end
    settings.maxBackups = maxBackups
    return profiles
end

local function TrimBackups(backups)
    if type(backups) ~= "table" then
        return
    end
    local profiles = EnsureDefaults()
    local limit = tonumber(profiles.settings.maxBackups) or DEFAULT_SETTINGS.maxBackups
    limit = math.floor(limit)
    if limit < 5 then
        limit = 5
    elseif limit > 50 then
        limit = 50
    end
    while #backups > limit do
        table.remove(backups, 1)
    end
end

local function MakeBackupID(backups, at, reserved)
    at = tonumber(at) or Now()
    local base = string.format("%.0f", math.floor(at))
    local function IsTaken(candidate)
        if reserved and reserved[candidate] then
            return true
        end
        for _, item in ipairs(backups or {}) do
            if type(item) == "table" and item.id ~= nil and tostring(item.id) == candidate then
                return true
            end
        end
        return false
    end
    local candidate = base
    local suffix = 1
    while IsTaken(candidate) do
        suffix = suffix + 1
        candidate = base .. "-" .. tostring(suffix)
    end
    return candidate
end

-- Module settings snapshots ----------------------------------------------------

local function GetModulesList()
    if ns.API and type(ns.API.GetModules) == "function" then
        local ok, list = pcall(ns.API.GetModules, ns.API)
        if ok and type(list) == "table" then
            return list
        end
    end
    if ns.Registry and type(ns.Registry.GetModules) == "function" then
        local ok, list = pcall(ns.Registry.GetModules, ns.Registry)
        if ok and type(list) == "table" then
            return list
        end
    end
    return {}
end

local function SanitizeModules(modules)
    if type(modules) ~= "table" then
        return {}
    end
    local out = {}
    if type(modules.enabled) == "table" then
        out.enabled = DeepCopy(modules.enabled)
    end
    if type(modules.options) == "table" then
        out.options = DeepCopy(modules.options)
    end
    if type(modules.values) == "table" then
        out.values = DeepCopy(modules.values)
    end
    return out
end

local function SanitizeModulesMap(modules)
    local out = {}
    if type(modules) ~= "table" then
        return out
    end
    for moduleId, settings in pairs(modules) do
        if type(moduleId) == "string" and moduleId ~= "" and type(settings) == "table" then
            out[moduleId] = SanitizeModules(settings)
        end
    end
    return out
end

local function ExportAllModules()
    local modules = {}
    if not (ns.Storage and type(ns.Storage.ExportModuleSettings) == "function") then
        return modules
    end
    for _, module in ipairs(GetModulesList()) do
        if type(module) == "table" and type(module.id) == "string" and module.id ~= "" then
            local ok, exported = pcall(ns.Storage.ExportModuleSettings, ns.Storage, module)
            if ok and type(exported) == "table" then
                modules[module.id] = SanitizeModules(exported)
            end
        end
    end
    return modules
end

local function ApplyModulesSnapshot(modules)
    if type(modules) ~= "table" then
        return false, "invalid snapshot"
    end
    if not (ns.Storage and type(ns.Storage.ImportModuleSettings) == "function") then
        return false, "storage unavailable"
    end
    local applied = 0
    for moduleId, incoming in pairs(modules) do
        local module
        if ns.API and type(ns.API.GetModule) == "function" then
            local ok, result = pcall(ns.API.GetModule, ns.API, moduleId)
            if ok then
                module = result
            end
        end
        if not module and ns.Registry and type(ns.Registry.GetModule) == "function" then
            local ok, result = pcall(ns.Registry.GetModule, ns.Registry, moduleId)
            if ok then
                module = result
            end
        end
        if type(module) == "table" and type(incoming) == "table" then
            local ok, err = pcall(function()
                ns.Storage:ImportModuleSettings(module, SanitizeModules(incoming))
                if module._enabled and ns.Lifecycle then
                    for _, feature in ipairs(module.features or {}) do
                        ns.Lifecycle:DisableFeature(module, feature)
                    end
                    for _, feature in ipairs(module.features or {}) do
                        if module.settings and module.settings.enabled
                            and module.settings.enabled[feature.id] then
                            ns.Lifecycle:EnableFeature(module, feature)
                        end
                    end
                end
                if type(module.OnSettingsChanged) == "function" then
                    ns:SafeCall("module:apply:" .. tostring(module.id), module.OnSettingsChanged, module)
                end
            end)
            if ok then
                applied = applied + 1
            else
                ns:LogError("profiles:apply:" .. tostring(moduleId), tostring(err))
            end
        end
    end
    if ns.SuiteSetup and type(ns.SuiteSetup.ApplyWindowStyle) == "function" then
        pcall(ns.SuiteSetup.ApplyWindowStyle, ns.SuiteSetup)
    end
    if ns.Reload then
        ns.Reload:Evaluate()
    end
    RequestUIRefresh()
    return true, applied
end

local function CountSnapshotModules(snapshot)
    if type(snapshot) ~= "table" or type(snapshot.modules) ~= "table" then
        return 0
    end
    local count = 0
    for _ in pairs(snapshot.modules) do
        count = count + 1
    end
    return count
end

-- Saved profiles ---------------------------------------------------------------

local function SaveCurrentProfile(name)
    local profiles = EnsureDefaults()
    profiles.saved[name] = {
        at = Now(),
        modules = ExportAllModules(),
    }
    FireProfileEvent("saved", { name = name, at = profiles.saved[name].at, snapshot = profiles.saved[name] })
    return true
end

local CreateBackup

local function ApplySavedProfile(name)
    local profiles = EnsureDefaults()
    local snapshot = profiles.saved[name]
    if type(snapshot) ~= "table" or type(snapshot.modules) ~= "table" then
        ns:Print(ns.T("Profile not found: ", "找不到方案：") .. tostring(name))
        return false
    end
    if profiles.settings.autoBackup then
        local ok, err = pcall(CreateBackup, ns.T("Auto Backup", "自动备份"))
        if not ok then
            ns:LogError("profiles:autobackup", tostring(err))
        end
    end
    local ok, applied = ApplyModulesSnapshot(snapshot.modules)
    if not ok then
        ns:Print(ns.T("Failed to apply profile: ", "应用方案失败：") .. tostring(applied))
        return false
    end
    ns:Print(string.format(ns.T("Applied profile '%s' (%d modules).", "已应用方案“%s”（%d 个模块）。"),
        tostring(name), tonumber(applied) or 0))
    FireProfileEvent("applied", {
        name = name,
        applied = tonumber(applied) or 0,
        source = "profile",
        snapshot = snapshot,
    })
    return true
end

local function DeleteSavedProfile(name)
    local profiles = EnsureDefaults()
    if profiles.saved[name] == nil then
        return false
    end
    profiles.saved[name] = nil
    ns:Print(string.format(ns.T("Deleted profile '%s'.", "已删除方案“%s”。"), tostring(name)))
    FireProfileEvent("deleted", { name = name })
    return true
end

local function CopySavedProfile(sourceName, targetName)
    local profiles = EnsureDefaults()
    local source = profiles.saved[sourceName]
    if type(source) ~= "table" or type(source.modules) ~= "table" then
        return false, ns.T("Profile not found: ", "找不到方案：") .. tostring(sourceName)
    end
    targetName = tostring(targetName or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if targetName == "" then
        local base = tostring(sourceName) .. " " .. ns.T("Copy", "副本")
        targetName = base
        local suffix = 2
        while profiles.saved[targetName] ~= nil do
            targetName = base .. " " .. tostring(suffix)
            suffix = suffix + 1
        end
    end
    profiles.saved[targetName] = {
        at = Now(),
        modules = DeepCopy(source.modules),
    }
    FireProfileEvent("copied", {
        source = sourceName,
        name = targetName,
        snapshot = profiles.saved[targetName],
    })
    return true, targetName
end

-- Backups ----------------------------------------------------------------------

CreateBackup = function(name)
    local profiles = EnsureDefaults()
    local backups = profiles.backups
    local at = Now()
    local entry = {
        id = MakeBackupID(backups, at),
        name = name or "",
        at = at,
        modules = ExportAllModules(),
    }
    backups[#backups + 1] = entry
    TrimBackups(backups)
    FireProfileEvent("backupCreated", { entry = entry, name = entry.name })
    return entry
end

local function RestoreBackup(entry)
    if type(entry) ~= "table" or type(entry.modules) ~= "table" then
        ns:Print(ns.T("Backup data is invalid.", "备份数据无效。"))
        return false
    end
    local profiles = EnsureDefaults()
    local snapshot = entry.modules
    if profiles.settings.autoBackup then
        local ok, err = pcall(CreateBackup, ns.T("Auto Backup", "自动备份"))
        if not ok then
            ns:LogError("profiles:autobackup", tostring(err))
        end
    end
    local ok, applied = ApplyModulesSnapshot(snapshot)
    if not ok then
        ns:Print(ns.T("Failed to restore backup: ", "恢复备份失败：") .. tostring(applied))
        return false
    end
    ns:Print(string.format(ns.T("Restored backup '%s' (%d modules).", "已恢复备份“%s”（%d 个模块）。"),
        tostring(entry.name or ns.T("Backup", "备份")), tonumber(applied) or 0))
    FireProfileEvent("backupRestored", {
        name = entry.name,
        id = entry.id,
        applied = tonumber(applied) or 0,
        source = "backup",
        snapshot = entry,
    })
    return true
end

local function DeleteBackup(entry)
    if type(entry) ~= "table" then
        return false
    end
    local profiles = EnsureDefaults()
    local backups = profiles.backups
    for index = #backups, 1, -1 do
        local item = backups[index]
        if item == entry or (type(item) == "table" and entry.id ~= nil and item.id == entry.id) then
            table.remove(backups, index)
            FireProfileEvent("backupDeleted", { id = entry.id, name = entry.name })
            return true
        end
    end
    return false
end

-- Text serialization -----------------------------------------------------------

local function EscapeString(value)
    return (tostring(value):gsub("[%c\\\"]", function(char)
        if char == "\\" then
            return "\\\\"
        elseif char == "\"" then
            return "\\\""
        elseif char == "\n" then
            return "\\n"
        elseif char == "\r" then
            return "\\r"
        elseif char == "\t" then
            return "\\t"
        end
        return string.format("\\%03d", string.byte(char))
    end))
end

local function KeyRank(key)
    local keyType = type(key)
    if keyType == "number" then
        return 1
    elseif keyType == "string" then
        return 2
    end
    return 3
end

local function EncodeValue(value, depth)
    depth = depth or 0
    if depth > 60 then
        return "nil"
    end
    local valueType = type(value)
    if valueType == "nil" or valueType == "function" or valueType == "userdata" or valueType == "thread" then
        return "nil"
    elseif valueType == "boolean" then
        return value and "true" or "false"
    elseif valueType == "number" then
        if value ~= value or value == math.huge or value == -math.huge then
            return "nil"
        end
        if value == math.floor(value) then
            return string.format("%.0f", value)
        end
        return string.format("%.17g", value)
    elseif valueType == "string" then
        return "\"" .. EscapeString(value) .. "\""
    elseif valueType == "table" then
        local keys = {}
        for key in pairs(value) do
            if type(key) == "string" or type(key) == "number" then
                keys[#keys + 1] = key
            end
        end
        table.sort(keys, function(a, b)
            local rankA, rankB = KeyRank(a), KeyRank(b)
            if rankA ~= rankB then
                return rankA < rankB
            end
            if rankA == 1 then
                return a < b
            end
            return tostring(a) < tostring(b)
        end)
        local parts = {}
        for _, key in ipairs(keys) do
            local item = value[key]
            local itemType = type(item)
            if itemType ~= "function" and itemType ~= "userdata" and itemType ~= "thread" then
                parts[#parts + 1] = "[" .. EncodeValue(key, depth + 1) .. "]=" .. EncodeValue(item, depth + 1)
            end
        end
        return "{" .. table.concat(parts, ";") .. "}"
    end
    return "nil"
end

local function DecodeText(text)
    local ok, result = pcall(function()
        local pos = 1
        local length = #text

        local skipSpace
        local parseValue

        skipSpace = function()
            while pos <= length do
                local char = text:sub(pos, pos)
                if char == " " or char == "\t" or char == "\n" or char == "\r" then
                    pos = pos + 1
                else
                    break
                end
            end
        end

        local function parseString()
            pos = pos + 1
            local out = {}
            while pos <= length do
                local char = text:sub(pos, pos)
                if char == "\"" then
                    pos = pos + 1
                    return table.concat(out)
                elseif char == "\\" then
                    pos = pos + 1
                    local esc = text:sub(pos, pos)
                    if esc == "n" then
                        out[#out + 1] = "\n"
                        pos = pos + 1
                    elseif esc == "r" then
                        out[#out + 1] = "\r"
                        pos = pos + 1
                    elseif esc == "t" then
                        out[#out + 1] = "\t"
                        pos = pos + 1
                    elseif esc == "\"" then
                        out[#out + 1] = "\""
                        pos = pos + 1
                    elseif esc == "\\" then
                        out[#out + 1] = "\\"
                        pos = pos + 1
                    elseif esc:match("%d") then
                        local digits = text:sub(pos, pos + 2)
                        if not digits:match("^%d%d%d$") then
                            error("invalid string escape")
                        end
                        out[#out + 1] = string.char(tonumber(digits) or 0)
                        pos = pos + 3
                    else
                        error("invalid string escape")
                    end
                else
                    out[#out + 1] = char
                    pos = pos + 1
                end
            end
            error("unterminated string")
        end

        local function parseTable(depth)
            pos = pos + 1
            local resultTable = {}
            while true do
                skipSpace()
                local char = text:sub(pos, pos)
                if char == "}" then
                    pos = pos + 1
                    return resultTable
                elseif char ~= "[" then
                    error("expected '[' in table")
                end
                pos = pos + 1
                local key = parseValue(depth + 1)
                skipSpace()
                if text:sub(pos, pos) ~= "]" then
                    error("expected ']' in table")
                end
                pos = pos + 1
                skipSpace()
                if text:sub(pos, pos) ~= "=" then
                    error("expected '=' in table")
                end
                pos = pos + 1
                local item = parseValue(depth + 1)
                if key ~= nil then
                    resultTable[key] = item
                end
                skipSpace()
                if text:sub(pos, pos) == ";" then
                    pos = pos + 1
                end
            end
        end

        parseValue = function(depth)
            if depth > 80 then
                error("value nesting too deep")
            end
            skipSpace()
            local char = text:sub(pos, pos)
            if char == "" then
                error("unexpected end of input")
            elseif char == "\"" then
                return parseString()
            elseif char == "{" then
                return parseTable(depth)
            end
            local rest = text:sub(pos)
            if rest:sub(1, 4) == "true" then
                pos = pos + 4
                return true
            elseif rest:sub(1, 5) == "false" then
                pos = pos + 5
                return false
            elseif rest:sub(1, 3) == "nil" then
                pos = pos + 3
                return nil
            end
            local numberText = rest:match("^[-+]?%d+%.?%d*[eE][-+]?%d+")
                or rest:match("^[-+]?%d+%.?%d*")
                or rest:match("^[-+]?%.%d+[eE][-+]?%d+")
                or rest:match("^[-+]?%.%d+")
            if numberText and #numberText > 0 then
                local numberValue = tonumber(numberText)
                if numberValue == nil then
                    error("invalid number")
                end
                pos = pos + #numberText
                return numberValue
            end
            error("unexpected token")
        end

        local value = parseValue(1)
        skipSpace()
        if pos <= length then
            error("trailing characters")
        end
        return value
    end)
    if not ok then
        ns:Debug("profiles: decode failed: " .. tostring(result))
        return false, ns.T("malformed data", "数据格式错误")
    end
    return true, result
end

local function BuildChecksum(text)
    local hash = 0
    for index = 1, #text do
        hash = (hash * 33 + text:byte(index)) % 4294967296
    end
    return string.format("%08x", hash)
end

local function BuildExportText()
    local profiles = EnsureDefaults()
    local savedCopy = DeepCopy(profiles.saved or {})
    local backupsCopy = DeepCopy(profiles.backups or {})
    local payload = table.concat({
        "saved=" .. EncodeValue(savedCopy, 0),
        "backups=" .. EncodeValue(backupsCopy, 0),
    }, "\n")
    return table.concat({
        FORMAT_HEADER_V2,
        "checksum=" .. BuildChecksum(payload),
        payload,
    }, "\n")
end

local function ImportFromText(text)
    local lines = {}
    for line in tostring(text or ""):gmatch("[^\r\n]+") do
        local trimmed = TrimText(line)
        if trimmed ~= "" then
            lines[#lines + 1] = trimmed
        end
    end
    if #lines == 0 then
        return false, ns.T("The import text is empty.", "导入文本为空。")
    end
    local header = lines[1]
    local isV2 = header == FORMAT_HEADER_V2
    if header ~= FORMAT_HEADER and not isV2 then
        return false, ns.T("Unrecognized export format.", "无法识别的导出格式。")
    end
    local savedText, backupsText, checksum
    local payloadLines = {}
    for index = 2, #lines do
        local line = lines[index]
        if line:sub(1, 9) == "checksum=" and checksum == nil then
            checksum = line:sub(10)
        elseif line:sub(1, 6) == "saved=" then
            savedText = line:sub(7)
            payloadLines[#payloadLines + 1] = line
        elseif line:sub(1, 8) == "backups=" then
            backupsText = line:sub(9)
            payloadLines[#payloadLines + 1] = line
        end
    end
    if isV2 then
        if not checksum then
            return false, ns.T("Export checksum is missing.", "导出数据缺少校验值。")
        end
        if BuildChecksum(table.concat(payloadLines, "\n")) ~= checksum then
            return false, ns.T("Export data failed checksum validation.", "导出数据校验失败。")
        end
    end
    if not savedText and not backupsText then
        return false, ns.T("No saved profiles or backups found in the text.",
            "文本中没有可导入的方案或备份。")
    end

    local saved = {}
    if savedText then
        local ok, decoded = DecodeText(savedText)
        if not ok then
            return false, ns.T("Failed to read saved profiles: ", "读取方案数据失败：") .. tostring(decoded)
        end
        if type(decoded) ~= "table" then
            return false, ns.T("Invalid saved profiles data.", "方案数据格式无效。")
        end
        saved = decoded
    end

    local backups = {}
    if backupsText then
        local ok, decoded = DecodeText(backupsText)
        if not ok then
            return false, ns.T("Failed to read backups: ", "读取备份数据失败：") .. tostring(decoded)
        end
        if type(decoded) ~= "table" then
            return false, ns.T("Invalid backup data.", "备份数据格式无效。")
        end
        backups = decoded
    end

    local profiles = EnsureDefaults()
    if profiles.settings.autoBackup then
        local okBackup, errBackup = pcall(CreateBackup, ns.T("Auto Backup", "自动备份"))
        if not okBackup then
            ns:LogError("profiles:import:autobackup", tostring(errBackup))
        end
    end
    local savedAdded = 0
    local savedUpdated = 0
    for name, snapshot in pairs(saved) do
        if type(name) == "string" and type(snapshot) == "table"
            and type(snapshot.modules) == "table" then
            local cleanName = TrimText(name)
            if cleanName ~= "" then
                if profiles.saved[cleanName] ~= nil then
                    savedUpdated = savedUpdated + 1
                else
                    savedAdded = savedAdded + 1
                end
                profiles.saved[cleanName] = {
                    at = tonumber(snapshot.at) or 0,
                    modules = SanitizeModulesMap(snapshot.modules),
                }
            end
        end
    end

    local existingIDs = {}
    for _, item in ipairs(profiles.backups) do
        if type(item) == "table" and item.id ~= nil then
            existingIDs[tostring(item.id)] = true
        end
    end
    local backupsAdded = 0
    for _, item in ipairs(backups) do
        if type(item) == "table" and type(item.modules) == "table" then
            local at = tonumber(item.at) or 0
            local id = item.id ~= nil and tostring(item.id) or ""
            if id == "" then
                id = MakeBackupID(profiles.backups, at, existingIDs)
            end
            if id ~= "" and not existingIDs[id] then
                existingIDs[id] = true
                profiles.backups[#profiles.backups + 1] = {
                    id = id,
                    name = tostring(item.name or ns.T("Imported Backup", "导入的备份")),
                    at = at,
                    modules = SanitizeModulesMap(item.modules),
                }
                backupsAdded = backupsAdded + 1
            end
        end
    end
    TrimBackups(profiles.backups)

    local totalSaved = savedAdded + savedUpdated
    if totalSaved == 0 and backupsAdded == 0 then
        return false, ns.T("No new entries were imported.", "没有导入新的条目。")
    end
    RequestUIRefresh()
    FireProfileEvent("imported", {
        savedAdded = savedAdded,
        savedUpdated = savedUpdated,
        backupsAdded = backupsAdded,
        formatVersion = isV2 and 2 or 1,
    })
    return true, string.format(ns.T("Imported %d saved profile(s) and %d backup(s).",
        "已导入 %d 个方案和 %d 个备份。"), totalSaved, backupsAdded)
end

-- Profiles settings helpers -----------------------------------------------------

local function SetProfileSetting(key, value)
    local profiles = EnsureDefaults()
    local settings = profiles.settings
    if key == "autoBackup" or key == "autoBackupOnLogin" then
        settings[key] = value and true or false
    elseif key == "maxBackups" then
        local limit = math.floor(tonumber(value) or DEFAULT_SETTINGS.maxBackups)
        if limit < 5 then
            limit = 5
        elseif limit > 50 then
            limit = 50
        end
        settings.maxBackups = limit
        TrimBackups(profiles.backups)
    end
    RequestUIRefresh()
end

-- Saved profiles view -----------------------------------------------------------

local function RefreshSavedView(page)
    local profiles = EnsureDefaults()
    local allEntries = {}
    for name, snapshot in pairs(profiles.saved or {}) do
        if type(name) == "string" and type(snapshot) == "table" then
            allEntries[#allEntries + 1] = { name = name, snapshot = snapshot }
        end
    end
    table.sort(allEntries, function(a, b)
        return tostring(a.name) < tostring(b.name)
    end)
    local query = page.savedSearch and page.savedSearch:GetText() or ""
    query = string.lower(TrimText(query))
    local entries = {}
    for _, entry in ipairs(allEntries) do
        if query == "" or string.find(string.lower(entry.name), query, 1, true) then
            entries[#entries + 1] = entry
        end
    end
    if page.savedList then
        page.savedList:SetData(entries)
        if page.savedList.empty then
            if #allEntries == 0 then
                page.savedList.empty:SetText(ns.T("No saved profiles yet. Save the current settings above.",
                    "暂无已保存方案，可在上方保存当前设置。"))
            else
                page.savedList.empty:SetText(ns.T("No matching profiles.", "没有匹配的方案。"))
            end
        end
    end
    if page.savedSummary then
        page.savedSummary:SetText(string.format(ns.T("%d saved profile(s)", "已保存 %d 个方案"), #allEntries))
    end
end

local function CreateSavedView(page, ctx)
    local UI = ns.UI

    local function SubmitSave(editbox)
        local name = TrimText(editbox and editbox:GetText() or "")
        if name == "" then
            ns:Print(ns.T("Enter a profile name first.", "请先输入方案名称。"))
            return
        end
        SaveCurrentProfile(name)
        ns:Print(string.format(ns.T("Saved profile '%s'.", "已保存方案“%s”。"), name))
        if editbox then
            editbox:SetText("")
            if editbox._refreshHint then
                editbox._refreshHint()
            end
            if editbox.hint and editbox.hint.SetShown then
                editbox.hint:SetShown(true)
            end
        end
        RefreshSavedView(page)
        RequestUIRefresh()
    end

    local saveBar = UI:CreateSectionBar(page, {
        title = ns.T("Save Current Settings as a Profile", "保存当前设置为方案"),
        width = 924,
        y = 0,
    })
    page.saveBar = saveBar

    local input = UI:CreateInput(page, {
        width = 320,
        height = 22,
        x = 0,
        y = -32,
        placeholder = ns.T("Profile name", "方案名称"),
        onEnter = function(_, editbox)
            SubmitSave(editbox)
        end,
    })
    page.saveInput = input

    UI:CreateButton(page, {
        text = ns.T("Save Profile", "保存方案"),
        width = 120,
        height = 22,
        x = 330,
        y = -32,
        onClick = function()
            SubmitSave(input)
        end,
    })

    local savedBar = UI:CreateSectionBar(page, {
        title = ns.T("Saved Profiles", "已保存方案"),
        stat = "",
        width = 924,
        y = -70,
    })
    page.savedBar = savedBar
    page.savedSummary = savedBar.stat
    local search = UI:CreateSearchBox(savedBar, {
        width = 220,
        height = 22,
        placeholder = ns.T("Search profiles…", "搜索方案…"),
        onChange = function()
            RefreshSavedView(page)
        end,
    })
    savedBar:AddControl(search, 0)
    page.savedSearch = search

    local listHolder = UI:CreatePanel(page, {
        width = 948,
        height = 332,
        x = 0,
        y = -102,
        variant = "transparent",
    })

    local list = UI:CreateList(listHolder, {
        rowHeight = ROW_HEIGHT,
        rowWidth = 928,
        rightInset = 20,
        emptyText = ns.T("No saved profiles yet. Save the current settings above.",
            "暂无已保存方案，可在上方保存当前设置。"),
        emptyX = 6,
        emptyY = -42,
        emptyWidth = 460,
        onBind = function(row, entry)
            if not row.title then
                row.title = UI:CreateLabel(row, {
                    kind = "value",
                    x = 8,
                    y = -4,
                    width = 560,
                })
                row.meta = UI:CreateLabel(row, {
                    kind = "secondary",
                    color = "muted",
                    x = 8,
                    y = -19,
                    width = 560,
                })
                row.applyButton = UI:CreateButton(row, {
                    text = ns.T("Apply", "应用"),
                    width = 64,
                    height = 22,
                    point = "RIGHT",
                    relativePoint = "RIGHT",
                    x = -8,
                    y = 0,
                    onClick = function()
                        local current = row.currentEntry
                        if not current then
                            return
                        end
                        ApplySavedProfile(current.name)
                        RefreshSavedView(page)
                        RequestUIRefresh()
                    end,
                })
                row.copyButton = UI:CreateButton(row, {
                    text = ns.T("Copy", "复制"),
                    width = 56,
                    height = 22,
                    point = "RIGHT",
                    relativeTo = row.applyButton,
                    relativePoint = "LEFT",
                    x = -6,
                    y = 0,
                    onClick = function()
                        local current = row.currentEntry
                        if not current then
                            return
                        end
                        local ok, newName = CopySavedProfile(current.name)
                        if ok then
                            ns:Print(string.format(ns.T("Copied profile to '%s'.", "已复制方案为“%s”。"),
                                tostring(newName)))
                            RefreshSavedView(page)
                            RequestUIRefresh()
                        else
                            ns:Print(tostring(newName or ""))
                        end
                    end,
                })
                row.deleteButton = UI:CreateButton(row, {
                    text = ns.T("Delete", "删除"),
                    width = 64,
                    height = 22,
                    point = "RIGHT",
                    relativeTo = row.copyButton,
                    relativePoint = "LEFT",
                    x = -6,
                    y = 0,
                    onClick = function()
                        local current = row.currentEntry
                        if not current then
                            return
                        end
                        UI:ShowConfirmDialog({
                            title = ns.T("Delete Profile", "删除方案"),
                            message = string.format(ns.T("Delete saved profile '%s'?", "确定删除已保存方案“%s”吗？"),
                                tostring(current.name)),
                            confirmText = ns.T("Delete", "删除"),
                            cancelText = ns.T("Cancel", "取消"),
                            danger = true,
                            onConfirm = function()
                                if DeleteSavedProfile(current.name) then
                                    RefreshSavedView(page)
                                    RequestUIRefresh()
                                end
                            end,
                        })
                    end,
                })
            end
            row.currentEntry = entry
            if entry then
                row.title:SetText(tostring(entry.name or ""))
                row.meta:SetText(FormatTimestamp(entry.snapshot and entry.snapshot.at) .. "  "
                    .. string.format(ns.T("%d modules", "%d 个模块"), CountSnapshotModules(entry.snapshot)))
            else
                row.title:SetText("")
                row.meta:SetText("")
            end
            row.onClick = nil
        end,
    })
    page.savedList = list
    page.savedEmpty = list.empty
    page._wmRefresh = function()
        RefreshSavedView(page)
    end
    RefreshSavedView(page)
end

-- Backups view ------------------------------------------------------------------

local function RefreshBackupsView(page)
    local profiles = EnsureDefaults()
    local allEntries = {}
    local backups = profiles.backups or {}
    for index = #backups, 1, -1 do
        local entry = backups[index]
        if type(entry) == "table" then
            allEntries[#allEntries + 1] = entry
        end
    end
    local query = page.backupsSearch and page.backupsSearch:GetText() or ""
    query = string.lower(TrimText(query))
    local entries = {}
    for _, entry in ipairs(allEntries) do
        local title = entry.name
        if title == nil or tostring(title) == "" then
            title = ns.T("Backup", "备份")
        end
        if query == "" or string.find(string.lower(tostring(title)), query, 1, true) then
            entries[#entries + 1] = entry
        end
    end
    if page.backupsList then
        page.backupsList:SetData(entries)
        if page.backupsList.empty then
            if #allEntries == 0 then
                page.backupsList.empty:SetText(ns.T("No backups yet. Create one manually or enable automatic backups in Settings.",
                    "暂无备份。可手动创建，或在设置中开启自动备份。"))
            else
                page.backupsList.empty:SetText(ns.T("No matching backups.", "没有匹配的备份。"))
            end
        end
    end
    if page.backupsSummary then
        page.backupsSummary:SetText(string.format(ns.T("%d backup(s), keeping up to %d",
            "共 %d 个备份，最多保留 %d 个"), #allEntries,
            tonumber(profiles.settings.maxBackups) or DEFAULT_SETTINGS.maxBackups))
    end
end

local function CreateBackupsView(page, ctx)
    local UI = ns.UI

    local manualBar = UI:CreateSectionBar(page, {
        title = ns.T("Manual Backup", "手动备份"),
        width = 924,
        y = 0,
    })
    page.backupsBar = manualBar

    local backupButton = UI:CreateButton(manualBar, {
        text = ns.T("Create Backup Now", "立即创建备份"),
        width = 150,
        height = 22,
        onClick = function()
            CreateBackup(ns.T("Manual Backup", "手动备份"))
            ns:Print(ns.T("Backup created.", "已创建备份。"))
            RefreshBackupsView(page)
            RequestUIRefresh()
        end,
    })
    manualBar:AddControl(backupButton, 0)

    local listBar = UI:CreateSectionBar(page, {
        title = ns.T("Backup List", "备份记录"),
        stat = "",
        width = 924,
        y = -44,
    })
    page.backupsListBar = listBar
    page.backupsSummary = listBar.stat
    local backupsSearch = UI:CreateSearchBox(listBar, {
        width = 220,
        height = 22,
        placeholder = ns.T("Search backups…", "搜索备份…"),
        onChange = function()
            RefreshBackupsView(page)
        end,
    })
    listBar:AddControl(backupsSearch, 0)
    page.backupsSearch = backupsSearch

    local listHolder = UI:CreatePanel(page, {
        width = 948,
        height = 336,
        x = 0,
        y = -76,
        variant = "transparent",
    })

    local list = UI:CreateList(listHolder, {
        rowHeight = ROW_HEIGHT,
        rowWidth = 928,
        rightInset = 20,
        emptyText = ns.T("No backups yet. Create one manually or enable automatic backups in Settings.",
            "暂无备份。可手动创建，或在设置中开启自动备份。"),
        emptyX = 6,
        emptyY = -42,
        emptyWidth = 500,
        onBind = function(row, entry)
            if not row.title then
                row.title = UI:CreateLabel(row, {
                    kind = "value",
                    x = 8,
                    y = -4,
                    width = 560,
                })
                row.meta = UI:CreateLabel(row, {
                    kind = "secondary",
                    color = "muted",
                    x = 8,
                    y = -19,
                    width = 560,
                })
                row.restoreButton = UI:CreateButton(row, {
                    text = ns.T("Restore", "恢复"),
                    width = 64,
                    height = 22,
                    point = "RIGHT",
                    relativePoint = "RIGHT",
                    x = -8,
                    y = 0,
                    onClick = function()
                        local current = row.currentEntry
                        if not current then
                            return
                        end
                        RestoreBackup(current)
                        RefreshBackupsView(page)
                        RequestUIRefresh()
                    end,
                })
                row.deleteButton = UI:CreateButton(row, {
                    text = ns.T("Delete", "删除"),
                    width = 64,
                    height = 22,
                    point = "RIGHT",
                    relativeTo = row.restoreButton,
                    relativePoint = "LEFT",
                    x = -6,
                    y = 0,
                    onClick = function()
                        local current = row.currentEntry
                        if not current then
                            return
                        end
                        local title = current.name
                        if title == nil or tostring(title) == "" then
                            title = ns.T("Backup", "备份")
                        end
                        UI:ShowConfirmDialog({
                            title = ns.T("Delete Backup", "删除备份"),
                            message = string.format(ns.T("Delete backup '%s'?", "确定删除备份“%s”吗？"),
                                tostring(title)),
                            confirmText = ns.T("Delete", "删除"),
                            cancelText = ns.T("Cancel", "取消"),
                            danger = true,
                            onConfirm = function()
                                if DeleteBackup(current) then
                                    RefreshBackupsView(page)
                                    RequestUIRefresh()
                                end
                            end,
                        })
                    end,
                })
            end
            row.currentEntry = entry
            if entry then
                local title = entry.name
                if title == nil or tostring(title) == "" then
                    title = ns.T("Backup", "备份")
                end
                row.title:SetText(tostring(title))
                row.meta:SetText(FormatTimestamp(entry.at) .. "  "
                    .. string.format(ns.T("%d modules", "%d 个模块"), CountSnapshotModules(entry)))
            else
                row.title:SetText("")
                row.meta:SetText("")
            end
            row.onClick = nil
        end,
    })
    page.backupsList = list
    page.backupsEmpty = list.empty
    page._wmRefresh = function()
        RefreshBackupsView(page)
    end
    RefreshBackupsView(page)
end

-- Data sync view ----------------------------------------------------------------

local function RefreshSyncView(page)
    local profiles = EnsureDefaults()
    local savedCount = 0
    for _ in pairs(profiles.saved or {}) do
        savedCount = savedCount + 1
    end
    local backupCount = #(profiles.backups or {})
    if page.syncStats then
        page.syncStats:SetText(string.format(ns.T("Export includes %d saved profile(s) and %d backup(s).",
            "导出内容包含 %d 个方案和 %d 个备份。"), savedCount, backupCount))
    end
end

local function CreateSyncView(page, ctx)
    local UI = ns.UI

    local function BuildExportSafely()
        local ok, text = pcall(BuildExportText)
        if not ok then
            ns:LogError("profiles:export", tostring(text))
            return nil
        end
        return text
    end

    local function ShowExport()
        local text = BuildExportSafely()
        if not text then
            return
        end
        if ns.UI and type(ns.UI.ShowViewerWindow) == "function" then
            local ok, err = pcall(ns.UI.ShowViewerWindow, ns.UI,
                ns.T("Data Sync Export", "数据同步导出"), text)
            if ok then
                return
            end
            ns:LogError("profiles:viewer", tostring(err))
        end
        if ctx and type(ctx.Copy) == "function" then
            ctx:Copy(text)
        end
    end

    local function CopyExport()
        local text = BuildExportSafely()
        if not text then
            return
        end
        if ctx and type(ctx.Copy) == "function" then
            ctx:Copy(text)
        elseif ns.API and type(ns.API.CopyText) == "function" then
            ns.API:CopyText(text)
        end
    end

    local exportBar = UI:CreateSectionBar(page, {
        title = ns.T("Export", "导出"),
        width = 456,
        x = 0,
        y = 0,
    })
    page.syncExportBar = exportBar
    UI:AttachTooltip(exportBar, function()
        return {
            title = ns.T("Export", "导出"),
            description = ns.T("Generate a deterministic text copy of all saved profiles and backups. Text contains only saved profiles and backups; module settings are not included.",
                "生成包含全部已保存方案与备份的文本副本，格式稳定，便于粘贴保存；文本仅包含方案与备份，不包含各模块设置。"),
        }
    end)

    local copyButton = UI:CreateButton(exportBar, {
        text = ns.T("Copy Export Text", "复制导出文本"),
        width = 140,
        height = 22,
        onClick = CopyExport,
    })
    exportBar:AddControl(copyButton, 6)
    local viewButton = UI:CreateButton(exportBar, {
        text = ns.T("View Export Text", "查看导出文本"),
        width = 140,
        height = 22,
        onClick = ShowExport,
    })
    exportBar:AddControl(viewButton, 6)

    local stats = UI:CreateLabel(page, {
        kind = "secondary",
        color = "muted",
        text = "",
        x = 0,
        y = -32,
        width = 456,
    })
    page.syncStats = stats

    local importBar = UI:CreateSectionBar(page, {
        title = ns.T("Import", "导入"),
        width = 456,
        x = 492,
        y = 0,
    })
    page.syncImportBar = importBar
    UI:AttachTooltip(importBar, function()
        return {
            title = ns.T("Import", "导入"),
            description = ns.T("Paste exported text below. Importing merges data: matching saved profiles are overwritten and existing backups are kept.",
                "在下方粘贴导出的文本。导入将合并数据：同名方案会被覆盖，已有备份保持不变。"),
        }
    end)

    local textArea = UI:CreateTextArea(page, {
        x = 492,
        y = -32,
        width = 456,
        height = 292,
    })
    local edit = textArea.edit
    page.importEdit = edit
    page.importArea = textArea

    local status = UI:CreateLabel(page, {
        kind = "secondary",
        color = "muted",
        text = "",
        x = 492,
        y = -360,
        width = 456,
        wrap = true,
    })
    page.syncStatus = status

    UI:CreateButton(page, {
        text = ns.T("Import", "导入"),
        width = 120,
        height = 22,
        x = 492,
        y = -332,
        onClick = function()
            local text = textArea:GetText() or ""
            if TrimText(text) == "" then
                status:SetText(ns.T("Paste exported data first.", "请先粘贴导出的数据。"))
                return
            end
            local okCall, success, message = pcall(ImportFromText, text)
            if not okCall then
                ns:LogError("profiles:import", tostring(success))
                status:SetText(ns.T("Import failed: ", "导入失败：") .. tostring(success))
                return
            end
            status:SetText(tostring(message or ""))
            if success then
                ns:Print(tostring(message or ""))
                RefreshSyncView(page)
                RequestUIRefresh()
            end
        end,
    })

    UI:CreateButton(page, {
        text = ns.T("Clear", "清空"),
        width = 100,
        height = 22,
        x = 620,
        y = -332,
        onClick = function()
            textArea:SetText("")
            if edit.ClearFocus then
                edit:ClearFocus()
            end
            status:SetText("")
        end,
    })

    page._wmRefresh = function()
        RefreshSyncView(page)
    end
    RefreshSyncView(page)
end

local function RefreshView(page)
    if page and page._wmRefresh then
        page._wmRefresh()
    end
end

local function ResetProfileSettings()
    local profiles = EnsureDefaults()
    local settings = profiles.settings
    settings.autoBackup = DEFAULT_SETTINGS.autoBackup
    settings.autoBackupOnLogin = DEFAULT_SETTINGS.autoBackupOnLogin
    settings.maxBackups = DEFAULT_SETTINGS.maxBackups
    TrimBackups(profiles.backups)
    FireProfileEvent("reset", { scope = "settings" })
    RequestUIRefresh()
    return true
end

-- Programmatic profile operations (also used by hooks/tests) -------------------
ns.ProfileOps = {
    Save = SaveCurrentProfile,
    Apply = ApplySavedProfile,
    Copy = CopySavedProfile,
    Delete = DeleteSavedProfile,
    CreateBackup = function(name)
        return CreateBackup(name)
    end,
    RestoreBackup = RestoreBackup,
    DeleteBackup = DeleteBackup,
    Export = BuildExportText,
    Import = ImportFromText,
    ResetSettings = ResetProfileSettings,
}

local manifest = {
    id = "profiles",
    api = 1,
    title = ns.T("Profiles", "配置方案"),
    description = ns.T("Save, restore, back up and transfer configuration profiles.",
        "保存、恢复、备份与迁移配置方案。"),
    category = "settings",
    order = 15,
    keywords = { "配置方案", "profiles", "profile", "方案", "备份", "backup", "同步", "sync" },
    hasSettings = true,
    views = {
        {
            id = "profiles.saved",
            title = ns.T("Profiles", "方案"),
            keywords = { "方案", "profiles", "保存", "save", "应用", "apply" },
            create = CreateSavedView,
            refresh = RefreshView,
        },
        {
            id = "profiles.backups",
            title = ns.T("Backups", "备份"),
            keywords = { "备份", "backups", "恢复", "restore" },
            create = CreateBackupsView,
            refresh = RefreshView,
        },
        {
            id = "profiles.sync",
            title = ns.T("Data Sync", "数据同步"),
            keywords = { "同步", "sync", "导出", "export", "导入", "import" },
            create = CreateSyncView,
            refresh = RefreshView,
        },
    },
    controls = {
        {
            type = "header",
            name = ns.T("Automatic Backups", "自动备份"),
        },
        {
            type = "boolean",
            key = "profiles.autoBackup",
            name = ns.T("Backup Before Apply or Restore", "应用或恢复前自动备份"),
            description = ns.T("Create a backup of the current module settings before applying a saved profile or restoring a backup.",
                "在应用保存的方案或恢复备份前，自动备份当前的模块设置。"),
            default = DEFAULT_SETTINGS.autoBackup,
            get = function()
                return EnsureDefaults().settings.autoBackup and true or false
            end,
            set = function(_, value)
                SetProfileSetting("autoBackup", value)
            end,
        },
        {
            type = "boolean",
            key = "profiles.autoBackupOnLogin",
            name = ns.T("Backup on Login", "登录时自动备份"),
            description = ns.T("Create a backup automatically after logging in.",
                "登录游戏后自动创建一次备份。"),
            default = DEFAULT_SETTINGS.autoBackupOnLogin,
            get = function()
                return EnsureDefaults().settings.autoBackupOnLogin and true or false
            end,
            set = function(_, value)
                SetProfileSetting("autoBackupOnLogin", value)
            end,
        },
        {
            type = "slider",
            key = "profiles.maxBackups",
            name = ns.T("Maximum Backups", "最多保留备份数"),
            description = ns.T("Oldest backups are removed when the list exceeds this limit.",
                "备份数量超过此上限时会自动移除最早的备份。"),
            min = 5,
            max = 50,
            step = 1,
            default = DEFAULT_SETTINGS.maxBackups,
            formatter = function(value)
                return string.format("%.0f", tonumber(value) or DEFAULT_SETTINGS.maxBackups)
            end,
            get = function()
                return tonumber(EnsureDefaults().settings.maxBackups) or DEFAULT_SETTINGS.maxBackups
            end,
            set = function(_, value)
                SetProfileSetting("maxBackups", value)
            end,
        },
    },
    OnEnable = function(module)
        local ok, err = pcall(function()
            local profiles = EnsureDefaults()
            if not profiles.settings.autoBackupOnLogin then
                return
            end
            CreateBackup(ns.T("Login Auto Backup", "登录自动备份"))
            ns:Debug(ns.T("Automatic login backup created.", "已创建登录自动备份。"))
        end)
        if not ok then
            ns:Debug("profiles: OnEnable failed: " .. tostring(err))
        end
    end,
}

WarbandMateAPI:DefineModule(manifest)
