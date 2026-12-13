local addonName, ns = ...
local L = ns.L

local Sync = {}
ns.Sync = Sync
ns:RegisterModule("Sync", Sync)

local EXPORT_PREFIX = "WARBANDMATE1:"

local function ImportedString(value)
    if type(value) == "string" then
        return value
    elseif type(value) == "number" then
        return tostring(value)
    end
    return nil
end

local function SanitizeCharacter(imported, key)
    imported.key = key
    imported.name = ImportedString(imported.name)
    imported.realm = ImportedString(imported.realm) or ""
    imported.faction = ImportedString(imported.faction)
    imported.raceName = ImportedString(imported.raceName)
    imported.raceFile = ImportedString(imported.raceFile)
    imported.raceID = tonumber(imported.raceID) or 0
    imported.className = ImportedString(imported.className)
    imported.classFile = ImportedString(imported.classFile)
    imported.classID = tonumber(imported.classID) or 0
    imported.specID = tonumber(imported.specID) or 0
    imported.specName = ImportedString(imported.specName)
    imported.role = ImportedString(imported.role)
    imported.level = tonumber(imported.level) or 0
    imported.ilvl = tonumber(imported.ilvl) or 0
    imported.gold = tonumber(imported.gold) or 0
    imported.lastSeen = tonumber(imported.lastSeen) or 0
    imported.lastZone = ImportedString(imported.lastZone)
    imported.notes = type(imported.notes) == "string" and imported.notes or ""

    local professions = {}
    if type(imported.professions) == "table" then
        for _, profession in ipairs(imported.professions) do
            if type(profession) == "table" and ImportedString(profession.name) then
                professions[#professions + 1] = {
                    name = ImportedString(profession.name),
                    icon = tonumber(profession.icon) or 0,
                    skill = tonumber(profession.skill) or 0,
                    maxSkill = tonumber(profession.maxSkill) or 0,
                }
            end
        end
    end
    imported.professions = professions

    local lockouts = {}
    if type(imported.lockouts) == "table" then
        for _, lockout in ipairs(imported.lockouts) do
            if type(lockout) == "table" and ImportedString(lockout.name) then
                lockouts[#lockouts + 1] = {
                    name = ImportedString(lockout.name),
                    difficulty = ImportedString(lockout.difficulty) or "",
                    reset = tonumber(lockout.reset) or 0,
                    progress = tonumber(lockout.progress) or 0,
                    total = tonumber(lockout.total) or 0,
                    isRaid = lockout.isRaid and true or false,
                    extended = lockout.extended and true or false,
                }
            end
        end
    end
    imported.lockouts = lockouts

    if type(imported.weekly) ~= "table" then
        imported.weekly = nil
    end
end

function Sync:BuildPayload()
    local chars = {}
    local count = 0

    for key, char in pairs(ns.db.chars or {}) do
        count = count + 1
        chars[key] = {
            key = char.key,
            name = char.name,
            realm = char.realm,
            faction = char.faction,
            raceName = char.raceName,
            raceFile = char.raceFile,
            raceID = char.raceID,
            className = char.className,
            classFile = char.classFile,
            classID = char.classID,
            specID = char.specID,
            specName = char.specName,
            role = char.role,
            level = char.level,
            ilvl = char.ilvl,
            gold = char.gold,
            professions = char.professions,
            lastSeen = char.lastSeen,
            lastZone = char.lastZone,
            notes = char.notes,
            lockouts = char.lockouts,
            weekly = char.weekly,
        }
    end

    return {
        v = ns.Data.exportVersion,
        dataVersion = ns.Data.version,
        exportedAt = time(),
        chars = chars,
    }, count
end

function Sync:Encode(payload, prefix)
    if not C_EncodingUtil or not C_EncodingUtil.SerializeJSON or not C_EncodingUtil.EncodeBase64 then
        return nil, "C_EncodingUtil is unavailable"
    end
    prefix = prefix or EXPORT_PREFIX

    local ok, json = pcall(C_EncodingUtil.SerializeJSON, payload, { ignoreSerializationErrors = true })
    if not ok or not json then
        return nil, "JSON serialization failed"
    end

    local packed = json
    if C_EncodingUtil.CompressString then
        local compressedOk, compressed = pcall(C_EncodingUtil.CompressString, json)
        if compressedOk and compressed then
            packed = compressed
        end
    end

    local encodedOk, encoded = pcall(C_EncodingUtil.EncodeBase64, packed)
    if not encodedOk or not encoded then
        return nil, "Base64 encoding failed"
    end

    return prefix .. encoded
end

function Sync:Decode(text, prefix)
    text = strtrim(text or "")
    if text == "" then
        return nil, "empty"
    end
    prefix = prefix or EXPORT_PREFIX
    if text:sub(1, #prefix) ~= prefix then
        return nil, "missing prefix"
    end

    if not C_EncodingUtil or not C_EncodingUtil.DecodeBase64 or not C_EncodingUtil.DeserializeJSON then
        return nil, "C_EncodingUtil is unavailable"
    end

    local encoded = text:sub(#prefix + 1):gsub("%s+", "")
    local decodeOk, decoded = pcall(C_EncodingUtil.DecodeBase64, encoded)
    if not decodeOk or not decoded then
        return nil, "Base64 decoding failed"
    end

    local data = decoded
    if C_EncodingUtil.DecompressString then
        local decompressOk, decompressed = pcall(C_EncodingUtil.DecompressString, decoded)
        if decompressOk and decompressed then
            data = decompressed
        end
    end

    local function TryParseJSON(source)
        local jsonOk, value = pcall(C_EncodingUtil.DeserializeJSON, source)
        if jsonOk and type(value) == "table" then
            return value
        end
        return nil
    end

    local payload = TryParseJSON(data)
    if not payload and data ~= decoded then
        payload = TryParseJSON(decoded)
    end
    if not payload then
        return nil, "JSON parsing failed"
    end

    return payload
end

function Sync:ExportText()
    local payload, count = self:BuildPayload()
    if count == 0 then
        return nil, 0, L.WM_SYNC_MSG_EXPORT_EMPTY
    end

    local text, err = self:Encode(payload)
    if not text then
        return nil, count, err
    end

    return text, count
end

function Sync:Import(text, overwrite)
    local payload, err = self:Decode(text)
    if not payload then
        return false, nil, nil, nil, err or L.WM_SYNC_MSG_IMPORT_BAD
    end

    if payload.v ~= ns.Data.exportVersion then
        return false, nil, nil, nil, "unsupported export version"
    end
    if type(payload.chars) ~= "table" then
        return false, nil, nil, nil, L.WM_SYNC_MSG_IMPORT_BAD
    end

    local added, updated, skipped = 0, 0, 0

    for key, imported in pairs(payload.chars) do
        if type(key) == "string" and type(imported) == "table" then
            SanitizeCharacter(imported, key)
        end

        if type(key) == "string" and type(imported) == "table" and type(imported.name) == "string" then
            local existing = ns.db.chars[key]
            if not existing then
                ns.db.chars[key] = imported
                added = added + 1
            elseif overwrite or (imported.lastSeen or 0) > (existing.lastSeen or 0) then
                ns.db.chars[key] = imported
                updated = updated + 1
            else
                skipped = skipped + 1
            end
        else
            skipped = skipped + 1
        end
    end

    if ns.Coverage then
        ns.Coverage:Invalidate()
    end
    if ns.UI then
        ns.UI:RequestRefresh()
    end

    return true, added, updated, skipped
end

function Sync:CopyExport(text)
    if ns:CopyText(text) then
        ns:Print(L.WM_SYNC_MSG_EXPORT_COPIED)
        return true
    end
    return false
end
