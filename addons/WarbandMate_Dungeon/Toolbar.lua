local addonName, ns = ...

local L = ns.L
local Dungeon = ns.Dungeon
local Navigation = ns.Navigation
local UI = WarbandMateAPI and WarbandMateAPI:GetUI() or ns.UI

local Toolbar = {}
ns.Toolbar = Toolbar

local TOOLBAR_SETTING_KEY = "dungeon.showToolbar"

function Toolbar.IsEnabled(module)
    local values = module and module.settings and module.settings.values
    if type(values) == "table" and values[TOOLBAR_SETTING_KEY] ~= nil then
        return values[TOOLBAR_SETTING_KEY] and true or false
    end
    return true
end

local DIFFICULTY_KEYS = { "lfr", "normal", "heroic", "mythic" }
local BUTTON_WIDTH = Dungeon.DIFFICULTY_BUTTON_WIDTH or 80
local BUTTON_HEIGHT = Dungeon.DIFFICULTY_BUTTON_HEIGHT or 22
local BUTTON_GAP = Dungeon.DIFFICULTY_BUTTON_GAP or 4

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

local function RequestRefresh()
    if WarbandMateAPI and type(WarbandMateAPI.RequestRefresh) == "function" then
        pcall(WarbandMateAPI.RequestRefresh, WarbandMateAPI)
    end
end

local function PrintMessage(ctx, message)
    if not message or message == "" then
        return
    end
    if ctx and type(ctx.Print) == "function" then
        ctx:Print(message)
    elseif WarbandMateAPI and type(WarbandMateAPI.Print) == "function" then
        pcall(WarbandMateAPI.Print, WarbandMateAPI, message)
    end
end

local function AttachTooltip(widget, spec)
    if UI and type(UI.AttachTooltip) == "function" then
        pcall(UI.AttachTooltip, UI, widget, spec)
    end
end

local function FormatReset(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    if seconds <= 0 then
        return ""
    end
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    if days > 0 then
        if ns.isZh then
            return string.format("%d天 %d小时", days, hours)
        end
        return string.format("%dd %dh", days, hours)
    elseif hours > 0 then
        if ns.isZh then
            return string.format("%d小时 %d分钟", hours, minutes)
        end
        return string.format("%dh %dm", hours, minutes)
    elseif minutes > 0 then
        return ns.isZh and string.format("%d分钟", minutes) or string.format("%dm", minutes)
    end
    return ns.isZh and string.format("%d秒", seconds) or string.format("%ds", seconds)
end

local function GetColor(kind, fallback)
    if UI and type(UI.GetColor) == "function" then
        local ok, color = pcall(UI.GetColor, UI, kind)
        if ok and type(color) == "table" and color[1] then
            return color
        end
    end
    return fallback or { 0.8, 0.8, 0.8, 1 }
end

local function Trim(text)
    local value = tostring(text or "")
    return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function GetContext(ctx)
    local module = ctx and ctx.module
    if not module then
        module = WarbandMateAPI and type(WarbandMateAPI.GetModule) == "function"
            and WarbandMateAPI:GetModule("dungeon") or nil
    end
    local instance
    if module then
        instance = Dungeon:GetSelectedInstance(module)
    end
    local options = Dungeon:GetDifficultyOptions(instance)
    local key = instance and Dungeon:GetSelectedDifficultyKey(module, instance) or nil
    local option = instance and Dungeon:GetDifficultyOption(instance, key) or nil
    return module, instance, options, key, option
end

local function DifficultyLockoutText(instance, key, saved)
    local lockout = instance and Dungeon:GetLockoutStatus(instance, key, saved) or nil
    if lockout and lockout.locked then
        return string.format(L.WM_DG_TOOLBAR_CD_LOCKED_FMT,
            FormatReset(lockout.resetSeconds or 0)), "warn"
    elseif instance and not instance.isRaid and key == "normal" then
        return L.WM_DG_TOOLBAR_CD_REPEAT, "good"
    end
    return L.WM_DG_TOOLBAR_CD_OPEN, "accent"
end

function Toolbar.Create(page, ctx, opts)
    opts = opts or {}
    local width = opts.width or 948
    local inline = opts.inline == true
    local buttonWidth = opts.buttonWidth or BUTTON_WIDTH
    local buttonHeight = opts.buttonHeight or BUTTON_HEIGHT
    local buttonGap = opts.buttonGap or BUTTON_GAP
    local buttonsStartX = opts.buttonsStartX or 10
    local buttonsY = opts.buttonsY or -2
    local bar = {
        ctx = ctx,
        onChanged = opts.onChanged,
        inline = inline,
        buttonWidth = buttonWidth,
        buttonHeight = buttonHeight,
        buttonGap = buttonGap,
        buttonMaxWidth = opts.buttonMaxWidth or buttonWidth,
        buttonsStartX = buttonsStartX,
        buttonsMaxRight = opts.buttonsMaxRight,
        buttonsY = buttonsY,
        difficultyButtons = {},
        options = {},
        instance = nil,
        difficultyKey = nil,
        resetBlockedReason = nil,
    }
    setmetatable(bar, { __index = Toolbar })

    bar.frame = UI:CreatePanel(page, {
        name = opts.name or "WarbandMateDungeonToolbar",
        variant = opts.variant or (inline and "transparent" or "flat"),
        x = opts.x or 0,
        y = opts.y or 0,
        width = width,
        height = opts.height or (inline and 42 or 30),
    })

    for _, key in ipairs(DIFFICULTY_KEYS) do
        local button = UI:CreateDifficultyButton(bar.frame, {
            width = buttonWidth,
            height = buttonHeight,
            x = buttonsStartX,
            y = buttonsY,
            onClick = function()
                bar:SelectDifficulty(key)
            end,
        })
        button._statusDot = nil
        button._statusText = ""
        button._statusKind = "accent"
        button._collectionText = ""
        button._titleText = key
        button._difficultyKey = key
        bar.difficultyButtons[key] = button
    end

    -- CD state is already shown on the difficulty buttons (border + rule +
    -- progress + tooltip), so the inline detail header no longer renders a
    -- separate CD label.
    bar.cdLabel = nil

    bar.syncCheckbox = UI:CreateCheckbox(bar.frame, {
        x = opts.syncX or 596,
        y = opts.syncY or -6,
        size = opts.syncSize or 18,
        checked = false,
        text = opts.syncText or L.WM_DG_TOOLBAR_SYNC,
        labelWidth = opts.syncLabelWidth or 124,
        onChange = function(checked)
            bar:OnSyncChanged(checked)
        end,
    })
    AttachTooltip(bar.syncCheckbox, {
        title = L.WM_DG_TOOLBAR_SYNC,
        description = L.WM_DG_TOOLBAR_SYNC_DESC,
    })

    bar.resetButton = UI:CreateButton(bar.frame, {
        text = opts.resetText or L.WM_DG_BTN_RESET_DUNGEONS,
        width = opts.resetWidth or 132,
        height = opts.resetHeight or 24,
        variant = "default",
        point = "TOPRIGHT",
        relativeTo = bar.frame,
        relativePoint = "TOPRIGHT",
        x = -(opts.resetRightInset or 10),
        y = opts.resetY or -3,
        onClick = function()
            bar:OnResetClicked()
        end,
    })
    AttachTooltip(bar.resetButton, function()
        return {
            title = L.WM_DG_BTN_RESET_DUNGEONS,
            description = bar.resetBlockedReason or L.WM_DG_RESET_TOOLTIP_DESC,
        }
    end)

    bar:Refresh()
    return bar
end

function Toolbar:Refresh()
    local module, instance, options, key, option = GetContext(self.ctx)
    self.instance = instance
    self.options = options or {}
    self.difficultyKey = key
    local saved = instance and Dungeon:GetSavedLockouts() or {}
    local nextX = self.buttonsStartX or 10
    local buttonHeight = self.buttonHeight or BUTTON_HEIGHT
    local buttonGap = self.buttonGap or BUTTON_GAP
    local buttonsY = self.buttonsY or -2
    -- All difficulty buttons keep one fixed width across catalog/detail/toolbar,
    -- regardless of difficulty count or label length.
    local buttonWidth = self.buttonWidth or BUTTON_WIDTH
    for _, diffKey in ipairs(DIFFICULTY_KEYS) do
        local button = self.difficultyButtons[diffKey]
        local matched
        for _, candidate in ipairs(self.options) do
            if candidate.key == diffKey then
                matched = candidate
                break
            end
        end
        if button then
            if matched and instance then
                if button.ClearAllPoints then
                    pcall(button.ClearAllPoints, button)
                end
                if button.SetPoint then
                    pcall(button.SetPoint, button, "TOPLEFT", self.frame, "TOPLEFT", nextX, buttonsY)
                end
                SetShown(button, true)
                local collected, total = 0, 0
                if type(Dungeon.GetDifficultyCollectionStats) == "function" then
                    local okStats, valueCollected, valueTotal = pcall(
                        Dungeon.GetDifficultyCollectionStats, Dungeon, instance, diffKey)
                    if okStats then
                        collected = tonumber(valueCollected) or 0
                        total = tonumber(valueTotal) or 0
                    end
                end
                local displayLabel = matched.label or diffKey
                local lockout = Dungeon:GetLockoutStatus(instance, diffKey, saved)
                local locked = lockout and lockout.locked
                local ruleKey = type(Dungeon.GetDifficultyCDRule) == "function"
                    and Dungeon:GetDifficultyCDRule(instance, diffKey) or "none"
                local repeatable = ruleKey == "none"
                local statusText
                if locked then
                    statusText = string.format(L.WM_DG_TOOLBAR_DIFF_STATUS_LOCKED_FMT,
                        FormatReset(lockout.resetSeconds or 0))
                elseif repeatable then
                    statusText = L.WM_DG_TOOLBAR_DIFF_STATUS_REPEAT
                else
                    statusText = L.WM_DG_TOOLBAR_DIFF_STATUS_OPEN
                end
                local stateKind = locked and "bad" or (repeatable and "good" or "accent")
                local ruleText = type(Dungeon.GetDifficultyRuleLabel) == "function"
                    and Dungeon:GetDifficultyRuleLabel(instance, diffKey)
                    or L.WM_DG_CD_RULE_NONE
                local collectionText = ""
                local descParts = {
                    statusText,
                    string.format(L.WM_DG_CD_RULE_FMT, ruleText),
                }
                if total > 0 then
                    collectionText = string.format(L.WM_DG_BADGE_COLLECTION_FMT, collected, total)
                    descParts[#descParts + 1] = collectionText
                end
                local description = table.concat(descParts, "\n")
                local tooltip = {
                    title = displayLabel,
                    description = description,
                    width = 260,
                }
                button._titleText = displayLabel
                button._statusText = description
                button._statusKind = stateKind
                button._statusTint = stateKind
                button._collectionText = collectionText
                button._difficultyKey = diffKey
                button._ruleText = ruleText
                button:SetDifficultyData({
                    label = displayLabel,
                    key = diffKey,
                    ruleKey = ruleKey,
                    ruleText = ruleText,
                    collected = collected,
                    total = total,
                    stateKind = stateKind,
                    selected = diffKey == key,
                    statusText = statusText,
                    collectionText = collectionText,
                    tooltip = tooltip,
                    width = buttonWidth,
                })
                if button.SetHeight then
                    pcall(button.SetHeight, button, buttonHeight)
                end
                nextX = nextX + buttonWidth + buttonGap
            else
                SetShown(button, false)
                if type(button.SetStatusTint) == "function" then
                    button:SetStatusTint(nil)
                end
            end
        end
    end

    if self.syncCheckbox then
        local sync = module and Dungeon:IsSyncGameDifficulty(module) or false
        if self.syncCheckbox.SetChecked then
            pcall(self.syncCheckbox.SetChecked, self.syncCheckbox, sync)
        end
    end

    if self.resetButton then
        local canReset, reason = Dungeon:CanResetDungeons()
        self.resetBlockedReason = canReset and nil or reason
        if type(self.resetButton.SetEnabled) == "function" then
            self.resetButton:SetEnabled(canReset)
        end
    end
end

function Toolbar:SelectDifficulty(key)
    local module, instance = GetContext(self.ctx)
    if not module or not instance then
        return false
    end
    if not Dungeon:SetSelectedDifficulty(module, instance, key) then
        return false
    end
    local option = Dungeon:GetDifficultyOption(instance, key)
    if option and Dungeon:IsSyncGameDifficulty(module) then
        local ok, reason = Dungeon:ApplyGameDifficulty(self.ctx, instance, option)
        if not ok and reason then
            PrintMessage(self.ctx, reason)
        end
    end
    self:Refresh()
    if type(self.onChanged) == "function" then
        pcall(self.onChanged)
    end
    RequestRefresh()
    return true
end

function Toolbar:CycleDifficulty(delta)
    local _, instance, options, key = GetContext(self.ctx)
    if not instance or #options == 0 then
        return false
    end
    local index
    for position, option in ipairs(options) do
        if option.key == key then
            index = position
            break
        end
    end
    index = index or 1
    local nextIndex = ((index - 1 + (tonumber(delta) or 1)) % #options) + 1
    return self:SelectDifficulty(options[nextIndex].key)
end

function Toolbar:OnSyncChanged(checked)
    local module = self.ctx and self.ctx.module
    if not module then
        return
    end
    Dungeon:SetSyncGameDifficulty(module, checked and true or false)
    self:Refresh()
    RequestRefresh()
end

function Toolbar:PerformReset()
    local ok, message = Dungeon:ResetDungeons()
    PrintMessage(self.ctx, ok and L.WM_DG_RESET_SUCCESS or (message or L.WM_DG_RESET_FAILED))
    self:Refresh()
    if type(self.onChanged) == "function" then
        pcall(self.onChanged)
    end
    RequestRefresh()
    return ok
end

function Toolbar:OnResetClicked()
    local canReset, reason = Dungeon:CanResetDungeons()
    if not canReset then
        PrintMessage(self.ctx, reason or L.WM_DG_RESET_UNAVAILABLE)
        self:Refresh()
        return false
    end
    if UI and type(UI.ShowConfirmDialog) == "function" then
        UI:ShowConfirmDialog({
            title = L.WM_DG_RESET_CONFIRM_TITLE,
            message = L.WM_DG_RESET_CONFIRM_MESSAGE,
            confirmText = L.WM_DG_RESET_CONFIRM,
            danger = true,
            onConfirm = function()
                self:PerformReset()
            end,
        })
        return true
    end
    return self:PerformReset()
end

local function ParseNavigationCoordinate(text)
    if type(text) ~= "string" then
        return nil
    end
    local raw = Trim(text)
    if raw == "" then
        return nil
    end
    local forced = raw:match("^([%d%.,%-]+)%%$")
    local numericText = forced or raw:gsub(",", ".")
    local value = tonumber(numericText)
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

local function OpenNavigationView(module)
    local ui = WarbandMateAPI and type(WarbandMateAPI.GetUI) == "function"
        and WarbandMateAPI:GetUI() or ns.UI
    if ui and type(ui.OpenTab) == "function" then
        pcall(ui.OpenTab, ui, "dungeon")
    end
    if ui and module and type(ui.ShowModuleSubtab) == "function" then
        pcall(ui.ShowModuleSubtab, ui, module, "dungeon.navigation")
    end
    return true
end

function Toolbar.HandleCommand(rest)
    local rawText = Trim(rest)
    local rawSubcommand, rawArgument = rawText:match("^(%S*)%s*(.*)$")
    local text = rawText:lower()
    local subcommand, argument = text:match("^(%S*)%s*(.*)$")
    if subcommand == "" or subcommand == "open" then
        local ui = WarbandMateAPI and type(WarbandMateAPI.GetUI) == "function"
            and WarbandMateAPI:GetUI() or ns.UI
        if ui and type(ui.OpenTab) == "function" then
            ui:OpenTab("dungeon")
        end
        return true
    end
    local module = WarbandMateAPI and type(WarbandMateAPI.GetModule) == "function"
        and WarbandMateAPI:GetModule("dungeon") or nil
    if not module then
        return false
    end
    local ctx = {
        module = module,
        Print = function(_, message)
            PrintMessage(nil, message)
        end,
    }
    if subcommand == "nav" or subcommand == "navigate" then
        local navText = Trim(rawArgument or "")
        if navText == "" then
            return OpenNavigationView(module)
        end
        if string.lower(navText) == "clear" then
            local ok = Navigation:ClearTarget(module, ctx, true)
            if ok then
                RequestRefresh()
            end
            return ok
        end
        local tokens = {}
        for token in navText:gmatch("%S+") do
            tokens[#tokens + 1] = token
        end
        local mapID
        local first = tokens[1] or ""
        local explicit = first:lower():match("^map:(%d+)$") or first:match("^#(%d+)$")
        if explicit then
            mapID = tonumber(explicit)
            table.remove(tokens, 1)
        elseif #tokens >= 3 and tonumber(tokens[1]) and tonumber(tokens[1]) > 100
            and ParseNavigationCoordinate(tokens[2]) and ParseNavigationCoordinate(tokens[3])
            and not tokens[2]:find("%%", 1, true) and not tokens[3]:find("%%", 1, true) then
            mapID = tonumber(tokens[1])
            table.remove(tokens, 1)
        end
        if not mapID and C_Map and type(C_Map.GetBestMapForUnit) == "function" then
            local ok, value = pcall(C_Map.GetBestMapForUnit, "player")
            if ok then
                mapID = tonumber(value)
            end
        end
        local x = ParseNavigationCoordinate(tokens[1])
        local y = ParseNavigationCoordinate(tokens[2])
        if not mapID or mapID <= 0 or not x or not y then
            PrintMessage(ctx, L.WM_DG_NAV_CUSTOM_INVALID)
            return false
        end
        local nameParts = {}
        for index = 3, #tokens do
            nameParts[#nameParts + 1] = tokens[index]
        end
        local name = table.concat(nameParts, " ")
        if name == "" then
            name = L.WM_DG_NAV_CUSTOM_DEFAULT
        end
        local ok = Navigation:SetTarget(module, {
            kind = "custom",
            name = name,
            mapID = mapID,
            x = x,
            y = y,
        }, ctx)
        if ok then
            RequestRefresh()
        end
        return ok
    end
    if subcommand == "diff" or subcommand == "difficulty" then
        local instance = Dungeon:GetSelectedInstance(module)
        if not instance then
            PrintMessage(ctx, L.WM_DG_CMD_NO_INSTANCE)
            return false
        end
        local options = Dungeon:GetDifficultyOptions(instance)
        if #options == 0 then
            PrintMessage(ctx, L.WM_DG_CMD_NO_INSTANCE)
            return false
        end
        local option
        argument = Trim(argument):lower()
        if argument ~= "" and argument ~= "next" and argument ~= "prev" and argument ~= "previous" then
            for _, candidate in ipairs(options) do
                if candidate.key == argument then
                    option = candidate
                    break
                end
            end
        end
        if not option then
            local current = Dungeon:GetSelectedDifficultyKey(module, instance)
            local index = 1
            for position, candidate in ipairs(options) do
                if candidate.key == current then
                    index = position
                    break
                end
            end
            local delta = 1
            if argument == "prev" or argument == "previous" then
                delta = -1
            end
            local nextIndex = ((index - 1 + delta) % #options) + 1
            option = options[nextIndex]
        end
        if not option then
            return false
        end
        Dungeon:SetSelectedDifficulty(module, instance, option.key)
        if Dungeon:IsSyncGameDifficulty(module) then
            local ok, reason = Dungeon:ApplyGameDifficulty(ctx, instance, option)
            if not ok and reason then
                PrintMessage(ctx, reason)
            end
        end
        PrintMessage(ctx, string.format(L.WM_DG_CMD_DIFF_FMT, option.label or option.key))
        RequestRefresh()
        return true
    elseif subcommand == "reset" then
        local ok, message = Dungeon:ResetDungeons()
        PrintMessage(ctx, ok and L.WM_DG_RESET_SUCCESS or (message or L.WM_DG_RESET_FAILED))
        if ok then
            RequestRefresh()
        end
        return ok
    end
    PrintMessage(ctx, L.WM_DG_CMD_HELP)
    return false
end

return Toolbar
