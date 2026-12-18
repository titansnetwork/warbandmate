local addonName, ns = ...

-- Warband-wide profession data service shared by built-in and companion modules.
local Professions = {}
ns.Professions = Professions

local DEFS = {
    { id = "blacksmithing", en = "Blacksmithing", zh = "锻造", order = 20, line = 164 },
    { id = "engineering", en = "Engineering", zh = "工程学", order = 21, line = 202 },
    { id = "alchemy", en = "Alchemy", zh = "炼金术", order = 22, line = 171 },
    { id = "enchanting", en = "Enchanting", zh = "附魔", order = 23, line = 333 },
    { id = "herbalism", en = "Herbalism", zh = "草药学", order = 24, line = 182 },
    { id = "mining", en = "Mining", zh = "采矿", order = 25, line = 186 },
    { id = "leatherworking", en = "Leatherworking", zh = "制皮", order = 26, line = 165 },
    { id = "tailoring", en = "Tailoring", zh = "裁缝", order = 27, line = 197 },
    { id = "jewelcrafting", en = "Jewelcrafting", zh = "珠宝加工", order = 28, line = 755 },
    { id = "inscription", en = "Inscription", zh = "铭文", order = 29, line = 773 },
    { id = "skinning", en = "Skinning", zh = "剥皮", order = 30, line = 393 },
    { id = "fishing", en = "Fishing", zh = "钓鱼", order = 10, line = 356 },
    { id = "cooking", en = "Cooking", zh = "烹饪", order = 11, line = 185 },
    { id = "archaeology", en = "Archaeology", zh = "考古学", order = 12, line = 794 },
}

local DEF_BY_ID = {}
local DEF_BY_NAME = {}
local DEF_BY_LINE = {}
for _, def in ipairs(DEFS) do
    DEF_BY_ID[def.id] = def
    DEF_BY_NAME[string.lower(def.en)] = def.id
    DEF_BY_NAME[string.lower(def.zh)] = def.id
    if def.line then
        DEF_BY_LINE[def.line] = def.id
    end
end

local VERSION_LABELS = {
    current = { en = "Current", zh = "当前" },
}

function Professions:GetDef(profId)
    return DEF_BY_ID[profId]
end

function Professions:GetProfessionName(profId)
    local def = DEF_BY_ID[profId]
    if not def then
        return profId or ""
    end
    return ns.T(def.en, def.zh)
end

function Professions:GetVersionLabel(version)
    local item = VERSION_LABELS[version]
    if item then
        return ns.T(item.en, item.zh)
    end
    return tostring(version or "")
end

function Professions:GetProfessionIdByName(name)
    if type(name) ~= "string" then
        return nil
    end
    return DEF_BY_NAME[string.lower(name)]
end

local function EnsureStore()
    local db = ns.db
    if not db then
        return nil
    end
    db.professions = db.professions or {}
    db.professions.skills = db.professions.skills or {}
    db.professions.recipes = db.professions.recipes or {}
    db.professions.records = db.professions.records or {}
    return db.professions
end

function Professions:ScanCurrentCharacter()
    local store = EnsureStore()
    if not store then
        return
    end
    local key = ns.API:GetCurrentCharacterKey()
    if not key then
        return
    end
    local char = ns.db.characters and ns.db.characters[key]
    local charName = char and char.name or tostring(key):match("^([^%-]+)") or key
    if type(GetProfessions) == "function" and type(GetProfessionInfo) == "function" then
        local ok, prof1, prof2 = pcall(GetProfessions)
        if ok then
            for _, index in ipairs({ prof1, prof2 }) do
                if index then
                    local okInfo, name, icon, rank, maxRank, _, _, line = pcall(GetProfessionInfo, index)
                    if okInfo and name then
                        local profId = line and DEF_BY_LINE[line] or DEF_BY_NAME[string.lower(tostring(name))]
                        if profId then
                            store.skills[profId] = store.skills[profId] or {}
                            store.skills[profId].current = store.skills[profId].current or {}
                            store.skills[profId].current[key] = {
                                charKey = key,
                                charName = charName,
                                skill = tonumber(rank) or 0,
                                maxSkill = tonumber(maxRank) or 0,
                                at = time and time() or 0,
                            }
                        end
                    end
                end
            end
        end
    end
end

function Professions:GetVersionsWithData(profId, kind)
    local store = EnsureStore()
    local versions = {}
    if not store then
        return versions
    end
    if kind == "recipes" then
        local data = store.recipes[profId]
        if type(data) == "table" then
            for version, entries in pairs(data) do
                if type(entries) == "table" and next(entries) ~= nil then
                    versions[#versions + 1] = version
                end
            end
        end
    else
        local data = store.skills[profId]
        if type(data) == "table" then
            for version, entries in pairs(data) do
                if type(entries) == "table" and next(entries) ~= nil then
                    versions[#versions + 1] = version
                end
            end
        end
    end
    if #versions == 0 then
        versions[1] = "current"
    end
    return versions
end

function Professions:GetCurrentProfessionVersion(profId)
    return "current"
end

function Professions:GetSkillEntries(profId, version)
    local store = EnsureStore()
    local list = {}
    if not store then
        return list
    end
    local data = store.skills[profId] and store.skills[profId][version or "current"] or {}
    for _, entry in pairs(data) do
        list[#list + 1] = entry
    end
    table.sort(list, function(a, b)
        if (tonumber(a.skill) or 0) ~= (tonumber(b.skill) or 0) then
            return (tonumber(a.skill) or 0) > (tonumber(b.skill) or 0)
        end
        return tostring(a.charName or "") < tostring(b.charName or "")
    end)
    return list
end

function Professions:GetRecipeEntries(profId, version)
    local store = EnsureStore()
    if not store then
        return {}
    end
    return store.recipes[profId] and store.recipes[profId][version or "current"] or {}
end

function Professions:GetRecords(profId, limit)
    local store = EnsureStore()
    local list = {}
    if not store then
        return list
    end
    for _, record in ipairs(store.records[profId] or {}) do
        list[#list + 1] = record
    end
    local max = tonumber(limit) or 150
    while #list > max do
        table.remove(list, #list)
    end
    return list
end

function Professions:AddRecord(profId, record)
    local store = EnsureStore()
    if not store then
        return false
    end
    store.records[profId] = store.records[profId] or {}
    table.insert(store.records[profId], 1, record)
    while #store.records[profId] > 150 do
        table.remove(store.records[profId])
    end
    return true
end

function Professions:RegisterRecipeScan(profId, charKey, version, recipes)
    local store = EnsureStore()
    if not store then
        return false
    end
    store.recipes[profId] = store.recipes[profId] or {}
    store.recipes[profId][version or "current"] = recipes or {}
    return true
end

WarbandMateAPI:RegisterService("professions", 1, Professions)

-- Shared three-column workspace view -----------------------------------------
local function FindRosterCharacter(charKey)
    local db = ns.db
    local chars = type(db) == "table" and type(db.characters) == "table" and db.characters or nil
    return charKey and chars and chars[charKey] or nil
end

local function FormatRecordStamp(record)
    local at = tonumber(record.at) or 0
    if at <= 0 then
        return ""
    end
    if type(date) == "function" then
        local ok, text = pcall(date, "%m-%d %H:%M", at)
        if ok and type(text) == "string" then
            return text
        end
    end
    return ns.UI and type(ns.UI.FormatDateTime) == "function" and ns.UI:FormatDateTime(at) or ""
end

local function FormatRecordLine(record)
    local service = ns.Professions
    local versionLabel = service and type(service.GetVersionLabel) == "function"
        and service:GetVersionLabel(record.version) or tostring(record.version or "")
    if record.kind == "recipes" then
        return string.format(ns.T("%s recipes %d (learned %d)", "%s 配方 %d（已学 %d）"),
            versionLabel, tonumber(record.recipeCount) or 0, tonumber(record.learnedCount) or 0)
    end
    local delta = tonumber(record.delta) or 0
    if delta > 0 then
        return string.format(ns.T("%s skill %d/%d (+%d)", "%s 熟练度 %d/%d（+%d）"),
            versionLabel, tonumber(record.skill) or 0, tonumber(record.maxSkill) or 0, delta)
    end
    return string.format(ns.T("%s skill %d/%d", "%s 熟练度 %d/%d"),
        versionLabel, tonumber(record.skill) or 0, tonumber(record.maxSkill) or 0)
end

local function BuildWorkspace(panel, ctx, profId)
    local UI = ns.UI
    local service = ns.Professions
    service:ScanCurrentCharacter()
    local columns = {
        { x = 0, title = ns.T("Skills", "熟练度"), kind = "skills" },
        { x = 324, title = ns.T("Recipes", "配方"), kind = "recipes" },
        { x = 648, title = ns.T("Records", "记录"), kind = "records" },
    }
    local views = {}
    local skillVersion = service:GetCurrentProfessionVersion(profId)
    local recipeVersion = skillVersion
    for _, column in ipairs(columns) do
        local col = column
        local frame = UI:CreatePanel(panel, {
            width = 300,
            anchor = {
                { "TOPLEFT", panel, "TOPLEFT", col.x, 0 },
                { "BOTTOMLEFT", panel, "BOTTOMLEFT", col.x, 0 },
            },
            variant = "transparent",
        })
        UI:CreateLabel(frame, {
            kind = "sectionTitle",
            text = col.title,
            x = 0,
            y = 0,
            width = 300,
        })
        local listHolder = UI:CreatePanel(frame, {
            width = 300,
            anchor = {
                { "TOPLEFT", frame, "TOPLEFT", 0, -28 },
                { "BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0 },
            },
            variant = "transparent",
        })
        local emptyText
        if col.kind == "skills" then
            emptyText = ns.T("No profession data yet. Open a profession window to scan.",
                "还没有专业数据，请打开专业窗口以扫描。")
        elseif col.kind == "recipes" then
            emptyText = ns.T("No recipes recorded yet.", "还没有记录配方。")
        else
            emptyText = ns.T("No records yet.", "还没有记录。")
        end
        local rowHeight = col.kind == "records" and 38 or (col.kind == "skills" and 30 or 28)
        local list = UI:CreateList(listHolder, {
            rowHeight = rowHeight,
            rowWidth = 280,
            rightInset = 20,
            emptyText = emptyText,
            emptyX = 0,
            emptyY = -12,
            emptyWidth = 280,
            onBind = function(row, entry)
                if col.kind == "skills" then
                    if not row.characterRow then
                        row.characterRow = UI:CreateCharacterRow(row, {
                            width = 280,
                            height = 26,
                            x = 0,
                            y = -2,
                            showLevel = false,
                            showRealm = false,
                            showItemLevel = false,
                            showGold = false,
                            nameWidth = 112,
                            rightWidth = 76,
                            metaWidth = 40,
                        })
                    end
                    if entry then
                        local raw = FindRosterCharacter(entry.charKey) or entry.char
                        local classFields = raw or entry
                        row.characterRow:SetCharacter({
                            name = tostring(entry.charName or entry.name or (raw and raw.name) or "?"),
                            classFile = classFields.classFile or entry.classFile,
                            classToken = classFields.classToken or entry.classToken,
                            classID = classFields.classID or entry.classID,
                            className = classFields.className or entry.className,
                            class = classFields.class or entry.class,
                            meta = "",
                            rightText = string.format("%d/%d", tonumber(entry.skill) or 0, tonumber(entry.maxSkill) or 0),
                        })
                    else
                        row.characterRow:SetCharacter({ name = "", meta = "", rightText = "" })
                    end
                elseif col.kind == "recipes" then
                    if not row.recipeRow then
                        row.recipeRow = UI:CreateRecipeRow(row, {
                            width = 280,
                            height = 26,
                            x = 0,
                            y = -1,
                        })
                    end
                    if entry then
                        row.recipeRow:SetRecipe({
                            name = entry.name or entry.charName,
                            learned = entry.learned,
                            info = entry.info or (entry.learned and ns.T("Known", "已学") or ""),
                            skillUp = entry.skillUp,
                            recipeID = entry.recipeID or entry.id,
                        })
                    end
                else
                    if not row.characterRow then
                        row.characterRow = UI:CreateCharacterRow(row, {
                            width = 280,
                            height = 36,
                            x = 0,
                            y = -1,
                            twoLine = true,
                            showLevel = false,
                            showRealm = false,
                            showItemLevel = false,
                            showGold = false,
                            rightWidth = 70,
                        })
                    end
                    if entry then
                        local raw = FindRosterCharacter(entry.charKey)
                        row.characterRow:SetCharacter({
                            name = tostring(entry.charName or entry.charKey or (raw and raw.name) or "?"),
                            classFile = raw and raw.classFile,
                            classToken = raw and raw.classToken,
                            classID = raw and raw.classID,
                            className = raw and raw.className,
                            class = raw and raw.class,
                            meta = FormatRecordLine(entry),
                            rightText = FormatRecordStamp(entry),
                        })
                    else
                        row.characterRow:SetCharacter({ name = "", meta = "", rightText = "" })
                    end
                end
            end,
        })
        views[#views + 1] = { kind = col.kind, list = list }
    end
    local function Refresh()
        service:ScanCurrentCharacter()
        for _, item in ipairs(views) do
            local entries = {}
            if item.kind == "skills" then
                entries = service:GetSkillEntries(profId, skillVersion)
            elseif item.kind == "recipes" then
                entries = service:GetRecipeEntries(profId, recipeVersion)
            else
                entries = service:GetRecords(profId, 150)
            end
            item.list:SetData(entries)
        end
    end
    Refresh()
    panel.refresh = Refresh
end

for _, def in ipairs(DEFS) do
    if def.id ~= "fishing" and def.id ~= "cooking" and def.id ~= "archaeology" then
        WarbandMateAPI:DefineModule({
            id = def.id,
            api = 1,
            title = ns.T(def.en, def.zh),
            description = ns.T("Profession skills, recipes and records for every character.",
                "所有角色的该专业熟练度、配方与专业记录。"),
            category = "profession",
            order = def.order,
            keywords = { def.zh, def.en, "profession", "professions" },
            hasSettings = false,
            views = {
                {
                    id = def.id .. ".workspace",
                    title = ns.T("Overview", "总览"),
                    create = function(panel, ctx)
                        BuildWorkspace(panel, ctx, def.id)
                    end,
                    refresh = function(panel)
                        if panel.refresh then
                            panel.refresh()
                        end
                    end,
                },
            },
            commands = { { id = def.id, aliases = def.id == "blacksmithing" and { "bs" } or nil } },
            OnEnable = function()
                if ns.Professions and ns.Professions.ScanCurrentCharacter then
                    pcall(ns.Professions.ScanCurrentCharacter, ns.Professions)
                end
            end,
        })
    end
end
