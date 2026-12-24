local addonName, ns = ...

local L = ns.L
local Dungeon = ns.Dungeon
local UI = WarbandMateAPI and WarbandMateAPI:GetUI() or ns.UI
local Preview = ns.Preview
local Views = ns.Views

local MAX_LOOT_RESULTS = 400

local function SetText(label, text)
    if label and type(label.SetText) == "function" then
        pcall(label.SetText, label, tostring(text or ""))
    end
end

local function SetShown(frame, shown)
    if not frame then
        return
    end
    if type(frame.SetShown) == "function" then
        pcall(frame.SetShown, frame, shown and true or false)
    elseif shown and type(frame.Show) == "function" then
        pcall(frame.Show, frame)
    elseif not shown and type(frame.Hide) == "function" then
        pcall(frame.Hide, frame)
    end
end

local function StyleText(label, kind)
    if UI and type(UI.StyleText) == "function" then
        pcall(UI.StyleText, UI, label, kind)
    end
end

local function SetSolidColor(texture, kind)
    if texture and type(texture.SetColorTexture) == "function" and UI
        and type(UI.GetColor) == "function" then
        local ok, color = pcall(UI.GetColor, UI, kind)
        if ok and type(color) == "table" and color[1] then
            pcall(texture.SetColorTexture, texture, color[1], color[2], color[3], 1)
        end
    end
end

local function Trim(text)
    if UI and type(UI.Trim) == "function" then
        return UI.Trim(text)
    end
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function RequestRefresh()
    if WarbandMateAPI and type(WarbandMateAPI.RequestRefresh) == "function" then
        pcall(WarbandMateAPI.RequestRefresh, WarbandMateAPI)
    end
end

local function KindText(kind)
    if kind == "mount" then
        return L.WM_DG_KIND_MOUNT
    elseif kind == "pet" then
        return L.WM_DG_KIND_PET
    elseif kind == "toy" then
        return L.WM_DG_KIND_TOY
    elseif kind == "transmog" then
        return L.WM_DG_KIND_TRANSMOG
    end
    return L.WM_DG_KIND_ITEM
end

local function OpenRoute(ctx, instance, bossIndex)
    if not instance then
        return
    end
    Dungeon:SetSelectedInstance(ctx.module, instance.id)
    if bossIndex and bossIndex > 0 then
        Dungeon:SetSelectedBossIndex(ctx.module, instance, bossIndex)
        Dungeon:SetFocusIndex(ctx.module, instance, bossIndex)
    else
        Dungeon:SetSelectedBossIndex(ctx.module, instance, nil)
    end
    if Views.OpenSubtab then
        Views.OpenSubtab(ctx, "dungeon.route")
    end
    RequestRefresh()
end

local function OpenCollection(ctx)
    local ui = WarbandMateAPI and type(WarbandMateAPI.GetUI) == "function"
        and WarbandMateAPI:GetUI() or ns.UI
    if ui and type(ui.OpenTab) == "function" then
        pcall(ui.OpenTab, ui, "collection")
        RequestRefresh()
    end
end

local function BuildScopeItems()
    local items = {
        { value = "all", text = L.WM_DG_LOOT_SCOPE_ALL },
    }
    for _, instance in ipairs(Dungeon:GetInstances() or {}) do
        items[#items + 1] = {
            value = tostring(instance.id),
            text = instance.name or tostring(instance.id),
        }
    end
    return items
end

local function ScopeText(items, value)
    for _, item in ipairs(items or {}) do
        if item.value == value then
            return item.text
        end
    end
    return L.WM_DG_LOOT_SCOPE_ALL
end

local function GetScopedItems(panel)
    local scope = panel.scope or "all"
    if scope == "all" then
        return Dungeon:GetGlobalLootItems() or {}
    end
    local instance = Dungeon:GetInstance(tonumber(scope))
    if not instance then
        return {}
    end
    local difficultyKey = Dungeon:GetSelectedDifficultyKey(panel.ctx.module, instance)
    local items = Dungeon:GetInstanceItemSources(instance, difficultyKey)
    return items or {}
end

local function CollectItems(panel)
    local items = GetScopedItems(panel)
    local search = string.lower(Trim(panel.searchText or ""))
    local terms = {}
    for term in search:gmatch("%S+") do
        terms[#terms + 1] = term
    end
    local kindFilter = panel.kindFilter or "all"
    local statusFilter = panel.status or "all"
    local needsInfo = kindFilter ~= "all" or statusFilter ~= "all"

    local function MatchesSearch(itemID)
        if #terms == 0 then
            return true
        end
        local cached = panel.nameCache[itemID]
        if not cached then
            if (panel.nameCacheCount or 0) >= 14000 then
                panel.nameCache = {}
                panel.nameCacheCount = 0
            end
            local name = Dungeon.ClientItemName(itemID)
                or string.format(L.WM_DG_ITEM_FALLBACK, itemID)
            cached = { lower = string.lower(name) }
            panel.nameCache[itemID] = cached
            panel.nameCacheCount = (panel.nameCacheCount or 0) + 1
        end
        local textID = tostring(itemID)
        for _, term in ipairs(terms) do
            if not cached.lower:find(term, 1, true) and not textID:find(term, 1, true) then
                return false
            end
        end
        return true
    end

    local entries, matched = {}, 0
    for _, item in ipairs(items) do
        local itemID = tonumber(item.itemID)
        if itemID and itemID > 0 and MatchesSearch(itemID) then
            local include = true
            if needsInfo then
                local info = panel:GetItem(itemID)
                if kindFilter ~= "all" and info.kind ~= kindFilter then
                    include = false
                elseif statusFilter == "uncollected" and info.collected then
                    include = false
                elseif statusFilter == "collected" and not info.collected then
                    include = false
                end
            end
            if include then
                matched = matched + 1
                if #entries < MAX_LOOT_RESULTS then
                    entries[#entries + 1] = {
                        key = "item:" .. tostring(itemID),
                        itemID = itemID,
                        sources = item.sources or {},
                        sourceCount = item.sourceCount or #(item.sources or {}),
                    }
                end
            end
        end
    end
    return entries, matched
end

local function SourceMeta(source)
    local parts = {}
    if source.bossIndex and source.bossIndex > 0 and source.boss and source.boss.name then
        parts[#parts + 1] = source.boss.name
    else
        parts[#parts + 1] = L.WM_DG_KIND_TRASH
    end
    if source.difficultyKey and source.instance then
        local option = Dungeon:GetDifficultyOption(source.instance, source.difficultyKey)
        if option and option.label then
            parts[#parts + 1] = option.label
        end
    end
    return table.concat(parts, " · ")
end

local function BuildItemTooltip(panel, itemID, sourceCount)
    if not itemID then
        return nil
    end
    local info = panel:GetItem(itemID)
    if not info then
        return nil
    end
    local nativeKind = "item"
    if info.kind == "mount" then
        nativeKind = "mount"
    elseif info.kind == "toy" then
        nativeKind = "toy"
    elseif info.kind == "pet" then
        nativeKind = "pet"
    elseif info.kind == "transmog" then
        nativeKind = "transmog"
    end
    return {
        native = {
            kind = nativeKind,
            id = itemID,
            itemID = itemID,
            link = info.link,
            name = info.name,
        },
    }
end

function Views.CreateLoot(page, ctx)
    Dungeon:EnsureCatalog()
    local panel = {
        ctx = ctx,
        searchText = "",
        scope = "all",
        kindFilter = "all",
        status = "all",
        nameCache = {},
        itemCache = {},
        selectedItemID = nil,
        detailItem = nil,
        detailSources = {},
        sourceEntries = {},
    }
    panel.toolbarVisible = not (ns.Toolbar and ns.Toolbar.IsEnabled
        and not ns.Toolbar.IsEnabled(ctx.module))
    panel.toolbar = ns.Toolbar.Create(page, ctx, {
        onChanged = function()
            if panel.Refresh then
                panel:Refresh()
            end
        end,
    })

    panel.GetItem = function(self, itemID)
        local cached = self.itemCache[itemID]
        if not cached then
            if (self.itemCacheCount or 0) >= 14000 then
                self.itemCache = {}
                self.itemCacheCount = 0
            end
            cached = Dungeon:GetItemInfo(itemID)
                or {
                    itemID = itemID,
                    name = string.format(L.WM_DG_ITEM_FALLBACK, itemID),
                    icon = "Interface\\Icons\\INV_Misc_QuestionMark",
                    kind = "item",
                    collected = false,
                }
            self.itemCache[itemID] = cached
            self.itemCacheCount = (self.itemCacheCount or 0) + 1
        end
        return cached
    end

    if Preview and type(Preview.Create) == "function" then
        panel.preview = Preview.Create(page, ctx)
    end

    local scopeItems = BuildScopeItems()
    panel.scopeItems = scopeItems

    panel.search = UI:CreateSearchBox(page, {
        x = 0,
        y = -34,
        width = 240,
        height = 24,
        placeholder = L.WM_DG_LOOT_SEARCH_PLACEHOLDER,
        onChange = function(text)
            panel.searchText = text or ""
            panel:Refresh()
        end,
    })

    panel.scopeDropdown = UI:CreateDropdown(page, {
        width = 200,
        height = 24,
        x = 248,
        y = -34,
        maxHeight = 260,
        items = scopeItems,
        onChange = function(value)
            panel.scope = value or "all"
            panel.selectedItemID = nil
            panel:Refresh()
        end,
    })
    panel.scopeDropdown:SetValue("all", ScopeText(scopeItems, "all"))

    panel.kindDropdown = UI:CreateDropdown(page, {
        width = 140,
        height = 24,
        x = 456,
        y = -34,
        items = {
            { value = "all", text = L.WM_DG_LOOT_KIND_ALL },
            { value = "transmog", text = L.WM_DG_KIND_TRANSMOG },
            { value = "mount", text = L.WM_DG_KIND_MOUNT },
            { value = "pet", text = L.WM_DG_KIND_PET },
            { value = "toy", text = L.WM_DG_KIND_TOY },
        },
        onChange = function(value)
            panel.kindFilter = value or "all"
            panel:Refresh()
        end,
    })
    panel.kindDropdown:SetValue("all", L.WM_DG_LOOT_KIND_ALL)

    panel.statusDropdown = UI:CreateDropdown(page, {
        width = 124,
        height = 24,
        x = 604,
        y = -34,
        items = {
            { value = "all", text = L.WM_DG_LOOT_STATUS_ALL },
            { value = "uncollected", text = L.WM_DG_LOOT_STATUS_UNCOLLECTED },
            { value = "collected", text = L.WM_DG_LOOT_STATUS_COLLECTED },
        },
        onChange = function(value)
            panel.status = value or "all"
            panel:Refresh()
        end,
    })
    panel.statusDropdown:SetValue("all", L.WM_DG_LOOT_STATUS_ALL)

    panel.countLabel = UI:CreateLabel(page, {
        kind = "muted",
        text = "",
        x = 736,
        y = -40,
        width = 188,
        align = "right",
        wrap = false,
    })

    panel.listHolder = UI:CreatePanel(page, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 0, -70 },
            { "BOTTOMRIGHT", page, "BOTTOMRIGHT", -480, 0 },
        },
    })

    panel.listView = UI:CreateList(panel.listHolder, {
        virtual = true,
        rowHeight = 36,
        rowWidth = 448,
        rightInset = 20,
        emptyText = L.WM_DG_LOOT_EMPTY,
        name = "dungeonLootItemList",
        onSelect = function(entry)
            if panel.syncingSelection or not entry then
                return
            end
            panel.selectedItemID = entry.itemID
            panel:Refresh()
        end,
        onBind = function(row, entry)
            if not row.icon then
                row.icon = UI:CreateItemIcon(row, {
                    size = 22,
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 8,
                    y = 0,
                })
                row.nameLabel = UI:CreateLabel(row, {
                    kind = "value",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 38,
                    y = 0,
                    width = 178,
                    wrap = false,
                })
                row.kindLabel = UI:CreateLabel(row, {
                    kind = "muted",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 220,
                    y = 0,
                    width = 74,
                    wrap = false,
                })
                row.sourceLabel = UI:CreateLabel(row, {
                    kind = "muted",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 298,
                    y = 0,
                    width = 68,
                    wrap = false,
                })
                row.statusDot = UI:CreateTextureRegion(row, nil, "OVERLAY")
                if row.statusDot.SetSize then
                    row.statusDot:SetSize(6, 6)
                end
                if row.statusDot.SetPoint then
                    row.statusDot:SetPoint("LEFT", row, "LEFT", 372, 0)
                end
                row.statusLabel = UI:CreateLabel(row, {
                    kind = "muted",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 382,
                    y = 0,
                    width = 62,
                    wrap = false,
                })
                if UI and type(UI.AttachTooltip) == "function" then
                    pcall(UI.AttachTooltip, UI, row, function()
                        local bound = row.entry
                        if not bound then
                            return nil
                        end
                        return BuildItemTooltip(panel, bound.itemID, bound.sourceCount)
                    end)
                end
                if panel.preview then
                    panel.preview:BindTrigger(row, function()
                        local bound = row.entry
                        if not bound or not bound.itemID then
                            return nil
                        end
                        return panel:GetItem(bound.itemID)
                    end)
                end
            end
            row.entry = entry
            if entry then
                local info = panel:GetItem(entry.itemID)
                row.icon:SetIcon(info.icon)
                row.icon:SetItemQuality(info.quality)
                SetText(row.nameLabel, info.name or "")
                SetText(row.kindLabel, Dungeon:GetItemTypeText(info))
                SetText(row.sourceLabel, string.format(L.WM_DG_LOOT_SOURCE_COUNT_FMT,
                    entry.sourceCount or #(entry.sources or {}) or 1))
                SetText(row.statusLabel, info.collected and L.WM_DG_STATUS_COLLECTED
                    or L.WM_DG_STATUS_UNCOLLECTED)
                local kind = info.collected and "good" or "warn"
                StyleText(row.statusLabel, kind)
                SetSolidColor(row.statusDot, kind)
            else
                row.icon:SetIcon(nil)
                SetText(row.nameLabel, "")
                SetText(row.kindLabel, "")
                SetText(row.sourceLabel, "")
                SetText(row.statusLabel, "")
            end
            if panel.preview then
                panel.preview:RefreshRow(row)
            end
        end,
    })

    panel.detailHolder = UI:CreatePanel(page, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 492, -70 },
            { "BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0 },
        },
    })
    panel.detailPanel = UI:CreatePanel(panel.detailHolder, {
        variant = "panel",
        anchor = {
            { "TOPLEFT", panel.detailHolder, "TOPLEFT", 0, 0 },
            { "BOTTOMRIGHT", panel.detailHolder, "BOTTOMRIGHT", 0, 0 },
        },
    })
    if UI and type(UI.AttachTooltip) == "function" then
        pcall(UI.AttachTooltip, UI, panel.detailPanel, function()
            if not panel.selectedItemID then
                return nil
            end
            return BuildItemTooltip(panel, panel.selectedItemID, #(panel.detailSources or {}))
        end)
    end

    panel.detailEmpty = UI:CreateEmptyState(panel.detailPanel, {
        text = L.WM_DG_ITEM_DETAIL_EMPTY,
        point = "CENTER",
        relativeTo = panel.detailPanel,
        relativePoint = "CENTER",
        x = 0,
        y = 0,
        width = 360,
        align = "center",
    })
    panel.detailContent = UI:CreatePanel(panel.detailPanel, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", panel.detailPanel, "TOPLEFT", 0, 0 },
            { "BOTTOMRIGHT", panel.detailPanel, "BOTTOMRIGHT", 0, 0 },
        },
    })
    local detail = panel.detailContent

    panel.detailIcon = UI:CreateItemIcon(detail, {
        size = 40,
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = 14,
        y = -14,
    })
    panel.detailName = UI:CreateLabel(detail, {
        kind = "value",
        text = "",
        x = 64,
        y = -14,
        width = 292,
        wrap = false,
    })
    panel.detailMeta = UI:CreateLabel(detail, {
        kind = "muted",
        text = "",
        x = 64,
        y = -35,
        width = 292,
        wrap = false,
    })
    panel.detailStatusLabel = UI:CreateLabel(detail, {
        kind = "muted",
        text = "",
        point = "TOPRIGHT",
        relativeTo = detail,
        relativePoint = "TOPRIGHT",
        x = -14,
        y = -15,
        width = 68,
        align = "right",
        wrap = false,
    })
    panel.detailHover = UI:CreatePanel(detail, {
        variant = "transparent",
        width = 420,
        height = 48,
        x = 10,
        y = -8,
    })
    if panel.detailHover and panel.detailHover.EnableMouse then
        pcall(panel.detailHover.EnableMouse, panel.detailHover, true)
    end
    if UI and type(UI.AttachTooltip) == "function" then
        pcall(UI.AttachTooltip, UI, panel.detailHover, function()
            if not panel.selectedItemID then
                return nil
            end
            return BuildItemTooltip(panel, panel.selectedItemID, #(panel.detailSources or {}))
        end)
    end
    if panel.preview then
        panel.preview:BindTrigger(panel.detailHover, function()
            if not panel.selectedItemID then
                return nil
            end
            return panel:GetItem(panel.selectedItemID)
        end)
    end
    panel.detailSourcesTitle = UI:CreateLabel(detail, {
        kind = "muted",
        text = L.WM_DG_SOURCES_TITLE,
        x = 14,
        y = -64,
        width = 180,
        wrap = false,
    })
    panel.detailSourceCount = UI:CreateLabel(detail, {
        kind = "muted",
        text = "",
        point = "TOPRIGHT",
        relativeTo = detail,
        relativePoint = "TOPRIGHT",
        x = -14,
        y = -64,
        width = 180,
        align = "right",
        wrap = false,
    })

    local sourceHolder = UI:CreatePanel(detail, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", detail, "TOPLEFT", 0, -84 },
            { "BOTTOMRIGHT", detail, "BOTTOMRIGHT", 0, 48 },
        },
    })
    panel.sourceList = UI:CreateList(sourceHolder, {
        virtual = true,
        rowHeight = 42,
        rowWidth = 432,
        rightInset = 24,
        emptyText = L.WM_DG_SOURCES_EMPTY,
        name = "dungeonLootSourceList",
        onSelect = function(entry)
            if entry and entry.source then
                OpenRoute(ctx, entry.source.instance, entry.source.bossIndex)
            end
        end,
        onBind = function(row, entry)
            if not row.nameLabel then
                row.nameLabel = UI:CreateLabel(row, {
                    kind = "value",
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = 10,
                    y = -4,
                    width = 312,
                    wrap = false,
                })
                row.metaLabel = UI:CreateLabel(row, {
                    kind = "muted",
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = 10,
                    y = -21,
                    width = 312,
                    wrap = false,
                })
                row.goLabel = UI:CreateLabel(row, {
                    kind = "muted",
                    text = L.WM_DG_BTN_ROUTE,
                    point = "RIGHT",
                    relativePoint = "RIGHT",
                    x = -10,
                    y = 0,
                    width = 64,
                    align = "right",
                    wrap = false,
                })
                if UI and type(UI.AttachTooltip) == "function" then
                    pcall(UI.AttachTooltip, UI, row, function()
                        local bound = row.entry
                        if not bound or not bound.source then
                            return nil
                        end
                        local source = bound.source
                        return {
                            title = source.instanceName
                                or (source.instance and source.instance.name) or "",
                            description = SourceMeta(source) .. " · " .. L.WM_DG_SOURCE_TOOLTIP_HINT,
                        }
                    end)
                end
            end
            row.entry = entry
            if entry and entry.source then
                local source = entry.source
                SetText(row.nameLabel, source.instanceName
                    or (source.instance and source.instance.name) or "")
                SetText(row.metaLabel, SourceMeta(source))
            else
                SetText(row.nameLabel, "")
                SetText(row.metaLabel, "")
            end
        end,
    })

    panel.detailCollectionButton = UI:CreateButton(detail, {
        text = L.WM_DG_BTN_COLLECTION,
        width = 120,
        height = 22,
        variant = "default",
        point = "BOTTOMLEFT",
        relativeTo = detail,
        relativePoint = "BOTTOMLEFT",
        x = 14,
        y = 12,
        onClick = function()
            OpenCollection(ctx)
        end,
    })
    if UI and type(UI.AttachTooltip) == "function" then
        pcall(UI.AttachTooltip, UI, panel.detailCollectionButton, function()
            return {
                title = L.WM_DG_BTN_COLLECTION,
                description = L.WM_DG_COLLECTION_LINK_DESC,
            }
        end)
    end

    function panel:ApplyToolbarLayout()
        local offset = self.toolbarVisible and 34 or 0
        SetShown(self.toolbar.frame, self.toolbarVisible)
        local function place(key, x, y)
            local frame = self[key]
            if frame and frame.ClearAllPoints then pcall(frame.ClearAllPoints, frame) end
            if frame and frame.SetPoint then
                pcall(frame.SetPoint, frame, "TOPLEFT", page, "TOPLEFT", x, y)
            end
        end
        place("search", 0, -offset)
        place("scopeDropdown", 248, -offset)
        place("kindDropdown", 456, -offset)
        place("statusDropdown", 604, -offset)
        place("countLabel", 736, -(offset + 5))
        local function placeBody(holder, x, rightInset)
            if not holder then
                return
            end
            if holder.ClearAllPoints then pcall(holder.ClearAllPoints, holder) end
            if holder.SetPoint then
                pcall(holder.SetPoint, holder, "TOPLEFT", page, "TOPLEFT", x, -(offset + 36))
                pcall(holder.SetPoint, holder, "BOTTOMRIGHT", page, "BOTTOMRIGHT", -rightInset, 0)
            end
        end
        placeBody(self.listHolder, 0, 480)
        placeBody(self.detailHolder, 492, 0)
    end
    panel:ApplyToolbarLayout()

    function panel:UpdateDetail(entries)
        local selectedIndex
        local selectedEntry
        if self.selectedItemID then
            for index, entry in ipairs(entries or {}) do
                if entry.itemID == self.selectedItemID then
                    selectedIndex = index
                    selectedEntry = entry
                    break
                end
            end
        end
        if not selectedEntry and entries and entries[1] then
            selectedEntry = entries[1]
            selectedIndex = 1
            self.selectedItemID = selectedEntry.itemID
        end
        if not selectedEntry then
            self.selectedItemID = nil
            self.detailItem = nil
            self.detailSources = {}
            self.sourceEntries = {}
            SetShown(self.detailEmpty, true)
            SetShown(self.detailContent, false)
            self.sourceList:SetData({})
            return
        end
        local info = self:GetItem(selectedEntry.itemID)
        local sources = selectedEntry.sources or {}
        self.detailItem = info
        self.detailSources = sources
        self.detailSelectedIndex = selectedIndex
        SetShown(self.detailEmpty, false)
        SetShown(self.detailContent, true)
        self.detailIcon:SetIcon(info.icon)
        self.detailIcon:SetItemQuality(info.quality)
        SetText(self.detailName, info.name or "")
        SetText(self.detailMeta, string.format(L.WM_DG_ITEM_META_FMT,
            Dungeon:GetItemTypeText(info), selectedEntry.itemID))
        SetText(self.detailStatusLabel, info.collected and L.WM_DG_STATUS_COLLECTED
            or L.WM_DG_STATUS_UNCOLLECTED)
        StyleText(self.detailStatusLabel, info.collected and "good" or "warn")
        SetText(self.detailSourceCount, string.format(L.WM_DG_LOOT_SOURCE_COUNT_FMT, #sources))
        local sourceEntries = {}
        for index, source in ipairs(sources) do
            sourceEntries[#sourceEntries + 1] = {
                key = "source:" .. tostring(selectedEntry.itemID) .. ":" .. tostring(index),
                source = source,
            }
        end
        self.sourceEntries = sourceEntries
        self.sourceList:SetData(sourceEntries)
    end

    function panel:Refresh()
        local toolbarEnabled = not (ns.Toolbar and ns.Toolbar.IsEnabled
            and not ns.Toolbar.IsEnabled(ctx.module))
        if toolbarEnabled ~= self.toolbarVisible then
            self.toolbarVisible = toolbarEnabled
            self:ApplyToolbarLayout()
        end
        if self.toolbar then
            self.toolbar:Refresh()
        end
        local entries, matched = CollectItems(self)
        if matched > #entries then
            SetText(self.countLabel, string.format(L.WM_DG_LOOT_COUNT_LIMITED_FMT, #entries, matched))
        else
            SetText(self.countLabel, string.format(L.WM_DG_LOOT_COUNT_FMT, matched))
        end
        self.syncingSelection = true
        self.listView:SetData(entries)
        if type(self.listView.Select) == "function" then
            -- Resolve the selection first so the rendered rows know their item.
            local selectedIndex
            if self.selectedItemID then
                for index, entry in ipairs(entries) do
                    if entry.itemID == self.selectedItemID then
                        selectedIndex = index
                        break
                    end
                end
            end
            if not selectedIndex and entries[1] then
                selectedIndex = 1
            end
            self:UpdateDetail(entries)
            if selectedIndex then
                pcall(self.listView.Select, self.listView, selectedIndex)
            end
        else
            self:UpdateDetail(entries)
        end
        self.syncingSelection = false
        if self.preview then
            self.preview:Refresh()
        end
    end

    page.__wmRefresh = function()
        panel:Refresh()
    end
    panel:Refresh()
    return panel
end

function Views.RefreshLoot(page, ctx)
    if page and page.__wmRefresh then
        page.__wmRefresh()
    end
end

return Views
