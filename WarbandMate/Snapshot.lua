local addonName, ns = ...
local L = ns.L

local Snapshot = {}
ns.Snapshot = Snapshot
ns:RegisterModule("Snapshot", Snapshot)

local SLOT_DEFINITIONS = ns.Data.slots

local CURRENCY_DEFINITIONS = {
    { key = "valorstones", keywords = { "valorstone", "勇气石" } },
    { key = "crest_weathered", keywords = { "weathered", "风化" } },
    { key = "crest_carved", keywords = { "carved", "雕刻" } },
    { key = "crest_runed", keywords = { "runed", "符文" } },
    { key = "crest_gilded", keywords = { "gilded", "鎏金" } },
    { key = "catalyst", keywords = { "catalyst", "催化剂" } },
    { key = "honor", keywords = { "honor", "荣誉" } },
    { key = "conquest", keywords = { "conquest", "征服" } },
    { key = "coffer_key", keywords = { "coffer key", "宝库钥匙", "藏宝库钥匙" } },
}

local VAULT_TYPES = { 1, 2, 3, 4, 5, 6 }
local PVP_BRACKETS = { "2v2", "3v3", "5v5", "RBG" }
local MAX_CURRENCIES = 12
local MAX_RENOWN = 12

local function SafeCall(func, ...)
    if type(func) ~= "function" then
        return false
    end
    local ok, a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p = pcall(func, ...)
    if not ok then
        return false
    end
    return true, a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p
end

local function MatchesCurrency(name, keywords)
    if not name then
        return false
    end
    local lowered = string.lower(name)
    for _, keyword in ipairs(keywords) do
        if lowered:find(keyword, 1, true) then
            return true
        end
    end
    return false
end

local function GetCurrencyKey(name)
    for _, definition in ipairs(CURRENCY_DEFINITIONS) do
        if MatchesCurrency(name, definition.keywords) then
            return definition.key
        end
    end
    return nil
end

local function GetItemInfoSafe(link)
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not getInfo or not link then
        return nil
    end

    -- Returns: name, link, quality, ilvl, minLevel, type, subType, stack,
    -- equipLoc, texture, sellPrice, classID, subclassID, bindType, expansionID,
    -- setID, isCraftingReagent.
    local ok, name, itemLink, quality, ilvl, _minLevel, _itemType, _itemSubType,
        _stackCount, _equipLoc, icon, _sellPrice, _classID, _subclassID, _bindType,
        _expansionID, setID = pcall(getInfo, link)
    if not ok or not name then
        return nil
    end

    return {
        name = name,
        link = itemLink or link,
        quality = quality,
        ilvl = ilvl,
        icon = icon,
        setID = setID,
    }
end

local function GetItemIDForSlot(slotID, link)
    if GetInventoryItemID then
        local ok, itemID = pcall(GetInventoryItemID, "player", slotID)
        if ok and itemID then
            return itemID
        end
    end
    if C_Item and C_Item.GetItemIDForItemInfo and link then
        local okID, itemID = pcall(C_Item.GetItemIDForItemInfo, link)
        if okID then
            return itemID
        end
    end
    return nil
end

local function GetSocketCount(link)
    local getSockets = (C_Item and C_Item.GetItemNumSockets) or GetItemNumSockets
    if not getSockets or not link then
        return 0
    end
    local ok, count = pcall(getSockets, link)
    if ok and type(count) == "number" then
        return count
    end
    return 0
end

local function GetGem(link, index)
    local getGem = (C_Item and C_Item.GetItemGem) or GetItemGem
    if not getGem or not link then
        return nil
    end
    local ok, gem = pcall(getGem, link, index)
    if ok then
        return gem
    end
    return nil
end

local function CaptureGear()
    local gear = {
        slots = {},
        equippedIlvl = 0,
        lowestSlots = {},
        tierPieces = 0,
        tierSetID = nil,
        missingGems = {},
        missingEnchants = {},
    }

    local okIlvl, overall, equipped = SafeCall(GetAverageItemLevel)
    if okIlvl then
        gear.equippedIlvl = tonumber(equipped) or tonumber(overall) or 0
    end
    if gear.equippedIlvl == 0 and ns.Roster and ns.Roster.GetItemLevel then
        gear.equippedIlvl = ns.Roster:GetItemLevel() or 0
    end

    local setCounts = {}
    local getLink = GetInventoryItemLink
    if not getLink then
        return gear
    end

    for _, slot in ipairs(SLOT_DEFINITIONS) do
        local okLink, link = pcall(getLink, "player", slot.id)
        if okLink and link then
            local item = GetItemInfoSafe(link)
            local itemID = GetItemIDForSlot(slot.id, link)
            local entry = {
                slotID = slot.id,
                slot = slot.key,
                itemID = itemID,
                name = item and item.name or nil,
                link = link,
                icon = item and item.icon or nil,
                ilvl = item and item.ilvl or 0,
                quality = item and item.quality or nil,
            }
            gear.slots[#gear.slots + 1] = entry

            if (entry.ilvl or 0) > 0 then
                gear.lowestSlots[#gear.lowestSlots + 1] = {
                    slot = slot.key,
                    ilvl = entry.ilvl,
                }
            end

            local setID = item and tonumber(item.setID)
            if setID and setID > 0 then
                setCounts[setID] = (setCounts[setID] or 0) + 1
            end

            local sockets = GetSocketCount(link)
            if sockets > 0 then
                for gemIndex = 1, sockets do
                    if not GetGem(link, gemIndex) then
                        gear.missingGems[#gear.missingGems + 1] = slot.key
                        break
                    end
                end
            end
        end
    end

    table.sort(gear.lowestSlots, function(a, b)
        if a.ilvl ~= b.ilvl then
            return a.ilvl < b.ilvl
        end
        return a.slot < b.slot
    end)
    while #gear.lowestSlots > 3 do
        table.remove(gear.lowestSlots)
    end

    local bestSetID
    local bestCount = 0
    for setID, count in pairs(setCounts) do
        if count > bestCount then
            bestSetID = setID
            bestCount = count
        end
    end
    if bestSetID and bestCount >= 2 then
        gear.tierSetID = bestSetID
        gear.tierPieces = bestCount
    end

    return gear
end

local function CaptureCurrencies()
    local getSize = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyListSize
    local getInfo = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyListInfo
    if not getSize or not getInfo then
        return {}
    end

    local ok, size = pcall(getSize)
    if not ok or type(size) ~= "number" then
        return {}
    end

    local currencies = {}
    local seen = {}

    for index = 1, size do
        if #currencies >= MAX_CURRENCIES then
            break
        end

        local okInfo, info = pcall(getInfo, index)
        if okInfo and type(info) == "table" and not info.isHeader and not info.isTypeUnused and not info.isUnused and info.name then
            local key = GetCurrencyKey(info.name)
            if key and not seen[key] then
                seen[key] = true
                currencies[#currencies + 1] = {
                    key = key,
                    name = info.name,
                    quantity = info.quantity or 0,
                    max = info.maxQuantity,
                    icon = info.iconFileID,
                    weekly = info.quantityEarnedThisWeek,
                    weeklyMax = info.maxWeeklyQuantity,
                }
            end
        end
    end

    return currencies
end

local function CaptureVault()
    if not C_WeeklyRewards then
        return nil
    end

    local vault = {
        hasRewards = false,
        activities = {},
    }

    local okHas, hasRewards = SafeCall(C_WeeklyRewards.HasAvailableRewards)
    if okHas then
        vault.hasRewards = hasRewards and true or false
    end

    local okActivities, activities = SafeCall(C_WeeklyRewards.GetActivities)
    local sources = {}
    if okActivities and type(activities) == "table" then
        sources[#sources + 1] = activities
    end
    for _, activityType in ipairs(VAULT_TYPES) do
        local okType, typedActivities = SafeCall(C_WeeklyRewards.GetActivities, activityType)
        if okType and type(typedActivities) == "table" then
            sources[#sources + 1] = typedActivities
        end
    end

    local seen = {}
    for _, list in ipairs(sources) do
        for _, activity in ipairs(list) do
            if type(activity) == "table" then
                local activityType = activity.type or #vault.activities + 1
                local activityIndex = activity.index or 1
                local dedupeKey = tostring(activityType) .. ":" .. tostring(activityIndex)
                if not seen[dedupeKey] then
                    seen[dedupeKey] = true
                    local rewardIlvl
                    if type(activity.rewards) == "table" and activity.rewards[1] then
                        rewardIlvl = activity.rewards[1].itemLevel
                            or activity.rewards[1].itemlevel
                            or activity.rewards[1].ilvl
                    end
                    vault.activities[#vault.activities + 1] = {
                        type = activityType,
                        index = activityIndex,
                        threshold = activity.threshold or 0,
                        progress = activity.progress or 0,
                        rewardIlvl = rewardIlvl,
                        label = activity.raidString,
                        claimed = activity.claimed == true,
                    }
                end
            end
        end
    end

    if not vault.hasRewards and #vault.activities == 0 then
        return nil
    end
    return vault
end

local function CaptureRenown()
    if not C_MajorFactions then
        return nil
    end

    local getIDs = C_MajorFactions.GetMajorFactionIDs
    if not getIDs then
        return nil
    end

    local okIDs, ids = pcall(getIDs)
    if not okIDs or type(ids) ~= "table" then
        return nil
    end

    local renown = {}
    for _, factionID in ipairs(ids) do
        if #renown >= MAX_RENOWN then
            break
        end
        local okData, data = pcall(C_MajorFactions.GetMajorFactionData, factionID)
        if okData and type(data) == "table" and data.name then
            renown[#renown + 1] = {
                factionID = factionID,
                name = data.name,
                level = data.renownLevel or 0,
                maxLevel = data.renownLevelCap or data.maxLevel or data.renownLevelMax or 0,
                progress = data.renownReputationEarned or 0,
                threshold = data.renownLevelThreshold or 0,
            }
        end
    end

    if #renown == 0 then
        return nil
    end
    return renown
end

local function CaptureMythicPlus()
    if not C_ChallengeMode then
        return nil
    end
    local ok, score = SafeCall(C_ChallengeMode.GetOverallDungeonScore)
    if ok and type(score) == "number" then
        return { score = score }
    end
    return nil
end

local function CapturePvP()
    local getRated = (C_PvP and C_PvP.GetPersonalRatedInfo) or GetPersonalRatedInfo
    if not getRated then
        return nil
    end

    local pvp = {}
    for index, bracket in ipairs(PVP_BRACKETS) do
        local ok, rating = pcall(getRated, index)
        if ok and type(rating) == "number" and rating > 0 then
            pvp[#pvp + 1] = {
                bracket = bracket,
                rating = rating,
            }
        end
    end

    if #pvp == 0 then
        return nil
    end
    return pvp
end

local function HasAnyData(snapshot)
    if snapshot.gear and (#snapshot.gear.slots > 0 or (snapshot.gear.equippedIlvl or 0) > 0) then
        return true
    end
    if snapshot.currencies and #snapshot.currencies > 0 then
        return true
    end
    if snapshot.vault or snapshot.renown or snapshot.mythicPlus or snapshot.pvp then
        return true
    end
    return false
end

function Snapshot:Capture(char)
    if type(char) ~= "table" then
        return false, "invalid character"
    end

    local snapshot = {
        at = time(),
        gear = CaptureGear(),
        currencies = CaptureCurrencies(),
        vault = CaptureVault(),
        renown = CaptureRenown(),
        mythicPlus = CaptureMythicPlus(),
        pvp = CapturePvP(),
    }

    if not HasAnyData(snapshot) then
        return false, "no snapshot data available"
    end

    char.snapshot = snapshot
    return true
end

function Snapshot:Get(char)
    return char and char.snapshot or nil
end

function Snapshot:GetAge(char)
    local snapshot = char and char.snapshot
    if not snapshot or not snapshot.at then
        return nil
    end
    return math.max(0, time() - snapshot.at)
end
