local addonName, ns = ...
local L = ns.L

local ok, err = WarbandMateAPI:RegisterPlugin({
    id = "macros",
    pluginApi = 3,
    version = "1.0.0",
    name = L.WM_MACROS_TAB,
    tabs = {
        {
            id = "macros",
            name = L.WM_MACROS_TAB,
            group = "interface",
            create = ns.CreateMacrosTab,
        },
    },
})

if not ok then
    WarbandMateAPI:LogError("macros", tostring(err or "registration failed"))
    return
end

WarbandMateAPI:RegisterCommand("macros", {
    usage = "/wm macros",
    help = L.WM_MACROS_COMMAND,
    run = function()
        WarbandMateAPI:ToggleTab("macros")
    end,
})

SLASH_MACROMATE1 = "/mm"
SlashCmdList["MACROMATE"] = function()
    WarbandMateAPI:ToggleTab("macros")
end

function WarbandMate_Macros_OnAddonCompartmentClick()
    WarbandMateAPI:ToggleTab("macros")
end
