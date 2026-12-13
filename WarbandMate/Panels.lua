local addonName, ns = ...
local L = ns.L

local Panels = {}
ns.Panels = Panels
ns:RegisterModule("Panels", Panels)

Panels.hud = {}
Panels.hudOrder = {}
Panels.windows = {}
Panels.activeToasts = {}
Panels.editMode = false
Panels.banner = nil

local BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local EDIT_BACKDROP = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 2,
}

local function UIStore()
    ns.settings.ui = ns.settings.ui or {}
    ns.settings.ui.hud = ns.settings.ui.hud or {}
    ns.settings.ui.windows = ns.settings.ui.windows or {}
    ns.settings.ui.toasts = ns.settings.ui.toasts or {}
    return ns.settings.ui
end

local function AbsolutePoint(frame)
    local left, bottom = frame:GetLeft(), frame:GetBottom()
    local scale = frame:GetEffectiveScale()
    local uiScale = UIParent:GetEffectiveScale()
    if left and bottom and scale and uiScale and uiScale ~= 0 then
        return "BOTTOMLEFT", left * scale / uiScale, bottom * scale / uiScale
    end
    local point, _, _, x, y = frame:GetPoint(1)
    return point or "CENTER", x or 0, y or 0
end

local function Clamp(value, minimum, maximum)
    if minimum and value < minimum then
        return minimum
    end
    if maximum and value > maximum then
        return maximum
    end
    return value
end

function Panels:SaveFrame(kind, id, frame)
    frame = frame or (self.hud[id] and self.hud[id].frame) or (self.windows[id] and self.windows[id].frame)
    if not frame then
        return nil
    end

    local store = UIStore()
    local collection = kind == "window" and store.windows or store.hud
    local state = collection[id] or {}
    local point, x, y = AbsolutePoint(frame)
    state.point = point
    state.x = x
    state.y = y
    state.width = math.floor((frame:GetWidth() or 0) + 0.5)
    state.height = math.floor((frame:GetHeight() or 0) + 0.5)
    state.scale = (frame.GetScale and frame:GetScale()) or 1
    collection[id] = state
    return state
end

function Panels:ApplyGeometry(frame, state, defaults)
    local point = state.point or (defaults and defaults.point) or "CENTER"
    frame:SetScale(state.scale or (defaults and defaults.scale) or 1)
    if state.width or (defaults and defaults.width) then
        frame:SetWidth(state.width or defaults.width)
    end
    if state.height or (defaults and defaults.height) then
        frame:SetHeight(state.height or defaults.height)
    end
    frame:ClearAllPoints()
    frame:SetPoint(point, UIParent, point, state.x or 0, state.y or 0)
    frame:SetClampedToScreen(true)
end

function Panels:RegisterWindow(id, frame, options)
    options = options or {}
    local store = UIStore()
    local state = store.windows[id]
    if not state then
        local legacy = options.legacy
        state = {
            point = (legacy and legacy.point) or (options.defaults and options.defaults.point) or "CENTER",
            x = (legacy and legacy.x) or (options.defaults and options.defaults.x) or 0,
            y = (legacy and legacy.y) or (options.defaults and options.defaults.y) or 0,
            width = (legacy and legacy.width) or (options.defaults and options.defaults.width),
            height = (legacy and legacy.height) or (options.defaults and options.defaults.height),
            scale = (legacy and legacy.scale) or 1,
        }
        store.windows[id] = state
    end

    self.windows[id] = { id = id, frame = frame, options = options }
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    self:ApplyGeometry(frame, state, options.defaults)
    if options.onStateChange then
        options.onStateChange(state)
    end
    return self.windows[id]
end

function Panels:ApplyWindow(id)
    local entry = self.windows[id]
    if not entry then
        return false
    end
    local state = UIStore().windows[id] or {}
    self:ApplyGeometry(entry.frame, state, entry.options.defaults)
    return true
end

function Panels:GetHUDState(entry)
    local store = UIStore().hud
    local state = store[entry.id]
    if not state then
        local legacy = entry.options.legacy
        local defaults = entry.options.defaults and entry.options.defaults() or {}
        state = {
            point = (legacy and legacy.point) or defaults.point or "CENTER",
            x = (legacy and legacy.x) or defaults.x or 0,
            y = (legacy and legacy.y) or defaults.y or 0,
            width = (legacy and legacy.width) or defaults.width,
            height = (legacy and legacy.height) or defaults.height,
            scale = 1,
            locked = true,
            clickThrough = defaults.clickThrough and true or false,
        }
        store[entry.id] = state
    end
    return state
end

function Panels:ApplyHUD(entry)
    local state = self:GetHUDState(entry)
    self:ApplyGeometry(entry.frame, state, entry.options.defaults and entry.options.defaults() or {})

    local clickThrough = state.clickThrough and true or false
    if entry.options.getClickThrough then
        clickThrough = entry.options.getClickThrough(state) and true or false
    end

    if self.editMode then
        entry.frame:EnableMouse(false)
        if entry.overlay then
            entry.overlay:Show()
        end
    else
        if entry.overlay then
            entry.overlay:Hide()
        end
        entry.frame:EnableMouse(not clickThrough)
    end

    if entry.options.onStateChange then
        entry.options.onStateChange(state, self.editMode)
    end
end

function Panels:CreateOverlay(entry)
    local frame = entry.frame
    if not frame or not UIParent then
        return nil
    end

    local overlay = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    overlay:SetAllPoints(frame)
    overlay:SetFrameStrata("DIALOG")
    overlay:SetFrameLevel(200)
    overlay:SetBackdrop(EDIT_BACKDROP)
    overlay:SetBackdropColor(1, 0.82, 0.25, 0.06)
    overlay:SetBackdropBorderColor(1, 0.82, 0.25, 0.9)
    overlay:EnableMouse(true)
    overlay:RegisterForDrag("LeftButton")

    local title = overlay:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    title:SetPoint("TOPLEFT", 8, -6)
    title:SetText(entry.title or entry.id)
    title:SetTextColor(1, 0.86, 0.35)
    overlay.title = title

    local hint = overlay:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", 8, 6)
    hint:SetText(L.WM_PANELS_EDIT_HINT or "Drag to move, lower-right to resize")
    overlay.hint = hint

    local grip = CreateFrame("Frame", nil, overlay)
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:EnableMouse(true)
    local gripTexture = grip:CreateTexture(nil, "ARTWORK")
    gripTexture:SetAllPoints()
    gripTexture:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")

    local function SaveAndRefresh()
        Panels:SaveFrame("hud", entry.id, frame)
        Panels:RefreshHUD(entry.id)
    end

    overlay:SetScript("OnDragStart", function()
        frame:SetMovable(true)
        frame:StartMoving()
    end)
    overlay:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        SaveAndRefresh()
    end)

    grip:SetScript("OnMouseDown", function()
        frame:SetResizable(true)
        frame:StartSizing("BOTTOMRIGHT")
    end)
    grip:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
        frame:SetResizable(false)
        SaveAndRefresh()
    end)

    local smaller = CreateFrame("Button", nil, overlay, "UIPanelButtonTemplate")
    smaller:SetSize(22, 18)
    smaller:SetPoint("TOPRIGHT", overlay, "TOPRIGHT", -30, -4)
    smaller:SetText("-")
    smaller:SetScript("OnClick", function()
        local state = Panels:GetHUDState(entry)
        state.scale = Clamp((state.scale or 1) - 0.05, 0.7, 1.5)
        Panels:ApplyHUD(entry)
        Panels:SaveFrame("hud", entry.id, frame)
    end)

    local larger = CreateFrame("Button", nil, overlay, "UIPanelButtonTemplate")
    larger:SetSize(22, 18)
    larger:SetPoint("TOPRIGHT", overlay, "TOPRIGHT", -6, -4)
    larger:SetText("+")
    larger:SetScript("OnClick", function()
        local state = Panels:GetHUDState(entry)
        state.scale = Clamp((state.scale or 1) + 0.05, 0.7, 1.5)
        Panels:ApplyHUD(entry)
        Panels:SaveFrame("hud", entry.id, frame)
    end)

    overlay:Hide()
    entry.overlay = overlay
    return overlay
end

function Panels:RegisterHUD(id, frame, options)
    options = options or {}
    local entry = {
        id = id,
        frame = frame,
        options = options,
        title = options.title or id,
    }
    self.hud[id] = entry
    if not self.hudOrder[id] then
        self.hudOrder[id] = true
    end
    frame:SetMovable(true)

    if frame.SetMinResize and (options.minWidth or options.minHeight) then
        frame:SetMinResize(options.minWidth or 120, options.minHeight or 80)
    end
    if frame.SetMaxResize and (options.maxWidth or options.maxHeight) then
        frame:SetMaxResize(options.maxWidth or 600, options.maxHeight or 800)
    end

    self:CreateOverlay(entry)
    self:ApplyHUD(entry)
    return entry
end

function Panels:UnregisterHUD(id)
    local entry = self.hud[id]
    if entry and entry.overlay then
        entry.overlay:Hide()
        if entry.overlay.SetParent then
            entry.overlay:SetParent(nil)
        end
    end
    self.hud[id] = nil
    self.hudOrder[id] = nil
end

function Panels:RefreshHUD(id)
    local entry = self.hud[id]
    if entry then
        self:ApplyHUD(entry)
    end
    return true
end

function Panels:EnsureBanner()
    if self.banner then
        return self.banner
    end

    local banner = CreateFrame("Frame", "WarbandMateEditBanner", UIParent, "BackdropTemplate")
    banner:SetSize(470, 46)
    banner:SetPoint("TOP", UIParent, "TOP", 0, -120)
    banner:SetFrameStrata("DIALOG")
    banner:SetBackdrop(BACKDROP)
    banner:SetBackdropColor(1, 1, 1, 0.97)
    banner:SetBackdropBorderColor(1, 1, 1, 1)

    local title = banner:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("LEFT", 14, 0)
    title:SetText(L.WM_PANELS_EDIT_TITLE or "Layout edit mode")
    title:SetTextColor(1, 0.84, 0.3)

    local hint = banner:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hint:SetPoint("LEFT", title, "RIGHT", 10, 0)
    hint:SetText(L.WM_PANELS_EDIT_BANNER or "")

    local done = CreateFrame("Button", nil, banner, "UIPanelButtonTemplate")
    done:SetSize(80, 22)
    done:SetPoint("RIGHT", -12, 0)
    done:SetText(L.WM_PANELS_DONE or "Done")
    done:SetScript("OnClick", function()
        Panels:SetEditMode(false)
    end)

    banner:SetScript("OnHide", function()
        if Panels.editMode and not Panels.disabling then
            Panels:SetEditMode(false)
        end
    end)
    table.insert(UISpecialFrames, "WarbandMateEditBanner")

    banner:Hide()
    self.banner = banner
    return banner
end

function Panels:SetEditMode(enabled)
    enabled = enabled and true or false
    if self.editMode == enabled then
        return
    end
    self.editMode = enabled

    if enabled then
        for _, id in pairs(self.hudOrder) do
            local entry = self.hud[id]
            if entry then
                entry.wasShown = entry.frame:IsShown()
                entry.frame:Show()
                self:ApplyHUD(entry)
            end
        end
        self:EnsureBanner():Show()
        ns:Print(L.WM_PANELS_EDIT_ON or "Layout edit mode on.")
    else
        for _, id in pairs(self.hudOrder) do
            local entry = self.hud[id]
            if entry then
                self:ApplyHUD(entry)
                if entry.wasShown == false then
                    entry.frame:Hide()
                end
                entry.wasShown = nil
            end
        end
        if self.banner then
            self.disabling = true
            self.banner:Hide()
            self.disabling = false
        end
        ns:Print(L.WM_PANELS_EDIT_OFF or "Layout edit mode off.")
    end
end

function Panels:ToggleEditMode()
    self:SetEditMode(not self.editMode)
end

function Panels:ResetLayout()
    local store = UIStore()
    store.hud = {}
    store.windows = {}
    for _, id in pairs(self.hudOrder) do
        local entry = self.hud[id]
        if entry then
            entry.frame:SetScale(1)
            self:ApplyHUD(entry)
        end
    end
    for id, entry in pairs(self.windows) do
        self:ApplyWindow(id)
    end
    ns:Print(L.WM_PANELS_RESET_DONE or "Layout reset.")
end

function Panels:SetPanelShown(id, shown)
    local entry = self.hud[id] or self.windows[id]
    if not entry then
        return false
    end
    entry.frame:SetShown(shown and true or false)
    return true
end

function Panels:TogglePanel(id)
    local entry = self.hud[id] or self.windows[id]
    if not entry then
        return false
    end
    entry.frame:SetShown(not entry.frame:IsShown())
    return true
end

-- Toasts --------------------------------------------------------------------

function Panels:LayoutToasts()
    local settings = UIStore().toasts
    local baseY = settings.y or -170
    local spacing = settings.spacing or 6
    local offset = 0
    for _, entry in ipairs(self.activeToasts) do
        local frame = entry.frame
        frame:ClearAllPoints()
        frame:SetPoint("TOP", UIParent, "TOP", 0, baseY - offset)
        offset = offset + (frame:GetHeight() or 64) + spacing
    end
end

function Panels:HideToast(id)
    for index = #self.activeToasts, 1, -1 do
        local entry = self.activeToasts[index]
        if entry.id == id then
            table.remove(self.activeToasts, index)
            entry.frame:Hide()
            entry.frame:SetAlpha(1)
        end
    end
    self:LayoutToasts()
end

function Panels:ShowToast(id, frame, duration)
    if not frame then
        return
    end

    for index = #self.activeToasts, 1, -1 do
        if self.activeToasts[index].id == id then
            table.remove(self.activeToasts, index)
        end
    end

    local entry = {
        id = id,
        frame = frame,
        expires = (GetTime and GetTime() or 0) + (duration or 3),
        fading = false,
    }
    self.activeToasts[#self.activeToasts + 1] = entry
    frame:SetAlpha(1)
    frame:Show()
    self:LayoutToasts()

    if C_Timer and C_Timer.After then
        C_Timer.After(duration or 3, function()
            for _, active in ipairs(Panels.activeToasts) do
                if active == entry and not active.fading then
                    active.fading = true
                    if UIFrameFadeOut then
                        pcall(UIFrameFadeOut, frame, 0.3, 1, 0)
                    end
                    C_Timer.After(0.32, function()
                        if not active.fading then
                            return
                        end
                        for index = #Panels.activeToasts, 1, -1 do
                            if Panels.activeToasts[index] == active then
                                table.remove(Panels.activeToasts, index)
                            end
                        end
                        frame:Hide()
                        frame:SetAlpha(1)
                        Panels:LayoutToasts()
                    end)
                end
            end
        end)
    else
        frame:Hide()
    end
end

-- Commands ------------------------------------------------------------------

ns:RegisterCommand("edit", {
    usage = "/wm edit",
    help = L.WM_COMMANDS_EDIT or "Toggle layout edit mode",
    run = function()
        Panels:ToggleEditMode()
    end,
})

ns:RegisterCommand("panel", {
    usage = "/wm panel <fishing|stats> [on|off]",
    help = L.WM_COMMANDS_PANEL or "Toggle a HUD panel",
    run = function(rest)
        local id, action = (rest or ""):match("^(%S*)%s*(.*)$")
        id = (id or ""):lower()
        action = (action or ""):lower()
        if id == "" then
            ns:Print(L.WM_PANELS_PANEL_USAGE or "/wm panel <fishing|stats> [on|off]")
            return
        end
        if id == "fishing" then
            id = "fishingStats"
        elseif id == "stats" then
            id = "statsPanel"
        end
        local entry = Panels.hud[id]
        if not entry then
            ns:Print(string.format(L.WM_PANELS_UNKNOWN or "Unknown panel: %s", id))
            return
        end
        if action == "on" then
            Panels:SetPanelShown(id, true)
        elseif action == "off" then
            Panels:SetPanelShown(id, false)
        else
            Panels:TogglePanel(id)
        end
    end,
})

ns:RegisterCommand("resetlayout", {
    usage = "/wm resetlayout",
    help = L.WM_COMMANDS_RESET_LAYOUT or "Reset window and HUD positions",
    aliases = { "resetui" },
    run = function()
        Panels:ResetLayout()
    end,
})

function Panels:OnEnable()
    ns:RegisterEvent("PLAYER_REGEN_DISABLED", function()
        if self.editMode then
            self:SetEditMode(false)
        end
    end)
end
