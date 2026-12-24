local addonName, ns = ...

local L = ns.L
local Delves = ns.Delves
local UI = WarbandMateAPI and WarbandMateAPI:GetUI() or ns.UI

local DelvesView = {}
ns.DelvesView = DelvesView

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
    if UI and type(UI.StyleText) == "function" and label then
        pcall(UI.StyleText, UI, label, kind or "muted")
    end
end

local function EnableButton(button, enabled)
    if button and type(button.SetEnabled) == "function" then
        pcall(button.SetEnabled, button, enabled and true or false)
    end
end

local function RequestRefresh()
    if WarbandMateAPI and type(WarbandMateAPI.RequestRefresh) == "function" then
        pcall(WarbandMateAPI.RequestRefresh, WarbandMateAPI)
    end
end

local function PrintMessage(ctx, message)
    if type(message) ~= "string" or message == "" then
        return
    end
    if ctx and type(ctx.Print) == "function" then
        pcall(ctx.Print, ctx, message)
    elseif WarbandMateAPI and type(WarbandMateAPI.Print) == "function" then
        pcall(WarbandMateAPI.Print, WarbandMateAPI, message)
    end
end

local function DelveKey(entry)
    return tostring(entry.zoneID or 0) .. ":" .. tostring(entry.areaPoiID or 0) .. ":" .. tostring(entry.name or "")
end

local function InCombat()
    local fn = rawget(_G, "InCombatLockdown")
    if type(fn) ~= "function" then
        return false
    end
    local ok, value = pcall(fn)
    return ok and value == true
end

function DelvesView.Create(page, ctx)
    if not Delves then
        UI:CreateLabel(page, {
            kind = "muted",
            text = L.WM_DG_DELVES_EMPTY,
            x = 0,
            y = 0,
            width = 440,
        })
        return
    end

    local state = {
        ctx = ctx,
        selectedID = nil,
        selected = nil,
        bountifulOnly = false,
        delves = {},
        allDelves = {},
    }
    page.delvesState = state

    -- Left column: delve list -------------------------------------------------
    local left = UI:CreatePanel(page, {
        variant = "transparent",
        width = 468,
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 0, 0 },
            { "BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0 },
        },
    })
    state.leftPanel = left

    state.headerBar = UI:CreateSectionBar(left, {
        title = L.WM_DG_DELVES_TITLE,
        stat = "",
        width = 276,
        x = 0,
        y = 0,
    })
    state.title = state.headerBar.title
    state.countLabel = state.headerBar.stat

    local headerControls = UI:CreateToolbar(left, {
        width = 176,
        height = 24,
        point = "TOPRIGHT",
        relativeTo = left,
        relativePoint = "TOPRIGHT",
        x = -8,
        y = 0,
    })
    state.headerControls = headerControls

    state.refreshButton = UI:CreateButton(headerControls, {
        text = L.WM_DG_DELVES_REFRESH,
        width = 62,
        height = 22,
        variant = "default",
        point = "RIGHT",
        relativeTo = headerControls,
        relativePoint = "RIGHT",
        x = 0,
        y = 0,
        onClick = function()
            state:Refresh(true)
            RequestRefresh()
        end,
    })
    if type(UI.AttachTooltip) == "function" then
        UI:AttachTooltip(state.refreshButton, function()
            return {
                title = L.WM_DG_DELVES_REFRESH_TIP,
                description = L.WM_DG_DELVES_REFRESH_TIP_DESC,
                width = 260,
            }
        end)
    end

    state.bountifulOnlyCheckbox = UI:CreateCheckbox(headerControls, {
        size = 18,
        text = L.WM_DG_DELVES_BOUNTIFUL_ONLY,
        labelWidth = 80,
        checked = false,
        point = "LEFT",
        relativeTo = headerControls,
        relativePoint = "LEFT",
        x = 0,
        y = 0,
        onChange = function(checked)
            state.bountifulOnly = checked and true or false
            state:Refresh(false)
        end,
    })
    if type(UI.AttachTooltip) == "function" then
        UI:AttachTooltip(state.bountifulOnlyCheckbox, function()
            return {
                title = L.WM_DG_DELVES_BOUNTIFUL_TIP,
                description = L.WM_DG_DELVES_BOUNTIFUL_TIP_DESC,
                width = 250,
            }
        end)
    end

    local listHolder = UI:CreatePanel(left, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", left, "TOPLEFT", 0, -32 },
            { "BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, 0 },
        },
    })
    state.listHolder = listHolder

    state.list = UI:CreateList(listHolder, {
        name = "dungeon.delves.list",
        rowHeight = 46,
        rowWidth = 444,
        rightInset = 20,
        emptyText = L.WM_DG_DELVES_EMPTY,
        emptyX = 6,
        emptyY = -10,
        emptyWidth = 420,
        onSelect = function(entry)
            if not entry then
                return
            end
            state.selectedID = entry._key
            state.selected = entry._source
            state:UpdateDetails()
        end,
        onBind = function(row, entry)
            if not row.nameLabel then
                row.icon = UI:CreateIcon(row, {
                    size = 24,
                    point = "TOPLEFT",
                    relativePoint = "TOPLEFT",
                    x = 8,
                    y = -11,
                })
                row.nameLabel = UI:CreateLabel(row, {
                    kind = "bodyStrong",
                    color = "value",
                    x = 40,
                    y = -7,
                    width = 268,
                    wrap = false,
                })
                row.metaLabel = UI:CreateLabel(row, {
                    kind = "secondary",
                    color = "muted",
                    x = 40,
                    y = -25,
                    width = 280,
                    wrap = false,
                })
                row.statusLabel = UI:CreateLabel(row, {
                    kind = "secondary",
                    color = "muted",
                    point = "TOPRIGHT",
                    relativeTo = row,
                    relativePoint = "TOPRIGHT",
                    x = -8,
                    y = -9,
                    width = 112,
                    align = "right",
                    wrap = false,
                })
                if type(UI.AttachTooltip) == "function" then
                    UI:AttachTooltip(row, function()
                        local active = row._entry
                        if not active then
                            return nil
                        end
                        local fields = {}
                        local zoneName = active.zoneName
                        if type(zoneName) == "string" and zoneName ~= "" then
                            fields[#fields + 1] = {
                                label = L.WM_DG_DELVES_ZONE_LABEL or "Zone",
                                value = zoneName,
                            }
                        end
                        local kindText = active.isBountiful
                            and L.WM_DG_DELVES_KIND_BOUNTIFUL or L.WM_DG_DELVES_KIND_STANDARD
                        fields[#fields + 1] = {
                            label = L.WM_DG_DELVES_KIND_LABEL or "Type",
                            value = kindText,
                        }
                        return {
                            title = tostring(active.name or ""),
                            description = active.isBountiful
                                and L.WM_DG_DELVES_ROW_BOUNTIFUL_DESC
                                or L.WM_DG_DELVES_ROW_STANDARD_DESC,
                            fields = fields,
                            width = 250,
                        }
                    end)
                end
            end
            if entry then
                row.icon:SetIcon(entry.icon)
                SetText(row.nameLabel, entry.name or "")
                SetText(row.metaLabel, entry.zoneName or "")
                local status = {}
                if entry.isBountiful then
                    status[#status + 1] = L.WM_DG_DELVES_STATUS_BOUNTIFUL
                end
                if entry.isCurrent then
                    status[#status + 1] = L.WM_DG_DELVES_STATUS_CURRENT
                end
                SetText(row.statusLabel, table.concat(status, " · "))
                StyleText(row.statusLabel, entry.isCurrent and "warn" or (entry.isBountiful and "value" or "muted"))
            else
                if row.icon and row.icon.SetIcon then
                    row.icon:SetIcon(nil)
                end
                SetText(row.nameLabel, "")
                SetText(row.metaLabel, "")
                SetText(row.statusLabel, "")
            end
        end,
    })

    -- Right column: overview & weekly resources ------------------------------
    local right = UI:CreatePanel(page, {
        variant = "panel",
        width = 456,
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 492, 0 },
            { "BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0 },
        },
    })
    state.rightPanel = right

    state.overviewTitle = UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = L.WM_DG_DELVES_OVERVIEW_TITLE,
        x = 14,
        y = -8,
        width = 220,
        wrap = false,
    })

    state.selectedName = UI:CreateLabel(right, {
        kind = "bodyStrong",
        color = "value",
        text = L.WM_DG_DELVES_SELECTED_NONE,
        x = 14,
        y = -30,
        width = 300,
        wrap = false,
    })

    state.waypointButton = UI:CreateButton(right, {
        text = L.WM_DG_DELVES_WAYPOINT,
        width = 112,
        height = 22,
        variant = "default",
        point = "TOPRIGHT",
        relativeTo = right,
        relativePoint = "TOPRIGHT",
        x = -10,
        y = -27,
        onClick = function()
            local selected = state.selected
            if not selected then
                PrintMessage(ctx, L.WM_DG_DELVES_WAYPOINT_NONE)
                return
            end
            Delves:NavigateTo(ctx, selected)
        end,
    })
    EnableButton(state.waypointButton, false)
    if type(UI.AttachTooltip) == "function" then
        UI:AttachTooltip(state.waypointButton, function()
            return {
                title = L.WM_DG_DELVES_WAYPOINT,
                description = L.WM_DG_DELVES_WAYPOINT_TIP_DESC,
                width = 250,
            }
        end)
    end

    state.selectedZone = UI:CreateLabel(right, {
        kind = "secondary",
        color = "muted",
        text = "",
        x = 14,
        y = -49,
        width = 428,
        wrap = false,
    })

    state.currentTitle = UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = L.WM_DG_DELVES_CURRENT_TITLE,
        x = 14,
        y = -72,
        width = 300,
        wrap = false,
    })

    state.leaveButton = UI:CreateButton(right, {
        text = L.WM_DG_DELVES_LEAVE,
        width = 112,
        height = 22,
        variant = "default",
        point = "TOPRIGHT",
        relativeTo = right,
        relativePoint = "TOPRIGHT",
        x = -10,
        y = -67,
        onClick = function()
            local ok, message = Delves:LeaveDelve()
            PrintMessage(ctx, message)
            if ok then
                RequestRefresh()
            end
            state:UpdateDetails()
        end,
    })
    EnableButton(state.leaveButton, false)
    if type(UI.AttachTooltip) == "function" then
        UI:AttachTooltip(state.leaveButton, function()
            return {
                title = L.WM_DG_DELVES_LEAVE,
                description = L.WM_DG_DELVES_LEAVE_TIP_DESC,
                width = 250,
            }
        end)
    end

    state.currentLabel = UI:CreateLabel(right, {
        kind = "value",
        color = "value",
        text = L.WM_DG_DELVES_CURRENT_IDLE,
        x = 14,
        y = -94,
        width = 428,
        wrap = false,
    })

    state.currentMeta = UI:CreateLabel(right, {
        kind = "muted",
        color = "muted",
        text = "",
        x = 14,
        y = -113,
        width = 428,
        wrap = false,
    })

    state.companionTitle = UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = L.WM_DG_DELVES_COMPANION_TITLE,
        x = 14,
        y = -136,
        width = 300,
        wrap = false,
    })

    state.companionLabel = UI:CreateLabel(right, {
        kind = "value",
        color = "value",
        text = L.WM_DG_DELVES_COMPANION_NONE,
        x = 14,
        y = -157,
        width = 290,
        wrap = false,
    })

    state.companionXp = UI:CreateLabel(right, {
        kind = "secondary",
        color = "muted",
        text = "",
        point = "TOPRIGHT",
        relativeTo = right,
        relativePoint = "TOPRIGHT",
        x = -14,
        y = -158,
        width = 130,
        align = "right",
        wrap = false,
    })

    local okBar, bar = pcall(UI.CreateProgressBar, UI, right, {
        x = 14,
        y = -176,
        width = 428,
        height = 8,
        variant = "pill",
        value = 0,
    })
    if okBar and bar then
        state.companionBar = bar
    end

    state.setupLabel = UI:CreateLabel(right, {
        kind = "secondary",
        color = "muted",
        text = "",
        x = 14,
        y = -193,
        width = 428,
        height = 30,
        wrap = true,
    })

    state.weeklyTitle = UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = L.WM_DG_DELVES_WEEKLY_TITLE,
        x = 14,
        y = -235,
        width = 280,
        wrap = false,
    })

    state.vaultButton = UI:CreateButton(right, {
        text = L.WM_DG_DELVES_VAULT_BTN,
        width = 132,
        height = 22,
        variant = "default",
        point = "TOPRIGHT",
        relativeTo = right,
        relativePoint = "TOPRIGHT",
        x = -10,
        y = -230,
        onClick = function()
            if not Delves:OpenVault() then
                PrintMessage(ctx, L.WM_DG_DELVES_VAULT_OPEN_FAIL)
            end
        end,
    })
    if type(UI.AttachTooltip) == "function" then
        UI:AttachTooltip(state.vaultButton, function()
            return {
                title = L.WM_DG_DELVES_VAULT_BTN,
                description = L.WM_DG_DELVES_VAULT_TIP_DESC,
                width = 260,
            }
        end)
    end

    local function ResourceLabel(y)
        return UI:CreateLabel(right, {
            kind = "muted",
            color = "muted",
            text = "",
            x = 14,
            y = y,
            width = 428,
            wrap = false,
        })
    end
    state.keysLabel = ResourceLabel(-256)
    state.shardsLabel = ResourceLabel(-274)
    state.stashesLabel = ResourceLabel(-292)
    state.bountyLabel = ResourceLabel(-310)
    state.nemesisLabel = ResourceLabel(-328)

    state.vaultLabel = UI:CreateLabel(right, {
        kind = "muted",
        color = "muted",
        text = "",
        x = 14,
        y = -348,
        width = 428,
        height = 30,
        wrap = true,
    })

    state.remindersTitle = UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = L.WM_DG_DELVES_REMINDERS_TITLE,
        x = 14,
        y = -386,
        width = 300,
        wrap = false,
    })

    state.remindersLabel = UI:CreateLabel(right, {
        kind = "secondary",
        color = "muted",
        text = L.WM_DG_DELVES_NO_REMINDERS,
        x = 14,
        y = -406,
        width = 428,
        height = 78,
        wrap = true,
    })

    function state:UpdateDetails()
        local selected = self.selected
        SetText(self.selectedName, selected and selected.name or L.WM_DG_DELVES_SELECTED_NONE)
        if selected then
            local zoneName = (selected.zoneName and selected.zoneName ~= "") and selected.zoneName or "--"
            SetText(self.selectedZone, string.format(L.WM_DG_DELVES_SELECTED_META_FMT, zoneName,
                selected.isBountiful and L.WM_DG_DELVES_KIND_BOUNTIFUL or L.WM_DG_DELVES_KIND_STANDARD))
        else
            SetText(self.selectedZone, "")
        end
        EnableButton(self.waypointButton, selected ~= nil)

        local inDelve = Delves:IsInDelve()
        if inDelve then
            local currentName = Delves:GetCurrentName() or (selected and selected.name) or L.WM_DG_DELVES_HUD_UNKNOWN
            SetText(self.currentLabel, string.format(L.WM_DG_DELVES_CURRENT_ACTIVE_FMT, currentName))
            local meta = {}
            local tier = Delves:GetCurrentTier()
            if tier and tier > 0 then
                meta[#meta + 1] = string.format(L.WM_DG_DELVES_LABEL_TIER_FMT, tier)
            end
            local lives = Delves:GetLivesRemaining()
            if lives then
                meta[#meta + 1] = string.format(L.WM_DG_DELVES_LABEL_LIVES_FMT, lives)
            end
            local deaths = Delves:GetDeathCount()
            if deaths then
                meta[#meta + 1] = string.format(L.WM_DG_DELVES_LABEL_DEATHS_FMT, deaths)
            end
            SetText(self.currentMeta, table.concat(meta, " · "))
        else
            SetText(self.currentLabel, L.WM_DG_DELVES_CURRENT_IDLE)
            SetText(self.currentMeta, "")
        end
        EnableButton(self.leaveButton, inDelve and not InCombat())
        StyleText(self.currentLabel, inDelve and "value" or "muted")

        local progress = Delves:GetCompanionProgress()
        if progress then
            local text = progress.isMaxLevel
                and string.format(L.WM_DG_DELVES_COMPANION_MAX_FMT, progress.name, progress.level)
                or string.format(L.WM_DG_DELVES_COMPANION_LEVEL_FMT, progress.name, progress.level)
            SetText(self.companionLabel, text)
            if progress.isMaxLevel then
                SetText(self.companionXp, L.WM_DG_DELVES_COMPANION_MAX_XP)
                if self.companionBar and self.companionBar.SetValue then
                    self.companionBar:SetValue(1, "")
                end
            else
                local needed = math.max(progress.nextLevelAt or 1, 1)
                local current = math.max(progress.currentExperience or 0, 0)
                local xpText = string.format(L.WM_DG_DELVES_COMPANION_XP_FMT,
                    math.floor(current), math.floor(needed))
                SetText(self.companionXp, xpText)
                if self.companionBar and self.companionBar.SetValue then
                    self.companionBar:SetValue(current / needed, "")
                end
            end
        else
            SetText(self.companionLabel, L.WM_DG_DELVES_COMPANION_NONE)
            SetText(self.companionXp, "")
            if self.companionBar and self.companionBar.SetValue then
                self.companionBar:SetValue(0, "")
            end
        end

        local setup = Delves:GetCompanionSetup()
        local setupParts = {}
        if setup.roleKnown then
            setupParts[#setupParts + 1] = string.format(L.WM_DG_DELVES_SETUP_ROLE_FMT,
                setup.roleName or L.WM_DG_DELVES_SETUP_UNSET)
        end
        if setup.flavorName then
            setupParts[#setupParts + 1] = string.format(L.WM_DG_DELVES_SETUP_FLAVOR_FMT, setup.flavorName)
        end
        if setup.combatName then
            setupParts[#setupParts + 1] = string.format(L.WM_DG_DELVES_SETUP_COMBAT_FMT, setup.combatName)
        end
        if setup.utilityName then
            setupParts[#setupParts + 1] = string.format(L.WM_DG_DELVES_SETUP_UTILITY_FMT, setup.utilityName)
        end
        SetText(self.setupLabel, #setupParts > 0 and table.concat(setupParts, "  ·  ")
            or L.WM_DG_DELVES_SETUP_UNAVAILABLE)

        local resources = Delves:GetResources()
        SetText(self.keysLabel, string.format(L.WM_DG_DELVES_KEYS_FMT, resources.keys))
        StyleText(self.keysLabel, resources.keys > 0 and "value" or "muted")
        SetText(self.shardsLabel, string.format(L.WM_DG_DELVES_SHARDS_FMT,
            resources.shardEarned, resources.shardMax, resources.shardOwned))
        StyleText(self.shardsLabel,
            (resources.shardEarned > 0 or resources.shardOwned > 0) and "value" or "muted")
        local stashesText = L.WM_DG_DELVES_STASHES_UNKNOWN
        if resources.gildedLooted and resources.gildedMax then
            stashesText = string.format("%d/%d", resources.gildedLooted, resources.gildedMax)
        end
        SetText(self.stashesLabel, string.format(L.WM_DG_DELVES_STASHES_FMT, stashesText))
        StyleText(self.stashesLabel,
            (resources.gildedLooted and resources.gildedLooted > 0) and "value" or "muted")
        SetText(self.bountyLabel, string.format(L.WM_DG_DELVES_BOUNTY_FMT,
            resources.bountyName, resources.bountyCount,
            resources.bountyLooted and L.WM_DG_DELVES_LOOTED_YES or L.WM_DG_DELVES_LOOTED_NO))
        StyleText(self.bountyLabel, resources.bountyCount > 0 and "value" or "muted")
        SetText(self.nemesisLabel, string.format(L.WM_DG_DELVES_NEMESIS_FMT,
            resources.nemesisName, resources.nemesisCount))
        StyleText(self.nemesisLabel, resources.nemesisCount > 0 and "value" or "muted")

        local activities = Delves:GetVaultActivities()
        if #activities > 0 then
            local parts = {}
            for index, activity in ipairs(activities) do
                local level = (activity.level and activity.level > 0) and activity.level or index
                parts[#parts + 1] = string.format(L.WM_DG_DELVES_VAULT_ENTRY_FMT, level,
                    math.floor(activity.progress), math.floor(activity.threshold))
            end
            local vaultText = string.format(L.WM_DG_DELVES_VAULT_LINE_FMT, table.concat(parts, " · "))
            local ready = Delves:HasAvailableVaultRewards()
            if ready then
                vaultText = vaultText .. " · " .. L.WM_DG_DELVES_VAULT_READY
            end
            SetText(self.vaultLabel, vaultText)
            StyleText(self.vaultLabel, ready and "good" or "muted")
        else
            SetText(self.vaultLabel, L.WM_DG_DELVES_VAULT_UNAVAILABLE)
            StyleText(self.vaultLabel, "muted")
        end

        local reminders = Delves:GetReminderState()
        if #reminders > 0 then
            local lines = {}
            for _, item in ipairs(reminders) do
                lines[#lines + 1] = "• " .. tostring(item.text or "")
            end
            SetText(self.remindersLabel, table.concat(lines, "\n"))
            StyleText(self.remindersLabel, "warn")
        else
            SetText(self.remindersLabel, L.WM_DG_DELVES_NO_REMINDERS)
            StyleText(self.remindersLabel, "muted")
        end
    end

    function state:Refresh(force)
        local inDelve = Delves:IsInDelve()
        local currentName = inDelve and Delves:GetCurrentName() or nil
        local all = Delves:GetAllDelves(force)
        self.allDelves = all
        if type(Delves.ConsumeSelectedDelve) == "function" then
            local pending = Delves:ConsumeSelectedDelve()
            if type(pending) == "table" then
                self.selectedID = DelveKey(pending)
            end
        end
        local entries = {}
        local bountifulCount = 0
        for _, delve in ipairs(all) do
            if delve.isBountiful then
                bountifulCount = bountifulCount + 1
            end
            if not self.bountifulOnly or delve.isBountiful then
                entries[#entries + 1] = {
                    name = delve.name,
                    zoneName = delve.zoneName,
                    isBountiful = delve.isBountiful,
                    isCurrent = currentName ~= nil and delve.name == currentName,
                    icon = delve.icon,
                    _key = DelveKey(delve),
                    _source = delve,
                }
            end
        end
        self.delves = entries
        SetText(self.countLabel, string.format(L.WM_DG_DELVES_COUNT_FMT, #all, bountifulCount))
        if self.list.empty and type(self.list.empty.SetText) == "function" then
            local emptyText = (#all > 0 and self.bountifulOnly)
                and L.WM_DG_DELVES_EMPTY_BOUNTIFUL or L.WM_DG_DELVES_EMPTY
            SetText(self.list.empty, emptyText)
        end
        self.list:SetData(entries)

        local selectedEntry
        if self.selectedID then
            for _, entry in ipairs(entries) do
                if entry._key == self.selectedID then
                    selectedEntry = entry
                    break
                end
            end
        end
        if not selectedEntry then
            for _, entry in ipairs(entries) do
                if entry.isCurrent then
                    selectedEntry = entry
                    break
                end
            end
        end
        if not selectedEntry then
            selectedEntry = entries[1]
        end
        if selectedEntry then
            self.selectedID = selectedEntry._key
            self.selected = selectedEntry._source
        else
            self.selectedID = nil
            self.selected = nil
        end
        if self.selected then
            for index, entry in ipairs(entries) do
                if entry._key == self.selectedID then
                    self.list:Select(index)
                    break
                end
            end
        else
            self.list:Select(nil)
        end
        self:UpdateDetails()
    end

    page.delvesRefresh = function(force)
        state:Refresh(force == true)
    end
    page.__wmRefresh = function()
        page.delvesRefresh(true)
    end

    state:Refresh(true)
    return state
end

function DelvesView.Refresh(page, ctx)
    if page and page.delvesRefresh then
        page.delvesRefresh(true)
    end
end
