local addonName, ns = ...
local L = ns.L

local Vendor = {}
ns.Vendor = Vendor

local function FormatMoney(copper)
    copper = math.floor(tonumber(copper) or 0)
    if GetMoneyString then
        local ok, text = pcall(GetMoneyString, copper)
        if ok and text then
            return text
        end
    end
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    return string.format("%dG %dS", gold, silver)
end

local DEFAULT_SETTINGS = {
    autoRepair = true,
    useGuildFunds = true,
    autoSellJunk = true,
    verbose = true,
}

function Vendor:EnsureDB()
    WarbandMate_VendorDB = WarbandMate_VendorDB or {}
    WarbandMate_VendorDB.settings = WarbandMate_VendorDB.settings or {}
    local settings = WarbandMate_VendorDB.settings
    for key, value in pairs(DEFAULT_SETTINGS) do
        if settings[key] == nil then
            settings[key] = value
        end
    end
    self.settings = settings
    return settings
end

local function IsInCombat()
    return InCombatLockdown and InCombatLockdown() and true or false
end

Vendor:EnsureDB()

local function GetContainerItem(bag, slot)
    local getInfo = (C_Container and C_Container.GetContainerItemInfo) or GetContainerItemInfo
    if not getInfo then
        return nil
    end
    local ok, info = pcall(getInfo, bag, slot)
    if not ok or type(info) ~= "table" then
        return nil
    end
    return info
end

function Vendor:IsMerchantOpen()
    return MerchantFrame and MerchantFrame:IsShown() and true or false
end

function Vendor:CanRepair()
    if not self:IsMerchantOpen() then
        return false
    end
    if CanMerchantRepair then
        local ok, canRepair = pcall(CanMerchantRepair)
        if ok then
            return canRepair and true or false
        end
    end
    return false
end

function Vendor:GetRepairCost()
    if not self:IsMerchantOpen() then
        return 0, false
    end
    if GetRepairAllCost then
        local ok, cost, canRepair = pcall(GetRepairAllCost)
        if ok then
            return cost or 0, canRepair and true or false
        end
    end
    return 0, false
end

function Vendor:RepairAll(useGuildFunds)
    if IsInCombat() then
        return false, L.WM_VENDOR_COMBAT
    end
    if not self:CanRepair() then
        return false, L.WM_VENDOR_CANNOT_REPAIR
    end
    if not RepairAllItems then
        return false, L.WM_VENDOR_CANNOT_REPAIR
    end

    local useGuild = useGuildFunds and true or false
    if useGuild and CanGuildBankRepair then
        local ok, canUseGuild = pcall(CanGuildBankRepair)
        if not ok or not canUseGuild then
            useGuild = false
        end
    end

    local ok = pcall(RepairAllItems, useGuild)
    if not ok then
        return false, L.WM_VENDOR_CANNOT_REPAIR
    end
    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        WarbandMateAPI:RequestRefresh()
    end
    return true
end

function Vendor:GetJunkItems()
    local items = {}
    local maxBag = NUM_BAG_SLOTS or 4
    for bag = 0, maxBag do
        local slots = 0
        if C_Container and C_Container.GetContainerNumSlots then
            local ok, value = pcall(C_Container.GetContainerNumSlots, bag)
            if ok then
                slots = value or 0
            end
        end
        for slot = 1, slots do
            local info = GetContainerItem(bag, slot)
            if info and info.itemID and (info.quality == 0) then
                local name = info.itemName
                if not name then
                    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
                    if getInfo then
                        local ok, itemName = pcall(getInfo, info.itemID)
                        if ok then
                            name = itemName
                        end
                    end
                end
                items[#items + 1] = {
                    itemID = info.itemID,
                    name = name,
                    icon = info.iconFileID,
                    quantity = info.stackCount or 1,
                    bag = bag,
                    slot = slot,
                }
                if #items >= 100 then
                    return items
                end
            end
        end
    end
    return items
end

function Vendor:GetJunkCount()
    if C_MerchantFrame and C_MerchantFrame.GetNumJunkItems then
        local ok, count = pcall(C_MerchantFrame.GetNumJunkItems)
        if ok and type(count) == "number" then
            return count
        end
    end
    return #self:GetJunkItems()
end

function Vendor:SellJunk()
    if IsInCombat() then
        return false, L.WM_VENDOR_COMBAT
    end
    if not self:IsMerchantOpen() then
        return false, L.WM_VENDOR_NO_MERCHANT
    end

    local count = self:GetJunkCount()
    if count <= 0 then
        return true, 0
    end

    if C_MerchantFrame and C_MerchantFrame.SellAllJunkItems then
        local ok = pcall(C_MerchantFrame.SellAllJunkItems)
        if not ok then
            return false, L.WM_VENDOR_NO_MERCHANT
        end
    else
        return false, L.WM_VENDOR_NO_MERCHANT
    end

    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        WarbandMateAPI:RequestRefresh()
    end
    return true, count
end

function Vendor:RunAutoService()
    local settings = self:EnsureDB()
    if not self:IsMerchantOpen() or IsInCombat() then
        return
    end

    local repairedCost, soldCount = 0, 0

    if settings.autoRepair then
        local cost, canRepair = self:GetRepairCost()
        if canRepair and (cost or 0) > 0 then
            local ok = self:RepairAll(settings.useGuildFunds)
            if ok then
                repairedCost = cost or 0
                if settings.verbose then
                    WarbandMateAPI:Print(string.format(L.WM_VENDOR_AUTO_REPAIRED, FormatMoney(repairedCost)))
                end
            end
        end
    end

    if settings.autoSellJunk then
        local count = self:GetJunkCount()
        if count > 0 then
            local ok, sold = self:SellJunk()
            if ok then
                soldCount = sold or count
                if settings.verbose then
                    WarbandMateAPI:Print(string.format(L.WM_VENDOR_AUTO_SOLD, soldCount))
                end
            end
        end
    end

    self.lastService = {
        at = time and time() or 0,
        repaired = repairedCost,
        sold = soldCount,
        idle = repairedCost == 0 and soldCount == 0,
    }
end

function Vendor:RegisterStream()
    if not WarbandMateAPI or not WarbandMateAPI.DataHub then
        return
    end
    WarbandMateAPI.DataHub:RegisterStream({
        id = "vendor.junk",
        version = 1,
        title = L.WM_VENDOR_JUNK_TITLE,
        poll = 5,
        collect = function(ctx)
            for _, item in ipairs(Vendor:GetJunkItems()) do
                ctx.acquireRow({
                    itemID = item.itemID,
                    name = item.name,
                    quantity = item.quantity,
                    bag = item.bag,
                    slot = item.slot,
                })
            end
        end,
    })
end

function Vendor:RegisterService()
    if not WarbandMateAPI or not WarbandMateAPI.RegisterService then
        return
    end
    WarbandMateAPI:RegisterService("vendor", {
        RepairAll = function()
            return Vendor:RepairAll()
        end,
        SellJunk = function()
            return Vendor:SellJunk()
        end,
        GetJunkCount = function()
            return Vendor:GetJunkCount()
        end,
        IsMerchantOpen = function()
            return Vendor:IsMerchantOpen()
        end,
    })
end

if WarbandMateAPI and WarbandMateAPI.RegisterEvent then
    for _, event in ipairs({ "MERCHANT_SHOW", "MERCHANT_UPDATE", "MERCHANT_CLOSED", "BAG_UPDATE_DELAYED" }) do
        WarbandMateAPI:RegisterEvent(event, function()
            if WarbandMateAPI.RequestRefresh then
                WarbandMateAPI:RequestRefresh()
            end
        end)
    end

    WarbandMateAPI:RegisterEvent("MERCHANT_CLOSED", function()
        Vendor.autoServed = false
    end)

    WarbandMateAPI:RegisterEvent("MERCHANT_SHOW", function()
        if Vendor.autoServed then
            return
        end
        Vendor.autoServed = true
        local function Run()
            Vendor:RunAutoService()
            if WarbandMateAPI.RequestRefresh then
                WarbandMateAPI:RequestRefresh()
            end
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0.4, Run)
        else
            Run()
        end
    end)
end

Vendor:RegisterStream()
Vendor:RegisterService()
