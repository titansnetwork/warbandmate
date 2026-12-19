local addonName, ns = ...

-- Shared vendor data ----------------------------------------------------------
local function GetVendorData()
    local db = ns.db
    if not db then
        return nil
    end
    db.data = db.data or {}
    db.data.vendor = db.data.vendor or {}
    return db.data.vendor
end

local function GetRestock()
    local vendor = GetVendorData()
    if not vendor then
        return {}
    end
    if type(vendor.restock) ~= "table" then
        vendor.restock = {}
    end
    return vendor.restock
end

local function GetVendorModule()
    return ns.Registry and ns.Registry:GetModule("vendor") or nil
end

local function IsFeatureActive(featureId)
    local module = GetVendorModule()
    local enabled = module and module.settings and module.settings.enabled
    return enabled and enabled[featureId] == true or false
end

local function GetFeatureOption(featureId, key, default)
    local module = GetVendorModule()
    local options = module and module.settings and module.settings.options
    local values = options and options[featureId]
    if type(values) == "table" and values[key] ~= nil then
        return values[key]
    end
    return default
end

local function FormatMoney(copper)
    copper = math.floor(tonumber(copper) or 0)
    if type(GetMoneyString) == "function" then
        local ok, text = pcall(GetMoneyString, copper)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local rest = copper % 100
    return string.format("%dG %dS %dC", gold, silver, rest)
end

local function Print(message)
    ns:Print(tostring(message or ""))
end

local function IsMerchantOpen()
    local frame = _G.MerchantFrame
    return frame ~= nil and frame.IsShown ~= nil and frame:IsShown() and true or false
end

local function InCombat()
    if type(InCombatLockdown) ~= "function" then
        return false
    end
    local ok, value = pcall(InCombatLockdown)
    return ok and value and true or false
end

local function GetMerchantName()
    if not IsMerchantOpen() then
        return nil
    end
    local frame = _G.MerchantFrame
    local title = frame and frame.TitleText and frame.TitleText.GetText and frame.TitleText:GetText()
    if type(title) == "string" and title ~= "" then
        return title
    end
    if type(UnitName) == "function" then
        local ok, name = pcall(UnitName, "npc")
        if ok and type(name) == "string" and name ~= "" then
            return name
        end
    end
    return nil
end

local function GetContainerAPI()
    if C_Container
        and type(C_Container.GetContainerNumSlots) == "function"
        and type(C_Container.GetContainerItemInfo) == "function"
        and type(C_Container.UseContainerItem) == "function" then
        return C_Container
    end
    return nil
end

local function ForEachBagItem(callback)
    local container = GetContainerAPI()
    if not container then
        return
    end
    local maxBag = tonumber(NUM_BAG_SLOTS) or 4
    for bag = 0, maxBag do
        local okSlots, slots = pcall(container.GetContainerNumSlots, bag)
        slots = okSlots and tonumber(slots) or 0
        for slot = 1, slots do
            local okInfo, info = pcall(container.GetContainerItemInfo, bag, slot)
            if okInfo and type(info) == "table" and info.itemID and not info.isLocked then
                callback(bag, slot, info)
            end
        end
    end
end

local function GetItemDisplay(itemID)
    itemID = tonumber(itemID)
    local name
    local quality
    local icon
    local sellPrice
    if itemID then
        if C_Item and type(C_Item.GetItemNameByID) == "function" then
            local ok, value = pcall(C_Item.GetItemNameByID, itemID)
            if ok and type(value) == "string" and value ~= "" then
                name = value
            end
        end
        if C_Item and type(C_Item.GetItemInfo) == "function" then
            local ok, itemName, _, itemQuality, _, _, _, _, _, _, itemIcon, itemSell = pcall(C_Item.GetItemInfo, itemID)
            if ok then
                if type(itemName) == "string" and itemName ~= "" then
                    name = name or itemName
                end
                if type(itemQuality) == "number" then
                    quality = itemQuality
                end
                if itemIcon then
                    icon = itemIcon
                end
                if type(itemSell) == "number" then
                    sellPrice = itemSell
                end
            end
        end
        if (not name or not quality) and type(GetItemInfo) == "function" then
            local ok, itemName, _, itemQuality = pcall(GetItemInfo, itemID)
            if ok then
                if type(itemName) == "string" and itemName ~= "" then
                    name = name or itemName
                end
                if type(itemQuality) == "number" then
                    quality = quality or itemQuality
                end
            end
        end
    end
    name = name or string.format(ns.T("Item #%d", "物品 #%d"), itemID or 0)
    return name, tonumber(quality) or 1, icon, tonumber(sellPrice) or 0
end

local function GetItemCountSafe(itemID)
    local getCount = (C_Item and C_Item.GetItemCount) or GetItemCount
    if type(getCount) ~= "function" then
        return 0
    end
    local ok, count = pcall(getCount, itemID, false, false)
    if ok then
        return math.max(0, math.floor(tonumber(count) or 0))
    end
    return 0
end

local function GetMaxStack(itemID)
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if type(getInfo) == "function" then
        local ok, _, _, _, _, _, _, _, maxStack = pcall(getInfo, itemID)
        if ok and type(maxStack) == "number" and maxStack > 0 then
            return math.floor(maxStack)
        end
    end
    return 20
end

local function GetCursorItemID()
    if type(GetCursorInfo) ~= "function" then
        return nil
    end
    local ok, kind, first, second = pcall(GetCursorInfo)
    if not ok or kind ~= "item" then
        return nil
    end
    local function Extract(value)
        if type(value) == "number" and value > 0 then
            return math.floor(value)
        end
        if type(value) == "string" then
            local id = value:match("item:(%d+)")
            if id then
                return tonumber(id)
            end
            local numeric = tonumber(value)
            if numeric and numeric > 0 then
                return math.floor(numeric)
            end
        end
    end
    return Extract(first) or Extract(second)
end

-- Junk items -----------------------------------------------------------------
local function GetJunkItems()
    local list = {}
    ForEachBagItem(function(bag, slot, info)
        if info.quality == 0 then
            local name, quality, icon, sellPrice = GetItemDisplay(info.itemID)
            list[#list + 1] = {
                itemID = info.itemID,
                name = name,
                quality = quality,
                icon = info.iconFileID or icon,
                quantity = tonumber(info.stackCount or info.quantity) or 1,
                bag = bag,
                slot = slot,
                sellPrice = sellPrice,
            }
        end
    end)
    table.sort(list, function(a, b)
        if a.name ~= b.name then
            return tostring(a.name) < tostring(b.name)
        end
        return (a.itemID or 0) < (b.itemID or 0)
    end)
    return list
end

local function CountPoorItems()
    local count = 0
    ForEachBagItem(function(_, _, info)
        if info.quality == 0 then
            count = count + 1
        end
    end)
    return count
end

local function GetJunkSummary()
    local items = GetJunkItems()
    local value = 0
    for _, item in ipairs(items) do
        value = value + (tonumber(item.sellPrice) or 0) * (tonumber(item.quantity) or 1)
    end
    return items, value
end

local function SellPoorItems()
    local container = GetContainerAPI()
    if not container or not IsMerchantOpen() then
        return 0
    end
    if InCombat() then
        return 0
    end
    local sold = 0
    ForEachBagItem(function(bag, slot, info)
        if info.quality == 0 then
            local ok = pcall(container.UseContainerItem, bag, slot)
            if ok then
                sold = sold + 1
            end
        end
    end)
    return sold
end

local function RepairEquipment(useGuildFunds)
    if InCombat() then
        return false, "combat"
    end
    if type(RepairAllItems) ~= "function" then
        return false, "RepairAllItems unavailable"
    end
    if type(CanMerchantRepair) == "function" then
        local ok, canRepair = pcall(CanMerchantRepair)
        if ok and canRepair == false then
            return false, "cannot_repair"
        end
    end
    local useGuild = false
    if useGuildFunds then
        if type(CanGuildBankRepair) == "function" then
            local ok, allowed = pcall(CanGuildBankRepair)
            useGuild = ok and allowed and true or false
        end
    end
    local ok, err = pcall(RepairAllItems, useGuild)
    if ok then
        return true
    end
    return false, err
end

local function GetRepairSummary()
    if not IsMerchantOpen() then
        return 0, false
    end
    if type(GetRepairAllCost) == "function" then
        local ok, cost, canRepair = pcall(GetRepairAllCost)
        if ok then
            return tonumber(cost) or 0, canRepair == true
        end
    end
    if type(CanMerchantRepair) == "function" then
        local ok, canRepair = pcall(CanMerchantRepair)
        if ok then
            return 0, canRepair == true
        end
    end
    return 0, true
end

-- Restock list ---------------------------------------------------------------
local function AddRestockItem(itemID, target)
    itemID = tonumber(itemID)
    if not itemID or itemID <= 0 then
        return false
    end
    local restock = GetRestock()
    local current = tonumber(restock[itemID]) or 0
    target = tonumber(target)
    if target == nil then
        if current > 0 then
            target = current + 1
        else
            target = GetMaxStack(itemID)
        end
    end
    target = math.max(1, math.floor(target))
    restock[itemID] = target
    return true, target
end

local function RemoveRestockItem(itemID)
    itemID = tonumber(itemID)
    if not itemID then
        return false
    end
    local restock = GetRestock()
    local removed = false
    if restock[itemID] ~= nil then
        restock[itemID] = nil
        removed = true
    end
    if restock[tostring(itemID)] ~= nil then
        restock[tostring(itemID)] = nil
        removed = true
    end
    return removed
end

local function ClearRestock()
    local vendor = GetVendorData()
    if vendor then
        vendor.restock = {}
    end
    return true
end

local function GetRestockEntries()
    local restock = GetRestock()
    local entries = {}
    local seen = {}
    for rawID, rawTarget in pairs(restock) do
        local itemID = tonumber(rawID)
        local target = tonumber(rawTarget) or 0
        if itemID and itemID > 0 and target > 0 and not seen[itemID] then
            seen[itemID] = true
            local name, quality, icon = GetItemDisplay(itemID)
            local have = GetItemCountSafe(itemID)
            entries[#entries + 1] = {
                itemID = itemID,
                name = name,
                quality = quality,
                icon = icon,
                target = math.floor(target),
                have = have,
                need = math.max(0, math.floor(target) - have),
            }
        end
    end
    table.sort(entries, function(a, b)
        if a.name ~= b.name then
            return tostring(a.name) < tostring(b.name)
        end
        return (a.itemID or 0) < (b.itemID or 0)
    end)
    return entries
end

local function ExportRestockToAuctionator()
    local entries = {}
    for _, entry in ipairs(GetRestockEntries()) do
        if entry.need > 0 then
            entries[#entries + 1] = { itemID = entry.itemID, quantity = entry.need, name = entry.name }
        end
    end
    if #entries == 0 then
        Print(ns.T("Restock list has no items below target.", "补货清单中没有低于目标的物品。"))
        return false, "empty"
    end
    local items = ns.API and type(ns.API.GetService) == "function" and ns.API:GetService("items") or nil
    if not (items and type(items.CreateShoppingList) == "function") then
        Print(ns.T("Inventory shopping list service is unavailable.", "背包采购清单服务不可用。"))
        return false, "no_service"
    end
    local listName = ns.T("WarbandMate Restock", "WarbandMate 补货")
    local okCall, result, detail = pcall(items.CreateShoppingList, items, listName, entries)
    if okCall and result then
        local count = tonumber(detail) or #entries
        Print(string.format(ns.T("Exported %d items to the Auctionator shopping list \"%s\".",
            "已将 %d 件物品导出到 Auctionator 购物清单“%s”。"), count, listName))
        return true, count
    elseif okCall and result == false and detail == "auctionator" then
        Print(ns.T("Auctionator is not installed or its API is unavailable.",
            "未安装 Auctionator 或其 API 不可用。"))
        return false, "auctionator"
    elseif okCall and result == false and detail == "empty" then
        Print(ns.T("Restock list has no items below target.", "补货清单中没有低于目标的物品。"))
        return false, "empty"
    end
    Print(string.format(ns.T("Could not export shopping list: %s", "无法导出购物清单：%s"),
        tostring(detail or result or "?")))
    return false, detail or result
end

local function RestockAtMerchant(force)
    if force ~= true and not IsFeatureActive("vendor.autoRestock") then
        return 0
    end
    if not IsMerchantOpen() or InCombat() then
        return 0
    end
    local entries = GetRestockEntries()
    if #entries == 0 then
        return 0
    end
    local numItems = type(GetMerchantNumItems) == "function" and GetMerchantNumItems() or 0
    if numItems <= 0 then
        return 0
    end

    local merchant = {}
    for index = 1, numItems do
        if type(GetMerchantItemLink) == "function" then
            local link = GetMerchantItemLink(index)
            local itemID = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
            if itemID then
                merchant[itemID] = index
            end
        end
    end

    local getInfo = type(GetMerchantItemInfo) == "function" and GetMerchantItemInfo or nil
    local bought = 0
    for _, entry in ipairs(entries) do
        local index = merchant[entry.itemID]
        if index and getInfo and entry.need > 0 then
            local okInfo, _, _, _, stackSize, numAvailable = pcall(getInfo, index)
            if okInfo then
                stackSize = (tonumber(stackSize) or 0) > 0 and math.floor(tonumber(stackSize)) or 1
                local units = math.ceil(entry.need / stackSize)
                if numAvailable and tonumber(numAvailable) and tonumber(numAvailable) > 0 then
                    units = math.min(units, math.floor(tonumber(numAvailable)))
                end
                if units > 0 then
                    local okBuy = pcall(BuyMerchantItem, index, units)
                    if okBuy then
                        bought = bought + math.min(entry.need, units * stackSize)
                    end
                end
            end
        end
    end
    return bought
end

-- Warnings -------------------------------------------------------------------
local LOW_DURABILITY_PERCENT = 20
local LOW_FREE_SLOTS = 2
local alertState = { warnedDurability = false, warnedBags = false }

local function GetLowestDurabilityPercent()
    if type(GetInventoryItemDurability) ~= "function" then
        return nil
    end
    local lowest
    for slot = 1, 19 do
        local ok, current, maximum = pcall(GetInventoryItemDurability, slot)
        if ok and current and maximum and maximum > 0 then
            local percent = current / maximum * 100
            if not lowest or percent < lowest then
                lowest = percent
            end
        end
    end
    return lowest
end

local function GetFreeBagSlots()
    local getFree = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
    if type(getFree) ~= "function" then
        return nil
    end
    local free = 0
    local maxBag = tonumber(NUM_BAG_SLOTS) or 4
    for bag = 0, maxBag do
        local ok, slots, bagType = pcall(getFree, bag)
        if ok and slots and (bagType == nil or bagType == 0) then
            free = free + (tonumber(slots) or 0)
        end
    end
    return free
end

local function CheckWarnings(ctx, silent)
    if InCombat() then
        return
    end
    local warnDurability = ctx:GetOption("warnDurability") ~= false
    local warnBags = ctx:GetOption("warnBagsFull") ~= false

    if warnDurability then
        local percent = GetLowestDurabilityPercent()
        if percent and percent <= LOW_DURABILITY_PERCENT then
            if not alertState.warnedDurability then
                alertState.warnedDurability = true
                if not silent then
                    ctx:Print(string.format(
                        ns.T("Low durability: %d%%. Repair before it breaks.", "耐久偏低：%d%%，记得修理。"),
                        math.floor(percent + 0.5)))
                end
            end
        else
            alertState.warnedDurability = false
        end
    else
        alertState.warnedDurability = false
    end

    if warnBags then
        local free = GetFreeBagSlots()
        if free and free <= LOW_FREE_SLOTS then
            if not alertState.warnedBags then
                alertState.warnedBags = true
                if not silent then
                    ctx:Print(string.format(
                        ns.T("Bags almost full: %d slots left.", "背包快满了：剩余 %d 格。"), free))
                end
            end
        else
            alertState.warnedBags = false
        end
    else
        alertState.warnedBags = false
    end
end

-- UI views -------------------------------------------------------------------
local refreshMerchantView
local refreshRestockView
local refreshJunkView

local function OpenVendorSubtab(key)
    local api = ns.API
    if api and api.OpenTab then
        api:OpenTab("vendor")
    end
    local module = ns.Registry and ns.Registry:GetModule("vendor") or nil
    local ui = ns.UI
    local map = {
        merchant = "vendor.merchant",
        junk = "vendor.junk",
        restock = "vendor.restock",
        settings = "vendor.settings",
    }
    if module and ui and type(ui.ShowModuleSubtab) == "function" then
        pcall(ui.ShowModuleSubtab, ui, module, map[key] or "vendor.merchant")
    end
end

local function CreateMerchantView(panel, ctx)
    local UI = ns.UI
    local infoPanel = UI:CreatePanel(panel, {
        width = 468,
        height = 84,
        x = 0,
        y = 0,
        variant = "panel",
    })
    local status = UI:CreateLabel(infoPanel, {
        kind = "value",
        text = "",
        x = 12,
        y = -12,
        width = 444,
        align = "left",
    })
    local detail = UI:CreateLabel(infoPanel, {
        kind = "secondary",
        text = "",
        color = "muted",
        x = 12,
        y = -34,
        width = 444,
        align = "left",
    })
    local repairDetail = UI:CreateLabel(infoPanel, {
        kind = "secondary",
        text = "",
        color = "muted",
        x = 12,
        y = -56,
        width = 444,
        align = "left",
    })

    local function RefreshView()
        if IsMerchantOpen() then
            local name = GetMerchantName()
            if name then
                status:SetText(string.format(ns.T("Merchant open: %s", "商人已打开：%s"), name))
            else
                status:SetText(ns.T("Merchant open", "商人已打开"))
            end
        else
            status:SetText(ns.T("No merchant open", "未打开商人界面"))
        end
        local junk, value = GetJunkSummary()
        detail:SetText(string.format(
            ns.T("Poor items in bags: %d (vendor value: %s)",
                "背包中粗糙品质物品：%d 件（商人价值：%s）"),
            #junk, FormatMoney(value)))
        if IsMerchantOpen() then
            local cost, canRepair = GetRepairSummary()
            if canRepair then
                repairDetail:SetText(string.format(ns.T("Repair cost: %s", "修理费用：%s"),
                    FormatMoney(cost)))
            else
                repairDetail:SetText(ns.T("This merchant cannot repair.", "该商人不能修理。"))
            end
        else
            repairDetail:SetText("")
        end
    end

    local refreshButton = UI:CreateButton(panel, {
        text = ns.T("Refresh", "刷新"),
        width = 80,
        height = 22,
        point = "TOPRIGHT",
        relativePoint = "TOPRIGHT",
        x = -24,
        y = -2,
        onClick = function()
            RefreshView()
        end,
    })

    local repairButton = UI:CreateButton(panel, {
        text = ns.T("Repair", "修理装备"),
        width = 96,
        height = 22,
        point = "TOPRIGHT",
        relativeTo = refreshButton,
        relativePoint = "TOPLEFT",
        x = -8,
        y = 0,
        onClick = function()
            if not IsMerchantOpen() then
                ctx:Print(ns.T("Open a merchant first.", "请先打开商人界面。"))
                return
            end
            if InCombat() then
                ctx:Print(ns.T("Cannot do that in combat.", "战斗中不能执行该操作。"))
                return
            end
            local useGuild = GetFeatureOption("vendor.repair", "guildFunds", false) and true or false
            local ok, err = RepairEquipment(useGuild)
            if ok then
                ctx:Print(ns.T("Equipment repaired.", "已修理装备。"))
            elseif err == "cannot_repair" then
                ctx:Print(ns.T("This merchant cannot repair.", "该商人不能修理。"))
            elseif err == "combat" then
                ctx:Print(ns.T("Cannot do that in combat.", "战斗中不能执行该操作。"))
            elseif err and err ~= "RepairAllItems unavailable" then
                ctx:LogError(tostring(err))
            end
            RefreshView()
        end,
    })
    panel.merchantRepairButton = repairButton
    panel.repairButton = repairButton

    local sellButton = UI:CreateButton(panel, {
        text = ns.T("Sell Poor Items", "出售灰色物品"),
        width = 124,
        height = 22,
        point = "TOPRIGHT",
        relativeTo = repairButton,
        relativePoint = "TOPLEFT",
        x = -8,
        y = 0,
        onClick = function()
            if not IsMerchantOpen() then
                ctx:Print(ns.T("Open a merchant first.", "请先打开商人界面。"))
                return
            end
            if InCombat() then
                ctx:Print(ns.T("Cannot do that in combat.", "战斗中不能执行该操作。"))
                return
            end
            local sold = SellPoorItems()
            ctx:Print(string.format(ns.T("Sold %d poor items.", "已出售 %d 件粗糙品质物品。"), sold))
            RefreshView()
        end,
    })
    panel.merchantSellButton = sellButton

    panel.merchantStatus = status
    panel.merchantDetail = detail
    panel.merchantRepairDetail = repairDetail
    panel.refresh = RefreshView
    refreshMerchantView = RefreshView
    RefreshView()
end

local function CreateJunkView(panel, ctx)
    local UI = ns.UI
    local summary = UI:CreateLabel(panel, {
        kind = "muted",
        text = "",
        x = 0,
        y = -6,
        width = 700,
        wrap = false,
    })
    panel.junkSummary = summary

    local refreshButton = UI:CreateButton(panel, {
        text = ns.T("Refresh", "刷新"),
        width = 84,
        height = 24,
        point = "TOPRIGHT",
        relativePoint = "TOPRIGHT",
        x = -24,
        y = 0,
        onClick = function()
            if refreshJunkView then
                refreshJunkView()
            end
        end,
    })
    panel.junkRefreshButton = refreshButton

    local sellButton = UI:CreateButton(panel, {
        text = ns.T("Sell Poor Items", "出售灰色物品"),
        width = 124,
        height = 24,
        point = "TOPRIGHT",
        relativeTo = refreshButton,
        relativePoint = "TOPLEFT",
        x = -8,
        y = 0,
        onClick = function()
            if not IsMerchantOpen() then
                ctx:Print(ns.T("Open a merchant first.", "请先打开商人界面。"))
                return
            end
            if InCombat() then
                ctx:Print(ns.T("Cannot do that in combat.", "战斗中不能执行该操作。"))
                return
            end
            local sold = SellPoorItems()
            ctx:Print(string.format(ns.T("Sold %d poor items.", "已出售 %d 件粗糙品质物品。"), sold))
            local merchant = GetVendorModule() and GetVendorModule()._subtabFrames
            if merchant and merchant["vendor.merchant"] and merchant["vendor.merchant"].refresh then
                pcall(merchant["vendor.merchant"].refresh, merchant["vendor.merchant"])
            end
            if RefreshView then
                RefreshView()
            end
        end,
    })
    panel.junkSellButton = sellButton

    local listHolder = UI:CreatePanel(panel, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", panel, "TOPLEFT", 0, -34 },
            { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0 },
        },
    })
    panel.junkHolder = listHolder

    local listView = UI:CreateList(listHolder, {
        rowHeight = 28,
        rowWidth = 900,
        rightInset = 24,
        emptyText = ns.T("No poor-quality items in your bags.", "背包里没有粗糙品质物品。"),
        onBind = function(row, entry)
            if not row.itemButton then
                row.itemButton = UI:CreateItemButton(row, {
                    size = 18,
                    showCount = false,
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 8,
                    y = 0,
                })
                row.nameText = UI:CreateLabel(row, {
                    kind = "value",
                    text = "",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 38,
                    y = 0,
                    width = 540,
                    wrap = false,
                })
                row.quantityText = UI:CreateLabel(row, {
                    kind = "value",
                    text = "",
                    point = "RIGHT",
                    relativePoint = "RIGHT",
                    x = -116,
                    y = 0,
                    width = 100,
                    align = "right",
                    wrap = false,
                })
                row.valueText = UI:CreateLabel(row, {
                    kind = "accent",
                    text = "",
                    point = "RIGHT",
                    relativePoint = "RIGHT",
                    x = -8,
                    y = 0,
                    width = 110,
                    align = "right",
                    wrap = false,
                })
            end
            if entry then
                row.itemButton:SetItem({
                    id = entry.itemID,
                    name = entry.name,
                    icon = entry.icon,
                    quality = entry.quality,
                    count = entry.quantity,
                })
                row.nameText:SetText(tostring(entry.name or ""))
                row.quantityText:SetText("x" .. tostring(entry.quantity or 1))
                row.valueText:SetText(FormatMoney((tonumber(entry.sellPrice) or 0) * (tonumber(entry.quantity) or 1)))
            end
        end,
    })
    panel.junkList = listView

    RefreshView = function()
        local items, value = GetJunkSummary()
        panel.junkResults = items
        listView:SetData(items)
        summary:SetText(string.format(
            ns.T("Poor items: %d · vendor value: %s", "粗糙品质物品：%d 件 · 商人价值：%s"),
            #items, FormatMoney(value)))
    end
    panel.refresh = RefreshView
    refreshJunkView = RefreshView
    RefreshView()
end

local function CreateRestockView(panel, ctx)
    local UI = ns.UI
    local summaryPanel = UI:CreatePanel(panel, {
        width = 468,
        height = 44,
        x = 0,
        y = 0,
        variant = "panel",
    })
    local summary = UI:CreateLabel(summaryPanel, {
        kind = "value",
        text = "",
        x = 12,
        y = -13,
        width = 444,
        align = "left",
    })

    local listView

    local function RefreshView()
        local entries = GetRestockEntries()
        local deficit = 0
        for _, entry in ipairs(entries) do
            deficit = deficit + (tonumber(entry.need) or 0)
        end
        summary:SetText(string.format(
            ns.T("Restock list: %d item types · missing units: %d",
                "补货清单：%d 种物品 · 缺少数量：%d"),
            #entries, deficit))
        if listView then
            listView:SetData(entries)
        end
    end

    local function AddRestockFromCursor()
        local itemID = GetCursorItemID()
        if not itemID then
            ctx:Print(ns.T("Put an item on the cursor first.", "请先把物品放到光标上。"))
            return
        end
        local ok, target = AddRestockItem(itemID)
        if ok then
            local name = GetItemDisplay(itemID)
            ctx:Print(string.format(ns.T("Restock added: %s (target %d)",
                "已加入补货：%s（目标 %d）"), tostring(name), tonumber(target) or 1))
            RefreshView()
        end
    end

    local addButton = UI:CreateButton(panel, {
        text = ns.T("Add Cursor Item", "添加鼠标物品"),
        width = 132,
        height = 22,
        point = "TOPRIGHT",
        relativePoint = "TOPRIGHT",
        x = -24,
        y = -2,
        onClick = AddRestockFromCursor,
    })
    if addButton.SetScript then
        pcall(addButton.SetScript, addButton, "OnReceiveDrag", AddRestockFromCursor)
    end
    panel.restockAddButton = addButton

    local clearButton = UI:CreateButton(panel, {
        text = ns.T("Clear List", "清空清单"),
        width = 96,
        height = 22,
        point = "TOPRIGHT",
        relativeTo = addButton,
        relativePoint = "TOPLEFT",
        x = -8,
        y = 0,
        onClick = function()
            ClearRestock()
            ctx:Print(ns.T("Restock list cleared.", "补货清单已清空。"))
            RefreshView()
        end,
    })
    panel.restockClearButton = clearButton

    local exportButton = UI:CreateButton(panel, {
        text = ns.T("Export to Auctionator", "导出到拍卖行"),
        width = 140,
        height = 22,
        point = "TOPRIGHT",
        relativeTo = clearButton,
        relativePoint = "TOPLEFT",
        x = -8,
        y = 0,
        onClick = function()
            ExportRestockToAuctionator()
        end,
    })
    panel.restockExportButton = exportButton

    local buyButton = UI:CreateButton(panel, {
        text = ns.T("Buy Missing Now", "立即补货"),
        width = 128,
        height = 22,
        point = "TOPRIGHT",
        relativeTo = exportButton,
        relativePoint = "TOPLEFT",
        x = -8,
        y = 0,
        onClick = function()
            if not IsMerchantOpen() then
                ctx:Print(ns.T("Open a merchant first.", "请先打开商人界面。"))
                return
            end
            if InCombat() then
                ctx:Print(ns.T("Cannot do that in combat.", "战斗中不能执行该操作。"))
                return
            end
            local bought = RestockAtMerchant(true)
            if bought > 0 then
                ctx:Print(string.format(ns.T("Restocked %d items.", "已补货 %d 件。"), bought))
            else
                ctx:Print(ns.T("Nothing to restock from this merchant.", "当前商人处没有需要补货的物品。"))
            end
            RefreshView()
        end,
    })
    panel.restockBuyButton = buyButton

    listView = UI:CreateList(panel, {
        rowHeight = 28,
        rowWidth = 900,
        rightInset = 24,
        emptyText = ns.T("Restock list is empty. Pick up an item on the cursor, then click \"Add Cursor Item\".",
            "补货清单为空。将物品拾取到鼠标上，然后点击“添加鼠标物品”。"),
        emptyX = 6,
        emptyY = -60,
        emptyWidth = 560,
        onBind = function(row, entry)
            if not row.itemButton then
                row.itemButton = UI:CreateItemButton(row, {
                    size = 18,
                    showCount = false,
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 8,
                    y = 0,
                })
                row.nameText = UI:CreateLabel(row, {
                    kind = "body",
                    text = "",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 38,
                    y = 0,
                    width = 520,
                    wrap = false,
                })
                row.infoText = UI:CreateLabel(row, {
                    kind = "value",
                    text = "",
                    point = "RIGHT",
                    relativePoint = "RIGHT",
                    x = -86,
                    y = 0,
                    width = 240,
                    align = "right",
                    wrap = false,
                })
                row.removeButton = UI:CreateButton(row, {
                    text = ns.T("Remove", "移除"),
                    width = 64,
                    height = 20,
                    size = "sm",
                    variant = "ghost",
                    point = "RIGHT",
                    relativePoint = "RIGHT",
                    x = -8,
                    y = 0,
                    onClick = function()
                        local current = row.entry
                        if not current then
                            return
                        end
                        RemoveRestockItem(current.itemID)
                        ctx:Print(string.format(ns.T("Removed %s from the restock list.", "已从补货清单移除 %s。"),
                            tostring(current.name or current.itemID)))
                        RefreshView()
                    end,
                })
            end
            row.entry = entry
            if entry then
                row.itemButton:SetItem({
                    id = entry.itemID,
                    name = entry.name,
                    icon = entry.icon,
                    quality = entry.quality,
                    count = entry.target,
                })
                row.nameText:SetText(tostring(entry.name or ("#" .. tostring(entry.itemID or ""))))
                row.infoText:SetText(string.format(ns.T("Target %d · have %d · need %d",
                    "目标 %d · 现有 %d · 缺少 %d"),
                    tonumber(entry.target) or 0, tonumber(entry.have) or 0, tonumber(entry.need) or 0))
                UI:SetTextColor(row.infoText, (tonumber(entry.need) or 0) > 0 and "warn" or "good")
            end
        end,
    })
    listView.scroll:ClearAllPoints()
    listView.scroll:SetPoint("TOPLEFT", 0, -54)
    listView.scroll:SetPoint("BOTTOMRIGHT", -24, 0)
    panel.restockList = listView
    panel.restockSummary = summary
    panel.refresh = RefreshView
    refreshRestockView = RefreshView
    RefreshView()
end

-- Commands & service ---------------------------------------------------------
local function RunVendorCommand(rest)
    local raw = (tostring(rest or ""):gsub("^%s+", ""):gsub("%s+$", ""))
    local lower = string.lower(raw)
    local command, arg = raw:match("^(%S+)%s*(.-)$")
    command = command and string.lower(command) or ""
    if command == "" or command == "open" then
        OpenVendorSubtab("merchant")
        return
    end
    if command == "junk" then
        OpenVendorSubtab("junk")
        return
    end
    if command == "repair" then
        if not IsMerchantOpen() then
            Print(ns.T("Open a merchant first.", "请先打开商人界面。"))
            return
        end
        if InCombat() then
            Print(ns.T("Cannot do that in combat.", "战斗中不能执行该操作。"))
            return
        end
        local useGuild = GetFeatureOption("vendor.repair", "guildFunds", false) and true or false
        local ok, reason = RepairEquipment(useGuild)
        if ok then
            Print(ns.T("Equipment repaired.", "已修理装备。"))
        elseif reason == "cannot_repair" then
            Print(ns.T("This merchant cannot repair.", "该商人不能修理。"))
        else
            Print(ns.T("Could not repair equipment.", "无法修理装备。"))
        end
        return
    end
    if command == "sell" then
        if not IsMerchantOpen() then
            Print(ns.T("Open a merchant first.", "请先打开商人界面。"))
            return
        end
        if InCombat() then
            Print(ns.T("Cannot do that in combat.", "战斗中不能执行该操作。"))
            return
        end
        local sold = SellPoorItems()
        Print(string.format(ns.T("Sold %d poor items.", "已出售 %d 件粗糙品质物品。"), sold))
        return
    end
    if command == "restock" then
        local sub, subArg = raw:match("^%S+%s+(%S+)%s*(.-)$")
        sub = sub and string.lower(sub) or ""
        if sub == "" or sub == "open" then
            OpenVendorSubtab("restock")
            return
        end
        if sub == "add" then
            local itemID = GetCursorItemID() or tonumber(subArg)
            if not itemID then
                Print(ns.T("Put an item on the cursor first.", "请先把物品放到光标上。"))
                return
            end
            local ok, target = AddRestockItem(itemID)
            if ok then
                Print(string.format(ns.T("Restock added: %s (target %d)", "已加入补货：%s（目标 %d）"),
                    tostring(GetItemDisplay(itemID)), tonumber(target) or 1))
            end
            return
        end
        if sub == "remove" then
            local itemID = tonumber(subArg)
            if itemID and RemoveRestockItem(itemID) then
                Print(string.format(ns.T("Removed item %s from the restock list.", "已从补货清单移除物品 %s。"),
                    tostring(itemID)))
            else
                Print(ns.T("That item is not in the restock list.", "该物品不在补货清单中。"))
            end
            return
        end
        if sub == "clear" then
            ClearRestock()
            Print(ns.T("Restock list cleared.", "补货清单已清空。"))
            return
        end
        if sub == "list" then
            local entries = GetRestockEntries()
            if #entries == 0 then
                Print(ns.T("Restock list is empty.", "补货清单为空。"))
                return
            end
            for _, entry in ipairs(entries) do
                Print(string.format(ns.T("%s: target %d, have %d, need %d",
                    "%s：目标 %d，现有 %d，缺少 %d"),
                    tostring(entry.name), entry.target, entry.have, entry.need))
            end
            return
        end
        if sub == "export" then
            ExportRestockToAuctionator()
            return
        end
        if sub == "buy" then
            if not IsMerchantOpen() then
                Print(ns.T("Open a merchant first.", "请先打开商人界面。"))
                return
            end
            local bought = RestockAtMerchant(true)
            if bought > 0 then
                Print(string.format(ns.T("Restocked %d items.", "已补货 %d 件。"), bought))
            else
                Print(ns.T("Nothing to restock from this merchant.", "当前商人处没有需要补货的物品。"))
            end
            return
        end
        Print(ns.T("Usage: /wm vendor restock [add|remove <itemID>|clear|list|export|buy]",
            "用法：/wm vendor restock [add|remove <物品ID>|clear|list|export|buy]"))
        return
    end
    OpenVendorSubtab("merchant")
end

local VendorService = {
    RepairAll = function(useGuildFunds)
        return RepairEquipment(useGuildFunds == true)
    end,
    SellJunk = function()
        return SellPoorItems()
    end,
    GetJunkCount = function()
        return CountPoorItems()
    end,
    GetJunkItems = function()
        return GetJunkItems()
    end,
    IsMerchantOpen = function()
        return IsMerchantOpen()
    end,
    RestockAtMerchant = function(force)
        return RestockAtMerchant(force)
    end,
    GetRestockList = function()
        return GetRestock()
    end,
    AddRestockItem = function(itemID, target)
        return AddRestockItem(itemID, target)
    end,
    RemoveRestockItem = function(itemID)
        return RemoveRestockItem(itemID)
    end,
    ClearRestock = function()
        return ClearRestock()
    end,
    ExportRestockToAuctionator = function()
        return ExportRestockToAuctionator()
    end,
}
ns.VendorService = VendorService
if ns.API and type(ns.API.RegisterService) == "function" then
    local existing = type(ns.API.GetService) == "function" and ns.API:GetService("vendor") or nil
    if not existing then
        ns.API:RegisterService("vendor", 1, VendorService)
    end
end

-- Manifest -------------------------------------------------------------------
ns.API:DefineModule({
    id = "vendor",
    api = 1,
    title = ns.T("Vendor", "商人"),
    description = ns.T("Auto repair, selling poor items, restock list and container alerts.",
        "自动修理、出售粗糙品质物品、补货清单与背包提醒。"),
    category = "gameplay",
    group = "lootvendor",
    order = 20,
    keywords = { "vendor", "merchant", "repair", "sell", "restock", "junk", "商人", "修理", "出售", "补货", "垃圾" },
    owns = {},
    features = {
        {
            id = "vendor.repair",
            group = ns.T("Merchant", "商人"),
            order = 10,
            name = ns.T("Auto Repair", "自动修理"),
            description = ns.T("Automatically repair all equipment when a merchant window opens.",
                "打开商人界面时自动修理全部装备。"),
            default = false,
            keywords = { "vendor", "repair", "merchant", "商人", "修理" },
            options = {
                {
                    key = "guildFunds",
                    type = "boolean",
                    default = false,
                    name = ns.T("Prefer Guild Funds", "优先使用公会资金"),
                    description = ns.T("Use guild funds when the guild allows repairs, otherwise use personal gold.",
                        "公会允许修理时优先使用公会资金，否则使用个人金币。"),
                },
            },
            activate = function(ctx)
                ctx:RegisterEvent("MERCHANT_SHOW", function()
                    if not IsMerchantOpen() or InCombat() then
                        return
                    end
                    local ok, err = RepairEquipment(ctx:GetOption("guildFunds") and true or false)
                    if not ok and err and err ~= "RepairAllItems unavailable"
                        and err ~= "cannot_repair" and err ~= "combat" then
                        ctx:LogError(tostring(err))
                    end
                end)
            end,
        },
        {
            id = "vendor.sellPoor",
            group = ns.T("Merchant", "商人"),
            order = 20,
            name = ns.T("Sell Poor Items Automatically", "自动出售粗糙品质物品"),
            description = ns.T("Automatically sell unlocked poor-quality items in your bags when a merchant window opens. A manual sell button is also available on the Merchant view.",
                "打开商人界面时自动出售背包中未锁定的粗糙品质物品；商人页面也提供手动出售按钮。"),
            default = false,
            keywords = { "vendor", "sell", "poor", "gray", "merchant", "商人", "出售", "粗糙" },
            activate = function(ctx)
                ctx:RegisterEvent("MERCHANT_SHOW", function()
                    if not IsMerchantOpen() or InCombat() then
                        return
                    end
                    SellPoorItems()
                end)
            end,
        },
        {
            id = "vendor.autoRestock",
            group = ns.T("Merchant", "商人"),
            order = 30,
            name = ns.T("Auto Restock", "自动补货"),
            description = ns.T("Buy missing restock-list items from the merchant up to each target when a merchant window opens.",
                "打开商人界面时，从商人处按目标数量补足补货清单中的缺失物品。"),
            default = false,
            keywords = { "vendor", "restock", "buy", "merchant", "商人", "补货", "购买" },
            activate = function(ctx)
                ctx:RegisterEvent("MERCHANT_SHOW", function()
                    if not IsMerchantOpen() or InCombat() then
                        return
                    end
                    local function Run()
                        if not IsMerchantOpen() then
                            return
                        end
                        local bought = RestockAtMerchant()
                        if bought > 0 then
                            ctx:Print(string.format(ns.T("Restocked %d items.", "已补货 %d 件。"), bought))
                        end
                    end
                    if C_Timer and type(C_Timer.After) == "function" then
                        C_Timer.After(0.4, Run)
                    else
                        Run()
                    end
                end)
            end,
        },
        {
            id = "vendor.alerts",
            group = ns.T("Alerts", "提醒"),
            order = 40,
            name = ns.T("Inventory Alerts", "背包与耐久提醒"),
            description = ns.T("Warn once in chat when equipped durability or free bag slots drop below the threshold.",
                "装备耐久或背包空格低于阈值时在聊天框提醒一次。"),
            default = true,
            keywords = { "vendor", "alerts", "durability", "bags", "warning", "提醒", "耐久", "背包" },
            options = {
                {
                    key = "warnDurability",
                    type = "boolean",
                    default = true,
                    name = ns.T("Low durability warning", "低耐久提醒"),
                    description = ns.T("Warn once in chat when the lowest equipped durability drops to 20% or less.",
                        "装备最低耐久降到 20% 或以下时，在聊天框提醒一次。"),
                },
                {
                    key = "warnBagsFull",
                    type = "boolean",
                    default = true,
                    name = ns.T("Bag space warning", "背包将满提醒"),
                    description = ns.T("Warn once in chat when normal bags have 2 free slots or fewer.",
                        "普通背包剩余 2 格或更少时，在聊天框提醒一次。"),
                },
            },
            activate = function(ctx)
                alertState.warnedDurability = false
                alertState.warnedBags = false
                CheckWarnings(ctx, true)
                ctx:RegisterEvent("UPDATE_INVENTORY_DURABILITY", function()
                    CheckWarnings(ctx, false)
                end)
                ctx:RegisterEvent("BAG_UPDATE_DELAYED", function()
                    CheckWarnings(ctx, false)
                end)
                ctx:RegisterEvent("PLAYER_ENTERING_WORLD", function()
                    CheckWarnings(ctx, true)
                end)
            end,
            deactivate = function()
                alertState.warnedDurability = false
                alertState.warnedBags = false
            end,
        },
    },
    views = {
        {
            id = "vendor.merchant",
            title = ns.T("Merchant", "商人"),
            keywords = { "merchant", "vendor", "repair", "sell", "商人", "修理", "出售" },
            create = function(panel, ctx)
                CreateMerchantView(panel, ctx)
            end,
            refresh = function(panel, ctx)
                if panel and type(panel.refresh) == "function" then
                    panel.refresh()
                end
            end,
        },
        {
            id = "vendor.junk",
            title = ns.T("Junk Items", "灰色物品"),
            keywords = { "junk", "poor", "sell", "gray", "垃圾", "粗糙", "出售" },
            create = function(panel, ctx)
                CreateJunkView(panel, ctx)
            end,
            refresh = function(panel, ctx)
                if panel and type(panel.refresh) == "function" then
                    panel.refresh()
                end
            end,
        },
        {
            id = "vendor.restock",
            title = ns.T("Restock List", "补货清单"),
            keywords = { "restock", "buy", "list", "补货", "清单" },
            create = function(panel, ctx)
                CreateRestockView(panel, ctx)
            end,
            refresh = function(panel, ctx)
                if panel and type(panel.refresh) == "function" then
                    panel.refresh()
                end
            end,
        },
    },
    commands = {
        {
            id = "vendor",
            usage = "/wm vendor [repair|sell|junk|restock [add|remove <itemID>|clear|list|export|buy]]",
            help = ns.T("Open the Vendor page or run vendor/restock actions.",
                "打开商人页面，或执行修理、出售、补货等操作。"),
            run = RunVendorCommand,
        },
    },
})
