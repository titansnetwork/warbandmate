local addonName, ns = ...

local UI = ns.UI
local Overlay = {}
UI.RecipeOverlay = Overlay

-- Border-only recipe coloring for merchant / auction item buttons. All
-- annotation frames belong to this controller; Blizzard buttons are never
-- written with custom fields.
local state = {
    active = false,
    options = nil,
    markers = setmetatable({}, { __mode = "k" }),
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

local function GetProfessionsService()
    local api = rawget(_G, "WarbandMateAPI")
    if type(api) ~= "table" or type(api.GetService) ~= "function" then
        return nil
    end
    local ok, service = pcall(api.GetService, api, "professions")
    if ok and type(service) == "table" then
        return service
    end
    return nil
end

local function ItemIDFromLink(link)
    if type(link) ~= "string" then
        return nil
    end
    local id = link:match("item:(%d+)") or link:match("^item:(%d+)")
    id = tonumber(id)
    if id and id > 0 then
        return math.floor(id)
    end
    return nil
end

local function ResolveRecipeColor(link)
    local id = ItemIDFromLink(link)
    if not id then
        return nil
    end
    local Data = UI and UI.Data
    if not Data or type(Data.ItemProfile) ~= "function" then
        return nil
    end
    local okProfile, profile = pcall(Data.ItemProfile, link, {
        cachedOnly = true,
        detailedLevel = false,
        link = link,
    })
    if not okProfile or type(profile) ~= "table" then
        return nil
    end
    local recipeClass = (type(Enum) == "table" and type(Enum.ItemClass) == "table"
        and tonumber(Enum.ItemClass.Recipe)) or 9
    if tonumber(profile.classID) ~= recipeClass then
        return nil
    end
    local itemAPI = rawget(_G, "C_Item")
    if type(itemAPI) ~= "table" or type(itemAPI.GetItemSpell) ~= "function" then
        return nil
    end
    local okSpell, _, spellID = pcall(itemAPI.GetItemSpell, id)
    spellID = okSpell and tonumber(spellID) or nil
    if not spellID or spellID <= 0 then
        return nil
    end
    local professions = GetProfessionsService()
    if not professions or type(professions.GetRecipeKnowledge) ~= "function" then
        return nil
    end
    local okKnowledge, knowledge = pcall(professions.GetRecipeKnowledge,
        professions, spellID)
    if not okKnowledge or type(knowledge) ~= "table" then
        return nil
    end
    return knowledge.known == true and "good" or "warn"
end

local function EnsureMarker(button)
    local UI = ns.UI
    if not UI or type(UI.CreatePanel) ~= "function" then
        return nil
    end
    local entry = state.markers[button]
    if entry then
        return entry
    end
    local frame = UI:CreatePanel(button, {
        plain = true,
        variant = "transparent",
        width = tonumber(button:GetWidth()) or 36,
        height = tonumber(button:GetHeight()) or 36,
    })
    if not frame then
        return nil
    end
    if type(frame.SetAllPoints) == "function" then
        pcall(frame.SetAllPoints, frame, button)
    end
    local border = type(UI.ApplySurfaceBorderOverlay) == "function"
        and UI:ApplySurfaceBorderOverlay(frame, UI.Style.radii.control or 4) or nil
    entry = {
        frame = frame,
        border = border,
        colorKey = nil,
    }
    if not border and type(frame.Hide) == "function" then
        pcall(frame.Hide, frame)
    end
    state.markers[button] = entry
    return entry
end

function Overlay.Restore(button)
    local entry = state.markers[button]
    if not entry then
        return false
    end
    entry.colorKey = nil
    if entry.frame and type(entry.frame.Hide) == "function" then
        pcall(entry.frame.Hide, entry.frame)
    end
    return true
end

function Overlay.RestoreAll()
    for button in pairs(state.markers) do
        Overlay.Restore(button)
    end
end

function Overlay.Apply(button, link, category)
    if not state.active or InCombat() or not link or not category
        or not IsCategoryEnabled(category) then
        Overlay.Restore(button)
        return false
    end
    local colorKey = ResolveRecipeColor(link)
    if not colorKey then
        Overlay.Restore(button)
        return false
    end
    local entry = EnsureMarker(button)
    if not entry or not entry.border then
        Overlay.Restore(button)
        return false
    end
    if type(UI.SetTextureColor) == "function" then
        pcall(UI.SetTextureColor, UI, entry.border, colorKey)
    end
    entry.colorKey = colorKey
    if type(entry.frame.Show) == "function" then
        pcall(entry.frame.Show, entry.frame)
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

function Overlay.GetColorKey(button)
    local entry = state.markers[button]
    return entry and entry.colorKey or nil
end

function Overlay.GetFrame(button)
    local entry = state.markers[button]
    return entry and entry.frame or nil
end

function Overlay.GetBorder(button)
    local entry = state.markers[button]
    return entry and entry.border or nil
end
