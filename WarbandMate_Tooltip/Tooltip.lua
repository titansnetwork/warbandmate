local addonName, ns = ...
local L = ns.L

local Tooltip = {}
ns.Tooltip = Tooltip

Tooltip.installed = false
Tooltip.inventoryEnabled = true
Tooltip.itemIDEnabled = false

local function GetItemID(tooltip, data)
    if type(data) == "table" then
        local itemID = data.id or data.itemID
        if itemID then
            return itemID
        end
    end

    local getItem = tooltip and tooltip.GetItem
    if not getItem then
        return nil
    end
    local ok, _, link = pcall(getItem, tooltip)
    if not ok or not link then
        return nil
    end
    local itemID = link:match("item:(%d+)") or link:match("|Hitem:(%d+)")
    return itemID and tonumber(itemID) or nil
end

function Tooltip:IsInventoryEnabled()
    if WarbandMateAPI and WarbandMateAPI.IsFeatureEnabled then
        return WarbandMateAPI:IsFeatureEnabled("tooltip", "inventory") and true or false
    end
    return self.inventoryEnabled
end

function Tooltip:IsItemIDEnabled()
    if WarbandMateAPI and WarbandMateAPI.IsFeatureEnabled then
        return WarbandMateAPI:IsFeatureEnabled("tooltip", "itemID") and true or false
    end
    return self.itemIDEnabled
end

function Tooltip:AddLines(tooltip, data)
    if not tooltip or not tooltip.AddLine then
        return
    end

    local itemID = GetItemID(tooltip, data)
    if not itemID then
        return
    end
    if tooltip.__warbandMateItemID == itemID then
        return
    end
    tooltip.__warbandMateItemID = itemID

    local items = WarbandMateAPI and WarbandMateAPI.GetService and WarbandMateAPI:GetService("items")
    if self:IsInventoryEnabled() and items then
        local row = items:Find(itemID)
        if row then
            tooltip:AddLine(string.format(L.WM_TIP_INVENTORY, row.total or 0), 0.4, 0.9, 0.4)
            tooltip:AddLine(string.format(L.WM_TIP_INVENTORY_CHARS, #(row.chars or {})), 0.7, 0.7, 0.7)
        end
    end

    if self:IsItemIDEnabled() then
        tooltip:AddLine(string.format(L.WM_TIP_ITEM_ID, itemID), 0.7, 0.7, 0.7)
    end

    if tooltip.Show then
        tooltip:Show()
    end
end

function Tooltip:Install()
    if self.installed then
        return
    end
    self.installed = true

    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        local dataType = Enum.TooltipDataType.Item
        if dataType ~= nil then
            pcall(TooltipDataProcessor.AddTooltipPostCall, dataType, function(tooltip, data)
                Tooltip:AddLines(tooltip, data)
            end)
            return
        end
    end

    if GameTooltip and GameTooltip.HookScript then
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", function(tooltip)
            Tooltip:AddLines(tooltip)
        end)
    end
end

function Tooltip:SetInventoryEnabled(enabled)
    self.inventoryEnabled = enabled and true or false
end

function Tooltip:SetItemIDEnabled(enabled)
    self.itemIDEnabled = enabled and true or false
end
