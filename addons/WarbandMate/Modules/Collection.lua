local addonName, ns = ...

local UI = ns.UI
local Data = UI and UI.Data
local Collection = ns.Collection

local Views = {}
ns.CollectionViews = Views

local KIND_ORDER = { "mount", "pet", "toy", "transmog" }
local KIND_COLOR_TOKEN = {
    mount = "accent",
    pet = "good",
    toy = "warn",
    transmog = "progressFill",
}
local TARGET_ICON = "Interface\\Icons\\INV_Misc_Note_01"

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

-- Shared row helpers -----------------------------------------------------------

local function EnsureRowButton(row, kind, size)
    row.iconButtons = row.iconButtons or {}
    local button = row.iconButtons[kind]
    if not button then
        local opts = {
            size = size or 28,
            showCount = false,
            point = "LEFT",
            relativePoint = "LEFT",
            x = 8,
            y = 0,
        }
        if kind == "mount" then
            button = UI:CreateMountButton(row, opts)
        elseif kind == "pet" then
            button = UI:CreatePetButton(row, opts)
        elseif kind == "toy" then
            button = UI:CreateToyButton(row, opts)
        elseif kind == "transmog" then
            button = UI:CreateTransmogButton(row, opts)
        else
            button = UI:CreateItemButton(row, opts)
        end
        if button and button.SetFrameLevel then
            local level = row.GetFrameLevel and row:GetFrameLevel() or 1
            button:SetFrameLevel(level + 2)
        end
        row.iconButtons[kind] = button
    end
    for candidateKind, candidate in pairs(row.iconButtons) do
        if candidate.SetShown then
            candidate:SetShown(candidateKind == kind)
        elseif candidateKind == kind then
            candidate:Show()
        else
            candidate:Hide()
        end
    end
    return button
end

local function BindRowButton(button, entry)
    if not button or not entry then
        return
    end
    local extra = {
        name = entry.name,
        icon = entry.icon,
        quality = entry.quality,
        itemID = entry.itemID,
        spellID = entry.spellID,
        speciesID = entry.kind == "pet" and entry.id or nil,
        mountID = entry.kind == "mount" and entry.id or nil,
        description = entry.description,
        sourceText = entry.sourceText,
        collected = entry.collected,
    }
    if entry.kind == "mount" then
        button:SetMount(entry.id, extra)
    elseif entry.kind == "pet" then
        button:SetPet(entry.id, extra)
    elseif entry.kind == "toy" then
        button:SetToy(entry.id, extra)
    elseif entry.kind == "transmog" then
        button:SetTransmog(entry.itemID or 0, extra)
    else
        button:SetItem(entry.itemID or 0, extra)
    end
    if button.icon and button.icon.SetTexture and entry.icon then
        button.icon:SetTexture(entry.icon)
    end
    if button.icon and button.icon.SetAlpha then
        button.icon:SetAlpha(entry.collected and 1 or 0.72)
    end
end

local function BuildEntryTooltip(entry)
    if not entry then
        return nil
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
    if entry.description and entry.description ~= "" then
        fields[#fields + 1] = { T("Description", "描述"), entry.description }
    end
    local statusText = entry.collected and T("Collected", "已收集") or T("Not collected", "未收集")
    if entry.isNew then
        statusText = statusText .. " · " .. T("New this build", "本版本新增")
    end
    local spec = {
        title = entry.name or "",
        status = {
            text = statusText,
            kind = entry.collected and "good" or "muted",
        },
        fields = fields,
        width = 340,
    }
    if Collection:IsTarget(entry.key) then
        spec.footer = T("Pinned target", "已设为目标")
    end
    return spec
end

local function CreateTargetButton(row)
    local button = UI:CreateButton(row, {
        width = 22,
        height = 20,
        variant = "ghost",
        icon = TARGET_ICON,
        iconSize = 14,
        point = "RIGHT",
        relativePoint = "RIGHT",
        x = -8,
        y = 0,
        tooltip = function()
            local entry = button._entry
            local isTarget = entry and Collection:IsTarget(entry.key)
            return {
                title = isTarget and T("Remove target", "取消目标") or T("Set as target", "设为目标"),
                description = T("Pinned targets appear on the collection overview.",
                    "目标条目会显示在收藏总览中。"),
            }
        end,
        onClick = function(clicked)
            local entry = clicked._entry
            if not entry then
                return
            end
            Collection:SetTarget(entry.key, not Collection:IsTarget(entry.key))
        end,
    })
    return button
end

local function UpdateTargetButton(button, entry)
    if not button then
        return
    end
    button._entry = entry
    local isTarget = entry and Collection:IsTarget(entry.key) or false
    if button.SetSelected then
        button:SetSelected(isTarget)
    end
    if button.icon and UI.SetTextureColor then
        UI:SetTextureColor(button.icon, isTarget and "accent" or "muted")
    end
end

local function BuildMetaText(entry)
    if not entry then
        return ""
    end
    local parts = {}
    if entry.isNew then
        parts[#parts + 1] = T("New this build", "本版本新增")
    end
    parts[#parts + 1] = Collection:GetKindLabel(entry.kind)
    parts[#parts + 1] = Collection:GetExpansionLabel(entry.expansionKey)
    if entry.metaSource and entry.metaSource ~= "" then
        parts[#parts + 1] = entry.metaSource
    end
    return table.concat(parts, " · ")
end

local function CreatePanelHeader(parent, width, titleText)
    local title = UI:CreateLabel(parent, {
        kind = "sectionTitle",
        text = titleText,
        x = 0,
        y = -2,
        width = math.max(80, width - 200),
        wrap = false,
    })
    local divider = UI:CreateDivider(parent, {
        width = width - 20,
        x = 0,
        y = -28,
        alpha = 0.10,
    })
    return title, divider
end

-- Overview view ----------------------------------------------------------------

function Views.CreateOverview(panel, ctx)
    local state = {
        randomEntry = nil,
        statusTooltip = nil,
    }
    panel._collectionState = state

    -- Overall progress panel
    local summaryPanel = UI:CreatePanel(panel, {
        width = 468,
        height = 156,
        x = 0,
        y = 0,
    })
    local title = UI:CreateLabel(summaryPanel, {
        kind = "sectionTitle",
        text = T("Collection Overview", "收藏总览"),
        x = 12,
        y = -10,
        width = 300,
    })
    local refreshButton = UI:CreateButton(summaryPanel, {
        text = T("Refresh", "刷新"),
        width = 72,
        height = 22,
        point = "TOPRIGHT",
        relativePoint = "TOPRIGHT",
        x = -12,
        y = -7,
        tooltip = {
            title = T("Refresh collection data", "刷新收藏数据"),
            description = T("Read the current collection state from the game again.",
                "重新从游戏读取当前收藏状态。"),
        },
        onClick = function()
            Collection:Rebuild()
            if panel._refresh then
                panel._refresh()
            end
        end,
    })
    local percentText = UI:CreateLabel(summaryPanel, {
        kind = "pageTitle",
        text = "—",
        x = 12,
        y = -32,
        width = 240,
        wrap = false,
    })
    local progressBar = UI:CreateProgressBar(summaryPanel, {
        width = 444,
        height = 10,
        x = 12,
        y = -68,
    })
    local countsText = UI:CreateLabel(summaryPanel, {
        kind = "body",
        text = "",
        x = 12,
        y = -86,
        width = 444,
        wrap = false,
    })
    local statusText = UI:CreateLabel(summaryPanel, {
        kind = "secondary",
        text = "",
        x = 12,
        y = -110,
        width = 444,
        wrap = false,
        color = "muted",
        tooltip = function()
            return state.statusTooltip
        end,
    })

    -- Category progress panel
    local categoryPanel = UI:CreatePanel(panel, {
        width = 456,
        height = 156,
        x = 492,
        y = 0,
    })
    UI:CreateLabel(categoryPanel, {
        kind = "sectionTitle",
        text = T("Category Progress", "分类进度"),
        x = 12,
        y = -10,
        width = 300,
    })
    local categoryRows = {}
    for index, kind in ipairs(KIND_ORDER) do
        local row = UI:CreatePanel(categoryPanel, {
            variant = "transparent",
            width = 432,
            height = 24,
            x = 12,
            y = -38 - (index - 1) * 29,
        })
        UI:CreateColorCell(row, {
            width = 3,
            height = 18,
            x = 0,
            y = -3,
            color = KIND_COLOR_TOKEN[kind] or "accent",
        })
        local nameLabel = UI:CreateLabel(row, {
            kind = "body",
            text = Collection:GetKindLabel(kind),
            point = "LEFT",
            relativePoint = "LEFT",
            x = 10,
            y = 0,
            width = 54,
            wrap = false,
        })
        local countLabel = UI:CreateLabel(row, {
            kind = "value",
            text = "—",
            point = "LEFT",
            relativePoint = "LEFT",
            x = 68,
            y = 0,
            width = 108,
            align = "left",
            wrap = false,
        })
        local bar = UI:CreateProgressBar(row, {
            width = 180,
            height = 6,
            variant = "pill",
            point = "LEFT",
            relativePoint = "LEFT",
            x = 180,
            y = 0,
            color = KIND_COLOR_TOKEN[kind],
        })
        local percentLabel = UI:CreateLabel(row, {
            kind = "value",
            text = "—",
            point = "RIGHT",
            relativePoint = "RIGHT",
            x = -4,
            y = 0,
            width = 44,
            align = "right",
            wrap = false,
        })
        categoryRows[kind] = {
            nameLabel = nameLabel,
            countLabel = countLabel,
            bar = bar,
            percentLabel = percentLabel,
        }
    end

    -- Recent acquisitions panel
    local recentPanel = UI:CreatePanel(panel, {
        variant = "transparent",
        width = 468,
        anchor = {
            { "TOPLEFT", panel, "TOPLEFT", 0, -168 },
            { "BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 0 },
        },
    })
    local recentTitle = UI:CreateLabel(recentPanel, {
        kind = "sectionTitle",
        text = T("Recently Collected", "最近获得"),
        x = 0,
        y = -2,
        width = 240,
        wrap = false,
    })
    local recentCount = UI:CreateLabel(recentPanel, {
        kind = "secondary",
        text = "",
        point = "TOPRIGHT",
        relativePoint = "TOPRIGHT",
        x = -20,
        y = -4,
        width = 180,
        align = "right",
        wrap = false,
        color = "muted",
    })
    local recentDivider = UI:CreateDivider(recentPanel, {
        width = 448,
        x = 0,
        y = -28,
        alpha = 0.10,
    })
    local recentHolder = UI:CreatePanel(recentPanel, {
        variant = "transparent",
        width = 468,
        anchor = {
            { "TOPLEFT", recentPanel, "TOPLEFT", 0, -34 },
            { "BOTTOMRIGHT", recentPanel, "BOTTOMRIGHT", 0, 0 },
        },
    })
    local recentList
    recentList = UI:CreateList(recentHolder, {
        name = "collection.recent",
        virtual = true,
        overscan = 3,
        rowHeight = 32,
        rowWidth = 448,
        rightInset = 20,
        emptyText = T("No newly collected entries yet. The first run only builds a baseline; entries collected afterwards appear here.",
            "还没有新获得记录。首次运行只会建立基线，之后获得的收藏会出现在这里。"),
        emptyX = 6,
        emptyY = -8,
        emptyWidth = 430,
        onBind = function(row, item)
            local entry = item and item.entry
            if not entry then
                return
            end
            row._recentEntry = item
            if not row.nameLabel then
                row.nameLabel = UI:CreateLabel(row, {
                    kind = "bodyStrong",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 36,
                    y = 0,
                    width = 236,
                    wrap = false,
                    tooltip = function()
                        return BuildEntryTooltip(row._recentEntry and row._recentEntry.entry)
                    end,
                })
                row.kindLabel = UI:CreateLabel(row, {
                    kind = "secondary",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 280,
                    y = 0,
                    width = 58,
                    wrap = false,
                    color = "muted",
                })
                row.dateLabel = UI:CreateLabel(row, {
                    kind = "secondary",
                    point = "RIGHT",
                    relativePoint = "RIGHT",
                    x = -8,
                    y = 0,
                    width = 96,
                    align = "right",
                    wrap = false,
                    color = "muted",
                })
            end
            local button = EnsureRowButton(row, entry.kind, 20)
            BindRowButton(button, entry)
            row.nameLabel:SetText(TextValue(entry.name or ""))
            if entry.quality and Data and Data.QualityColor then
                UI:SetTextColor(row.nameLabel, Data.QualityColor(entry.quality))
            else
                UI:SetTextColor(row.nameLabel, "text")
            end
            row.kindLabel:SetText(TextValue(Collection:GetKindLabel(entry.kind)))
            row.dateLabel:SetText(TextValue(FormatTimeShort(item.at)))
        end,
    })

    -- Targets panel
    local targetPanel = UI:CreatePanel(panel, {
        variant = "transparent",
        width = 456,
        anchor = {
            { "TOPLEFT", panel, "TOPLEFT", 492, -168 },
            { "BOTTOMLEFT", panel, "BOTTOMLEFT", 492, 0 },
        },
    })    local targetTitle = UI:CreateLabel(targetPanel, {
        kind = "sectionTitle",
        text = T("My Targets", "我的目标"),
        x = 0,
        y = -2,
        width = 180,
        wrap = false,
    })
    local targetCount = UI:CreateLabel(targetPanel, {
        kind = "secondary",
        text = "",
        point = "TOPRIGHT",
        relativePoint = "TOPRIGHT",
        x = -128,
        y = -4,
        width = 80,
        align = "right",
        wrap = false,
        color = "muted",
    })
    local randomButton = UI:CreateButton(targetPanel, {
        text = T("Random Missing", "随机未收集"),
        width = 100,
        height = 22,
        point = "TOPRIGHT",
        relativePoint = "TOPRIGHT",
        x = -20,
        y = -3,
        tooltip = {
            title = T("Random missing entry", "随机未收集"),
            description = T("Pick a random uncollected entry from the current catalog.",
                "从当前图鉴中随机挑选一条未收集条目。"),
        },
        onClick = function()
            Collection:EnsureBuilt()
            local data = Collection:GetState()
            if data.building then
                ctx:Print(T("Collection data is still loading. Try again shortly.",
                    "收藏数据仍在读取中，请稍后再试。"))
                return
            end
            local entry = Collection:RandomUncollected()
            if not entry then
                ctx:Print(T("No uncollected entries available.", "没有可推荐的未收集条目。"))
                state.randomEntry = nil
            else
                state.randomEntry = entry
            end
            if panel._refresh then
                panel._refresh()
            end
        end,
    })
    local randomStrip = UI:CreatePanel(targetPanel, {
        variant = "inset",
        width = 436,
        height = 28,
        x = 0,
        y = -32,
    })
    local randomLabel = UI:CreateLabel(randomStrip, {
        kind = "body",
        text = T("Click Random Missing to pick a target.", "点击“随机未收集”获取一个推荐目标。"),
        point = "LEFT",
        relativePoint = "LEFT",
        x = 8,
        y = 0,
        width = 332,
        wrap = false,
        color = "muted",
    })
    local randomTargetButton = UI:CreateButton(randomStrip, {
        text = T("Set target", "设为目标"),
        width = 76,
        height = 20,
        point = "RIGHT",
        relativePoint = "RIGHT",
        x = -6,
        y = 0,
        tooltip = {
            title = T("Set as target", "设为目标"),
            description = T("Pin the suggested entry to your target list.", "将推荐条目固定到目标列表。"),
        },
        onClick = function()
            local entry = state.randomEntry
            if not entry then
                return
            end
            Collection:SetTarget(entry.key, not Collection:IsTarget(entry.key))
        end,
    })
    randomTargetButton:Hide()
    local targetDivider = UI:CreateDivider(targetPanel, {
        width = 436,
        x = 0,
        y = -68,
        alpha = 0.10,
    })
    local targetHolder = UI:CreatePanel(targetPanel, {
        variant = "transparent",
        width = 456,
        anchor = {
            { "TOPLEFT", targetPanel, "TOPLEFT", 0, -74 },
            { "BOTTOMRIGHT", targetPanel, "BOTTOMRIGHT", 0, 0 },
        },
    })
    local targetList
    targetList = UI:CreateList(targetHolder, {
        name = "collection.targets",
        virtual = true,
        overscan = 3,
        rowHeight = 32,
        rowWidth = 436,
        rightInset = 20,
        emptyText = T("No targets yet. Use the target button in the catalog to pin entries you want to collect.",
            "还没有目标。在收藏清单中点击目标按钮，把想收集的条目固定到这里。"),
        emptyX = 6,
        emptyY = -8,
        emptyWidth = 420,
        onBind = function(row, entry)
            if not entry then
                return
            end
            row._entry = entry
            if not row.nameLabel then
                row.nameLabel = UI:CreateLabel(row, {
                    kind = "bodyStrong",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 36,
                    y = 0,
                    width = 250,
                    wrap = false,
                    tooltip = function()
                        return BuildEntryTooltip(row._entry)
                    end,
                })
                row.kindLabel = UI:CreateLabel(row, {
                    kind = "secondary",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 294,
                    y = 0,
                    width = 62,
                    wrap = false,
                    color = "muted",
                })
                row.removeButton = UI:CreateButton(row, {
                    text = "×",
                    width = 20,
                    height = 18,
                    variant = "ghost",
                    point = "RIGHT",
                    relativePoint = "RIGHT",
                    x = -6,
                    y = 0,
                    tooltip = {
                        title = T("Remove target", "取消目标"),
                        description = T("Remove this entry from your target list.", "将此条目从目标列表移除。"),
                    },
                    onClick = function()
                        if row._entry then
                            Collection:SetTarget(row._entry.key, false)
                        end
                    end,
                })
            end
            local button = EnsureRowButton(row, entry.kind, 20)
            BindRowButton(button, entry)
            row.nameLabel:SetText(TextValue(entry.name or ""))
            if entry.quality and Data and Data.QualityColor then
                UI:SetTextColor(row.nameLabel, Data.QualityColor(entry.quality))
            else
                UI:SetTextColor(row.nameLabel, "text")
            end
            row.kindLabel:SetText(TextValue(Collection:GetKindLabel(entry.kind)))
        end,
    })

    panel._refresh = function()
        Collection:EnsureBuilt()
        local clientState = Collection:GetState()
        local summary = Collection:GetSummary()
        if clientState.building then
            local progress = math.max(0, math.min(1, tonumber(clientState.progress) or 0))
            percentText:SetText(TextValue("—"))
            progressBar:SetValue(progress, nil)
            countsText:SetText(TextValue(clientState.progressText or T("Reading collection data...", "正在读取收藏数据…")))
            statusText:SetText(TextValue(T("Building collection snapshot in the background...",
                "正在后台整理收藏数据…")))
            refreshButton:SetLoading(true)
            refreshButton:SetLabel(T("Reading...", "读取中…"))
            refreshButton:SetEnabled(false)
        else
            refreshButton:SetLoading(false)
            refreshButton:SetEnabled(true)
            refreshButton:SetLabel(T("Refresh", "刷新"))
            local percent = summary.total > 0 and summary.percent or 0
            percentText:SetText(TextValue(summary.total > 0 and FormatPercent(percent) or "—"))
            progressBar:SetValue(percent, nil)
            countsText:SetText(TextValue(string.format(T("Collected %s / %s · Missing %s",
                "已收集 %s / %s · 未收集 %s"),
                FormatCount(summary.collected), FormatCount(summary.total), FormatCount(summary.uncollected))))
            local parts = {}
            if (summary.lastRefreshAt or 0) > 0 then
                parts[#parts + 1] = string.format(T("Updated %s", "更新于 %s"),
                    FormatTimeShort(summary.lastRefreshAt))
            end
            if (summary.newTotal or 0) > 0 then
                parts[#parts + 1] = string.format(T("New this build %d (missing %d)",
                    "本版本新增 %d（未收集 %d）"), summary.newTotal, summary.newUncollected or 0)
            end
            if #parts == 0 then
                parts[1] = T("No snapshot yet. Refresh to establish a baseline.",
                    "尚未建立快照，点击刷新建立基线。")
            end
            statusText:SetText(TextValue(table.concat(parts, " · ")))
        end

        state.statusTooltip = {
            title = T("Collection Data", "收藏数据"),
            description = T("Data is read directly from the game's collection APIs. Source text is provided by the client and does not include drop rates, NPC IDs or coordinates.",
                "数据直接读取自游戏收藏接口，来源文本由客户端提供，不包含掉率、NPC 编号或坐标。"),
            fields = {
                { T("Last updated", "最近更新"), FormatTimeShort(summary.lastRefreshAt) },
                { T("Recent entries", "最近获得"), FormatCount(summary.recentCount or 0) },
                { T("Targets", "目标"), FormatCount(summary.targetCount or 0) },
                { T("New this build", "本版本新增"), FormatCount(summary.newTotal or 0) },
            },
        }

        for _, kind in ipairs(KIND_ORDER) do
            local row = categoryRows[kind]
            local info = summary.byKind and summary.byKind[kind] or {}
            if not Collection:IsKindEnabled(kind) then
                row.countLabel:SetText(TextValue("—"))
                row.bar:SetValue(0, nil)
                row.percentLabel:SetText(TextValue("—"))
            elseif info.built then
                row.countLabel:SetText(TextValue(string.format("%s / %s",
                    FormatCount(info.collected), FormatCount(info.total))))
                row.bar:SetValue(info.percent or 0, nil)
                row.percentLabel:SetText(TextValue(FormatPercent(info.percent or 0)))
            elseif clientState.building then
                row.countLabel:SetText(TextValue(T("Reading...", "读取中…")))
                row.bar:SetValue(0, nil)
                row.percentLabel:SetText(TextValue("—"))
            else
                row.countLabel:SetText(TextValue("—"))
                row.bar:SetValue(0, nil)
                row.percentLabel:SetText(TextValue("—"))
            end
        end

        local recent = Collection:GetRecent()
        recentCount:SetText(TextValue(string.format(T("%d entries", "共 %d 条"), #recent)))
        recentList:SetData(recent)

        local targets = Collection:GetTargets()
        targetCount:SetText(TextValue(string.format(T("%d targets", "%d 个目标"), #targets)))
        targetList:SetData(targets)

        local picked = state.randomEntry
        if picked then
            randomLabel:SetText(TextValue(string.format("%s · %s · %s",
                picked.name or "", Collection:GetKindLabel(picked.kind), picked.metaSource or "")))
            UI:SetTextColor(randomLabel, "text")
            randomTargetButton:Show()
            local pinned = Collection:IsTarget(picked.key)
            randomTargetButton:SetLabel(pinned and T("Remove", "取消") or T("Set target", "设为目标"))
            randomTargetButton:SetSelected(pinned)
        else
            randomLabel:SetText(TextValue(T("Click Random Missing to pick a target.",
                "点击“随机未收集”获取一个推荐目标。")))
            UI:SetTextColor(randomLabel, "muted")
            randomTargetButton:Hide()
        end
        local _ = title, recentTitle, recentDivider, targetTitle, targetDivider
    end

    panel.percentText = percentText
    panel.progressBar = progressBar
    panel.countsText = countsText
    panel.statusText = statusText
    panel.refreshButton = refreshButton
    panel.categoryRows = categoryRows
    panel.recentList = recentList
    panel.recentCount = recentCount
    panel.targetList = targetList
    panel.targetCount = targetCount
    panel.randomButton = randomButton
    panel.randomLabel = randomLabel
    panel.randomTargetButton = randomTargetButton

    local listener = function(reason)
        if reason == "progress" or reason == "built" or reason == "targets" or reason == "recent" then
            if panel._refresh then
                panel._refresh()
            end
        end
    end
    Collection:Subscribe(listener)
    panel._collectionListener = listener
    panel._refresh()
end

function Views.RefreshOverview(panel, ctx)
    if panel and panel._refresh then
        panel._refresh()
    end
end

-- Catalog view -----------------------------------------------------------------

function Views.CreateCatalog(panel, ctx)
    local state = {
        text = "",
        kind = "all",
        expansion = "all",
        source = "all",
        status = "all",
        sort = "expansion",
        results = {},
        meta = {},
        suppress = false,
    }
    panel._collectionState = state

    local search, kindDropdown, expansionDropdown, sourceDropdown, statusDropdown, sortDropdown
    local clearButton, summaryLabel, listHolder, list
    local refreshingOptions = false

    local function KindItems()
        local items = { { value = "all", text = T("All types", "全部类型") } }
        for _, kind in ipairs(KIND_ORDER) do
            if Collection:IsKindEnabled(kind) then
                items[#items + 1] = { value = kind, text = Collection:GetKindLabel(kind) }
            end
        end
        return items
    end

    local function ExpansionItems()
        local items = { { value = "all", text = T("All expansions", "全部资料片") } }
        local list = Collection:GetAvailableExpansions()
        for index = 1, #list do
            items[#items + 1] = list[index]
        end
        return items
    end

    local function SourceItems()
        local items = { { value = "all", text = T("All sources", "全部来源") } }
        local list = Collection:GetAvailableSources()
        for index = 1, #list do
            items[#items + 1] = list[index]
        end
        return items
    end

    local function StatusItems()
        return {
            { value = "all", text = T("All statuses", "全部状态") },
            { value = "uncollected", text = T("Not collected", "未收集") },
            { value = "collected", text = T("Collected", "已收集") },
            { value = "targets", text = T("My targets", "我的目标") },
            { value = "new", text = T("New this build", "本版本新增") },
        }
    end

    local function SortItems()
        return {
            { value = "expansion", text = T("By expansion", "资料片排序") },
            { value = "name", text = T("By name", "按名称") },
            { value = "quality", text = T("By quality", "按品质") },
            { value = "kind", text = T("By type", "按类型") },
            { value = "recent", text = T("Recently collected", "最近获得") },
        }
    end

    local function FindItemText(items, value, fallback)
        for index = 1, #items do
            if items[index].value == value then
                return items[index].text or fallback
            end
        end
        return fallback
    end

    local function DropdownText(itemsFn, value, fallback)
        local items = itemsFn()
        return FindItemText(items, value, fallback)
    end

    local function ValidateSelectionAgainstList(value, itemsFn)
        if value == "all" then
            return value
        end
        local items = itemsFn()
        for index = 1, #items do
            if items[index].value == value then
                return value
            end
        end
        return "all"
    end

    search = UI:CreateSearchBox(panel, {
        x = 0,
        y = 0,
        width = 216,
        height = 24,
        placeholder = T("Search name or source...", "搜索名称或来源…"),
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

    kindDropdown = UI:CreateDropdown(panel, {
        x = 224,
        y = 0,
        width = 104,
        height = 24,
        items = KindItems,
        onChange = function(value)
            if refreshingOptions then
                return
            end
            state.kind = value or "all"
            if panel._applyFilter then
                panel._applyFilter()
            end
        end,
    })
    kindDropdown:SetValue("all", T("All types", "全部类型"))

    expansionDropdown = UI:CreateDropdown(panel, {
        x = 336,
        y = 0,
        width = 132,
        height = 24,
        items = ExpansionItems,
        onChange = function(value)
            if refreshingOptions then
                return
            end
            state.expansion = value or "all"
            if panel._applyFilter then
                panel._applyFilter()
            end
        end,
    })
    expansionDropdown:SetValue("all", T("All expansions", "全部资料片"))

    sourceDropdown = UI:CreateDropdown(panel, {
        x = 476,
        y = 0,
        width = 140,
        height = 24,
        items = SourceItems,
        onChange = function(value)
            if refreshingOptions then
                return
            end
            state.source = value or "all"
            if panel._applyFilter then
                panel._applyFilter()
            end
        end,
    })
    sourceDropdown:SetValue("all", T("All sources", "全部来源"))

    statusDropdown = UI:CreateDropdown(panel, {
        x = 624,
        y = 0,
        width = 136,
        height = 24,
        items = StatusItems,
        onChange = function(value)
            if refreshingOptions then
                return
            end
            state.status = value or "all"
            if panel._applyFilter then
                panel._applyFilter()
            end
        end,
    })
    statusDropdown:SetValue("all", T("All statuses", "全部状态"))

    sortDropdown = UI:CreateDropdown(panel, {
        x = 768,
        y = 0,
        width = 118,
        height = 24,
        items = SortItems,
        onChange = function(value)
            if refreshingOptions then
                return
            end
            state.sort = value or "expansion"
            if panel._applyFilter then
                panel._applyFilter()
            end
        end,
    })
    sortDropdown:SetValue("expansion", T("By expansion", "资料片排序"))

    clearButton = UI:CreateButton(panel, {
        text = "×",
        width = 30,
        height = 24,
        variant = "ghost",
        x = 894,
        y = 0,
        tooltip = {
            title = T("Clear filters", "清除筛选"),
            description = T("Reset search, filters and sorting.", "重置搜索、筛选与排序条件。"),
        },
        onClick = function()
            state.suppress = true
            search:SetText(TextValue(""))
            state.text = ""
            state.kind = "all"
            state.expansion = "all"
            state.source = "all"
            state.status = "all"
            state.sort = "expansion"
            refreshingOptions = true
            kindDropdown:SetValue("all", T("All types", "全部类型"))
            expansionDropdown:SetValue("all", T("All expansions", "全部资料片"))
            sourceDropdown:SetValue("all", T("All sources", "全部来源"))
            statusDropdown:SetValue("all", T("All statuses", "全部状态"))
            sortDropdown:SetValue("expansion", T("By expansion", "资料片排序"))
            refreshingOptions = false
            state.suppress = false
            if panel._applyFilter then
                panel._applyFilter()
            end
        end,
    })

    summaryLabel = UI:CreateLabel(panel, {
        kind = "secondary",
        text = "",
        x = 0,
        y = -30,
        width = 924,
        wrap = false,
        color = "muted",
    })

    listHolder = UI:CreatePanel(panel, {
        variant = "transparent",
        width = 948,
        anchor = {
            { "TOPLEFT", panel, "TOPLEFT", 0, -52 },
            { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0 },
        },
    })
    list = UI:CreateList(listHolder, {
        name = "collection.catalog",
        virtual = true,
        overscan = 3,
        rowHeight = 46,
        rowWidth = 924,
        rightInset = 24,
        emptyText = T("Reading collection data...", "正在读取收藏数据…"),
        emptyX = 6,
        emptyY = -8,
        emptyWidth = 880,
        onBind = function(row, entry)
            if not entry then
                return
            end
            row._entry = entry
            if not row.nameLabel then
                row.nameLabel = UI:CreateLabel(row, {
                    kind = "bodyStrong",
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = 44,
                    y = -7,
                    width = 740,
                    wrap = false,
                    tooltip = function()
                        return BuildEntryTooltip(row._entry)
                    end,
                })
                row.metaLabel = UI:CreateLabel(row, {
                    kind = "secondary",
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = 44,
                    y = -25,
                    width = 770,
                    wrap = false,
                    color = "muted",
                    tooltip = function()
                        return BuildEntryTooltip(row._entry)
                    end,
                })
                row.statusBadge = UI:CreateBadge(row, {
                    width = 54,
                    height = 18,
                    point = "RIGHT",
                    relativePoint = "RIGHT",
                    x = -36,
                    y = 0,
                    color = "muted",
                })
                row.targetButton = CreateTargetButton(row)
            end
            local button = EnsureRowButton(row, entry.kind, 28)
            BindRowButton(button, entry)
            row.nameLabel:SetText(TextValue(entry.name or ""))
            if entry.quality and Data and Data.QualityColor then
                UI:SetTextColor(row.nameLabel, Data.QualityColor(entry.quality))
            else
                UI:SetTextColor(row.nameLabel, "text")
            end
            row.metaLabel:SetText(TextValue(BuildMetaText(entry)))
            if entry.collected then
                row.statusBadge:SetText(T("Collected", "已收集"), "good")
            else
                row.statusBadge:SetText(T("Not collected", "未收集"), "muted")
            end
            UpdateTargetButton(row.targetButton, entry)
        end,
    })

    local function RefreshOptionDisplay()
        if not Collection:IsReady() then
            return
        end
        if state.kind ~= "all" and not Collection:IsKindEnabled(state.kind) then
            state.kind = "all"
        end
        local expansionValid = ValidateSelectionAgainstList(state.expansion, ExpansionItems)
        if expansionValid ~= state.expansion then
            state.expansion = expansionValid
        end
        local sourceValid = ValidateSelectionAgainstList(state.source, SourceItems)
        if sourceValid ~= state.source then
            state.source = sourceValid
        end
        refreshingOptions = true
        kindDropdown:SetValue(state.kind, DropdownText(KindItems, state.kind, T("All types", "全部类型")))
        expansionDropdown:SetValue(state.expansion,
            DropdownText(ExpansionItems, state.expansion, T("All expansions", "全部资料片")))
        sourceDropdown:SetValue(state.source,
            DropdownText(SourceItems, state.source, T("All sources", "全部来源")))
        statusDropdown:SetValue(state.status,
            DropdownText(StatusItems, state.status, T("All statuses", "全部状态")))
        sortDropdown:SetValue(state.sort, DropdownText(SortItems, state.sort, T("By expansion", "资料片排序")))
        refreshingOptions = false
    end

    panel._applyFilter = function()
        Collection:EnsureBuilt()
        RefreshOptionDisplay()
        local results, meta = Collection:Query({
            text = state.text,
            kind = state.kind,
            expansion = state.expansion,
            source = state.source,
            status = state.status,
            sort = state.sort,
        })
        state.results = results or {}
        state.meta = meta or {}
        list:SetData(state.results)
        local clientState = Collection:GetState()
        if clientState.building then
            summaryLabel:SetText(TextValue(string.format(T("%s · %d shown", "%s · 已显示 %d 项"),
                clientState.progressText or T("Reading collection data...", "正在读取收藏数据…"),
                #state.results)))
        elseif clientState.ready then
            summaryLabel:SetText(TextValue(string.format(T("Showing %d / %d · %d missing in view",
                "显示 %d / %d 项 · 未收集 %d 项"),
                #state.results, state.meta.totalBuilt or #Collection:GetEntries(),
                state.meta.uncollected or 0)))
        else
            summaryLabel:SetText(TextValue(T("No data yet.", "尚无数据。")))
        end
        if list.empty then
            if clientState.building and #state.results == 0 then
                list.empty:SetText(TextValue(T("Reading collection data...", "正在读取收藏数据…")))
            elseif #state.results == 0 then
                list.empty:SetText(TextValue(T("No entries match these filters.", "没有符合筛选条件的条目。")))
            end
        end
        local hasFilter = state.text ~= ""
            or state.kind ~= "all"
            or state.expansion ~= "all"
            or state.source ~= "all"
            or state.status ~= "all"
            or state.sort ~= "expansion"
        clearButton:SetEnabled(hasFilter)
    end

    panel._refresh = function()
        Collection:EnsureBuilt()
        if panel._applyFilter then
            panel._applyFilter()
        end
    end

    local listener = function(reason)
        if not panel._applyFilter then
            return
        end
        if reason == "progress" then
            local clientState = Collection:GetState()
            if clientState.building then
                summaryLabel:SetText(TextValue(string.format(T("%s · %d shown", "%s · 已显示 %d 项"),
                    clientState.progressText or T("Reading collection data...", "正在读取收藏数据…"),
                    #state.results)))
                if list.empty and #state.results == 0 then
                    list.empty:SetText(TextValue(T("Reading collection data...", "正在读取收藏数据…")))
                end
            end
            return
        end
        if state.suppress then
            return
        end
        panel._applyFilter()
    end
    Collection:Subscribe(listener)
    panel._collectionListener = listener
    panel.search = search
    panel.kindDropdown = kindDropdown
    panel.expansionDropdown = expansionDropdown
    panel.sourceDropdown = sourceDropdown
    panel.statusDropdown = statusDropdown
    panel.sortDropdown = sortDropdown
    panel.clearButton = clearButton
    panel.summaryLabel = summaryLabel
    panel.list = list
    panel._refresh()
end

function Views.RefreshCatalog(panel, ctx)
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
            "新获得收藏：%s（%s）"),
            tostring(entry.name or entry.key), Collection:GetKindLabel(entry.kind)))
    end
end

local manifest = {
    id = "collection",
    api = 1,
    title = T("Collection", "收藏图鉴"),
    description = T("Warband-wide mount, pet, toy and transmog progress with a unified catalog, recent acquisitions and targets.",
        "战团坐骑、宠物、玩具与幻化进度总览，提供统一收藏清单、最近获得记录与目标规划。"),
    category = "character",
    order = 60,
    keywords = {
        "collection", "collections", "mount", "pet", "toy", "transmog",
        "target", "progress", "收藏", "图鉴", "收集", "坐骑", "宠物", "玩具", "幻化", "目标",
    },
    hasSettings = true,
    views = {
        {
            id = "collection.overview",
            title = T("Overview", "总览"),
            keywords = { "overview", "progress", "recent", "targets", "总览", "进度", "最近获得", "目标" },
            create = Views.CreateOverview,
            refresh = Views.RefreshOverview,
        },
        {
            id = "collection.catalog",
            title = T("Catalog", "收藏清单"),
            keywords = { "catalog", "list", "search", "mount", "pet", "toy", "transmog", "清单", "搜索", "坐骑", "宠物", "玩具", "幻化" },
            create = Views.CreateCatalog,
            refresh = Views.RefreshCatalog,
        },
    },
    features = {
        {
            id = "collection.history",
            group = T("History", "记录"),
            order = 10,
            name = T("Track Collection History", "记录获得历史与版本新增"),
            description = T("Keep a compact snapshot to record newly collected entries and entries added by a client patch.",
                "保存精简快照，用于记录新获得的收藏条目与客户端补丁新增条目。"),
            default = true,
            keywords = { "history", "recent", "snapshot", "patch", "new", "历史", "最近获得", "快照", "补丁", "新增" },
            options = {
                {
                    key = "includeTransmog",
                    type = "boolean",
                    default = true,
                    name = T("Include Transmog Appearances", "包含幻化外观"),
                    description = T("Scan transmog appearances too. Turning this off speeds up the first scan.",
                        "同时整理幻化外观；关闭后可加快首次读取速度。"),
                    keywords = { "transmog", "appearance", "scan", "幻化", "外观", "扫描" },
                },
                {
                    key = "notify",
                    type = "boolean",
                    default = false,
                    name = T("Chat Notification on New Collectibles", "新获得时聊天提示"),
                    description = T("Print a chat message when a newly collected entry is detected.",
                        "检测到新获得的收藏条目时在聊天框提示。"),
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
                ctx:NewTimer(15, function()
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
                        Collection:ScheduleRefresh(kind)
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
            name = T("Data", "数据"),
        },
        {
            type = "button",
            key = "collection.refresh",
            name = T("Refresh Collection Data", "刷新收藏数据"),
            description = T("Rebuild the in-memory collection catalog from the client.",
                "从客户端重新整理内存中的收藏目录。"),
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
            description = T("Remove the recorded newly collected history. Snapshots and targets are kept.",
                "清除已记录的新获得历史；快照与目标会被保留。"),
            keywords = { "clear", "recent", "history", "清除", "最近获得", "历史" },
            label = T("Clear", "清除"),
            confirm = {
                title = T("Clear Recent History", "清除最近获得记录"),
                message = T("Remove the recorded newly collected history? Snapshots and targets are kept.",
                    "确定清除已记录的新获得历史吗？快照与目标会被保留。"),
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
    WarbandMateAPI:Print("WarbandMate: " .. tostring(err))
end
