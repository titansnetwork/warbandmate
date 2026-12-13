local addonName, ns = ...
local L = ns.L

ns.Tooltip:Install()

local ok = WarbandMateAPI:RegisterPlugin({
    id = "tooltip",
    pluginApi = 2,
    version = "1.0.0",
    name = L.WM_TIP_CORE_ADDON_NAME,
    tabs = {},
})

if not ok then
    return
end

if WarbandMateAPI.CreateFeatureModule then
    WarbandMateAPI:CreateFeatureModule({
        addonName = addonName,
        id = "tooltip",
        name = L.WM_TIP_CORE_ADDON_TITLE,
        savedVariable = "WarbandMate_TooltipDB",
        defaults = { settings = { enabled = {}, options = {} } },
        features = {
            {
                id = "inventory",
                name = L.WM_TIP_FEATURE_INVENTORY,
                description = L.WM_TIP_FEATURE_INVENTORY_DESC,
                default = true,
            },
            {
                id = "itemID",
                name = L.WM_TIP_FEATURE_ITEM_ID,
                description = L.WM_TIP_FEATURE_ITEM_ID_DESC,
                default = false,
            },
        },
    })
end

if WarbandMateAPI.RegisterCommand then
    WarbandMateAPI:RegisterCommand("tip", {
        usage = "/wm tip",
        help = L.WM_TIP_COMMANDS_OPEN,
        run = function()
            if WarbandMateAPI.ToggleEnhancements then
                WarbandMateAPI:ToggleEnhancements()
            elseif WarbandMateAPI.ToggleTab then
                WarbandMateAPI:ToggleTab("enhance")
            elseif WarbandMateAPI.OpenEnhancements then
                WarbandMateAPI:OpenEnhancements()
            end
        end,
    })
end
