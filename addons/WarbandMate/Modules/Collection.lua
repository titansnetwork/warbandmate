local addonName, ns = ...

local UI = ns.UI
local Data = UI and UI.Data
local Collection = ns.Collection

local Views = {}
ns.CollectionViews = Views

local KIND_ORDER = { "mount", "pet", "toy", "heirloom", "transmog", "housing" }
local MAIN_CATEGORY_SET = {
    all = true,
    mount = true,
    pet = true,
    toy = true,
    heirloom = true,
    transmog = true,
    housing = true,
}
local KIND_COLOR_TOKEN = {
    mount = "accent",
    pet = "good",
    toy = "warn",
    heirloom = "info",
    transmog = "progressFill",
    housing = "accent",
}
local KIND_ICONS = {
    mount = "Interface\\Icons\\Ability_Mount_RidingHorse",
    pet = "Interface\\Icons\\Ability_Hunter_BeastCall",
    toy = "Interface\\Icons\\INV_Misc_Dice_02",
    heirloom = "Interface\\Icons\\INV_Scroll_08",
    transmog = "Interface\\Icons\\INV_Chest_Cloth_17",
    housing = "Interface\\Icons\\INV_Misc_Rune_01",
}
local SPECIAL_GROUP_ORDER = {
    "manuscripts", "soulshape", "dirigible", "pepe",
    "shapeshift", "warlock", "tametomes",
}
local SPECIAL_ICON = "Interface\\Icons\\INV_Misc_Book_09"
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

local function T(en, zh)
    return ns.T(en, zh)
end

local function Trim(text)
    if UI and UI.Trim then
        return UI.Trim(text)
    end
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function TextValue(value, fallback)
    if type(value) == "string" then
        return value
    end
    if value == nil then
        return fallback or ""
    end
    local ok, text = pcall(tostring, value)
    if ok and type(text) == "string" then
        return text
    end
    return fallback or ""
end

local function FormatCount(value)
    value = math.max(0, math.floor(tonumber(value) or 0))
    if UI and UI.FormatNumber then
        return UI:FormatNumber(value, { raw = true })
    end
    return tostring(value)
end

local function FormatPercent(value)
    value = tonumber(value) or 0
    return string.format("%.1f%%", value * 100)
end

local function FormatTimeShort(timestamp)
    timestamp = tonumber(timestamp) or 0
    if timestamp <= 0 then
        return "--"
    end
    if type(date) == "function" then
        local ok, text = pcall(date, "%m-%d %H:%M", timestamp)
        if ok and type(text) == "string" then
            return text
        end
    end
    if UI and UI.FormatDateTime then
        return UI:FormatDateTime(timestamp)
    end
    return tostring(timestamp)
end

local function GetIncludeTransmog(module)
    local settings = module and module.settings
    local options = settings and settings.options
    local historyOptions = options and options["collection.history"]
    if type(historyOptions) == "table" and historyOptions.includeTransmog ~= nil then
        return historyOptions.includeTransmog ~= false
    end
    return true
end

Views.GetIncludeTransmogOption = GetIncludeTransmog

local function GetExtras()
    return ns.CollectionExtras
end

local function SafeBoolCall(fnName, ...)
    local fn = rawget(_G, fnName)
    if type(fn) ~= "function" then
        return false
    end
    local ok, value = pcall(fn, ...)
    return ok and value == true
end

local function InCombat()
    return SafeBoolCall("InCombatLockdown")
end

local function GetItemLink(itemID)
    itemID = tonumber(itemID)
    if not itemID or itemID <= 0 then
        return nil
    end
    if Data and type(Data.Item) == "function" then
        local ok, item = pcall(Data.Item, itemID)
        if ok and type(item) == "table" and type(item.link) == "string" and item.link ~= "" then
            return item.link
        end
    end
    local cItem = rawget(_G, "C_Item")
    if type(cItem) == "table" then
        if type(cItem.GetItemLink) == "function" then
            local ok, link = pcall(cItem.GetItemLink, itemID)
            if ok and type(link) == "string" and link ~= "" then
                return link
            end
        end
        if type(cItem.GetItemInfo) == "function" then
            local ok, _, link = pcall(cItem.GetItemInfo, itemID)
            if ok and type(link) == "string" and link ~= "" then
                return link
            end
        end
    end
    if type(GetItemLink) == "function" then
        local ok, link = pcall(_G.GetItemLink, itemID)
        if ok and type(link) == "string" and link ~= "" then
            return link
        end
    end
    return nil
end

local function GetSpellLink(spellID)
    spellID = tonumber(spellID)
    if not spellID or spellID <= 0 then
        return nil
    end
    local cSpell = rawget(_G, "C_Spell")
    if type(cSpell) == "table" and type(cSpell.GetSpellLink) == "function" then
        local ok, link = pcall(cSpell.GetSpellLink, spellID)
        if ok and type(link) == "string" and link ~= "" then
            return link
        end
    end
    if type(GetSpellLink) == "function" then
        local ok, link = pcall(_G.GetSpellLink, spellID)
        if ok and type(link) == "string" and link ~= "" then
            return link
        end
    end
    return nil
end

local function IsSpecialEntry(entry)
    return type(entry) == "table" and (entry.isSpecial == true or entry.groupKey ~= nil)
end

local function BuildNativeTooltip(entry)
    if type(entry) ~= "table" then
        return nil
    end
    if IsSpecialEntry(entry) then
        local raw = type(entry.raw) == "table" and entry.raw or {}
        local itemID = tonumber(raw.itemID or entry.itemID)
        if itemID and itemID > 0 then
            return {
                kind = "item",
                id = itemID,
                itemID = itemID,
                name = entry.name,
            }
        end
        local spellID = tonumber(raw.spellID)
        if spellID and spellID > 0 then
            return {
                kind = "spell",
                id = spellID,
                spellID = spellID,
                name = entry.name,
            }
        end
        return nil
    end
    if entry.kind == "mount" then
        return {
            kind = "mount",
            id = entry.id,
            mountID = entry.id,
            spellID = entry.spellID,
            itemID = entry.itemID,
            name = entry.name,
        }
    elseif entry.kind == "pet" then
        return {
            kind = "pet",
            id = entry.id,
            speciesID = entry.id,
            itemID = entry.itemID,
            name = entry.name,
            description = entry.description,
            sourceText = entry.sourceText,
        }
    elseif entry.kind == "toy" then
        return {
            kind = "toy",
            id = entry.id,
            itemID = entry.itemID or entry.id,
            name = entry.name,
        }
    elseif entry.kind == "transmog" then
        local itemID = tonumber(entry.itemID)
        if itemID and itemID > 0 then
            return {
                kind = "transmog",
                id = itemID,
                itemID = itemID,
                name = entry.name,
            }
        end
        return nil
    elseif entry.kind == "heirloom" then
        local itemID = tonumber(entry.itemID or entry.id)
        if itemID and itemID > 0 then
            return { kind = "item", id = itemID, itemID = itemID, name = entry.name }
        end
        return nil
    elseif entry.kind == "housing" then
        local itemID = tonumber(entry.itemID)
        if itemID and itemID > 0 then
            return { kind = "item", id = itemID, itemID = itemID, name = entry.name }
        end
        return nil
    end
    local itemID = tonumber(entry.itemID)
    if itemID and itemID > 0 then
        return { kind = "item", id = itemID, itemID = itemID, name = entry.name }
    end
    return nil
end

local function EntryLink(entry)
    if type(entry) ~= "table" then
        return ""
    end
    if IsSpecialEntry(entry) then
        local raw = type(entry.raw) == "table" and entry.raw or {}
        local itemID = tonumber(raw.itemID)
        if itemID and itemID > 0 then
            return GetItemLink(itemID) or ("[" .. tostring(entry.name or itemID) .. "]")
        end
        local spellID = tonumber(raw.spellID)
        if spellID and spellID > 0 then
            return GetSpellLink(spellID) or tostring(entry.name or spellID)
        end
        return tostring(entry.name or entry.key or "")
    end
    if entry.kind == "mount" then
        if entry.itemID and tonumber(entry.itemID) > 0 then
            local link = GetItemLink(entry.itemID)
            if link then
                return link
            end
        end
        local spellLink = GetSpellLink(entry.spellID)
        if spellLink then
            return spellLink
        end
        local journal = rawget(_G, "C_MountJournal")
        if type(journal) == "table" and type(journal.GetMountLink) == "function" and entry.spellID then
            local ok, link = pcall(journal.GetMountLink, entry.spellID)
            if ok and type(link) == "string" and link ~= "" then
                return link
            end
        end
        return "[" .. tostring(entry.name or entry.key or "") .. "]"
    elseif entry.kind == "pet" then
        local itemID = tonumber(entry.itemID)
        if itemID and itemID > 0 then
            local link = GetItemLink(itemID)
            if link then
                return link
            end
        end
        return "[" .. tostring(entry.name or entry.key or "") .. "]"
    elseif entry.kind == "transmog" then
        local itemID = tonumber(entry.itemID)
        if itemID and itemID > 0 then
            local link = GetItemLink(itemID)
            if link then
                return link
            end
        end
        return "[" .. tostring(entry.name or entry.key or "") .. "]"
    end
    local itemID = tonumber(entry.itemID or (entry.kind == "heirloom" and entry.id) or nil)
    if itemID and itemID > 0 then
        local link = GetItemLink(itemID)
        if link then
            return link
        end
    end
    return "[" .. tostring(entry.name or entry.key or "") .. "]"
end

local function HotkeyFooter()
    return T(
        "Click/Ctrl+Click: Preview · Shift+Click: Send link\nShift+Ctrl+Click: Wishlist · Alt+Click: Open Collection · Right-click: Wishlist",
        "左键/Ctrl+左键：预览 · Shift+左键：发送链接\nShift+Ctrl+左键：心愿单 · Alt+左键：打开藏品 · 右键：心愿单")
end

local function BuildEntryTooltip(entry)
    if not entry then
        return nil
    end
    if IsSpecialEntry(entry) then
        local Extras = GetExtras()
        local base = Extras and Extras.GetEntryTooltip(entry) or nil
        local fields = {}
        for _, field in ipairs((base and base.fields) or entry.fields or {}) do
            fields[#fields + 1] = field
        end
        fields[#fields + 1] = {
            T("Wishlist", "心愿单"),
            Collection:IsTarget(entry.key) and T("Yes", "是") or T("No", "否"),
        }
        return {
            title = (base and base.title) or entry.name or "",
            status = (base and base.status) or {
                text = entry.statusLabel or "",
                kind = entry.statusKind or "muted",
            },
            fields = fields,
            footer = HotkeyFooter(),
            width = 360,
        }
    end
    local fields = {}
    fields[#fields + 1] = { T("Type", "类型"), Collection:GetKindLabel(entry.kind) }
    fields[#fields + 1] = { T("Expansion", "资料片"), Collection:GetExpansionLabel(entry.expansionKey) }
    local sourceValue = entry.sourceText
    if type(sourceValue) ~= "string" or sourceValue == "" then
        sourceValue = Collection:GetSourceLabel(entry.sourceKey)
    end
    if entry.kind == "transmog" and (tonumber(entry.sourceCount) or 0) > 1 then
        sourceValue = sourceValue .. " · " .. string.format(T("%d sources", "%d 个来源"), entry.sourceCount)
    end
    fields[#fields + 1] = { T("Source", "来源"), sourceValue }
    if entry.kind == "heirloom" then
        if tonumber(entry.upgradeLevel) then
            fields[#fields + 1] = { T("Upgrade level", "升级等级"), tostring(entry.upgradeLevel) }
        end
        if tonumber(entry.minLevel) or tonumber(entry.maxLevel) then
            fields[#fields + 1] = {
                T("Level range", "等级范围"),
                string.format("%s - %s", tostring(entry.minLevel or "?"), tostring(entry.maxLevel or "?")),
            }
        end
    elseif entry.kind == "housing" then
        fields[#fields + 1] = { T("Decor ID", "装饰 ID"), tostring(entry.id or "?") }
        fields[#fields + 1] = {
            T("Owned", "拥有"),
            string.format(T("Stored %d · Placed %d", "库存 %d · 摆放 %d"),
                tonumber(entry.stored) or 0, tonumber(entry.placed) or 0),
        }
    end
    if entry.description and entry.description ~= "" then
        fields[#fields + 1] = { T("Description", "描述"), entry.description }
    end
    fields[#fields + 1] = {
        T("Wishlist", "心愿单"),
        Collection:IsTarget(entry.key) and T("Yes", "是") or T("No", "否"),
    }
    local statusText = entry.collected and T("Collected", "已收集") or T("Not collected", "未收集")
    if entry.isNew then
        statusText = statusText .. " · " .. T("New this build", "本版本新增")
    end
    return {
        title = entry.name or "",
        status = {
            text = statusText,
            kind = entry.collected and "good" or "muted",
        },
        fields = fields,
        footer = HotkeyFooter(),
        width = 340,
    }
end

local function FitText(text, maxWidth, fontKey)
    text = tostring(text or "")
    if text == "" or type(UI.MeasureText) ~= "function" then
        return text
    end
    local ok, width = pcall(UI.MeasureText, UI, text, fontKey or "secondary")
    if not ok or type(width) ~= "number" or width <= maxWidth then
        return text
    end
    local chars = {}
    local index = 1
    while index <= #text do
        local byte = text:byte(index)
        local step = 1
        if byte >= 240 then
            step = 4
        elseif byte >= 224 then
            step = 3
        elseif byte >= 192 then
            step = 2
        end
        chars[#chars + 1] = text:sub(index, index + step - 1)
        index = index + step
    end
    for count = #chars - 1, 1, -1 do
        local candidate = table.concat(chars, "", 1, count) .. "…"
        local ok2, width2 = pcall(UI.MeasureText, UI, candidate, fontKey or "secondary")
        if ok2 and type(width2) == "number" and width2 <= maxWidth then
            return candidate
        end
    end
    return "…"
end

-- Shared collection grid page --------------------------------------------------

local function SpecialGroupKeys()
    local Extras = GetExtras()
    if Extras and type(Extras.GetGroups) == "function" then
        local keys = {}
        local ok, groups = pcall(Extras.GetGroups)
        if ok and type(groups) == "table" then
            for _, def in ipairs(groups) do
                keys[#keys + 1] = def.key
            end
        end
        if #keys > 0 then
            return keys
        end
    end
    return SPECIAL_GROUP_ORDER
end

local function SpecialCategoryTitle(key)
    local Extras = GetExtras()
    if Extras and type(Extras.GetGroupDefinition) == "function" then
        local ok, def = pcall(Extras.GetGroupDefinition, key)
        if ok and type(def) == "table" then
            return T(def.titleEn or key, def.titleZh or key)
        end
    end
    return tostring(key or "")
end

local function CategoryTitle(key)
    if key == "all" then
        return T("All Types", "全部类型")
    elseif MAIN_CATEGORY_SET[key] then
        return Collection:GetKindLabel(key)
    end
    return SpecialCategoryTitle(key)
end

local function CategoryIcon(key)
    if key == "all" then
        return "Interface\\Icons\\INV_Misc_Book_09"
    elseif MAIN_CATEGORY_SET[key] then
        return KIND_ICONS[key] or FALLBACK_ICON
    end
    local Extras = GetExtras()
    if Extras and type(Extras.GetGroupIcon) == "function" then
        local ok, icon = pcall(Extras.GetGroupIcon, key)
        if ok and icon then
            return icon
        end
    end
    return SPECIAL_ICON
end

local function CategoryProgress(key)
    local summary = Collection:GetSummary()
    if key == "all" then
        local total, collected, uncollected = 0, 0, 0
        for _, kind in ipairs(KIND_ORDER) do
            local info = summary.byKind and summary.byKind[kind]
            if info and info.built then
                total = total + (info.total or 0)
                collected = collected + (info.collected or 0)
                uncollected = uncollected + (info.uncollected or 0)
            end
        end
        return {
            total = total,
            collected = collected,
            uncollected = uncollected,
            percent = total > 0 and collected / total or 0,
            built = summary.byKind and summary.byKind.mount and summary.byKind.mount.built or false,
        }
    elseif MAIN_CATEGORY_SET[key] then
        local info = summary.byKind and summary.byKind[key] or {}
        return {
            total = info.total or 0,
            collected = info.collected or 0,
            uncollected = info.uncollected or 0,
            percent = info.percent or 0,
            built = info.built == true,
            disabled = not Collection:IsKindEnabled(key),
        }
    end
    local Extras = GetExtras()
    if Extras and type(Extras.GetProgress) == "function" then
        local ok, progress = pcall(Extras.GetProgress, key)
        if ok and progress then
            return progress
        end
    end
    return { total = 0, collected = 0, uncollected = 0, percent = 0, built = false }
end

local function SendEntryLink(entry, ctx)
    if not entry then
        return false
    end
    local link = EntryLink(entry)
    if type(link) ~= "string" or link == "" then
        link = "[" .. tostring(entry.name or entry.key or "") .. "]"
    end
    local insert = rawget(_G, "ChatEdit_InsertLink")
    if type(insert) == "function" then
        local ok, inserted = pcall(insert, link)
        if ok and inserted then
            return true
        end
    end
    local getActive = rawget(_G, "ChatEdit_GetActiveWindow")
    if type(getActive) == "function" then
        local ok, editBox = pcall(getActive)
        if ok and editBox and type(editBox.Insert) == "function" then
            local okInsert = pcall(editBox.Insert, editBox, link)
            if okInsert then
                return true
            end
        end
    end
    local modified = rawget(_G, "HandleModifiedItemClick")
    if type(modified) == "function" then
        local ok, handled = pcall(modified, link)
        if ok and handled then
            return true
        end
    end
    if ctx and type(ctx.Print) == "function" then
        ctx:Print(string.format(T("Collection link: %s", "藏品链接：%s"), link))
    end
    return false
end

local function OfficialCollectionTab(entry)
    if not entry or IsSpecialEntry(entry) then
        return nil
    end
    local kind = entry.kind
    if kind == "mount" then
        return rawget(_G, "COLLECTIONS_JOURNAL_TAB_INDEX_MOUNTS") or 1
    elseif kind == "pet" then
        return rawget(_G, "COLLECTIONS_JOURNAL_TAB_INDEX_PETS") or 2
    elseif kind == "toy" then
        return rawget(_G, "COLLECTIONS_JOURNAL_TAB_INDEX_TOYS") or 3
    elseif kind == "heirloom" then
        return rawget(_G, "COLLECTIONS_JOURNAL_TAB_INDEX_HEIRLOOMS") or 4
    elseif kind == "transmog" then
        return rawget(_G, "COLLECTIONS_JOURNAL_TAB_INDEX_APPEARANCES") or 5
    end
    return nil
end

local function OpenOfficialCollection(entry, ctx)
    if InCombat() then
        if ctx and type(ctx.Print) == "function" then
            ctx:Print(T("Cannot open the collection journal in combat.", "战斗中无法打开藏品界面。"))
        end
        return false
    end
    local toggle = rawget(_G, "ToggleCollectionsJournal")
    if type(toggle) == "function" then
        local tab = OfficialCollectionTab(entry)
        local ok
        if tab then
            ok = pcall(toggle, tab)
        else
            ok = pcall(toggle)
        end
        if ok then
            return true
        end
    end
    if ctx and type(ctx.Print) == "function" then
        ctx:Print(T("Official collection journal is unavailable.", "官方藏品界面不可用。"))
    end
    return false
end

local function TryCallGlobal(name, ...)
    local fn = rawget(_G, name)
    if type(fn) ~= "function" then
        return false
    end
    local results = { pcall(fn, ...) }
    if not results[1] then
        return false
    end
    return results[2] ~= false
end

local function PreviewEntry(entry, ctx)
    if not entry then
        return false
    end
    if InCombat() then
        if ctx and type(ctx.Print) == "function" then
            ctx:Print(T("Cannot preview collections in combat.", "战斗中无法预览藏品。"))
        end
        return false
    end
    local itemID = tonumber(entry.itemID)
    if IsSpecialEntry(entry) then
        local raw = type(entry.raw) == "table" and entry.raw or {}
        itemID = tonumber(raw.itemID or itemID)
    end
    local itemLink = itemID and GetItemLink(itemID) or nil
    local kind = entry.kind
    if IsSpecialEntry(entry) then
        if itemLink and TryCallGlobal("DressUpItemLink", itemLink) then
            return true
        end
        if itemLink and TryCallGlobal("DressUpLink", itemLink) then
            return true
        end
        return OpenOfficialCollection(entry, ctx)
    end
    if kind == "mount" then
        local spellLink = GetSpellLink(entry.spellID)
        if not spellLink then
            local journal = rawget(_G, "C_MountJournal")
            if type(journal) == "table" and type(journal.GetMountLink) == "function" and entry.spellID then
                local ok, link = pcall(journal.GetMountLink, entry.spellID)
                if ok and type(link) == "string" and link ~= "" then
                    spellLink = link
                end
            end
        end
        if spellLink and TryCallGlobal("DressUpMountLink", spellLink) then
            return true
        end
        if itemLink and TryCallGlobal("DressUpMountLink", itemLink) then
            return true
        end
        if itemLink and TryCallGlobal("DressUpItemLink", itemLink) then
            return true
        end
    elseif kind == "pet" then
        if itemLink and TryCallGlobal("DressUpBattlePetLink", itemLink) then
            return true
        end
        local journal = rawget(_G, "C_PetJournal")
        if type(journal) == "table" and type(journal.GetPetInfoBySpeciesID) == "function" then
            local results = { pcall(journal.GetPetInfoBySpeciesID, entry.id) }
            if results[1] then
                local creatureID = tonumber(results[5])
                local displayID = tonumber(results[13]) or tonumber(results[12])
                if creatureID and displayID and TryCallGlobal("DressUpBattlePet",
                    creatureID, displayID, entry.id)
                then
                    return true
                end
            end
        end
        if itemLink and TryCallGlobal("DressUpItemLink", itemLink) then
            return true
        end
    elseif kind == "transmog" then
        if itemLink and TryCallGlobal("DressUpItemLink", itemLink) then
            return true
        end
        if itemLink and TryCallGlobal("DressUpTransmogLink", itemLink) then
            return true
        end
    else
        if itemLink and TryCallGlobal("DressUpItemLink", itemLink) then
            return true
        end
        if itemLink and TryCallGlobal("DressUpLink", itemLink) then
            return true
        end
    end
    return OpenOfficialCollection(entry, ctx)
end

local function ToggleWishlistEntry(entry, ctx, panel)
    if not entry then
        return false
    end
    local enabled = Collection:ToggleWishlist(entry.key)
    if enabled == nil then
        return false
    end
    if ctx and type(ctx.Print) == "function" then
        ctx:Print(enabled
            and string.format(T("Added to wishlist: %s", "已加入心愿单：%s"), tostring(entry.name or entry.key))
            or string.format(T("Removed from wishlist: %s", "已移出心愿单：%s"), tostring(entry.name or entry.key)))
    end
    return true
end

local function HandleEntryClick(card, entry, mouseButton, down, ctx, panel, state)
    if not entry then
        return
    end
    local shift = SafeBoolCall("IsShiftKeyDown")
    local ctrl = SafeBoolCall("IsControlKeyDown")
    local alt = SafeBoolCall("IsAltKeyDown")
    if shift and ctrl then
        ToggleWishlistEntry(entry, ctx, panel)
    elseif shift then
        SendEntryLink(entry, ctx)
    elseif ctrl then
        PreviewEntry(entry, ctx)
    elseif alt then
        OpenOfficialCollection(entry, ctx)
    elseif mouseButton == "RightButton" then
        ToggleWishlistEntry(entry, ctx, panel)
    else
        PreviewEntry(entry, ctx)
    end
end

local function BindCollectionCard(card, entry, panel, ctx)
    local collected = entry.collected == true
    local native = BuildNativeTooltip(entry)
    local detail = BuildEntryTooltip(entry)
    local iconTooltip = native and { native = native, delay = 0 } or detail
    local qualityColor = entry.quality and Data and Data.QualityColor
        and Data.QualityColor(entry.quality) or nil
    if qualityColor == nil and Data and type(Data.QualityColor) == "function" then
        qualityColor = Data.QualityColor(1)
    end
    card:SetData({
        entry = entry,
        name = entry.name or entry.key,
        meta = nil,
        icon = entry.icon,
        iconAtlas = entry.iconAtlas,
        qualityColor = qualityColor,
        collected = collected,
        unobtainable = entry.unobtainable == true,
        isNew = entry.isNew == true,
        favorite = Collection:IsTarget(entry.key),
        iconTooltip = iconTooltip,
        detailTooltip = detail,
    })
end

local function BuildCatalogPage(panel, ctx, opts)
    opts = opts or {}
    local wishlistOnly = opts.wishlistOnly == true
    local Extras = GetExtras()
    if Extras and type(Extras.EnsureHooks) == "function" then
        Extras.EnsureHooks()
    end
    local state = {
        text = "",
        kind = opts.initialKind or "mount",
        specialGroup = nil,
        results = {},
        meta = {},
        suppress = false,
        wishlistOnly = wishlistOnly,
    }
    if not MAIN_CATEGORY_SET[state.kind] or state.kind == "all" then
        state.kind = "mount"
    end
    panel._collectionState = state

    local search, summaryLabel, progressBar, journalButton, gridHolder, grid
    local categoryPanel, categoryList, categoryListHolder

    local function SpecialKeys()
        return SpecialGroupKeys()
    end

    local function ZeroProgress()
        return { total = 0, collected = 0, uncollected = 0, percent = 0, built = Collection:IsReady() }
    end

    local function BuildWishlistProgress()
        local progress = {}
        local keys = { "all" }
        progress.all = ZeroProgress()
        for _, kind in ipairs(KIND_ORDER) do
            keys[#keys + 1] = kind
            progress[kind] = ZeroProgress()
        end
        for _, groupKey in ipairs(SpecialKeys()) do
            keys[#keys + 1] = groupKey
            progress[groupKey] = ZeroProgress()
        end
        local targets = Collection:GetTargets() or {}
        for index = 1, #targets do
            local entry = targets[index]
            if type(entry) == "table" then
                local collected = entry.collected == true
                local buckets = {}
                local kind = entry.kind
                if kind and MAIN_CATEGORY_SET[kind] and kind ~= "all" then
                    buckets[#buckets + 1] = progress.all
                    if progress[kind] then
                        buckets[#buckets + 1] = progress[kind]
                    end
                elseif entry.groupKey and progress[entry.groupKey] then
                    buckets[#buckets + 1] = progress[entry.groupKey]
                end
                for _, bucket in ipairs(buckets) do
                    bucket.total = bucket.total + 1
                    if collected then
                        bucket.collected = bucket.collected + 1
                    else
                        bucket.uncollected = bucket.uncollected + 1
                    end
                end
            end
        end
        for _, key in ipairs(keys) do
            local bucket = progress[key]
            bucket.percent = bucket.total > 0 and (bucket.collected / bucket.total) or 0
        end
        return progress
    end

    -- Left category rail (six main kinds + seven special collections) --------
    categoryPanel = UI:CreatePanel(panel, {
        variant = "transparent",
        width = 220,
        anchor = {
            { "TOPLEFT", panel, "TOPLEFT", 0, 0 },
            { "BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 0 },
        },
    })
    UI:CreateLabel(categoryPanel, {
        kind = "sectionTitle",
        text = wishlistOnly and T("Wishlist", "心愿单") or T("Categories", "分类"),
        x = 0,
        y = -6,
        width = 200,
        wrap = false,
    })
    categoryListHolder = UI:CreatePanel(categoryPanel, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", categoryPanel, "TOPLEFT", 0, -32 },
            { "BOTTOMRIGHT", categoryPanel, "BOTTOMRIGHT", 0, 0 },
        },
    })

    local SelectCategory
    categoryList = UI:CreateList(categoryListHolder, {
        name = wishlistOnly and "collection.wishlist.categories" or "collection.categories",
        rowHeight = 48,
        rowWidth = 196,
        rightInset = 24,
        rowBackground = false,
        onBind = function(row, entry)
            if not row.card then
                row.card = UI:CreateCard(row, {
                    width = 196,
                    height = 44,
                    x = 0,
                    y = -2,
                    onClick = function()
                        if row.entry and SelectCategory then
                            SelectCategory(row.entry.key)
                        end
                    end,
                })
                row.icon = UI:CreateIcon(row.card, {
                    size = 24,
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 10,
                    y = 0,
                })
                row.titleLabel = UI:CreateLabel(row.card, {
                    kind = "bodyStrong",
                    text = "",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 42,
                    y = 0,
                    width = 76,
                    wrap = false,
                })
                row.countLabel = UI:CreateLabel(row.card, {
                    kind = "secondary",
                    text = "",
                    point = "RIGHT",
                    relativePoint = "RIGHT",
                    x = -10,
                    y = 0,
                    width = 64,
                    align = "right",
                    wrap = false,
                    color = "muted",
                })
                UI:AttachTooltip(row.card, function()
                    local data = row.entry
                    if not data then
                        return nil
                    end
                    local progress = data.progress or {}
                    local total = tonumber(progress.total) or 0
                    local collected = tonumber(progress.collected) or 0
                    local desc
                    if wishlistOnly then
                        desc = T("Wishlist progress", "心愿单进度")
                    elseif data.isSpecial then
                        desc = T("Special collection progress", "特殊收藏进度")
                    else
                        desc = T("Collection progress", "藏品收集进度")
                    end
                    local fields = {
                        { T("Collected", "已收集"), string.format("%d / %d", collected, total) },
                        { T("Missing", "未收集"), tostring(tonumber(progress.uncollected) or math.max(0, total - collected)) },
                    }
                    if data.isSpecial and tonumber(progress.unobtainable) and tonumber(progress.unobtainable) > 0 then
                        fields[#fields + 1] = { T("Unobtainable", "不可获得"), tostring(progress.unobtainable) }
                    end
                    return {
                        title = data.title,
                        description = desc,
                        fields = fields,
                        width = 260,
                    }
                end)
            end
            row.entry = entry
            row.progress = entry.progress
            row.icon:SetIcon(entry.icon or FALLBACK_ICON)
            row.titleLabel:SetText(TextValue(FitText(entry.title or "", 76, "bodyStrong")))
            local progress = entry.progress or {}
            local total = tonumber(progress.total) or 0
            local collected = tonumber(progress.collected) or 0
            if progress.disabled then
                row.countLabel:SetText(TextValue("—"))
                row.icon:SetAlpha(0.45)
            else
                row.countLabel:SetText(TextValue(total > 0
                    and string.format("%s/%s", FormatCount(collected), FormatCount(total))
                    or "—"))
                row.icon:SetAlpha(1)
            end
            local isSpecial = not MAIN_CATEGORY_SET[entry.key]
            local selected = isSpecial and state.specialGroup == entry.key
                or (not isSpecial and not state.specialGroup and state.kind == entry.key)
            row.card:SetState(selected and "selected" or "normal")
            row.card._wmSelected = selected
        end,
    })

    -- Right content panel -------------------------------------------------------
    local contentPanel = UI:CreatePanel(panel, {
        variant = "transparent",
        width = 704,
        anchor = {
            { "TOPLEFT", panel, "TOPLEFT", 244, 0 },
            { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0 },
        },
    })

    search = UI:CreateSearchBox(contentPanel, {
        x = 0,
        y = 0,
        width = 360,
        height = 24,
        placeholder = T("Search name, source or ID...", "搜索名称、来源或 ID…"),
        debounce = 0.15,
        onChange = function(text)
            if state.suppress then
                return
            end
            state.text = text or ""
            if panel._applyFilter then
                panel._applyFilter()
            end
        end,
    })

    summaryLabel = UI:CreateLabel(contentPanel, {
        kind = "secondary",
        text = "",
        x = 0,
        y = -32,
        width = 426,
        wrap = false,
        color = "muted",
    })
    progressBar = UI:CreateProgressBar(contentPanel, {
        width = 250,
        height = 8,
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = 438,
        y = -34,
    })
    journalButton = UI:CreateButton(contentPanel, {
        text = T("Open Collection", "打开藏品"),
        width = 124,
        height = 24,
        point = "TOPRIGHT",
        relativePoint = "TOPRIGHT",
        x = -12,
        y = 0,
        tooltip = {
            title = T("Open Collection", "打开藏品"),
            description = T("Open the game's native Collections Journal for full official browsing.",
                "打开游戏自带的藏品界面进行完整官方浏览。"),
        },
        onClick = function()
            OpenOfficialCollection(nil, ctx)
        end,
    })

    gridHolder = UI:CreatePanel(contentPanel, {
        variant = "transparent",
        width = 704,
        anchor = {
            { "TOPLEFT", contentPanel, "TOPLEFT", 0, -56 },
            { "BOTTOMRIGHT", contentPanel, "BOTTOMRIGHT", 0, 0 },
        },
    })
    grid = UI:CreateCardGrid(gridHolder, {
        name = wishlistOnly and "collection.wishlist" or "collection.catalog",
        width = 680,
        cardWidth = 216,
        cardHeight = 76,
        gapX = 16,
        gapY = 12,
        rightInset = 24,
        overscanRows = 2,
        emptyText = T("Reading collection data...", "正在读取藏品数据…"),
        emptyX = 6,
        emptyY = -8,
        emptyWidth = 660,
        onBind = function(card, entry)
            BindCollectionCard(card, entry, panel, ctx)
        end,
        onClick = function(card, entry, index, mouseButton, down)
            HandleEntryClick(card, entry, mouseButton, down, ctx, panel, state)
        end,
    })

    local function RefreshCategoryRail()
        local entries = {}
        local selectedIndex
        local keys = {}
        for _, kind in ipairs(KIND_ORDER) do
            keys[#keys + 1] = kind
        end
        for _, key in ipairs(SpecialKeys()) do
            keys[#keys + 1] = key
        end
        for _, key in ipairs(keys) do
            local isSpecial = not MAIN_CATEGORY_SET[key]
            local progress
            if wishlistOnly then
                progress = state.wishlistProgress and state.wishlistProgress[key] or ZeroProgress()
            else
                progress = CategoryProgress(key)
            end
            entries[#entries + 1] = {
                key = key,
                title = CategoryTitle(key),
                icon = CategoryIcon(key),
                isSpecial = isSpecial,
                progress = progress,
            }
            if (isSpecial and state.specialGroup == key)
                or (not isSpecial and not state.specialGroup and state.kind == key)
            then
                selectedIndex = #entries
            end
        end
        categoryList:SetData(entries)
        if type(categoryList.Select) == "function" and selectedIndex then
            pcall(categoryList.Select, categoryList, selectedIndex)
        end
    end

    local ApplyFilter
    SelectCategory = function(key)
        if not key then
            return
        end
        if MAIN_CATEGORY_SET[key] then
            if not state.specialGroup and state.kind == key then
                return
            end
            state.kind = key
            state.specialGroup = nil
        else
            if state.specialGroup == key then
                return
            end
            state.kind = "special"
            state.specialGroup = key
        end
        ApplyFilter()
    end

    ApplyFilter = function()
        if state.suppress then
            return
        end
        Collection:EnsureBuilt()
        if wishlistOnly then
            state.wishlistProgress = BuildWishlistProgress()
        end
        RefreshCategoryRail()
        local clientState = Collection:GetState()
        local special = state.specialGroup ~= nil
        local results, meta = {}, {}
        if special then
            if Extras and type(Extras.Query) == "function" then
                results, meta = Extras.Query({
                    group = state.specialGroup,
                    text = state.text,
                    sort = "category",
                })
            end
            results = results or {}
            meta = meta or {}
            if wishlistOnly then
                local filtered = {}
                for index = 1, #results do
                    if Collection:IsTarget(results[index].key) then
                        filtered[#filtered + 1] = results[index]
                    end
                end
                results = filtered
            end
            meta.visible = #results
            state.results = results
            state.meta = meta
            grid:SetData(results)
            local total, collected, uncollected, ratio
            if wishlistOnly then
                local bucket = state.wishlistProgress[state.specialGroup] or ZeroProgress()
                total = bucket.total or 0
                collected = bucket.collected or 0
                uncollected = bucket.uncollected or 0
                ratio = bucket.percent or 0
            else
                local progress = CategoryProgress(state.specialGroup)
                total = progress.total or 0
                collected = progress.collected or 0
                uncollected = progress.uncollected or 0
                ratio = progress.percent or 0
            end
            progressBar:SetValue(ratio)
            if wishlistOnly then
                summaryLabel:SetText(TextValue(string.format(
                    T("Wishlist %d · Collected %d · Showing %d",
                        "心愿单 %d 项 · 已收集 %d · 显示 %d 项"),
                    total, collected, #results)))
            else
                summaryLabel:SetText(TextValue(string.format(
                    T("Collected %d / %d · Missing %d · Showing %d",
                        "已收集 %d / %d · 未收集 %d · 显示 %d 项"),
                    collected, total, uncollected, #results)))
            end
        elseif wishlistOnly then
            results, meta = Collection:Query({
                text = state.text,
                kind = state.kind,
                status = "targets",
                sort = "expansion",
            })
            results = results or {}
            meta = meta or {}
            meta.visible = #results
            state.results = results
            state.meta = meta
            grid:SetData(results)
            local progress = state.wishlistProgress[state.kind] or state.wishlistProgress.all
            summaryLabel:SetText(TextValue(string.format(
                T("Wishlist %d · Collected %d · Showing %d",
                    "心愿单 %d 项 · 已收集 %d · 显示 %d 项"),
                progress.total or 0, progress.collected or 0, #results)))
            progressBar:SetValue(progress.percent or 0)
        else
            results, meta = Collection:Query({
                text = state.text,
                kind = state.kind,
                sort = "expansion",
            })
            results = results or {}
            meta = meta or {}
            state.results = results
            state.meta = meta
            grid:SetData(results)
            local category = CategoryProgress(state.kind)
            local ratio = (category.total or 0) > 0
                and ((category.collected or 0) / category.total) or 0
            progressBar:SetValue(ratio)
            if clientState.building then
                summaryLabel:SetText(TextValue(string.format(T("%s · %d shown", "%s · 已显示 %d 项"),
                    clientState.progressText or T("Reading collection data...", "正在读取藏品数据…"),
                    #results)))
            elseif clientState.ready then
                if (category.total or 0) > 0 then
                    summaryLabel:SetText(TextValue(string.format(
                        T("Collected %d / %d · Missing %d · Showing %d",
                            "已收集 %d / %d · 未收集 %d · 显示 %d 项"),
                        category.collected or 0, category.total or 0,
                        category.uncollected or 0, #results)))
                else
                    summaryLabel:SetText(TextValue(string.format(T("Showing %d entries", "显示 %d 项"), #results)))
                end
            else
                summaryLabel:SetText(TextValue(T("No data yet.", "尚无数据。")))
            end
        end
        if grid.empty then
            if clientState.building and #results == 0 and not special then
                grid.empty:SetText(TextValue(T("Reading collection data...", "正在读取藏品数据…")))
            elseif #results == 0 then
                if wishlistOnly and (not state.wishlistProgress or (state.wishlistProgress.all.total or 0) == 0)
                    and state.text == ""
                then
                    grid.empty:SetText(TextValue(T("No wishlist entries yet. Right-click a collection card to add it.",
                        "还没有心愿单条目。右键点击藏品卡片即可加入。")))
                elseif wishlistOnly then
                    grid.empty:SetText(TextValue(T("No wishlist entries match this search.",
                        "没有符合搜索条件的心愿单条目。")))
                else
                    grid.empty:SetText(TextValue(T("No entries match this search.",
                        "没有符合搜索条件的条目。")))
                end
            end
        end
    end

    panel._applyFilter = ApplyFilter

    panel._refresh = function()
        Collection:EnsureBuilt()
        if Extras and type(Extras.ClearCache) == "function" then
            pcall(Extras.ClearCache)
        end
        if panel._applyFilter then
            panel._applyFilter()
        end
    end

    local listener = function(reason)
        if not panel._applyFilter or state.suppress then
            return
        end
        if reason == "progress" then
            local clientState = Collection:GetState()
            if clientState.building then
                if not wishlistOnly and not state.specialGroup and summaryLabel then
                    summaryLabel:SetText(TextValue(string.format(T("%s · %d shown", "%s · 已显示 %d 项"),
                        clientState.progressText or T("Reading collection data...", "正在读取藏品数据…"),
                        #state.results)))
                end
                if grid.empty and #state.results == 0 and not state.specialGroup then
                    grid.empty:SetText(TextValue(T("Reading collection data...", "正在读取藏品数据…")))
                end
                RefreshCategoryRail()
            end
            return
        end
        if reason == "built" or reason == "targets" or reason == "recent" then
            panel._applyFilter()
        end
    end
    Collection:Subscribe(listener)

    panel.search = search
    panel.summaryLabel = summaryLabel
    panel.progressBar = progressBar
    panel.journalButton = journalButton
    panel.grid = grid
    panel.list = grid
    panel.categoryList = categoryList
    panel._collectionListener = listener
    panel._applyFilter = ApplyFilter
    panel._refresh()
end

function Views.CreateCatalog(panel, ctx)
    BuildCatalogPage(panel, ctx, {
        wishlistOnly = false,
        initialKind = "mount",
    })
end

function Views.RefreshCatalog(panel, ctx)
    if panel and panel._refresh then
        panel._refresh()
    end
end

function Views.CreateWishlist(panel, ctx)
    BuildCatalogPage(panel, ctx, {
        wishlistOnly = true,
        initialKind = "mount",
    })
end

function Views.RefreshWishlist(panel, ctx)
    if panel and panel._refresh then
        panel._refresh()
    end
end

-- Manifest ---------------------------------------------------------------------

local function PrintNewCollected(ctx, entries)
    if ctx:GetOption("notify") ~= true then
        return
    end
    for index = 1, #entries do
        local entry = entries[index]
        ctx:Print(string.format(T("New collection entry: %s (%s)",
            "新获得藏品：%s（%s）"),
            tostring(entry.name or entry.key), Collection:GetKindLabel(entry.kind)))
    end
end

local function ApplyLootPreviewMigration(module)
    local settings = module and module.settings
    if type(settings) ~= "table" then
        return false
    end
    if type(settings.migrations) == "table" and settings.migrations.lootPreview then
        return false
    end
    local registry = ns.Registry
    local oldModule = registry and type(registry.GetModule) == "function"
        and registry:GetModule("dungeon") or nil
    if oldModule and type(registry.Prepare) == "function" then
        pcall(registry.Prepare, registry, oldModule)
    end
    local oldValues = oldModule and oldModule.settings and oldModule.settings.values
    if type(oldValues) == "table" and oldValues["dungeon.lootPreview"] ~= nil then
        settings.values = type(settings.values) == "table" and settings.values or {}
        if settings.values["collection.lootPreview"] == nil then
            settings.values["collection.lootPreview"] = oldValues["dungeon.lootPreview"] and true or false
        end
    end
    return true
end

local function MigrateLootPreviewSetting(module)
    local db = module and (module.db or ns.db) or ns.db
    if ns.Migrations and type(ns.Migrations.Run) == "function" then
        return ns.Migrations:Run(db, "collection.lootPreview", function()
            return ApplyLootPreviewMigration(module)
        end, { token = 1 })
    end
    return ApplyLootPreviewMigration(module)
end

local manifest = {
    id = "collection",
    api = 1,
    title = T("Collection", "藏品"),
    description = T("Warband-wide mounts, pets, toys, heirlooms, appearances, housing decor and special collection categories with a three-column icon+name card grid, search, collection progress, native previews and a wishlist.",
        "战团坐骑、宠物、玩具、传家宝、外观、营区装饰与特殊收藏分类的三列图标+名称卡片网格，提供搜索、收集进度、原生预览与心愿单。"),
    category = "collection",
    order = 30,
    keywords = {
        "collection", "collections", "warband", "mount", "pet", "toy", "heirloom",
        "transmog", "appearance", "housing", "decor", "wishlist", "preview", "target",
        "progress", "收藏", "战团藏品", "藏品", "图鉴", "收集", "坐骑", "宠物", "玩具",
        "传家宝", "外观", "幻化", "营区", "装饰", "心愿单", "预览", "目标",
    },
    hasSettings = true,
    OnEnable = MigrateLootPreviewSetting,
    views = {
        {
            id = "collection.catalog",
            title = T("Collection", "藏品目录"),
            keywords = { "catalog", "grid", "search", "mount", "pet", "toy", "heirloom", "transmog", "appearance", "housing", "special", "manuscripts", "dragonriding", "soulshapes", "dirigible", "pepe", "druid", "warlock", "hunter", "tomes", "skill books",
                "藏品", "网格", "搜索", "坐骑", "宠物", "玩具", "传家宝", "外观", "幻化", "营区", "特殊收藏", "手稿", "灵魂形态", "发掘者飞艇", "佩佩", "德鲁伊", "术士", "猎人技能书" },
            create = Views.CreateCatalog,
            refresh = Views.RefreshCatalog,
        },
        {
            id = "collection.wishlist",
            title = T("Wishlist", "心愿单"),
            keywords = { "wishlist", "targets", "favorites", "saved", "wish", "心愿单", "目标", "收藏清单" },
            create = Views.CreateWishlist,
            refresh = Views.RefreshWishlist,
        },
    },
    features = {
        {
            id = "collection.history",
            group = T("History", "记录"),
            order = 10,
            name = T("Track Collection History", "记录获得历史与版本新增"),
            description = T("Keep a compact snapshot to record newly collected entries and entries added by a client patch.",
                "保存精简快照，用于记录新获得的藏品条目与客户端补丁新增条目。"),
            default = true,
            keywords = { "history", "recent", "snapshot", "patch", "new", "历史", "最近获得", "快照", "补丁", "新增" },
            options = {
                {
                    key = "includeTransmog",
                    type = "boolean",
                    default = true,
                    name = T("Include Appearances", "包含外观"),
                    description = T("Scan appearance collections too. Turning this off speeds up the first scan.",
                        "同时整理外观收藏；关闭后可加快首次读取速度。"),
                    keywords = { "transmog", "appearance", "scan", "外观", "幻化", "扫描" },
                },
                {
                    key = "notify",
                    type = "boolean",
                    default = false,
                    name = T("Chat Notification on New Collectibles", "新获得时聊天提示"),
                    description = T("Print a chat message when a newly collected entry is detected.",
                        "检测到新获得的藏品条目时在聊天框提示。"),
                    keywords = { "notify", "chat", "alert", "提示", "聊天", "提醒" },
                },
            },
            activate = function(ctx)
                local includeTransmog = ctx:GetOption("includeTransmog") ~= false
                local notify = ctx:GetOption("notify") == true
                Collection:Configure({
                    history = true,
                    includeTransmog = includeTransmog,
                    notify = notify,
                })
                local handler = function(entries)
                    PrintNewCollected(ctx, entries)
                end
                Collection:SetNewCollectedHandler(handler)
                if type(ctx.AddCleanup) == "function" then
                    ctx:AddCleanup(function()
                        if Collection:GetNewCollectedHandler() == handler then
                            Collection:SetNewCollectedHandler(nil)
                        end
                    end)
                end
                -- Delay the first background collection scan well past login so
                -- loading and the first world frames stay responsive.
                ctx:NewTimer(45, function()
                    Collection:EnsureBuilt()
                end)
                local events = {
                    NEW_MOUNT_ADDED = "mount",
                    NEW_TOY_ADDED = "toy",
                    PET_JOURNAL_LIST_UPDATE = "pet",
                    NEW_PET_ADDED = "pet",
                    TRANSMOG_COLLECTION_UPDATE = "transmog",
                    TRANSMOG_CATEGORY_UPDATE = "transmog",
                    TRANSMOG_SET_COLLECTION_UPDATE = "transmog",
                }
                for event, kind in pairs(events) do
                    ctx:RegisterEvent(event, function()
                        Collection:ScheduleRefresh(kind, 2.0)
                    end)
                end
            end,
            deactivate = function(ctx)
                Collection:Configure({ history = false, notify = false })
            end,
            applyOption = function(ctx, key, value)
                if key == "includeTransmog" then
                    Collection:Configure({ includeTransmog = value ~= false })
                    Collection:EnsureBuilt()
                elseif key == "notify" then
                    Collection:Configure({ notify = value == true })
                end
                if ns.UI and ns.UI.RequestRefresh then
                    ns.UI:RequestRefresh()
                end
            end,
        },
    },
    controls = {
        {
            type = "header",
            name = T("General", "通用"),
        },
        {
            type = "boolean",
            key = "collection.lootPreview",
            name = T("Ctrl+click loot try-on preview", "Ctrl+点击战利品试穿预览"),
            description = T("Show the character try-on preview panel when Ctrl+clicking loot in dungeon route loot lists or the item loot list. The preview stays hidden by default.",
                "在副本详情战利品列表或物品列表中 Ctrl+点击物品时显示角色试穿预览面板；默认不显示。"),
            default = true,
            panel = true,
            keywords = { "transmog", "preview", "try on", "model", "dressup", "ctrl", "control", "click", "幻化", "试穿", "预览", "模型", "控制键", "点击" },
        },
        {
            type = "header",
            name = T("Data", "数据"),
        },
        {
            type = "button",
            key = "collection.refresh",
            name = T("Refresh Collection Data", "刷新藏品数据"),
            description = T("Rebuild the in-memory collection catalog from the client.",
                "从客户端重新整理内存中的藏品目录。"),
            keywords = { "refresh", "scan", "rebuild", "刷新", "扫描", "重建" },
            label = T("Refresh now", "立即刷新"),
            onClick = function(module)
                Collection:Configure({ includeTransmog = GetIncludeTransmog(module) })
                Collection:Rebuild()
                if ns.UI and ns.UI.RequestRefresh then
                    ns.UI:RequestRefresh()
                end
            end,
        },
        {
            type = "button",
            key = "collection.clearRecent",
            name = T("Clear Recent History", "清除最近获得记录"),
            description = T("Remove the recorded newly collected history. Snapshots and wishlist entries are kept.",
                "清除已记录的新获得历史；快照与心愿单会被保留。"),
            keywords = { "clear", "recent", "history", "清除", "最近获得", "历史" },
            label = T("Clear", "清除"),
            confirm = {
                title = T("Clear Recent History", "清除最近获得记录"),
                message = T("Remove the recorded newly collected history? Snapshots and wishlist entries are kept.",
                    "确定清除已记录的新获得历史吗？快照与心愿单会被保留。"),
                confirmText = T("Clear", "清除"),
                cancelText = T("Cancel", "取消"),
                danger = true,
            },
            onClick = function(module)
                Collection:ClearRecent()
                if ns.UI and ns.UI.RequestRefresh then
                    ns.UI:RequestRefresh()
                end
            end,
        },
    },
}

local ok, err = WarbandMateAPI:DefineModule(manifest)
if not ok and WarbandMateAPI and WarbandMateAPI.Print then
    WarbandMateAPI:Print(T("WarbandMate collection module failed: ", "WarbandMate 藏品模块加载失败：") .. tostring(err))
end
