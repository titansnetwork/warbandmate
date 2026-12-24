local addonName, ns = ...

local UI = ns.UI
if not UI then
    return
end

local SORT_UP_ICON = UI:GetStyleTexture("glyph.sortUp")
local SORT_DOWN_ICON = UI:GetStyleTexture("glyph.sortDown")

local function DefaultNumberText(value)
    value = tonumber(value) or 0
    if value == math.floor(value) then
        return tostring(math.floor(value))
    end
    return string.format("%.1f", value)
end

local AGGREGATE_AUTO = {
    text = "count",
    string = "count",
    name = "count",
    identifier = "count",
    key = "count",
    number = "sum",
    numeric = "sum",
    money = "sum",
    duration = "sum",
    quantity = "sum",
    count = "sum",
    average = "avg",
    avg = "avg",
    itemlevel = "avg",
    ilvl = "avg",
    percent = "avg",
    rate = "avg",
    maximum = "max",
    max = "max",
    minimum = "min",
    min = "min",
}

-- Business table component: pinned header with sortable/icon-only columns,
-- virtualized body, fixed summary footer row (auto count/sum/avg/min/max),
-- outer border, header/footer separators and optional per-column visibility.
function UI:CreateDataTable(parent, opts)
    opts = opts or {}
    local width = tonumber(opts.width) or 948
    local rowWidth = tonumber(opts.rowWidth) or 928
    if tonumber(opts.minWidth) and width < tonumber(opts.minWidth) then
        width = tonumber(opts.minWidth)
    end
    if tonumber(opts.maxWidth) and width > tonumber(opts.maxWidth) then
        width = tonumber(opts.maxWidth)
    end
    local headerHeight = tonumber(opts.headerHeight) or 26
    local footerHeight = tonumber(opts.footerHeight) or 26
    local rowHeight = tonumber(opts.rowHeight) or 28
    local topOffset = tonumber(opts.topOffset) or 0
    local bottomOffset = tonumber(opts.bottomOffset) or 0
    local defaultAlign = opts.align or "left"
    local allowColumnConfig = opts.columnConfig ~= false
    local hiddenColumns = opts.hiddenColumns or {}
    local tableObject = {
        hiddenColumns = hiddenColumns,
        opts = opts,
        columns = {},
        rows = {},
        footerRows = {},
        visibleColumns = {},
        footerCells = {},
        page = 1,
        pageCount = 1,
    }

    local borderFrame = self:CreatePanel(parent, {
        variant = "transparent",
        width = width,
        anchor = {
            { "TOPLEFT", parent, "TOPLEFT", 0, topOffset },
            { "BOTTOMLEFT", parent, "BOTTOMLEFT", 0, bottomOffset },
        },
    })
    local borderOverlay = self:ApplySurfaceBorderOverlay(borderFrame, 4)
    if borderOverlay then
        self:SetTextureColor(borderOverlay, "border")
    end
    if borderFrame.SetFrameLevel then
        local baseLevel = 1
        if type(parent.GetFrameLevel) == "function" then
            local ok, value = pcall(parent.GetFrameLevel, parent)
            baseLevel = ok and tonumber(value) or 1
        end
        borderFrame:SetFrameLevel(baseLevel + 30)
    end
    tableObject.border = borderFrame
    tableObject.borderOverlay = borderOverlay

    local header = self:CreatePanel(parent, {
        variant = "transparent",
        width = rowWidth,
        height = headerHeight,
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = 0,
        y = topOffset,
    })
    tableObject.header = header
    local headerScroll = CreateFrame("ScrollFrame", nil, header)
    headerScroll:SetPoint("TOPLEFT", header, "TOPLEFT", 0, 0)
    headerScroll:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0)
    local headerContent = CreateFrame("Frame", nil, headerScroll)
    headerContent:SetSize(rowWidth, headerHeight)
    headerScroll:SetScrollChild(headerContent)
    tableObject.headerScroll = headerScroll
    tableObject.headerContent = headerContent
    tableObject.headerDivider = self:CreateDivider(borderFrame, {
        height = 1,
        width = width,
        point = "TOPLEFT",
        relativeTo = parent,
        relativePoint = "TOPLEFT",
        x = 0,
        y = topOffset - headerHeight - 1,
        alpha = 0.18,
    })

    local footer = self:CreatePanel(parent, {
        variant = "transparent",
        width = rowWidth,
        height = footerHeight,
        point = "BOTTOMLEFT",
        relativePoint = "BOTTOMLEFT",
        x = 0,
        y = bottomOffset,
    })
    tableObject.footer = footer
    local footerScroll = CreateFrame("ScrollFrame", nil, footer)
    footerScroll:SetPoint("TOPLEFT", footer, "TOPLEFT", 0, 0)
    footerScroll:SetPoint("BOTTOMRIGHT", footer, "BOTTOMRIGHT", 0, 0)
    local footerContent = CreateFrame("Frame", nil, footerScroll)
    footerContent:SetSize(rowWidth, footerHeight)
    footerScroll:SetScrollChild(footerContent)
    tableObject.footerScroll = footerScroll
    tableObject.footerContent = footerContent
    tableObject.footerDivider = self:CreateDivider(borderFrame, {
        height = 1,
        width = width,
        point = "BOTTOMLEFT",
        relativeTo = parent,
        relativePoint = "BOTTOMLEFT",
        x = 0,
        y = bottomOffset + footerHeight + 1,
        alpha = 0.18,
    })

    local listHolder = self:CreatePanel(parent, {
        variant = "transparent",
        width = width,
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = 0,
        y = topOffset - headerHeight - 2,
    })
    tableObject.listHolder = listHolder
    local list
    local BindRow
    list = self:CreateList(listHolder, {
        name = opts.name,
        virtual = true,
        overscan = opts.overscan or 2,
        rowHeight = rowHeight,
        rowWidth = rowWidth,
        rightInset = 20,
        rowBackground = opts.rowBackground,
        emptyText = opts.emptyText or "",
        emptyX = 6,
        emptyY = -8,
        emptyWidth = rowWidth - 24,
        onBind = function(row, entry, index)
            if BindRow then
                BindRow(row, entry, index)
            end
        end,
    })
    tableObject.list = list
    tableObject.holder = listHolder
    tableObject.scroll = list.scroll

    local horizontalScrollBar = self:CreatePanel(parent, {
        variant = "transparent",
        width = rowWidth,
        height = 6,
        point = "BOTTOMLEFT",
        relativePoint = "BOTTOMLEFT",
        x = 0,
        y = bottomOffset + footerHeight + 3,
    })
    self:ApplySurface(horizontalScrollBar, {
        radius = 2,
        bg = "scrollTrack",
        border = false,
        innerShadow = 1,
    })
    local horizontalThumb = CreateFrame("Button", nil, horizontalScrollBar, "BackdropTemplate")
    horizontalThumb:SetSize(24, 6)
    horizontalThumb:SetPoint("TOPLEFT", horizontalScrollBar, "TOPLEFT", 0, 0)
    self:ApplySurface(horizontalThumb, {
        radius = 2,
        bg = "scrollThumb",
        border = false,
        highlight = 0.55,
    })
    if horizontalThumb.RegisterForDrag then
        horizontalThumb:RegisterForDrag("LeftButton")
    end
    horizontalThumb:SetScript("OnEnter", function(thumb)
        self:SetBackdropColors(thumb, "scrollThumbHover", false)
    end)
    horizontalThumb:SetScript("OnLeave", function(thumb)
        if not thumb._dragging then
            self:SetBackdropColors(thumb, "scrollThumb", false)
        end
    end)
    horizontalScrollBar.thumb = horizontalThumb
    horizontalScrollBar:Hide()
    tableObject.horizontalScrollBar = horizontalScrollBar
    tableObject.horizontalThumb = horizontalThumb
    tableObject.horizontalOffset = 0
    tableObject.contentWidth = rowWidth
    tableObject.viewportWidth = rowWidth

    local function SyncHorizontalScroll(offset)
        local viewport = rowWidth
        local contentWidth = math.max(viewport, tonumber(tableObject.contentWidth) or viewport)
        local maxOffset = math.max(0, contentWidth - viewport)
        offset = math.max(0, math.min(tonumber(offset) or 0, maxOffset))
        tableObject.horizontalOffset = offset
        if list.scroll and list.scroll.SetHorizontalScroll then
            pcall(list.scroll.SetHorizontalScroll, list.scroll, offset)
        end
        if headerScroll and headerScroll.SetHorizontalScroll then
            pcall(headerScroll.SetHorizontalScroll, headerScroll, offset)
        end
        if footerScroll and footerScroll.SetHorizontalScroll then
            pcall(footerScroll.SetHorizontalScroll, footerScroll, offset)
        end
        if horizontalThumb then
            local thumbWidth = contentWidth > viewport
                and math.max(24, math.floor(viewport * viewport / contentWidth))
                or viewport
            horizontalThumb:SetWidth(thumbWidth)
            local travel = math.max(0, viewport - thumbWidth)
            local x = maxOffset > 0 and (offset / maxOffset) * travel or 0
            horizontalThumb:ClearAllPoints()
            horizontalThumb:SetPoint("TOPLEFT", horizontalScrollBar, "TOPLEFT",
                math.floor(x + 0.5), 0)
        end
    end

    local dragStartOffset, dragStartCursor
    local function UpdateHorizontalDrag(thumb)
        if not thumb._dragging then
            return
        end
        local viewport = rowWidth
        local contentWidth = math.max(viewport, tonumber(tableObject.contentWidth) or viewport)
        local maxOffset = math.max(0, contentWidth - viewport)
        if maxOffset <= 0 then
            return
        end
        local currentX = 0
        if type(GetCursorPosition) == "function" then
            currentX = GetCursorPosition() or 0
            local scale = 1
            if UIParent and type(UIParent.GetEffectiveScale) == "function" then
                scale = UIParent:GetEffectiveScale() or 1
            end
            currentX = currentX / (scale ~= 0 and scale or 1)
        end
        local thumbWidth = math.max(24, math.floor(viewport * viewport / contentWidth))
        local travel = math.max(1, viewport - thumbWidth)
        local delta = currentX - (dragStartCursor or currentX)
        local offset = (dragStartOffset or 0) + (delta / travel) * maxOffset
        SyncHorizontalScroll(offset)
    end
    horizontalThumb:SetScript("OnDragStart", function(thumb)
        thumb._dragging = true
        dragStartOffset = tableObject.horizontalOffset or 0
        if type(GetCursorPosition) == "function" then
            local cursorX = GetCursorPosition() or 0
            local scale = 1
            if UIParent and type(UIParent.GetEffectiveScale) == "function" then
                scale = UIParent:GetEffectiveScale() or 1
            end
            dragStartCursor = cursorX / (scale ~= 0 and scale or 1)
        else
            dragStartCursor = 0
        end
        self:SetBackdropColors(thumb, "scrollThumbHover", false)
        thumb:SetScript("OnUpdate", UpdateHorizontalDrag)
    end)
    horizontalThumb:SetScript("OnDragStop", function(thumb)
        thumb._dragging = false
        thumb:SetScript("OnUpdate", nil)
        self:SetBackdropColors(thumb, "scrollThumb", false)
    end)

    local headerSlots = {}
    local footerSlots = {}
    local function MeasureTextWidth(text, kind)
        if type(self.MeasureText) == "function" then
            local ok, value = pcall(self.MeasureText, self, tostring(text or ""), kind or "columnHeader")
            if ok and tonumber(value) then
                return tonumber(value)
            end
        end
        return 0
    end

    local function HideCell(cell)
        if not cell then
            return
        end
        if cell.label and cell.label.Hide then
            cell.label:Hide()
        end
        cell._labelShown = false
        cell._visibleIconKey = nil
        for _, icon in pairs(cell.icons or {}) do
            if icon and icon.Hide then
                icon:Hide()
            end
        end
    end

    local function SetLabelShown(cell, shown)
        shown = shown and true or false
        if cell._labelShown == shown then
            return
        end
        if shown then
            cell.label:Show()
        else
            cell.label:Hide()
        end
        cell._labelShown = shown
    end

    local function EnsureCell(row, slotIndex, column)
        local cells = row._dtCells
        if not cells then
            cells = {}
            row._dtCells = cells
        end
        local cell = cells[slotIndex]
        if not cell then
            local gridX = column._gridX or 0
            local label = self:CreateLabel(row, {
                kind = "body",
                bare = true,
            })
            if label.SetWordWrap then
                label:SetWordWrap(false)
            end
            cell = { row = row, label = label, icons = {}, _iconX = gridX + 8 }
            cells[slotIndex] = cell
        end
        cell.row = row
        cell.column = column
        cell.gridX = column._gridX or 0
        cell._iconX = cell.gridX + 8
        return cell
    end

    local function EnsureCellIcon(cell, iconType, size)
        local key = iconType == "item" and "item" or "neutral"
        local icon = cell.icons[key]
        if not icon then
            if key == "item" then
                icon = self:CreateItemIcon(cell.row, {
                    size = size,
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = cell._iconX or 8,
                    y = 0,
                    icon = nil,
                })
            else
                icon = self:CreateIcon(cell.row, {
                    size = size,
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = cell._iconX or 8,
                    y = 0,
                    icon = nil,
                })
            end
            if opts.cellTooltip and icon.EnableMouse then
                icon:EnableMouse(true)
                self:AttachTooltip(icon, function()
                    local source = opts.cellTooltip
                    if type(source) == "function" then
                        local ok, spec = pcall(source, cell.entry, cell.column,
                            cell.index, cell.row)
                        return ok and spec or nil
                    end
                    return source
                end)
            end
            cell.icons[key] = icon
        end
        if icon.SetSize then
            icon:SetSize(size, size)
        end
        return icon
    end

    local function EnsureGroupWidgets(row)
        if row._dtGroup then
            return row._dtGroup
        end
        local toggle = self:CreateButton(row, {
            variant = "default",
            width = 18,
            height = 18,
            point = "LEFT",
            relativePoint = "LEFT",
            x = 4,
            y = 0,
            text = "-",
            onClick = function()
                local handler = row._dtToggleHandler
                if handler then
                    handler()
                end
            end,
        })
        toggle._Layout = function(button)
            local label = button.label
            if not label then
                return
            end
            local pressY = (button._pressed and not button._disabled) and -1 or 0
            label:ClearAllPoints()
            label:SetPoint("CENTER", button, "CENTER", 0, pressY)
            label:SetJustifyH("CENTER")
        end
        toggle:_Layout()
        local label = self:CreateLabel(row, {
            kind = "bodyStrong",
            text = "",
            point = "LEFT",
            relativePoint = "LEFT",
            x = 24,
            y = 0,
            width = rowWidth - 34,
            wrap = false,
            color = "section",
        })
        local right = self:CreateLabel(row, {
            kind = "secondary",
            text = "",
            point = "RIGHT",
            relativePoint = "RIGHT",
            x = -10,
            y = 0,
            width = 520,
            align = "right",
            wrap = false,
            color = "muted",
        })
        row._dtGroup = { toggle = toggle, label = label, right = right }
        return row._dtGroup
    end

    local function RenderCell(cell, entry, column, index, row)
        cell.entry, cell.column, cell.index, cell.row = entry, column, index, row
        local gridX = column._gridX or cell.gridX or 0
        cell.gridX = gridX
        cell._iconX = gridX + math.min(4, math.max(2, column._gridPadding
            or tonumber(column.padding) or 4))
        local colWidth = column._gridWidth or tonumber(column.width) or 80
        local colPadding = column._gridPadding or tonumber(column.padding) or 4
        local colAlign = column._gridAlign or column.align or defaultAlign

        local spec
        if opts.getCell then
            local ok, value = pcall(opts.getCell, entry, column, index, tableObject)
            if ok then
                spec = value
            end
        end
        if type(spec) ~= "table" then
            spec = { text = spec }
        end
        local text = spec.text
        local textValue = text ~= nil and tostring(text) or ""
        local hasText = textValue ~= ""
        local iconSpec = spec.icon
        local labelX = colPadding
        local labelWidth = math.max(8, colWidth - colPadding * 2)
        local labelAlign = colAlign
        if colAlign == "left" and column.headerIndent then
            labelX = column.headerIndent
            labelWidth = math.max(8, colWidth - labelX - colPadding)
        elseif colAlign == "right" and column.sortable and column.icon == nil then
            labelWidth = math.max(8, labelWidth - 9)
        end

        local icon = nil
        local iconKey = nil
        local iconApplied = false
        if iconSpec ~= nil then
            local iconType = spec.iconType or column.iconType or "neutral"
            iconKey = iconType == "item" and "item" or "neutral"
            local size = tonumber(spec.iconSize or column.iconSize or column._gridIconSize)
                or 22
            icon = EnsureCellIcon(cell, iconType, size)
            if (column.iconType == "item" or spec.quality ~= nil)
                and icon.SetItemQuality then
                icon:SetItemQuality(tonumber(spec.quality) or 1)
            end
            if icon.SetIcon and icon:SetIcon(iconSpec) then
                iconApplied = true
            else
                icon = nil
            end
        end

        if iconApplied then
            if cell._visibleIconKey ~= iconKey then
                local previousKey = cell._visibleIconKey
                if previousKey and previousKey ~= iconKey then
                    local previous = cell.icons[previousKey]
                    if previous and previous.Hide then
                        previous:Hide()
                    end
                end
                cell._visibleIconKey = iconKey
            end
            if hasText then
                local iconX = math.min(4, math.max(2, colPadding))
                local size = tonumber(spec.iconSize or column.iconSize
                    or column._gridIconSize) or 22
                labelX = column.headerIndent or math.min(26, math.max(22, size + 8))
                labelWidth = math.max(8, colWidth - labelX - colPadding)
                labelAlign = "left"
                local targetX = gridX + iconX
                if cell._iconTargetX ~= targetX or cell._iconCentered then
                    icon:ClearAllPoints()
                    icon:SetPoint("LEFT", row, "LEFT", targetX, 0)
                    cell._iconTargetX = targetX
                    cell._iconCentered = false
                end
            else
                local targetX = gridX + colWidth * 0.5
                if cell._iconTargetX ~= targetX or not cell._iconCentered
                    or cell._iconCenterRelative ~= "LEFT" then
                    icon:ClearAllPoints()
                    icon:SetPoint("CENTER", row, "LEFT", targetX, 0)
                    cell._iconTargetX = targetX
                    cell._iconCentered = true
                    cell._iconCenterRelative = "LEFT"
                end
            end
        elseif cell._visibleIconKey ~= nil then
            local previous = cell.icons[cell._visibleIconKey]
            if previous and previous.Hide then
                previous:Hide()
            end
            cell._visibleIconKey = nil
        end

        local alignValue = labelAlign == "right" and "RIGHT"
            or (labelAlign == "left" and "LEFT" or "CENTER")
        local value = hasText and textValue or ""
        if cell._text ~= value then
            cell.label:SetText(value)
            cell._text = value
        end
        if hasText then
            local targetX = gridX + labelX
            if cell._labelTargetX ~= targetX then
                cell.label:ClearAllPoints()
                cell.label:SetPoint("LEFT", row, "LEFT", targetX, 0)
                cell._labelTargetX = targetX
            end
            if cell._labelWidth ~= labelWidth then
                cell.label:SetWidth(labelWidth)
                cell._labelWidth = labelWidth
            end
            if cell._labelAlign ~= alignValue then
                cell.label:SetJustifyH(alignValue)
                cell._labelAlign = alignValue
            end
            SetLabelShown(cell, true)
        else
            SetLabelShown(cell, false)
        end
        local styleKind = spec.kind or column.kind or "body"
        if cell._styleKind ~= styleKind then
            self:StyleText(cell.label, styleKind)
            cell._styleKind = styleKind
        end
        local colorKey = spec.color or column.color or "text"
        if cell._colorKey ~= colorKey then
            self:SetTextColor(cell.label, colorKey)
            cell._colorKey = colorKey
        end
    end

    local function ResolveAggregate(column)
        if type(column.aggregate) == "function" then
            return "custom"
        end
        if column.aggregate == false or column.aggregate == "none" then
            return nil
        end
        if type(column.aggregate) == "string" and column.aggregate ~= "auto" then
            return column.aggregate
        end
        local dataType = column.dataType or column.aggregateHint or column.aggregateType
        if type(dataType) == "string" then
            local mapped = AGGREGATE_AUTO[string.lower(dataType)]
            if mapped then
                return mapped
            end
        end
        if column.aggregate == "auto" then
            if column.key == "name" or column.key == "character" then
                return "count"
            end
            if column.key == "ilvl" or column.key == "itemLevel" then
                return "avg"
            end
        end
        return nil
    end

    local function AggregateValue(column, entry)
        if type(column.aggregateValue) == "function" then
            local ok, value = pcall(column.aggregateValue, entry, column)
            if ok then
                return value
            end
            return nil
        end
        return entry and entry[column.key] or nil
    end

    local function ComputeAggregate(column, rows)
        local mode = ResolveAggregate(column)
        if not mode then
            return nil
        end
        local meta = {
            mode = mode,
            count = 0,
            value = nil,
            rows = rows,
            column = column,
        }
        if mode == "custom" then
            local ok, value, count = pcall(column.aggregate, rows, column, tableObject)
            if not ok or value == nil then
                return nil
            end
            meta.value = value
            meta.count = tonumber(count) or #rows
            return meta
        end
        if mode == "count" then
            if type(column.aggregateValue) == "function" then
                local count = 0
                for _, entry in ipairs(rows) do
                    local value = AggregateValue(column, entry)
                    if value ~= nil and value ~= false then
                        count = count + 1
                    end
                end
                meta.count = count
                meta.value = count
            else
                meta.count = #rows
                meta.value = #rows
            end
            return meta
        end
        local count, sum = 0, 0
        local minValue, maxValue
        for _, entry in ipairs(rows) do
            local value = tonumber(AggregateValue(column, entry))
            if value ~= nil then
                count = count + 1
                sum = sum + value
                if minValue == nil or value < minValue then
                    minValue = value
                end
                if maxValue == nil or value > maxValue then
                    maxValue = value
                end
            end
        end
        meta.count = count
        meta.sum = sum
        meta.min = minValue
        meta.max = maxValue
        if count == 0 then
            return meta
        end
        if mode == "sum" then
            meta.value = sum
        elseif mode == "avg" then
            meta.value = sum / count
        elseif mode == "max" then
            meta.value = maxValue
        elseif mode == "min" then
            meta.value = minValue
        else
            return nil
        end
        return meta
    end

    local AGGREGATE_LABELS = {
        count = ns.T("Count", "计数"),
        sum = ns.T("Sum", "求和"),
        avg = ns.T("Average", "平均值"),
        max = ns.T("Max", "最大值"),
        min = ns.T("Min", "最小值"),
        custom = ns.T("Calculation", "计算"),
    }

    local function FormatAggregate(column, meta)
        if not meta or meta.value == nil then
            return column.emptyAggregateText or "·", true
        end
        local text
        if type(column.aggregateFormat) == "function" then
            local ok, formatted = pcall(column.aggregateFormat, meta.value, meta, self)
            if ok and formatted ~= nil then
                text = tostring(formatted)
            end
        end
        if text == nil and meta.mode == "count" and column.aggregateValue == nil then
            text = string.format(ns.T("%d items", "共 %d 项"),
                math.floor(tonumber(meta.value) or 0))
        end
        if text == nil then
            text = DefaultNumberText(meta.value)
        end
        return text, false
    end

    local function BuildAggregateTooltip(column, meta, text, empty)
        if type(column.aggregateTooltip) == "function" then
            local ok, spec = pcall(column.aggregateTooltip, meta, text, empty, tableObject)
            if ok and spec ~= nil then
                return spec
            end
        end
        local mode = meta and meta.mode or nil
        local modeLabel = AGGREGATE_LABELS[mode or "custom"] or AGGREGATE_LABELS.custom
        local subject = column.aggregateTitle or column.title or column.label or column.key or ""
        local fields = {
            {
                label = ns.T("Result", "结果"),
                value = empty and (column.emptyAggregateText or "·") or tostring(text or "·"),
            },
        }
        if meta and meta.count then
            fields[#fields + 1] = {
                label = ns.T("Samples", "样本"),
                value = tostring(meta.count),
            }
        end
        return {
            title = string.format("%s：%s", modeLabel, subject),
            description = column.aggregateDescription or ns.T(
                "Calculated automatically from the current filtered rows.",
                "根据当前筛选后的行自动计算。"),
            fields = fields,
            width = 270,
        }
    end

    local toolbar, searchInput, filterButton, refreshButton, configButton
    local filterPopup, filterScroll, filterContent
    local configPopup, configScroll, configContent
    local popupBlocker
    local filterControls = {}
    local configControls = {}
    local TOOLBAR_GAP = 6
    local FILTER_MASTER_WIDTH = 96
    local FILTER_MASTER_LABEL_WIDTH = 70

    local function AttachDropdownIndicator(ui, button)
        if not button then
            return nil
        end
        local arrow = ui:CreateIcon(button, {
            icon = SORT_DOWN_ICON,
            size = 6,
            crop = false,
            point = "RIGHT",
            relativePoint = "RIGHT",
            x = -8,
            y = -1,
        })
        if arrow and arrow.SetSize then
            pcall(arrow.SetSize, arrow, 6, 5)
        end
        if arrow and arrow.texture then
            ui:SetTextureColor(arrow.texture, "muted")
        end
        button.dropdownIndicator = arrow
        local baseLayout = button._Layout
        if type(baseLayout) == "function" then
            button._Layout = function(btn)
                baseLayout(btn)
                if btn.label then
                    btn.label:ClearAllPoints()
                    btn.label:SetPoint("LEFT", btn, "LEFT", 8, 0)
                    btn.label:SetPoint("RIGHT", btn, "RIGHT", -18, 0)
                    btn.label:SetJustifyH("CENTER")
                end
            end
            button:_Layout()
        end
        return arrow
    end

    local function CloseColumnConfig()
        if configPopup then
            configPopup:Hide()
        end
        if configButton and configButton.SetSelected then
            pcall(configButton.SetSelected, configButton, false)
        end
        if not (filterPopup and filterPopup:IsShown()) then
            if popupBlocker then
                popupBlocker:Hide()
            end
            if self.ClearActivePopup then
                self:ClearActivePopup(tableObject)
            end
        end
    end
    tableObject.CloseColumnConfig = CloseColumnConfig

    local function CloseFilterPopup()
        if filterPopup then
            filterPopup:Hide()
        end
        if filterButton and filterButton.SetSelected then
            pcall(filterButton.SetSelected, filterButton, false)
        end
        if not (configPopup and configPopup:IsShown()) then
            if popupBlocker then
                popupBlocker:Hide()
            end
            if self.ClearActivePopup then
                self:ClearActivePopup(tableObject)
            end
        end
    end

    local function ClosePopups()
        if filterPopup then
            filterPopup:Hide()
        end
        if configPopup then
            configPopup:Hide()
        end
        if popupBlocker then
            popupBlocker:Hide()
        end
        if filterButton and filterButton.SetSelected then
            pcall(filterButton.SetSelected, filterButton, false)
        end
        if configButton and configButton.SetSelected then
            pcall(configButton.SetSelected, configButton, false)
        end
        if self.ClearActivePopup then
            self:ClearActivePopup(tableObject)
        end
    end
    tableObject.Close = ClosePopups
    tableObject.ClosePopups = ClosePopups

    local function EnsureBlocker()
        if popupBlocker then
            return popupBlocker
        end
        local blocker = CreateFrame("Button", nil, UIParent)
        blocker:SetAllPoints(UIParent)
        if blocker.SetFrameStrata then
            blocker:SetFrameStrata("FULLSCREEN")
        end
        if blocker.EnableMouse then
            blocker:EnableMouse(true)
        end
        if blocker.RegisterForClicks then
            blocker:RegisterForClicks("LeftButtonUp")
        end
        blocker:SetScript("OnClick", function()
            ClosePopups()
        end)
        blocker:Hide()
        popupBlocker = blocker
        return blocker
    end

    local function CreatePopupPanel(anchorButton, popupWidth, popupHeight)
        EnsureBlocker()
        local panel = self:CreatePanel(UIParent, {
            variant = "panel",
            width = popupWidth,
            height = popupHeight,
            point = "TOPRIGHT",
            relativeTo = anchorButton,
            relativePoint = "BOTTOMRIGHT",
            x = 0,
            y = -4,
        })
        if panel.SetFrameStrata then
            panel:SetFrameStrata("FULLSCREEN_DIALOG")
        end
        if panel.EnableMouse then
            panel:EnableMouse(true)
        end
        local scroll, content = self:CreateScrollFrame(panel, {
            width = popupWidth - 24,
            height = math.max(24, popupHeight - 12),
            rightInset = 18,
        })
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -6)
        scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -18, 6)
        panel:Hide()
        return panel, scroll, content
    end

    local function EnsureFilterPopup()
        if filterPopup then
            return
        end
        filterPopup, filterScroll, filterContent = CreatePopupPanel(filterButton, 264, 120)
        tableObject.filterPopup = filterPopup
    end

    local function EnsureConfigPopup()
        if configPopup then
            return
        end
        configPopup, configScroll, configContent = CreatePopupPanel(configButton, 244, 120)
        tableObject.columnsPopup = configPopup
    end

    local function ResolveFilterGroups()
        local source = opts.filters
        if type(source) == "function" then
            local ok, groups = pcall(source, tableObject)
            if ok and type(groups) == "table" then
                return groups
            end
            return {}
        end
        return type(source) == "table" and source or {}
    end

    local function ResolveGroupOptions(group)
        local options = type(group.options) == "function"
            and group.options(tableObject) or group.options or {}
        return type(options) == "table" and options or {}
    end

    local function NormalizeSelectedSet(value)
        local set = {}
        if type(value) == "table" then
            for key, item in pairs(value) do
                if type(key) == "number" then
                    if item ~= nil and item ~= false then
                        set[tostring(item)] = true
                    end
                elseif item then
                    set[tostring(key)] = true
                end
            end
        end
        return set
    end

    local function ResolveGroupSelected(group)
        if type(group.getSelected) == "function" then
            local ok, value = pcall(group.getSelected, tableObject)
            if ok then
                return NormalizeSelectedSet(value)
            end
        end
        if type(group.getValue) == "function" then
            local ok, value = pcall(group.getValue, tableObject)
            if ok and type(value) == "table" then
                return NormalizeSelectedSet(value)
            end
        end
        return {}
    end

    local function RebuildFilterPopup()
        if not filterPopup then
            return
        end
        for _, entry in pairs(filterControls) do
            entry.control:Hide()
            if entry.control.label then
                entry.control.label:Hide()
            end
        end
        local groups = ResolveFilterGroups()
        local contentWidth = 240
        local y = -4
        local activeMaster = {}
        for _, group in ipairs(groups) do
            local key = tostring(group.key or "")
            local usesMaster = group.multiple == true
            local titleWidth = contentWidth - 8
            if usesMaster then
                titleWidth = contentWidth - FILTER_MASTER_WIDTH - 16
            end
            local titleKey = "title:" .. key
            local titleEntry = filterControls[titleKey]
            if not titleEntry then
                local label = self:CreateLabel(filterContent, {
                    kind = "columnHeader",
                    text = "",
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = 4,
                    y = 0,
                    width = titleWidth,
                    wrap = false,
                    color = "accent",
                })
                titleEntry = { control = label }
                filterControls[titleKey] = titleEntry
            end
            titleEntry.control:ClearAllPoints()
            titleEntry.control:SetPoint("TOPLEFT", filterContent, "TOPLEFT", 4, y)
            if titleEntry.control.SetWidth then
                titleEntry.control:SetWidth(titleWidth)
            end
            titleEntry.control:SetText(tostring(group.title or group.key or ""))
            titleEntry.control:Show()

            local options = ResolveGroupOptions(group)
            local currentValue
            if type(group.getValue) == "function" then
                local ok, value = pcall(group.getValue, tableObject)
                if ok then
                    currentValue = value
                end
            end
            if currentValue == nil then
                currentValue = group.value
            end
            local selectedSet = usesMaster and ResolveGroupSelected(group) or {}

            if usesMaster then
                local allSelected = #options > 0
                for _, option in ipairs(options) do
                    local value = tostring(option.value or "")
                    if not selectedSet[value] then
                        allSelected = false
                        break
                    end
                end
                local masterKey = "master:" .. key
                local masterEntry = filterControls[masterKey]
                if not masterEntry then
                    local checkbox = self:CreateCheckbox(filterContent, {
                        x = 0,
                        y = 0,
                        checked = false,
                        text = "",
                        labelWidth = FILTER_MASTER_LABEL_WIDTH,
                        onChange = function(checked)
                            local entry = filterControls[masterKey]
                            local currentGroup = entry and entry.group
                            if not currentGroup then
                                return
                            end
                            local groupOptions = ResolveGroupOptions(currentGroup)
                            local newSet = {}
                            if checked then
                                for _, option in ipairs(groupOptions) do
                                    local value = tostring(option.value or "")
                                    if value ~= "" then
                                        newSet[value] = true
                                    end
                                end
                            end
                            if type(currentGroup.onChange) == "function" then
                                pcall(currentGroup.onChange, newSet, nil, checked, tableObject)
                            end
                            RebuildFilterPopup()
                        end,
                    })
                    masterEntry = { control = checkbox, label = checkbox.label }
                    filterControls[masterKey] = masterEntry
                end
                masterEntry.group = group
                masterEntry.control:ClearAllPoints()
                masterEntry.control:SetPoint("TOPLEFT", filterContent, "TOPLEFT",
                    contentWidth - FILTER_MASTER_WIDTH - 8, y)
                if masterEntry.control.label then
                    masterEntry.control.label:SetText(allSelected
                        and ns.T("Clear all", "取消全选") or ns.T("Select all", "全选"))
                    if masterEntry.control.label.SetWidth then
                        masterEntry.control.label:SetWidth(FILTER_MASTER_LABEL_WIDTH)
                    end
                end
                if masterEntry.control.SetChecked then
                    pcall(masterEntry.control.SetChecked, masterEntry.control, allSelected)
                end
                masterEntry.control:Show()
                if masterEntry.control.label then
                    masterEntry.control.label:Show()
                end
                activeMaster[masterKey] = true
            end
            y = y - 22

            for _, option in ipairs(options) do
                local value = tostring(option.value or "")
                local optionKey = "option:" .. key .. ":" .. value
                local entry = filterControls[optionKey]
                if not entry then
                    local checkbox = self:CreateCheckbox(filterContent, {
                        x = 6,
                        y = 0,
                        checked = false,
                        text = "",
                        labelWidth = contentWidth - 36,
                        onChange = function(checked)
                            local currentGroup = entry.group
                            local currentOption = entry.option
                            if not currentGroup or not currentOption then
                                return
                            end
                            local optionValue = tostring(currentOption.value or "")
                            if currentGroup.multiple then
                                local selected = ResolveGroupSelected(currentGroup)
                                local newSet = {}
                                for selectedValue, enabled in pairs(selected) do
                                    if enabled then
                                        newSet[selectedValue] = true
                                    end
                                end
                                if checked then
                                    newSet[optionValue] = true
                                else
                                    newSet[optionValue] = nil
                                end
                                if type(currentGroup.onChange) == "function" then
                                    pcall(currentGroup.onChange, newSet, optionValue,
                                        checked, tableObject)
                                end
                            else
                                local newValue = checked and currentOption.value or ""
                                if type(currentGroup.onSelect) == "function" then
                                    pcall(currentGroup.onSelect, newValue, currentOption, tableObject)
                                end
                            end
                            RebuildFilterPopup()
                        end,
                    })
                    entry = { control = checkbox, label = checkbox.label }
                    filterControls[optionKey] = entry
                end
                entry.group = group
                entry.option = option
                entry.control:ClearAllPoints()
                entry.control:SetPoint("TOPLEFT", filterContent, "TOPLEFT", 6, y)
                if entry.control.label then
                    entry.control.label:SetText(tostring(option.text or value))
                    if entry.control.label.SetWidth then
                        entry.control.label:SetWidth(contentWidth - 36)
                    end
                end
                local selected
                if group.multiple then
                    selected = selectedSet[value] == true
                elseif group.mode == "toggle" then
                    selected = value ~= "" and tostring(currentValue or "") == value
                else
                    selected = tostring(currentValue or "") == value
                end
                if entry.control.SetChecked then
                    pcall(entry.control.SetChecked, entry.control, selected and true or false)
                end
                entry.control:Show()
                if entry.control.label then
                    entry.control.label:Show()
                end
                y = y - 22
            end
            y = y - 6
        end
        for controlKey, entry in pairs(filterControls) do
            if type(controlKey) == "string" and controlKey:match("^master:")
                and not activeMaster[controlKey] then
                entry.control:Hide()
                if entry.control.label then
                    entry.control.label:Hide()
                end
            end
        end
        local contentHeight = math.max(24, -y + 4)
        filterContent:SetSize(contentWidth, contentHeight)
        local viewport = math.min(contentHeight, 340)
        filterPopup:SetHeight(viewport + 12)
        if filterScroll and filterScroll.UpdateScrollBar then
            pcall(filterScroll.UpdateScrollBar, filterScroll, true)
        end
        tableObject.filterGroups = groups
        tableObject.filterControls = filterControls
    end

    local function RebuildColumnConfig()
        if not configPopup then
            return
        end
        for _, entry in pairs(configControls) do
            entry.checkbox:Hide()
            if entry.checkbox.label then
                entry.checkbox.label:Hide()
            end
        end
        local contentWidth = 220
        local y = -4
        local configurable = {}
        for _, column in ipairs(tableObject.columns) do
            if column.key and column.key ~= "" and column.configurable ~= false
                and not column.required then
                configurable[#configurable + 1] = column
            end
        end
        local titleEntry = configControls["__title"]
        if not titleEntry then
            local label = self:CreateLabel(configContent, {
                kind = "columnHeader",
                text = ns.T("Visible columns", "显示列"),
                point = "TOPLEFT",
                relativePoint = "TOPLEFT",
                x = 4,
                y = 0,
                width = contentWidth - 8,
                wrap = false,
                color = "accent",
            })
            titleEntry = { checkbox = label, label = label, isLabel = true }
            configControls["__title"] = titleEntry
        end
        titleEntry.checkbox:ClearAllPoints()
        titleEntry.checkbox:SetPoint("TOPLEFT", configContent, "TOPLEFT", 4, y)
        titleEntry.checkbox:Show()
        y = y - 22
        for _, column in ipairs(configurable) do
            local key = column.key
            local entry = configControls[key]
            if not entry then
                local checkbox = self:CreateCheckbox(configContent, {
                    x = 6,
                    y = 0,
                    checked = true,
                    text = "",
                    labelWidth = contentWidth - 36,
                    onChange = function(checked)
                        tableObject:SetColumnVisible(key, checked)
                    end,
                })
                entry = { checkbox = checkbox, label = checkbox.label, key = key }
                configControls[key] = entry
            end
            entry.checkbox:ClearAllPoints()
            entry.checkbox:SetPoint("TOPLEFT", configContent, "TOPLEFT", 6, y)
            if entry.checkbox.label then
                entry.checkbox.label:SetText(column.configLabel
                    or column.label or column.title or key)
                if entry.checkbox.label.SetWidth then
                    entry.checkbox.label:SetWidth(contentWidth - 36)
                end
            end
            if entry.checkbox.SetChecked then
                pcall(entry.checkbox.SetChecked, entry.checkbox,
                    tableObject:IsColumnVisible(key))
            end
            entry.checkbox:Show()
            if entry.checkbox.label then
                entry.checkbox.label:Show()
            end
            y = y - 22
        end
        local contentHeight = math.max(24, -y + 4)
        configContent:SetSize(contentWidth, contentHeight)
        local viewport = math.min(contentHeight, 340)
        configPopup:SetHeight(viewport + 12)
        if configScroll and configScroll.UpdateScrollBar then
            pcall(configScroll.UpdateScrollBar, configScroll, true)
        end
        tableObject.configurableColumns = configurable
        tableObject.configControls = configControls
    end

    local function SetConfigButtonVisible(visible)
        if not configButton then
            return
        end
        if visible then
            configButton:Show()
        else
            configButton:Hide()
            CloseColumnConfig()
        end
    end

    local function EnsureToolbar()
        if toolbar then
            return
        end
        local searchSpec = opts.search
        local hasSearch = searchSpec ~= nil and searchSpec ~= false
        local hasFilters = opts.filters ~= nil
        local hasRefresh = type(opts.onRefresh) == "function"
        local hasColumns = allowColumnConfig
        local searchWidth = (type(searchSpec) == "table" and tonumber(searchSpec.width)) or 190
        local filterWidth = 76
        local refreshWidth = 70
        local columnsWidth = 82
        local totalWidth = 0
        local count = 0
        if hasSearch then totalWidth = totalWidth + searchWidth; count = count + 1 end
        if hasFilters then totalWidth = totalWidth + filterWidth; count = count + 1 end
        if hasRefresh then totalWidth = totalWidth + refreshWidth; count = count + 1 end
        if hasColumns then totalWidth = totalWidth + columnsWidth; count = count + 1 end
        if count > 1 then
            totalWidth = totalWidth + (count - 1) * TOOLBAR_GAP
        end
        totalWidth = math.max(24, totalWidth)
        toolbar = self:CreatePanel(parent, {
            variant = "transparent",
            width = totalWidth,
            height = 24,
            point = "TOPRIGHT",
            relativePoint = "TOPRIGHT",
            x = 0,
            y = tonumber(opts.toolbarY) or 0,
        })
        tableObject.toolbar = toolbar
        local cursor = 0
        if hasSearch then
            local placeholder = type(searchSpec) == "table" and searchSpec.placeholder
                or ns.T("Search", "搜索")
            local value = type(searchSpec) == "table" and searchSpec.value or nil
            local onChange = type(searchSpec) == "table" and searchSpec.onChange or nil
            searchInput = self:CreateInput(toolbar, {
                width = searchWidth,
                height = 24,
                x = cursor,
                y = 0,
                placeholder = placeholder,
                value = value,
                onChange = function(text)
                    if type(onChange) == "function" then
                        onChange(text, tableObject)
                    end
                end,
            })
            tableObject.searchInput = searchInput
            cursor = cursor + searchWidth + TOOLBAR_GAP
        end
        if hasFilters then
            filterButton = self:CreateButton(toolbar, {
                text = ns.T("Filters", "筛选"),
                width = filterWidth,
                height = 24,
                x = cursor,
                y = 0,
                onClick = function()
                    if filterPopup and filterPopup:IsShown() then
                        CloseFilterPopup()
                        return
                    end
                    CloseColumnConfig()
                    EnsureFilterPopup()
                    RebuildFilterPopup()
                    EnsureBlocker():Show()
                    filterPopup:Show()
                    if filterButton.SetSelected then
                        pcall(filterButton.SetSelected, filterButton, true)
                    end
                    if self.SetActivePopup then
                        self:SetActivePopup(tableObject)
                    end
                end,
            })
            self:AttachTooltip(filterButton, function()
                return {
                    title = ns.T("Filters", "筛选"),
                    description = ns.T("Open compact filter options.", "打开紧凑筛选选项。"),
                    width = 220,
                }
            end)
            tableObject.filterButton = filterButton
            AttachDropdownIndicator(self, filterButton)
            cursor = cursor + filterWidth + TOOLBAR_GAP
        end
        if hasRefresh then
            refreshButton = self:CreateButton(toolbar, {
                text = opts.refreshLabel or ns.T("Refresh", "刷新"),
                width = refreshWidth,
                height = 24,
                x = cursor,
                y = 0,
                onClick = function()
                    if type(opts.onRefresh) == "function" then
                        pcall(opts.onRefresh, tableObject)
                    else
                        tableObject:Refresh()
                    end
                end,
            })
            tableObject.refreshButton = refreshButton
            cursor = cursor + refreshWidth + TOOLBAR_GAP
        end
        if hasColumns then
            configButton = self:CreateButton(toolbar, {
                text = ns.T("Columns", "列配置"),
                width = columnsWidth,
                height = 24,
                x = cursor,
                y = 0,
                onClick = function()
                    if configPopup and configPopup:IsShown() then
                        CloseColumnConfig()
                        return
                    end
                    CloseFilterPopup()
                    EnsureConfigPopup()
                    RebuildColumnConfig()
                    EnsureBlocker():Show()
                    configPopup:Show()
                    if configButton.SetSelected then
                        pcall(configButton.SetSelected, configButton, true)
                    end
                    if self.SetActivePopup then
                        self:SetActivePopup(tableObject)
                    end
                end,
            })
            self:AttachTooltip(configButton, function()
                return {
                    title = ns.T("Configure columns", "列配置"),
                    description = ns.T("Show or hide columns in this table.",
                        "选择在本表格中显示或隐藏哪些列。"),
                    width = 230,
                }
            end)
            tableObject.columnsButton = configButton
            AttachDropdownIndicator(self, configButton)
            cursor = cursor + columnsWidth + TOOLBAR_GAP
        end
    end

    local function ConfigureHeaderSlot(slotIndex, column, x)
        local slots = headerSlots
        local slot = slots[slotIndex]
        if not slot then
            local button = self:CreateButton(headerContent, {
                variant = "link",
                width = 80,
                height = headerHeight,
                point = "LEFT",
                relativePoint = "LEFT",
                x = x,
                y = 0,
                text = "",
                onClick = function()
                    local current = slot.column
                    if current and type(current.onClick) == "function" then
                        pcall(current.onClick, current)
                    end
                end,
            })
            if button.label and button.label.Hide then
                button.label:Hide()
            end
            local label = self:CreateLabel(button, {
                kind = "columnHeader",
                text = "",
                point = "LEFT",
                relativePoint = "LEFT",
                x = 0,
                y = 0,
                width = 40,
                wrap = false,
                color = "muted",
            })
            slot = { holder = button, label = label, column = column }
            self:AttachTooltip(button, function()
                local current = slot.column
                if not current or not current.tooltip then
                    return nil
                end
                if type(current.tooltip) == "function" then
                    local ok, spec = pcall(current.tooltip, current)
                    return ok and spec or nil
                end
                return current.tooltip
            end)
            slots[slotIndex] = slot
        end
        local colWidth = column._gridWidth or tonumber(column.width) or 80
        local colPadding = column._gridPadding or tonumber(column.padding) or 4
        local colAlign = column._gridAlign or column.align or defaultAlign
        local sortable = column.sortable == true
        local title = tostring(column.title or column.label or column.key or slotIndex)
        local hasHeaderIcon = column.icon ~= nil
        local gridIconSize = column._gridIconSize or 16
        local labelX = tonumber(column.headerIndent) or colPadding
        local rightPadding = colPadding
        local contentWidth = math.max(8, colWidth - labelX - rightPadding)
        local labelWidth = contentWidth
        local arrowX
        if sortable and not hasHeaderIcon then
            local measured = MeasureTextWidth(title, "columnHeader")
            if colAlign == "right" then
                labelWidth = math.max(8, contentWidth - 9)
                arrowX = colWidth - colPadding - 7
            elseif colAlign == "left" then
                labelWidth = math.max(8, math.min(contentWidth - 9, measured))
                arrowX = labelX + labelWidth + 2
                arrowX = math.max(labelX, math.min(arrowX, colWidth - colPadding - 7))
            else
                labelWidth = math.max(8, contentWidth - 9)
                arrowX = colWidth - colPadding - 7
            end
        end
        slot.column = column
        slot.holder:ClearAllPoints()
        slot.holder:SetPoint("LEFT", headerContent, "LEFT", x, 0)
        slot.holder:SetWidth(colWidth)
        slot.holder:SetHeight(headerHeight)
        slot.holder:Show()
        slot.label:ClearAllPoints()
        slot.label:SetPoint("LEFT", slot.holder, "LEFT", labelX, 0)
        slot.label:SetWidth(labelWidth)
        slot.label:SetJustifyH(colAlign == "right" and "RIGHT"
            or (colAlign == "left" and "LEFT" or "CENTER"))
        slot.label:SetText(title)
        self:StyleText(slot.label, "columnHeader")
        self:SetTextColor(slot.label, column.headerColor or "value")
        if hasHeaderIcon then
            if not slot.headerIcon then
                slot.headerIcon = self:CreateIcon(slot.holder, {
                    size = gridIconSize,
                    point = "CENTER",
                    relativePoint = "CENTER",
                    x = 0,
                    y = 0,
                    icon = nil,
                })
            end
            if slot.headerIcon.SetSize then
                slot.headerIcon:SetSize(gridIconSize, gridIconSize)
            end
            local applied = slot.headerIcon:SetIcon(column.icon)
            if applied then
                slot.headerIcon:ClearAllPoints()
                slot.headerIcon:SetPoint("CENTER", slot.holder, "CENTER", 0, 0)
                slot.headerIcon:Show()
                slot.label:Hide()
            else
                slot.headerIcon:Hide()
                slot.label:Show()
            end
        else
            if slot.headerIcon then
                slot.headerIcon:Hide()
            end
            slot.label:Show()
        end
        if sortable and hasHeaderIcon then
            if slot.arrowHolder then
                slot.arrowHolder:Hide()
            end
            if not slot.iconSortIcon then
                slot.iconSortIcon = self:CreateIcon(slot.holder, {
                    size = 6,
                    point = "TOPRIGHT",
                    relativePoint = "TOPRIGHT",
                    x = -1,
                    y = -2,
                    icon = SORT_UP_ICON,
                    crop = false,
                })
                if slot.iconSortIcon.SetSize then
                    pcall(slot.iconSortIcon.SetSize, slot.iconSortIcon, 6, 5)
                end
            end
            local dir = column.sortDir
            if dir == "asc" or dir == "desc" then
                slot.iconSortIcon:SetIcon(dir == "asc" and SORT_UP_ICON or SORT_DOWN_ICON)
                self:SetTextureColor(slot.iconSortIcon.texture, "accent")
                slot.iconSortIcon:Show()
            else
                slot.iconSortIcon:Hide()
            end
            column._gridSortIcon = slot.iconSortIcon
        elseif sortable then
            if slot.iconSortIcon then
                slot.iconSortIcon:Hide()
            end
            if not slot.arrowHolder then
                local arrowHolder = self:CreatePanel(slot.holder, {
                    variant = "transparent",
                    width = 7,
                    height = 12,
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 0,
                    y = 0,
                })
                local upIcon = self:CreateIcon(arrowHolder, {
                    size = 7,
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = 0,
                    y = 0,
                    icon = SORT_UP_ICON,
                    crop = false,
                })
                local downIcon = self:CreateIcon(arrowHolder, {
                    size = 7,
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = 0,
                    y = -7,
                    icon = SORT_DOWN_ICON,
                    crop = false,
                })
                if upIcon.SetSize then
                    pcall(upIcon.SetSize, upIcon, 7, 5)
                end
                if downIcon.SetSize then
                    pcall(downIcon.SetSize, downIcon, 7, 5)
                end
                slot.arrowHolder = arrowHolder
                slot.upIcon = upIcon
                slot.downIcon = downIcon
            end
            slot.arrowHolder:ClearAllPoints()
            slot.arrowHolder:SetPoint("LEFT", slot.holder, "LEFT",
                math.floor((arrowX or 0) + 0.5), 0)
            slot.arrowHolder:Show()
            slot.upIcon:Show()
            slot.downIcon:Show()
            local dir = column.sortDir
            local upKey = dir == "asc" and "accent" or "muted"
            local downKey = dir == "desc" and "accent" or "muted"
            self:SetTextureColor(slot.upIcon.texture, upKey)
            self:SetTextureColor(slot.downIcon.texture, downKey)
            column._gridArrowHolder = slot.arrowHolder
            column._gridUpIcon = slot.upIcon
            column._gridDownIcon = slot.downIcon
        else
            if slot.arrowHolder then
                slot.arrowHolder:Hide()
            end
            if slot.iconSortIcon then
                slot.iconSortIcon:Hide()
            end
        end
        column._gridHolder = slot.holder
        column._gridLabel = slot.label
        column._gridHeaderIcon = slot.headerIcon
        header.columnLabels = header.columnLabels or {}
        header.columnLabels[slotIndex] = slot.label
    end

    local function ConfigureFooterSlot(slotIndex, column, x, meta)
        local slot = footerSlots[slotIndex]
        if not slot then
            local holder = self:CreatePanel(footerContent, {
                variant = "transparent",
                width = 80,
                height = footerHeight,
                point = "LEFT",
                relativePoint = "LEFT",
                x = x,
                y = 0,
            })
            if holder.EnableMouse then
                holder:EnableMouse(true)
            end
            local label = self:CreateLabel(holder, {
                kind = "bodyStrong",
                text = "",
                point = "LEFT",
                relativePoint = "LEFT",
                x = 0,
                y = 0,
                width = 40,
                wrap = false,
            })
            slot = { holder = holder, label = label, column = column, meta = meta }
            self:AttachTooltip(holder, function()
                return slot.tooltip
            end)
            footerSlots[slotIndex] = slot
        end
        local colWidth = column._gridWidth or tonumber(column.width) or 80
        local colPadding = column._gridPadding or tonumber(column.padding) or 4
        local colAlign = column._gridAlign or column.align or defaultAlign
        local labelX = colPadding
        local labelWidth = math.max(8, colWidth - colPadding * 2)
        if colAlign == "left" and column.headerIndent then
            labelX = column.headerIndent
            labelWidth = math.max(8, colWidth - labelX - colPadding)
        elseif colAlign == "right" and column.sortable and column.icon == nil then
            labelWidth = math.max(8, labelWidth - 9)
        end
        slot.column = column
        slot.holder:ClearAllPoints()
        slot.holder:SetPoint("LEFT", footerContent, "LEFT", x, 0)
        slot.holder:SetWidth(colWidth)
        slot.holder:SetHeight(footerHeight)
        slot.holder:Show()
        slot.label:ClearAllPoints()
        slot.label:SetPoint("LEFT", slot.holder, "LEFT", labelX, 0)
        slot.label:SetWidth(labelWidth)
        slot.label:SetJustifyH(colAlign == "right" and "RIGHT"
            or (colAlign == "left" and "LEFT" or "CENTER"))
        local text, empty = FormatAggregate(column, meta)
        slot.text = text
        slot.empty = empty
        slot.meta = meta
        slot.tooltip = BuildAggregateTooltip(column, meta, text, empty)
        slot.label:SetText(text)
        self:StyleText(slot.label, "bodyStrong")
        self:SetTextColor(slot.label,
            empty and "muted" or (column.footerColor or column.color or "value"))
        slot.label:Show()
    end

    local function UpdateFooter(visible)
        tableObject.footerCells = {}
        for index = 1, #visible do
            local column = visible[index]
            local meta = ComputeAggregate(column, tableObject.footerRows or {})
            if meta then
                ConfigureFooterSlot(index, column, column._gridX or 0, meta)
                local slot = footerSlots[index]
                tableObject.footerCells[column.key] = {
                    holder = slot.holder,
                    label = slot.label,
                    text = slot.text,
                    tooltip = slot.tooltip,
                    meta = slot.meta,
                    empty = slot.empty,
                    column = column,
                }
            else
                local slot = footerSlots[index]
                if slot then
                    slot.holder:Hide()
                end
            end
        end
        for index = #visible + 1, #footerSlots do
            local slot = footerSlots[index]
            if slot then
                slot.holder:Hide()
            end
        end
    end

    local function ApplyLayout()
        local columns = tableObject.columns or {}
        local visible = {}
        local x = 0
        local hasConfigurable = false
        for _, column in ipairs(columns) do
            if column.key and column.key ~= "" and column.configurable ~= false
                and not column.required then
                hasConfigurable = true
            end
            local hidden = tableObject.hiddenColumns[column.key] == true
            if hidden and column.required then
                tableObject.hiddenColumns[column.key] = nil
                hidden = false
            end
            if not hidden then
                local colWidth = tonumber(column.width) or 80
                local minWidth = tonumber(column.minWidth)
                local maxWidth = tonumber(column.maxWidth)
                if minWidth and colWidth < minWidth then
                    colWidth = minWidth
                end
                if maxWidth and colWidth > maxWidth then
                    colWidth = maxWidth
                end
                local colPadding = tonumber(column.padding) or 4
                local colAlign = column.align or defaultAlign
                column._gridX = x
                column._gridWidth = colWidth
                column._gridPadding = colPadding
                column._gridAlign = colAlign
                column._gridIconSize = tonumber(column.iconSize) or 16
                visible[#visible + 1] = column
                ConfigureHeaderSlot(#visible, column, x)
                x = x + colWidth
            end
        end
        for index = #visible + 1, #headerSlots do
            local slot = headerSlots[index]
            if slot then
                slot.holder:Hide()
            end
            if header.columnLabels then
                header.columnLabels[index] = nil
            end
        end
        tableObject.visibleColumns = visible
        EnsureToolbar()
        SetConfigButtonVisible(hasConfigurable)
        UpdateFooter(visible)

        local overflow = x > rowWidth + 0.5
        local contentWidth = math.max(rowWidth, x)
        tableObject.contentWidth = contentWidth
        tableObject.viewportWidth = rowWidth
        tableObject.hasHorizontalOverflow = overflow
        headerContent:SetSize(contentWidth, headerHeight)
        footerContent:SetSize(contentWidth, footerHeight)
        listHolder:ClearAllPoints()
        listHolder:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, topOffset - headerHeight - 2)
        local bottomY = bottomOffset + footerHeight + 2
        if overflow then
            bottomY = bottomOffset + footerHeight + 12
        end
        listHolder:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, bottomY)
        if overflow then
            horizontalScrollBar:Show()
        else
            horizontalScrollBar:Hide()
            tableObject.horizontalOffset = 0
        end
        if list.rowWidth ~= contentWidth then
            list.rowWidth = contentWidth
            for _, row in ipairs(list.rows or {}) do
                row:SetWidth(contentWidth)
            end
        end
        SyncHorizontalScroll(tableObject.horizontalOffset)
        list:SetData(tableObject.rows or {})
    end

    local function EntryKey(entry, index)
        if type(entry) == "table" then
            return entry.key or entry.name or index
        end
        return index
    end

    BindRow = function(row, entry, index)
        if not opts.getRowKind then
            opts.getRowKind = function() return "data" end
        end
        local kind = opts.getRowKind(entry, index) or "data"
        row._dtEntry = entry
        row._dtIndex = index
        local cells = row._dtCells or {}
        row._dtCells = cells

        if kind == "group" then
            for _, cell in pairs(cells) do
                HideCell(cell)
            end
            local group = EnsureGroupWidgets(row)
            local spec = opts.groupHeader and opts.groupHeader(entry, index, tableObject) or {}
            local visible = tableObject.visibleColumns or {}
            local aggregateRows = spec.rows
            if type(aggregateRows) ~= "table" then
                aggregateRows = type(entry) == "table" and type(entry.members) == "table"
                    and entry.members or nil
            end
            local aggregateCount = spec.count
            if aggregateCount == nil then
                if type(aggregateRows) == "table" then
                    aggregateCount = #aggregateRows
                elseif type(entry) == "table" and entry.count ~= nil then
                    aggregateCount = tonumber(entry.count)
                end
            end
            group.cells = {}
            local label = tostring(spec.label or "")
            if spec.showCount ~= false and aggregateCount and aggregateCount > 0 then
                label = string.format(ns.T("%s (%d items)", "%s（共 %d 项）"),
                    label, math.floor(aggregateCount))
            end
            local firstAggregateX
            if type(aggregateRows) == "table" then
                for slotIndex = 2, #visible do
                    local column = visible[slotIndex]
                    local meta = ComputeAggregate(column, aggregateRows)
                    if meta then
                        local cell = EnsureCell(row, slotIndex, column)
                        for _, icon in pairs(cell.icons) do
                            icon:Hide()
                        end
                        cell.entry, cell.column, cell.index, cell.row = entry, column,
                            slotIndex, row
                        local colWidth = column._gridWidth or tonumber(column.width) or 80
                        local colPadding = column._gridPadding
                            or tonumber(column.padding) or 4
                        local colAlign = column._gridAlign or column.align or defaultAlign
                        local labelX = colPadding
                        local labelWidth = math.max(8, colWidth - colPadding * 2)
                        if colAlign == "left" and column.headerIndent then
                            labelX = column.headerIndent
                            labelWidth = math.max(8, colWidth - labelX - colPadding)
                        end
                        local text, empty = FormatAggregate(column, meta)
                        local colX = column._gridX or 0
                        cell.gridX = colX
                        cell._labelTargetX = nil
                        cell._labelWidth = nil
                        cell._labelAlign = nil
                        cell._text = nil
                        cell._styleKind = nil
                        cell._colorKey = nil
                        cell._visibleIconKey = nil
                        cell.label:ClearAllPoints()
                        cell.label:SetPoint("LEFT", row, "LEFT", colX + labelX, 0)
                        cell.label:SetWidth(labelWidth)
                        cell.label:SetJustifyH(colAlign == "right" and "RIGHT"
                            or (colAlign == "left" and "LEFT" or "CENTER"))
                        cell.label:SetText(text)
                        self:StyleText(cell.label, "bodyStrong")
                        self:SetTextColor(cell.label,
                            empty and "muted"
                                or (column.footerColor or column.color or "value"))
                        SetLabelShown(cell, true)
                        group.cells[column.key] = {
                            holder = cell.label,
                            label = cell.label,
                            text = text,
                            meta = meta,
                            empty = empty,
                            column = column,
                            tooltip = BuildAggregateTooltip(column, meta, text, empty),
                        }
                        local x = column._gridX or 0
                        if firstAggregateX == nil or x < firstAggregateX then
                            firstAggregateX = x
                        end
                    end
                end
            end
            local toggle = spec.toggle
            local labelX
            if toggle then
                group.toggle:Show()
                if group.toggle.label then
                    group.toggle.label:SetText(tostring(toggle.text or "-"))
                end
                row._dtToggleHandler = toggle.onClick
                labelX = 24
            else
                group.toggle:Hide()
                row._dtToggleHandler = nil
                labelX = 4
            end
            local maxLabelX = firstAggregateX and (firstAggregateX - 4) or rowWidth
            group.label:ClearAllPoints()
            group.label:SetPoint("LEFT", row, "LEFT", labelX, 0)
            group.label:SetWidth(math.max(30, maxLabelX - labelX))
            group.label:SetText(label)
            self:StyleText(group.label, "bodyStrong")
            self:SetTextColor(group.label, spec.color or "section")
            group.label:Show()
            local rightText = spec.rightText
            if rightText ~= nil and tostring(rightText) ~= "" then
                group.right:SetText(tostring(rightText))
                self:StyleText(group.right, "secondary")
                self:SetTextColor(group.right, spec.rightColor or "muted")
                group.right:Show()
            else
                group.right:Hide()
            end
            row.onClick = nil
        else
            if row._dtGroup then
                row._dtGroup.toggle:Hide()
                row._dtGroup.label:Hide()
                row._dtGroup.right:Hide()
                row._dtGroup.cells = nil
            end
            row._dtToggleHandler = nil
            local visible = tableObject.visibleColumns or {}
            for slotIndex, column in ipairs(visible) do
                local cell = EnsureCell(row, slotIndex, column)
                RenderCell(cell, entry, column, index, row)
            end
            for slotIndex, cell in pairs(cells) do
                if slotIndex > #visible then
                    HideCell(cell)
                end
            end
            row.onClick = function(clicked, boundEntry, boundIndex)
                local rowKind = opts.getRowKind(boundEntry, boundIndex) or "data"
                if rowKind == "group" then
                    if opts.onGroupClick then
                        opts.onGroupClick(boundEntry, clicked, boundIndex)
                    end
                    return
                end
                local now = type(time) == "function" and time() or 0
                local key = EntryKey(boundEntry, boundIndex)
                local last = clicked._dtLastClick
                if opts.onRowDoubleClick and last and last.key == key
                    and (now - last.time) <= 0.35 then
                    clicked._dtLastClick = nil
                    opts.onRowDoubleClick(boundEntry, clicked, boundIndex)
                    return
                end
                clicked._dtLastClick = { key = key, time = now }
                if opts.onRowClick then
                    opts.onRowClick(boundEntry, clicked, boundIndex)
                end
            end
        end

        if opts.rowTooltip and not row._dtTooltipBound then
            row._dtTooltipBound = true
            self:AttachTooltip(row, function()
                local source = opts.rowTooltip
                if type(source) == "function" then
                    local ok, spec = pcall(source, row._dtEntry, row._dtIndex, tableObject)
                    return ok and spec or nil
                end
                return source
            end)
        end
        if opts.onRowContextMenu and not row._dtContextBound then
            row._dtContextBound = true
            row:HookScript("OnMouseUp", function(clicked, button)
                if button == "RightButton" and clicked._dtEntry then
                    opts.onRowContextMenu(clicked._dtEntry, clicked, clicked._dtIndex)
                end
            end)
        end
    end

    function tableObject:IsColumnVisible(key)
        for _, column in ipairs(self.columns) do
            if column.key == key then
                return self.hiddenColumns[key] ~= true
            end
        end
        return false
    end

    function tableObject:SetColumnVisible(key, visible)
        local column
        for _, candidate in ipairs(self.columns) do
            if candidate.key == key then
                column = candidate
                break
            end
        end
        if not column or column.required or column.configurable == false then
            return false
        end
        if visible then
            self.hiddenColumns[key] = nil
        else
            self.hiddenColumns[key] = true
        end
        self:Refresh()
        if configPopup and configPopup:IsShown() then
            RebuildColumnConfig()
        end
        return true
    end

    function tableObject:ToggleColumn(key)
        return self:SetColumnVisible(key, not self:IsColumnVisible(key))
    end

    function tableObject:Update(columns, rows, footerRows)
        self.columns = columns or self.columns
        self.rows = rows or {}
        self.footerRows = footerRows or opts.footerRows or self.rows
        ApplyLayout()
        if configPopup and configPopup:IsShown() then
            RebuildColumnConfig()
        end
    end

    function tableObject:SetColumns(columns)
        self.columns = columns or {}
        self:Refresh()
        if configPopup and configPopup:IsShown() then
            RebuildColumnConfig()
        end
    end

    function tableObject:SetData(rows, footerRows)
        self.rows = rows or {}
        self.footerRows = footerRows or opts.footerRows or self.rows
        self:Refresh()
    end

    function tableObject:SetRows(rows, footerRows)
        self:SetData(rows, footerRows)
    end

    function tableObject:Refresh()
        ApplyLayout()
    end

    function tableObject:GetVisibleColumns()
        return self.visibleColumns
    end

    function tableObject:GetFooterCell(key)
        return self.footerCells[key]
    end

    function tableObject:GetPageCount()
        return 1
    end

    function tableObject:SetHorizontalScroll(offset)
        SyncHorizontalScroll(offset)
        return self.horizontalOffset
    end

    function tableObject:GetHorizontalScroll()
        return self.horizontalOffset or 0
    end

    function tableObject:GetHorizontalScrollRange()
        return math.max(0, (self.contentWidth or rowWidth) - rowWidth)
    end

    function tableObject:HasHorizontalOverflow()
        return self.hasHorizontalOverflow == true
    end

    tableObject:SetColumns(opts.columns or {})
    if opts.rows or opts.data then
        tableObject:SetData(opts.rows or opts.data, opts.footerRows)
    end
    return tableObject
end

ns.UI.CreateBusinessTable = ns.UI.CreateDataTable
