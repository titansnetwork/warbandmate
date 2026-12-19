local addonName, ns = ...

-- Shared host UI setup helpers. This file registers no module and has no
-- side effects at load time; callers invoke these helpers explicitly.

local SuiteSetup = {}
ns.SuiteSetup = SuiteSetup

local EMPTY_SETTINGS = {}

local function GetStoredSettings()
    local db = ns.db
    if type(db) ~= "table" then
        return EMPTY_SETTINGS
    end
    local settings = db.settings
    if type(settings) ~= "table" then
        return EMPTY_SETTINGS
    end
    return settings
end

local function Clamp(value, minValue, maxValue, fallback)
    local number = tonumber(value)
    if not number or number ~= number then
        return fallback
    end
    if number < minValue then
        return minValue
    end
    if number > maxValue then
        return maxValue
    end
    return number
end

function SuiteSetup:ApplyWindowStyle()
    local UI = ns.UI
    local frame = UI and UI.frame
    if not frame then
        -- The main window is created lazily. UI:EnsureFrame applies the stored
        -- style on creation and UI:Show applies it again before showing.
        return false
    end

    local settings = GetStoredSettings()
    local alpha = Clamp(settings.windowAlpha, 0.35, 1, 0.94)
    local scale = Clamp(settings.windowScale, 0.8, 1.3, 1)

    local ok, err = pcall(function()
        if frame.SetAlpha then
            frame:SetAlpha(alpha)
        end
        if frame.SetScale then
            frame:SetScale(scale)
        end
    end)
    if not ok then
        ns:Debug("SuiteSetup:ApplyWindowStyle failed: " .. tostring(err))
        return false
    end
    return true
end

local minimapButton
local minimapEventsRegistered = false
local DEFAULT_MINIMAP_ANGLE = 45
-- Small outward offset keeps the circular button disc comfortably overlapping
-- the minimap rim instead of floating mostly outside it.
local MINIMAP_EDGE_OFFSET = 2

local function GetMinimapRadius()
    if not Minimap then
        return 80
    end
    local width = (Minimap.GetWidth and tonumber(Minimap:GetWidth())) or 140
    local height = (Minimap.GetHeight and tonumber(Minimap:GetHeight())) or width
    if width < 60 then
        return 80
    end
    return math.max(width, height) / 2 + MINIMAP_EDGE_OFFSET
end

local function GetMinimapAngle()
    local settings = GetStoredSettings()
    return Clamp(settings.minimapAngle, 0, 360, DEFAULT_MINIMAP_ANGLE)
end

function SuiteSetup:UpdateMinimapButtonPosition()
    local button = minimapButton
    if not button or not Minimap then
        return false
    end
    local angle = math.rad(GetMinimapAngle())
    local radius = GetMinimapRadius()
    local x, y = math.cos(angle), math.sin(angle)
    -- Square minimaps (third-party UI skins) need the button pushed out to the
    -- square rim instead of the circular one.
    if type(GetMinimapShape) == "function" then
        local ok, shape = pcall(GetMinimapShape)
        if ok and shape == "SQUARE" then
            local scale = 1 / math.max(math.abs(x), math.abs(y), 0.001)
            x, y = x * scale, y * scale
        end
    end
    if button.ClearAllPoints then
        pcall(button.ClearAllPoints, button)
    end
    if button.SetPoint then
        pcall(button.SetPoint, button, "CENTER", Minimap, "CENTER", x * radius, y * radius)
    end
    return true
end

function SuiteSetup:SetMinimapAngle(angle)
    local settings = GetStoredSettings()
    local value = Clamp(angle, 0, 360, DEFAULT_MINIMAP_ANGLE)
    if settings then
        settings.minimapAngle = value
    end
    self:UpdateMinimapButtonPosition()
    return value
end

function SuiteSetup:ResetMinimapButtonPosition()
    local value = self:SetMinimapAngle(DEFAULT_MINIMAP_ANGLE)
    if ns.UI and ns.UI.RequestRefresh then
        pcall(ns.UI.RequestRefresh, ns.UI)
    end
    return value
end

local function AttachMinimapDragging(button)
    if not button or type(button.SetScript) ~= "function" then
        return
    end
    pcall(button.SetScript, button, "OnDragStart", function(self)
        self._wmMinimapDragging = true
        if self.LockHighlight then
            pcall(self.LockHighlight, self)
        end
    end)
    pcall(button.SetScript, button, "OnDragStop", function(self)
        self._wmMinimapDragging = false
        if self.UnlockHighlight then
            pcall(self.UnlockHighlight, self)
        end
        if ns.UI and ns.UI.RequestRefresh then
            pcall(ns.UI.RequestRefresh, ns.UI)
        end
    end)
    pcall(button.SetScript, button, "OnUpdate", function(self)
        if not self._wmMinimapDragging or not Minimap then
            return
        end
        if type(GetCursorPosition) ~= "function" then
            return
        end
        local okCursor, rawX, rawY = pcall(GetCursorPosition)
        if not okCursor or type(rawX) ~= "number" or type(rawY) ~= "number" then
            return
        end
        local scale = (Minimap.GetEffectiveScale and tonumber(Minimap:GetEffectiveScale())) or 1
        if not scale or scale <= 0 then
            scale = 1
        end
        local okCenter, cx, cy = pcall(Minimap.GetCenter, Minimap)
        if not okCenter or type(cx) ~= "number" or type(cy) ~= "number" then
            return
        end
        local mx, my = rawX / scale, rawY / scale
        local angle = math.deg(math.atan2(my - cy, mx - cx))
        if angle < 0 then
            angle = angle + 360
        elseif angle >= 360 then
            angle = angle - 360
        end
        local settings = GetStoredSettings()
        if settings then
            settings.minimapAngle = angle
        end
        SuiteSetup:UpdateMinimapButtonPosition()
    end)
end

local function EnsureMinimapEvents()
    if minimapEventsRegistered then
        return
    end
    if type(ns.API) ~= "table" or type(ns.API.RegisterEvent) ~= "function" then
        return
    end
    minimapEventsRegistered = true
    pcall(ns.API.RegisterEvent, ns.API, "DISPLAY_SIZE_CHANGED", function()
        SuiteSetup:UpdateMinimapButtonPosition()
    end)
    pcall(ns.API.RegisterEvent, ns.API, "UI_SCALE_CHANGED", function()
        SuiteSetup:UpdateMinimapButtonPosition()
    end)
end

function SuiteSetup:EnsureMinimapButton()
    if minimapButton then
        return minimapButton
    end
    if type(CreateFrame) ~= "function" or not Minimap then
        return nil
    end
    local UI = ns.UI
    if not UI or type(UI.CreateMinimapButton) ~= "function" then
        return nil
    end
    local button = UI:CreateMinimapButton(Minimap, {
        name = "WarbandMateMinimapButton",
        size = 32,
        iconSize = 18,
        backgroundSize = 24,
        borderSize = 50,
        icon = "Interface\\AddOns\\WarbandMate\\media\\icon_minimap.tga",
        iconTexCoord = { 0, 1, 0, 1 },
        onClick = function(_, mouseButton)
            if not ns.UI then
                return
            end
            if mouseButton == "RightButton" then
                ns.UI:OpenSettings("suitesettings")
            else
                ns.UI:Toggle()
            end
        end,
        tooltip = function()
            return {
                title = "WarbandMate",
                footer = ns.T("Left click: toggle window · Right click: settings · Drag: move",
                    "左键：打开/关闭窗口 · 右键：打开设置 · 拖动：移动位置"),
            }
        end,
    })
    minimapButton = button
    AttachMinimapDragging(button)
    EnsureMinimapEvents()
    self:UpdateMinimapButtonPosition()
    return button
end

function SuiteSetup:RefreshVisibility()
    local settings = GetStoredSettings()
    local show = settings.showMinimapButton ~= false
    if not show then
        if minimapButton then
            minimapButton:Hide()
        end
        return true
    end
    local button = self:EnsureMinimapButton()
    if button then
        button:Show()
        self:UpdateMinimapButtonPosition()
    end
    return true
end
