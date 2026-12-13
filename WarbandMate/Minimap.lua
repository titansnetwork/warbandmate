local addonName, ns = ...
local L = ns.L

local MinimapButton = {}
ns.MinimapButton = MinimapButton
ns:RegisterModule("MinimapButton", MinimapButton)

MinimapButton.button = nil

local ICON = "Interface\\AddOns\\WarbandMate\\media\\icon.tga"
local DEFAULT_ANGLE = 45
local EDGE_OFFSET = 10

local function GetRadius()
    if not Minimap then
        return 80
    end
    local width = (Minimap.GetWidth and Minimap:GetWidth()) or 140
    local height = (Minimap.GetHeight and Minimap:GetHeight()) or width
    if width < 60 then
        return 80
    end
    return math.max(width, height) / 2 + EDGE_OFFSET
end

local function UpdatePosition()
    local button = MinimapButton.button
    if not button or not Minimap then
        return
    end

    local angle = math.rad(ns.settings.minimapAngle or DEFAULT_ANGLE)
    local radius = GetRadius()
    local x, y = math.cos(angle), math.sin(angle)

    -- Square minimaps from other addons: push the button out to the edge.
    if GetMinimapShape and GetMinimapShape() == "SQUARE" then
        local scale = 1 / math.max(math.abs(x), math.abs(y))
        x, y = x * scale, y * scale
    end

    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x * radius, y * radius)
end

function MinimapButton:Create()
    if self.button or not Minimap then
        return
    end

    local button = CreateFrame("Button", "WarbandMateMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    if button.SetFixedFrameStrata then
        button:SetFixedFrameStrata(true)
    end
    button:SetFrameLevel(8)
    if button.SetFixedFrameLevel then
        button:SetFixedFrameLevel(true)
    end
    button:SetClampedToScreen(true)
    button:RegisterForClicks("LeftButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    -- Standard minimap-button layering: dark disc, circular icon, ring overlay.
    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetSize(24, 24)
    background:SetPoint("CENTER", button, "CENTER", 0, 0)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("CENTER", button, "CENTER", 0, 0)
    icon:SetTexture(ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if icon.SetMask then
        icon:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    end
    button.icon = icon

    -- The tracking border's ring sits in the top-left of the texture, so it
    -- must be anchored TOPLEFT (not CENTER) to line up with the icon.
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(50, 50)
    border:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    button.border = border

    button:SetScript("OnClick", function()
        if ns.UI then
            ns.UI:Toggle()
        end
    end)

    button:SetScript("OnEnter", function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(L.WM_CORE_ADDON_TITLE, 1, 0.82, 0.25)
            GameTooltip:AddLine(L.WM_CORE_MINIMAP_HINT or L.WM_CORE_ADDON_TITLE, 1, 1, 1)
            GameTooltip:Show()
        end
    end)

    button:SetScript("OnLeave", function()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)

    button:SetScript("OnDragStart", function(self)
        self.dragging = true
        self:LockHighlight()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)

    button:SetScript("OnDragStop", function(self)
        self.dragging = false
        self:UnlockHighlight()
    end)

    button:SetScript("OnUpdate", function(self)
        if not self.dragging or not Minimap then
            return
        end
        local mx, my = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale() or 1
        local cx, cy = Minimap:GetCenter()
        if not cx or not cy then
            return
        end
        mx, my = mx / scale, my / scale
        ns.settings.minimapAngle = math.deg(math.atan2(my - cy, mx - cx))
        UpdatePosition()
    end)

    self.button = button
    UpdatePosition()
    button:SetShown(ns.settings.showMinimapButton ~= false)

    if hooksecurefunc then
        hooksecurefunc(Minimap, "SetSize", UpdatePosition)
    end
end

function MinimapButton:Refresh()
    UpdatePosition()
end

function MinimapButton:RefreshVisibility()
    if self.button then
        self.button:SetShown(ns.settings.showMinimapButton ~= false)
    end
end

function MinimapButton:OnEnable()
    self:Create()
end

function MinimapButton:OnDisable()
    if self.button then
        self.button:Hide()
    end
end
