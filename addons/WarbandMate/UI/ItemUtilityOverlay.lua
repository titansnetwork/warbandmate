local addonName, ns = ...

local UI = ns.UI
local Overlay = {}
UI.ItemUtilityOverlay = Overlay

-- Utility dimming controller extracted from UI.ItemLevel. It owns the active
-- state, category scope, texture capture/restore and item evaluation so the
-- scanner only has to ask whether to keep/dim/restore a button icon.
local state = {
    active = false,
    options = nil,
    dimmed = setmetatable({}, { __mode = "k" }),
}

local function InCombat()
    if type(InCombatLockdown) ~= "function" then
        return false
    end
    local ok, value = pcall(InCombatLockdown)
    return ok and value and true or false
end

local function IsCategoryEnabled(category)
    local options = state.options or {}
    if category == "merchant" then
        return options.showMerchant ~= false
    elseif category == "auction" then
        return options.showAuction ~= false
    end
    return false
end

local function GetButtonName(button)
    if not button or type(button.GetName) ~= "function" then
        return nil
    end
    local ok, name = pcall(button.GetName, button)
    if ok and type(name) == "string" then
        return name
    end
    return nil
end

local function FindButtonIconTexture(button)
    if not button then
        return nil
    end
    local function Usable(texture)
        return texture ~= nil
            and (type(texture.SetDesaturated) == "function" or type(texture.SetVertexColor) == "function")
    end
    for _, key in ipairs({ "icon", "Icon", "itemIcon", "ItemIcon", "IconTexture", "iconTexture" }) do
        local texture = rawget(button, key)
        if Usable(texture) then
            return texture
        end
    end
    local name = GetButtonName(button)
    if type(name) == "string" and name ~= "" then
        for _, suffix in ipairs({ "IconTexture", "Icon", "iconTexture", "icon" }) do
            local texture = rawget(_G, name .. suffix)
            if Usable(texture) then
                return texture
            end
        end
    end
    if type(button.GetNormalTexture) == "function" then
        local ok, texture = pcall(button.GetNormalTexture, button)
        if ok and Usable(texture) then
            return texture
        end
    end
    if type(button.GetIconTexture) == "function" then
        local ok, texture = pcall(button.GetIconTexture, button)
        if ok and Usable(texture) then
            return texture
        end
    end
    return nil
end

local function CaptureTextureState(texture)
    local visual = UI and UI.VisualState
    if visual and type(visual.Capture) == "function" then
        return visual.Capture(texture)
    end
    return { texture = texture, region = texture }
end

function Overlay.Restore(button)
    local entry = state.dimmed[button]
    if not entry then
        return false
    end
    state.dimmed[button] = nil
    local visual = UI and UI.VisualState
    if visual and type(visual.Restore) == "function" then
        visual.Restore(entry)
    end
    return true
end

function Overlay.RestoreAll()
    local buttons = {}
    for button in pairs(state.dimmed) do
        buttons[#buttons + 1] = button
    end
    for _, button in ipairs(buttons) do
        Overlay.Restore(button)
    end
end

function Overlay.Apply(button, link, location, category)
    if not state.active or InCombat() or not link or not category
        or not IsCategoryEnabled(category) then
        Overlay.Restore(button)
        return false
    end
    local utility = UI and UI.ItemUtility
    if not utility or type(utility.Evaluate) ~= "function" or type(utility.ShouldDim) ~= "function" then
        Overlay.Restore(button)
        return false
    end
    local opts = {
        source = category == "merchant" and "merchant" or "auction",
    }
    if location ~= nil then
        opts.location = location
    end
    local ok, result = pcall(utility.Evaluate, link, opts)
    if not ok or type(result) ~= "table" or not utility.ShouldDim(result) then
        Overlay.Restore(button)
        return false
    end
    local texture = FindButtonIconTexture(button)
    if not texture then
        Overlay.Restore(button)
        return false
    end
    local entry = state.dimmed[button]
    if entry and entry.region ~= texture then
        Overlay.Restore(button)
        entry = nil
    end
    if not entry then
        entry = CaptureTextureState(texture)
        state.dimmed[button] = entry
    end
    local visual = UI and UI.VisualState
    if visual and type(visual.SetDimmed) == "function" then
        visual.SetDimmed(texture, true)
    end
    return true
end

function Overlay.Configure(opts)
    opts = opts or {}
    if opts.enabled then
        state.active = true
        state.options = {
            showMerchant = opts.showMerchant ~= false,
            showAuction = opts.showAuction ~= false,
        }
        return true
    end
    state.active = false
    state.options = nil
    Overlay.RestoreAll()
    return false
end

function Overlay.IsEnabled()
    return state.active == true
end

function Overlay.IsCategoryEnabled(category)
    return IsCategoryEnabled(category)
end

function Overlay.IsDimmed(button)
    return state.dimmed[button] ~= nil
end
