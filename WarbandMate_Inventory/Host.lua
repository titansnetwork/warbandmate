-- Inventory is a background data provider for Tooltip, Cooking and the DataHub.
-- The standalone inventory tab and its settings page were removed: bag and
-- inventory browsing belong to bag-panel addons.
local addonName, ns = ...
local L = ns.L

if WarbandMateAPI and WarbandMateAPI.RegisterPlugin then
    WarbandMateAPI:RegisterPlugin({
        id = "inventory",
        pluginApi = 2,
        version = "1.1.0",
        name = L.WM_INV_CORE_ADDON_NAME,
        tabs = {},
    })
end
