local addonName, ns = ...
local L = ns.L
local UI = WarbandMateAPI and WarbandMateAPI:GetUI() or ns.UI

local Views = ns.Views or {}
ns.Views = Views
local CatalogView = {}
ns.CatalogView = CatalogView

local function Catalog()
    return ns.Macros
end

local function Data()
    return ns.Data
end

local function T(en, zh)
    return ns.isZh and zh or en
end

local function CategoryLabel(key)
    local catalog = Catalog()
    return catalog and catalog:GetCategoryName(key) or key or ""
end

local function ClassLabel(token)
    if not token or token == "" then
        return T("All", "全部")
    end
    local data = Data()
    return data and data:GetClassName(nil, token) or token
end

local function RaceLabel(token)
    if not token or token == "" then
        return T("All", "全部")
    end
    local data = Data()
    return data and data:GetRaceName(token) or token
end

local function SpecLabel(specID)
    if not specID or specID == 0 then
        return T("All", "全部")
    end
    local catalog = Catalog()
    return catalog and catalog:GetSpecName(specID) or tostring(specID)
end

local function TagsText(entry)
    local parts = {}
    if entry.classes and #entry.classes > 0 then
        local names = {}
        for _, token in ipairs(entry.classes) do
            names[#names + 1] = ClassLabel(token)
        end
        parts[#parts + 1] = string.format(T("Class: %s", "职业：%s"), table.concat(names, " / "))
    end
    if entry.specs and #entry.specs > 0 then
        local names = {}
        for _, specID in ipairs(entry.specs) do
            names[#names + 1] = SpecLabel(specID)
        end
        parts[#parts + 1] = string.format(T("Spec: %s", "专精：%s"), table.concat(names, " / "))
    end
    if entry.races and #entry.races > 0 then
        local names = {}
        for _, token in ipairs(entry.races) do
            names[#names + 1] = RaceLabel(token)
        end
        parts[#parts + 1] = string.format(T("Race: %s", "种族：%s"), table.concat(names, " / "))
    end
    if #parts == 0 then
        return T("Any character", "任意角色")
    end
    return table.concat(parts, "  ·  ")
end

local function PreviewBody(body)
    local text = tostring(body or "")
    text = text:gsub("[\r\n]+", " ")
    text = text:gsub("%s+", " ")
    if utf8 and utf8.len and utf8.offset then
        local ok, len = pcall(utf8.len, text)
        if ok and type(len) == "number" and len > 70 then
            local pos = utf8.offset(text, 71)
            if pos then
                return text:sub(1, pos - 1) .. "…"
            end
        end
    end
    if #text > 70 then
        return text:sub(1, 70) .. "…"
    end
    return text
end

function CatalogView.Create(page, ctx)
    local catalog = Catalog()
    local data = Data()
    if not catalog or not data then
        UI:CreateLabel(page, {
            kind = "muted",
            text = T("Macro catalog is unavailable.", "宏目录不可用。"),
            x = 0,
            y = 0,
            width = 440,
        })
        return
    end

    local state = {
        category = "all",
        classToken = nil,
        specID = nil,
        raceToken = nil,
        onlyMine = false,
        selectedKey = nil,
        entries = {},
        listView = nil,
        detail = {},
    }

    local left = UI:CreatePanel(page, {
        variant = "transparent",
        width = 468,
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 0, 0 },
            { "BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0 },
        },
    })
    local listHolder = UI:CreatePanel(left, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", left, "TOPLEFT", 0, -62 },
            { "BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, 0 },
        },
    })

    local function GetPlayerContext()
        local ok, classToken, specID, raceToken = pcall(catalog.GetPlayerContext, catalog)
        if not ok then
            return nil, nil, nil
        end
        return classToken, specID, raceToken
    end

    local function ComputeFiltered()
        local entries = catalog:GetFiltered(state.category, state.classToken, state.specID, state.raceToken)
        if state.onlyMine then
            local pClass, pSpec, pRace = GetPlayerContext()
            local filtered = {}
            for _, entry in ipairs(entries) do
                if catalog:IsCompatible(entry, pClass, pSpec, pRace) then
                    filtered[#filtered + 1] = entry
                end
            end
            entries = filtered
        end
        return entries
    end

    local function UpdateDetail(entry)
        local d = state.detail
        if not d.title then
            return
        end
        if not entry then
            d.title:SetText(L.WM_MAC_CAT_SELECT)
            d.description:SetText("")
            d.body:SetText("")
            d.tags:SetText("")
            d.notes:SetText("")
            d.macroName:SetText("")
            if d.copyButton then d.copyButton:SetEnabled(false) end
            if d.createButton then d.createButton:SetEnabled(false) end
            return
        end
        local body = catalog:GetBodyText(entry)
        d.title:SetText(tostring(entry.name or ""))
        d.description:SetText(tostring(entry.description or ""))
        d.body:SetText(body)
        d.tags:SetText(TagsText(entry))
        d.notes:SetText(tostring(entry.notes or ""))
        d.macroName:SetText(tostring(entry.macroName or catalog:GetMacroName(entry)))
        if d.copyButton then d.copyButton:SetEnabled(true) end
        if d.createButton then d.createButton:SetEnabled(true) end
    end

    local function UpdateCount()
        if state.countLabel then
            state.countLabel:SetText(string.format(L.WM_MAC_CAT_COUNT, #state.entries))
        end
    end

    local function Refresh()
        state.entries = ComputeFiltered()
        if state.listView then
            state.listView:SetData(state.entries)
        end
        local selected
        for _, entry in ipairs(state.entries) do
            if state.selectedKey and entry.id == state.selectedKey then
                selected = entry
                break
            end
        end
        if not selected then
            selected = state.entries[1]
            state.selectedKey = selected and selected.id or nil
        end
        UpdateDetail(selected)
        UpdateCount()
    end

    local categoryDropdown
    categoryDropdown = UI:CreateDropdown(left, {
        width = 140,
        x = 0,
        y = -2,
        items = function()
            local items = {}
            for _, category in ipairs(catalog.categories or {}) do
                local label = ns.isZh and category.nameZh or category.nameEn
                items[#items + 1] = {
                    value = category.key,
                    text = label,
                    selected = state.category == category.key,
                }
            end
            return items
        end,
        onChange = function(value)
            state.category = value or "all"
            categoryDropdown:SetText(L.WM_MAC_CAT_CATEGORY .. CategoryLabel(state.category))
            Refresh()
        end,
    })
    categoryDropdown:SetText(L.WM_MAC_CAT_CATEGORY .. CategoryLabel(state.category))

    local classDropdown
    classDropdown = UI:CreateDropdown(left, {
        width = 140,
        x = 148,
        y = -2,
        items = function()
            local items = { { value = "", text = T("All", "全部"), selected = state.classToken == nil } }
            for _, class in ipairs(data.classes or {}) do
                items[#items + 1] = {
                    value = class.token,
                    text = ns.isZh and class.nameZh or class.nameEn,
                    selected = state.classToken == class.token,
                }
            end
            return items
        end,
        onChange = function(value)
            state.classToken = (type(value) == "string" and value ~= "") and value or nil
            state.specID = nil
            classDropdown:SetText(L.WM_MAC_CAT_CLASS .. ClassLabel(state.classToken))
            Refresh()
        end,
    })
    classDropdown:SetText(L.WM_MAC_CAT_CLASS .. ClassLabel(state.classToken))

    local specDropdown
    specDropdown = UI:CreateDropdown(left, {
        width = 140,
        x = 0,
        y = -30,
        items = function()
            local items = { { value = 0, text = T("All", "全部"), selected = not state.specID } }
            local specs = state.classToken and catalog:GetSpecsForClass(state.classToken) or (catalog.specs or {})
            for _, spec in ipairs(specs) do
                items[#items + 1] = {
                    value = spec.id,
                    text = ns.isZh and spec.nameZh or spec.nameEn,
                    selected = state.specID == spec.id,
                }
            end
            return items
        end,
        onChange = function(value)
            local numeric = tonumber(value) or 0
            state.specID = numeric > 0 and numeric or nil
            specDropdown:SetText(L.WM_MAC_CAT_SPEC .. SpecLabel(state.specID))
            Refresh()
        end,
    })
    specDropdown:SetText(L.WM_MAC_CAT_SPEC .. SpecLabel(state.specID))

    local raceDropdown
    raceDropdown = UI:CreateDropdown(left, {
        width = 140,
        x = 148,
        y = -30,
        items = function()
            local items = { { value = "", text = T("All", "全部"), selected = state.raceToken == nil } }
            for _, race in ipairs(data.races or {}) do
                local label = ns.isZh and race.nameZh or race.nameEn
                items[#items + 1] = {
                    value = race.token,
                    text = label,
                    selected = state.raceToken == race.token,
                }
            end
            return items
        end,
        onChange = function(value)
            state.raceToken = (type(value) == "string" and value ~= "") and value or nil
            raceDropdown:SetText(L.WM_MAC_CAT_RACE .. RaceLabel(state.raceToken))
            Refresh()
        end,
    })
    raceDropdown:SetText(L.WM_MAC_CAT_RACE .. RaceLabel(state.raceToken))

    UI:CreateCheckbox(left, {
        x = 296,
        y = -7,
        checked = false,
        text = L.WM_MAC_CAT_ONLY_MINE,
        labelWidth = 160,
        onChange = function(checked)
            state.onlyMine = checked and true or false
            Refresh()
        end,
    })

    state.countLabel = UI:CreateLabel(left, {
        kind = "muted",
        text = "",
        x = 296,
        y = -40,
        width = 170,
        align = "right",
        wrap = false,
    })

    local listView = UI:CreateList(listHolder, {
        rowHeight = 30,
        rowWidth = 440,
        emptyText = L.WM_MAC_CAT_EMPTY,
        onSelect = function(entry)
            if entry then
                state.selectedKey = entry.id
                UpdateDetail(entry)
            end
        end,
        onBind = function(row, entry)
            if not row.nameText then
                row.nameText = UI:CreateLabel(row, {
                    kind = "bodyStrong",
                    color = "value",
                    x = 8,
                    y = -3,
                    width = 200,
                    wrap = false,
                })
                row.descText = UI:CreateLabel(row, {
                    kind = "muted",
                    x = 8,
                    y = -16,
                    width = 410,
                    wrap = false,
                })
            end
            if entry then
                row.nameText:SetText(tostring(entry.name or ""))
                local categoryLabel = CategoryLabel(entry.category)
                row.descText:SetText(categoryLabel .. " · " .. PreviewBody(catalog:GetBodyText(entry)))
            else
                row.nameText:SetText("")
                row.descText:SetText("")
            end
        end,
    })
    state.listView = listView

    local right = UI:CreatePanel(page, {
        variant = "panel",
        width = 456,
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 492, 0 },
            { "BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0 },
        },
    })

    state.detail.title = UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = L.WM_MAC_CAT_SELECT,
        x = 14,
        y = -12,
        width = 428,
        wrap = false,
    })
    state.detail.description = UI:CreateLabel(right, {
        kind = "secondary",
        color = "muted",
        text = "",
        x = 14,
        y = -32,
        width = 428,
        wrap = true,
    })
    UI:CreateLabel(right, {
        kind = "label",
        text = L.WM_MAC_CAT_BODY,
        x = 14,
        y = -58,
        width = 100,
        wrap = false,
    })
    state.detail.body = UI:CreateLabel(right, {
        kind = "body",
        color = "fieldValue",
        text = "",
        x = 14,
        y = -78,
        width = 428,
        wrap = true,
    })
    UI:CreateLabel(right, {
        kind = "label",
        text = L.WM_MAC_CAT_TAGS,
        x = 14,
        y = -148,
        width = 100,
        wrap = false,
    })
    state.detail.tags = UI:CreateLabel(right, {
        kind = "body",
        text = "",
        x = 14,
        y = -168,
        width = 428,
        wrap = true,
    })
    UI:CreateLabel(right, {
        kind = "label",
        text = L.WM_MAC_CAT_NOTES,
        x = 14,
        y = -206,
        width = 100,
        wrap = false,
    })
    state.detail.notes = UI:CreateLabel(right, {
        kind = "secondary",
        color = "muted",
        text = "",
        x = 14,
        y = -226,
        width = 428,
        wrap = true,
    })
    UI:CreateLabel(right, {
        kind = "label",
        text = T("Macro name", "宏名称"),
        x = 14,
        y = -270,
        width = 100,
        wrap = false,
    })
    state.detail.macroName = UI:CreateLabel(right, {
        kind = "body",
        color = "fieldValue",
        text = "",
        x = 14,
        y = -290,
        width = 428,
        wrap = false,
    })

    state.detail.copyButton = UI:CreateButton(right, {
        text = L.WM_MAC_CAT_COPY,
        width = 120,
        height = 22,
        point = "BOTTOMLEFT",
        relativeTo = right,
        relativePoint = "BOTTOMLEFT",
        x = 14,
        y = 14,
        onClick = function()
            local selected
            for _, entry in ipairs(state.entries) do
                if entry.id == state.selectedKey then
                    selected = entry
                    break
                end
            end
            if not selected then
                return
            end
            local body = catalog:GetBodyText(selected)
            if ctx and type(ctx.Copy) == "function" then
                ctx:Copy(body)
            elseif type(WarbandMateAPI) == "table" and type(WarbandMateAPI.CopyText) == "function" then
                pcall(WarbandMateAPI.CopyText, WarbandMateAPI, body)
            end
            if ctx and type(ctx.Print) == "function" then
                ctx:Print(L.WM_MAC_CAT_COPIED)
            end
        end,
    })

    local function CreateEntry(entry)
        local bodyEntry = {
            id = entry.id,
            name = entry.name,
            body = catalog:GetBodyText(entry),
            icon = entry.icon,
            macroName = entry.macroName,
        }
        local ok, result, extra = catalog:Create(bodyEntry, false)
        if ok then
            local macroName = catalog:GetMacroName(bodyEntry)
            if ctx and type(ctx.Print) == "function" then
                if result == "updated" then
                    ctx:Print(string.format(L.WM_MAC_CAT_UPDATED, macroName))
                else
                    ctx:Print(string.format(L.WM_MAC_CAT_CREATED, macroName))
                end
            end
            return
        end
        if extra then
            UI:ShowConfirmDialog({
                title = L.WM_MAC_CAT_CREATE,
                message = string.format(L.WM_MAC_CAT_OVERWRITE, catalog:GetMacroName(bodyEntry)),
                confirmText = L.WM_MAC_CAT_OVERWRITE_ACTION,
                onConfirm = function()
                    local okOverwrite, overwriteResult = catalog:Create(bodyEntry, true)
                    if ctx and type(ctx.Print) == "function" then
                        if okOverwrite then
                            ctx:Print(string.format(L.WM_MAC_CAT_UPDATED, catalog:GetMacroName(bodyEntry)))
                        else
                            ctx:Print(string.format(L.WM_MAC_CAT_FAILED, tostring(overwriteResult or "")))
                        end
                    end
                end,
            })
        elseif ctx and type(ctx.Print) == "function" then
            ctx:Print(string.format(L.WM_MAC_CAT_FAILED, tostring(result or "")))
        end
    end

    state.detail.createButton = UI:CreateButton(right, {
        text = L.WM_MAC_CAT_CREATE,
        width = 120,
        height = 22,
        variant = "primary",
        point = "BOTTOMLEFT",
        relativeTo = right,
        relativePoint = "BOTTOMLEFT",
        x = 142,
        y = 14,
        onClick = function()
            local selected
            for _, entry in ipairs(state.entries) do
                if entry.id == state.selectedKey then
                    selected = entry
                    break
                end
            end
            if selected then
                CreateEntry(selected)
            end
        end,
    })

    Refresh()
end

function CatalogView.Refresh(page, ctx)
    -- Filters and list refresh on interaction.
end
