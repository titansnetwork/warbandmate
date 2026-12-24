local addonName, ns = ...
local L = ns.L

local Inventory = ns.Inventory
if not Inventory then
    return
end

-- Native cross-container transfer --------------------------------------------
-- Moves items between the player's bags and the open character/warband bank
-- by driving Blizzard's own C_Container pickup API. No custom container UI is
-- created; callers use the settings action buttons, /wbm inv commands or the
-- items service.
local Transfer = {}
ns.Transfer = Transfer

local function GetContainerSlots(bagID)
    local fn = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    if type(fn) ~= "function" then
        return 0
    end
    local ok, slots = pcall(fn, bagID)
    if ok and type(slots) == "number" and slots > 0 then
        return math.floor(slots)
    end
    return 0
end

local function GetContainerItem(bagID, slot)
    local fn = (C_Container and C_Container.GetContainerItemInfo) or GetContainerItemInfo
    if type(fn) ~= "function" then
        return nil
    end
    local ok, info = pcall(fn, bagID, slot)
    if not ok or info == nil then
        return nil
    end
    if type(info) == "table" then
        return {
            itemID = info.itemID,
            count = tonumber(info.stackCount or info.quantity or info.count) or 1,
            quality = info.quality,
            locked = info.isLocked == true,
        }
    end
    return nil
end

local function GetMaxStackSize(itemID)
    local byID = (C_Item and C_Item.GetItemMaxStackSizeByID) or _G.GetItemMaxStackSizeByID
    if type(byID) == "function" then
        local ok, size = pcall(byID, itemID)
        if ok and type(size) == "number" and size > 0 then
            return math.floor(size)
        end
    end
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if type(getInfo) == "function" then
        local results = { pcall(getInfo, itemID) }
        if results[1] and type(results[9]) == "number" and results[9] > 0 then
            return math.floor(results[9])
        end
    end
    return 1
end

local function IsCursorBusy()
    if type(CursorHasItem) == "function" then
        local ok, has = pcall(CursorHasItem)
        if ok then
            return has and true or false
        end
    end
    if type(GetCursorInfo) == "function" then
        local ok, kind = pcall(GetCursorInfo)
        if ok and type(kind) == "string" and kind ~= "" then
            return true
        end
    end
    return false
end

local function GetBagIDs()
    local ids = {}
    local maxBag = NUM_BAG_SLOTS or 4
    for bagID = 0, maxBag do
        ids[#ids + 1] = bagID
    end
    local bagIndex = Enum and type(Enum.BagIndex) == "table" and Enum.BagIndex or nil
    local reagentBag = bagIndex and tonumber(bagIndex.ReagentBag) or 5
    local found = false
    for _, bagID in ipairs(ids) do
        if bagID == reagentBag then
            found = true
            break
        end
    end
    if not found then
        ids[#ids + 1] = reagentBag
    end
    return ids
end

local function GetBankIDs(bankKind)
    local ids = {}
    local bankTypes = Enum and type(Enum.BankType) == "table" and Enum.BankType or nil
    if not (C_Bank and bankTypes and type(C_Bank.FetchPurchasedBankTabIDs) == "function") then
        return ids
    end
    local bankType = bankKind == "account" and bankTypes.Account or bankTypes.Character
    local ok, result = pcall(C_Bank.FetchPurchasedBankTabIDs, bankType)
    if ok and type(result) == "table" then
        for _, bagID in ipairs(result) do
            if type(bagID) == "number" then
                ids[#ids + 1] = bagID
            end
        end
    end
    return ids
end

local function IsAllowedInDestination(destination, bagID, slot)
    if destination ~= "warband" then
        return true
    end
    local bankTypes = Enum and type(Enum.BankType) == "table" and Enum.BankType or nil
    if not (C_Bank and type(C_Bank.IsItemAllowedInBankType) == "function"
        and bankTypes and bankTypes.Account ~= nil and type(ItemLocation) == "table"
        and type(ItemLocation.CreateFromBagAndSlot) == "function") then
        return true
    end
    local okLoc, location = pcall(ItemLocation.CreateFromBagAndSlot, bagID, slot)
    if not okLoc or not location then
        return true
    end
    local ok, allowed = pcall(C_Bank.IsItemAllowedInBankType, bankTypes.Account, location)
    if ok then
        return allowed and true or false
    end
    return true
end

function Transfer:IsBankOpen()
    if Inventory.bankOpen ~= nil then
        return Inventory.bankOpen and true or false
    end
    local frame = rawget(_G, "BankFrame")
    if frame and type(frame.IsShown) == "function" then
        local ok, shown = pcall(frame.IsShown, frame)
        if ok then
            return shown and true or false
        end
    end
    return false
end

function Transfer:IsGuildBankOpen()
    if Inventory.guildBankOpen ~= nil then
        return Inventory.guildBankOpen and true or false
    end
    local frame = rawget(_G, "GuildBankFrame")
    if frame and type(frame.IsShown) == "function" then
        local ok, shown = pcall(frame.IsShown, frame)
        if ok then
            return shown and true or false
        end
    end
    local manager = rawget(_G, "C_PlayerInteractionManager")
    local interactionTypes = Enum and type(Enum.PlayerInteractionType) == "table" and Enum.PlayerInteractionType or nil
    if manager and type(manager.IsInteractingWithNpcOfType) == "function"
        and interactionTypes then
        local ok, active = pcall(manager.IsInteractingWithNpcOfType,
            interactionTypes.GuildBanker)
        if ok then
            return active and true or false
        end
    end
    return false
end

function Transfer:GetContainerSlots(bagIDs)
    local slots = {}
    for _, bagID in ipairs(bagIDs or {}) do
        local count = GetContainerSlots(bagID)
        for slot = 1, count do
            local info = GetContainerItem(bagID, slot)
            slots[#slots + 1] = {
                bagID = bagID,
                slot = slot,
                itemID = info and info.itemID or nil,
                count = info and info.count or 0,
                quality = info and info.quality,
                locked = info and info.locked or false,
            }
        end
    end
    return slots
end

function Transfer:GetGuildSlots(tab)
    local slots = {}
    if type(GetGuildBankItemLink) ~= "function" then
        return slots
    end
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    for slot = 1, 98 do
        local okLink, link = pcall(GetGuildBankItemLink, tab, slot)
        local entry = {
            guild = true,
            tab = tab,
            slot = slot,
            count = 0,
            locked = false,
        }
        if okLink and type(link) == "string" and link ~= "" then
            local itemID
            if type(instant) == "function" then
                local okID, id = pcall(instant, link)
                if okID then
                    itemID = tonumber(id)
                end
            end
            if not itemID then
                itemID = tonumber(link:match("item:(%d+)"))
            end
            if itemID then
                local count, locked, quality = 1, false, nil
                if type(GetGuildBankItemInfo) == "function" then
                    local results = { pcall(GetGuildBankItemInfo, tab, slot) }
                    if results[1] then
                        count = tonumber(results[3]) or 1
                        locked = results[4] == true
                        quality = results[6]
                    end
                end
                entry.itemID = itemID
                entry.count = count
                entry.locked = locked
                entry.quality = quality
            end
        end
        slots[#slots + 1] = entry
    end
    return slots
end

local function PlanSlotLists(sources, targets, destination)
    local moves = {}
    local skipped = 0
    for _, source in ipairs(sources) do
        local itemID = source.itemID
        if itemID and not source.locked and source.count > 0 then
            local allowed = true
            if source.guild then
                allowed = true
            elseif not IsAllowedInDestination(destination, source.bagID, source.slot) then
                allowed = false
            end
            if not allowed then
                skipped = skipped + 1
            else
                local maxStack = GetMaxStackSize(itemID)
                local chosen
                -- Prefer completing an existing stack when the whole source fits.
                for _, target in ipairs(targets) do
                    if target.itemID == itemID and target.count > 0
                        and target.count + source.count <= maxStack then
                        chosen = target
                        break
                    end
                end
                if not chosen then
                    for _, target in ipairs(targets) do
                        if target.itemID == nil then
                            chosen = target
                            break
                        end
                    end
                end
                if chosen then
                    moves[#moves + 1] = {
                        fromBagID = source.bagID,
                        fromSlot = source.slot,
                        fromGuild = source.guild == true,
                        fromTab = source.tab,
                        toBagID = chosen.bagID,
                        toSlot = chosen.slot,
                        toGuild = chosen.guild == true,
                        toTab = chosen.tab,
                        itemID = itemID,
                        count = source.count,
                    }
                    if chosen.itemID == nil then
                        chosen.itemID = itemID
                        chosen.count = source.count
                    else
                        chosen.count = chosen.count + source.count
                    end
                else
                    skipped = skipped + 1
                end
            end
        end
    end
    return {
        moves = moves,
        skipped = skipped,
    }
end

function Transfer:Plan(sourceBagIDs, targetBagIDs, options)
    options = options or {}
    local sources = self:GetContainerSlots(sourceBagIDs)
    local targets = self:GetContainerSlots(targetBagIDs)
    return PlanSlotLists(sources, targets, options.destination)
end

local function Finish(onDone, ok, reason, moved, skipped)
    if onDone then
        pcall(onDone, ok, reason, moved, skipped)
    end
end

function Transfer:ExecutePlan(plan, options)
    options = options or {}
    local onDone = options.onDone
    local isGuild = options.guild == true
    local closedReason = isGuild and "guild_bank_closed" or "bank_closed"
    local function IsOpen()
        if isGuild then
            return self:IsGuildBankOpen()
        end
        return self:IsBankOpen()
    end
    if InCombatLockdown and InCombatLockdown() then
        Finish(onDone, false, "combat", 0, plan and plan.skipped or 0)
        return false, "combat"
    end
    if not IsOpen() then
        Finish(onDone, false, closedReason, 0, plan and plan.skipped or 0)
        return false, closedReason
    end
    if self.active then
        Finish(onDone, false, "busy", 0, plan and plan.skipped or 0)
        return false, "busy"
    end
    if IsCursorBusy() then
        Finish(onDone, false, "cursor", 0, plan and plan.skipped or 0)
        return false, "cursor"
    end
    if not plan or #plan.moves == 0 then
        Finish(onDone, true, "empty", 0, plan and plan.skipped or 0)
        return true, "empty", 0
    end

    local queue = {}
    for index = 1, #plan.moves do
        queue[index] = plan.moves[index]
    end
    local active = {
        queue = queue,
        moved = 0,
        skipped = plan.skipped or 0,
        onDone = onDone,
        options = options,
    }
    self.active = active

    local function Stop(reason)
        if Transfer.active ~= active then
            return
        end
        Transfer.active = nil
        Finish(active.onDone, false, reason, active.moved, active.skipped)
    end

    local function Step()
        if Transfer.active ~= active then
            return
        end
        if InCombatLockdown and InCombatLockdown() then
            Stop("combat")
            return
        end
        if not IsOpen() then
            Stop(closedReason)
            return
        end
        if IsCursorBusy() then
            Stop("cursor")
            return
        end
        local move = table.remove(active.queue, 1)
        if not move then
            Transfer.active = nil
            if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
                WarbandMateAPI:RequestRefresh()
            end
            Finish(active.onDone, true, "done", active.moved, active.skipped)
            return
        end
        local pickup = C_Container and C_Container.PickupContainerItem
        if type(pickup) ~= "function" then
            Stop("no_api")
            return
        end
        if (move.fromGuild or move.toGuild) and type(_G.PickupGuildBankItem) ~= "function" then
            Stop("no_api")
            return
        end
        local function PickupMove(guild, tab, bagID, slot)
            if guild then
                return pcall(_G.PickupGuildBankItem, tab, slot)
            end
            return pcall(pickup, bagID, slot)
        end
        local okFrom = PickupMove(move.fromGuild, move.fromTab, move.fromBagID, move.fromSlot)
        local okTo = okFrom and PickupMove(move.toGuild, move.toTab, move.toBagID, move.toSlot)
        if type(ClearCursor) == "function" then
            pcall(ClearCursor)
        end
        if not (okFrom and okTo) then
            Stop("failed")
            return
        end
        active.moved = active.moved + 1
        if C_Timer and C_Timer.After then
            C_Timer.After(0.05, Step)
        else
            Step()
        end
    end

    Step()
    return true, "started", #plan.moves
end

function Transfer:TransferGuild(direction, onDone)
    if InCombatLockdown and InCombatLockdown() then
        Finish(onDone, false, "combat", 0, 0)
        return false, "combat"
    end
    if not self:IsGuildBankOpen() then
        Finish(onDone, false, "guild_bank_closed", 0, 0)
        return false, "guild_bank_closed"
    end
    if self.active then
        Finish(onDone, false, "busy", 0, 0)
        return false, "busy"
    end
    if IsCursorBusy() then
        Finish(onDone, false, "cursor", 0, 0)
        return false, "cursor"
    end
    if type(_G.PickupGuildBankItem) ~= "function" then
        Finish(onDone, false, "no_api", 0, 0)
        return false, "no_api"
    end
    local tab
    if type(GetCurrentGuildBankTab) == "function" then
        local ok, value = pcall(GetCurrentGuildBankTab)
        if ok then
            tab = tonumber(value)
        end
    end
    if not tab or tab < 1 then
        Finish(onDone, false, "no_container", 0, 0)
        return false, "no_container"
    end
    local bagIDs = GetBagIDs()
    local guildSlots = self:GetGuildSlots(tab)
    local bagSlots = self:GetContainerSlots(bagIDs)
    local plan
    if direction == "toguild" then
        plan = PlanSlotLists(bagSlots, guildSlots, nil)
    elseif direction == "fromguild" then
        plan = PlanSlotLists(guildSlots, bagSlots, "bags")
    else
        Finish(onDone, false, "unknown", 0, 0)
        return false, "unknown"
    end
    return self:ExecutePlan(plan, {
        onDone = onDone,
        guild = true,
    })
end

function Transfer:SortContainers(kind)
    if InCombatLockdown and InCombatLockdown() then
        return false, "combat"
    end
    local container = C_Container
    if type(container) ~= "table" then
        return false, "no_api"
    end
    if kind == "bags" then
        if type(container.SortBags) ~= "function" then
            return false, "no_api"
        end
        local ok = pcall(container.SortBags)
        return ok and true or false, (not ok) and "failed" or nil
    elseif kind == "bank" or kind == "warband" then
        local bankTypes = Enum and type(Enum.BankType) == "table" and Enum.BankType or nil
        if type(container.SortBank) ~= "function" or not bankTypes then
            return false, "no_api"
        end
        local bankType = kind == "warband" and bankTypes.Account or bankTypes.Character
        if bankType == nil then
            return false, "no_api"
        end
        local ok = pcall(container.SortBank, bankType)
        return ok and true or false, (not ok) and "failed" or nil
    end
    return false, "unknown"
end

function Transfer:Transfer(direction, onDone)
    if direction == "toguild" or direction == "fromguild" then
        return self:TransferGuild(direction, onDone)
    end
    if InCombatLockdown and InCombatLockdown() then
        Finish(onDone, false, "combat", 0, 0)
        return false, "combat"
    end
    if not self:IsBankOpen() then
        Finish(onDone, false, "bank_closed", 0, 0)
        return false, "bank_closed"
    end
    if self.active then
        Finish(onDone, false, "busy", 0, 0)
        return false, "busy"
    end
    if IsCursorBusy() then
        Finish(onDone, false, "cursor", 0, 0)
        return false, "cursor"
    end

    local sourceIDs, targetIDs, destination
    if direction == "tobank" or direction == "deposit" then
        sourceIDs, targetIDs, destination = GetBagIDs(), GetBankIDs("character"), "bank"
    elseif direction == "frombank" or direction == "withdraw" then
        sourceIDs, targetIDs, destination = GetBankIDs("character"), GetBagIDs(), "bags"
    elseif direction == "towarband" then
        sourceIDs, targetIDs, destination = GetBagIDs(), GetBankIDs("account"), "warband"
    elseif direction == "fromwarband" then
        sourceIDs, targetIDs, destination = GetBankIDs("account"), GetBagIDs(), "bags"
    else
        Finish(onDone, false, "unknown", 0, 0)
        return false, "unknown"
    end

    if #sourceIDs == 0 or #targetIDs == 0 then
        Finish(onDone, false, "no_container", 0, 0)
        return false, "no_container"
    end

    local plan = self:Plan(sourceIDs, targetIDs, { destination = destination })
    return self:ExecutePlan(plan, {
        destination = destination,
        onDone = onDone,
    })
end

function Inventory:GetTransferPlan(direction)
    local sourceIDs, targetIDs, destination
    if direction == "tobank" then
        sourceIDs, targetIDs, destination = GetBagIDs(), GetBankIDs("character"), "bank"
    elseif direction == "frombank" then
        sourceIDs, targetIDs, destination = GetBankIDs("character"), GetBagIDs(), "bags"
    elseif direction == "towarband" then
        sourceIDs, targetIDs, destination = GetBagIDs(), GetBankIDs("account"), "warband"
    elseif direction == "fromwarband" then
        sourceIDs, targetIDs, destination = GetBankIDs("account"), GetBagIDs(), "bags"
    end
    if not sourceIDs then
        return nil
    end
    return ns.Transfer:Plan(sourceIDs, targetIDs, { destination = destination })
end
