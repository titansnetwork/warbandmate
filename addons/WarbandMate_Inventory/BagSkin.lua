local addonName, ns = ...
local L = ns.L
local UI = WarbandMateAPI and WarbandMateAPI:GetUI() or ns.UI

local Inventory = ns.Inventory
if not Inventory then
    return
end

-- Simplified native bag skin -------------------------------------------------
-- Applies a restrained flat background, 1px border and quantity text style to
-- Blizzard's own bag/bank frames. All state lives in weak-key tables; no custom
-- fields are written onto Blizzard-created frames or objects.
local BagSkin = {}
ns.BagSkin = BagSkin

local frameStates = setmetatable({}, { __mode = "k" })
local buttonStates = setmetatable({}, { __mode = "k" })
local countFontStates = setmetatable({}, { __mode = "k" })
local buttonQualities = setmetatable({}, { __mode = "k" })

local QUALITY_COLORS = {
    [0] = { 0.62, 0.62, 0.62 },
    [1] = { 0.92, 0.92, 0.92 },
    [2] = { 0.22, 0.78, 0.25 },
    [3] = { 0.25, 0.55, 0.95 },
    [4] = { 0.72, 0.38, 0.95 },
    [5] = { 1.0, 0.58, 0.15 },
    [6] = { 0.95, 0.83, 0.45 },
    [7] = { 0.35, 0.78, 0.92 },
}

local hooksInstalled = false

local function ToneColor(tone, alpha)
    tone = math.max(0, math.min(100, tonumber(tone) or 0)) / 100
    local a = math.max(0, math.min(100, tonumber(alpha) or 0)) / 100
    return 0.04 + 0.26 * tone, 0.04 + 0.28 * tone, 0.05 + 0.32 * tone, a
end

local function BorderColor(tone, alpha)
    tone = math.max(0, math.min(100, tonumber(tone) or 0)) / 100
    local a = math.max(0, math.min(100, tonumber(alpha) or 0)) / 100
    return 0.22 + 0.62 * tone, 0.22 + 0.58 * tone, 0.24 + 0.48 * tone, a
end

local function IsBagFrameName(name)
    if type(name) ~= "string" then
        return false
    end
    return name:find("^ContainerFrame") ~= nil
        or name:find("^Bag") ~= nil
        or name:find("^BankFrame") ~= nil
        or name:find("^BankPanel") ~= nil
end

local function IsBagButton(button)
    if not button then
        return false
    end
    local ownName = button.GetName and button:GetName() or nil
    if IsBagFrameName(ownName) then
        return true
    end
    local parent = button.GetParent and button:GetParent() or nil
    local depth = 0
    while parent and depth < 4 do
        local name = parent.GetName and parent:GetName() or nil
        if IsBagFrameName(name) then
            return true
        end
        parent = parent.GetParent and parent:GetParent() or nil
        depth = depth + 1
    end
    return false
end

local function CollectBagFrames()
    local list, seen = {}, {}
    local function Add(frame)
        if frame and not seen[frame] then
            seen[frame] = true
            list[#list + 1] = frame
        end
    end
    Add(rawget(_G, "ContainerFrameCombinedBags"))
    Add(rawget(_G, "ContainerFrameContainer"))
    for index = 1, 10 do
        Add(rawget(_G, "ContainerFrame" .. index))
    end
    Add(rawget(_G, "BankFrame"))
    Add(rawget(_G, "BankPanel"))
    return list
end

local function ForEachChildButton(frame, callback, depth)
    if not frame or (depth or 0) > 3 or type(frame.GetChildren) ~= "function" then
        return
    end
    local ok, children = pcall(frame.GetChildren, frame)
    if not ok or type(children) ~= "table" then
        return
    end
    for _, child in ipairs(children) do
        local objectType
        if child.GetObjectType then
            local okType, value = pcall(child.GetObjectType, child)
            if okType then
                objectType = value
            end
        end
        if objectType == "Button" or objectType == "ItemButton" then
            callback(child)
        end
        ForEachChildButton(child, callback, (depth or 0) + 1)
    end
end

local function EnsureFrameChrome(frame)
    local state = frameStates[frame]
    if state then
        return state
    end
    if type(frame.CreateTexture) ~= "function" then
        return nil
    end
    state = { borders = {} }
    local bg = UI:CreateTextureRegion(frame, nil, "BACKGROUND", nil, -8)
    if not bg then
        return nil
    end
    bg:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -4)
    bg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 4)
    state.bg = bg
    for _, side in ipairs({ "top", "bottom", "left", "right" }) do
        local texture = UI:CreateTextureRegion(frame, nil, "ARTWORK", nil, 7)
        if texture then
            if side == "top" then
                texture:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -4)
                texture:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)
                texture:SetHeight(1)
            elseif side == "bottom" then
                texture:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 4, 4)
                texture:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 4)
                texture:SetHeight(1)
            elseif side == "left" then
                texture:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -4)
                texture:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 4, 4)
                texture:SetWidth(1)
            else
                texture:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)
                texture:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 4)
                texture:SetWidth(1)
            end
            state.borders[side] = texture
        end
    end
    frameStates[frame] = state
    return state
end

local function ApplyFrame(frame, settings)
    local state = EnsureFrameChrome(frame)
    if not state then
        return
    end
    local enabled = settings and settings.bagSkin == true
    if enabled then
        local r, g, b, a = ToneColor(settings.skinBackgroundTone, settings.skinBackgroundAlpha)
        if state.bg then
            state.bg:SetColorTexture(r, g, b, a)
            state.bg:Show()
        end
        local br, bg, bb, ba = BorderColor(settings.skinBorderTone, settings.skinBorderAlpha)
        for _, texture in pairs(state.borders) do
            texture:SetColorTexture(br, bg, bb, ba)
            texture:Show()
        end
    else
        if state.bg then
            state.bg:Hide()
        end
        for _, texture in pairs(state.borders) do
            texture:Hide()
        end
    end
end

local function EnsureButtonChrome(button)
    local state = buttonStates[button]
    if state then
        return state
    end
    if type(button.CreateTexture) ~= "function" then
        return nil
    end
    state = { borders = {} }
    local bg = UI:CreateTextureRegion(button, nil, "BACKGROUND", nil, -8)
    if bg then
        bg:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
        bg:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
        state.bg = bg
    end
    for _, side in ipairs({ "top", "bottom", "left", "right" }) do
        local texture = UI:CreateTextureRegion(button, nil, "OVERLAY", nil, 7)
        if texture then
            if side == "top" then
                texture:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
                texture:SetPoint("TOPRIGHT", button, "TOPRIGHT", -1, -1)
                texture:SetHeight(1)
            elseif side == "bottom" then
                texture:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 1, 1)
                texture:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
                texture:SetHeight(1)
            elseif side == "left" then
                texture:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
                texture:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 1, 1)
                texture:SetWidth(1)
            else
                texture:SetPoint("TOPRIGHT", button, "TOPRIGHT", -1, -1)
                texture:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
                texture:SetWidth(1)
            end
            state.borders[side] = texture
        end
    end
    state.countFont = button.Count or (button.GetName and button:GetName() and _G and _G[(button:GetName() or "") .. "Count"])
    buttonStates[button] = state
    return state
end

local function ApplyCountFont(countFont, button, settings)
    if not countFont then
        return
    end
    local state = countFontStates[countFont]
    if not state then
        state = {}
        if type(countFont.GetFont) == "function" then
            local ok, font, size, flags = pcall(countFont.GetFont, countFont)
            if ok and font then
                state.font, state.size, state.flags = font, size, flags
            end
        end
        if type(countFont.GetTextColor) == "function" then
            local ok, r, g, b = pcall(countFont.GetTextColor, countFont)
            if ok then
                state.color = { r or 1, g or 1, b or 1 }
            end
        end
        countFontStates[countFont] = state
    end
    if settings and settings.bagSkin then
        if type(countFont.SetFont) == "function" then
            local size = math.max(8, math.min(20, tonumber(settings.skinQuantitySize) or 12))
            pcall(countFont.SetFont, countFont, state.font or "Fonts\\FRIZQT__.TTF", size, state.flags or "OUTLINE")
        end
        if type(countFont.SetTextColor) == "function" then
            if settings.skinQuantityQualityColor then
                local quality = button and buttonQualities[button]
                local color = QUALITY_COLORS[tonumber(quality) or 1] or QUALITY_COLORS[1]
                pcall(countFont.SetTextColor, countFont, color[1], color[2], color[3])
            else
                pcall(countFont.SetTextColor, countFont, 1, 1, 1)
            end
        end
    else
        if state.font and type(countFont.SetFont) == "function" then
            pcall(countFont.SetFont, countFont, state.font, state.size or 12, state.flags)
        end
        if state.color and type(countFont.SetTextColor) == "function" then
            pcall(countFont.SetTextColor, countFont, state.color[1], state.color[2], state.color[3])
        end
    end
end

function BagSkin:ApplyButton(button, fromHook)
    if not button or not IsBagButton(button) then
        return
    end
    local settings = Inventory:GetSettings()
    local enabled = settings.bagSkin == true
    if fromHook and not enabled then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        if enabled then
            self.pending = true
        end
        return
    end
    if not enabled and not buttonStates[button] then
        return
    end
    local state = EnsureButtonChrome(button)
    if not state then
        return
    end
    if enabled then
        local showItemBg = settings.skinItemBackground ~= false
        if state.bg then
            if showItemBg then
                local r, g, b, a = ToneColor(settings.skinBackgroundTone, math.max(40, tonumber(settings.skinBackgroundAlpha) or 85))
                state.bg:SetColorTexture(r, g, b, math.min(1, a + 0.15))
                state.bg:Show()
            else
                state.bg:Hide()
            end
        end
        local br, bg, bb, ba = BorderColor(settings.skinBorderTone, settings.skinBorderAlpha)
        for _, texture in pairs(state.borders) do
            texture:SetColorTexture(br, bg, bb, ba)
            texture:Show()
        end
        ApplyCountFont(state.countFont, button, settings)
    else
        if state.bg then
            state.bg:Hide()
        end
        for _, texture in pairs(state.borders) do
            texture:Hide()
        end
        ApplyCountFont(state.countFont, button, nil)
    end
end

function BagSkin:EnsureHooks()
    if hooksInstalled then
        return
    end
    hooksInstalled = true
    if type(hooksecurefunc) ~= "function" then
        return
    end
    if type(_G.SetItemButtonTexture) == "function" then
        pcall(hooksecurefunc, "SetItemButtonTexture", function(button)
            BagSkin:ApplyButton(button, true)
        end)
    end
    if type(_G.SetItemButtonCount) == "function" then
        pcall(hooksecurefunc, "SetItemButtonCount", function(button)
            BagSkin:ApplyButton(button, true)
        end)
    end
    if type(_G.SetItemButtonQuality) == "function" then
        pcall(hooksecurefunc, "SetItemButtonQuality", function(button, quality)
            if button then
                buttonQualities[button] = quality
            end
            BagSkin:ApplyButton(button, true)
        end)
    end
end

function BagSkin:Apply()
    local settings = Inventory:GetSettings()
    if InCombatLockdown and InCombatLockdown() then
        self.pending = settings.bagSkin == true
        return
    end
    self.pending = false
    local enabled = settings and settings.bagSkin == true
    if not enabled and next(frameStates) == nil and next(buttonStates) == nil then
        return
    end
    if enabled then
        self:EnsureHooks()
    end
    local frames = CollectBagFrames()
    for _, frame in ipairs(frames) do
        ApplyFrame(frame, settings)
        ForEachChildButton(frame, function(button)
            self:ApplyButton(button, false)
        end)
    end
    if not enabled then
        for button in pairs(buttonStates) do
            self:ApplyButton(button, false)
        end
    end
end

function BagSkin:IsEnabled()
    local settings = Inventory:GetSettings()
    return settings and settings.bagSkin == true
end

function BagSkin:GetStatus()
    local frameCount, buttonCount = 0, 0
    for _ in pairs(frameStates) do
        frameCount = frameCount + 1
    end
    for _ in pairs(buttonStates) do
        buttonCount = buttonCount + 1
    end
    return {
        frames = frameCount,
        buttons = buttonCount,
        enabled = self:IsEnabled(),
        pending = self.pending == true,
    }
end
