local _, ns = ...

local L = ns.L
local Dungeon = ns.Dungeon
local UI = WarbandMateAPI and WarbandMateAPI:GetUI() or ns.UI
local Views = ns.Views
local Tracker = ns.Tracker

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

local function RequestRefresh()
    if WarbandMateAPI and type(WarbandMateAPI.RequestRefresh) == "function" then
        pcall(WarbandMateAPI.RequestRefresh, WarbandMateAPI)
    end
end

-- Tracker is an optional companion table; protect every call so a partially
-- loaded or unavailable tracker degrades to an empty state instead of failing
-- the whole progress page during view creation or refresh.
local function TrackerResult(name, ...)
    if type(Tracker) ~= "table" or type(Tracker[name]) ~= "function" then
        return nil
    end
    local ok, result = pcall(Tracker[name], Tracker, ...)
    if not ok then
        return nil
    end
    return result
end

local function TrackerOption(name)
    return TrackerResult("GetOption", name, false) == true
end

local function TrackerRows(name, ...)
    local rows = TrackerResult(name, ...)
    return type(rows) == "table" and rows or {}
end

local function AttachTooltip(widget, spec)
    if UI and type(UI.AttachTooltip) == "function" and widget then
        pcall(UI.AttachTooltip, UI, widget, spec)
    end
end

local function ReactionName(reaction)
    local key = "FACTION_STANDING_LABEL" .. tostring(reaction or 0)
    local text = rawget(_G, key)
    if type(text) == "string" and text ~= "" then
        return text
    end
    return nil
end

local function BuildInstanceItems()
    local items = {}
    for _, instance in ipairs(Dungeon:GetInstances() or {}) do
        items[#items + 1] = {
            value = tostring(instance.id),
            text = instance.name or tostring(instance.id),
        }
    end
    return items
end

local function InstanceText(items, value)
    for _, item in ipairs(items or {}) do
        if item.value == value then
            return item.text
        end
    end
    return L.WM_DG_STAT_EMPTY
end

local function CreateStatCard(page, index, title)
    local x = (index - 1) * 233
    local card = UI:CreatePanel(page, {
        width = 225,
        height = 52,
        x = x,
        y = -66,
    })
    local titleLabel = UI:CreateLabel(card, {
        kind = "muted",
        text = title,
        x = 10,
        y = -7,
        width = 205,
        wrap = false,
    })
    local valueLabel = UI:CreateLabel(card, {
        kind = "value",
        text = L.WM_DG_STAT_EMPTY,
        x = 10,
        y = -25,
        width = 205,
        wrap = false,
    })
    return card, titleLabel, valueLabel
end

local function SetEmptyText(list, text)
    if list and list.empty and type(list.empty.SetText) == "function" then
        pcall(list.empty.SetText, list.empty, tostring(text or ""))
    end
end

local function StyleText(label, kind)
    if UI and type(UI.StyleText) == "function" and label then
        pcall(UI.StyleText, UI, label, kind or "muted")
    end
end

function Views.CreateProgress(page, ctx)
    Dungeon:EnsureCatalog()
    local panel = {
        ctx = ctx,
        mode = "bosses",
        tab = "lockouts",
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

    -- SavedInstances-inspired top tab bar ---------------------------------------
    panel.tabButtons = UI:CreateTabs(page, {
        x = 0,
        y = 0,
        height = 24,
        gap = 4,
        tabs = {
            { id = "lockouts", label = L.WM_DG_TRACKER_TAB_LOCKOUTS },
            { id = "currencies", label = L.WM_DG_TRACKER_TAB_CURRENCIES },
            { id = "weekly", label = L.WM_DG_TRACKER_TAB_WEEKLY },
            { id = "instance", label = L.WM_DG_TRACKER_TAB_INSTANCE },
        },
        onSelect = function(id)
            panel.tab = id or "lockouts"
            panel:Refresh()
        end,
    })

    -- Tracker utility strip: account summary on the left, tab-specific controls
    -- and a manual refresh on the right. Keeping it below the tab row prevents
    -- the summary/buttons from colliding with each other or with the view tabs.
    panel.headerBar = UI:CreatePanel(page, {
        variant = "transparent",
        width = 948,
        height = 24,
        point = "TOPLEFT",
        relativeTo = page,
        relativePoint = "TOPLEFT",
        x = 0,
        y = -30,
    })
    local headerBar = panel.headerBar

    panel.trackerSummaryHolder = UI:CreatePanel(headerBar, {
        variant = "transparent",
        width = 530,
        height = 24,
        point = "LEFT",
        relativePoint = "LEFT",
        x = 0,
        y = 0,
    })
    if panel.trackerSummaryHolder.EnableMouse then
        pcall(panel.trackerSummaryHolder.EnableMouse, panel.trackerSummaryHolder, true)
    end
    panel.trackerSummary = UI:CreateLabel(panel.trackerSummaryHolder, {
        kind = "muted",
        text = "",
        point = "LEFT",
        relativePoint = "LEFT",
        x = 0,
        y = 0,
        width = 530,
        align = "left",
        wrap = false,
    })
    AttachTooltip(panel.trackerSummaryHolder, function()
        local spec = TrackerResult("BuildAccountTooltip", TrackerOption("showExpired"))
        return type(spec) == "table" and spec or nil
    end)

    panel.refreshButton = UI:CreateButton(headerBar, {
        text = L.WM_DG_TRACKER_REFRESH,
        width = 72,
        height = 24,
        point = "TOPRIGHT",
        relativeTo = headerBar,
        relativePoint = "TOPRIGHT",
        x = -8,
        y = 0,
        onClick = function()
            panel:Refresh()
        end,
    })
    AttachTooltip(panel.refreshButton, {
        title = L.WM_DG_TRACKER_REFRESH,
        description = L.WM_DG_TRACKER_REFRESH_TIP,
        width = 320,
    })

    panel.showExpiredCheckbox = UI:CreateCheckbox(headerBar, {
        size = 20,
        text = L.WM_DG_TRACKER_SHOW_EXPIRED,
        labelWidth = 108,
        point = "RIGHT",
        relativePoint = "RIGHT",
        x = -204,
        y = 0,
        checked = TrackerOption("showExpired"),
        onChange = function(checked)
            TrackerResult("SetOption", "showExpired", checked)
            panel:Refresh()
        end,
    })
    AttachTooltip(panel.showExpiredCheckbox, {
        title = L.WM_DG_TRACKER_SHOW_EXPIRED,
        description = L.WM_DG_TRACKER_SHOW_EXPIRED_TIP,
        width = 320,
    })

    panel.favoriteButton = UI:CreateButton(headerBar, {
        text = L.WM_DG_TRACKER_FAVORITE,
        width = 148,
        height = 24,
        point = "TOPRIGHT",
        relativeTo = headerBar,
        relativePoint = "TOPRIGHT",
        x = -234,
        y = 0,
        onClick = function()
            panel:ToggleFavoriteSelected()
        end,
    })
    AttachTooltip(panel.favoriteButton, {
        title = L.WM_DG_TRACKER_FAVORITE,
        description = L.WM_DG_TRACKER_FAVORITE_TIP,
        width = 360,
    })

    panel.currencyConfigButton = UI:CreateButton(headerBar, {
        text = L.WM_DG_TRACKER_CONFIG_CURRENCIES,
        width = 158,
        height = 24,
        point = "TOPRIGHT",
        relativeTo = headerBar,
        relativePoint = "TOPRIGHT",
        x = -90,
        y = 0,
        onClick = function()
            panel:OpenCurrencyConfig()
        end,
    })
    AttachTooltip(panel.currencyConfigButton, {
        title = L.WM_DG_TRACKER_CONFIG_CURRENCIES,
        description = L.WM_DG_TRACKER_CONFIG_CURRENCIES_TIP,
        width = 340,
    })

    panel.showBonusRollsCheckbox = UI:CreateCheckbox(headerBar, {
        size = 20,
        text = L.WM_DG_TRACKER_SHOW_BONUS,
        labelWidth = 136,
        point = "RIGHT",
        relativePoint = "RIGHT",
        x = -232,
        y = 0,
        checked = TrackerOption("showBonusRolls"),
        onChange = function(checked)
            TrackerResult("SetOption", "showBonusRolls", checked)
            panel:Refresh()
        end,
    })
    AttachTooltip(panel.showBonusRollsCheckbox, {
        title = L.WM_DG_TRACKER_SHOW_BONUS,
        description = L.WM_DG_TRACKER_SHOW_BONUS_TIP,
        width = 330,
    })

    -- Existing current-instance controls ---------------------------------------
    local instanceItems = BuildInstanceItems()
    panel.instanceItems = instanceItems
    local selected = Dungeon:GetSelectedInstance(ctx.module)
    local selectedValue = selected and tostring(selected.id) or ""

    local instanceDropdown = UI:CreateDropdown(page, {
        width = 232,
        height = 24,
        x = 0,
        y = -66,
        maxHeight = 260,
        items = instanceItems,
        onChange = function(value)
            panel.selectedID = tonumber(value)
            if panel.selectedID then
                Dungeon:SetSelectedInstance(ctx.module, panel.selectedID)
            end
            panel:Refresh()
        end,
    })
    if selectedValue ~= "" then
        instanceDropdown:SetValue(selectedValue, InstanceText(instanceItems, selectedValue))
    end
    panel.instanceDropdown = instanceDropdown

    local modeDropdown = UI:CreateDropdown(page, {
        width = 152,
        height = 24,
        x = 240,
        y = -66,
        items = {
            { value = "bosses", text = L.WM_DG_PROGRESS_MODE_BOSSES },
            { value = "achievements", text = L.WM_DG_PROGRESS_MODE_ACHIEVEMENTS },
            { value = "reputation", text = L.WM_DG_PROGRESS_MODE_REPUTATION },
        },
        onChange = function(value)
            panel.mode = value or "bosses"
            panel:Refresh()
        end,
    })
    modeDropdown:SetValue("bosses", L.WM_DG_PROGRESS_MODE_BOSSES)
    panel.modeDropdown = modeDropdown

    panel.countLabel = UI:CreateLabel(page, {
        kind = "muted",
        text = "",
        x = 402,
        y = -71,
        width = 522,
        align = "right",
        wrap = false,
    })

    local statBossCard, _, statBoss = CreateStatCard(page, 1, L.WM_DG_STAT_BOSSES)
    local statLootCard, _, statLoot = CreateStatCard(page, 2, L.WM_DG_STAT_COLLECTION)
    local statAchCard, _, statAch = CreateStatCard(page, 3, L.WM_DG_STAT_ACHIEVEMENTS)
    local statRepCard, _, statRep = CreateStatCard(page, 4, L.WM_DG_STAT_REPUTATIONS)
    panel.statCards = { statBossCard, statLootCard, statAchCard, statRepCard }
    panel.statBoss = statBoss
    panel.statLoot = statLoot
    panel.statAch = statAch
    panel.statRep = statRep

    local listPanel = UI:CreatePanel(page, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 0, -34 },
            { "BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0 },
        },
    })
    panel.listPanel = listPanel

    local function ToggleFavoriteRow(instanceID, name)
        TrackerResult("ToggleFavorite", instanceID, name)
        panel:Refresh()
    end

    local function OpenInstanceRoute(instanceID)
        local instance = tonumber(instanceID) and Dungeon:GetInstance(tonumber(instanceID)) or nil
        if not instance then
            return
        end
        Dungeon:SetSelectedInstance(ctx.module, instance.id)
        if Views.OpenSubtab then
            Views.OpenSubtab(ctx, "dungeon.route")
        end
        RequestRefresh()
    end

    local function PlaceLeft(label, x, width)
        if not label then return end
        label:ClearAllPoints()
        label:SetPoint("LEFT", label:GetParent(), "LEFT", x, 0)
        label:SetWidth(width)
    end

    local function PlaceRight(label, xFromRight, width)
        if not label then return end
        label:ClearAllPoints()
        label:SetPoint("RIGHT", label:GetParent(), "RIGHT", -xFromRight, 0)
        label:SetWidth(width)
    end

    -- Shared virtual list used by every progress tab ----------------------------
    panel.listView = UI:CreateList(listPanel, {
        virtual = true,
        rowHeight = 42,
        rowWidth = 924,
        rightInset = 24,
        emptyText = L.WM_DG_TRACKER_EMPTY_LOCKOUTS,
        emptyX = 6,
        emptyY = -16,
        emptyWidth = 880,
        onSelect = function(entry)
            if not entry then
                return
            end
            if entry.kind == "lockout" then
                if entry.instanceId then
                    OpenInstanceRoute(entry.instanceId)
                end
            elseif entry.kind == "boss" and entry.instance then
                Dungeon:SetSelectedInstance(ctx.module, entry.instance.id)
                Dungeon:SetSelectedBossIndex(ctx.module, entry.instance, entry.bossIndex)
                Dungeon:SetFocusIndex(ctx.module, entry.instance, entry.bossIndex)
                if Views.OpenSubtab then
                    Views.OpenSubtab(ctx, "dungeon.route")
                end
                RequestRefresh()
            end
        end,
        onBind = function(row, entry)
            if not row.nameLabel then
                row.nameLabel = UI:CreateLabel(row, {
                    kind = "value",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 8,
                    y = 0,
                    width = 276,
                    wrap = false,
                })
                row.metaLabel = UI:CreateLabel(row, {
                    kind = "muted",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 292,
                    y = 0,
                    width = 356,
                    wrap = false,
                })
                row.statusLabel = UI:CreateLabel(row, {
                    kind = "muted",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 654,
                    y = 0,
                    width = 166,
                    align = "right",
                    wrap = false,
                })
                row.routeButton = UI:CreateButton(row, {
                    text = L.WM_DG_BTN_ROUTE,
                    width = 60,
                    height = 20,
                    variant = "default",
                    point = "RIGHT",
                    relativeTo = row,
                    relativePoint = "RIGHT",
                    x = -8,
                    y = 0,
                    onClick = function()
                        local bound = row.entry
                        if bound and bound.kind == "boss" and bound.instance then
                            Dungeon:SetSelectedInstance(ctx.module, bound.instance.id)
                            Dungeon:SetSelectedBossIndex(ctx.module, bound.instance, bound.bossIndex)
                            Dungeon:SetFocusIndex(ctx.module, bound.instance, bound.bossIndex)
                            if Views.OpenSubtab then
                                Views.OpenSubtab(ctx, "dungeon.route")
                            end
                            RequestRefresh()
                        end
                    end,
                })
                AttachTooltip(row.routeButton, {
                    title = L.WM_DG_BTN_ROUTE,
                    description = L.WM_DG_TRACKER_ROUTE_TIP,
                    width = 280,
                })
                row.linkButton = UI:CreateButton(row, {
                    text = L.WM_DG_TRACKER_LINK_BTN,
                    width = 46,
                    height = 20,
                    variant = "default",
                    point = "RIGHT",
                    relativeTo = row,
                    relativePoint = "RIGHT",
                    x = -8,
                    y = 0,
                    onClick = function()
                        local bound = row.entry
                        if bound and bound.kind == "lockout" then
                            local fallback = string.format(L.WM_DG_TRACKER_LINK_FALLBACK_FMT,
                                tostring(bound.name or ""), tostring(bound.difficultyName or ""))
                            TrackerResult("InsertChatLink",
                                bound.lockout and bound.lockout.link, fallback)
                        end
                    end,
                })
                AttachTooltip(row.linkButton, {
                    title = L.WM_DG_TRACKER_LINK_BTN,
                    description = L.WM_DG_TRACKER_TOOLTIP_LINK_FOOTER,
                    width = 340,
                })
                row.favButton = UI:CreateButton(row, {
                    text = "☆",
                    width = 24,
                    height = 20,
                    variant = "default",
                    point = "RIGHT",
                    relativeTo = row,
                    relativePoint = "RIGHT",
                    x = -58,
                    y = 0,
                    onClick = function()
                        local bound = row.entry
                        if bound and bound.kind == "lockout" then
                            ToggleFavoriteRow(bound.instanceId, bound.name)
                        end
                    end,
                })
                AttachTooltip(row.favButton, function()
                    local bound = row.entry
                    local favorite = bound and bound.favorite == true
                    return {
                        title = favorite and L.WM_DG_TRACKER_UNFAVORITE or L.WM_DG_TRACKER_FAVORITE,
                        description = L.WM_DG_TRACKER_FAVORITE_TIP,
                        width = 340,
                    }
                end)
                for _, button in ipairs({ row.routeButton, row.linkButton, row.favButton }) do
                    if button and button.SetFrameLevel then
                        pcall(button.SetFrameLevel, button, (row:GetFrameLevel() or 1) + 2)
                    end
                end
                if UI and type(UI.AttachTooltip) == "function" then
                    pcall(UI.AttachTooltip, UI, row, function()
                        return panel:GetRowTooltip(row)
                    end)
                end
            end
            row.entry = entry
            if not entry then
                SetText(row.nameLabel, "")
                SetText(row.metaLabel, "")
                SetText(row.statusLabel, "")
                SetShown(row.routeButton, false)
                SetShown(row.linkButton, false)
                SetShown(row.favButton, false)
                return
            end
            local kind = entry.kind
            if kind == "lockout" then
                SetShown(row.routeButton, false)
                SetShown(row.linkButton, not entry.shopping and entry.lockout ~= nil)
                SetShown(row.favButton, true)
                row.linkButton:SetPoint("RIGHT", row, "RIGHT", -8, 0)
                row.favButton:SetPoint("RIGHT", row, "RIGHT", -58, 0)
                PlaceLeft(row.nameLabel, 8, 240)
                PlaceLeft(row.metaLabel, 260, 408)
                PlaceRight(row.statusLabel, 90, 150)
                row.statusLabel:SetJustifyH("RIGHT")
                StyleText(row.nameLabel, "value")
                StyleText(row.metaLabel, "muted")
                SetText(row.nameLabel, entry.name or "")
                if entry.shopping then
                    SetText(row.metaLabel, L.WM_DG_TRACKER_TOOLTIP_SHOPPING)
                    SetText(row.statusLabel, "")
                    SetShown(row.statusLabel, false)
                    row.favButton:SetLabel("★")
                else
                    local charText = TrackerResult("CharacterName", entry.character, true) or ""
                    local diff = entry.difficultyName or ""
                    SetText(row.metaLabel, diff ~= "" and (charText .. " · " .. diff) or charText)
                    SetText(row.statusLabel, entry.statusText or "")
                    StyleText(row.statusLabel, entry.statusColor or "muted")
                    SetShown(row.statusLabel, true)
                    row.favButton:SetLabel(entry.favorite and "★" or "☆")
                end
            elseif kind == "currency" then
                SetShown(row.routeButton, false)
                SetShown(row.linkButton, false)
                SetShown(row.favButton, false)
                SetShown(row.statusLabel, false)
                PlaceLeft(row.nameLabel, 8, 230)
                PlaceLeft(row.metaLabel, 246, 670)
                StyleText(row.nameLabel, "value")
                StyleText(row.metaLabel, "muted")
                SetText(row.nameLabel, entry.name or "")
                SetText(row.metaLabel, entry.summary or "")
                SetText(row.statusLabel, "")
            elseif kind == "weekly" then
                SetShown(row.routeButton, false)
                SetShown(row.linkButton, false)
                SetShown(row.favButton, false)
                SetShown(row.statusLabel, false)
                PlaceLeft(row.nameLabel, 8, 238)
                PlaceLeft(row.metaLabel, 254, 662)
                StyleText(row.nameLabel, "value")
                StyleText(row.metaLabel, "muted")
                SetText(row.nameLabel, entry.name or "")
                SetText(row.metaLabel, entry.summary or "")
                SetText(row.statusLabel, "")
            else
                -- Existing current-instance boss / achievement / reputation rows
                SetShown(row.linkButton, false)
                SetShown(row.favButton, false)
                PlaceLeft(row.nameLabel, 8, 276)
                PlaceLeft(row.metaLabel, 292, 356)
                PlaceLeft(row.statusLabel, 654, 166)
                row.statusLabel:SetJustifyH("RIGHT")
                if kind == "boss" then
                    local instance = entry.instance
                    local boss = entry.boss
                    local killed = panel.killSummary and panel.killSummary.defeated[entry.bossIndex] ~= nil
                        or false
                    local current = entry.bossIndex == panel.focus
                    local lootCollected, lootTotal = Dungeon:GetBossLootStats(instance, entry.bossIndex)
                    local achDone, achTotal = Dungeon:GetBossAchievementStats(instance, entry.bossIndex, false)
                    SetText(row.nameLabel, tostring(entry.bossIndex) .. ". " .. tostring(boss and boss.name or ""))
                    SetText(row.metaLabel, string.format(L.WM_DG_BOSS_ROW_STATS_FMT,
                        lootCollected, lootTotal, achDone, achTotal))
                    local statusText
                    if killed then
                        statusText = L.WM_DG_STATUS_KILLED
                    elseif current then
                        statusText = L.WM_DG_STATUS_CURRENT
                    else
                        statusText = L.WM_DG_STATUS_PENDING
                    end
                    if Dungeon:IsBossOptional(instance, entry.bossIndex) then
                        statusText = statusText .. " · " .. L.WM_DG_OPTIONAL
                    end
                    SetText(row.statusLabel, statusText)
                    StyleText(row.statusLabel, killed and "good" or (current and "warn" or "muted"))
                    StyleText(row.nameLabel, "value")
                    StyleText(row.metaLabel, "muted")
                    SetShown(row.routeButton, true)
                elseif kind == "achievement" then
                    local info = entry.info or {}
                    SetText(row.nameLabel, info.name or "")
                    SetText(row.metaLabel, string.format(L.WM_DG_ACH_POINTS_FMT, tonumber(info.points) or 0))
                    SetText(row.statusLabel, info.completed and L.WM_DG_ACH_DONE or L.WM_DG_ACH_TODO)
                    StyleText(row.statusLabel, info.completed and "good" or "muted")
                    StyleText(row.nameLabel, "value")
                    StyleText(row.metaLabel, "muted")
                    SetShown(row.routeButton, false)
                elseif kind == "reputation" then
                    local rep = entry.rep or {}
                    SetText(row.nameLabel, rep.name or "")
                    local parts = {}
                    local reaction = ReactionName(rep.reaction)
                    if reaction then
                        parts[#parts + 1] = reaction
                    end
                    if rep.paragon and rep.paragonCurrent and rep.paragonThreshold
                        and rep.paragonThreshold > 0 then
                        parts[#parts + 1] = string.format(L.WM_DG_REP_PARAGON_FMT,
                            math.floor(rep.paragonCurrent), math.floor(rep.paragonThreshold))
                    elseif rep.nextThreshold and rep.nextThreshold > 0 then
                        parts[#parts + 1] = string.format(L.WM_DG_REP_STANDING_FMT,
                            math.floor(rep.standing or 0), math.floor(rep.nextThreshold))
                    end
                    SetText(row.metaLabel, table.concat(parts, " · "))
                    SetText(row.statusLabel, rep.accountWide and L.WM_DG_REP_ACCOUNT_WIDE or "")
                    StyleText(row.statusLabel, rep.accountWide and "good" or "muted")
                    StyleText(row.nameLabel, "value")
                    StyleText(row.metaLabel, "muted")
                    SetShown(row.routeButton, false)
                else
                    SetText(row.nameLabel, "")
                    SetText(row.metaLabel, "")
                    SetText(row.statusLabel, "")
                    SetShown(row.routeButton, false)
                end
            end
        end,
    })

    function panel:GetRowTooltip(row)
        local entry = row and row.entry
        if not entry then
            return nil
        end
        if entry.kind == "lockout" then
            return TrackerResult("BuildLockoutTooltip", entry)
        elseif entry.kind == "currency" then
            return entry.tooltipSpec
        elseif entry.kind == "weekly" then
            return TrackerResult("BuildWeeklyTooltip", entry)
        end
        return nil
    end

    function panel:GetSelectedInstance()
        local id = self.selectedID
        if id then
            return Dungeon:GetInstance(id)
        end
        return Dungeon:GetSelectedInstance(ctx.module)
    end

    function panel:ToggleFavoriteSelected()
        local instance = self:GetSelectedInstance()
        if not instance then
            return
        end
        TrackerResult("ToggleFavorite", instance.id, instance.name)
        self:Refresh()
    end

    function panel:RefreshCurrencyConfig()
        local frame = self.currencyConfigFrame
        if not frame or not frame.checks then
            return
        end
        for key, checkbox in pairs(frame.checks) do
            local def = ns.TrackerData and ns.TrackerData.CurrencyDef(key) or nil
            if checkbox and def then
                checkbox:SetChecked(TrackerResult("IsCurrencyVisible", def) == true)
            end
        end
    end

    function panel:OpenCurrencyConfig()
        if type(Tracker) ~= "table" then
            return nil
        end
        if not self.currencyConfigFrame then
            local frame = UI:CreatePopupWindow({
                name = "WarbandMateDungeonCurrencyConfig",
                title = L.WM_DG_TRACKER_CURRENCY_CONFIG_TITLE,
                width = 480,
                height = 430,
            })
            frame.checks = {}
            UI:CreateLabel(frame, {
                kind = "secondary",
                text = L.WM_DG_TRACKER_CURRENCY_CONFIG_DESC,
                x = 20,
                y = -42,
                width = 440,
                wrap = true,
            })
            local defs = (ns.TrackerData and ns.TrackerData.currencies) or {}
            for index, def in ipairs(defs) do
                local col = math.floor((index - 1) / 9)
                local row = (index - 1) % 9
                local fallbackName = ns.isZh and (def.zh or def.en) or (def.en or def.zh)
                local checkbox = UI:CreateCheckbox(frame, {
                    size = 20,
                    text = TrackerResult("GetCurrencyName", def) or tostring(fallbackName or def.key or ""),
                    labelWidth = 190,
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = 20 + col * 224,
                    y = -112 - row * 28,
                    checked = TrackerResult("IsCurrencyVisible", def) == true,
                    onChange = function(checked)
                        TrackerResult("SetCurrencyVisible", def.key, checked)
                        if panel.tab == "currencies" then
                            panel:Refresh()
                        end
                    end,
                })
                frame.checks[def.key] = checkbox
            end
            UI:CreateButton(frame, {
                text = L.WM_DG_TRACKER_CURRENCY_CONFIG_CLOSE,
                width = 96,
                height = 24,
                point = "BOTTOMRIGHT",
                relativeTo = frame,
                relativePoint = "BOTTOMRIGHT",
                x = -16,
                y = 18,
                onClick = function()
                    frame:Hide()
                end,
            })
            frame:Hide()
            self.currencyConfigFrame = frame
        end
        self:RefreshCurrencyConfig()
        self.currencyConfigFrame:Show()
        if self.currencyConfigFrame.Raise then
            pcall(self.currencyConfigFrame.Raise, self.currencyConfigFrame)
        end
        return self.currencyConfigFrame
    end

    function panel:ApplyLayout()
        local offset = self.toolbarVisible and 34 or 0
        local tab = self.tab or "lockouts"
        if self.tabButtons then
            local firstButton = self.tabButtons.lockouts
            if firstButton then
                firstButton:ClearAllPoints()
                firstButton:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -offset)
            end
            if type(UI.HighlightSubTabButtons) == "function" then
                pcall(UI.HighlightSubTabButtons, self.tabButtons, tab)
            end
        end
        local listTop = offset + 62
        local function placePage(frame, point, x, y)
            if not frame then return end
            frame:ClearAllPoints()
            frame:SetPoint(point or "TOPLEFT", page, point or "TOPLEFT", x, y)
        end
        if self.headerBar then
            self.headerBar:ClearAllPoints()
            self.headerBar:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -(offset + 30))
        end
        if tab == "instance" then
            listTop = offset + 126
            placePage(self.instanceDropdown, "TOPLEFT", 0, -(offset + 32))
            placePage(self.modeDropdown, "TOPLEFT", 240, -(offset + 32))
            placePage(self.countLabel, "TOPLEFT", 402, -(offset + 37))
            for index, card in ipairs(self.statCards or {}) do
                placePage(card, "TOPLEFT", (index - 1) * 233, -(offset + 64))
            end
        end
        if self.listPanel then
            self.listPanel:ClearAllPoints()
            self.listPanel:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -listTop)
            self.listPanel:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
        end
    end
    panel.ApplyToolbarLayout = panel.ApplyLayout

    function panel:UpdateHeaderVisibility()
        local tab = self.tab or "lockouts"
        local trackerTab = tab ~= "instance"
        SetShown(self.headerBar, trackerTab)
        SetShown(self.trackerSummaryHolder, trackerTab)
        SetShown(self.refreshButton, trackerTab)
        SetShown(self.showExpiredCheckbox, tab == "lockouts")
        SetShown(self.favoriteButton, tab == "lockouts")
        SetShown(self.currencyConfigButton, tab == "currencies")
        SetShown(self.showBonusRollsCheckbox, tab == "weekly")
        local isInstance = tab == "instance"
        SetShown(self.instanceDropdown, isInstance)
        SetShown(self.modeDropdown, isInstance)
        SetShown(self.countLabel, isInstance)
        for _, card in ipairs(self.statCards or {}) do
            SetShown(card, isInstance)
        end
    end

    local function RefreshInstanceTab(panelSelf)
        local self = panelSelf
        self.killSummary = nil
        local instance = self:GetSelectedInstance()
        if instance then
            self.selectedID = instance.id
            self.instanceDropdown:SetValue(tostring(instance.id),
                InstanceText(self.instanceItems, tostring(instance.id)))
        end
        local reps = Dungeon:GetReputationList()
        SetText(self.statRep, string.format(L.WM_DG_REP_COUNT_FMT, #reps))
        local entries = {}
        if self.mode == "reputation" then
            if self.instanceDropdown and type(self.instanceDropdown.SetEnabled) == "function" then
                self.instanceDropdown:SetEnabled(false)
            end
            SetText(self.statBoss, L.WM_DG_STAT_EMPTY)
            SetText(self.statLoot, L.WM_DG_STAT_EMPTY)
            SetText(self.statAch, L.WM_DG_STAT_EMPTY)
            for index, rep in ipairs(reps) do
                entries[#entries + 1] = {
                    key = "rep:" .. tostring(rep.factionID or index) .. ":" .. tostring(index),
                    kind = "reputation",
                    rep = rep,
                }
            end
            SetEmptyText(self.listView, #reps == 0 and L.WM_DG_REP_EMPTY or L.WM_DG_EMPTY_PROGRESS)
            SetText(self.countLabel, string.format(L.WM_DG_REP_SCOPE_FMT or L.WM_DG_REP_COUNT_FMT, #reps))
            self.listView:SetData(entries)
            return
        end
        if self.instanceDropdown and type(self.instanceDropdown.SetEnabled) == "function" then
            self.instanceDropdown:SetEnabled(true)
        end
        if not instance then
            SetText(self.statBoss, L.WM_DG_STAT_EMPTY)
            SetText(self.statLoot, L.WM_DG_STAT_EMPTY)
            SetText(self.statAch, L.WM_DG_STAT_EMPTY)
            SetText(self.countLabel, L.WM_DG_EMPTY_PROGRESS)
            SetEmptyText(self.listView, L.WM_DG_EMPTY_PROGRESS)
            self.listView:SetData({})
            return
        end
        Dungeon.PrepareBossKeys(instance)
        local difficultyKey = Dungeon:GetSelectedDifficultyKey(ctx.module, instance)
        local killSummary = Dungeon:GetDifficultyKillSummary(ctx.module, instance, difficultyKey)
        self.killSummary = killSummary
        local defeated, bossTotal = killSummary.killedCount, killSummary.total
        local lootCollected, lootTotal = Dungeon:GetInstanceCollectionStats(instance)
        local achievements = Dungeon:GetInstanceAchievements(instance)
        local achDone = 0
        for _, info in ipairs(achievements) do
            if info.completed then
                achDone = achDone + 1
            end
        end
        SetText(self.statBoss, string.format("%d/%d", defeated, bossTotal))
        SetText(self.statLoot, string.format("%d/%d", lootCollected, lootTotal))
        SetText(self.statAch, string.format("%d/%d", achDone, #achievements))
        SetText(self.countLabel, instance.name or "")
        SetEmptyText(self.listView, L.WM_DG_EMPTY_PROGRESS)
        if self.mode == "achievements" then
            for _, info in ipairs(achievements) do
                entries[#entries + 1] = {
                    key = "ach:" .. tostring(info.id),
                    kind = "achievement",
                    info = info,
                }
            end
        else
            self.focus = Dungeon:GetFocusIndex(ctx.module, instance)
            for index, boss in ipairs(instance.bosses or {}) do
                entries[#entries + 1] = {
                    key = "boss:" .. tostring(instance.id) .. ":" .. tostring(index),
                    kind = "boss",
                    instance = instance,
                    boss = boss,
                    bossIndex = index,
                }
            end
        end
        self.listView:SetData(entries)
    end

    function panel:Refresh()
        local toolbarEnabled = not (ns.Toolbar and ns.Toolbar.IsEnabled
            and not ns.Toolbar.IsEnabled(ctx.module))
        if toolbarEnabled ~= self.toolbarVisible then
            self.toolbarVisible = toolbarEnabled
        end
        if self.toolbar then
            self.toolbar:Refresh()
        end
        if self.toolbar and self.toolbar.frame then
            SetShown(self.toolbar.frame, self.toolbarVisible)
        end
        self:ApplyLayout()
        self:UpdateHeaderVisibility()
        local tab = self.tab or "lockouts"
        if tab == "instance" then
            RefreshInstanceTab(self)
            return
        end
        TrackerResult("RecordCurrent")
        local chars = TrackerRows("GetCharacters")
        if tab == "lockouts" then
            local showExpired = TrackerOption("showExpired")
            local rows = TrackerRows("GetLockoutRows", showExpired)
            SetEmptyText(self.listView, L.WM_DG_TRACKER_EMPTY_LOCKOUTS)
            self.listView:SetData(rows)
            SetText(self.trackerSummary, string.format(L.WM_DG_TRACKER_SUMMARY_LOCKOUTS_FMT,
                #chars, #rows))
            if self.showExpiredCheckbox then
                self.showExpiredCheckbox:SetChecked(showExpired)
            end
            local selectedInstance = self:GetSelectedInstance()
            local favorite = selectedInstance
                and TrackerResult("IsFavorite", selectedInstance.id, selectedInstance.name) == true
                or false
            if self.favoriteButton then
                self.favoriteButton:SetLabel(favorite and L.WM_DG_TRACKER_UNFAVORITE or L.WM_DG_TRACKER_FAVORITE)
                self.favoriteButton:SetEnabled(selectedInstance ~= nil)
            end
        elseif tab == "currencies" then
            local rows = TrackerRows("GetCurrencyRows")
            SetEmptyText(self.listView, L.WM_DG_TRACKER_EMPTY_CURRENCIES)
            self.listView:SetData(rows)
            SetText(self.trackerSummary, string.format(L.WM_DG_TRACKER_SUMMARY_CHARS_FMT,
                #chars, #rows))
        elseif tab == "weekly" then
            local showBonus = TrackerOption("showBonusRolls")
            local rows = TrackerRows("GetWeeklyRows", showBonus)
            SetEmptyText(self.listView, L.WM_DG_TRACKER_EMPTY_WEEKLY)
            self.listView:SetData(rows)
            SetText(self.trackerSummary, string.format(L.WM_DG_TRACKER_SUMMARY_WEEKLY_FMT,
                #chars, #rows))
            if self.showBonusRollsCheckbox then
                self.showBonusRollsCheckbox:SetChecked(showBonus)
            end
        end
    end

    panel:ApplyLayout()
    panel:UpdateHeaderVisibility()
    panel:Refresh()
    page.__wmRefresh = function()
        panel:Refresh()
    end
    return panel
end

function Views.RefreshProgress(page, ctx)
    if page and page.__wmRefresh then
        page.__wmRefresh()
    end
end
