local addonName, ns = ...

ns.version = "1.1.6"

ns.Data = WarbandMateAPI.Data
ns.UI = WarbandMateAPI:GetUI()

function ns:Print(message)
    return WarbandMateAPI:Print(message)
end

function ns:Debug(message)
    return WarbandMateAPI:Debug(message)
end

function ns:CopyText(text)
    return WarbandMateAPI:CopyText(text)
end

ns.db = nil

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(_, event, loadedName)
    if event ~= "ADDON_LOADED" or loadedName ~= addonName then
        return
    end

    WarbandMate_MacrosDB = WarbandMate_MacrosDB or {}
    WarbandMate_MacrosDB.editor = WarbandMate_MacrosDB.editor or {
        point = "CENTER",
        x = 0,
        y = 0,
    }
    ns.db = WarbandMate_MacrosDB
end)
