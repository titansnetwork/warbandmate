local addonName, ns = ...

local UI = ns.UI or {}
ns.UI = UI

-- Shared visual state helpers for non-component regions (native item icons,
-- companion map markers, boss portraits). Captures and restores the previous
-- texture state so overlays never fight Blizzard or leave stale dimming.
local VisualState = {}
UI.VisualState = VisualState

local DIM_COLOR = { 0.55, 0.55, 0.55, 1 }

local function ReadDesaturated(region)
    local getter = region.GetDesaturated or region.IsDesaturated
    if type(getter) ~= "function" then
        return nil
    end
    local ok, value = pcall(getter, region)
    if ok and type(value) == "boolean" then
        return value
    end
    return nil
end

local function ReadVertexColor(region)
    if type(region.GetVertexColor) ~= "function" then
        return nil
    end
    local ok, r, g, b, a = pcall(region.GetVertexColor, region)
    if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then
        return { r, g, b, type(a) == "number" and a or 1 }
    end
    return nil
end

function VisualState.Capture(region)
    if not region then
        return nil
    end
    return {
        region = region,
        desaturated = ReadDesaturated(region),
        color = ReadVertexColor(region),
    }
end

function VisualState.Restore(state)
    if type(state) ~= "table" or not state.region then
        return false
    end
    local region = state.region
    if type(region.SetDesaturated) == "function" then
        pcall(region.SetDesaturated, region, state.desaturated == true)
    end
    if type(region.SetVertexColor) == "function" then
        local color = state.color
        if color then
            pcall(region.SetVertexColor, region, color[1], color[2], color[3], color[4])
        else
            pcall(region.SetVertexColor, region, 1, 1, 1, 1)
        end
    end
    return true
end

function VisualState.SetDimmed(region, dimmed)
    if not region then
        return false
    end
    if dimmed then
        if type(region.SetDesaturated) == "function" then
            pcall(region.SetDesaturated, region, true)
        end
        if type(region.SetVertexColor) == "function" then
            pcall(region.SetVertexColor, region, DIM_COLOR[1], DIM_COLOR[2], DIM_COLOR[3], DIM_COLOR[4])
        end
        return true
    end
    return VisualState.Restore({ region = region })
end

function VisualState.SetDesaturated(region, value)
    if region and type(region.SetDesaturated) == "function" then
        pcall(region.SetDesaturated, region, value == true)
        return true
    end
    return false
end

-- Shared raw-texture factory for specialized map/avatar/bag artwork. Business
-- modules and companions must not call frame:CreateTexture directly.
function UI:CreateTextureRegion(parent, name, layer, template, sublevel)
    if not parent or type(parent.CreateTexture) ~= "function" then
        return nil
    end
    local ok, texture = pcall(parent.CreateTexture, parent, name, layer, template, sublevel)
    if ok then
        return texture
    end
    return nil
end
