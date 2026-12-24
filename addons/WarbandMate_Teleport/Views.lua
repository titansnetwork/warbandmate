local addonName, ns = ...
local L = ns.L
local UI = WarbandMateAPI and WarbandMateAPI:GetUI() or ns.UI

local Views = {}
ns.Views = Views

-- Curated teleport catalog grouped like the EnhanceQoL teleport compendium:
-- Home holds hearthstone-style items and class teleports; expansion sections
-- are ordered newest -> oldest. IDs are resolved to localized names/icons at runtime.
local CATALOG = {
    -- Home: hearthstones and class teleports
    { kind = "item", id = 6948, section = "home" },
    { kind = "item", id = 28585, section = "home" },
    { kind = "item", id = 142298, section = "home" },
    { kind = "toy", id = 54452, section = "home" },
    { kind = "toy", id = 64488, section = "home" },
    { kind = "toy", id = 93672, section = "home" },
    { kind = "toy", id = 142542, section = "home" },
    { kind = "toy", id = 162973, section = "home" },
    { kind = "toy", id = 163045, section = "home" },
    { kind = "toy", id = 165669, section = "home" },
    { kind = "toy", id = 165670, section = "home" },
    { kind = "toy", id = 165802, section = "home" },
    { kind = "toy", id = 166746, section = "home" },
    { kind = "toy", id = 166747, section = "home" },
    { kind = "toy", id = 110560, section = "home" },
    { kind = "toy", id = 140192, section = "home" },
    { kind = "toy", id = 168907, section = "home" },
    { kind = "toy", id = 172179, section = "home" },
    { kind = "toy", id = 180290, section = "home" },
    { kind = "toy", id = 182773, section = "home" },
    { kind = "toy", id = 183716, section = "home" },
    { kind = "toy", id = 184353, section = "home" },
    { kind = "toy", id = 190196, section = "home" },
    { kind = "toy", id = 190237, section = "home" },
    { kind = "toy", id = 200630, section = "home" },
    { kind = "toy", id = 208704, section = "home" },
    { kind = "toy", id = 209035, section = "home" },
    { kind = "toy", id = 212337, section = "home" },
    { kind = "toy", id = 228940, section = "home" },
    { kind = "toy", id = 235016, section = "home" },
    { kind = "toy", id = 236687, section = "home" },
    { kind = "toy", id = 257736, section = "home" },
    { kind = "toy", id = 263933, section = "home" },
    { kind = "toy", id = 265100, section = "home" },
    { kind = "spell", id = 556, section = "home" },
    { kind = "spell", id = 18960, section = "home" },
    { kind = "spell", id = 50977, section = "home" },
    { kind = "spell", id = 126892, section = "home" },
    { kind = "spell", id = 193753, section = "home" },

    -- Midnight
    { kind = "toy", id = 248485, section = "midnight" },

    -- The War Within
    { kind = "toy", id = 221966, section = "tww" },
    { kind = "spell", id = 446540, section = "tww" },

    -- Dragonflight
    { kind = "toy", id = 198156, section = "dragonflight" },
    { kind = "spell", id = 395277, section = "dragonflight" },

    -- Shadowlands
    { kind = "toy", id = 172924, section = "shadowlands" },
    { kind = "item", id = 180817, section = "shadowlands" },
    { kind = "item", id = 184501, section = "shadowlands" },
    { kind = "item", id = 184502, section = "shadowlands" },
    { kind = "item", id = 184503, section = "shadowlands" },
    { kind = "item", id = 184504, section = "shadowlands" },

    -- Battle for Azeroth
    { kind = "toy", id = 168807, section = "bfa" },
    { kind = "toy", id = 168808, section = "bfa" },
    { kind = "toy", id = 167075, section = "bfa" },

    -- Legion
    { kind = "toy", id = 141605, section = "legion" },
    { kind = "toy", id = 151652, section = "legion" },
    { kind = "item", id = 132517, section = "legion" },
    { kind = "item", id = 139590, section = "legion" },
    { kind = "item", id = 140493, section = "legion" },
    { kind = "item", id = 139599, section = "legion" },

    -- Warlords of Draenor
    { kind = "toy", id = 112059, section = "wod" },
    { kind = "item", id = 118662, section = "wod" },
    { kind = "item", id = 118663, section = "wod" },
    { kind = "item", id = 128353, section = "wod" },
    { kind = "item", id = 128502, section = "wod" },
    { kind = "item", id = 128503, section = "wod" },

    -- Mists of Pandaria
    { kind = "spell", id = 132621, section = "mop" },
    { kind = "toy", id = 87215, section = "mop" },
    { kind = "toy", id = 95567, section = "mop" },
    { kind = "toy", id = 95568, section = "mop" },

    -- Cataclysm
    { kind = "spell", id = 88342, section = "cata" },
    { kind = "item", id = 58487, section = "cata" },
    { kind = "toy", id = 64457, section = "cata" },

    -- Wrath of the Lich King
    { kind = "spell", id = 53140, section = "wotlk" },
    { kind = "toy", id = 48933, section = "wotlk" },
    { kind = "item", id = 52251, section = "wotlk" },
    { kind = "toy", id = 43824, section = "wotlk" },

    -- The Burning Crusade
    { kind = "spell", id = 32271, section = "tbc" },
    { kind = "spell", id = 32272, section = "tbc" },
    { kind = "spell", id = 33690, section = "tbc" },
    { kind = "toy", id = 30542, section = "tbc" },
    { kind = "toy", id = 30544, section = "tbc" },
    { kind = "item", id = 29796, section = "tbc" },

    -- Classic
    { kind = "spell", id = 3561, section = "classic" },
    { kind = "spell", id = 3562, section = "classic" },
    { kind = "spell", id = 3563, section = "classic" },
    { kind = "spell", id = 3565, section = "classic" },
    { kind = "spell", id = 3566, section = "classic" },
    { kind = "spell", id = 3567, section = "classic" },
    { kind = "toy", id = 18984, section = "classic" },
    { kind = "toy", id = 18986, section = "classic" },
}

local SECTION_ORDER = {
    "midnight",
    "tww",
    "dragonflight",
    "shadowlands",
    "bfa",
    "legion",
    "wod",
    "mop",
    "cata",
    "wotlk",
    "tbc",
    "classic",
}

-- Helpers -------------------------------------------------------------------

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, a, b, c = pcall(fn, ...)
    if not ok then
        return nil
    end
    return a, b, c
end

local function SafeCallAll(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local results = { pcall(fn, ...) }
    if not results[1] then
        return nil
    end
    return results
end

local function CleanName(value)
    if type(value) == "string" and value ~= "" then
        return value
    end
    return nil
end

local function ValidIcon(value)
    if type(value) == "string" and value ~= "" then
        return value
    end
    if type(value) == "number" and value > 0 then
        return value
    end
    return nil
end

local function KindLabel(kind)
    if kind == "spell" then
        return L.WM_TP_KIND_SPELL
    elseif kind == "toy" then
        return L.WM_TP_KIND_TOY
    end
    return L.WM_TP_KIND_ITEM
end

local function StatusLabel(kind, state)
    if state == true then
        return L.WM_TP_STATUS_AVAILABLE
    elseif state == nil then
        return L.WM_TP_STATUS_UNKNOWN or L.WM_TP_STATUS_NOT_OWNED
    elseif kind == "spell" then
        return L.WM_TP_STATUS_NOT_LEARNED
    elseif kind == "toy" then
        return L.WM_TP_STATUS_NOT_COLLECTED
    end
    return L.WM_TP_STATUS_NOT_OWNED
end

local function UnavailableMessage(kind)
    if kind == "spell" then
        return L.WM_TP_UNAVAILABLE_SPELL
    elseif kind == "toy" then
        return L.WM_TP_UNAVAILABLE_TOY
    end
    return L.WM_TP_UNAVAILABLE_ITEM
end

local function SectionTitle(section)
    local key = "WM_TP_SECTION_" .. string.upper(tostring(section or ""))
    return L[key] or tostring(section or "")
end

local function SectionArt(section)
    if UI and UI.Data and type(UI.Data.ExpansionArt) == "function" then
        local ok, art = pcall(UI.Data.ExpansionArt, section)
        if ok then
            return art
        end
    end
    return nil
end

local function SectionMeta(section)
    if not UI or not UI.Data or type(UI.Data.ExpansionLevel) ~= "function" then
        return nil
    end
    local ok, level = pcall(UI.Data.ExpansionLevel, section)
    if ok and type(level) == "number" and level >= 0 then
        return string.format(L.WM_TP_SECTION_ORDINAL_FMT or "%02d", math.floor(level) + 1)
    end
    return nil
end

local function ResolveItemName(itemID)
    local name
    local results = SafeCallAll(C_Item and C_Item.GetItemInfo or GetItemInfo, itemID)
    if results then
        name = CleanName(results[2])
    end
    if not name and C_Item and type(C_Item.GetItemNameByID) == "function" then
        name = CleanName(SafeCall(C_Item.GetItemNameByID, itemID))
    end
    if not name and type(GetItemNameByID) == "function" then
        name = CleanName(SafeCall(GetItemNameByID, itemID))
    end
    if not name and type(GetItemInfo) == "function" then
        local fallback = SafeCallAll(GetItemInfo, itemID)
        name = fallback and CleanName(fallback[2]) or nil
    end
    return name
end

local function ResolveToyName(itemID)
    local name = ResolveItemName(itemID)
    if name then
        return name
    end
    local box = rawget(_G, "C_ToyBox")
    if type(box) == "table" and type(box.GetToyInfo) == "function" then
        local results = SafeCallAll(box.GetToyInfo, itemID)
        if results then
            for index = 2, math.min(#results, 5) do
                local candidate = results[index]
                if type(candidate) == "table" then
                    candidate = candidate.name or candidate.itemName
                end
                if type(candidate) == "string" and not candidate:find("\\", 1, true) and candidate ~= "" then
                    name = candidate
                    break
                end
            end
        end
    end
    return name
end

local function ResolveSpellName(spellID)
    local name
    if C_Spell and type(C_Spell.GetSpellInfo) == "function" then
        local info = SafeCall(C_Spell.GetSpellInfo, spellID)
        if type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
            name = info.name
        elseif type(info) == "string" and info ~= "" then
            name = info
        end
    end
    if not name and C_Spell and type(C_Spell.GetSpellName) == "function" then
        name = CleanName(SafeCall(C_Spell.GetSpellName, spellID))
    end
    if not name and type(GetSpellInfo) == "function" then
        name = CleanName(SafeCall(GetSpellInfo, spellID))
    end
    if not name and type(GetSpellName) == "function" then
        name = CleanName(SafeCall(GetSpellName, spellID))
    end
    return name
end

local function ResolveName(spec, cache)
    local key = spec.kind .. ":" .. tostring(spec.id)
    local resolved = cache[key]
    if not resolved then
        if spec.kind == "spell" then
            resolved = ResolveSpellName(spec.id)
        elseif spec.kind == "toy" then
            resolved = ResolveToyName(spec.id) or ResolveItemName(spec.id)
        else
            resolved = ResolveItemName(spec.id)
        end
        if resolved then
            cache[key] = resolved
        end
    end
    if resolved and resolved ~= "" then
        return resolved, true
    end
    local fallback
    if spec.kind == "spell" then
        fallback = string.format(L.WM_TP_SPELL_FALLBACK, math.floor(spec.id))
    else
        fallback = string.format(L.WM_TP_ITEM_FALLBACK, math.floor(spec.id))
    end
    return fallback, false
end

local function SpellIcon(spellID)
    local icon
    if C_Spell and type(C_Spell.GetSpellTexture) == "function" then
        icon = ValidIcon(SafeCall(C_Spell.GetSpellTexture, spellID))
    end
    if not icon and C_Spell and type(C_Spell.GetSpellInfo) == "function" then
        local ok, info = pcall(C_Spell.GetSpellInfo, spellID)
        if ok and type(info) == "table" then
            icon = ValidIcon(info.icon or info.texture or info.iconID)
        end
    end
    if not icon and type(GetSpellTexture) == "function" then
        icon = ValidIcon(SafeCall(GetSpellTexture, spellID))
    end
    if not icon and type(GetSpellInfo) == "function" then
        local results = SafeCallAll(GetSpellInfo, spellID)
        if results and #results >= 4 then
            icon = ValidIcon(results[4])
        end
    end
    return icon
end

local function ItemIcon(itemID)
    local icon
    if C_Item and type(C_Item.GetItemIconByID) == "function" then
        icon = ValidIcon(SafeCall(C_Item.GetItemIconByID, itemID))
    end
    if not icon and C_Item and type(C_Item.GetItemInfoInstant) == "function" then
        local results = SafeCallAll(C_Item.GetItemInfoInstant, itemID)
        if results then
            local first = results[2]
            if type(first) == "table" then
                icon = ValidIcon(first.icon or first.iconFileID or first.texture)
            elseif #results >= 6 then
                icon = ValidIcon(results[6])
            end
        end
    end
    if not icon and C_Item and type(C_Item.GetItemInfo) == "function" then
        local results = SafeCallAll(C_Item.GetItemInfo, itemID)
        if results and #results >= 11 then
            icon = ValidIcon(results[11])
        end
    end
    if not icon and type(GetItemIconByID) == "function" then
        icon = ValidIcon(SafeCall(GetItemIconByID, itemID))
    end
    if not icon and type(GetItemInfo) == "function" then
        local results = SafeCallAll(GetItemInfo, itemID)
        if results and #results >= 11 then
            icon = ValidIcon(results[11])
        end
    end
    return icon
end

local function ResolveIcon(kind, id)
    local icon
    if kind == "spell" then
        icon = SpellIcon(id)
    else
        icon = ItemIcon(id)
    end
    if icon then
        return icon
    end
    local Data = UI and UI.Data
    if Data then
        local resolved
        if kind == "spell" then
            resolved = Data.Spell(id)
        elseif kind == "toy" then
            resolved = Data.Toy(id)
        else
            resolved = Data.Item(id)
        end
        icon = ValidIcon(resolved and resolved.icon)
        if icon then
            return icon
        end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- Availability detection -----------------------------------------------------

local function GetItemsService()
    local api = _G.WarbandMateAPI
    if type(api) == "table" and type(api.GetService) == "function" then
        local ok, service = pcall(api.GetService, api, "items")
        if ok and type(service) == "table" then
            return service
        end
    end
    return nil
end

local function ProbeBoolean(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, value = pcall(fn, ...)
    if ok and type(value) == "boolean" then
        return value
    end
    return nil
end

local function IsItemOwnedState(itemID)
    local known = false
    local owned = false
    local items = GetItemsService()
    if items then
        local scanned = false
        if type(items.GetLastScan) == "function" then
            local ok, lastScan = pcall(items.GetLastScan, items)
            local value = ok and tonumber(lastScan) or nil
            scanned = value ~= nil and value > 0
        end
        if scanned then
            if type(items.GetTotal) == "function" then
                local ok, total = pcall(items.GetTotal, items, itemID)
                if ok and tonumber(total) then
                    known = true
                    if tonumber(total) > 0 then
                        owned = true
                    end
                end
            elseif type(items.Find) == "function" then
                local ok, row = pcall(items.Find, items, itemID)
                if ok and type(row) == "table" then
                    known = true
                    if (tonumber(row.total) or 0) > 0 then
                        owned = true
                    end
                end
            end
        end
    end
    local probes = {
        C_Item and C_Item.GetItemCount or nil,
        type(GetItemCount) == "function" and GetItemCount or nil,
    }
    for _, probe in ipairs(probes) do
        if type(probe) == "function" then
            local ok, count = pcall(probe, itemID, false, true)
            if ok and tonumber(count) then
                known = true
                if tonumber(count) > 0 then
                    owned = true
                end
            end
        end
    end
    if not known then
        return nil
    end
    return owned
end

local function IsToyCollected(itemID)
    local has = ProbeBoolean(type(PlayerHasToy) == "function" and PlayerHasToy or nil, itemID)
    if has ~= nil then
        return has
    end
    local box = rawget(_G, "C_ToyBox")
    if type(box) == "table" then
        if type(box.IsToyOwned) == "function" then
            local owned = ProbeBoolean(box.IsToyOwned, itemID)
            if owned ~= nil then
                return owned
            end
        end
        if type(box.GetToyInfo) == "function" then
            local results = SafeCallAll(box.GetToyInfo, itemID)
            if results then
                if type(results[2]) == "table" then
                    local info = results[2]
                    local collected = ProbeBoolean(function() return info.collected end)
                        or ProbeBoolean(function() return info.isCollected end)
                    if collected ~= nil then
                        return collected
                    end
                elseif type(results[6]) == "boolean" then
                    return results[6]
                end
            end
        end
    end
    return nil
end

local function IsSpellLearned(spellID)
    local probes = {}
    if type(IsPlayerSpell) == "function" then
        probes[#probes + 1] = IsPlayerSpell
    end
    if C_SpellBook and type(C_SpellBook.IsSpellKnown) == "function" then
        probes[#probes + 1] = function(id)
            return C_SpellBook.IsSpellKnown(id, false)
        end
    end
    if C_Spell and type(C_Spell.IsSpellKnown) == "function" then
        probes[#probes + 1] = function(id)
            return C_Spell.IsSpellKnown(id)
        end
    end
    if type(IsSpellKnown) == "function" then
        probes[#probes + 1] = IsSpellKnown
    end
    for _, probe in ipairs(probes) do
        local ok, value = pcall(probe, spellID)
        if ok and type(value) == "boolean" then
            return value
        end
    end
    return nil
end

local function ResolveAvailability(kind, id)
    if kind == "spell" then
        return IsSpellLearned(id)
    elseif kind == "toy" then
        return IsToyCollected(id)
    end
    return IsItemOwnedState(id)
end

-- View ----------------------------------------------------------------------

function Views.CreateList(page, ctx)
    local db = (ctx and ctx.db) or (ctx and ctx.module and ctx.module.db)
    if type(db) == "table" then
        if type(db.teleportFavorites) ~= "table" then
            db.teleportFavorites = {}
        end
    end

    local panel = {
        ctx = ctx,
        db = type(db) == "table" and db or nil,
        nameCache = {},
        allEntries = {},
        filtered = {},
        kindFilter = "all",
        availableOnly = true,
    }

    local search = UI:CreateSearchBox(page, {
        x = 0,
        y = 0,
        width = 340,
        height = 24,
        placeholder = L.WM_TP_SEARCH_PLACEHOLDER,
        onChange = function(text)
            panel.searchText = text or ""
            panel:ApplyFilter()
        end,
    })
    panel.search = search

    local kindItems = {
        { value = "all", text = L.WM_TP_KIND_ALL },
        { value = "item", text = L.WM_TP_KIND_ITEM },
        { value = "toy", text = L.WM_TP_KIND_TOY },
        { value = "spell", text = L.WM_TP_KIND_SPELL },
    }

    local kindDropdown = UI:CreateDropdown(page, {
        width = 132,
        height = 24,
        x = 348,
        y = 0,
        items = kindItems,
        onChange = function(value)
            panel.kindFilter = value or "all"
            panel:ApplyFilter()
        end,
    })
    kindDropdown:SetValue("all", L.WM_TP_KIND_ALL)
    panel.kindDropdown = kindDropdown

    local availableCheckbox = UI:CreateCheckbox(page, {
        size = 20,
        text = L.WM_TP_FILTER_AVAILABLE,
        x = 492,
        y = -2,
        labelWidth = 86,
        checked = true,
        onChange = function(checked)
            panel.availableOnly = checked and true or false
            panel:ApplyFilter()
        end,
    })
    panel.availableCheckbox = availableCheckbox

    local countLabel = UI:CreateLabel(page, {
        kind = "muted",
        text = "",
        x = 580,
        y = -6,
        width = 236,
        align = "right",
        wrap = false,
    })
    panel.countLabel = countLabel

    local refreshButton = UI:CreateButton(page, {
        text = L.WM_TP_BTN_SCAN,
        width = 96,
        height = 24,
        variant = "default",
        point = "TOPRIGHT",
        relativeTo = page,
        relativePoint = "TOPRIGHT",
        x = -24,
        y = 0,
        onClick = function()
            panel:Refresh()
            local availableCount = 0
            for _, entry in ipairs(panel.allEntries or {}) do
                if entry.available then
                    availableCount = availableCount + 1
                end
            end
            ctx:Print(string.format(L.WM_TP_SCANNED, #(panel.allEntries or {}), availableCount))
        end,
    })
    panel.refreshButton = refreshButton

    local listHolder = UI:CreatePanel(page, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 0, -36 },
            { "BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0 },
        },
    })
    panel.listHolder = listHolder

    local grid = UI:CreateGroupedActionGrid(listHolder, {
        variant = "card",
        width = 924,
        columns = 3,
        rowHeight = 58,
        gapX = 12,
        gapY = 10,
        headerHeight = 24,
        sectionGap = 14,
        leftPadding = 0,
        rightPadding = 0,
        topPadding = 2,
        emptyText = L.WM_TP_EMPTY,
        emptyX = 8,
        emptyY = -72,
        emptyWidth = 440,
        onBind = function(button, entry)
            button:SetTooltip({
                kind = entry.kind,
                id = entry.id,
                name = entry.name,
            })
        end,
        onRightClick = function(button, entry)
            if type(entry) ~= "table" or not entry.key then
                return
            end
            local favorites = panel.db and panel.db.teleportFavorites
            if type(favorites) ~= "table" then
                return
            end
            if favorites[entry.key] then
                favorites[entry.key] = nil
            else
                favorites[entry.key] = true
            end
            panel:ApplyFilter()
        end,
        onUnavailableClick = function(button, entry)
            if entry and ctx and type(ctx.Print) == "function" then
                ctx:Print(UnavailableMessage(entry.kind))
            end
        end,
    })
    panel.grid = grid

    function panel:IsFavorite(entry)
        local favorites = self.db and self.db.teleportFavorites
        return type(favorites) == "table" and favorites[entry.key] and true or false
    end

    function panel:SetKindFilter(kind)
        kind = kind or "all"
        if kind ~= "all" and kind ~= "item" and kind ~= "toy" and kind ~= "spell" then
            kind = "all"
        end
        self.kindFilter = kind
        local label = L.WM_TP_KIND_ALL
        if kind == "item" then
            label = L.WM_TP_KIND_ITEM
        elseif kind == "toy" then
            label = L.WM_TP_KIND_TOY
        elseif kind == "spell" then
            label = L.WM_TP_KIND_SPELL
        end
        if self.kindDropdown then
            self.kindDropdown:SetValue(kind, label)
        end
        self:ApplyFilter()
    end

    function panel:SetAvailableOnly(enabled)
        self.availableOnly = enabled and true or false
        if self.availableCheckbox then
            self.availableCheckbox:SetChecked(self.availableOnly)
        end
        self:ApplyFilter()
    end

    local function BuildSections(filtered)
        local favorites = {}
        local buckets = {}
        for _, entry in ipairs(filtered or {}) do
            if entry.favorite then
                favorites[#favorites + 1] = entry
            else
                local bucket = buckets[entry.section]
                if not bucket then
                    bucket = {}
                    buckets[entry.section] = bucket
                end
                bucket[#bucket + 1] = entry
            end
        end
        local sections = {}
        if #favorites > 0 then
            sections[#sections + 1] = {
                key = "favorites",
                title = L.WM_TP_SECTION_FAVORITES,
                items = favorites,
            }
        end
        local homeItems = buckets.home
        if homeItems and #homeItems > 0 then
            sections[#sections + 1] = {
                key = "home",
                title = SectionTitle("home"),
                items = homeItems,
            }
        end
        for _, sectionKey in ipairs(SECTION_ORDER) do
            local items = buckets[sectionKey]
            if items and #items > 0 then
                sections[#sections + 1] = {
                    key = sectionKey,
                    title = SectionTitle(sectionKey),
                    art = SectionArt(sectionKey),
                    meta = SectionMeta(sectionKey),
                    items = items,
                }
            end
        end
        return sections
    end

    function panel:ApplyFilter()
        local text = search:GetText() or ""
        if UI and UI.Trim then
            text = UI.Trim(text)
        else
            text = (text:gsub("^%s+", ""):gsub("%s+$", ""))
        end
        local filter = string.lower(text)
        local out = {}
        local availableCount = 0
        for _, entry in ipairs(self.allEntries or {}) do
            entry.favorite = self:IsFavorite(entry)
            local pass = true
            if self.kindFilter ~= "all" and entry.kind ~= self.kindFilter then
                pass = false
            end
            if pass and self.availableOnly and entry.availability ~= "available"
                and entry.availability ~= "unknown"
            then
                pass = false
            end
            if pass and filter ~= "" then
                local haystack = string.lower(table.concat({
                    tostring(entry.name or ""),
                    tostring(entry.kindLabel or ""),
                    tostring(entry.sectionTitle or ""),
                    "#" .. tostring(entry.id),
                    tostring(entry.statusText or ""),
                }, " "))
                if string.find(haystack, filter, 1, true) == nil then
                    pass = false
                end
            end
            if pass then
                out[#out + 1] = entry
                if entry.available then
                    availableCount = availableCount + 1
                end
            end
        end
        self.filtered = out
        self.availableFilteredCount = availableCount
        self.grid:SetSections(BuildSections(out))
        self.countLabel:SetText(string.format(L.WM_TP_COUNT_AVAILABLE or L.WM_TP_COUNT,
            #out, availableCount))
    end

    function panel:Refresh()
        local list = {}
        for _, spec in ipairs(CATALOG) do
            local name, resolved = ResolveName(spec, self.nameCache)
            local section = spec.section or "classic"
            local kindLabel = KindLabel(spec.kind)
            local state = ResolveAvailability(spec.kind, spec.id)
            local availability = state == true and "available"
                or (state == false and "unavailable" or "unknown")
            local available = state == true
            local statusText = StatusLabel(spec.kind, state)
            list[#list + 1] = {
                key = spec.kind .. ":" .. tostring(spec.id),
                kind = spec.kind,
                id = spec.id,
                name = name,
                resolved = resolved,
                kindLabel = kindLabel,
                icon = ResolveIcon(spec.kind, spec.id),
                section = section,
                sectionTitle = SectionTitle(section),
                available = available,
                availability = availability,
                statusText = statusText,
                subtitle = kindLabel,
                subtitleKind = available and "good" or "muted",
            }
        end
        table.sort(list, function(a, b)
            if a.available ~= b.available then
                return a.available and true or false
            end
            local an, bn = string.lower(a.name or ""), string.lower(b.name or "")
            if an ~= bn then
                return an < bn
            end
            return tostring(a.key) < tostring(b.key)
        end)
        self.allEntries = list
        self:ApplyFilter()
    end

    page.__wmRefresh = function()
        panel:Refresh()
    end
    page.teleportPanel = panel
    page.teleportGrid = grid

    local refreshQueued = false
    local function QueueRefresh()
        if refreshQueued then
            return
        end
        refreshQueued = true
        local function Run()
            refreshQueued = false
            if panel and panel.Refresh then
                panel:Refresh()
            end
        end
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(0.2, Run)
        else
            Run()
        end
    end
    panel.QueueRefresh = QueueRefresh
    if ctx and type(ctx.RegisterEvent) == "function" then
        local eventNames = {
            "PLAYER_LOGIN",
            "PLAYER_ENTERING_WORLD",
            "SPELLS_CHANGED",
            "LEARNED_SPELL_IN_SKILL_LINE",
            "SKILL_LINES_CHANGED",
            "NEW_TOY_ADDED",
            "BAG_UPDATE_DELAYED",
            "PLAYERBANKSLOTS_CHANGED",
            "PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED",
            "ITEM_DATA_LOAD_RESULT",
        }
        for _, event in ipairs(eventNames) do
            pcall(ctx.RegisterEvent, ctx, event, QueueRefresh)
        end
    end
    panel:Refresh()
end

function Views.RefreshList(page, ctx)
    if page and page.__wmRefresh then
        page.__wmRefresh()
    end
end
