local addonName, ns = ...
local L = ns.L

local Loot = {}
ns.Loot = Loot

local SCHEMA_VERSION = 1
local MAX_RECENT = 100

local QUALITY_KEYS = {
    [0] = "WM_LOOT_QUALITY_0",
    [1] = "WM_LOOT_QUALITY_1",
    [2] = "WM_LOOT_QUALITY_2",
    [3] = "WM_LOOT_QUALITY_3",
    [4] = "WM_LOOT_QUALITY_4",
    [5] = "WM_LOOT_QUALITY_5",
}

local defaults = {
    schemaVersion = SCHEMA_VERSION,
    settings = {
        quickLoot = false,
        toast = true,
        includeMounts = true,
        includePets = true,
        minQuality = 2,
        minItemLevel = 0,
    },
    recent = {},
}

local function MergeDefaults(dst, src)
    for key, value in pairs(src) do
        if type(value) == "table" then
            if type(dst[key]) ~= "table" then
                dst[key] = {}
            end
            MergeDefaults(dst[key], value)
        elseif dst[key] == nil then
            dst[key] = value
        end
    end
end

local function GetItemMetadata(itemID)
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not getInfo then
        return nil
    end
    local ok, name, link, quality, ilvl, _, _, _, _, _, icon = pcall(getInfo, itemID)
    if not ok then
        return nil
    end
    return {
        name = name,
        link = link,
        quality = quality,
        ilvl = ilvl,
        icon = icon,
    }
end

local function IsMount(itemID)
    if C_MountJournal and C_MountJournal.GetMountFromItem then
        local ok, mountID = pcall(C_MountJournal.GetMountFromItem, itemID)
        return ok and mountID ~= nil
    end
    return false
end

local function IsPet(itemID)
    if C_PetJournal and C_PetJournal.GetPetInfoByItemID then
        local ok, speciesID = pcall(C_PetJournal.GetPetInfoByItemID, itemID)
        return ok and speciesID ~= nil
    end
    return false
end

function Loot:EnsureDB()
    if self.db then
        return self.db
    end
    local db = WarbandMate_LootDB
    if type(db) ~= "table" then
        db = {}
        WarbandMate_LootDB = db
    end
    MergeDefaults(db, defaults)
    db.schemaVersion = SCHEMA_VERSION
    self.db = db
    self.settings = db.settings
    return db
end

function Loot:GetQualityLabel(quality)
    local key = QUALITY_KEYS[quality]
    return key and L[key] or tostring(quality)
end

function Loot:ShouldShow(itemID, meta)
    local settings = self:EnsureDB().settings
    local quality = meta and meta.quality or 0
    if quality >= (settings.minQuality or 0) then
        local minIlvl = settings.minItemLevel or 0
        if minIlvl <= 0 or (meta and (meta.ilvl or 0) >= minIlvl) then
            return true
        end
    end
    if settings.includeMounts and IsMount(itemID) then
        return true
    end
    if settings.includePets and IsPet(itemID) then
        return true
    end
    return false
end

function Loot:Record(itemID, name, quantity, quality, icon, ilvl)
    local db = self:EnsureDB()
    local entry = {
        at = time(),
        itemID = itemID,
        name = name or L.WM_LOOT_UNKNOWN,
        quantity = quantity or 1,
        quality = quality or 0,
        icon = icon,
        ilvl = ilvl or 0,
    }
    table.insert(db.recent, 1, entry)
    while #db.recent > MAX_RECENT do
        table.remove(db.recent)
    end
    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        WarbandMateAPI:RequestRefresh()
    end
    return entry
end

-- Protected ("secret") strings are unreadable: pattern matching one would
-- raise inside WM's own handler. Skip them instead of failing on every loot.
local function IsReadableString(value)
    if type(value) ~= "string" then
        return false
    end
    if issecretvalue and issecretvalue(value) then
        return false
    end
    if canaccessvalue and not canaccessvalue(value) then
        return false
    end
    return true
end

function Loot:HandleChat(message)
    if not IsReadableString(message) or message == "" then
        return
    end

    local itemID, name = message:match("|Hitem:(%d+)[^|]*|h%[(.-)%]|h")
    if not itemID then
        return
    end
    itemID = tonumber(itemID)
    local quantity = tonumber(message:match("x(%d+)")) or 1
    local meta = GetItemMetadata(itemID) or {}
    local shownName = meta.name or name
    local quality = meta.quality or 1
    local icon = meta.icon

    self:Record(itemID, shownName, quantity, quality, icon, meta.ilvl)
    if self:EnsureDB().settings.toast then
        self:ShowToast(shownName, quantity, quality, icon)
    end
end

function Loot:CreateToast()
    if self.toast then
        return self.toast
    end

    local toast = CreateFrame("Frame", "WarbandMateLootToast", UIParent, "BackdropTemplate")
    toast:SetSize(320, 64)
    toast:SetPoint("TOP", UIParent, "TOP", 0, -170)
    toast:SetFrameStrata("DIALOG")
    toast:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true,
        tileSize = 16,
        edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    toast:Hide()

    local icon = toast:CreateTexture(nil, "ARTWORK")
    icon:SetSize(40, 40)
    icon:SetPoint("LEFT", 12, 0)
    toast.icon = icon

    local name = toast:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 8, -2)
    name:SetWidth(230)
    name:SetJustifyH("LEFT")
    toast.name = name

    local quantity = toast:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    quantity:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 8, 2)
    toast.quantity = quantity

    self.toast = toast
    return toast
end

function Loot:ShowToast(name, quantity, quality, icon)
    local toast = self:CreateToast()
    toast.icon:SetTexture(icon or 134400)
    toast.name:SetText(name or L.WM_LOOT_UNKNOWN)
    toast.quantity:SetText(string.format(L.WM_LOOT_TOAST_FORMAT, name or L.WM_LOOT_UNKNOWN, quantity or 1))

    local qualityColor = (C_Item and C_Item.GetItemQualityColor) or GetItemQualityColor
    if qualityColor then
        local r, g, b = qualityColor(quality or 1)
        toast.name:SetTextColor(r or 1, g or 1, b or 1)
    end

    local Panels = WarbandMateAPI and WarbandMateAPI.GetPanels and WarbandMateAPI:GetPanels()
    if Panels then
        Panels:ShowToast("loot", toast, 3)
    else
        toast:Show()
        toast:SetAlpha(1)
        if UIFrameFadeOut then
            pcall(UIFrameFadeOut, toast, 3, 1, 0)
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(3.1, function()
                if Loot.toast then
                    Loot.toast:Hide()
                    Loot.toast:SetAlpha(1)
                end
            end)
        end
    end
end

function Loot:GetRecent(limit)
    local db = self:EnsureDB()
    local result = {}
    for index = 1, math.min(#db.recent, limit or 20) do
        result[#result + 1] = db.recent[index]
    end
    return result
end

function Loot:Clear()
    local db = self:EnsureDB()
    db.recent = {}
    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        WarbandMateAPI:RequestRefresh()
    end
end

function Loot:QuickLoot()
    local settings = self:EnsureDB().settings
    if not settings.quickLoot then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        return
    end
    if not GetNumLootItems or not LootSlot then
        return
    end
    local count = GetNumLootItems() or 0
    for index = 1, count do
        pcall(LootSlot, index)
    end
end

function Loot:RegisterStream()
    if not WarbandMateAPI or not WarbandMateAPI.DataHub then
        return
    end
    WarbandMateAPI.DataHub:RegisterStream({
        id = "loot.recent",
        version = 1,
        title = L.WM_LOOT_RECENT,
        poll = 10,
        collect = function(ctx)
            for _, entry in ipairs(Loot:GetRecent(MAX_RECENT)) do
                ctx.acquireRow({
                    at = entry.at,
                    itemID = entry.itemID,
                    name = entry.name,
                    quantity = entry.quantity,
                    quality = entry.quality,
                })
            end
        end,
    })
end

function Loot:RegisterService()
    if not WarbandMateAPI or not WarbandMateAPI.RegisterService then
        return
    end
    WarbandMateAPI:RegisterService("loot", {
        GetRecent = function(_, limit)
            return Loot:GetRecent(limit)
        end,
        Clear = function()
            return Loot:Clear()
        end,
    })
end

if WarbandMateAPI and WarbandMateAPI.RegisterEvent then
    WarbandMateAPI:RegisterEvent("CHAT_MSG_LOOT", function(_, message)
        Loot:HandleChat(message)
    end)
    WarbandMateAPI:RegisterEvent("LOOT_READY", function()
        Loot:QuickLoot()
    end)
end

Loot:RegisterStream()
Loot:RegisterService()
