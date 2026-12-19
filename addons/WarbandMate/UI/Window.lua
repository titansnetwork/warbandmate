local addonName, ns = ...

local UI = ns.UI

local spacing = UI.Style.spacing
local CONTENT_WIDTH = spacing.contentWidth or 948
local WINDOW_WIDTH = CONTENT_WIDTH + (spacing.windowContentLeft or 36) + (spacing.windowContentRight or 36)
local WINDOW_HEIGHT = 698

UI.frame = nil
UI.activeTab = nil
UI.activeCategory = nil
UI.groupLastTab = {}
UI.tabPanels = {}
UI.refreshQueued = false

local function GroupMemoryKey(category, groupKey)
    return tostring(category or "") .. ":" .. tostring(groupKey or "")
end

local function IsInCombat()
    return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end

local deferredCombat = {
    visibility = nil,
    tab = nil,
    subtabModule = nil,
    subtabKey = nil,
    refresh = false,
}
local combatDeferToken = nil

local function EnsureCombatDefer()
    if combatDeferToken or not ns.Runtime then
        return
    end
    combatDeferToken = ns.Runtime:RegisterEvent("PLAYER_REGEN_ENABLED", function()
        local token = combatDeferToken
        combatDeferToken = nil
        if token then
            ns.Runtime:UnregisterEvent(token)
        end
        if IsInCombat() then
            return
        end
        local state = deferredCombat
        local visibility = state.visibility
        local tab = state.tab
        local subtabModule = state.subtabModule
        local subtabKey = state.subtabKey
        local refresh = state.refresh
        state.visibility = nil
        state.tab = nil
        state.subtabModule = nil
        state.subtabKey = nil
        state.refresh = false
        if tab then
            UI:SelectTab(tab)
        end
        if visibility == "show" then
            UI:Show()
        elseif visibility == "hide" then
            UI:Hide()
        end
        if subtabModule and subtabKey then
            UI:ShowModuleSubtab(subtabModule, subtabKey)
        end
        if refresh and UI.frame and UI.frame:IsShown() then
            UI:Refresh()
        end
    end, "ui-defer")
end

local function CreateViewContext(module)
    local ctx = {
        module = module,
        db = module.db,
        settings = module.settings,
        active = true,
    }
    function ctx:Print(message)
        ns:Print(message)
    end
    function ctx:Copy(text)
        return ns.API:CopyText(text)
    end
    function ctx:LogError(message)
        ns:LogError("view:" .. tostring(module.id), message)
    end
    function ctx:IsCombat()
        return InCombatLockdown and InCombatLockdown() and true or false
    end
    function ctx:RegisterEvent(event, handler)
        if ns.Runtime then
            return ns.Runtime:RegisterEvent(event, function(evt, ...)
                return handler(evt, ...)
            end, module.id .. ":view")
        end
    end
    function ctx:DeferOutOfCombat(callback)
        if not self:IsCombat() then
            callback()
            return
        end
        local token
        token = ns.Runtime:RegisterEvent("PLAYER_REGEN_ENABLED", function()
            ns.Runtime:UnregisterEvent(token)
            ns:SafeCall("deferred:" .. module.id, callback)
        end, module.id)
    end
    return ctx
end

local function GetSettings()
    local db = ns.db
    if type(db) ~= "table" then
        return {}
    end
    if type(db.settings) ~= "table" then
        db.settings = {}
    end
    return db.settings
end

local function CenterWindow(frame)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
end

local function ApplyWindowPosition(frame)
    local settings = GetSettings()
    local position = settings.windowPosition
    if type(position) ~= "table" then
        CenterWindow(frame)
        return
    end
    local x = tonumber(position.x)
    local y = tonumber(position.y)
    -- Legacy builds saved a bare {0, 0} when the window was still anchored
    -- CENTER, which pinned it to the bottom-left. Treat that unmarked default
    -- as "no saved position" so the window opens centered; intentional
    -- bottom-left drags are stored with custom = true.
    if not x or not y or (x == 0 and y == 0 and not position.custom) then
        settings.windowPosition = nil
        CenterWindow(frame)
        return
    end
    local uiWidth = (UIParent and UIParent.GetWidth and tonumber(UIParent:GetWidth())) or 1920
    local uiHeight = (UIParent and UIParent.GetHeight and tonumber(UIParent:GetHeight())) or 1080
    local scale = (frame.GetScale and tonumber(frame:GetScale())) or 1
    local width = (frame.GetWidth and tonumber(frame:GetWidth()) or WINDOW_WIDTH) * scale
    local height = (frame.GetHeight and tonumber(frame:GetHeight()) or WINDOW_HEIGHT) * scale
    x = math.max(0, math.min(math.max(0, uiWidth - width), x))
    y = math.max(0, math.min(math.max(0, uiHeight - height), y))
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y + height)
end

local function SaveWindowPosition(frame)
    if not frame or not frame.GetPoint then
        return
    end
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    x = tonumber(x)
    y = tonumber(y)
    if type(point) ~= "string" or not x or not y then
        return
    end
    local scale = (frame.GetScale and tonumber(frame:GetScale())) or 1
    local width = (frame.GetWidth and tonumber(frame:GetWidth()) or WINDOW_WIDTH) * scale
    local height = (frame.GetHeight and tonumber(frame:GetHeight()) or WINDOW_HEIGHT) * scale
    local uiWidth = (UIParent and UIParent.GetWidth and tonumber(UIParent:GetWidth())) or 1920
    local uiHeight = (UIParent and UIParent.GetHeight and tonumber(UIParent:GetHeight())) or 1080
    relativePoint = type(relativePoint) == "string" and relativePoint or "BOTTOMLEFT"
    -- Anchor offset on UIParent in bottom-left coordinates.
    local anchorX
    if relativePoint:find("LEFT", 1, true) then
        anchorX = 0
    elseif relativePoint:find("RIGHT", 1, true) then
        anchorX = uiWidth
    else
        anchorX = uiWidth / 2
    end
    local anchorY
    if relativePoint:find("BOTTOM", 1, true) then
        anchorY = 0
    elseif relativePoint:find("TOP", 1, true) then
        anchorY = uiHeight
    else
        anchorY = uiHeight / 2
    end
    -- Convert the frame's anchor point into its bottom-left corner.
    local leftOffset
    if point:find("LEFT", 1, true) then
        leftOffset = anchorX + x
    elseif point:find("RIGHT", 1, true) then
        leftOffset = anchorX + x - width
    else
        leftOffset = anchorX + x - width / 2
    end
    local bottomOffset
    if point:find("BOTTOM", 1, true) then
        bottomOffset = anchorY + y
    elseif point:find("TOP", 1, true) then
        bottomOffset = anchorY + y - height
    else
        bottomOffset = anchorY + y - height / 2
    end
    leftOffset = math.max(0, math.min(math.max(0, uiWidth - width), leftOffset))
    bottomOffset = math.max(0, math.min(math.max(0, uiHeight - height), bottomOffset))
    local settings = GetSettings()
    settings.windowPosition = {
        x = leftOffset,
        y = bottomOffset,
        custom = true,
    }
end

function UI:SaveWindowPosition(target)
    return SaveWindowPosition(target or self.frame)
end
function UI:ApplyWindowPosition(target)
    return ApplyWindowPosition(target or self.frame)
end

local function ApplyWindowStyle(frame)
    local db = ns.db
    local settings = db and db.settings or {}
    local alpha = tonumber(settings.windowAlpha) or 0.94
    alpha = math.max(0.35, math.min(1, alpha))
    local scale = tonumber(settings.windowScale) or 1
    scale = math.max(0.8, math.min(1.3, scale))
    if frame.SetAlpha then
        frame:SetAlpha(alpha)
    end
    if frame.SetScale then
        frame:SetScale(scale)
    end
end
UI.ApplyWindowStyle = ApplyWindowStyle

function UI:UpdateReloadButton()
    local button = self.reloadButton
    if not button then
        return
    end
    local pending = ns.Reload and ns.Reload:IsPending() or false
    if button.SetEnabled then
        button:SetEnabled(pending)
    end
    if button.label and self.SetTextColor then
        self:SetTextColor(button.label, pending and "accent" or "value")
    end
    if button.icon and self.SetTextureColor then
        self:SetTextureColor(button.icon, pending and "accent" or "text")
    end
    if self.activeTab and ns.Registry and type(self.UpdateModuleHeaderActions) == "function" then
        local module = ns.Registry:GetModule(self.activeTab)
        if module then
            self:UpdateModuleHeaderActions(module)
        end
    end
end

function UI:EnsureFrame()
    if self.frame then
        return self.frame
    end
    local frame = CreateFrame("Frame", "WarbandMateFrame", UIParent, "PortraitFrameTemplate")
    frame:SetSize(WINDOW_WIDTH, WINDOW_HEIGHT)
    frame:SetPoint("CENTER")
    if frame.SetFrameStrata then
        frame:SetFrameStrata("DIALOG")
    end
    if frame.SetToplevel then
        frame:SetToplevel(true)
    end
    if frame.SetClampedToScreen then
        frame:SetClampedToScreen(true)
    end
    if frame.SetMovable then
        frame:SetMovable(true)
    end
    if frame.EnableMouse then
        frame:EnableMouse(true)
    end
    if frame.RegisterForDrag then
        frame:RegisterForDrag("LeftButton")
    end
    ApplyWindowStyle(frame)

    local titleText = frame.TitleText or _G["WarbandMateFrameTitleText"]
    if titleText and titleText.SetText then
        titleText:SetText("WarbandMate")
        if UI.SetTextColor then
            UI:SetTextColor(titleText, "text")
        end
    end
    if frame.SetTitle then
        pcall(frame.SetTitle, frame, "WarbandMate")
    end
    local portraitAsset = "Interface\\AddOns\\WarbandMate\\media\\icon.tga"
    if frame.SetPortraitToAsset then
        pcall(frame.SetPortraitToAsset, frame, portraitAsset)
    elseif frame.Portrait and frame.Portrait.SetTexture then
        pcall(frame.Portrait.SetTexture, frame.Portrait, portraitAsset)
    elseif frame.portrait and frame.portrait.SetTexture then
        pcall(frame.portrait.SetTexture, frame.portrait, portraitAsset)
    end
    -- Native CircleMask spans 0..58 px inside the 62 px portrait texture, so
    -- its center is 2 px above the texture center. Crop horizontally 8..92% to
    -- fill the 58 px mask, and shift the vertical crop by 2/62 * 0.84 = 0.0271
    -- in texture space so the medallion sits exactly centered in the mask.
    local portrait = nil
    if type(frame.GetPortrait) == "function" then
        local ok, value = pcall(frame.GetPortrait, frame)
        if ok then
            portrait = value
        end
    end
    portrait = portrait or frame.Portrait or frame.portrait
    if portrait and portrait.SetTexCoord then
        pcall(portrait.SetTexCoord, portrait, 0.08, 0.92, 0.1071, 0.9471)
    elseif type(frame.SetPortraitTexCoord) == "function" then
        pcall(frame.SetPortraitTexCoord, frame, 0.08, 0.92, 0.1071, 0.9471)
    end
    local close = frame.CloseButton or _G["WarbandMateFrameCloseButton"]
    if close and close.SetScript then
        close:SetScript("OnClick", function()
            UI:Hide()
        end)
    end

    frame:SetScript("OnDragStart", function(self)
        if self.StartMoving then
            self:StartMoving()
        end
    end)
    frame:SetScript("OnDragStop", function(self)
        if self.StopMovingOrSizing then
            self:StopMovingOrSizing()
        end
        SaveWindowPosition(self)
    end)
    ApplyWindowPosition(frame)

    -- Bottom category strip (native character-panel tab style). Matches the
    -- system default: all tabs share the top edge attached to the frame bottom,
    -- selected tabs are 32px tall and extend 5px lower than 27px unselected tabs.
    local categoryHeight = UI.Style.sizes.tabHeight or 32
    local categoryHolder = CreateFrame("Frame", nil, frame)
    categoryHolder:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 10, 2)
    categoryHolder:SetSize(960, categoryHeight)
    frame.categoryHolder = categoryHolder
    self.categoryHolder = categoryHolder

    -- Layout tokens: the page body is an inset panel with symmetric left/right/
    -- bottom margins and uniform inner padding; top page tabs sit on its top edge
    -- and align with the page content column.
    local layout = UI.Style.spacing
    local tabHeight = UI.Style.sizes.tabHeight or 32
    local tabTop = layout.windowTabTop or 54
    local panelLeft = layout.windowPanelLeft or 16
    local panelRight = layout.windowPanelRight or 16
    local panelTop = layout.windowPanelTop or (tabTop + tabHeight)
    local panelBottom = layout.windowPanelBottom or 16
    local contentLeft = layout.windowContentLeft or (panelLeft + (layout.windowContentPaddingX or 20))
    local contentRight = layout.windowContentRight or (panelRight + (layout.windowContentPaddingX or 20))
    local contentTop = layout.windowContentTop or (panelTop + (layout.windowContentPaddingTop or 20))
    local contentBottom = layout.windowContentBottom or (panelBottom + (layout.windowContentPaddingBottom or 20))
    local baseLevel = (frame.GetFrameLevel and tonumber(frame:GetFrameLevel())) or 1

    -- Global reload indicator: disabled while all reload-marked settings match
    -- the loaded baseline; enabled when any requires a UI reload. Clicking it
    -- opens the host confirmation dialog before reloading.
    local reloadButton = self:CreateIconButton(frame, {
        name = "WarbandMateReloadButton",
        icon = "Interface\\Buttons\\UI-RefreshButton",
        size = 24,
        iconSize = 16,
        point = close and "RIGHT" or "TOPRIGHT",
        relativeTo = close or frame,
        relativePoint = close and "LEFT" or "TOPRIGHT",
        x = close and -2 or -38,
        y = close and 0 or -12,
        onClick = function()
            if ns.Reload and type(ns.Reload.OpenConfirmDialog) == "function" then
                ns.Reload:OpenConfirmDialog()
            end
        end,
    })
    if reloadButton.SetFrameLevel then
        reloadButton:SetFrameLevel(baseLevel + 12)
    end
    self:AttachTooltip(reloadButton, function()
        local pending = ns.Reload and ns.Reload:IsPending() or false
        if pending then
            return {
                title = ns.T("Reload Interface", "重载界面"),
                description = string.format(
                    ns.T("%d setting(s) changed. Click to review and reload the interface.",
                        "有 %d 项设置已更改，点击查看并重载界面。"),
                    ns.Reload:GetChangedCount()),
                footer = ns.T("Reload is required for these settings to take effect.",
                    "这些设置需要重载界面后才能生效。"),
            }
        end
        return {
            title = ns.T("Reload Interface", "重载界面"),
            description = ns.T("No reload required. This icon becomes available after changing settings that need a UI reload.",
                "当前无需重载界面。更改需要重载的设置后此图标才会可用。"),
        }
    end)
    self.reloadButton = reloadButton
    frame.reloadButton = reloadButton
    self:UpdateReloadButton()

    -- Content panel behind pages: warm dark gradient, soft bronze 1px edge and
    -- a faint top highlight; sized outside the padded content viewport so views
    -- keep their 948px coordinate system while gaining breathing room.
    local contentBackdrop = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    contentBackdrop:SetPoint("TOPLEFT", panelLeft, -panelTop)
    contentBackdrop:SetPoint("BOTTOMRIGHT", -panelRight, panelBottom)
    UI:StyleWindowPanel(contentBackdrop)
    if contentBackdrop.SetFrameLevel then
        contentBackdrop:SetFrameLevel(baseLevel + 2)
    end
    self.contentBackdrop = contentBackdrop

    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", contentLeft, -contentTop)
    content:SetPoint("BOTTOMRIGHT", -contentRight, contentBottom)
    if content.SetFrameLevel then
        content:SetFrameLevel(baseLevel + 4)
    end
    frame.content = content
    self.content = content

    -- Top page strip: aligned with the content column, drawn above the panel.
    local navHolder = CreateFrame("Frame", nil, frame)
    navHolder:SetPoint("TOPLEFT", contentLeft, -tabTop)
    navHolder:SetWidth(CONTENT_WIDTH)
    navHolder:SetHeight(tabHeight)
    if navHolder.SetFrameLevel then
        navHolder:SetFrameLevel(baseLevel + 8)
    end
    frame.navHolder = navHolder
    self.navHolder = navHolder

    self.categoryButtons = {}
    self.moduleButtons = {}

    frame:SetScript("OnHide", function(self)
        if self.StopMovingOrSizing then
            pcall(self.StopMovingOrSizing, self)
        end
        UI:CloseActivePopup()
        UI:ClearFocus()
    end)
    frame:SetScript("OnShow", function()
        UI:Refresh()
    end)
    frame:Hide()
    if UISpecialFrames then
        local exists = false
        for _, name in ipairs(UISpecialFrames) do
            if name == "WarbandMateFrame" then
                exists = true
                break
            end
        end
        if not exists then
            table.insert(UISpecialFrames, "WarbandMateFrame")
        end
    end
    self.frame = frame
    return frame
end

local function LayoutTabButton(button, label, x, y, width, height, anchorPoint)
    local text = button.Text or (button.GetFontString and button:GetFontString())
    if text and text.SetText then
        text:SetText(label or "")
    elseif button.SetText then
        button:SetText(label or "")
    end
    if button.ClearAllPoints then
        button:ClearAllPoints()
    end
    button:SetPoint(anchorPoint or "TOPLEFT", x, y)
    button:SetSize(width or 120, height or 32)
end

function UI:HighlightButton(button, active)
    if not button then
        return
    end
    if button.SetActive then
        button:SetActive(active and true or false)
        return
    end
    if active then
        if PanelTemplates_SelectTab then
            pcall(PanelTemplates_SelectTab, button)
        end
    else
        if PanelTemplates_DeselectTab then
            pcall(PanelTemplates_DeselectTab, button)
        end
    end
    local text = button.Text or button.label or (button.GetFontString and button:GetFontString())
    if text and text.SetTextColor then
        UI:SetTextColor(text, active and "accent" or "text")
    end
end

local function FitTabWidths(items, available, minWidth, maxWidth, gap)
    local UI = ns.UI
    if #items == 0 then
        return
    end
    local usable = math.max(40, available - math.max(0, #items - 1) * gap)
    local desired = {}
    local minimum = {}
    local totalDesired = 0
    local totalMinimum = 0
    -- Snap every tab width to whole pixels so borders/fills never land on
    -- fractional coordinates (which would blur 1 px edges).
    for index, item in ipairs(items) do
        local textWidth = UI:MeasureText(item.label or "", "tab")
        local wanted = math.max(minWidth, math.min(maxWidth, math.ceil(textWidth + 22)))
        local least = math.min(wanted, math.max(36, math.ceil(textWidth + 8)))
        desired[index] = wanted
        minimum[index] = least
        totalDesired = totalDesired + wanted
        totalMinimum = totalMinimum + least
    end
    if totalDesired <= usable then
        for index, item in ipairs(items) do
            item.width = math.floor(desired[index])
        end
        return
    end
    if totalMinimum >= usable then
        local factor = usable / math.max(1, totalMinimum)
        for index, item in ipairs(items) do
            item.width = math.max(28, math.floor(minimum[index] * factor))
        end
        return
    end
    local extraFactor = (usable - totalMinimum) / math.max(1, totalDesired - totalMinimum)
    for index, item in ipairs(items) do
        item.width = math.floor(minimum[index] + (desired[index] - minimum[index]) * extraFactor)
    end
end

local function GetGroupModules(module)
    local groupInfo = ns.Registry:GetModuleGroup(module)
    local group = groupInfo and ns.Registry:GetCategoryGroup(module.category, groupInfo.key)
    return group and group.modules or { module }, groupInfo
end

local function MeasureGroupSwitcher(modules)
    if not modules or #modules <= 1 then
        return nil, 0
    end
    local widths = {}
    local total = 0
    for index, sibling in ipairs(modules) do
        local label = sibling.title or sibling.id
        local width = math.max(52, math.min(190, math.ceil(UI:MeasureText(label, "tab") + 22)))
        widths[index] = width
        total = total + width
    end
    total = total + math.max(0, #modules - 1) * 4
    return widths, total
end

function UI:RefreshGroupSwitcher(module)
    if not module or not module._groupSwitchButtons then
        return
    end
    for siblingId, button in pairs(module._groupSwitchButtons) do
        if button.SetActive then
            button:SetActive(siblingId == module.id)
        end
    end
end

local function ModuleShowsHeaderActions(module)
    if not module or not module.hasSettings then
        return false
    end
    if module.configOnly or #(module.views or {}) == 0 then
        return true
    end
    return module._lastSubtab == (tostring(module.id) .. ".settings")
end

local function ModuleNeedsResetAction(module)
    if not module or not module.hasSettings or not ns.Storage then
        return false
    end
    if module.id == "suitesettings" then
        return ns.Storage.HasAnyNonDefaultSettings
            and ns.Storage:HasAnyNonDefaultSettings() or false
    end
    return ns.Storage.HasNonDefaultModuleSettings
        and ns.Storage:HasNonDefaultModuleSettings(module) or false
end

local function MeasureHeaderAction(label)
    return math.max(78, math.min(190, math.ceil(UI:MeasureText(label or "", "tab") + 24)))
end

local function OpenResetConfirmDialog(module)
    if not ModuleNeedsResetAction(module) or not UI.ShowConfirmDialog then
        return
    end
    if module.id == "suitesettings" then
        UI:ShowConfirmDialog({
            title = ns.T("Reset All Defaults", "恢复全部默认"),
            message = ns.T("Reset all WarbandMate settings on every page to their defaults?",
                "要把 WarbandMate 所有页面的设置都恢复为默认值吗？"),
            confirmText = ns.T("Reset", "重置"),
            danger = true,
            onConfirm = function()
                if ns.Settings and type(ns.Settings.ResetAllToDefaults) == "function" then
                    ns:SafeCall("settings:reset-all", ns.Settings.ResetAllToDefaults, ns.Settings)
                end
                if UI.UpdateModuleHeaderActions then
                    UI:UpdateModuleHeaderActions(module)
                end
            end,
        })
        return
    end
    UI:ShowConfirmDialog({
        title = ns.T("Reset to Defaults", "恢复默认"),
        message = ns.T("Reset all settings on this page to their defaults?",
            "要把此页面的所有设置恢复为默认值吗？"),
        confirmText = ns.T("Reset", "重置"),
        danger = true,
        onConfirm = function()
            if ns.Settings and type(ns.Settings.ResetModuleToDefaults) == "function" then
                ns:SafeCall("settings:reset:" .. module.id, ns.Settings.ResetModuleToDefaults, ns.Settings, module)
            end
            if UI.UpdateModuleHeaderActions then
                UI:UpdateModuleHeaderActions(module)
            end
        end,
    })
end

function UI:LayoutModuleHeaderToolbar(module)
    if not module or not module._header then
        return
    end
    local toolbar = module._header.toolbar
    if not toolbar then
        return
    end
    local controls = module._headerToolbarControls or {}
    local cursor = 0
    for index = #controls, 1, -1 do
        local control = controls[index]
        if control and control:IsShown() then
            if control.ClearAllPoints then
                control:ClearAllPoints()
            end
            control:SetPoint("RIGHT", toolbar, "RIGHT", -cursor, 0)
            cursor = cursor + (tonumber(control:GetWidth()) or 0) + 4
        end
    end
    local totalWidth = cursor > 0 and (cursor - 4) or 0
    module._headerToolbarWidth = totalWidth
    local description = module._header.descriptionText
    if description and description.SetWidth then
        description:SetWidth(math.max(150, CONTENT_WIDTH - totalWidth - 12))
    end
end

function UI:UpdateModuleHeaderActions(module)
    if not module then
        return
    end
    local showActions = ModuleShowsHeaderActions(module)
    local pendingReload = showActions and ns.Reload and ns.Reload:IsPending() or false
    local needsReset = showActions and ModuleNeedsResetAction(module) or false
    local reloadButton = module._headerReloadButton
    if reloadButton then
        if reloadButton.SetEnabled then
            reloadButton:SetEnabled(pendingReload)
        end
        if pendingReload then
            reloadButton:Show()
        else
            reloadButton:Hide()
        end
    end
    local resetButton = module._headerResetButton
    if resetButton then
        if resetButton.SetEnabled then
            resetButton:SetEnabled(needsReset)
        end
        if needsReset then
            resetButton:Show()
        else
            resetButton:Hide()
        end
    end
    self:LayoutModuleHeaderToolbar(module)
end

function UI:RebuildNav()
    local frame = self.frame
    if not frame then
        return
    end
    local categories = {}
    local seen = {}
    for _, category in ipairs(ns.CATEGORY_ORDER) do
        local modules = ns.Registry:GetCategoryModules(category)
        if #modules > 0 then
            categories[#categories + 1] = category
            seen[category] = true
        end
    end
    for cat in pairs(self.categoryButtons) do
        if not seen[cat] then
            self.categoryButtons[cat]:Hide()
        end
    end
    local categoryItems = {}
    for _, category in ipairs(categories) do
        categoryItems[#categoryItems + 1] = {
            category = category,
            label = ns.Registry.CategoryLabel(category),
        }
    end
    FitTabWidths(categoryItems, 944, 76, 190, 2)
    local x = 0
    for _, item in ipairs(categoryItems) do
        local catKey = item.category
        local label = item.label
        local width = item.width
        local button = self.categoryButtons[catKey]
        if not button then
            button = CreateFrame("Button", "WarbandMateCategory_" .. tostring(catKey),
                self.categoryHolder, "PanelTabButtonTemplate")
            if button.SetSize then
                button:SetSize(width, 26)
            end
            button:SetScript("OnClick", function()
                UI:SelectCategory(catKey)
            end)
            self.categoryButtons[catKey] = button
        end
        LayoutTabButton(button, label, x, 0, width, 27, "TOPLEFT")
        button:Show()
        x = x + width + 2
    end

    local activeCategory = self.activeCategory
    local groups = activeCategory and ns.Registry:GetCategoryGroups(activeCategory) or {}
    local navItems = {}
    local used = {}
    for _, group in ipairs(groups) do
        local groupKey = group.key
        used[groupKey] = true
        navItems[#navItems + 1] = {
            key = groupKey,
            group = group,
            label = group.label or groupKey,
        }
    end
    local spacing = UI.Style.spacing
    local tabHeight = UI.Style.sizes.tabHeight or 32
    FitTabWidths(navItems, spacing.contentWidth or 948, 52, 190, 4)
    local mx = 0
    local navLevel = (self.navHolder and self.navHolder.GetFrameLevel and tonumber(self.navHolder:GetFrameLevel())) or 1
    for _, item in ipairs(navItems) do
        local groupKey = item.key
        local label = item.label
        local width = item.width
        local button = self.moduleButtons[groupKey]
        if not button then
            button = UI:CreateTabButton(self.navHolder, {
                label = "",
                height = tabHeight,
                overlap = spacing.windowTabOverlap or 1,
                attached = true,
                onClick = function()
                    UI:SelectGroup(groupKey)
                end,
            })
            if button.SetFrameLevel then
                button:SetFrameLevel(navLevel + 1)
            end
            button.groupKey = groupKey
            self.moduleButtons[groupKey] = button
        end
        LayoutTabButton(button, label, mx, 0, width, tabHeight)
        if button.SetLabel then
            button:SetLabel(label)
        end
        button:Show()
        mx = mx + width + 4
    end
    for id, button in pairs(self.moduleButtons) do
        if not used[id] then
            button:Hide()
        end
    end
    local activeGroupKey = nil
    local activeModule = self.activeTab and ns.Registry:GetModule(self.activeTab) or nil
    if activeModule then
        local groupInfo = ns.Registry:GetModuleGroup(activeModule)
        activeGroupKey = groupInfo and groupInfo.key
    end
    for id, button in pairs(self.categoryButtons) do
        self:HighlightButton(button, id == activeCategory)
    end
    for id, button in pairs(self.moduleButtons) do
        self:HighlightButton(button, id == activeGroupKey)
    end
end

function UI:BuildModulePanel(module)
    if self.tabPanels[module.id] then
        return self.tabPanels[module.id]
    end
    local panel = CreateFrame("Frame", nil, self.content)
    panel:SetAllPoints(self.content)
    panel:Hide()
    self.tabPanels[module.id] = panel
    module._panel = panel

    local groupModules = GetGroupModules(module)
    local switcherWidths, switcherWidth = MeasureGroupSwitcher(groupModules)
    UI:AddPageHeader(panel, {
        title = module.title or module.id,
        description = module.description or "",
        toolbarWidth = switcherWidth > 0 and switcherWidth or nil,
    })
    module._header = panel
    local toolbarControls = {}
    if switcherWidth > 0 and panel.toolbar then
        local buttons = {}
        for index, sibling in ipairs(groupModules) do
            local siblingId = sibling.id
            local button = UI:CreateTabButton(panel.toolbar, {
                label = sibling.title or siblingId,
                height = 22,
                onClick = function()
                    UI:SelectTab(siblingId)
                end,
            })
            button:SetSize(switcherWidths[index], 22)
            button:Show()
            buttons[siblingId] = button
            toolbarControls[#toolbarControls + 1] = button
        end
        module._groupSwitchButtons = buttons
        UI:RefreshGroupSwitcher(module)
    end
    if panel.toolbar then
        local globalReset = module.id == "suitesettings"
        local resetLabel = globalReset
            and ns.T("Reset All Defaults", "恢复全部默认")
            or ns.T("Reset to Defaults", "恢复默认")
        local resetButton = UI:CreateButton(panel.toolbar, {
            text = resetLabel,
            width = MeasureHeaderAction(resetLabel),
            height = 22,
            variant = "default",
            onClick = function()
                OpenResetConfirmDialog(module)
            end,
        })
        resetButton:Hide()
        UI:AttachTooltip(resetButton, function()
            if globalReset then
                return {
                    title = ns.T("Reset All Defaults", "恢复全部默认"),
                    description = ns.T("Restore every WarbandMate setting on all pages to its default value.",
                        "将 WarbandMate 所有页面的设置项恢复为默认值。"),
                }
            end
            return {
                title = ns.T("Reset to Defaults", "恢复默认"),
                description = ns.T("Restore all settings on this page to their default values.",
                    "将此页面的所有设置恢复为默认值。"),
            }
        end)
        module._headerResetButton = resetButton
        toolbarControls[#toolbarControls + 1] = resetButton

        local reloadLabel = ns.T("Reload UI", "重载界面")
        local reloadButton = UI:CreateButton(panel.toolbar, {
            text = reloadLabel,
            width = MeasureHeaderAction(reloadLabel),
            height = 22,
            variant = "primary",
            onClick = function()
                if ns.Reload and type(ns.Reload.OpenConfirmDialog) == "function" then
                    ns.Reload:OpenConfirmDialog()
                end
            end,
        })
        reloadButton:Hide()
        UI:AttachTooltip(reloadButton, function()
            local count = ns.Reload and ns.Reload:GetChangedCount() or 0
            return {
                title = ns.T("Reload Interface", "重载界面"),
                description = string.format(
                    ns.T("%d setting(s) changed and require a UI reload to take effect.",
                        "有 %d 项设置已更改，需要重载界面后生效。"),
                    count),
            }
        end)
        module._headerReloadButton = reloadButton
        toolbarControls[#toolbarControls + 1] = reloadButton
    end
    module._headerToolbarControls = toolbarControls

    local views = module.views or {}
    local subEntries = {}
    if #views > 0 then
        for _, view in ipairs(views) do
            subEntries[#subEntries + 1] = {
                key = view.id or ("view" .. (#subEntries + 1)),
                label = view.title or view.id or module.title,
                kind = "view",
                view = view,
            }
        end
        if module.hasSettings then
            subEntries[#subEntries + 1] = {
                key = module.id .. ".settings",
                label = ns.T("Settings", "设置"),
                kind = "settings",
            }
        end
    else
        subEntries[1] = {
            key = module.id .. ".settings",
            label = ns.T("Settings", "设置"),
            kind = "settings",
        }
    end

    module._subtabEntries = subEntries
    module._subtabFrames = {}

    local needsTabBar = #subEntries > 1
    if needsTabBar then
        module._subtabButtons = UI:CreateSubTabBar(panel, subEntries, function(key)
            UI:ShowModuleSubtab(module, key)
        end, -UI.Style.spacing.subtabOffset)
    end

    local hostTop = needsTabBar and -UI.Style.spacing.subtabContentOffset or -UI.Style.spacing.pageHeaderHeight
    local host = CreateFrame("Frame", nil, panel)
    host:SetPoint("TOPLEFT", 0, hostTop)
    host:SetPoint("BOTTOMRIGHT", 0, 0)
    host:SetWidth(CONTENT_WIDTH)
    module._contentHost = host

    module._viewContext = CreateViewContext(module)
    module._subtabKeys = {}

    for _, entry in ipairs(subEntries) do
        local page = CreateFrame("Frame", nil, host)
        page:SetAllPoints(host)
        page:Hide()
        module._subtabFrames[entry.key] = page
        module._subtabKeys[#module._subtabKeys + 1] = entry.key
        if entry.kind == "settings" then
            module._settingsHost = page
            local ok, err = pcall(function()
                module._settingsController = ns.Settings:RenderModule(page, module)
            end)
            if not ok then
                UI:CreateLabel(page, {
                    kind = "bad",
                    text = ns.T("Failed to build settings: ", "构建设置失败：") .. tostring(err),
                    x = 0,
                    y = -4,
                })
            end
        else
            local view = entry.view
            entry.frame = page
            entry.key = entry.key
            local ok, err = pcall(view.create, page, module._viewContext)
            if not ok then
                UI:CreateLabel(page, {
                    kind = "bad",
                    text = ns.T("Failed to build page: ", "构建页面失败：") .. tostring(err),
                    x = 0,
                    y = -4,
                })
            end
        end
    end
    module._lastSubtab = module._lastSubtab or module._subtabKeys[1]
    self:UpdateModuleHeaderActions(module)
    return panel
end

function UI:ShowModuleSubtab(module, key)
    if not module or not module._subtabFrames then
        return
    end
    if not module._subtabFrames[key] then
        key = module._subtabKeys and module._subtabKeys[1]
    end
    if not key then
        return
    end
    module._lastSubtab = key
    module.activeSubtab = key
    if IsInCombat() then
        deferredCombat.subtabModule = module
        deferredCombat.subtabKey = key
        EnsureCombatDefer()
        return
    end
    for id, page in pairs(module._subtabFrames) do
        if id == key then
            page:Show()
        else
            page:Hide()
        end
    end
    if module._subtabButtons then
        UI:HighlightSubTabButtons(module._subtabButtons, key)
    end
    UI:RefreshModuleSubtab(module, key)
end

function UI:RefreshModuleSubtab(module, key)
    if not module then
        return
    end
    key = key or module._lastSubtab
    local entry
    for _, item in ipairs(module._subtabEntries or {}) do
        if item.key == key then
            entry = item
            break
        end
    end
    if not entry then
        return
    end
    if entry.kind == "settings" then
        if module._settingsController and module._settingsController.Sync then
            module._settingsController:Sync()
        end
    else
        local view = entry.view
        if entry.frame then
            if view.refresh then
                ns:SafeCall("view:refresh:" .. tostring(view.id or ""), view.refresh, entry.frame, module._viewContext)
            elseif entry.frame.refresh then
                ns:SafeCall("view:refresh:" .. tostring(view.id or ""), entry.frame.refresh, entry.frame)
            end
        end
    end
    self:UpdateModuleHeaderActions(module)
end

function UI:SelectCategory(category)
    local groups = ns.Registry:GetCategoryGroups(category)
    if #groups == 0 then
        return
    end
    self.activeCategory = category
    local current = self.activeTab and ns.Registry:GetModule(self.activeTab)
    if current and current.category == category then
        self:RebuildNav()
        self:Refresh()
    else
        local firstGroup = groups[1]
        local target = firstGroup.modules[1]
        local preferred = self.groupLastTab[GroupMemoryKey(category, firstGroup.key)]
        if preferred then
            for _, module in ipairs(firstGroup.modules) do
                if module.id == preferred then
                    target = module
                    break
                end
            end
        end
        self:SelectTab(target.id)
    end
end

function UI:SelectGroup(groupKey)
    local category = self.activeCategory
    if not category then
        return false
    end
    local group = ns.Registry:GetCategoryGroup(category, groupKey)
    if not group or #(group.modules or {}) == 0 then
        return false
    end
    local target = group.modules[1]
    local preferred = self.groupLastTab[GroupMemoryKey(category, groupKey)]
    if preferred then
        for _, module in ipairs(group.modules) do
            if module.id == preferred then
                target = module
                break
            end
        end
    end
    return self:SelectTab(target.id)
end

function UI:SelectTab(id)
    local module = ns.Registry:GetModule(id)
    if not module then
        return false
    end
    if IsInCombat() then
        deferredCombat.tab = id
        EnsureCombatDefer()
        return true
    end
    self:EnsureFrame()
    UI:CloseActivePopup()
    UI:ClearFocus()
    self.activeCategory = module.category
    self.activeTab = id
    local groupInfo = ns.Registry:GetModuleGroup(module)
    if groupInfo then
        self.groupLastTab[GroupMemoryKey(module.category, groupInfo.key)] = id
    end
    for otherID, panel in pairs(self.tabPanels) do
        if otherID ~= id then
            panel:Hide()
        end
    end
    local panel = self:BuildModulePanel(module)
    self:RebuildNav()
    panel:Show()
    self:RefreshGroupSwitcher(module)
    if module._lastSubtab then
        self:ShowModuleSubtab(module, module._lastSubtab)
    end
    return true
end

function UI:Refresh()
    if IsInCombat() then
        deferredCombat.refresh = true
        EnsureCombatDefer()
        return
    end
    if ns.Reload then
        ns.Reload:Evaluate()
    end
    if not self.frame or not self.frame:IsShown() then
        return
    end
    if not self.activeTab then
        return
    end
    local module = ns.Registry:GetModule(self.activeTab)
    if module then
        self:RefreshModuleSubtab(module, module._lastSubtab)
    end
end

function UI:RequestRefresh()
    if ns.Reload then
        ns.Reload:Evaluate()
    end
    if self.refreshQueued then
        return
    end
    self.refreshQueued = true
    local function run()
        UI.refreshQueued = false
        if UI.frame and UI.frame:IsShown() then
            UI:Refresh()
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.15, run)
    else
        run()
    end
end

function UI:Show()
    if IsInCombat() then
        deferredCombat.visibility = "show"
        EnsureCombatDefer()
        return
    end
    local frame = self:EnsureFrame()
    if not self.activeTab then
        local modules = ns.Registry:GetModules()
        if #modules > 0 then
            self:SelectTab(modules[1].id)
        end
    end
    ApplyWindowStyle(frame)
    self:UpdateReloadButton()
    frame:Show()
    self:Refresh()
end

function UI:Hide()
    if IsInCombat() then
        deferredCombat.visibility = "hide"
        EnsureCombatDefer()
        return
    end
    if self.frame then
        self.frame:Hide()
    end
end

function UI:Toggle()
    if self.frame and self.frame:IsShown() then
        self:Hide()
    else
        self:Show()
    end
end

function UI:OpenTab(id)
    local module = ns.Registry:GetModule(id)
    if not module then
        return false
    end
    if IsInCombat() then
        deferredCombat.tab = id
        deferredCombat.visibility = "show"
        EnsureCombatDefer()
        return true
    end
    self:SelectTab(id)
    self.frame:Show()
    self:Refresh()
    return true
end

function UI:OpenSettings(moduleId)
    moduleId = moduleId or "suitesettings"
    local module = ns.Registry:GetModule(moduleId)
    if not module then
        return false
    end
    if IsInCombat() then
        deferredCombat.tab = module.id
        deferredCombat.visibility = "show"
        if module.hasSettings then
            deferredCombat.subtabModule = module
            deferredCombat.subtabKey = module.id .. ".settings"
        end
        EnsureCombatDefer()
        return true
    end
    self:OpenTab(module.id)
    if module.hasSettings then
        local settingsKey = module.id .. ".settings"
        if module._subtabFrames and module._subtabFrames[settingsKey] then
            self:ShowModuleSubtab(module, settingsKey)
        end
    end
    return true
end

function UI:OpenSetting(controlId)
    local module = ns.Registry:GetControl(controlId)
    if not module then
        return false
    end
    self:OpenSettings(module.id)
    if module._settingsController and module._settingsController.Highlight then
        module._settingsController:Highlight(controlId)
    end
    return true
end

-- Search popup -----------------------------------------------------------------
function UI:EnsureSearchFrame()
    if self.searchFrame then
        return self.searchFrame
    end
    local frame = self:CreatePopupWindow({
        name = "WarbandMateSearch",
        title = ns.T("Search Settings", "搜索设置"),
        width = 580,
        height = 480,
    })
    local searchBox = self:CreateSearchBox(frame, {
        x = 18,
        y = -44,
        width = 520,
        height = 24,
        placeholder = ns.T("Search pages and settings…", "搜索页面与设置项…"),
        debounce = 0.08,
        onChange = function(text)
            UI:UpdateSearchResults(text)
        end,
        onEnter = function(text)
            UI:UpdateSearchResults(text)
        end,
    })
    frame.searchBox = searchBox
    frame.input = searchBox.edit
    local listHolder = CreateFrame("Frame", nil, frame)
    listHolder:SetPoint("TOPLEFT", 18, -82)
    listHolder:SetPoint("BOTTOMRIGHT", -18, 18)
    local view = self:CreateList(listHolder, {
        rowHeight = 44,
        rowWidth = 500,
        rightInset = 24,
        onSelect = function(entry)
            frame:Hide()
            if entry.controlId then
                UI:OpenSetting(entry.controlId)
            elseif entry.openSettings then
                UI:OpenSettings(entry.moduleId)
            else
                UI:OpenTab(entry.tabId or entry.moduleId)
            end
        end,
        onBind = function(row, entry)
            if not row.name then
                row.name = self:CreateLabel(row, {
                    kind = "body",
                    x = 8,
                    y = -4,
                    width = 470,
                })
                row.path = self:CreateLabel(row, {
                    kind = "secondary",
                    x = 8,
                    y = -24,
                    width = 470,
                })
            end
            if entry then
                row.name:SetText(tostring(entry.name or ""))
                row.path:SetText(tostring(entry.path or "") .. (entry.description ~= "" and (" — " .. entry.description) or ""))
            end
        end,
    })
    frame.listView = view
    frame.empty = self:CreateEmptyState(listHolder, {
        text = ns.T("No matching settings.", "没有匹配的设置项。"),
        x = 6,
        y = -42,
        width = 440,
    })
    self.searchFrame = frame
    return frame
end

function UI:UpdateSearchResults(query)
    local frame = self.searchFrame
    if not frame then
        return
    end
    local results = ns.Registry:Search(query or "")
    frame.listView:SetData(results)
    if frame.empty then
        frame.empty:SetShown(#results == 0)
    end
end

function UI:OpenSearch(query)
    local frame = self:EnsureSearchFrame()
    frame:Show()
    if query and query ~= "" then
        frame.searchBox:SetText(query)
        self:UpdateSearchResults(query)
    else
        frame.searchBox:SetText("")
        self:UpdateSearchResults("")
        frame.searchBox:Focus()
    end
    return true
end
