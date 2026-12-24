local addonName, ns = ...

local L = ns.L
local Catalog = ns.Catalog
local Pins = ns.Pins
local Actions = ns.Actions
local Module = ns.MapNotes

local Views = {}
ns.Views = Views

local function GetUI()
    if WarbandMateAPI and type(WarbandMateAPI.GetUI) == "function" then
        local ok, ui = pcall(WarbandMateAPI.GetUI, WarbandMateAPI)
        if ok and ui then
            return ui
        end
    end
    return nil
end

local function GetService(name)
    if WarbandMateAPI and type(WarbandMateAPI.GetService) == "function" then
        return WarbandMateAPI:GetService(name)
    end
    return nil
end

local function RequestRefresh()
    if WarbandMateAPI and type(WarbandMateAPI.RequestRefresh) == "function" then
        pcall(WarbandMateAPI.RequestRefresh, WarbandMateAPI)
    end
end

local function FieldLine(label, value)
    local separator = ns.isZh and "：" or ": "
    return tostring(label or "") .. separator .. tostring(value or "")
end

local function SetText(label, text)
    if label and type(label.SetText) == "function" then
        pcall(label.SetText, label, tostring(text or ""))
    end
end

local function SetShown(frame, shown)
    if frame and type(frame.SetShown) == "function" then
        pcall(frame.SetShown, frame, shown and true or false)
    elseif frame then
        if shown and type(frame.Show) == "function" then
            pcall(frame.Show, frame)
        elseif not shown and type(frame.Hide) == "function" then
            pcall(frame.Hide, frame)
        end
    end
end

local function SelectedNodeUsable(node)
    if not node then
        return false
    end
    return true
end

function Views.CreateSearch(page, ctx)
    local UI = GetUI()
    if not UI then
        return
    end
    local panel = {
        ctx = ctx,
        categoryFilter = "all",
        includeConditional = Catalog.state.showConditional == true,
        settingConditional = Catalog.state.showConditional == true,
        entries = {},
        selectedNode = nil,
    }

    local search = UI:CreateSearchBox(page, {
        x = 0,
        y = 0,
        width = 340,
        height = 24,
        placeholder = L.WM_MN_SEARCH_PLACEHOLDER,
        onChange = function(text)
            panel.searchText = text or ""
            panel:ApplyFilter()
        end,
    })
    panel.search = search

    local categoryItems = { { value = "all", text = L.WM_MN_FILTER_ALL } }
    for _, category in ipairs(Catalog:GetCategories()) do
        categoryItems[#categoryItems + 1] = { value = category.id, text = category.label }
    end
    local categoryDropdown = UI:CreateDropdown(page, {
        width = 150,
        height = 24,
        x = 348,
        y = 0,
        items = categoryItems,
        onChange = function(value)
            panel.categoryFilter = value or "all"
            panel:ApplyFilter()
        end,
    })
    if categoryDropdown then
        if type(categoryDropdown.SetValue) == "function" then
            categoryDropdown:SetValue("all", L.WM_MN_FILTER_ALL)
        end
    end
    panel.categoryDropdown = categoryDropdown

    local conditionalCheckbox = UI:CreateCheckbox(page, {
        size = 20,
        text = L.WM_MN_FILTER_CONDITIONAL,
        x = 508,
        y = -2,
        labelWidth = 164,
        checked = panel.includeConditional,
        onChange = function(checked)
            panel.includeConditional = checked and true or false
            panel:ApplyFilter()
        end,
    })
    panel.conditionalCheckbox = conditionalCheckbox

    local fogButton = UI:CreateButton(page, {
        text = L.WM_MN_BTN_FOG,
        width = 136,
        height = 24,
        variant = "default",
        point = "TOPLEFT",
        relativeTo = page,
        relativePoint = "TOPLEFT",
        x = 812,
        y = 0,
        onClick = function()
            local mapPins = GetService("mapPins")
            if mapPins and type(mapPins.ToggleFogRemoval) == "function" then
                mapPins:ToggleFogRemoval()
            end
            panel:UpdateFogButton()
            RequestRefresh()
        end,
    })
    panel.fogButton = fogButton

    panel.countLabel = UI:CreateLabel(page, {
        kind = "muted",
        text = "",
        x = 0,
        y = -32,
        width = 700,
        wrap = false,
    })

    local leftPanel = UI:CreatePanel(page, {
        variant = "transparent",
        width = 468,
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 0, -54 },
            { "BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0 },
        },
    })
    panel.leftPanel = leftPanel

    local list = UI:CreateList(leftPanel, {
        virtual = true,
        rowHeight = 42,
        rowWidth = 444,
        rightInset = 8,
        emptyText = L.WM_MN_EMPTY,
        emptyX = 6,
        emptyY = -42,
        emptyWidth = 420,
        onSelect = function(entry)
            if entry and entry.node then
                Module.selectedKey = entry.node.key
                panel:ShowDetail(entry.node)
            end
        end,
        onBind = function(row, entry)
            if not row.icon then
                row.icon = UI:CreateIcon(row, {
                    size = 22,
                    point = "LEFT",
                    relativeTo = row,
                    relativePoint = "LEFT",
                    x = 8,
                    y = 0,
                    icon = "Interface\\Icons\\INV_Misc_Note_01",
                })
                row.nameLabel = UI:CreateLabel(row, {
                    kind = "value",
                    text = "",
                    point = "LEFT",
                    relativeTo = row,
                    relativePoint = "LEFT",
                    x = 38,
                    y = 0,
                    width = 216,
                    wrap = false,
                })
                row.metaLabel = UI:CreateLabel(row, {
                    kind = "muted",
                    text = "",
                    point = "LEFT",
                    relativeTo = row,
                    relativePoint = "LEFT",
                    x = 258,
                    y = 0,
                    width = 178,
                    align = "right",
                    wrap = false,
                })
                if type(UI.AttachTooltip) == "function" then
                    UI:AttachTooltip(row, function()
                        local bound = row._entry
                        if bound and bound.node then
                            return Pins.GetNodeTooltip(bound.node)
                        end
                        return nil
                    end)
                end
            end
            row._entry = entry
            if not entry then
                return
            end
            local node = entry.node
            if row.icon and type(row.icon.SetIcon) == "function" then
                row.icon:SetIcon(Catalog:GetNodeIcon(node))
            end
            SetText(row.nameLabel, entry.name or "")
            SetText(row.metaLabel, string.format("%s · %s", entry.subtypeLabel or "", entry.mapName or ""))
        end,
    })
    panel.list = list

    local rightPanel = UI:CreatePanel(page, {
        variant = "transparent",
        width = 456,
        anchor = {
            { "TOPRIGHT", page, "TOPRIGHT", 0, -54 },
            { "BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0 },
        },
    })
    panel.rightPanel = rightPanel

    local card = UI:CreatePanel(rightPanel, {
        variant = "panel",
        anchor = {
            { "TOPLEFT", rightPanel, "TOPLEFT", 0, 0 },
            { "BOTTOMRIGHT", rightPanel, "BOTTOMRIGHT", 0, 0 },
        },
    })
    panel.detailCard = card

    panel.detailIcon = UI:CreateIcon(card, {
        size = 36,
        x = 16,
        y = -16,
        icon = "Interface\\Icons\\INV_Misc_Note_01",
    })
    panel.detailTitle = UI:CreateLabel(card, {
        kind = "bodyStrong",
        text = L.WM_MN_DETAIL_TITLE,
        x = 62,
        y = -16,
        width = 372,
        wrap = false,
    })
    panel.detailMeta = UI:CreateLabel(card, {
        kind = "muted",
        text = "",
        x = 62,
        y = -42,
        width = 372,
        wrap = true,
    })
    panel.detailFields = UI:CreateLabel(card, {
        kind = "label",
        text = L.WM_MN_DETAIL_EMPTY,
        x = 16,
        y = -78,
        width = 424,
        wrap = true,
    })
    panel.detailWarning = UI:CreateLabel(card, {
        kind = "muted",
        text = "",
        x = 16,
        y = -224,
        width = 424,
        wrap = true,
    })

    panel.openMapButton = UI:CreateButton(card, {
        text = L.WM_MN_BTN_OPEN_MAP,
        width = 140,
        height = 24,
        variant = "default",
        x = 16,
        y = -286,
        onClick = function()
            local node = panel.selectedNode
            if node then
                Actions.OpenMap(node, ctx)
            end
        end,
    })
    panel.waypointButton = UI:CreateButton(card, {
        text = L.WM_MN_BTN_WAYPOINT,
        width = 120,
        height = 24,
        variant = "default",
        x = 164,
        y = -286,
        onClick = function()
            local node = panel.selectedNode
            if node then
                Actions.SetWaypoint(node, ctx)
            end
        end,
    })
    panel.primaryButton = UI:CreateButton(card, {
        text = L.WM_MN_BTN_INSTANCE,
        width = 152,
        height = 24,
        variant = "default",
        x = 292,
        y = -286,
        onClick = function()
            local node = panel.selectedNode
            if not node then
                return
            end
            if node.category == "instances" and Catalog:GetNodeInstance(node) then
                Actions.OpenInstance(node, ctx)
            elseif node.category == "professions" and node.professionKey then
                Actions.OpenProfessionPage(node, ctx)
            elseif node.category == "transport" then
                Actions.OpenTeleportPage(node, ctx)
            end
        end,
    })
    panel.copyButton = UI:CreateButton(card, {
        text = L.WM_MN_BTN_COPY,
        width = 140,
        height = 24,
        variant = "default",
        x = 16,
        y = -320,
        onClick = function()
            local node = panel.selectedNode
            if node then
                Actions.CopyCoordinates(node, ctx)
            end
        end,
    })

    function panel:UpdateFogButton()
        local mapPins = GetService("mapPins")
        local enabled = mapPins and type(mapPins.IsFogRemovalEnabled) == "function"
            and mapPins:IsFogRemovalEnabled() or false
        if self.fogButton and type(self.fogButton.SetLabel) == "function" then
            self.fogButton:SetLabel(enabled and L.WM_MN_BTN_FOG_RESTORE or L.WM_MN_BTN_FOG)
        end
    end

    function panel:ShowDetail(node)
        self.selectedNode = node
        if not SelectedNodeUsable(node) then
            SetText(self.detailTitle, L.WM_MN_DETAIL_TITLE)
            SetText(self.detailMeta, "")
            SetText(self.detailFields, L.WM_MN_DETAIL_EMPTY)
            SetText(self.detailWarning, "")
            if self.detailIcon and type(self.detailIcon.SetIcon) == "function" then
                self.detailIcon:SetIcon("Interface\\Icons\\INV_Misc_Note_01")
            end
            SetShown(self.openMapButton, false)
            SetShown(self.waypointButton, false)
            SetShown(self.primaryButton, false)
            SetShown(self.copyButton, false)
            return
        end
        local name = Catalog:GetNodeName(node)
        local categoryLabel = Catalog:GetCategoryLabel(node.category)
        local subtypeLabel = Catalog:GetSubtypeLabel(node)
        local mapName = Catalog:GetMapName(node.mapID)
        if self.detailIcon and type(self.detailIcon.SetIcon) == "function" then
            self.detailIcon:SetIcon(Catalog:GetNodeIcon(node))
        end
        SetText(self.detailTitle, name)
        SetText(self.detailMeta, categoryLabel .. " · " .. subtypeLabel)
        local lines = {}
        lines[#lines + 1] = FieldLine(L.WM_MN_FIELD_CATEGORY, categoryLabel)
        lines[#lines + 1] = FieldLine(L.WM_MN_FIELD_TYPE, subtypeLabel)
        lines[#lines + 1] = FieldLine(L.WM_MN_FIELD_MAP, mapName)
        lines[#lines + 1] = FieldLine(L.WM_MN_FIELD_COORDS,
            string.format(L.WM_MN_COORDS_FMT, (node.x or 0) * 100, (node.y or 0) * 100))
        if node.professionKey then
            lines[#lines + 1] = FieldLine(L.WM_MN_FIELD_PROFESSION,
                Catalog:GetProfessionLabel(node.professionKey))
        end
        if node.classKey then
            lines[#lines + 1] = FieldLine(L.WM_MN_FIELD_CLASS, Catalog:GetClassLabel(node.classKey))
        end
        if node.category == "transport" then
            local linkName
            if node.linkMapID then
                linkName = Catalog:GetMapName(node.linkMapID)
            elseif type(node.linkMaps) == "table" and node.linkMaps[1] then
                linkName = Catalog:GetMapName(node.linkMaps[1])
            end
            if linkName then
                lines[#lines + 1] = FieldLine(L.WM_MN_FIELD_LINK, linkName)
            end
        end
        if node.category == "instances" then
            local instance = Catalog:ResolveInstance(node)
            if instance then
                local locked = Catalog:GetLockoutLocked(node)
                lines[#lines + 1] = FieldLine(L.WM_MN_FIELD_STATUS,
                    locked and L.WM_MN_STATUS_LOCKED or L.WM_MN_STATUS_READY)
                local collected, total = Catalog:GetCollectionStats(node)
                if collected and total and total > 0 then
                    lines[#lines + 1] = FieldLine(L.WM_MN_FIELD_COLLECTION,
                        string.format(L.WM_MN_COLLECTION_FMT, collected, total))
                end
            end
        end
        local statusText = L.WM_MN_STATUS_STABLE
        if node.timeState == "conditional" then
            statusText = L.WM_MN_STATUS_TIMELINE
        elseif node.timeState == "legacy" then
            statusText = L.WM_MN_STATUS_LEGACY
        end
        lines[#lines + 1] = FieldLine(L.WM_MN_FIELD_TIMELINE, statusText)
        SetText(self.detailFields, table.concat(lines, "\n"))
        local warning = ""
        if node.timeState == "conditional" then
            warning = L.WM_MN_TIMELINE_WARNING
        elseif node.timeState == "legacy" then
            warning = L.WM_MN_LEGACY_WARNING
        end
        if type(node.timeNote) == "string" and node.timeNote ~= "" then
            warning = warning ~= "" and (warning .. "\n" .. node.timeNote) or node.timeNote
        end
        SetText(self.detailWarning, warning)
        SetShown(self.openMapButton, true)
        SetShown(self.waypointButton, true)
        SetShown(self.copyButton, true)
        local primaryText = nil
        if node.category == "instances" and Catalog:GetNodeInstance(node) then
            primaryText = L.WM_MN_BTN_INSTANCE
        elseif node.category == "professions" and node.professionKey then
            primaryText = string.format(L.WM_MN_BTN_PROFESSION_FMT,
                Catalog:GetProfessionLabel(node.professionKey))
        elseif node.category == "transport" then
            primaryText = L.WM_MN_BTN_TELEPORT
        end
        if primaryText then
            SetShown(self.primaryButton, true)
            if self.primaryButton and type(self.primaryButton.SetLabel) == "function" then
                self.primaryButton:SetLabel(primaryText)
            end
        else
            SetShown(self.primaryButton, false)
        end
    end

    function panel:ApplyFilter()
        local query = ""
        if self.search and type(self.search.GetText) == "function" then
            query = self.search:GetText() or ""
        elseif self.searchText then
            query = self.searchText
        end
        local includeConditional = self.includeConditional or Catalog.state.showConditional == true
        local trimmed = tostring(query or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if trimmed ~= "" or self.categoryFilter ~= "all" then
            if Module.ClearCluster then
                Module:ClearCluster()
            end
        end
        local results, total
        local clusterKeys = Module.GetClusterKeys and Module:GetClusterKeys() or nil
        if clusterKeys and #clusterKeys > 0 and trimmed == "" and self.categoryFilter == "all" then
            results = {}
            for _, key in ipairs(clusterKeys) do
                local node = Catalog:GetNodeByKey(key)
                if node and Catalog:MatchesFaction(node) then
                    local allowed = node.timeState == "stable"
                        or (node.timeState == "conditional" and includeConditional)
                    if allowed then
                        local entry = Catalog:BuildSearchEntry(node)
                        if entry then
                            results[#results + 1] = entry
                        end
                    end
                end
            end
            total = #results
        else
            results, total = Catalog:Search(query, {
                category = self.categoryFilter,
                includeConditional = includeConditional,
            })
        end
        self.entries = results
        if self.list then
            self.list:SetData(results)
        end
        if total > #results then
            SetText(self.countLabel, string.format(L.WM_MN_RESULT_COUNT_LIMITED_FMT, total, #results))
        else
            SetText(self.countLabel, string.format(L.WM_MN_RESULT_COUNT_FMT, total))
        end
        local selectedKey = Module.selectedKey
        local selectedEntry, selectedIndex
        if selectedKey then
            for index, entry in ipairs(results) do
                if entry.node and entry.node.key == selectedKey then
                    selectedEntry = entry
                    selectedIndex = index
                    break
                end
            end
        end
        if selectedIndex and self.list then
            self.list:Select(selectedIndex)
        end
        local node = selectedEntry and selectedEntry.node or nil
        if not node and selectedKey then
            node = nil
        end
        self:ShowDetail(node)
        self:UpdateFogButton()
    end

    function panel:Refresh()
        local selectedKey = Module.selectedKey
        local currentSetting = Catalog.state.showConditional == true
        if self.settingConditional ~= currentSetting then
            self.settingConditional = currentSetting
            self.includeConditional = currentSetting
        end
        if self.conditionalCheckbox and type(self.conditionalCheckbox.SetChecked) == "function" then
            self.conditionalCheckbox:SetChecked(self.includeConditional)
        end
        self:ApplyFilter()
        if selectedKey and not self.selectedNode then
            local entry
            for _, candidate in ipairs(self.entries or {}) do
                if candidate.node and candidate.node.key == selectedKey then
                    entry = candidate
                    break
                end
            end
            if entry then
                self:ShowDetail(entry.node)
            end
        end
    end

    page.__wmRefresh = function()
        panel:Refresh()
    end
    page.mapNotesPanel = panel
    panel:Refresh()
end

function Views.RefreshSearch(page, ctx)
    if page and page.__wmRefresh then
        page.__wmRefresh()
    end
end

return Views
