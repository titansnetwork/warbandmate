local addonName, ns = ...

local L = ns.L
local Navigation = ns.Navigation
local UI = WarbandMateAPI and WarbandMateAPI:GetUI() or ns.UI

local Views = ns.Views
if type(Views) ~= "table" then
    Views = {}
    ns.Views = Views
end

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

local function SetEnabled(frame, enabled)
    if frame and type(frame.SetEnabled) == "function" then
        pcall(frame.SetEnabled, frame, enabled and true or false)
    end
end

local function StyleText(label, kind)
    if UI and type(UI.StyleText) == "function" then
        pcall(UI.StyleText, UI, label, kind)
    end
end

local function Trim(text)
    if type(text) ~= "string" then
        return ""
    end
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function ParseCoordinate(text)
    text = Trim(text or "")
    if text == "" then
        return nil
    end
    local forced = text:match("^([%d%.,%-]+)%%$")
    local numeric = forced or text:gsub(",", ".")
    local value = tonumber(numeric)
    if not value or value ~= value or value < 0 then
        return nil
    end
    if forced then
        if value > 100 then
            return nil
        end
        return value / 100
    end
    if value <= 1 then
        return value
    elseif value <= 100 then
        return value / 100
    end
    return nil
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
    end
end

local function GetService(name)
    if WarbandMateAPI and type(WarbandMateAPI.GetService) == "function" then
        return WarbandMateAPI:GetService(name)
    end
    return nil
end

local function CoordinateText(target)
    local x = math.floor((tonumber(target and target.x) or 0) * 100 + 0.5)
    local y = math.floor((tonumber(target and target.y) or 0) * 100 + 0.5)
    return string.format(L.WM_DG_NAV_COORD_FMT, Navigation:MapName(target and target.mapID), x, y)
end

function Views.CreateNavigation(page, ctx)
    local module = ctx and ctx.module
    local panel = {
        ctx = ctx,
        searchText = "",
        selectedTarget = nil,
        targets = {},
    }

    panel.search = UI:CreateSearchBox(page, {
        x = 0,
        y = 0,
        width = 320,
        height = 24,
        placeholder = L.WM_DG_NAV_SEARCH_PLACEHOLDER,
        onChange = function(text)
            panel.searchText = text or ""
            panel:RefreshTargets()
            panel:RefreshDetail()
        end,
    })

    panel.countLabel = UI:CreateLabel(page, {
        kind = "muted",
        text = "",
        x = 334,
        y = -6,
        width = 360,
        wrap = false,
    })

    local leftPanel = UI:CreatePanel(page, {
        variant = "transparent",
        width = 448,
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 0, -34 },
            { "BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0 },
        },
    })
    panel.leftPanel = leftPanel

    local targetList = UI:CreateList(leftPanel, {
        virtual = true,
        rowHeight = 46,
        rowWidth = 432,
        rightInset = 12,
        name = "dungeonNavigationTargets",
        emptyText = L.WM_DG_NAV_EMPTY,
        onSelect = function(entry)
            if entry and entry.target then
                panel.selectedTarget = entry.target
                panel:RefreshDetail()
            end
        end,
        onBind = function(row, entry)
            if not row.nameLabel then
                row.icon = UI:CreateIcon(row, {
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
                    y = 4,
                    width = 292,
                    wrap = false,
                })
                row.metaLabel = UI:CreateLabel(row, {
                    kind = "muted",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 38,
                    y = -12,
                    width = 300,
                    wrap = false,
                })
                row.kindLabel = UI:CreateLabel(row, {
                    kind = "muted",
                    point = "RIGHT",
                    relativePoint = "RIGHT",
                    x = -10,
                    y = 0,
                    width = 74,
                    align = "right",
                    wrap = false,
                })
            end
            row.entry = entry
            if not entry or not entry.target then
                SetText(row.nameLabel, "")
                SetText(row.metaLabel, "")
                SetText(row.kindLabel, "")
                return
            end
            row.icon:SetIcon({ kind = "texture", path = Navigation:IconForTarget(entry.target) })
            SetText(row.nameLabel, entry.name or "")
            SetText(row.metaLabel, entry.meta or "")
            SetText(row.kindLabel, entry.kindLabel or "")
        end,
    })
    panel.targetList = targetList

    local rightPanel = UI:CreatePanel(page, {
        variant = "transparent",
        width = 468,
        anchor = {
            { "TOPLEFT", page, "TOPLEFT", 480, -34 },
            { "BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0 },
        },
    })
    panel.rightPanel = rightPanel

    local targetCard = UI:CreatePanel(rightPanel, {
        variant = "card",
        width = 468,
        height = 120,
        x = 0,
        y = 0,
    })
    panel.targetCard = targetCard
    panel.targetTitle = UI:CreateLabel(targetCard, {
        kind = "columnHeader",
        text = L.WM_DG_NAV_TARGET_TITLE,
        x = 14,
        y = -10,
        width = 440,
        wrap = false,
    })
    panel.targetName = UI:CreateLabel(targetCard, {
        kind = "value",
        text = L.WM_DG_NAV_NO_ACTIVE,
        x = 14,
        y = -30,
        width = 440,
        wrap = false,
    })
    panel.targetMeta = UI:CreateLabel(targetCard, {
        kind = "muted",
        text = "",
        x = 14,
        y = -52,
        width = 440,
        wrap = false,
    })
    panel.targetStatus = UI:CreateLabel(targetCard, {
        kind = "muted",
        text = "",
        x = 14,
        y = -72,
        width = 440,
        height = 34,
        wrap = true,
    })

    panel.startButton = UI:CreateButton(rightPanel, {
        text = L.WM_DG_NAV_BTN_START,
        width = 118,
        height = 24,
        variant = "primary",
        x = 0,
        y = -128,
        onClick = function()
            local target = panel.selectedTarget or Navigation:GetTarget(module)
            if target then
                Navigation:SetTarget(module, target, ctx)
                panel:RefreshDetail()
                RequestRefresh()
            end
        end,
    })
    panel.recalcButton = UI:CreateButton(rightPanel, {
        text = L.WM_DG_NAV_BTN_UPDATE,
        width = 98,
        height = 24,
        variant = "default",
        x = 122,
        y = -128,
        onClick = function()
            Navigation:RefreshPlan(module, ctx)
            panel:RefreshDetail()
            RequestRefresh()
        end,
    })
    panel.clearButton = UI:CreateButton(rightPanel, {
        text = L.WM_DG_NAV_BTN_CLEAR,
        width = 106,
        height = 24,
        variant = "default",
        x = 224,
        y = -128,
        onClick = function()
            Navigation:ClearTarget(module, ctx, true)
            panel:RefreshDetail()
            RequestRefresh()
        end,
    })
    panel.worldMapButton = UI:CreateButton(rightPanel, {
        text = L.WM_DG_NAV_BTN_WORLD_MAP,
        width = 130,
        height = 24,
        variant = "default",
        x = 334,
        y = -128,
        onClick = function()
            local target = panel.selectedTarget or Navigation:GetTarget(module)
            local mapID = target and tonumber(target.mapID) or nil
            if not mapID or mapID <= 0 then
                PrintMessage(ctx, L.WM_DG_NAV_MAP_UNAVAILABLE)
                return
            end
            local service = GetService("mapPins")
            local opened = false
            if service and type(service.OpenMap) == "function" then
                opened = service:OpenMap(mapID) and true or false
            elseif C_Map and type(C_Map.OpenWorldMap) == "function" then
                local ok, result = pcall(C_Map.OpenWorldMap, mapID)
                opened = ok and result ~= false
            end
            if not opened then
                PrintMessage(ctx, L.WM_DG_NAV_MAP_UNAVAILABLE)
            end
        end,
    })

    panel.stepsTitle = UI:CreateLabel(rightPanel, {
        kind = "columnHeader",
        text = L.WM_DG_NAV_STEPS_TITLE,
        x = 0,
        y = -160,
        width = 440,
        wrap = false,
    })

    local stepPanel = UI:CreatePanel(rightPanel, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", rightPanel, "TOPLEFT", 0, -182 },
            { "BOTTOMRIGHT", rightPanel, "BOTTOMLEFT", 0, 112 },
        },
    })
    panel.stepPanel = stepPanel

    local stepList = UI:CreateList(stepPanel, {
        virtual = true,
        rowHeight = 44,
        rowWidth = 456,
        rightInset = 12,
        name = "dungeonNavigationSteps",
        emptyText = L.WM_DG_NAV_NO_STEPS,
        onBind = function(row, entry)
            if not row.titleLabel then
                row.indexLabel = UI:CreateLabel(row, {
                    kind = "muted",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 8,
                    y = 0,
                    width = 22,
                    wrap = false,
                })
                row.titleLabel = UI:CreateLabel(row, {
                    kind = "value",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 34,
                    y = 4,
                    width = 390,
                    wrap = false,
                })
                row.metaLabel = UI:CreateLabel(row, {
                    kind = "muted",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 34,
                    y = -12,
                    width = 390,
                    wrap = false,
                })
            end
            row.entry = entry
            if not entry then
                SetText(row.indexLabel, "")
                SetText(row.titleLabel, "")
                SetText(row.metaLabel, "")
                return
            end
            SetText(row.indexLabel, tostring(entry.index or "") .. ".")
            SetText(row.titleLabel, entry.title or "")
            SetText(row.metaLabel, entry.meta or "")
            if entry.active then
                StyleText(row.titleLabel, "warn")
            else
                StyleText(row.titleLabel, "value")
            end
        end,
    })
    panel.stepList = stepList

    local customCard = UI:CreatePanel(rightPanel, {
        variant = "card",
        width = 468,
        height = 102,
        point = "BOTTOMLEFT",
        relativeTo = rightPanel,
        relativePoint = "BOTTOMLEFT",
        x = 0,
        y = 0,
    })
    panel.customCard = customCard
    panel.customTitle = UI:CreateLabel(customCard, {
        kind = "columnHeader",
        text = L.WM_DG_NAV_CUSTOM_TITLE,
        x = 14,
        y = -10,
        width = 440,
        wrap = false,
    })
    panel.mapInput = UI:CreateInput(customCard, {
        width = 64,
        height = 22,
        x = 14,
        y = -36,
        placeholder = L.WM_DG_NAV_CUSTOM_MAP,
        maxLetters = 10,
    })
    panel.xInput = UI:CreateInput(customCard, {
        width = 56,
        height = 22,
        x = 86,
        y = -36,
        placeholder = L.WM_DG_NAV_CUSTOM_X,
        maxLetters = 8,
    })
    panel.yInput = UI:CreateInput(customCard, {
        width = 56,
        height = 22,
        x = 150,
        y = -36,
        placeholder = L.WM_DG_NAV_CUSTOM_Y,
        maxLetters = 8,
    })
    panel.nameInput = UI:CreateInput(customCard, {
        width = 138,
        height = 22,
        x = 214,
        y = -36,
        placeholder = L.WM_DG_NAV_CUSTOM_NAME,
        maxLetters = 40,
    })
    panel.customButton = UI:CreateButton(customCard, {
        text = L.WM_DG_NAV_CUSTOM_BTN,
        width = 94,
        height = 24,
        variant = "default",
        x = 360,
        y = -34,
        onClick = function()
            local mapText = panel.mapInput:GetText() or ""
            local mapID = tonumber(mapText:match("%d+") or "")
            local x = ParseCoordinate(panel.xInput:GetText())
            local y = ParseCoordinate(panel.yInput:GetText())
            if not mapID or mapID <= 0 or not x or not y then
                PrintMessage(ctx, L.WM_DG_NAV_CUSTOM_INVALID)
                return
            end
            local name = Trim(panel.nameInput:GetText())
            if name == "" then
                name = L.WM_DG_NAV_CUSTOM_DEFAULT
            end
            local target = {
                kind = "custom",
                name = name,
                mapID = mapID,
                x = x,
                y = y,
            }
            panel.selectedTarget = target
            Navigation:SetTarget(module, target, ctx)
            panel:RefreshDetail()
            RequestRefresh()
        end,
    })

    function panel:RefreshTargets()
        local targets = Navigation:SearchTargets(self.searchText, 140)
        self.targets = targets
        local entries = {}
        for index, target in ipairs(targets) do
            local meta = CoordinateText(target)
            if type(target.zoneName) == "string" and target.zoneName ~= ""
                and target.zoneName ~= target.name then
                meta = target.zoneName .. " · " .. meta
            end
            entries[#entries + 1] = {
                key = tostring(index) .. ":" .. Navigation:TargetKey(target),
                target = target,
                name = target.name or "",
                meta = meta,
                kindLabel = Navigation:KindLabel(target),
            }
        end
        self.targetList:SetData(entries)
        SetText(self.countLabel, string.format(L.WM_DG_NAV_COUNT_FMT, #entries))
    end

    function panel:RefreshDetail()
        local activeTarget = Navigation:GetTarget(module)
        local selected = self.selectedTarget
        local target = selected or activeTarget
        local activeKey = activeTarget and Navigation:TargetKey(activeTarget) or nil
        local selectedKey = selected and Navigation:TargetKey(selected) or nil
        local showActive = activeTarget ~= nil and (selected == nil or activeKey == selectedKey)
        local plan
        local activeStepIndex = 1
        local statusText
        if target then
            SetText(self.targetName, target.name or "")
            local meta = CoordinateText(target)
            if type(target.zoneName) == "string" and target.zoneName ~= ""
                and target.zoneName ~= target.name then
                meta = target.zoneName .. " · " .. meta
            end
            SetText(self.targetMeta, Navigation:KindLabel(target) .. " · " .. meta)
            if showActive then
                plan = Navigation:GetPlan(module)
                activeStepIndex = plan and plan.activeStep or 1
                local step = plan and plan.steps and plan.steps[activeStepIndex] or nil
                if step then
                    statusText = string.format(L.WM_DG_NAV_CURRENT_FMT, step.title or "")
                    if step.note and step.note ~= "" then
                        statusText = statusText .. "\n" .. tostring(step.note)
                    end
                else
                    statusText = L.WM_DG_NAV_NO_ACTIVE
                end
            else
                plan = Navigation:PlanTarget(module, selected)
                activeStepIndex = plan and plan.activeStep or 1
                statusText = string.format(L.WM_DG_NAV_PREVIEW_FMT,
                    plan and #(plan.steps or {}) or 0)
                if target.note and target.note ~= "" then
                    statusText = statusText .. "\n" .. tostring(target.note)
                end
            end
        else
            SetText(self.targetName, L.WM_DG_NAV_NO_ACTIVE)
            SetText(self.targetMeta, L.WM_DG_NAV_SELECTED_HINT)
            statusText = L.WM_DG_NAV_SELECTED_HINT
            plan = nil
        end
        SetText(self.targetStatus, statusText or "")

        local stepEntries = {}
        for index, step in ipairs(plan and plan.steps or {}) do
            local x = math.floor((tonumber(step.x) or 0) * 100 + 0.5)
            local y = math.floor((tonumber(step.y) or 0) * 100 + 0.5)
            local meta = string.format("%s · %d, %d",
                step.mapName or Navigation:MapName(step.mapID), x, y)
            stepEntries[#stepEntries + 1] = {
                key = "step:" .. tostring(index),
                index = index,
                title = step.title or "",
                meta = meta,
                active = index == activeStepIndex,
            }
        end
        self.stepList:SetData(stepEntries)

        SetEnabled(self.startButton, target ~= nil)
        SetEnabled(self.recalcButton, activeTarget ~= nil)
        SetEnabled(self.clearButton, activeTarget ~= nil)
        SetEnabled(self.worldMapButton, target ~= nil and (tonumber(target.mapID) or 0) > 0)
        if self.startButton and type(self.startButton.SetLabel) == "function" then
            pcall(self.startButton.SetLabel, self.startButton, L.WM_DG_NAV_BTN_START)
        end
    end

    function panel:Refresh()
        self:RefreshTargets()
        self:RefreshDetail()
    end

    page.__wmRefresh = function()
        panel:Refresh()
    end
    panel:Refresh()
    return panel
end

function Views.RefreshNavigation(page, ctx)
    if page and page.__wmRefresh then
        page.__wmRefresh()
    end
end

return Views
